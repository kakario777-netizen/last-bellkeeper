# 일레븐랩스 효과음(tools/sfx_raw/*.mp3)을 다듬어 sfx/*.ogg 로. 원본이 아직 없는 이름은 옛 소리를 그대로 둔다. 실행: python3 tools/sfx_eleven.py
# 크기는 사람 귀에 들리는 크기(A 가중)로 맞춘다. 옛 소리는 저음 덩어리라 숫자는 커도 먹먹했다.
import os,re,subprocess,glob,json,numpy as np
from scipy.signal import butter,sosfiltfilt
SR=44100; R='tools/sfx_raw/'
def load(n): return np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',R+n+'.mp3','-ac','1','-ar',str(SR),'-f','f32le','-'],capture_output=True).stdout,np.float32).astype(float)
def band(x,lo,hi): return sosfiltfilt(butter(1,hi,fs=SR,output='sos'),sosfiltfilt(butter(2,lo,'high',fs=SR,output='sos'),x))
def ear(x): # 귀에 들리는 크기: 가장 큰 50ms
    f=np.fft.rfftfreq(len(x),1/SR); f2=f*f; a=(12194**2*f2*f2)/((f2+20.6**2)*np.sqrt((f2+107.7**2)*(f2+737.9**2))*(f2+12194**2))*1.2589
    y=np.fft.irfft(np.fft.rfft(x)*a,len(x)); w=int(.05*SR); return 10*np.log10(max(1e-12,np.convolve(y*y,np.ones(w)/w,'same').max()))
def cook(spec,db,lo,hi,mx):
    out=np.zeros(0)
    for p in spec.split('+'): # a+b 겹치기, *크기 ~빠르기(낮으면 낮은 소리) @늦게(초)
        n=re.match(r'\w+',p)[0]; o={a:float(v) for a,v in re.findall(r'([*~@])([\d.]+)',p)}
        x=band(load(n),lo,hi); s=o.get('~',1)
        if s!=1: x=np.interp(np.arange(int(len(x)/s))*s,np.arange(len(x)),x)
        a=np.abs(x); x=x[max(0,np.argmax(a>a.max()*.08)-130):]; x=x/np.abs(x).max()*o.get('*',1); x=np.concatenate([np.zeros(int(o.get('@',0)*SR)),x])
        y=np.zeros(max(len(out),len(x))); y[:len(out)]+=out; y[:len(x)]+=x; out=y
    x=out[:int(mx*SR)]; a=np.abs(x); e=np.convolve(a,np.ones(441)/441,'same'); x=x[:len(x)-np.argmax(e[::-1]>e.max()*.012)] # 뒤쪽 빈 곳 자르기
    n=min(len(x),int(.05*SR)); x[-n:]*=np.linspace(1,0,n); x[:40]*=np.linspace(0,1,40)
    x*=10**((db-ear(x))/20); k=.8; return np.where(np.abs(x)>k,np.sign(x)*(k+(1-k)*np.tanh((np.abs(x)-k)/(1-k))*.7),x)
