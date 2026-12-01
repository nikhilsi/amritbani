#!/usr/bin/env python3
"""
Kirtan trial, part 6 (#689, Dec 1, 2026): can the kirtan model run on Apple's own engine (Core ML), so the
app needs no outside code to run it?

The model's page has its full-precision ONNX file (model.onnx, 480 MB) but not the training checkpoint, and
coremltools no longer reads ONNX. So: ONNX to PyTorch (onnx2torch), traced, then to Core ML (coremltools),
for a fixed window of WINDOW seconds (shorter audio is padded with silence and its true length passed in).

The two Clip nodes in the model's preprocessor have a blank upper limit, which onnx2torch can't read; the
blank is dropped first, which ONNX reads the same way.

Steps, each checked before the next:
1. ONNX to PyTorch: the PyTorch copy's letter scores must match onnxruntime's on real clips.
2. PyTorch to Core ML (16-bit floats, iOS 17 and later), then weights compressed to 8 bits.
3. Core ML on this Mac against onnxruntime: the same words heard on the trial clips.

Needs, in data/raw/tools/venv (Mac only): onnxruntime numpy onnx torch onnx2torch coremltools.
Writes (not committed, large): data/raw/tools/kirtan-model/kirtan.mlpackage and kirtan-int8.mlpackage.

Usage: data/raw/tools/venv/bin/python -I scripts/trials/2026-12-01-kirtan/coreml_convert.py [--fp32]
       --fp32 computes in 32-bit floats (weights still 8-bit) and writes kirtan-int8-fp32.mlpackage. The 16-bit
       model's output came back as all zeros in the iOS Simulator, whose Core ML runs on the processor only,
       though it was right on the Mac on every compute unit (Dec 1).
"""
import glob
import json
import os
import sys
import time

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kirtan_model as km  # noqa: E402

WINDOW = 30.0
SAMPLES = int(WINDOW * 16000)
MODEL_DIR = km.MODEL_DIR


def padded(samples):
    x = np.zeros(SAMPLES, dtype=np.float32)
    n = min(len(samples), SAMPLES)
    x[:n] = samples[:n]
    return x, n


def greedy_words(log_probs, frames, vocab, seconds):
    """The same decoding as kirtan_model.transcribe, from a score array."""
    frame_sec = seconds / frames if frames else 0.04
    blank = log_probs.shape[1] - 1
    best = log_probs[:frames].argmax(axis=1)
    words, cur, prev = [], "", -1
    for v in best:
        if v != prev and v != blank:
            piece = vocab[v]
            if piece.startswith("▁"):
                if cur:
                    words.append(cur)
                cur = piece[1:]
            else:
                cur += piece
        prev = v
    if cur:
        words.append(cur)
    return [w for w in words if w]


