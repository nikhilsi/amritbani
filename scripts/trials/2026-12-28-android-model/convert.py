#!/usr/bin/env python3
"""
Android trial (#675, Dec 28, 2026): the kirtan model on LiteRT, Google's on-device model library.

The original model (data/raw/tools/kirtan-model/model.onnx) works its sizes out at run time, which LiteRT's
converter can't take. The app always gives it 30 seconds, so:
1. onnxsim fixes the input at 480,000 samples and folds the size arithmetic away;
2. Net runs what's left, node by node, as a PyTorch module with the sizes as plain numbers, and is checked
   against the original on a real clip;
3. litert-torch converts it;
4. unfold_positions takes the position tables onnxsim worked out back out of the file (31 MB less in the end);
5. litert-quantizer makes the weights 8-bit, all but the audio front end's filter bank and the position weights.

Needs its own Python environment (Mac only; nothing here ships in an app):
    python3.12 -m venv <env> && <env>/bin/pip install litert-torch onnx onnxsim onnxruntime numpy
Usage: <env>/bin/python -I scripts/trials/2026-12-28-android-model/convert.py <folder for the files made>
"""
import os
import sys
import time
import wave

import flatbuffers
import numpy as np
import onnx
import torch
import torch.nn.functional as F
from onnx import numpy_helper as nh

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")
MODEL = os.path.join(ROOT, "data", "raw", "tools", "kirtan-model", "model.onnx")
CLIP = os.path.join(ROOT, "data", "raw", "kirtan-youtube", "iPmq5zZn4g8.wav")
SAMPLES = 480000


