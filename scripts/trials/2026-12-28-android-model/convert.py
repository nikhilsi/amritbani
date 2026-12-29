#!/usr/bin/env python3
"""
Android trial (#675, Dec 28, 2026): the kirtan model on LiteRT, Google's on-device model library.

The original model (data/raw/tools/kirtan-model/model.onnx) works its sizes out at run time, which LiteRT's
converter can't take. The app always gives it 30 seconds, so:
1. onnxsim fixes the input at 480,000 samples and folds the size arithmetic away;
2. Net runs what's left, node by node, as a PyTorch module with the sizes as plain numbers, and is checked
   against the original on a real clip;
3. litert-torch converts it, and litert-quantizer makes the weights 8-bit. The first matrix step (the audio
   front end's filter bank) stays in full precision: LiteRT can't take an 8-bit left side there.

Needs its own Python environment (Mac only; nothing here ships in an app):
    python3.12 -m venv <env> && <env>/bin/pip install litert-torch onnx onnxsim onnxruntime numpy
Usage: <env>/bin/python -I scripts/trials/2026-12-28-android-model/convert.py <folder for the files made>
"""
import os
import re
import sys
import time
import wave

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


def main():
    import litert_torch
    import onnxruntime as ort
    from ai_edge_litert.interpreter import Interpreter
    from litert_quantizer import qtyping, quantizer, recipe
    from onnxsim import simplify
    out = os.path.abspath(sys.argv[1])
    fixed, full, small = (os.path.join(out, n) for n in ("kirtan-fixed.onnx", "kirtan-fp32.tflite", "kirtan-int8.tflite"))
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
    reader = Interpreter(full)
    tensors = {d["index"]: d["name"] for d in reader.get_tensor_details()}
    first = next(o for o in reader._get_ops_details() if o["op_name"] == "BATCH_MATMUL")
    q = quantizer.Quantizer(full, recipe.dynamic_wi8_afp32())
    q.update_quantization_recipe(regex=re.escape(tensors[first["outputs"][0]].split(";")[0]),
                                 operation_name=qtyping.TFLOperationName.BATCH_MATMUL, algorithm_key="no_quantize")
    q.quantize().export_model(small, overwrite=True)
    print("LiteRT: converted in %.0f s; full weights %.0f MB, 8-bit %.0f MB"
          % (time.time() - t, os.path.getsize(full) / 1e6, os.path.getsize(small) / 1e6))


if __name__ == "__main__":
    main()
