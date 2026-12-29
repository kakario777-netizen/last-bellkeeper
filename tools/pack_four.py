# 4단계 그림을 게임에 넣는다. tools/pack_field.py 다음에 돌린다: 구역 타일, 새 괴물·우두머리, 장비 찬 주인공, 새 물건
import json,re,os,sys
from PIL import Image
sys.path.insert(0,'tools'); from px_four import keep_big
O='pixellab/out/'; DST='art/px/'; op=lambda p:Image.open(p).convert('RGBA')
src=open('px_index.gd').read(); chars=json.loads(re.search(r'const CHARS := (.*)',src).group(1)); img=json.loads(re.search(r'const IMG := (.*)',src).group(1))
def clean(im):
    px=im.load()
    for y in range(im.height):
        for x in range(im.width):
            r,g,b,a=px[x,y]; px[x,y]=(r,g,b,255) if a>=128 else (0,0,0,0)
    return keep_big(im)
E4=[1,3,5,7]; A4=[2,3,4,6]; H4=[2,3,4,5]; ST='start'
P=dict(packrat=dict(atk=(A4,[1,2,8,7],A4)),lampthief=dict(atk=(A4,[1,2,6,7],A4)),mask=dict(walk=(E4,ST,E4),atk=(A4,ST,A4)),chain=dict(walk=(E4,[1,2,7,8],E4),atk=(A4,[6,7,8,7],A4)),
 bookworm=dict(atk=(A4,[2,3,6,7],A4)),moth=dict(),goblinking=dict(),facestone=dict(),whisper=dict(atk=(A4,[5,6,7,8],A4)),
 hero_a0w1=dict(atk=(H4,H4,H4),cast=([2,3,4,5],[1,2,5,6],[3,4,5,6])),hero_a1w0=dict(atk=([1,2,4,5],A4,H4),cast=([2,3,4,5],[1,2,6,7],[3,4,5,6])),
 hero_a1w1=dict(atk=(H4,H4,H4),cast=(('hero_a1w0',[2,3,4,5]),('hero_a1w0',[1,2,6,7]),[3,4,5,6])))
FLOAT=('mask','moth','whisper')
def breath(im,k,fl): # 숨쉬기: 윗몸이 1점씩 내려앉음. 떠 있는 것은 통째로
    if k==0: return im
    b=im.getbbox(); h=b[3]-b[1]; c=Image.new('RGBA',im.size)
    if fl: c.paste(im,(0,-1 if k==1 else 0)); return c
    cut=b[1]+int(h*(.72 if k==1 else .55)); c.paste(im.crop((0,cut+1,*im.size)),(0,cut+1)); c.paste(im.crop((0,0,im.width,cut)),(0,1)); return c
for n,sel in P.items():
    hero=n.startswith('hero'); st=[op(f'pixellab/start/{n}_{d}.png') for d in('south','north','west')]; S=st[0].width; an={'idle':[0,3]}; acts=['walk','atk']+(['cast'] if hero else [])
    T=Image.new('RGBA',(S*(3+4*len(acts)),S*3))
    for r in range(3):
        for k in range(3): T.paste(breath(st[r],k,n in FLOAT),(k*S,r*S))
    for i,a in enumerate(acts):
        an[a]=[3+4*i,4]; q=sel.get(a,(E4,)*3 if a=='walk' else (A4,)*3)
        for r,d in enumerate(('south','north','west')):
            if n=='moth' and d=='west': d='south'
            s=q[r]; m=n
            if isinstance(s,tuple): m,s=s
            for k in range(4):
                if s==ST: f=breath(st[r],k%3,True)
                else: f=clean(op(f'{O}c_{m}_{a}_{d}/{s[k]}.png'))
                T.paste(f,((3+4*i+k)*S,r*S))
    if n=='moth':
        for r in range(3):
            for k,j in enumerate((3,4,5)): T.paste(T.crop((j*S,r*S,j*S+S,r*S+S)),(k*S,r*S))
    b=st[0].getbbox(); out=n if hero else 'm_'+n; T.save(DST+out+'.png'); base=chars['hero_a0w0']
    chars[out]=dict(w=S,h=S,foot=b[3] if not hero else base['foot'],cx=S//2 if not hero else base['cx'],top=b[1] if not hero else base['top'],a=an)
# 앞선 세 사람: 주인공(짐꾼) 모습 셋을 그림자로 물들여 나란히
H=op(DST+'hero_a0w0.png'); C=chars['hero_a0w0']; T=Image.new('RGBA',(64*11,64*3))
def shade(f,tint):
    g=f.copy(); px=g.load()
    for y in range(g.height):
        for x in range(g.width):
            r,G,b,a=px[x,y]
            if not a: continue
            l=(r*3+G*5+b*2)/10/255; px[x,y]=(9,8,20,255) if l<.07 else tuple(int(c*(.45+l*.75)) for c in tint)+(255,)
            if r>235 and G>235 and b>235: px[x,y]=(214,236,255,255) # 눈빛
    return g
for col in range(11):
    for r in range(3):
        for (dx,dy,ph,tint) in((-9,-4,1,(74,70,128)),(9,-4,2,(66,78,132)),(0,3,0,(92,98,164))):
            g0=0 if col<3 else 3+(col-3)//4*4; ln=3 if col<3 else 4; k=g0+(col-g0+(ph if g0<7 else 0))%ln
            f=shade(H.crop((k*48,r*48,k*48+48,r*48+48)),tint); T.alpha_composite(f,(col*64+8+dx,r*64+8+dy))
T.save(DST+'m_threeshade.png'); chars['m_threeshade']=dict(w=64,h=64,foot=C['foot']+11,cx=32,top=C['top']+4,a=dict(idle=[0,3],walk=[3,4],atk=[7,4]))
# 구역 타일
for k,(z,f,w) in enumerate((('bridge',21,7),('shields',7,21),('library',21,21),('dawn',21,7)),1):
    T=Image.new('RGBA',(24*16,48))
    for i in range(16): T.paste(op(f'{O}fl_{z}_{f}/{i}.png'),(i*24,0)); T.paste(op(f'{O}wl_{z}_{w}/{i}.png'),(i*24,24))
    T.save(f'{DST}zone{k}.png')
for n,s in dict(i_bow=2,i_steal=1,i_brace=3,i_circle=2,scale=2,doors=1,notes=1,party=1,hurtman=1,hunterman=2,hint=2,r_letter=3,r_lunch=1,r_shoe=1,r_herb=2,r_knife=2,r_diary=2,r_coin=3,i_note=1).items():
    im=clean(op(f'{O}f_{n}_{s}/img.png')); im=im.crop(im.getbbox()); im.save(f'{DST}o_{n}.png'); img['o_'+n]=[im.width,im.height]
im=clean(op(f'{O}f_notes_2/img.png')); im=im.crop(im.getbbox()); im.save(f'{DST}o_trace.png'); img['o_trace']=[im.width,im.height]
open('px_index.gd','w').write('extends RefCounted\n# tools/pack_field.py + pack_four.py 가 만든다\nconst CHARS := '+json.dumps(chars)+'\nconst IMG := '+json.dumps(img)+'\n'); print(len(chars),len(img))