def save(name,x,q=4): subprocess.run(['ffmpeg','-v','error','-y','-f','s16le','-ar',str(SR),'-ac','1','-i','-','-c:a','libvorbis','-q:a',str(q),'sfx/'+name+'.ogg'],input=(np.clip(x,-.97,.97)*32767).astype('<i2').tobytes(),check=True)
# 이름: (귀 크기 dB, 저음 자르기, 고음 자르기, 최대 길이, [후보])
P=dict(
 punch=(-21,170,6500,.3,['punch2+claw~1.1*.45','cloth+punch2~.85*.45','punch2~.88+claw*.6','punch1']), blade=(-20,170,6500,.35,['blade1','blade2','blade1~.9+blade2*.4']),
 bone=(-20,170,6500,.35,['bone','bone~.9+cloth*.4']), clink=(-21,250,5500,.4,['clink','clink~.9']), squish=(-20,150,6000,.45,['jelly','slimecut','jelly~.88']),
 heavy=(-18,120,6000,.5,['power~.85+claw~.75*.7','power~.92+cloth~.75*.7','mallet','axe']), crit=(-17,120,6500,.5,['crit+power~.9*.6','power+bone*.6']),
 soft=(-24,120,5000,.35,['pat','cloth~.85']), hurt=(-19,150,5500,.35,['claw','cloth~.8+claw~1.1*.6','claw~.88']), dummy=(-23,150,5000,.45,['straw~.85+pat*.8']),
 swing=(-28,250,5000,.35,['swing1','swing2']), miss=(-28,200,5000,.4,['dodge','dodge~1.12']),
 step=(-29,120,4000,.3,['step1','step2','step1~.92','step2~1.1']), step_wood=(-29,120,3500,.3,['stepwood','stepwood~1.1','stepwood~.92']), grass=(-31,200,4500,.45,['grass','grass~.88']), slide=(-26,150,4500,.9,['drag']),
 v_slime=(-24,130,5000,.8,['v_slime','v_slime~1.12']), d_slime=(-21,150,5500,.7,['d_slime']), v_rat=(-26,300,4500,.6,['v_rat','v_rat~.9']), d_rat=(-25,300,4500,.6,['d_rat~.92']),
 v_bat=(-26,150,4500,.8,['v_bat','v_bat~1.12']), d_bat=(-23,150,4500,.7,['d_bat']), v_shroom=(-26,150,4500,.7,['v_shroom','v_shroom~.88']), d_shroom=(-24,150,4500,.6,['d_shroom~.85']),
 v_skel=(-24,200,5000,.6,['v_skel','v_skel~.9']), d_skel=(-21,150,5500,.8,['d_skel']), v_wisp=(-28,150,4000,.7,['v_wisp','v_wisp~1.12']), d_wisp=(-25,150,4500,.7,['d_wisp']),
 v_frog=(-23,150,3500,.6,['v_frog~.8','v_frog~.7']), d_frog=(-22,120,4000,.7,['d_frog']), v_acorn=(-26,250,5000,.7,['v_acorn','v_acorn~.88']), d_acorn=(-23,200,5500,.6,['d_acorn~.85']),
 v_snail=(-24,120,4000,.9,['v_snail']), d_snail=(-21,130,5500,.8,['d_snail~.8']), v_shaman=(-24,150,4000,.9,['v_shaman','v_shaman~.9']), d_shaman=(-23,130,3500,.9,['d_shaman']),
 v_ghost=(-25,130,3500,1,['v_ghost~.9','v_ghost~.8']), d_ghost=(-26,150,2800,1.1,['d_ghost~.7']), v_knight=(-24,200,5000,.6,['v_knight','v_knight~.88']), d_knight=(-21,150,5500,1,['d_knight']),
 v_mimic=(-22,150,5000,.8,['v_mimic','v_mimic~.9']), d_mimic=(-20,120,5500,1,['d_mimic']), v_man=(-24,120,4500,.8,['v_man','v_man~.95']), d_man=(-22,120,4500,1,['d_man']), v_woman=(-24,150,4500,.8,['v_woman','v_woman~.95']), d_woman=(-22,150,4500,1,['d_woman']),
 v_boss=(-19,80,3500,1.2,['v_boss~.9']), d_boss=(-17,80,4000,1.9,['d_boss~.9']),
 cast=(-26,150,4500,.8,['cast~.5']), fire=(-21,120,5000,1.1,['fire','fire~.9']), dark=(-23,100,4000,1,['dark~.5']), frost=(-21,200,3800,1,['frost']), bolt=(-16,90,5500,1.5,['bolt']),
 arrow=(-24,200,5500,.35,['arrow']), tongue=(-24,200,4500,.35,['tongue']), throw=(-27,150,4500,.3,['throw']), boom=(-14,70,4500,1.5,['boom','boom~.88']),
 potion=(-22,150,5000,1,['potion']), heal=(-25,150,4500,1.6,['heal']), eat=(-23,200,5000,1,['eat']), scroll=(-25,200,5000,.9,['scroll']), smoke=(-24,150,4500,1,['smoke']), time=(-21,100,4000,1.6,['time~.8+bowl*.5']), blink=(-23,150,4500,.9,['blink']),
 coin=(-27,300,6000,.4,['coin1~.8','coin2~.85','coin1~.72']), pick=(-26,200,5000,.6,['pick']), equip=(-22,150,3500,1,['equip']), chest=(-21,120,5000,1.4,['chest']), shrine=(-23,120,3500,1.6,['shrine~.4+bowl~1.2*.3']), level=(-22,120,4500,1.6,['level']), good=(-25,150,4000,1.2,['good']), bad=(-24,120,3500,1.3,['bad']),
 door=(-23,120,4500,1.2,['door']), crack=(-18,100,5500,1.4,['crack']), stairs=(-25,120,4000,1.6,['stairs']), spike=(-21,200,5500,.4,['spike','spike~.9']), rock=(-17,90,5000,1.4,['rock','rock~.88']), curse=(-21,100,3500,1.5,['curse']),
 web=(-23,150,4500,.8,['web']), alarm=(-22,200,4000,1.6,['alarm~.5']), flame=(-19,100,5000,1.5,['flame']), gas=(-25,150,4500,1.5,['gas']), fall=(-19,110,5000,1.9,['boards']), alert=(-26,120,3500,.5,['pluck']), night=(-22,80,3000,2.7,['gong+bowl*.3']), fuse=(-26,200,5000,.9,['fuse']),
 dead=(-21,90,3500,2.7,['bell~.85']), tap=(-29,250,5000,.15,['click','click~.9']), open=(-29,150,4500,.55,['book']), no=(-27,130,3500,.35,['knock']), page=(-29,200,5000,.4,['page']), buy=(-24,200,5500,.9,['buy']),
 slash=(-18,120,3500,.9,['slash~.8+claw*.4']), stab=(-17,120,6000,.8,['stab+blade1*.4']), collapse=(-20,100,4500,1,['collapse']), ring=(-22,120,3000,2.4,['bowl~.85']), whoosh=(-22,130,3000,2.8,['shaft']), thud=(-19,90,3500,.7,['collapse~.8']), slam=(-15,80,5000,1.6,['crash']),
 rage=(-19,100,4000,1.3,['drum']), revive=(-22,150,4500,2.6,['revive']), mug=(-21,150,5500,.9,['mug']), anvil=(-24,250,4500,1,['anvil','anvil~.94']), block=(-20,200,5000,.8,['block','block~.92']))
