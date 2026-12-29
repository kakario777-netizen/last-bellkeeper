# 반지의 목소리: 귀가 아니라 머릿속에서 울리는 소리로. python3 tools/voice_ring.py [번호]
# 마른 원본은 tools/ring_dry/ (없으면 voice/ 에서 옮겨 둔다. 목소리를 새로 뽑으면 그 파일을 지우고 다시). 끝나면 voice_time.py 도 다시 돌릴 것
# 순서: 거꾸로 밀려오는 울림 -> 또렷한 말(양쪽 귀에 조금 다르게 겹침 + 낮은 그림자 목소리) -> 되울림과 긴 잔향
import json,os,shutil,subprocess,sys
import numpy as np
from scipy.signal import fftconvolve,butter,sosfilt
sys.path.insert(0,'tools'); import voice_level as V
SR=V.SR; LEAD=.35; TAIL=1.7; D='tools/ring_dry/'
def bp(x,lo,hi): return sosfilt(butter(2,[lo,hi],'bandpass',fs=SR,output='sos'),x)
def ir(sec,seed): # 울림의 모양: 뒤로 갈수록 어두워지는 잔향
    r=np.random.default_rng(seed); n=int(sec*SR); t=np.arange(n)/SR; w=r.standard_normal(n)
    y=bp(w,170,3800)*np.exp(-t*6.9/sec)*.6+bp(w,170,1300)*np.exp(-t*4.6/sec); k=int(.03*SR); y[:k]*=np.linspace(0,1,k); return y/np.sqrt((y**2).sum())
def low(x,semi): # 길이는 그대로, 음만 낮춘 그림자 목소리
    p=2**(semi/12); r=subprocess.run(['ffmpeg','-v','error','-f','f32le','-ar',str(SR),'-ac','1','-i','-','-af',f'asetrate={int(SR*p)},aresample={SR},atempo={1/p:.5f}','-f','f32le','-ac','1','-'],input=x.astype(np.float32).tobytes(),capture_output=True); return np.frombuffer(r.stdout,np.float32).astype(float)
def fit(x,n): return np.pad(x,(0,max(0,n-len(x))))[:n]
def sh(x,s): return np.pad(x,(int(s*SR),0))
def ring(x):
    n=len(x)+int((LEAD+TAIL)*SR); d=fit(sh(x,LEAD),n); rms=lambda y:np.sqrt((y**2).mean()); sub=fit(sh(low(x,-5),LEAD+.018),n); out=[]
    for c in (0,1):
        dry=bp(d,90,6500)*.82+fit(sh(d,(.011,.017)[c]),n)*.30+sub*.42
        src=bp(d+sub*.7,150,4200); wet=fftconvolve(src,ir(2.4,11+c))[:n]; wet=fit(sh(wet,.035),n)*rms(d)/rms(wet)
        ec=np.zeros(n)
        for k in (1,2,3,4): ec+=fit(sh(bp(d,220,2600/k**.5),(.31,.37)[c]*k),n)*.34**k*1.25
        rv=fftconvolve(d[::-1],ir(1.1,31+c))[:n][::-1]; rv=bp(rv,200,2600)*rms(d)/rms(rv) # 말보다 먼저 스며드는 울림
        y=dry+wet*.62+ec+rv*.34; k=int(.7*SR); y[-k:]*=np.linspace(1,0,k)**1.5; k=int(.08*SR); y[:k]*=np.linspace(0,1,k); out.append(y)
    return np.stack(out,1)
if __name__=='__main__':
    os.makedirs(D,exist_ok=True); only=sys.argv[1:]
    for c in json.load(open('voice/lines.json')):
        if c['who']!='v': continue
        for l in c['lines']:
            i=l['id']; f=f'voice/{i}.ogg'
            if only and i not in only: continue
            if not os.path.exists(D+i+'.ogg'): shutil.copy(f,D+i+'.ogg')
            y=ring(V.load(D+i+'.ogg')); g=10**((V.T+1.0+V.off(l['text'])*.5-V.loud(y.mean(1)))/20); y*=g; p=10**(V.PEAK/20); m=np.abs(y).max(1); q=V.limit(m,p)/np.maximum(m,1e-9); y=np.clip(y*q[:,None],-p,p)
            subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','2','-i','-','-c:a','libvorbis','-q:a','5',f],input=y.astype(np.float32).tobytes(),check=True)
            print(i,'%.1f초'%(len(y)/SR),'크기 %.1f'%V.loud(V.load(f)),'피크 %.1f'%(20*np.log10(np.abs(y).max())))
