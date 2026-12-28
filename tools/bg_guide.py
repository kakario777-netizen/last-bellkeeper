# 이야기 배경 밑그림: 인물 키 24~27점에 맞춰 문·가구 크기와 바닥(아래 50점)을 잡아 둔다. 320x144, 화면엔 아래 96점이 늘 보인다
from PIL import Image,ImageDraw
import random
FL=94 # 벽과 바닥이 만나는 줄
def new(c): im=Image.new('RGB',(320,144),c); return im,ImageDraw.Draw(im)
def box(d,x0,y0,x1,y1,c,hi=None,lo=None,k=(24,18,26)):
    d.rectangle((x0,y0,x1,y1),fill=c,outline=k)
    if hi: d.line((x0+1,y0+1,x1-1,y0+1),fill=hi)
    if lo: d.line((x0+1,y1-1,x1-1,y1-1),fill=lo)
def planks(d,x0,x1,y0,y1,c,l,step=7):
    d.rectangle((x0,y0,x1,y1),fill=c)
    for i,y in enumerate(range(y0,y1+1,step)):
        d.line((x0,y,x1,y),fill=l)
        for x in range(x0+(i*37)%53,x1,53): d.line((x,y,x,min(y1,y+step)),fill=l)
def wood_wall(d,x0,x1,y0,y1,c,l,step=10):
    d.rectangle((x0,y0,x1,y1),fill=c)
    for x in range(x0,x1+1,step): d.line((x,y0,x,y1),fill=l)
def lantern(d,x,y): d.line((x,y-14,x,y),fill=(40,30,30)); box(d,x-3,y,x+3,y+7,(250,196,96),(255,236,170))
def door(d,x,h=36,w=22): box(d,x,FL-h,x+w,FL,(92,56,40),(130,84,56)); [d.line((x+i,FL-h+2,x+i,FL-1),fill=(66,40,30)) for i in(7,14)]; d.rectangle((x+w-5,FL-17,x+w-4,FL-15),fill=(214,170,90))
# --- 길드: 카운터 뒤 접수원은 y 100 위로 윗몸이 보인다(x 200, 256)
im,d=new((74,52,44)); wood_wall(d,0,319,30,FL,(112,80,58),(92,64,48),12); d.rectangle((0,0,319,29),fill=(46,32,32))
for x in range(-10,320,66): box(d,x,0,x+8,FL,(70,46,38),(98,66,50))
box(d,0,28,319,35,(66,44,36),(96,66,50)); box(d,0,FL-6,319,FL,(70,48,38),(98,68,50))
door(d,14)
box(d,66,46,122,80,(150,112,72),(188,146,96)) # 의뢰 게시판
random.seed(4)
for i in range(13): x=70+i%5*10+random.randint(0,2); y=50+i//5*10+random.randint(0,1); d.rectangle((x,y,x+6,y+7),fill=random.choice([(232,220,188),(214,198,160),(240,232,206)]))
for x in(142,): box(d,x,48,x+20,74,(60,84,120),(150,180,210)); d.line((x+10,48,x+10,74),fill=(50,36,34)); d.line((x,61,x+20,61),fill=(50,36,34))
box(d,190,44,304,88,(84,58,44),(120,84,60)) # 서류 선반
for r in range(3):
    y=56+r*14; d.line((191,y+2,303,y+2),fill=(58,38,32)); x=194
    while x<298: w=random.randint(3,6); h=random.randint(6,10); d.rectangle((x,y+1-h,x+w-1,y+1),fill=random.choice([(140,60,54),(70,96,112),(176,142,86),(98,112,72),(206,190,152)])); x+=w+random.choice([0,0,3])
