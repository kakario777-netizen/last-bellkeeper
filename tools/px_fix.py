# 픽셀랩 그림에서 어긋난 점만 손으로 고친다 -> pixellab/fix/<이름>/<방향>.png
from PIL import Image, ImageOps
import os
h=lambda s:tuple(int(s[i:i+2],16) for i in(0,2,4))+(255,)
K=h('000000')
def op(n,d): return Image.open(f'pixellab/out/{n}/{d}.png').convert('RGBA')
def sv(n,**k):
    os.makedirs(f'pixellab/fix/{n}',exist_ok=True)
    for d,i in k.items(): i.save(f'pixellab/fix/{n}/{d}.png')
def put(im,pts,c):
    for x,y in pts: im.putpixel((x,y),c)
# 슬라임: 앞모습의 몸을 네 방향에 똑같이 쓰고 얼굴만 옮긴다
S=op('mf_slime3_24','south')
G=h('7ad19e');EY=h('252525');W=h('fbfbfb');MO=h('1b1b1b')
OUT={}
base=S.copy()
for y in range(16,22):
    for x in range(8,24):
        if x<=24: base.putpixel((x,y),G)
for x in range(8,24): base.putpixel((x,21),h('67bc91') if x>16 else G)
def eye(im,x,y,sx=0,w=4):   # 앞모습의 왼눈(4x4)을 그대로 옮긴다
    for j in range(4):
        for i in range(sx,w):
            p=S.getpixel((10+i,17+j))
            if sum(p[:3])<200 or sum(p[:3])>700: im.putpixel((x+i-sx,y+j),p)
west=base.copy(); eye(west,8,17,1); eye(west,14,17); put(west,[(12,20)],MO)
sv('slime',south=S,north=base,west=west,east=ImageOps.mirror(west))
# 버섯 옆모습: 눈을 앞모습과 같은 2x2 로, 볼은 눈 뒤, 입은 눈 앞 아래 작은 점
m=op('mv_shroom','west'); o=1; C=h('f7eec9'); B=h('f76a4e')
put(m,[(11+o,19),(11+o,20),(11+o,21),(12+o,21)],C)
put(m,[(11+o,19),(12+o,19),(11+o,20),(12+o,20)],K); put(m,[(8+o,21)],C); put(m,[(9+o,21)],K)
put(m,[(13+o,21),(14+o,21)],B)
sv('shroom',south=op('mv_shroom','south'),north=op('mv_shroom','north'),west=m,east=ImageOps.mirror(m))
# 해골 뒷모습: 투구 뒤에 생긴 눈구멍을 막고 둥근 뒤통수로
b=op('mv_skel','north'); o=2
for x in range(5,21): b.putpixel((x+o,13),K)
for y,(l,r) in {14:(7,19),15:(7,19),16:(6,20),17:(7,19)}.items():
    for x in range(l,r+1): b.putpixel((x+o,y),h('effbff') if x<14 and y<17 else h('c3e0f3') if x<17 and y<17 else h('9db7cf'))
for x in range(7,21): b.putpixel((x+o,18),K)
sv('skel',south=op('mv_skel','south'),north=b,west=op('mv_skel','west'),east=op('mv_skel','east'))
for n,src in(('hero','hero_n44'),('rat','mv_rat'),('bat','mv_bat2')): sv(n,**{d:op(src,d) for d in('south','north','west','east')})
