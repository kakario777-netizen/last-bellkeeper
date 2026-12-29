# [지금은 안 씀 -> tools/sfx_eleven.py] # 무료(CC0) 효과음 고르기·다듬기 -> sfx/*.ogg + sfx_index.gd
# [지금은 안 씀 -> tools/sfx_eleven.py] # 원본: github.com/Robj1925/free-sfx-library (Kenney, rubberduck, Micro Pack 등 모두 CC0). 인자 = 받은 폴더의 sounds 경로
# [지금은 안 씀 -> tools/sfx_eleven.py] import sys,os,glob,subprocess,wave,numpy as np
from scipy.signal import butter,sosfilt
R=sys.argv[1].rstrip('/')+'/'; L=R+'lavender-cc0-sounds/'; SR=44100
D=dict(c='80-CC0-creature-SFX/',C='80-CC0-creature-sfx-2/',R='80-CC0-RPG-SFX/',W='40-cc0-water-splash-slime-sfx/',S='100-CC0-SFX/',B='75-cc0-breaking-falling-hit-sfx/',K='kenney_rpgaudio/',I='kenney_impactsounds/',J='kenney_musicjingles/',O='Micro Pack - Organic Wooshes/',T='50-CC0-retro-synth-SFX/',M='100-CC0-wood-metal-SFX/')
def load(ref):
    k,n=ref.split(':'); f=[p for p in glob.glob(glob.escape(L+D[k])+'**/*',recursive=True) if os.path.basename(p).rsplit('.',1)[0].replace('bfh1_','')==n]
    assert f,ref
    return np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',f[0],'-ac','1','-ar',str(SR),'-f','f32le','-'],capture_output=True).stdout,np.float32).copy()
def lp(x,f,o=2): return sosfilt(butter(o,f,fs=SR,output='sos'),x)
def cook(spec,db,cut,mx):
    out=np.zeros(0,np.float32)
    for part in spec.split('+'): # a+b 겹치기, @0.1 늦게, *0.5 작게, ~0.8 느리게(낮게)
        g=1.0; dl=0.0; sp=1.0
        while part[-1] in '0123456789.' and any(ch in part.split(':',1)[1] for ch in '@*~'):
            i=max(part.rfind(c) for c in '@*~'); v=float(part[i+1:]); 
            if part[i]=='@': dl=v
            elif part[i]=='*': g=v
            else: sp=v
            part=part[:i]
        x=load(part)
        if sp!=1: n=int(len(x)/sp); x=np.interp(np.arange(n)*sp,np.arange(len(x)),x)
        a=np.abs(x); on=np.argmax(a>a.max()*.04); x=x[max(0,on-60):]; x=x/max(1e-6,np.abs(x).max())*g
        x=np.concatenate([np.zeros(int(dl*SR)),x]); n=max(len(out),len(x)); y=np.zeros(n); y[:len(out)]+=out; y[:len(x)]+=x; out=y
    x=lp(out,cut); x=x[:int(mx*SR)]
    n=min(len(x),int(.06*SR)); x[-n:]*=np.linspace(1,0,n)
    w=int(.05*SR); r=np.sqrt(np.convolve(x**2,np.ones(w)/w,'same').max()); x=x*10**((db-r_ref(r))/20)
    p=np.abs(x).max(); return x*min(1,.84/p)
def r_ref(r): return 20*np.log10(max(r,1e-6))
def save(name,x,q=4):
    raw=(np.clip(x,-1,1)*32767).astype('<i2').tobytes()
    subprocess.run(['ffmpeg','-v','error','-y','-f','s16le','-ar',str(SR),'-ac','1','-i','-','-c:a','libvorbis','-q:a',str(q),'sfx/'+name+'.ogg'],input=raw,check=True)
