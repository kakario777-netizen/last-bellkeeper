# 고른 그림 -> art/px + px_index.gd  (늘이거나 줄이지 않음)
import json,os
from PIL import Image,ImageDraw
O='pixellab/out/'; DST='art/px/'; os.makedirs(DST,exist_ok=True)
chars={};img={}
rd=lambda p:Image.open(p).convert('RGBA')
# 캐릭터: 서 있는 그림으로 숨쉬기 3장(윗몸이 1점씩 내려앉음). 동작 그림이 나오면 바꾼다
for n,out in(('hero','hero_a0w0'),('slime','m_slime'),('rat','m_rat'),('bat','m_bat'),('skel','m_skel'),('shroom','m_shroom')):
    S=Image.new('RGBA',(96,96))
    for r,d in enumerate(('south','north','west')):
        im=rd(f'pixellab/fix/{n}/{d}.png'); b=im.getbbox(); h=b[3]-b[1]
        for k,cut in enumerate((None,b[1]+int(h*.72),b[1]+int(h*.55))):
            c=Image.new('RGBA',(32,32))
            if cut is None: c=im
            else:
                c.paste(im.crop((0,cut+1,32,32)),(0,cut+1)); c.paste(im.crop((0,0,32,cut)),(0,1))
            S.paste(c,(k*32,r*32))
    b=rd(f'pixellab/fix/{n}/south.png').getbbox()
    S.save(DST+out+'.png'); chars[out]=dict(w=32,h=32,foot=b[3],cx=(b[0]+b[2])//2,top=b[1],a=dict(idle=[0,3]))
# 스토리 사람들: 고른 후보를 그대로 쓴다(몸 가운데 = 16)
for out,src in(('thief','p_thief_2'),('archer','p_archer_3'),('guard','p_guard_2'),('mage','p_mage_2'),('leader','p_leader_3'),('recep','p_recep_1'),('smithy','p_smithy_2'),('vet','p_vet_2')):
    S=Image.new('RGBA',(96,96)); B=None
    for r,d in enumerate(('south','north','west')):
        im=rd(f'{O}{src}/{d}.png'); b=im.getbbox(); h=b[3]-b[1]; B=B or b
        for k,cut in enumerate((None,b[1]+int(h*.72),b[1]+int(h*.55))):
            c=im
            if cut is not None:
                c=Image.new('RGBA',(32,32)); c.paste(im.crop((0,cut+1,32,32)),(0,cut+1)); c.paste(im.crop((0,0,32,cut)),(0,1))
            S.paste(c,(k*32,r*32))
    S.save(DST+'m_'+out+'.png'); chars['m_'+out]=dict(w=32,h=32,foot=B[3],cx=16,top=B[1],a=dict(idle=[0,3]))
    if any(0<a<255 for a in S.getchannel('A').getdata()): print('반투명',out)
# 두 번째 몬스터 8종: 손질해 둔 시작 그림(pixellab/start)을 쓴다
for n in('wisp','frog','snail','acorn','ghost','mimic','shaman','knight'):
    S=Image.new('RGBA',(96,96)); B=None
    for r,d in enumerate(('south','north','west')):
        im=rd(f'pixellab/start/{n}_{d}.png').crop((8,10,40,42)); b=im.getbbox(); h=b[3]-b[1]; B=B or b
        for k,cut in enumerate((None,b[1]+int(h*.72),b[1]+int(h*.55))):
            c=im
            if cut is not None:
                c=Image.new('RGBA',(32,32)); c.paste(im.crop((0,cut+1,32,32)),(0,cut+1)); c.paste(im.crop((0,0,32,cut)),(0,1))
            S.paste(c,(k*32,r*32))
    S.save(DST+'m_'+n+'.png'); chars['m_'+n]=dict(w=32,h=32,foot=B[3]+(1 if n in('wisp','ghost') else 0),cx=16,top=B[1],a=dict(idle=[0,3]))
os.makedirs('art/bg',exist_ok=True)
for k,n in dict(town=2,guild=1,tavern=2,inn=1,market=1,smith=2,train=1,shrine=2,forest=1,gate=2,shallow=1,campnight=1,deep=2,cliff=2,tomb=2,rain=1).items():
    im=rd(f'{O}bg_{n and k}_{n}/img.png').convert('RGB'); px=im.load()
    g=im.convert('L'); w,h=im.size  # 위아래에 딸려 온 검은 띠를 잘라 낸다
    rows=[y for y in range(h) if max(g.crop((0,y,w,y+1)).getdata())>34]
    im=im.crop((0,rows[0],w,rows[-1]+1))
    if k=='forest':  # 팻말의 엉터리 글자를 지운다
        d=ImageDraw.Draw(im); c=im.getpixel((226,59)); d.rectangle((225,58,254,66),fill=c); d.rectangle((225,68,254,74),fill=c)
        for x in(230,241,249): d.line((x,61,x+4,61),fill=(112,72,66)); d.line((x-3,71,x+2,71),fill=(112,72,66))
    
    if k in('guild','inn','deep'): continue # tools/bg_pack.py 에서 새로 만듦
    im.save(f'art/bg/{k}.png'); print(k,im.size)
Image.open(O+'dawn_1/img.png').convert('RGB').save('art/bg/dawn.png')
# 동작: 48x48 칸, 가로 = 숨쉬기 3 + 걷기 4 + 공격 4 (+ 주인공 마법 4), 세로 = 앞 뒤 옆. 8장 중 고른 번호
E4=[1,3,5,7]
PICK=dict(
 hero=dict(walk=(E4,E4,E4),atk=([2,3,4,6],('3',[7,5,6,8]),[3,4,5,7]),cast=([1,3,4,6],[1,3,4,7],[1,3,4,6])),
 slime=dict(walk=([1,2,4,5],[1,2,3,5],[1,2,3,5]),atk=(('walk',[5,2,3,5]),('walk',[5,2,3,5]),('walk',[5,2,3,4]))),
 rat=dict(walk=(E4,E4,E4),atk=([3,4,5,7],[1,5,6,7],[3,5,6,7])),
 bat=dict(walk=([2,3,4,5],)*3,atk=([2,3,4,6],[2,3,('walk',4),('walk',5)],[2,3,4,5])),
 skel=dict(walk=(E4,E4,E4),atk=([2,3,4,6],)*3), shroom=dict(walk=(E4,E4,E4),atk=([2,3,4,6],[('walk',2),('walk',3),4,6],[2,3,4,6])),
 thief=dict(walk=(E4,E4,E4),atk=([2,3,4,5],('11',[1,3,4,5]),[1,4,5,6])), archer=dict(walk=(E4,E4,E4),atk=([1,3,5,7],('3',[1,2,3,5]),[1,3,4,5])),
 guard=dict(walk=(E4,E4,E4),atk=([1,3,4,5],('3',[1,2,3,7]),[2,4,5,6])), mage=dict(walk=(E4,E4,[1,2,8,2]),atk=([2,3,4,6],('11',[1,3,5,7]),[2,3,4,5])),
 wisp=dict(walk=(E4,E4,E4),atk=([2,4,5,6],[('walk',1),('walk',2),5,6],[2,4,5,6])),
 frog=dict(walk=([1,3,4,6],[1,2,4,5],[1,2,3,5]),atk=([1,3,4,6],[('walk',4),('walk',1),('walk',2),('walk',3)],[1,3,4,6])),
 snail=dict(walk=(E4,E4,E4),atk=([2,4,6,7],[2,4,5,6],[2,4,6,7])), acorn=dict(walk=(E4,E4,E4),atk=([2,3,4,6],[2,4,5,6],[2,3,5,6])),
 ghost=dict(walk=(E4,E4,E4),atk=([2,4,5,7],[2,4,5,7],[2,4,5,7])), mimic=dict(walk=([1,2,4,6],[1,2,4,6],[1,2,3,6]),atk=([1,2,4,5],[1,3,4,6],[1,3,5,6])),
 shaman=dict(walk=(E4,E4,E4),atk=([1,2,3,4],[('walk',2),('walk',3),('walk',5),('walk',6)],[1,2,4,6])), knight=dict(walk=(E4,E4,E4),atk=([1,3,4,6],[2,3,4,6],[1,2,4,6])),
 leader=dict(walk=(E4,E4,[1,2,3,8]),atk=([2,3,4,5],('3',[1,2,3,7]),[2,3,4,5])))
def clean(im,n,d):
    im=im.copy(); px=im.load(); on=set()
    for y in range(48):
        for x in range(48):
            r,g,b,a=px[x,y]; px[x,y]=(r,g,b,255) if a>=128 else (0,0,0,0)
            if a>=128: on.add((x,y))
    left=set(on)
    while left: # 떨어진 부스러기 지우기
        st=[left.pop()]; c=[st[0]]
        while st:
            x,y=st.pop()
            for q in((x+i,y+j) for i in(-1,0,1) for j in(-1,0,1)):
                if q in left: left.remove(q); st.append(q); c.append(q)
        if len(c)<=4:
            for x,y in c: px[x,y]=(0,0,0,0)
    if n=='slime' and d=='north': # 뒷모습에 생긴 눈을 몸 색으로 덮는다
        dk={(x,y) for x in range(48) for y in range(48) if px[x,y][3] and sum(px[x,y][:3])<330}
        while dk:
            st=[dk.pop()]; c=[st[0]]
            while st:
                x,y=st.pop()
                for q in((x+1,y),(x-1,y),(x,y+1),(x,y-1)):
                    if q in dk: dk.remove(q); st.append(q); c.append(q)
            if len(c)<14:
                for x,y in c: px[x,y]=(122,209,158,255)
    if n=='rat' and d=='north': # 귀 뒤는 털 색
        b=im.getbbox(); mid=b[1]+(b[3]-b[1])*.5
        for y in range(b[1],int(mid)):
            for x in range(48):
                r,g,bb,a=px[x,y]
                if a and r>g*1.35 and r>150: px[x,y]=(145,124,113,255) if r>220 else (118,99,92,255)
    if n=='bat' and d=='north':
        for y in range(48):
            for x in range(48):
                r,g,bb,a=px[x,y]
                if a and r>200 and g<150: px[x,y]=(112,72,176,255)
    return im
def frames(n,a,d,sel):
    var=''
    if isinstance(sel,tuple): 
        if sel[0]=='walk': a='walk'
        else: var='_'+sel[0]
        sel=sel[1]
    o=[]
    for k in sel:
        aa,kk=(k if isinstance(k,tuple) else (a,k)); o.append(clean(rd(f'{O}c_{n}_{aa}_{d}{var}/{kk}.png'),n,d))
    return o
for n,A in PICK.items():
    out='hero_a0w0' if n=='hero' else 'm_'+n; c=chars[out]; old=Image.open(DST+out+'.png'); S=Image.new('RGBA',(48*(3+4*len(A)),144)); an=dict(idle=[0,3])
    for r in range(3):
        for k in range(3): S.paste(old.crop((k*32,r*32,k*32+32,r*32+32)),(k*48+8,r*48+10))
    for i,(a,sel) in enumerate(A.items()):
        an[a]=[3+4*i,4]
        for r,d in enumerate(('south','north','west')):
            for k,f in enumerate(frames(n,a,d,sel[r])): S.paste(f,((3+4*i+k)*48,r*48))
    if n in('bat','wisp'):
        for r in range(3):
            for k,j in enumerate((3,4,5)): S.paste(S.crop((j*48,r*48,j*48+48,r*48+48)),(k*48,r*48)) # 떠 있을 때도 날갯짓
    S.save(DST+out+'.png'); chars[out]=dict(w=48,h=48,foot=c['foot']+10,cx=c['cx']+8,top=c['top']+10,a=an)
def put(name,im,crop=True):
    if crop: im=im.crop(im.getbbox())
    im.save(DST+name+'.png'); img[name]=[im.width,im.height]
P=dict(chest='chest2_1',chest_open='chest2_open_2',crate='crate2_3',barrel='barrel_2',pot='pot_3',bones='bones_2',grass='grass_3',shroomlet='shroomlet_2',fire0='fire0_3',shrine='shrine_3',coin='coin_2',potion='potion_3',scroll='scroll_3',
 bookshelf='bookshelf_3',table='table_3',key='key_3',shop='shop_1',altar='altar_2',corpse='corpse_3',well='well_2',crow='crow_1',coffin='coffin_2',mush='mush_2',gamble='gamble_1',cage='cage_2',
 i_fire='i_fire_1',i_frost='i_frost_1',i_smash='i_smash_1',i_bolt='i_bolt_1',i_heal='i_heal_1',i_time='i_time_1',i_blink='i_blink_1',i_atk='i_atk_1',i_poison='i_poison_1',i_dark='i_dark_1',i_soul='i_soul_1',i_foot='i_foot_1',i_fist='i_fist_2',i_def='i_def2_1',i_weak='i_weak2_1',
 i_map='i_map_1',i_bomb='i_bomb_2',i_smoke='i_smoke_4',i_bread='i_bread_2',i_web='i_web_2',t_clover='t_clover_2',t_fang='t_fang_2',t_boots='t_boots_2',t_socks='t_socks_2',t_thorn='t_thorn_3',t_lens='t_lens_2',t_candle='t_candle_2',
 cat='cat_5',mirror='mirror_2',anvil='anvil_2',grave='grave_1')
for k,v in P.items():
    f=f'{O}f_{v}/img.png'
    if os.path.exists(f): put('o_'+k,rd(f))
put('o_idol',rd(O+'f_idol_1/img.png')); put('o_ring',rd(O+'f_ring_3/img.png'))
sh=rd(DST+'o_shrine.png'); g=sh.copy()   # 다 쓴 석상: 눈빛이 꺼짐
for y in range(g.height):
    for x in range(g.width):
        r,G,b,a=g.getpixel((x,y)); v=(r+G+b)//4; g.putpixel((x,y),(v,v,v+6,a))
put('o_shrine_off',g)
f=rd(DST+'o_fire0.png'); put('o_fire1',Image.alpha_composite(Image.new('RGBA',f.size),f.transpose(0)))
# 함정: 바닥에 붙어 보이게 직접 찍음
K=(20,18,26,255)
def plate(col,hi,lo):
    im=Image.new('RGBA',(24,24)); d=ImageDraw.Draw(im); d.rectangle((3,3,20,20),fill=K); d.rectangle((4,4,19,19),fill=col); d.line((4,4,19,4),fill=hi); d.line((4,4,4,19),fill=hi); d.line((4,19,19,19),fill=lo); d.line((19,5,19,19),fill=lo); return im
def spikes(up):
    im=plate((70,74,92,255),(100,106,128,255),(48,50,66,255)); d=ImageDraw.Draw(im)
    for y in(9,17):
        for x in(7,12,17):
            d.rectangle((x-1,y-1,x+1,y),fill=K)
            if up:
                d.polygon([(x-2,y),(x,y-9),(x+2,y)],fill=K); d.line((x-1,y-1,x-1,y-3),fill=(225,232,244,255)); d.line((x,y-1,x,y-7),fill=(188,198,216,255)); d.line((x+1,y-1,x+1,y-3),fill=(128,138,160,255))
    return im
put('o_spike0',spikes(0),False); put('o_spike1',spikes(1),False)
def rune(on):
    im=plate((86,88,108,255),(116,120,142,255),(58,60,78,255)); d=ImageDraw.Draw(im); c=(226,72,66,255) if not on else (70,60,70,255)
    d.rectangle((10,8,13,15),fill=c); d.rectangle((8,10,15,13),fill=c); d.rectangle((11,10,12,13),fill=(255,190,150,255) if not on else (50,44,54,255)); return im
put('o_trap',rune(0),False); put('o_trap_on',rune(1),False)
# 함정 종류마다 다른 표시: 글자 점무늬를 발판 위에 찍는다
def stamp(im,rows,pal,ox,oy):
    for y,l in enumerate(rows):
        for x,ch in enumerate(l):
            if ch in pal: im.putpixel((ox+x,oy+y),pal[ch])
    return im
ST=(86,88,108,255); SH=(116,120,142,255); SL=(58,60,78,255)
def tr(n,rows,pal,c=(ST,SH,SL)): im=plate(*c); w=max(map(len,rows)); put('o_trap_'+n,stamp(im,rows,pal,12-w//2,12-len(rows)//2),False)
D=(40,38,52,255)
tr('dart',['..k....k..','.kgk..kgk.','.kgk..kgk.','..k....k..','..........','....kk....','...kggk...','...kggk...','....kk....'],dict(k=D,g=(150,210,80,255)))
tr('rock',['....kk....','...kwwk...','..kwggdk..','.kwggggdk.','.kggggddk.','.kgggdddk.','..kkkkkk..'],dict(k=D,w=(206,200,186,255),g=(158,150,136,255),d=(112,104,94,255)))
tr('curse',['....pp....','...p..p...','.pp.PP.pp.','p..PwwP..p','p..PwwP..p','.pp.PP.pp.','...p..p...','....pp....'],dict(p=(150,82,190,255),P=(206,130,240,255),w=(40,20,54,255)),((74,66,96,255),(104,94,130,255),(50,44,68,255)))
tr('warp',['..bbbbbb..','.b......b.','b..BBBB..b','b.B....B.b','b.B.ww.B.b','b.B..w.B.b','b..BBB.B.b','.b....B...','..bbbbb...'],dict(b=(70,130,210,255),B=(130,196,250,255),w=(232,248,255,255)))
tr('fire',['....r.....','...rr.....','...rorr...','..roorr.r.','..royoorr.','.rroyyoor.','.royyyoor.','.rooyyorr.','..rrrrrr..'],dict(r=(206,62,36,255),o=(246,140,46,255),y=(255,226,120,255)),((84,74,80,255),(116,102,106,255),(54,46,54,255)))
tr('gas',['.kkkkkkkk.','k........k','k.gGgGgG.k','k........k','k.GgGgGg.k','k........k','k.gGgGgG.k','k........k','.kkkkkkkk.'],dict(k=D,g=(98,150,52,255),G=(164,214,84,255)))
tr('alarm',['....yy....','...yYyo...','..yYyyyo..','..yYyyyo..','..yYyyyo..','.yYyyyyyo.','.kkkkkkkk.','....oo....'],dict(y=(232,180,72,255),Y=(255,236,160,255),o=(168,112,42,255),k=(92,58,30,255)))
im=Image.new('RGBA',(24,24)); d=ImageDraw.Draw(im); w=(214,216,230,255); g=(150,152,176,255) # 거미줄
for a,b in(((2,2),(21,21)),((21,2),(2,21)),((12,1),(12,22)),((1,12),(22,12))): d.line((*a,*b),fill=g)
for q in(4,8): d.polygon([(12,12-q-1),(12+q-1,12-q+1),(12+q+1,12),(12+q-1,12+q-1),(12,12+q+1),(12-q+1,12+q-1),(12-q-1,12),(12-q+1,12-q+1)],outline=w)
put('o_trap_web',im,False)
im=Image.new('RGBA',(24,24)); d=ImageDraw.Draw(im); d.polygon([(6,4),(16,3),(20,8),(20,16),(15,20),(7,19),(3,14),(4,7)],fill=(16,13,22,255)); d.line([(6,4),(16,3),(20,8)],fill=(60,54,76,255)) # 꺼지는 바닥: 금과 판자
for y in(7,12,17): d.rectangle((4,y,19,y+2),fill=(104,76,56,255)); d.line((4,y,19,y),fill=(146,110,80,255))
d.line((11,7,13,9),fill=(16,13,22,255)); d.line((8,13,10,14),fill=(16,13,22,255)); d.line((14,17,15,19),fill=(16,13,22,255)); put('o_trap_pit',im,False)
for j in(0,1): # 얼음 바닥
    im=Image.new('RGBA',(24,24),(126,178,214,255)); d=ImageDraw.Draw(im); d.rectangle((0,0,23,23),outline=(108,158,198,255))
    for a,b in((((4,14),(12,6)),((15,19),(19,15))) if j else (((6,9),(9,6)),((9,18),(18,9)))): d.line((*a,*b),fill=(206,234,248,255)); d.line((a[0]+1,a[1]+1,b[0]+1,b[1]+1),fill=(168,212,236,255))
    put(f'o_ice{j}',im,False)
def art(n,rows,pal): im=Image.new('RGBA',(max(map(len,rows)),len(rows))); put('o_'+n,stamp(im,rows,pal,0,0))
art('t_fang',['..kkk......kkk..','.krrrk....krrrk.','.krkkrk..krkkrk.','krk..krkkrk..krk','krk...krrk...krk','krk....kk....krk','krk..........krk','.krk........krk.','..krkkkkkkkkrk..','...krbbbbbbrk...','....kbyyyybk....','....kwwwwsk.....','....kwwwwsk.....','.....kwwwsk.....','.....kwwsk......','......kwsk......','......kwk.......','.......k........'],
 dict(k=(16,13,22,255),r=(206,58,66,255),b=(140,96,48,255),y=(226,180,84,255),w=(248,246,236,255),s=(186,180,176,255)))
art('t_thorn',['..w..kk....kk..w..','.kwk.kbk..kbk.kwk.','.kwwkkbbkkbbkkwwk.','..kwkbbbkkbbbkwk..','.kkkbbbbkkbbbbkkk.','kwkbbblbkkblbbbkwk','wwkbbllbkkbllbbkww','kkkbblbbyybblbbkkk','..kbblbbkkbblbbk..','kkkbblbbkkbblbbkkk','wwkbblbbyybblbbkww','kwkbblbbkkbblbbkwk','.kkbbbbbkkbbbbbkk.','..kddddbkkbddddk..','..kdddddkkdddddk..','...kkkkkk.kkkkkk..'],
 dict(k=(16,13,22,255),b=(58,112,66,255),l=(96,158,88,255),d=(36,76,52,255),w=(240,236,220,255),y=(226,180,84,255)))
# 바닥에 번진 불길 3장
FL=[['...........r............','..........rr............','...r......rrr.....r.....','...rr....rror....rr.....','..rror...rooor...rrr....','..roor..rrooor..rroor...','.rrooor.rooyoorrrooor...','.roooorrrooyyorroooorr..','.rooyoorooyyyoorooyoor..','rrooyyoooyyyyooooyyoorr.','roooyyyooyywyyoooyyyoor.','rooyywyyoyywwyyoyywyyor.','rooyywwyyywwwyyyyywwyoor','.rooyyywyywwyyyyywyyyor.','..rrooooyyyyyyyooooorr..','....rrrrrrrrrrrrrrrr....'],
['.....r..................','.....rr..........r......','....rrr...r......rr.....','....roor..rr....rror....','...rrooor.ror..rroor....','...rooyor.roor.roooorr..','..rrooyoorroorrroyooor..','..roooyyoroooorooyyoor..','.rrooyyyoooyooroyyyyoorr','.roooyyyyooyyoooyywyyoor','rrooyywyyoyyyyoyyywyyoor','rooyywwyyyywyyyyywwwyoor','rooyywwwyyywwyyyywwyyyor','.rooyyywyywwwyyyyyyyoor.','..rrooooyyyyyyyooooorr..','....rrrrrrrrrrrrrrrr....'],
['..............r.........','..r...........rr........','..rr.....r...rrr....r...','.rror....rr..roor...rr..','.rooor..rror.rooorr.ror.','rrooor..rooorrooyor.roor','rooyoorrrooorooyyorrrooor'[:24],'rooyyoorooyoorooyyoorooor'[:24],'rooyyyooooyyoooyyyoooyoor'[:24],'roooyyyooyyyyooyywyooyyor'[:24],'rooyywyyoyywyyyywwyyoyyor'[:24],'rooyywwyyyywwyyywwwyyyyor'[:24],'.rooyywyyywwwyyyywwyyyor','.rooyyyyyyywwyyyyyyyyoor','..rrooooyyyyyyyooooorr..','....rrrrrrrrrrrrrrrr....']]
for j,r in enumerate(FL):
    im=Image.new('RGBA',(24,24)); stamp(im,r,dict(r=(208,58,32,255),o=(246,132,40,255),y=(255,206,86,255),w=(255,246,200,255)),0,7); put(f'o_flame{j}',im,False)
WPN=dict(w_1=1,w_2=2,w_3=1,w_4=1,w_5=1,w_6=3,w_7=1,a_1=1,a_2=1,a_3=1,a_4=1)
for n,k in WPN.items(): put('o_'+n,rd(f'{O}f_{n}_{k}/img.png'))
# 옆으로 지나는 문: 위에서 본 얇은 나무문
def side(op):
    im=Image.new('RGBA',(24,24)); d=ImageDraw.Draw(im); y1=23 if not op else 7
    d.rectangle((8,0,15,y1),fill=K); d.rectangle((9,0,14,y1-1),fill=(150,88,48,255)); d.line((9,0,9,y1-1),fill=(196,128,72,255)); d.line((14,0,14,y1-1),fill=(104,58,36,255))
    for y in((4,18) if not op else (4,)): d.rectangle((9,y,14,y+1),fill=(92,96,116,255))
    if not op: d.rectangle((10,11,13,12),fill=(232,190,96,255))
    return im
put('o_door_side',side(0),False); put('o_door_side_open',side(1),False)
T=Image.new('RGBA',(24*16,48))
for r,t in enumerate(('tl_d239013d','tl_23b8a542')):
    for k in range(16): T.paste(rd(f'{O}{t}/{k}.png'),(k*24,r*24))
T.save(DST+'dungeon.png')
open("px_index.gd","w").write("extends RefCounted\n# tools/pack_field.py 가 만든다\nconst CHARS := "+json.dumps(chars)+"\nconst IMG := "+json.dumps(img)+"\n")
print(len(chars),len(img))
