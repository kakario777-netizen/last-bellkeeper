# 배경음악 다듬기: python3 tools/music_level.py 원본폴더 -> music/<이름>.ogg
# 크기를 똑같이 맞추고, 유난히 커지는 대목만 천천히 눌러 잔잔하게, 끝과 처음을 겹쳐 끊김 없이 돌게 한다.
import sys,glob,re,subprocess
import numpy as np, pyloudnorm as pn
from scipy.ndimage import gaussian_filter1d
SR=44100; T=-16.0; X=3.5; ONCE=['dead']
M=pn.Meter(SR)
for f in sorted(glob.glob(sys.argv[1]+'/*.mp3')):
    n=re.search(r'(?:^|-|/)([a-z]+[12]?)(?:_{2,}.*)?\.mp3$',f)
    if not n: print('?',f); continue
    n=n[1]; r=subprocess.run(['ffmpeg','-v','error','-i',f,'-ar',str(SR),'-ac','2','-f','f32le','-'],capture_output=True); x=np.frombuffer(r.stdout,np.float32).reshape(-1,2).astype(float)
    H=4410; k=len(x)//H; e=np.sqrt((x[:k*H]**2).reshape(k,-1).mean(1)); db=20*np.log10(e+1e-9); a=np.where(db>-48)[0]; x=x[a[0]*H:(a[-1]+1)*H]; db=db[a[0]:a[-1]+1]
    s=gaussian_filter1d(10**(db/10),30,mode='nearest'); s=10*np.log10(s); g=-np.maximum(0,s-np.median(s)-1)*.6 # 6초쯤 묶어 본 크기
    x*=(10**(np.interp(np.arange(len(x)),np.arange(len(g))*H+H/2,g)/20))[:,None]
    if n in ONCE: k=int(2.5*SR); x[-k:]*=np.linspace(1,0,k)[:,None]
    else:
        k=int(X*SR); t=np.linspace(0,np.pi/2,k)[:,None]; h=x[:k]*np.sin(t)+x[-k:]*np.cos(t); x=np.concatenate([h,x[k:-k]])
    x*=10**((T-M.integrated_loudness(x))/20); p=np.abs(x).max(); x*=min(1,.84/p)
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','2','-i','-','-map_metadata','-1','-c:a','libvorbis','-q:a','2',f'music/{n}.ogg'],input=x.astype(np.float32).tobytes(),check=True)
    j=np.concatenate([x[-SR//2:],x[:SR//2]]); q=np.sqrt((j.reshape(-1,2)[:SR//441*441].reshape(-1,441*2)**2).mean(1))
    w=[M.integrated_loudness(x[i:i+SR*8]) for i in range(0,len(x)-SR*8,SR*4)]
    print(f'{n:9}{len(x)/SR:5.0f}초 {M.integrated_loudness(x):6.1f} LUFS 벌어짐 {max(w)-np.percentile(w,10):.1f} 이음새 흔들림 {20*np.log10(q.max()/np.median(q)):.1f}dB')
