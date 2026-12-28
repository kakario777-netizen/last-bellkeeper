# 나머지 이야기 배경 밑그림(12-29). 규칙은 bg_guide.py 와 같다: 320x144, 바닥은 y 95 아래, 문 36점, 인물 24~27점
from PIL import Image,ImageDraw
import random,math
FL=94; K=(24,18,26); G={}
def new(n,c): im=Image.new('RGB',(320,144),c); G[n]=im; random.seed(n); return im,ImageDraw.Draw(im)
def box(d,x0,y0,x1,y1,c,hi=None,lo=None,k=K):
    d.rectangle((x0,y0,x1,y1),fill=c,outline=k)
    if hi and x1-x0>2: d.line((x0+1,y0+1,x1-1,y0+1),fill=hi)
    if lo and x1-x0>2: d.line((x0+1,y1-1,x1-1,y1-1),fill=lo)
def grad(d,y0,y1,a,b,n=6):
    for i in range(n): t=i/(n-1); d.rectangle((0,y0+(y1-y0)*i//n,319,y0+(y1-y0)*(i+1)//n),fill=tuple(int(p+(q-p)*t) for p,q in zip(a,b)))
def planks(d,x0,x1,y0,y1,c,l,step=7):
    d.rectangle((x0,y0,x1,y1),fill=c)
    for i,y in enumerate(range(y0,y1+1,step)):
        d.line((x0,y,x1,y),fill=l)
        for x in range(x0+(i*37)%53,x1,53): d.line((x,y,x,min(y1,y+step)),fill=l)
def cobble(d,x0,x1,y0,y1,c,l,w=16,h=8):
    d.rectangle((x0,y0,x1,y1),fill=c)
    for i,y in enumerate(range(y0,y1+1,h)):
        d.line((x0,y,x1,y),fill=l)
        for x in range(x0+(w//2 if i%2 else 0),x1,w): d.line((x,y,x,min(y1,y+h)),fill=l)
def bricks(d,x0,x1,y0,y1,c,l,w=18,h=9): cobble(d,x0,x1,y0,y1,c,l,w,h)
def lantern(d,x,y,r=14): d.line((x,y-r,x,y),fill=(40,30,30)); box(d,x-3,y,x+3,y+7,(250,196,96),(255,236,170))
def door(d,x,h=36,w=22,c=(92,56,40)): box(d,x,FL-h,x+w,FL,c,tuple(min(255,v+36) for v in c)); [d.line((x+i,FL-h+2,x+i,FL-1),fill=tuple(v*2//3 for v in c)) for i in(7,14)]; d.rectangle((x+w-5,FL-17,x+w-4,FL-15),fill=(214,170,90))
def win(d,x,y,w=16,h=16,c=(250,206,120)): box(d,x,y,x+w,y+h,c); d.line((x+w//2,y,x+w//2,y+h),fill=K); d.line((x,y+h//2,x+w,y+h//2),fill=K)
def torch(d,x,y): box(d,x-1,y,x+1,y+9,(110,74,50)); d.ellipse((x-4,y-9,x+4,y+1),fill=(255,150,50)); d.ellipse((x-2,y-6,x+2,y),fill=(255,232,140))
def pine(d,x,h,c,by=FL):
    box(d,x-2,by-8,x+2,by,(70,46,40))
    for i in range(4): w=(i+2)*h//11; y=by-h+i*(h-8)//4; d.polygon([(x,y-2),(x-w,y+(h-8)//3),(x+w,y+(h-8)//3)],fill=c,outline=K)
def crate(d,x,y,s=18): box(d,x,y-s,x+s,y,(140,98,62),(176,130,84)); d.line((x+2,y-s+2,x+s-2,y-2),fill=(96,64,44)); d.line((x+s-2,y-s+2,x+2,y-2),fill=(96,64,44))
def barrel(d,x,y): box(d,x,y-20,x+14,y,(128,84,54),(160,112,72)); d.line((x,y-15,x+14,y-15),fill=(120,120,136)); d.line((x,y-5,x+14,y-5),fill=(120,120,136))
def house(d,x,w,wall,roof,dx,night=False):
    top=FL-62; box(d,x,top,x+w,FL,wall,tuple(min(255,v+20) for v in wall)); 
    for i in(0,w//2,w-4): box(d,x+i,top,x+i+4,FL,(84,56,44))
    box(d,x,top+24,x+w,top+28,(84,56,44)); d.polygon([(x-6,top),(x+8,top-26),(x+w-8,top-26),(x+w+6,top)],fill=roof,outline=K)
    for i in range(4): d.line((x-4+i*3,top-3-i*6,x+w+4-i*3,top-3-i*6),fill=tuple(v*3//4 for v in roof))
    lit=(250,206,120) if not night else (214,160,84); door(d,x+dx); win(d,x+(w-24 if dx<w//2 else 8),top+34,16,16,lit); win(d,x+10,top+5,14,14,lit if not night else (52,58,86)); win(d,x+w-26,top+5,14,14,(120,150,180) if not night else (52,58,86))
def tiles(im,x0,y0,nx,ny,row,pick):
    T=Image.open('art/px/dungeon.png').convert('RGB')
    for r in range(ny):
        for x in range(nx): k=pick(x,r); im.paste(T.crop((k*24,row*24,k*24+24,row*24+24)),(x0+x*24,y0+r*24))
def hall(im): # 게임 속 벽과 바닥
    tiles(im,-8,FL-96,14,4,1,lambda x,r:(x*7+r*3)%2); tiles(im,-8,FL,14,3,0,lambda x,r:[0,1,0,2,1,3,0,1,4,0,1,0,6,1][(x*5+r*4)%14])
def tint(n,c,a): G[n]=Image.blend(G[n],Image.new('RGB',(320,144),c),a)
def rock(d,x,y,r,c=(84,78,102)): d.ellipse((x-r,y-r,x+r,y+r//2),fill=c,outline=K); d.arc((x-r+2,y-r+2,x+r-3,y+r//2),200,290,fill=tuple(min(255,v+36) for v in c))
# 마을
im,d=new('town',(0,0,0)); grad(d,0,FL,(92,104,156),(244,190,150)); d.polygon([(0,70),(60,40),(120,66),(190,34),(260,62),(319,44),(319,FL),(0,FL)],fill=(112,112,148))
house(d,4,78,(206,184,150),(150,74,60),10); house(d,92,64,(188,168,146),(84,96,124),34); house(d,168,72,(212,192,160),(160,86,60),12); house(d,250,66,(192,170,142),(96,84,112),32)
cobble(d,0,319,FL+1,143,(150,142,140),(118,108,112)); box(d,150,84,164,FL+4,(120,84,58)); d.ellipse((146,72,168,90),fill=(86,128,74),outline=K); lantern(d,86,52)
# 시장
im,d=new('market',(0,0,0)); grad(d,0,FL,(108,132,176),(226,206,180)); bricks(d,0,319,30,FL,(128,118,120),(100,90,96))
for i,(a,c) in enumerate((((196,72,64),0),((78,120,170),1),((206,150,70),2))):
    x=10+i*104; box(d,x+4,46,x+8,FL,(96,66,48)); box(d,x+84,46,x+88,FL,(96,66,48))
    for k in range(8): d.polygon([(x+k*12-2,40),(x+k*12+10,40),(x+k*12+10,54),(x+k*12+4,58),(x+k*12-2,54)],fill=a if k%2 else (236,226,206),outline=K)
    box(d,x,76,x+92,FL,(142,98,64),(182,134,90)); 
    for k in range(9):
        q=x+5+k*10
        if c==1: box(d,q,66,q+5,75,random.choice([(196,60,70),(80,150,190),(110,170,90)])); d.rectangle((q+1,63,q+4,65),fill=(200,170,120))
        else: d.ellipse((q-1,67,q+7,75),fill=random.choice([(202,72,58),(222,168,72),(120,160,76),(196,140,88)]),outline=K)
cobble(d,0,319,FL+1,143,(146,136,132),(114,104,106))
# 대장간
im,d=new('smith',(0,0,0)); bricks(d,0,319,0,FL,(86,76,86),(66,56,68)); box(d,0,0,319,10,(66,46,40),(92,66,54))
box(d,196,34,256,FL,(110,98,104),(142,128,132)); d.pieslice((204,46,248,104),180,360,fill=(30,18,20),outline=K); d.rectangle((205,74,247,FL-1),fill=(30,18,20)); d.polygon([(208,FL-1),(214,68),(221,80),(227,58),(234,78),(240,66),(245,FL-1)],fill=(255,130,40)); d.polygon([(214,FL-1),(222,80),(228,72),(236,FL-1)],fill=(255,226,120)); box(d,210,0,242,34,(98,86,92))
for i in range(6): x=26+i*13; d.line((x,36,x,64),fill=(190,196,208),width=3); d.line((x-3,40,x+3,40),fill=(150,110,70),width=2)
box(d,18,30,108,34,(112,76,54),(150,106,72)); box(d,18,78,100,FL,(120,82,58),(160,114,78)); door(d,124); crate(d,280,FL+6,20); barrel(d,264,FL+4)
cobble(d,0,319,FL+1,143,(104,92,98),(80,70,78)); box(d,204,112,216,124,(112,78,54),(146,104,70)); box(d,198,104,222,112,(116,118,132),(170,174,188))
# 훈련장
im,d=new('train',(0,0,0)); grad(d,0,FL,(112,72,122),(250,166,96)); d.ellipse((226,36,250,60),fill=(255,226,160)); d.polygon([(0,72),(70,50),(140,70),(220,56),(319,74),(319,FL),(0,FL)],fill=(120,78,104))
for x in range(-4,320,12): box(d,x,54,x+11,FL,(132,88,62),(168,118,80)); d.polygon([(x,54),(x+5,47),(x+11,54)],fill=(132,88,62),outline=K)
box(d,0,66,319,70,(104,68,50)); box(d,0,84,319,88,(104,68,50)); d.rectangle((0,FL+1,319,143),fill=(176,128,92)); [d.line((random.randint(0,300),y,random.randint(0,319),y),fill=(150,106,78)) for y in range(98,143,4)]
def dummy(x,y): box(d,x-2,y-30,x+2,y,(110,74,50)); box(d,x-11,y-24,x+11,y-20,(110,74,50)); box(d,x-6,y-28,x+6,y-10,(214,178,110),(238,208,146)); d.ellipse((x-6,y-40,x+6,y-28),fill=(214,178,110),outline=K)
dummy(184,128); dummy(262,108); dummy(50,106); barrel(d,14,110)
for x in(286,293,300): d.line((x,70,x-3,104),fill=(196,200,212),width=2)
# 얕은 던전
im,d=new('shallow',(0,0,0)); hall(im); d=ImageDraw.Draw(im); box(d,20,30,60,FL,(12,10,18)); d.pieslice((20,12,60,48),180,360,fill=(12,10,18),outline=K)
for i in range(4): box(d,22,FL-8-i*8,58,FL-i*8,(96-i*16,92-i*16,116-i*16))
for x in(92,232): torch(d,x,56)
for x in range(0,320,9): h=random.randint(2,9); d.line((x,FL-h,x,FL+1),fill=(82,130,74),width=2)
for x in(130,176,288): [d.line((x+random.randint(-8,8),20,x+random.randint(-8,8),20+random.randint(10,34)),fill=(70,112,68),width=2) for _ in range(4)]
rock(d,206,FL+4,7); rock(d,300,FL+8,8); barrel(d,270,FL+4)
# 비 오는 골목
im,d=new('rain',(0,0,0)); grad(d,0,FL,(22,24,48),(44,48,82)); house(d,-10,84,(74,68,86),(48,42,64),44,True); house(d,84,70,(66,62,80),(42,46,70),10,True); house(d,166,76,(72,66,84),(52,42,60),42,True); house(d,252,80,(66,60,78),(44,42,66),12,True)
cobble(d,0,319,FL+1,143,(60,62,88),(42,44,66)); box(d,158,50,161,FL+8,(40,38,52)); lantern(d,160,44,4)
for x,y,w in((60,120,34),(150,132,44),(236,116,30)): d.ellipse((x,y,x+w,y+7),fill=(92,100,140)); d.line((x+6,y+3,x+w-10,y+3),fill=(220,176,104))
# 신사
im,d=new('shrine',(0,0,0)); grad(d,0,FL,(58,54,104),(226,142,132)); d.polygon([(0,80),(80,58),(160,72),(240,54),(319,78),(319,FL),(0,FL)],fill=(70,64,104))
for x,h in((18,72),(52,58),(268,60),(304,76),(236,44),(86,42)): pine(d,x,h,(44,74,76))
for x in(128,188): box(d,x,30,x+6,FL+4,(190,66,58),(226,104,86)); box(d,x-2,FL,x+8,FL+6,(96,92,110))
box(d,112,22,210,28,(190,66,58),(226,104,86)); d.polygon([(106,14),(216,14),(210,21),(112,21)],fill=(58,44,60),outline=K); box(d,120,40,202,44,(190,66,58)); box(d,156,28,166,40,(58,44,60))
box(d,146,66,176,FL,(112,76,58),(150,106,76)); d.polygon([(138,66),(161,50,)][:2]+[(184,66)],fill=(74,82,98),outline=K); box(d,152,78,170,FL,(40,28,36)); d.ellipse((157,68,165,75),fill=(224,184,92),outline=K)
d.rectangle((0,FL+1,319,143),fill=(82,98,82)); d.polygon([(136,FL+1),(186,FL+1),(214,143),(108,143)],fill=(144,136,144)); [d.line((136-i*4,FL+1+i*7,186+i*4,FL+1+i*7),fill=(110,102,114)) for i in range(7)]
for x in(104,214): box(d,x-3,FL-10,x+3,FL+8,(120,116,132)); box(d,x-6,FL-20,x+6,FL-10,(250,206,120)); d.polygon([(x-9,FL-20),(x,FL-28),(x+9,FL-20)],fill=(96,92,110),outline=K)
# 주점
im,d=new('tavern',(0,0,0)); d.rectangle((0,0,319,FL),fill=(110,74,52)); [d.line((x,0,x,FL),fill=(88,58,44)) for x in range(0,320,12)]; box(d,0,0,319,12,(66,44,38),(94,66,52)); 
for x in(0,96,216,312): box(d,x,0,x+8,FL,(70,46,40),(98,68,54))
box(d,132,24,188,FL,(108,94,96),(140,124,122)); d.rectangle((142,58,178,FL-1),fill=(28,16,18)); d.polygon([(144,FL-1),(150,70),(157,82),(162,62),(168,80),(173,70),(177,FL-1)],fill=(255,134,44)); d.polygon([(152,FL-1),(160,78),(168,FL-1)],fill=(255,228,126)); box(d,126,50,194,56,(134,96,66),(170,126,84))
box(d,16,28,88,64,(84,56,44),(120,84,60)); [d.line((17,y,87,y),fill=(56,38,32)) for y in(40,52)]
for y in(39,51,63):
    for x in range(20,84,8): h=random.randint(5,8); d.rectangle((x,y-h,x+4,y),fill=random.choice([(98,140,92),(176,96,70),(120,132,170),(206,178,120)]))
box(d,10,78,92,FL,(140,96,64),(184,134,88)); barrel(d,228,FL); barrel(d,244,FL); barrel(d,236,FL-20); win(d,266,42,24,22,(52,66,112)); door(d,290-24,36)
planks(d,0,319,FL+1,143,(136,94,64),(108,72,52)); [lantern(d,x,28) for x in(52,120,200,262)]
for x in(26,254): box(d,x,102,x+40,108,(160,112,72),(200,146,96)); d.rectangle((x+5,108,x+8,120),fill=(88,58,44)); d.rectangle((x+32,108,x+35,120),fill=(88,58,44)); box(d,x+10,95,x+16,102,(228,184,96)); box(d,x+24,95,x+30,102,(228,184,96))
# 숲길
im,d=new('forest',(0,0,0)); grad(d,0,FL,(214,226,190),(146,186,150)); 
for x in range(-6,330,17): d.rectangle((x,10,x+5,FL),fill=(112,150,128))
for x,w in((10,14),(64,11),(116,13),(196,12),(244,15),(296,12)): box(d,x,0,x+w,FL+3,(94,66,54),(94,66,54)); d.line((x+3,4,x+3,FL),fill=(128,92,70)); d.polygon([(x-5,FL+4),(x,FL-6),(x+w,FL-6),(x+w+5,FL+4)],fill=(94,66,54))
for x in range(-10,330,22): d.ellipse((x,-18,x+38,20+random.randint(0,10)),fill=random.choice([(58,104,74),(70,120,80),(50,92,70)]),outline=K)
for x in range(-6,325,15): d.ellipse((x,FL-12,x+19,FL+5),fill=random.choice([(66,112,72),(82,130,80)]),outline=K)
d.rectangle((0,FL+1,319,143),fill=(92,132,78)); d.rectangle((0,106,319,137),fill=(178,146,102)); [d.line((random.randint(0,290),y,random.randint(20,319),y),fill=(152,122,86)) for y in range(109,136,5)]
# 야영
im,d=new('campnight',(0,0,0)); grad(d,0,FL,(14,16,40),(52,54,100)); [im.putpixel((random.randint(0,319),random.randint(0,60)),(226,226,255)) for _ in range(60)]; d.ellipse((252,10,270,28),fill=(236,236,210))
for x in range(-4,325,18): pine(d,x,random.randint(46,68),(26,40,56))
def tent(x,w,h,c): d.polygon([(x,FL+3),(x+w//2,FL-h),(x+w,FL+3)],fill=c,outline=K); d.polygon([(x+w//2-7,FL+3),(x+w//2,FL-h+12),(x+w//2+7,FL+3)],fill=(28,22,34),outline=K)
tent(20,62,42,(176,152,120)); tent(236,66,44,(150,130,116)); d.rectangle((0,FL+1,319,143),fill=(52,66,62)); [d.line((x,y,x+2,y-3),fill=(76,96,82)) for x,y in((random.randint(0,318),random.randint(98,142)) for _ in range(90))]
for x in(104,196): box(d,x,104,x+24,110,(104,72,54),(136,98,70)); d.ellipse((x-3,104,x+3,110),fill=(176,134,92),outline=K)
crate(d,92,FL+4,14)
# 던전 입구
im,d=new('gate',(0,0,0)); grad(d,0,FL,(60,56,92),(110,96,132)); 
for x in range(-10,330,26): rock(d,x+8,FL-20-random.randint(0,40),24,random.choice([(84,82,108),(74,72,98),(94,90,116)])); rock(d,x+16,FL-4,18,(80,78,104))
box(d,104,30,216,FL+2,(118,112,136),(150,144,168)); d.pieslice((104,2,216,62),180,360,fill=(118,112,136),outline=K); d.pieslice((124,16,196,76),180,360,fill=(8,6,14),outline=K); d.rectangle((125,46,195,FL+2),fill=(8,6,14))
for a in range(180,361,20): r=math.radians(a); d.line((160+36*math.cos(r),46+30*math.sin(r),160+56*math.cos(r),46+44*math.sin(r)),fill=(80,76,98))
for y in range(50,FL,12): d.line((104,y,124,y),fill=(80,76,98)); d.line((196,y,216,y),fill=(80,76,98))
torch(d,96,64); torch(d,224,64)
for x in(30,286): box(d,x,20,x+6,FL+6,(60,46,54)); [d.line((x+3,34+i*8,x+3+s*(22-i*3),18+i*9),fill=(60,46,54),width=2) for i in range(4) for s in(-1,1)]
cobble(d,0,319,FL+1,143,(104,100,122),(80,76,98),20,9)
# 낭떠러지: 길은 x 168 에서 끊긴다
im,d=new('cliff',(6,5,12)); 
for x in range(-10,172,15):
    for y in range(6,FL,17): rock(d,x+random.randint(0,6),y+8,13,random.choice([(66,62,88),(58,54,80),(74,70,98)]))
d.polygon([(0,FL+1),(168,FL+1),(172,143),(0,143)],fill=(92,88,114)); [d.line((0,y,168+random.randint(-6,2),y),fill=(70,66,90)) for y in(104,114,125,136)]
d.polygon([(168,FL+1),(176,104),(170,118),(180,130),(172,143),(160,143),(160,FL+1)],fill=(74,70,96),outline=K); [rock(d,x,y,5) for x,y in((150,100),(120,99),(30,100))]
for x in(230,264,300): d.line((x,0,x-4,40+x%30),fill=(20,18,32),width=5)
# 석상의 방
im,d=new('tomb',(0,0,0)); hall(im); d=ImageDraw.Draw(im); box(d,132,20,216,FL,(14,10,24)); d.pieslice((132,-14,216,54),180,360,fill=(14,10,24),outline=K)
for x in(120,212): box(d,x,6,x+14,FL+5,(104,96,128),(136,128,162)); box(d,x-4,FL,x+18,FL+8,(116,108,142),(148,140,172))
for x in(30,72,250,292): box(d,x-7,14,x+7,FL+4,(88,80,110),(116,108,140)); box(d,x-10,FL,x+10,FL+8,(98,90,122))
box(d,148,FL+2,200,FL+10,(116,108,142),(150,142,176)); box(d,154,FL-4,194,FL+3,(104,96,128),(140,132,164)); [rock(d,x,y,6) for x,y in((50,102),(236,102),(276,106),(12,104))]
for x in(146,202): box(d,x-1,FL-12,x+1,FL-4,(220,214,200)); d.ellipse((x-2,FL-18,x+2,FL-12),fill=(180,110,255))
tint('tomb',(30,16,60),.22)
# 새벽
im,d=new('dawn',(0,0,0)); grad(d,0,FL,(62,72,132),(255,196,142),8); d.ellipse((186,46,214,74),fill=(255,244,206)); 
d.polygon([(0,74),(50,46),(98,70),(150,40),(206,72),(262,44),(319,70),(319,FL),(0,FL)],fill=(118,110,156)); d.polygon([(0,86),(70,66),(150,84),(230,68),(319,86),(319,FL),(0,FL)],fill=(76,88,120)); 
for x in(4,20,40,250,270,290,310): pine(d,x,34+x%17,(42,70,76))
d.rectangle((0,FL+1,319,143),fill=(96,128,90)); d.line((0,FL+1,319,FL+1),fill=(150,176,116)); [d.line((x,y,x+1,y-3),fill=random.choice([(126,158,104),(76,106,80)])) for x,y in((random.randint(0,318),random.randint(98,142)) for _ in range(130))]; [d.rectangle((x,y,x+1,y+1),fill=(250,236,200)) for x,y in((random.randint(0,318),random.randint(98,140)) for _ in range(16))]
# --- 옛 동료의 무대
im,d=new('store',(0,0,0)); hall(im); d=ImageDraw.Draw(im) # 하루: 버려진 창고
for x in(20,226): box(d,x,40,x+66,FL,(92,64,50),(126,90,66)); [d.line((x+1,y,x+65,y),fill=(60,42,36)) for y in(58,76)]; [d.rectangle((x+4+k*10,y-random.randint(5,11),x+10+k*10,y),fill=random.choice([(150,110,70),(110,120,140),(160,80,64),(200,180,130)])) for y in(57,75,93) for k in range(6)]
crate(d,96,FL+3,20); crate(d,118,FL+3,20); crate(d,106,FL-17,18); barrel(d,142,FL+3); box(d,198,84,222,FL+5,(140,92,54),(190,140,80)); box(d,198,90,222,92,(220,176,84)); torch(d,172,56); [d.ellipse((x,y,x+3,y+2),fill=(230,190,90)) for x,y in((196,106),(204,110),(214,104),(226,108))]; tint('store',(40,26,20),.18)
im,d=new('bridge',(8,8,20)) # 시아: 끊어진 돌다리
for x,h in((20,70),(80,50),(150,62),(222,46),(290,72)): d.polygon([(x-20,FL),(x-8,FL-h),(x+8,FL-h),(x+22,FL)],fill=(30,28,50))
box(d,0,FL-14,226,FL,(96,90,118),(130,124,154)); box(d,246,FL-14,319,FL,(96,90,118),(130,124,154)); [box(d,x,FL-22,x+12,FL,(110,104,134),(146,140,170)) for x in(10,74,138,204,250,302)]
cobble(d,0,226,FL+1,132,(98,92,120),(74,70,96),20,9); cobble(d,246,319,FL+1,132,(98,92,120),(74,70,96),20,9); d.rectangle((227,FL-14,245,143),fill=(8,8,20)); d.rectangle((0,132,319,143),fill=(8,8,20)); [d.polygon([(226+s,y),(226+s+6*q,y+4),(226+s,y+8)],fill=(98,92,120)) for s,q in((0,1),(20,-1)) for y in(96,108,120)]
for x in(44,270): d.line((x,0,x,30),fill=(70,66,90),width=2); d.ellipse((x-7,28,x+7,42),fill=(120,170,220),outline=K)
im,d=new('shields',(0,0,0)); hall(im); d=ImageDraw.Draw(im) # 태오: 방패의 방
box(d,228,34,268,FL,(84,60,50),(120,88,66)); d.pieslice((228,16,268,52),180,360,fill=(84,60,50),outline=K); [d.line((x,24,x,FL),fill=(56,40,36)) for x in(238,248,258)]; [d.line((229,y,267,y),fill=(130,134,150),width=3) for y in(46,78)]
for i,x in enumerate((24,58,92,126,160,194)):
    y=44 if i%2 else 54; c=random.choice([(136,96,76),(110,112,128),(124,72,66)]); d.polygon([(x-11,y-13),(x+11,y-13),(x+11,y+2),(x,y+15),(x-11,y+2)],fill=c,outline=K); d.line((x,y-12,x,y+12),fill=(190,180,160)); d.line((x-10,y-3,x+10,y-3),fill=(190,180,160))
for x in(40,110,292): d.polygon([(x-9,FL-12),(x+9,FL-14),(x+10,FL),(x,FL+8),(x-9,FL)],fill=(116,104,108),outline=K)
torch(d,214,54); torch(d,284,54); tint('shields',(40,24,24),.15)
im,d=new('ritual',(0,0,0)); hall(im); d=ImageDraw.Draw(im) # 리안: 마법진이 그려진 서고
for x in(8,72,250): box(d,x,22,x+58,FL,(78,56,56),(110,82,74)); [d.rectangle((x+3+k*5,y-random.randint(8,12),x+6+k*5,y),fill=random.choice([(126,60,72),(70,84,128),(150,124,78),(92,72,124)])) for y in(40,58,76,93) for k in range(10)]; [d.line((x+1,y+1,x+57,y+1),fill=(50,36,40)) for y in(40,58,76)]
box(d,146,34,240,FL,(30,22,48)); d.pieslice((146,8,240,62),180,360,fill=(30,22,48),outline=K); d.ellipse((178,34,208,64),outline=(150,100,230),width=2)
for r,c in((60,(170,110,255)),(50,(130,80,210)),(26,(170,110,255))): d.ellipse((196-r,122-r//4,196+r,122+r//4),outline=c)
for a in range(0,360,60): r=math.radians(a); d.line((196+50*math.cos(r),122+12*math.sin(r),196+50*math.cos(r+2.09),122+12*math.sin(r+2.09)),fill=(150,96,232))
for x,y in((132,112),(260,112),(150,136),(244,136)): box(d,x-1,y-7,x+1,y,(226,220,206)); d.ellipse((x-2,y-13,x+2,y-7),fill=(190,130,255))
tint('ritual',(40,18,70),.16)
im,d=new('exit',(0,0,0)); hall(im); d=ImageDraw.Draw(im) # 가온: 새벽빛이 드는 출구 계단
box(d,160,0,260,FL,(250,214,170)); d.rectangle((176,0,244,30),fill=(255,244,214))
for i in range(9): y=FL-8*i; c=120+i*13; box(d,160+i*3,y-8,260-i*3,y,(min(255,c),min(240,c-6),min(236,c+6)))
for x in(148,260): box(d,x,0,x+14,FL+5,(108,100,128),(150,140,160)); box(d,x-4,FL,x+18,FL+8,(120,112,140))
d.polygon([(170,FL+1),(252,FL+1),(286,143),(120,143)],fill=(150,136,142)); [d.line((0,y,319,y),fill=(96,88,112)) for y in(110,126)]
for x in(30,84,306): box(d,x-7,10,x+7,FL+4,(84,78,106),(110,104,134))
rock(d,60,102,7); rock(d,118,100,6)
if __name__=='__main__':
    S=Image.new('RGB',(330*4,150*5)); h=Image.open('art/px/hero_a0w0.png').crop((0,0,48,48))
    for i,(n,g) in enumerate(G.items()):
        g.save(f'pixellab/guide/{n}.png'); q=g.copy(); q.paste(h,(136,128-39),h); S.paste(q,((i%4)*330,(i//4)*150))
    S.save('/tmp/guides.png')
