# 대사 글자마다 소리가 나는 시각 -> voice_time.gd. 글자 찍기와 연출 신호(on)가 이 시각을 따른다
# 원본 mp3 와 일레븐랩스 단어 시각이 있으면 그것을, 없으면 말소리 구간에 글자를 나눠 넣는다
import json,glob,re,sys,os
import numpy as np
sys.path.insert(0,'tools'); import voice_level as V
SR=V.SR
W={}
for f in glob.glob('/tmp/claude-tool-results/*/*.txt'):
    try: d=json.load(open(f))
    except Exception: continue
    for m in (d.get('media') or []) if isinstance(d,dict) else []:
        if m.get('words'): W[m['prompt']]=m['words']
raw={}
for c in json.load(open('/tmp/old_lines.json')):
    for l in c['lines']:
        if l['id'].startswith('intro_'): raw[l['text']]=f'/home/claude/vraw/{l["id"]}.mp3'
story=open('story.gd').read(); T={}
for sc,body in re.findall(r'^"(\w+)": \[\n(.*?)^\],',story,re.S|re.M):
    if sc:
        for i,l in enumerate(re.findall(r'^\t\["\w*", "(.*?)"[,\]]',body,re.M)): T[f'{sc}_{i:03d}']=l
for sc,body in re.findall(r'^"(again\w*)": \[(.*)\],$',story,re.M):
    for i,l in enumerate(re.findall(r'\["\w+", "(.*?)"\]',body)): T[f'{sc}_{i:03d}']=l
def mapper(x): # 원본 시각 -> 다듬은 뒤 시각 (voice_level 의 trim, tight 와 같은 계산)
    r,n=V.frames(x); d=20*np.log10(r); i=np.where(d>max(d.max()-42,-62))[0]; a=max(0,i[0]*n-int(.05*SR)); b=min(len(x),(i[-1]+1)*n+int(.14*SR)); y=V.trim(x)
    r,n=V.frames(y); q=20*np.log10(r)<max(20*np.log10(r).max()-44,-66); keep=np.ones(len(y),bool); i=0; mx=.5
    while i<len(q):
        j=i
        while j<len(q) and q[j]: j+=1
        if (j-i)*n>mx*SR: keep[i*n+int(mx*SR/2):j*n-int(mx*SR/2)]=False
        i=max(j,i+1)
    c=np.concatenate([[0],np.cumsum(keep)]); return lambda t: c[int(np.clip(t*SR-a,0,len(y)))]/SR
lines={l['id']:l['text'] for c in json.load(open('voice/lines.json')) for l in c['lines']}
P=lambda s:[i for i,ch in enumerate(s) if ch not in ' .,!?\'"()']
out={}; exact=0
for k,s in T.items():
    if not os.path.exists(f'voice/{k}.ogg'): continue
    dry=f'tools/ring_dry/{k}.ogg'; rg=os.path.exists(dry); y=V.load(dry if rg else f'voice/{k}.ogg'); L=len(y)/SR; idx=P(s); tag=lines.get(k,''); t=[None]*len(s)
    src=f'/home/claude/vraw2/{k}.mp3' if os.path.exists(f'/home/claude/vraw2/{k}.mp3') else raw.get(tag,'')
    if idx and tag in W and os.path.exists(src):
        m=mapper(V.load(src)); ws=[w for w in W[tag] if w.get('type')=='word']; seq=[]; dep=0
        for w in ws:
            tx=w['text']
            if '[' in tx: dep=1
            if not dep:
                q=P(tx); 
                for j,p in enumerate(q): seq.append((tx[p],m(w['start']+(w['end']-w['start'])*j/max(1,len(q)))))
            if ']' in tx: dep=0
        body=[s[i] for i in idx]; o=''.join(c for c,_ in seq); q=o and ''.join(body).find(o)
        if o and q>=0: # 태그로만 소리 낸 앞부분(쿨럭 같은 말)은 처음으로
            for j,i in enumerate(idx): t[i]=0.0 if j<q else (seq[j-q][1] if j-q<len(seq) else None)
            exact+=1
    if idx and t[idx[0]] is None: # 말소리 구간에 고르게
        r,n=V.frames(y); d=20*np.log10(r); g=(d>d.max()-26).astype(float)+1e-4; c=np.cumsum(g)/g.sum(); ct=np.arange(1,len(c)+1)*n/SR
        for j,i in enumerate(idx): t[i]=float(np.interp(j/len(idx),c,ct))
    last=0.0
    for i in range(len(s)):
        if t[i] is None: t[i]=last+(.03 if idx else L/len(s)*.7)
        t[i]=last=max(last,min(float(t[i]),L))
    out[k]=[v+.35 for v in t] if rg else t # 반지 목소리는 앞에 울림이 .35초 붙는다(voice_ring.py)
open('voice_time.gd','w').write('extends RefCounted\n# tools/voice_time.py 가 만든다. 글자마다 소리가 나는 시각(1/100초)\nconst T := {\n'+',\n'.join(f'"{k}": {[round(v*100) for v in t]}' for k,t in out.items())+'\n}\n')
print(len(out),'줄, 단어 시각 있음',exact,'| 목소리 없는 줄',[k for k in T if k not in out])