def main():
    import onnx
    import onnxruntime as ort
    import torch
    from onnx2torch import convert
    import coremltools as ct
    from coremltools.optimize.coreml import OpLinearQuantizerConfig, OptimizationConfig, linear_quantize_weights

    vocab = json.load(open(km.check("edge-vocab.json"), encoding="utf-8"))
    onnx_path = os.path.join(MODEL_DIR, "model.onnx")
    clips = sorted(glob.glob(os.path.join(km.CLIPS, "*-30.wav")))[:12]
    session = ort.InferenceSession(onnx_path, providers=["CPUExecutionProvider"])

    def onnx_run(x, n):
        out = session.run(None, {"audio": x[None, :], "audio_len": np.array([n], dtype=np.int64)})
        return out[0][0], int(out[1][0])

    # 1. ONNX to PyTorch.
    t0 = time.time()
    graph = onnx.load(onnx_path)
    # Two Clip nodes in the preprocessor leave their optional upper limit blank (""), which onnx2torch can't
    # read. Dropping a trailing blank input means the same thing to ONNX: no upper limit.
    for node in graph.graph.node:
        while node.op_type == "Clip" and node.input and node.input[-1] == "":
            node.input.pop()
    module = convert(graph).eval()
    print("onnx2torch: converted in %.0f s" % (time.time() - t0), flush=True)
    worst = 0.0
    for c in clips[:3]:
        x, n = padded(km.read_wav(c))
        ref, frames = onnx_run(x, n)
        with torch.no_grad():
            lp, ln = module(torch.from_numpy(x[None, :]), torch.tensor([n], dtype=torch.int64))
        got = lp[0].numpy()
        worst = max(worst, float(np.abs(got[:frames] - ref[:frames]).max()))
    print("PyTorch against onnxruntime: largest score difference %.5f" % worst, flush=True)

    # 2. PyTorch to Core ML. coremltools has no rule for torch.prod (ONNX ReduceProd, used once in the model,
    # on a shape); Core ML has the operation (reduce_prod), so the rule is registered here.
    from coremltools.converters.mil import Builder as mb
    from coremltools.converters.mil.frontend.torch.ops import _get_inputs
    from coremltools.converters.mil.frontend.torch.torch_op_registry import _TORCH_OPS_REGISTRY, register_torch_op

    if "prod" not in _TORCH_OPS_REGISTRY:
        @register_torch_op
        def prod(context, node):
            inputs = _get_inputs(context, node)
            x = inputs[0]
            if x.dtype is not None and str(x.dtype).startswith("<class 'coremltools.converters.mil.mil.types.type_int"):
                x = mb.cast(x=x, dtype="int32")
            dim = inputs[1].val if len(inputs) > 1 and inputs[1] is not None and inputs[1].val is not None else None
            keep = bool(inputs[2].val) if len(inputs) > 2 and inputs[2] is not None and inputs[2].val is not None else False
            if dim is None or isinstance(dim, (bool,)):
                res = mb.reduce_prod(x=x, keep_dims=False, name=node.name)
            else:
                res = mb.reduce_prod(x=x, axes=[int(dim)], keep_dims=keep, name=node.name)
            context.add(res)

    example = (torch.zeros(1, SAMPLES), torch.tensor([SAMPLES], dtype=torch.int64))
    traced = torch.jit.trace(module, example, check_trace=False)
    t0 = time.time()
    fp32 = "--fp32" in sys.argv[1:]
    mlmodel = ct.convert(traced,
                         inputs=[ct.TensorType(name="audio", shape=(1, SAMPLES), dtype=np.float32),
                                 ct.TensorType(name="audio_len", shape=(1,), dtype=np.int32)],
                         outputs=[ct.TensorType(name="log_probs"), ct.TensorType(name="out_len")],
                         minimum_deployment_target=ct.target.iOS17,
                         compute_precision=ct.precision.FLOAT32 if fp32 else ct.precision.FLOAT16,
                         convert_to="mlprogram")
    print("Core ML: converted in %.0f s" % (time.time() - t0), flush=True)
    fp16_path = os.path.join(MODEL_DIR, "kirtan-fp32.mlpackage" if fp32 else "kirtan.mlpackage")
    mlmodel.save(fp16_path)
    q = linear_quantize_weights(mlmodel, OptimizationConfig(global_config=OpLinearQuantizerConfig(mode="linear_symmetric")))
    int8_path = os.path.join(MODEL_DIR, "kirtan-int8-fp32.mlpackage" if fp32 else "kirtan-int8.mlpackage")
    q.save(int8_path)

    def size(p):
        return sum(os.path.getsize(os.path.join(d, f)) for d, _, fs in os.walk(p) for f in fs) / 1e6

    print("sizes: full weights %.0f MB, 8-bit weights %.0f MB" % (size(fp16_path), size(int8_path)), flush=True)

    # 3. Core ML against onnxruntime, words heard.
    for label, model in (("full weights", mlmodel), ("8-bit weights", q)):
        same = total = 0
        spent = 0.0
        for c in clips:
            samples = km.read_wav(c)
            x, n = padded(samples)
            ref, frames = onnx_run(x, n)
            ref_words = greedy_words(ref, frames, vocab, n / 16000)
            t0 = time.time()
            out = model.predict({"audio": x[None, :], "audio_len": np.array([n], dtype=np.int32)})
            spent += time.time() - t0
            got_words = greedy_words(out["log_probs"][0], int(np.array(out["out_len"]).reshape(-1)[0]), vocab, n / 16000)
            total += max(len(ref_words), 1)
            same += sum(1 for a, b in zip(ref_words, got_words) if a == b)
        print("%s Core ML: %d of %d words the same as onnxruntime, in order; %.2f s per 30 s clip on this Mac"
              % (label, same, total, spent / len(clips)), flush=True)


if __name__ == "__main__":
    main()
