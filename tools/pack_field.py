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
os.makedirs('art/bg',exist_ok=True)
for k,n in dict(town=2,guild=1,tavern=2,inn=1,market=1,smith=2,train=1,shrine=2,forest=1,gate=2,shallow=1,campnight=1,deep=2,cliff=2,tomb=2,rain=1).items():
    im=rd(f'{O}bg_{n and k}_{n}/img.png').convert('RGB'); px=im.load()
    g=im.convert('L'); w,h=im.size  # 위아래에 딸려 온 검은 띠를 잘라 낸다
    rows=[y for y in range(h) if max(g.crop((0,y,w,y+1)).getdata())>34]
    im=im.crop((0,rows[0],w,rows[-1]+1))
    if k=='forest':  # 팻말의 엉터리 글자를 지운다
        d=ImageDraw.Draw(im); c=im.getpixel((226,59)); d.rectangle((225,58,254,66),fill=c); d.rectangle((225,68,254,74),fill=c)
        for x in(230,241,249): d.line((x,61,x+4,61),fill=(112,72,66)); d.line((x-3,71,x+2,71),fill=(112,72,66))
    im.save(f'art/bg/{k}.png'); print(k,im.size)
Image.open(O+'dawn_1/img.png').convert('RGB').save('art/bg/dawn.png')
def put(name,im,crop=True):
    if crop: im=im.crop(im.getbbox())
    im.save(DST+name+'.png'); img[name]=[im.width,im.height]
P=dict(chest='chest2_1',chest_open='chest2_open_2',crate='crate2_3',barrel='barrel_2',pot='pot_3',bones='bones_2',grass='grass_3',shroomlet='shroomlet_2',fire0='fire0_3',shrine='shrine_3',coin='coin_2',potion='potion_3',scroll='scroll_3',
 bookshelf='bookshelf_3',table='table_3',key='key_3',shop='shop_1',altar='altar_2',corpse='corpse_3',well='well_2',crow='crow_1',coffin='coffin_2',mush='mush_2',gamble='gamble_1',cage='cage_2',
 i_fire='i_fire_1',i_frost='i_frost_1',i_smash='i_smash_1',i_bolt='i_bolt_1',i_heal='i_heal_1',i_time='i_time_1',i_blink='i_blink_1',i_atk='i_atk_1',i_poison='i_poison_1',i_dark='i_dark_1',i_soul='i_soul_1',i_foot='i_foot_1',i_def='i_def2_1',i_weak='i_weak2_1')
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