if __name__=='__main__':
    N=json.loads(re.search(r'\{.*\}',open('sfx_index.gd').read())[0]); wait=[]; new=0
    # 거의 안 들리게 나온 원본은 못 쓴다
    ok={os.path.basename(f)[:-4] for f in glob.glob(R+'*.mp3') if not os.path.basename(f).startswith('a_') and np.abs(load(os.path.basename(f)[:-4])).max()>.03}
    for n,(db,lo,hi,mx,l) in P.items():
        l=[s for s in l if all(t in ok for t in re.findall(r'(?:^|\+)([a-z_]+\d?)',s))]
        if not l: wait.append(n); continue
        for f in glob.glob('sfx/'+n+'_[0-9].ogg'): os.remove(f)
        for i,s in enumerate(l): save(f'{n}_{i}',cook(s,db,lo,hi,mx)); new+=1
        N[n]=len(l)
    for f in glob.glob(R+'a_*.mp3'): # 바닥에 깔리는 소리: 끝과 처음을 겹쳐 이음매 없이
        n=os.path.basename(f)[:-4]; hi=dict(a_wind=900,a_deep=1200,a_drops=3500).get(n,4000); x=band(load(n),60,hi); k=int(SR*.8); t=np.linspace(0,1,k); y=x[:-k].copy(); y[:k]=x[:k]*np.sqrt(t)+x[-k:]*np.sqrt(1-t)
        db=dict(a_wind=-33,a_drops=-36,a_deep=-33,a_fire=-32,a_rain=-31,a_night=-38,a_market=-35,a_tavern=-35,a_forest=-37)[n]; y*=10**((db-10*np.log10((y*y).mean()))/20); save(n,np.clip(y,-.7,.7),3); new+=1
    open('sfx_index.gd','w').write('extends RefCounted\n# tools/sfx_eleven.py 가 만든다\nconst N := '+json.dumps(N)+'\n'); print('새로 만든 파일',new,'| 아직 옛 소리:',' '.join(wait))