# 이름: (크기 dB, 고음 자르는 곳 Hz, 최대 길이, [후보들 — 칠 때마다 돌아가며 나온다])
P=dict(
 step=(-27,3500,.4,['K:footstep0%d'%i for i in(0,1,3,4,8)]), grass=(-28,3500,.5,['I:footstep_grass_00%d'%i for i in(0,1,2)]), slide=(-24,4500,.6,['O:Swish 3+K:cloth1*0.5']),
 swing=(-25,5000,.4,['O:Swish 1','O:Swish 5','O:Classic Swish 1']), miss=(-26,5000,.4,['O:Swish 4','O:Gentle Swish']),
 punch=(-16,5000,.4,['I:impactPunch_medium_000+S:hit_03*0.4','I:impactPunch_medium_001+S:hit_03*0.35','I:impactPunch_medium_003+S:hit_04*0.4']),
 blade=(-18,5500,.45,['K:chop+K:knifeSlice*0.45','K:chop~0.9+K:knifeSlice2*0.4','S:hit_03+K:drawKnife2*0.35']),
 heavy=(-15,4500,.6,['I:impactPunch_heavy_000+I:impactPlate_heavy_001*0.6','I:impactPunch_heavy_001+B:wood_hit_02','I:impactPunch_heavy_003+S:metal_03*0.4']),
 crit=(-14,5500,.6,['I:impactPunch_heavy_002+S:slam_04*0.6+K:chop*0.5','I:impactPunch_heavy_004+S:slam_06*0.5']),
 soft=(-20,4000,.4,['I:impactSoft_heavy_000+I:impactGeneric_light_002*0.6','I:impactSoft_heavy_001+I:impactGeneric_light_000*0.6']),
 hurt=(-16,4000,.5,['I:impactPunch_medium_002+c:grunt_05*0.45','I:impactPunch_medium_004+C:human_05*0.4','I:impactSoft_heavy_002+C:human_07*0.4']),
 block=(-17,4500,.7,['I:impactPlate_medium_000+I:impactMetal_medium_000*0.6','I:impactPlate_medium_001+I:impactMetal_medium_003*0.6']),
 dead=(-15,3500,2.4,['S:gong_02~0.7+I:impactSoft_heavy_001+I:impactBell_heavy_001~0.6*0.6']),
 # 괴물 목소리 v_, 쓰러질 때 d_
 v_slime=(-22,4000,.6,['C:slime_08','C:slime_02','W:slime_16']), d_slime=(-19,4000,.8,['W:slime_10','W:splash_04']),
 v_rat=(-23,3800,.5,['c:cute_04','c:cute_05','C:monster_11']), d_rat=(-21,3500,.6,['c:cute_09~0.9','c:hurt_03']),
 v_bat=(-25,3400,.45,['C:misc_18~0.9','C:misc_19','C:misc_21']), d_bat=(-22,3400,.6,['C:misc_13','c:barking_02~0.9']),
 v_shroom=(-22,3500,.8,['c:burble_01~0.8','c:burble_02~0.8']), d_shroom=(-20,3500,.8,['S:plop_02~0.7+c:breath*0.6']),
 v_skel=(-21,4500,.5,['M:wood_hit_01+M:wood_hit_05@0.09*0.8+M:wood_hit_09@0.17*0.6','M:wood_hit_02+M:wood_hit_06@0.1*0.7']), d_skel=(-18,4800,1,['M:wood_falling_01+M:wood_hit_03*0.8','M:wood_falling_05+M:wood_hit_08*0.8']),
 v_wisp=(-25,3500,.7,['C:weird_06','c:howl~1.2']), d_wisp=(-22,3500,.7,['R:spell_fire_07+C:weird_08*0.5']),
 v_frog=(-20,3000,.7,['c:burp_01~0.9','c:burp_02~0.95','C:misc_15~0.7']), d_frog=(-19,3000,.8,['c:burp_01~0.65','W:bubble_02+c:burp_02~0.7*0.7']),
 v_acorn=(-22,3500,.6,['c:cute_01','c:cute_07','c:cute_10']), d_acorn=(-20,4000,.5,['M:wood_cracking_03+S:plop_01','M:wood_cracking_02+S:plop_02']),
 v_snail=(-21,3500,.8,['R:item_stone_01','C:slime_07~0.6']), d_snail=(-18,4000,1.1,['B:rock_falling_01+W:slime_04*0.5']),
 v_shaman=(-21,3000,.8,['c:troll_02','c:troll_03']), d_shaman=(-20,3000,.9,['c:troll_01~0.8','c:troll_02~0.75']),
 v_ghost=(-22,2800,1.1,['c:ooh~0.7','c:howl~0.75']), d_ghost=(-21,2800,1.3,['c:ooh~0.5','c:howl~0.55']),
 v_knight=(-20,4500,.7,['S:metal_03+S:metal_09*0.5','I:impactPlate_light_000+S:metal_07*0.5']), d_knight=(-17,4500,1.3,['B:metal_falling_01+I:impactPlate_heavy_002*0.7']),
 v_mimic=(-20,4000,.7,['K:creak3+c:eat_02@0.1','K:creak2*0.7+S:wooden_01@0.15']), d_mimic=(-17,4500,.9,['M:wood_breaking_01+B:wood_falling_01*0.7']),
 v_man=(-22,3500,.7,['c:grunt_05','C:human_02','C:human_06']), d_man=(-19,3000,1,['c:grunt_01~0.9','C:grunt_07']),
 v_boss=(-16,3000,1.4,['C:roar_04~0.8','R:creature_roar_03~0.8']), d_boss=(-15,3000,1.8,['C:roar_05~0.7+I:impactPunch_heavy_000']),
 # 마법·물건
 cast=(-24,4000,.6,['O:Twirl Smol 3~1.2+c:weird_01*0.2']), fire=(-19,3600,1,['R:spell_fire_05','R:spell_fire_07+R:spell_fire_06*0.4']), dark=(-20,3500,.8,['C:weird_07~0.7+O:Swish 2*0.6']),
 frost=(-18,5000,.9,['I:impactGlass_heavy_004+I:impactGlass_medium_004+I:impactGlass_light_000@0.07*0.6+B:glass_hit_01*0.2']), bolt=(-14,5000,1.1,['S:explosion~0.8+B:hit_03*0.6+B:rock_breaking_01*0.3']),
 arrow=(-22,5000,.4,['O:Classic Swish 2+S:switch_01*0.5']), tongue=(-21,3500,.5,['C:slime_07+O:Swish 4*0.6']), throw=(-25,4500,.4,['O:Swish 2']),
 boom=(-12,3500,1.3,['S:explosion+T:retro_explosion_02*0.5+I:impactPunch_heavy_000','S:explosion~0.85+T:retro_explosion_04*0.45']),
 potion=(-20,3500,.9,['W:bubble_01+W:bubble_02@0.22+S:plop_02@0.45*0.7']), heal=(-24,3500,1.4,['J:jingles_PIZZI03']), eat=(-20,4500,.9,['c:eat_02+c:eat_02@0.25~1.1+c:eat_02@0.5~0.95']),
 scroll=(-22,5000,.7,['K:bookFlip2+K:bookOpen','K:bookFlip3+K:bookPlace2*0.6']), smoke=(-20,3500,.9,['R:spell_fire_07~0.8+c:breath*0.7']), time=(-20,3000,1.6,['I:impactBell_heavy_000~0.7']), blink=(-20,3500,.8,['O:Twirl Smol 4+C:weird_08*0.4']),
 coin=(-23,4800,.5,['R:item_coins_02','R:item_coins_01','R:item_coins_03']), pick=(-22,4000,.5,['K:handleSmallLeather+R:item_gem_01*0.6','K:dropLeather+R:item_gem_01*0.6']), equip=(-19,4500,.8,['K:drawKnife3+K:dropLeather*0.7','S:metal_03+K:cloth2*0.7']),
 chest=(-18,4500,1,['K:metalClick*0.4+K:creak3@0.08+S:wooded_box_open@0.15']), shrine=(-19,2800,1.8,['I:impactBell_heavy_001~0.75']), level=(-19,4500,1.6,['J:jingles_STEEL07']), good=(-22,4000,1.4,['J:jingles_STEEL10']), bad=(-21,3000,1.2,['J:jingles_HIT11~0.8']),
 door=(-20,3500,.8,['K:doorOpen_1','K:doorClose_4+K:creak3*0.4']), crack=(-15,4500,1.1,['B:rock_breaking_01+I:impactMining_001']), stairs=(-21,3000,1.3,['I:footstep_wood_000+I:footstep_concrete_000@0.22+I:footstep_wood_001@0.44+I:footstep_concrete_003@0.66+K:footstep03@0.88*0.7']),
 # 함정
 spike=(-17,4800,.6,['S:metal_03+K:drawKnife2*0.7','I:impactMetal_medium_000+K:drawKnife3*0.8']), rock=(-14,4000,1.1,['B:rock_falling_01+I:impactMining_000','B:rock_breaking_01~0.9+I:impactMining_002']), curse=(-18,2500,1.5,['c:monster_07~0.8+C:weird_07~0.5*0.6']),
 web=(-19,3500,.7,['W:slime_09+W:slime_15*0.6']), alarm=(-19,3800,1.5,['I:impactBell_heavy_002~1.5+I:impactBell_heavy_002~1.5@0.22+I:impactBell_heavy_002~1.5@0.44']), flame=(-16,4000,1.8,['R:spell_fire_04+R:spell_fire_05*0.8']), gas=(-22,4000,1.2,['O:Twirl Smol 5*0.7+S:other_05~0.6*0.5']), fall=(-17,3500,1.6,['M:wood_breaking_02+O:Twirl 1*0.7+I:impactPunch_heavy_001@1.1']),
 alert=(-23,3500,.5,['J:jingles_HIT13']), night=(-17,2200,2.4,['S:gong_02~0.55+I:impactBell_heavy_001~0.5*0.6']), fuse=(-24,4500,.9,['R:spell_fire_06*0.7']),
 # 화면
 tap=(-26,4000,.2,['K:bookPlace3','K:bookPlace1']), open=(-25,4000,.4,['K:cloth4+K:bookOpen']), no=(-24,2500,.3,['I:impactWood_medium_000']), buy=(-20,4500,.6,['R:item_coins_02+K:dropLeather*0.6']), page=(-26,4000,.4,['K:bookFlip2']),
 slash=(-13,5000,.9,['K:knifeSlice+I:impactPunch_heavy_000+K:chop']), ring=(-19,3000,2.2,['I:impactBell_heavy_000~0.6+J:jingles_STEEL03~0.7*0.35']), whoosh=(-18,2800,2.8,['O:Twirl 1~0.8']), thud=(-14,2500,.8,['I:impactPunch_heavy_000+I:impactSoft_heavy_000']))