class Net(torch.nn.Module):
    def __init__(s, path):
        super().__init__(); g=onnx.load(path).graph; s.c={}; s.nodes=[]; s.b={}; s.f={}
        def const(name,arr):
            if arr.dtype.kind in 'iu': s.c[name]=arr
            else:
                k='w%d'%len(s.b); s.f[name]=float(arr) if arr.size==1 else None; s.register_buffer(k,torch.from_numpy(arr.copy())); s.b[name]=k
        for t in g.initializer: const(t.name,nh.to_array(t))
        for n in g.node:
            at={a.name:onnx.helper.get_attribute_value(a) for a in n.attribute}
            if n.op_type=='Constant': const(n.output[0],nh.to_array(at['value']))
            else: s.nodes.append((n.op_type,list(n.input),list(n.output),at))
        s.last={}
        for i,(o,ins,outs,at) in enumerate(s.nodes):
            for x in ins: s.last[x]=i
        s.keep={'log_probs','out_len'}
    def forward(s,audio,audio_len):
        v={'audio':audio,'audio_len':audio_len}
        def T(n):
            if n in v: return v[n]
            if n in s.b: return getattr(s,s.b[n])
            return torch.from_numpy(s.c[n].copy())
        I=lambda n:[int(x) for x in s.c[n].reshape(-1)]
        for i,(op,a,out,at) in enumerate(s.nodes):
            x=T(a[0]); r=None
            if op=='Reshape':
                sh=I(a[1]); r=x.reshape([x.shape[k] if d==0 else d for k,d in enumerate(sh)])
            elif op=='Gemm':
                p=x.t() if at.get('transA') else x; q=T(a[1])
                if at.get('alpha',1.)==1. and at.get('beta',1.)==1.: r=F.linear(p,q if at.get('transB') else q.t(),T(a[2]) if len(a)>2 else None)
                else: raise SystemExit('gemm scale')
            elif op in('Add','Sub','Mul','Div'):
                y=T(a[1])
                if op=='Div' and not x.is_floating_point(): r=torch.div(x,y,rounding_mode='trunc')
                else: r={'Add':torch.add,'Sub':torch.sub,'Mul':torch.mul,'Div':torch.div}[op](x,y)
            elif op=='Transpose': r=x.permute(at['perm'])
            elif op=='LayerNormalization':
                d=at.get('axis',-1)%x.dim(); r=F.layer_norm(x,list(x.shape[d:]),T(a[1]),T(a[2]) if len(a)>2 else None,at.get('epsilon',1e-5))
            elif op=='Sigmoid': r=torch.sigmoid(x)
            elif op=='Relu': r=F.relu(x)
            elif op=='Log': r=torch.log(x)
            elif op=='Sqrt': r=torch.sqrt(x)
            elif op=='Softmax': r=F.softmax(x,at.get('axis',-1))
            elif op=='LogSoftmax': r=F.log_softmax(x,at.get('axis',-1))
            elif op=='MatMul': r=torch.matmul(x,T(a[1]))
            elif op=='Conv':
                nd=x.dim()-2; p=at.get('pads',[0]*2*nd); assert p[:nd]==p[nd:],p
                r=(F.conv1d if nd==1 else F.conv2d)(x,T(a[1]),T(a[2]) if len(a)>2 and a[2] else None,at.get('strides',[1]*nd),p[:nd],at.get('dilations',[1]*nd),at.get('group',1))
            elif op=='Slice':
                r=x; ax=I(a[3]) if len(a)>3 and a[3] else list(range(len(I(a[1])))); st=I(a[4]) if len(a)>4 and a[4] else [1]*len(ax)
                for b,e,d,t in zip(I(a[1]),I(a[2]),ax,st):
                    n=r.shape[d]; b=max(0,b+n if b<0 else b); e=min(n,e+n if e<0 else e); assert t==1; r=r.narrow(d,b,e-b)
            elif op=='Pad':
                p=I(a[1]); n=x.dim(); q=[]
                for d in range(n-1,-1,-1): q+=[p[d],p[d+n]]
                while len(q)>2 and q[-1]==0 and q[-2]==0: q=q[:-2]
                m=at.get('mode',b'constant').decode(); r=F.pad(x,q) if m=='constant' else F.pad(x,q,mode=m)
            elif op=='Split':
                d=at.get('axis',0); z=I(a[1]) if len(a)>1 and a[1] else x.shape[d]//len(out); r=torch.split(x,z,d)
            elif op=='Unsqueeze':
                r=x
                for d in sorted(I(a[1])): r=r.unsqueeze(d)
            elif op=='Clip':
                lo=s.f[a[1]] if len(a)>1 and a[1] else None; hi=s.f[a[2]] if len(a)>2 and a[2] else None
                r=torch.clamp(x,min=lo,max=hi)
            elif op=='ReduceMean': r=x.mean(dim=I(a[1]) if len(a)>1 else at['axes'],keepdim=bool(at.get('keepdims',1)))
            elif op=='Gather':
                k=s.c[a[1]]; d=at.get('axis',0); r=x.select(d,int(k)) if k.ndim==0 else x.index_select(d,torch.from_numpy(k.copy()))
            else: raise SystemExit('no rule for '+op)
            if len(out)>1:
                for o,t in zip(out,r): v[o]=t
            else: v[out[0]]=r
            for n in set(a):
                if s.last.get(n)==i and n not in s.keep: v.pop(n,None)
        return v['log_probs'],v['out_len'].to(torch.int32)


class Typed(torch.nn.Module):
    """The same model taking the audio's length as a 32-bit number, which Kotlin sends."""
    def __init__(self, net):
        super().__init__()
        self.net = net

    def forward(self, audio, length):
        return self.net(audio, length.to(torch.int64))