planks(d,0,319,FL+1,143,(132,92,62),(108,74,52)) # 바닥
d.rectangle((0,FL+1,319,FL+3),fill=(92,64,48))
box(d,176,99,319,105,(168,118,76),(206,152,100)); box(d,176,105,319,119,(110,72,50),(140,94,64),(74,48,38)) # 카운터(허리 높이)
for x in range(186,319,22): d.rectangle((x,108,x+14,116),outline=(80,52,40))
d.rectangle((180,95,186,99),fill=(214,190,120)); d.rectangle((226,94,238,99),fill=(222,210,180)); d.line((292,90,292,99),fill=(230,220,200))
box(d,24,100,52,105,(150,104,68),(184,132,88)); d.rectangle((27,105,29,113),fill=(80,52,40)); d.rectangle((47,105,49,113),fill=(80,52,40)); d.rectangle((36,95,39,100),fill=(206,160,90)) # 작은 탁자
for x in(60,152,214,276): lantern(d,x,38)
im.save('pixellab/guide/guild.png')
# --- 숙소: 좁은 다락방. 방은 x 70~250, 나머지는 어둠
im,d=new((14,12,20)); wood_wall(d,66,254,40,FL,(72,58,66),(58,46,56),11)
d.polygon([(66,40),(110,0),(210,0),(254,40)],fill=(56,44,54)); [d.line((110+i*20,0,66+i*37.6,40),fill=(42,34,44),width=2) for i in range(6)]
box(d,62,38,258,43,(50,38,44),(80,62,66)); box(d,60,38,66,143,(40,32,40),(66,52,58)); box(d,254,38,260,143,(40,32,40),(66,52,58)); box(d,66,FL-5,254,FL,(52,40,46),(78,60,64))
box(d,146,50,172,76,(46,70,112),(120,150,190)); d.ellipse((154,54,164,64),fill=(232,232,206)); d.line((159,50,159,76),fill=(44,34,40)); d.line((146,63,172,63),fill=(44,34,40)); d.rectangle((143,76,175,79),fill=(92,70,66))
planks(d,67,253,FL+1,143,(96,72,68),(78,58,58)); d.polygon([(140,143),(184,143),(174,FL+1),(148,FL+1)],fill=(112,92,96)) # 달빛
box(d,72,80,106,92,(84,56,46),(120,82,62)); box(d,72,90,106,126,(150,140,150),(196,188,190)); d.rectangle((76,92,102,100),fill=(214,206,200)); d.rectangle((73,104,105,122),fill=(96,84,116)); d.line((73,104,105,104),fill=(136,122,156)); box(d,72,122,106,130,(84,56,46),(116,80,60)) # 침대
box(d,206,92,238,98,(130,90,66),(168,120,84)); box(d,206,98,238,110,(88,58,46),(110,74,56)); d.rectangle((228,86,230,92),fill=(230,220,200)); d.ellipse((226,79,232,86),fill=(255,210,110)); d.rectangle((210,89,218,92),fill=(140,64,56)) # 책상과 초
box(d,184,104,196,108,(130,90,66),(160,114,80)); d.rectangle((185,108,186,115),fill=(80,54,44)); d.rectangle((194,108,195,115),fill=(80,54,44))
box(d,112,60,126,62,(60,44,46)); d.rectangle((115,62,123,78),fill=(110,82,58)) # 걸어 둔 외투
im.save('pixellab/guide/inn.png')
# --- 깊은 던전: 게임 속 타일 그대로 쌓은 넓은 홀
T=Image.open('art/px/dungeon.png').convert('RGB'); t=lambda k,r:T.crop((k*24,r*24,k*24+24,r*24+24))
im,d=new((12,10,20))
for x in range(14):
    for r in range(4): im.paste(t((x*7+r*3)%2,1),(x*24-8,FL-24*(r+1)+0))
    for r in range(3): im.paste(t([0,1,0,2,1,3,0,1,4,0,1,0,6,1][(x*5+r*4)%14],0),(x*24-8,FL+r*24))
d=ImageDraw.Draw(im)
box(d,138,22,182,FL,(10,8,18)); d.pieslice((138,4,182,44),180,360,fill=(10,8,18),outline=(24,18,26)) # 어두운 통로(문 높이는 사람 두 배 남짓)
for x in(134,182): box(d,x,20,x+5,FL,(108,98,128),(140,130,160))
for x in(34,98,214,278): # 굵은 기둥
    box(d,x-9,0,x+9,FL+4,(92,84,112),(120,112,140)); [d.line((x-9,y,x+9,y),fill=(66,60,84)) for y in range(10,FL,16)]; box(d,x-13,FL,x+13,FL+9,(104,96,124),(134,126,156))
for x,y in((60,FL+5),(250,FL+4),(120,FL+3),(300,FL+7),(12,FL+6)): d.ellipse((x-7,y-6,x+7,y+4),fill=(84,78,102),outline=(28,22,34)); d.ellipse((x+4,y-1,x+11,y+4),fill=(74,68,92),outline=(28,22,34))
im=Image.blend(im,Image.new('RGB',im.size,(26,16,48)),.28); im.save('pixellab/guide/deep.png')
S=Image.new('RGB',(960,1310))
h=Image.open('art/px/hero_a0w0.png').crop((0,0,48,48)); r=Image.open('art/px/m_recep.png').crop((0,0,32,32))
for i,n in enumerate(('guild','inn','deep')):
    g=Image.open(f'pixellab/guide/{n}.png'); g.paste(h,(160-24,132-41),h); S.paste(g.resize((960,432),0),(0,i*437))
S.save('/tmp/ed/g.png')
