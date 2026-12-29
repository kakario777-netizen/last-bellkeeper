# 4단계 그림 손질: 고른 후보 -> pixellab/start(동작의 시작 그림). 이어서 tools/pack_four.py 가 게임에 넣는다
import os
from PIL import Image
O='pixellab/out/'; op=lambda p:Image.open(p).convert('RGBA')
SEL=dict(packrat=2,lampthief=2,mask=2,chain=1,bookworm=1,moth=2,goblinking=1,facestone=3,whisper=3)
BIG=('goblinking','facestone','whisper')
def hard(im): # 반투명 점(그림자 포함)은 지우거나 채운다
    px=im.load()
    for y in range(im.height):
        for x in range(im.width):
            r,g,b,a=px[x,y]; px[x,y]=(r,g,b,255) if a>=200 else (0,0,0,0)
    return im
def noface(im,box): # 석상 얼굴 지우기: 상자 안을 매끈한 돌 색 하나로 (이끼와 외곽선은 남김)
    px=im.load(); from collections import Counter
    C=Counter(px[x,y] for y in range(box[1],box[3]) for x in range(box[0],box[2]) if px[x,y][3] and 330<sum(px[x,y][:3])<390); c=C.most_common(1)[0][0]
    for y in range(box[1],box[3]):
        for x in range(box[0],box[2]):
            r,g,b,a=px[x,y]
            if a and not(g>r+25 and g>b+25) and not(sum((r,g,b))<60 and any(px[x+i,y+j][3]==0 for i,j in((1,0),(-1,0),(0,1),(0,-1)))): px[x,y]=c
    return im
SH={(67,69,75),(62,68,60),(74,74,73)} # 그림에 딸려 온 바닥 그림자 색
def unshade(im):
    px=im.load(); b=im.getbbox()
    for y in range(b[3]-5,b[3]):
        for x in range(im.width):
            if px[x,y][:3] in SH: px[x,y]=(0,0,0,0)
    return im
def keep_big(im): # 떨어진 부스러기 지우기
    px=im.load(); on={(x,y) for x in range(im.width) for y in range(im.height) if px[x,y][3]}
    while on:
        st=[on.pop()]; c=[st[0]]
        while st:
            x,y=st.pop()
            for q in((x+i,y+j) for i in(-1,0,1) for j in(-1,0,1)):
                if q in on: on.remove(q); st.append(q); c.append(q)
        if len(c)<=4:
            for x,y in c: px[x,y]=(0,0,0,0)
    return im
if __name__=='__main__':
    for n,s in SEL.items():
        for d in('south','north','west'):
            im=hard(op(f'{O}p_{n}_{s}/{d}.png'))
            if n=='moth' and d=='west': im=hard(op(f'{O}p_{n}_{s}/south.png')) # 옆모습이 알아보기 어려워 앞모습으로
            if n=='facestone' and d!='north':
                b=im.getbbox(); im=noface(im,(b[0]+3,b[1]+6,b[2]-4,b[1]+19) if d=='south' else (b[0]+2,b[1]+7,b[0]+17,b[1]+19))
            im=keep_big(unshade(im)); S=64 if n in BIG else 48; c=Image.new('RGBA',(S,S)); b=im.getbbox()
            c.paste(im,((S-im.width)//2,(S-im.height)//2+2)); c.save(f'pixellab/start/{n}_{d}.png')
    for d in('south','north','west'): # 주인공: 갑옷, 갑옷+칼, 칼(갑옷 그림의 칼만 옮김)
        base=op(f'pixellab/fix/hero/{d}.png'); a=hard(op(f'{O}s_hero_a1w0/{d}.png')); w=hard(op(f'{O}s_hero_a1w1/{d}.png')); s=base.copy()
        for y in range(16,32):
            for x in range(32):
                p,q=a.getpixel((x,y)),w.getpixel((x,y))
                if p!=q and (q[3] and (max(q[:3])-min(q[:3])<40 or not p[3])): s.putpixel((x,y),q)
        for n,im in(('hero_a0w1',s),('hero_a1w0',a),('hero_a1w1',w)):
            c=Image.new('RGBA',(48,48)); c.paste(im,(8,10)); c.save(f'pixellab/start/{n}_{d}.png')
