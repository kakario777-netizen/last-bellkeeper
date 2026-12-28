# 새 배경 -> art/bg. 등불 둘레는 밝게, 구석은 어둡게(층진 빛으로 도트 느낌 유지)
from PIL import Image
import math
O='pixellab/out/bg2_'
SRC=dict(guild=('guild_250_2',.62,[(60,42,62),(152,42,62),(214,42,62),(276,42,62),(226,96,46),(160,128,120)],(1.10,.98,.80)),
 inn=('inn_160_2',.66,[(226,82,60),(160,66,44),(160,118,54)],(1.06,.98,.92)),
 deep=('deep_250_2',.60,[(160,122,150)],(.98,.96,1.08)))
for n,(f,base,L,tint) in SRC.items():
    im=Image.open(O+f+'/img.png').convert('RGB'); px=im.load()
    for y in range(im.height):
        for x in range(im.width):
            l=max([max(0,1-math.hypot(x-a,(y-b)*1.15)/r) for a,b,r in L]); l=min(1,round((l**.8)*7+((x+y)%2)*.35)/7)
            k=base+(1.12-base)*l; r,g,b=px[x,y]; t=[1+(c-1)*l for c in tint]; px[x,y]=tuple(min(255,int(v*k*t[i])) for i,v in enumerate((r,g,b)))
    im.save(f'art/bg/{n}.png'); print(n,im.size)
