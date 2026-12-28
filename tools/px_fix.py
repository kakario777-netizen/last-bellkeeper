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
Z=(0,0,0,0)
# 모험가: 옆모습 소매 구멍 메우기, 삐져나온 점 정리
m=op('hero_n44','west'); put(m,[(15,21),(15,22)],h('c2ab6b')); put(m,[(24,20)],K); put(m,[(24,13)],Z)
sv('hero',south=op('hero_n44','south'),north=op('hero_n44','north'),west=m,east=ImageOps.mirror(m))
# 생쥐: 끊긴 꼬리 끝 정리
m=op('g_rat4_6','south'); put(m,[(2,11),(3,12),(3,13),(4,13)],Z)
w=op('g_rat4_6','west'); sv('rat',south=m,north=op('g_rat4_6','north'),west=w,east=ImageOps.mirror(w))
# 박쥐: 옆모습 날개 끝 부스러기 정리
w=op('g_bat4_4','west'); put(w,[(11,25)],Z); put(w,[(18,26)],K); put(w,[(x,y) for x in range(16,22) for y in(27,28)],Z)
put(w,[(x,y) for x in range(12,21) for y in range(1,5)],Z); put(w,[(16,5),(17,5)],K)
sv('bat',south=op('g_bat4_4','south'),north=op('g_bat4_4','north'),west=w,east=ImageOps.mirror(w))
w=op('g_skel4_1','west'); sv('skel',south=op('g_skel4_1','south'),north=op('g_skel4_1','north'),west=w,east=ImageOps.mirror(w))
# --- 검수: 방향끼리 키·폭 차이, 떨어진 점, 반투명, 가장자리
for n in('hero','slime','rat','bat','skel','shroom'):
    hs=[]
    for d in('south','west','north','east'):
        im=Image.open(f'pixellab/fix/{n}/{d}.png'); b=im.getbbox(); hs.append(b); px=im.load()
        on={(x,y) for x in range(32) for y in range(32) if px[x,y][3]}; semi=sum(0<px[x,y][3]<255 for x,y in on); comps=[]
        while on:
            st=[on.pop()];c=1
            while st:
                x,y=st.pop()
                for a in(-1,0,1):
                    for e in(-1,0,1):
                        if (x+a,y+e) in on: on.remove((x+a,y+e)); st.append((x+a,y+e)); c+=1
            comps.append(c)
        if len(comps)>1 or semi or min(b[0],b[1])<0 or b[2]>32: print('확인',n,d,'조각',sorted(comps),'반투명',semi)
    print(n,'키',[b[3]-b[1] for b in hs],'폭',[b[2]-b[0] for b in hs],'발밑',[b[3] for b in hs])