os.makedirs('sfx',exist_ok=True)
for f in glob.glob('sfx/*.ogg'): os.remove(f)
idx={}
for n,(db,cut,mx,l) in P.items():
    for i,s in enumerate(l): save(f'{n}_{i}',cook(s,db,cut,mx))
    idx[n]=len(l)
def amb(name,path,db,cut,sec): # 끝과 처음을 겹쳐 이음매 없이 반복
    x=np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',path,'-ac','1','-ar',str(SR),'-f','f32le','-'],capture_output=True).stdout,np.float32).astype(float)
    x=lp(x,cut,4); x=x[:int((sec+1)*SR)]; n=min(int(1*SR),len(x)//4); k=np.linspace(0,1,n); y=x[:-n].copy(); y[:n]=x[:n]*np.sqrt(k)+x[-n:]*np.sqrt(1-k)
    y*=10**((db-r_ref(np.sqrt((y**2).mean())))/20); y=np.clip(y,-.8,.8); save(name,y,2); print(name,round(len(y)/SR,1))
E='redeclipse-ambience/'
amb('a_wind',R+E+'eerie_wind.ogg',-33,380,40); amb('a_drops',R+E+'water_drops.ogg',-36,3000,40); amb('a_deep',R+E+'ominous.ogg',-33,1200,45); amb('a_fire',R+E+'fire_loop.ogg',-30,4000,20)
amb('a_rain',glob.glob(L+D['W']+'**/loop_rain.ogg',recursive=True)[0],-30,3500,20)
open('sfx_index.gd','w').write('extends RefCounted\n# tools/make_sfx.py 가 만든다\nconst N := '+str(idx).replace("'",'"')+'\n'); print(len(idx),'종',sum(idx.values()),'개',sum(os.path.getsize(f) for f in glob.glob('sfx/*.ogg'))//1024,'KB')