def unfold_positions(fixed, full, out):
    """Takes 49 MB of worked-out numbers back out of the full-precision LiteRT file. In each of its 17 layers the
    model multiplies one shared table of positions (1501 x 512) by that layer's own weights (512 x 512). Neither
    depends on the audio, so onnxsim worked the product out ahead: 17 tables of 8 x 64 x 1501. This writes the shared
    table and the weights instead, and the step that multiplies them, with operators the file already uses. The
    numbers come out the same, so the model's answers don't change."""
    from ai_edge_litert import schema_py_generated as tfl
    ops, types, options = tfl.BuiltinOperator, tfl.TensorType, tfl.BuiltinOptions
    # The shared table and each layer's weights, from the original model, by way of the product onnxsim left.
    graph = onnx.load(MODEL).graph
    weights = {t.name: t for t in graph.initializer}
    made_by = {o: n for n in graph.node for o in n.output}
    folded = {t.name: t for t in onnx.load(fixed).graph.initializer if len(t.dims) == 4 and list(t.dims)[:3] == [1, 8, 64]}
    layers = []
    for n in onnx.load(fixed).graph.node:
        if n.op_type == "MatMul" and n.input[1] in folded:
            product = made_by[made_by[made_by[n.input[1]].input[0]].input[0]]          # transpose, reshape, product
            layers.append((nh.to_array(folded[n.input[1]])[0], nh.to_array(weights[product.input[1]])))
    span = layers[0][0].shape[-1]
    every = nh.to_array(weights["encoder.pos_enc.pe"])[0]
    table = every[(len(every) - span) // 2:][:span].copy()
    for made, w in layers:
        if np.abs((table @ w).reshape(span, 8, 64).transpose(1, 2, 0) - made).max() > 1e-4:
            sys.exit("a layer's position table doesn't come back from its weights")

    model = tfl.ModelT.InitFromObj(tfl.Model.GetRootAs(open(full, "rb").read(), 0))
    graph = model.subgraphs[0]

    def kind(op):
        c = model.operatorCodes[op.opcodeIndex]
        return max(c.builtinCode, c.deprecatedBuiltinCode)
    codes = {kind(op): op.opcodeIndex for op in graph.operators}

    def tensor(name, shape, typ, data=None):
        t = tfl.TensorT()
        t.name, t.shape, t.type, t.buffer, t.shapeSignature = name.encode(), np.array(shape, np.int32), typ, 0, None
        if data is not None:
            held = tfl.BufferT()
            held.data = np.frombuffer(np.ascontiguousarray(data).tobytes(), np.uint8)
            model.buffers.append(held)
            t.buffer = len(model.buffers) - 1
        graph.tensors.append(t)
        return len(graph.tensors) - 1

    def step(code, inputs, output, option_type, option):
        op = tfl.OperatorT()
        op.opcodeIndex, op.inputs, op.outputs = codes[code], np.array(inputs, np.int32), np.array([output], np.int32)
        op.builtinOptionsType, op.builtinOptions = option_type, option
        return op

    # The table plus (length - length), a zero LiteRT can't know ahead, so it never works the tables out for good.
    length = next(i for i in graph.inputs if graph.tensors[i].type == types.INT32)
    zero_int, zero = tensor("position/zero_int", [1], types.INT32), tensor("position/zero", [1], types.FLOAT32)
    stored = tensor("position/table", [span, 512], types.FLOAT32, table)
    live = tensor("position/table_live", [span, 512], types.FLOAT32)
    cast = tfl.CastOptionsT()
    cast.inDataType, cast.outDataType = types.INT32, types.FLOAT32
    steps = [step(ops.SUB, [length, length], zero_int, options.SubOptions, tfl.SubOptionsT()),
             step(ops.CAST, [zero_int], zero, options.CastOptions, cast),
             step(ops.ADD, [stored, zero], live, options.AddOptions, tfl.AddOptionsT())]
    shape = tensor("position/shape", [3], types.INT32, np.array([span, 8, 64], np.int32))
    order = tensor("position/perm", [3], types.INT32, np.array([1, 2, 0], np.int32))
    k = 0
    for op in graph.operators:
        old = graph.tensors[op.inputs[1]] if kind(op) == ops.BATCH_MATMUL else None
        if old is not None and list(old.shape) == [8, 64, span] and model.buffers[old.buffer].data is not None:
            made, w = layers[k]
            if not np.array_equal(np.frombuffer(model.buffers[old.buffer].data.tobytes(), np.float32).reshape(made.shape), made):
                sys.exit("layer %d's table isn't the one expected" % k)
            own = tensor("position/%d/weights" % k, [512, 512], types.FLOAT32, w.T)
            product = tensor("position/%d/projected" % k, [span, 512], types.FLOAT32)
            split = tensor("position/%d/split" % k, [span, 8, 64], types.FLOAT32)
            ready = tensor("position/%d/out" % k, [8, 64, span], types.FLOAT32)
            reshape = tfl.ReshapeOptionsT()
            reshape.newShape = np.array([span, 8, 64], np.int32)
            steps += [step(ops.FULLY_CONNECTED, [live, own, -1], product, options.FullyConnectedOptions, tfl.FullyConnectedOptionsT()),
                      step(ops.RESHAPE, [product, shape], split, options.ReshapeOptions, reshape),
                      step(ops.TRANSPOSE, [split, order], ready, options.TransposeOptions, tfl.TransposeOptionsT())]
            model.buffers[old.buffer].data = None
            op.inputs = np.array([op.inputs[0], ready], np.int32)
            k += 1
        steps.append(op)
    if k != len(layers):
        sys.exit("found %d of the %d position tables" % (k, len(layers)))
    graph.operators = steps
    b = flatbuffers.Builder(1 << 20)
    b.Finish(model.Pack(b), b"TFL3")
    with open(out, "wb") as fh:
        fh.write(b.Output())


def to_8_bits(full, small):
    """Makes the weights 8-bit, all but two kinds: the filter bank's, the only fixed numbers left in a
    BATCH_MATMUL step (LiteRT can't take an 8-bit left side there), and the position weights."""
    from litert_quantizer import qtyping, quantizer, recipe
    q = quantizer.Quantizer(full, recipe.dynamic_wi8_afp32())
    names = qtyping.TFLOperationName
    q.update_quantization_recipe(regex=".*", operation_name=names.BATCH_MATMUL, algorithm_key="no_quantize")
    q.update_quantization_recipe(regex="^position/", operation_name=names.FULLY_CONNECTED, algorithm_key="no_quantize")
    q.quantize().export_model(small, overwrite=True)


def main():
    import litert_torch
    import onnxruntime as ort
    from onnxsim import simplify
    out = os.path.abspath(sys.argv[1])
    fixed, full, unfolded, small = (os.path.join(out, n) for n in (
        "kirtan-fixed.onnx", "kirtan-fp32.tflite", "kirtan-unfolded.tflite", "kirtan-int8.tflite"))
    graph, ok = simplify(onnx.load(MODEL), overwrite_input_shapes={"audio": [1, SAMPLES], "audio_len": [1]})
    if not ok:
        sys.exit("onnxsim's own check failed")
    onnx.save(graph, fixed)
    net = Net(fixed).eval()
    with wave.open(CLIP, "rb") as w:
        w.setpos(16000 * 60)
        x = np.frombuffer(w.readframes(SAMPLES), dtype=np.int16).astype(np.float32) / 32768
    ref = ort.InferenceSession(MODEL, providers=["CPUExecutionProvider"]).run(
        None, {"audio": x[None], "audio_len": np.array([SAMPLES], dtype=np.int64)})
    with torch.no_grad():
        got = net(torch.from_numpy(x[None].copy()), torch.tensor([SAMPLES], dtype=torch.int64))
    print("PyTorch against the original: largest score difference %.5f" % np.abs(got[0].numpy() - ref[0]).max())
    t = time.time()
    example = (torch.zeros(1, SAMPLES), torch.tensor([SAMPLES], dtype=torch.int32))
    litert_torch.convert(Typed(net).eval(), example).export(full)
    unfold_positions(fixed, full, unfolded)
    to_8_bits(unfolded, small)
    print("LiteRT: converted in %.0f s; full weights %.0f MB, 8-bit %.0f MB"
          % (time.time() - t, os.path.getsize(full) / 1e6, os.path.getsize(small) / 1e6))


if __name__ == "__main__":
    main()
