# 목소리 크기 맞추기: python3 tools/voice_level.py 원본폴더 [장면앞글자]  -> voice/<줄>.ogg
# 말하는 부분만 재서(쉬는 곳 제외) 같은 크기로. 속삭임은 조금 작게, 외침은 조금 크게 남겨 연기를 살린다.
import sys,os,glob,json,subprocess,re
import numpy as np, pyloudnorm as pn
SR=44100; T=-19.0; PEAK=-2.0
def load(f):
    r=subprocess.run(['ffmpeg','-v','error','-i',f,'-ac','1','-ar',str(SR),'-f','f32le','-'],capture_output=True); return np.frombuffer(r.stdout,np.float32).astype(np.float64)
def frames(x,n=441*2): m=len(x)//n; return np.sqrt((x[:m*n].reshape(m,n)**2).mean(1)+1e-12),n
_k=pn.Meter(SR)
def kw(x):
    for f in _k._filters.values(): x=f.apply_filter(x)
    return x
def loud(x): # 말소리 부분만의 크기(LUFS 눈금)
    y=kw(x); r,n=frames(y); d=20*np.log10(r); g=d>d.max()-22; return -0.691+10*np.log10((r[g]**2).mean())
def trim(x): # 앞뒤 빈 곳 자르기
    r,n=frames(x); d=20*np.log10(r); i=np.where(d>max(d.max()-42,-62))[0]
    a=max(0,i[0]*n-int(.05*SR)); b=min(len(x),(i[-1]+1)*n+int(.14*SR)); x=x[a:b].copy()
    k=int(.012*SR); x[:k]*=np.linspace(0,1,k); k=int(.05*SR); x[-k:]*=np.linspace(1,0,k); return x
def tight(x,mx=.5): # 말 사이 완전히 빈 곳이 너무 길면 mx 초로 줄인다(숨소리는 남는다)
    r,n=frames(x); q=20*np.log10(r)<max(20*np.log10(r).max()-44,-66); keep=np.ones(len(x),bool); i=0
    while i<len(q):
        j=i
        while j<len(q) and q[j]: j+=1
        if (j-i)*n>mx*SR: a=i*n+int(mx*SR/2); b=j*n-int(mx*SR/2); k=int(.01*SR); x[a-k:a]*=np.linspace(1,0,k); x[b:b+k]*=np.linspace(0,1,k); keep[a:b]=False
        i=max(j,i+1)
    return x[keep]
def off(t): # 연기에 따라 남겨 둘 차이(dB)
    if '[shouting]' in t or '[loud]' in t: return 1.5
    if '[very weak voice]' in t: return -2.5
    if '[whispers]' in t: return -2.0
    if '[weak voice]' in t: return -1.5
    return 0.0
def limit(x,p): # 튀는 소리만 부드럽게 누르기
    from scipy.ndimage import minimum_filter1d,uniform_filter1d
    g=np.minimum(1,p/np.maximum(np.abs(x),1e-9)); w=int(.006*SR); g=uniform_filter1d(minimum_filter1d(g,w*2+1),w); return np.clip(x*g,-p,p)
if __name__=='__main__':
    src=sys.argv[1]; pre=sys.argv[2] if len(sys.argv)>2 else ''; out='voice'; rows=[]
    for c in json.load(open('voice/lines.json')):
        for l in c['lines']:
            f=f'{src}/{l["id"]}.mp3'
            if not l['id'].startswith(pre) or not os.path.exists(f): continue
            x=tight(trim(load(f))); a=loud(x); want=T+off(l['text']); y=x*10**((want-a)/20)
            pk0=20*np.log10(np.abs(y).max()); y=limit(y,10**(PEAK/20))
            for _ in range(2): y=limit(y*10**((want-loud(y))/20),10**(PEAK/20))
            subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','1','-i','-','-c:a','libvorbis','-q:a','4',f'{out}/{l["id"]}.ogg'],input=y.astype(np.float32).tobytes(),check=True)
            z=load(f'{out}/{l["id"]}.ogg'); r,_=frames(x); fl=20*np.log10(np.percentile(r,5))+want-a
            rows.append((c['who'],l['id'],a,loud(z),want,pk0,20*np.log10(np.abs(z).max()),len(z)/SR,fl))
    for w in dict.fromkeys(r[0] for r in rows):
        q=[r for r in rows if r[0]==w]; A=[r[2] for r in q]; B=[r[3]-r[4] for r in q]
        print(f'{w:7}{len(q):3}줄 전 {min(A):6.1f}~{max(A):6.1f}  평균 {np.mean(A):6.1f} | 뒤 목표와 차이 {min(B):+.2f}~{max(B):+.2f}')
    A=[r[2] for r in rows]; print('전체 전 벌어짐 %.1f dB, 길이 합 %.0f초, 최고 피크 %.1f'%(max(A)-min(A),sum(r[7] for r in rows),max(r[6] for r in rows)))
    print('많이 눌린 줄',[(r[1],round(r[5],1)) for r in rows if r[5]>2.5]); print('바닥 잡음 큰 줄',[(r[1],round(r[8])) for r in rows if r[8]>-48])
