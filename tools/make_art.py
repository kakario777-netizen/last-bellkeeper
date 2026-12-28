# 도트 그림 생성기: 글자 그림 -> 자동 명암·외곽선 -> art/*.png
import random, math
from PIL import Image
OUT='art/'
def c(h): return tuple(int(h[i:i+2],16) for i in (0,2,4))
def sh(col,f): return tuple(max(0,min(255,int(v*f))) for v in col)
OL=c('0b0910')
BASE={'h':'4a3226','s':'d2a07a','e':'17121c','t':'b98a68','p':'5b4636','b':'3a2a22','w':'d8d2c0','g':'8a8f9c','r':'a3262b',
'y':'d9a441','k':'2a2530','o':'e0742c','u':'5f7fd0','v':'6d4a86','n':'6b8a4a','m':'7a5a3c','l':'9fd6e8','z':'f6e6a8','x':'e8403a','d':'4c4a58','q':'c9c4b4','f':'8c3b2a'}
FLAT=set('ezx')
def grid(rows,mirror=False):
    w=max(len(r) for r in rows); rows=[r.ljust(w,'.') for r in rows]
    return [r+r[::-1] for r in rows] if mirror else rows
def paint(rows,pal=None,size=16,ox=None,oy=None,img=None,outline=True):
    p=dict(BASE); p.update(pal or {})
    H=len(rows);W=len(rows[0])
    if img is None: img=Image.new('RGBA',(size,size))
    if ox is None: ox=(size-W)//2
    if oy is None: oy=size-H
    g=lambda x,y: rows[y][x] if 0<=x<W and 0<=y<H else '.'
    for y in range(H):
        for x in range(W):
            ch=g(x,y)
            if ch=='.': continue
            col=c(p[ch])
            if ch not in FLAT:
                if g(x+1,y)=='.' or g(x,y+1)=='.' : col=sh(col,.62)
                elif g(x-1,y)=='.' or g(x,y-1)=='.': col=sh(col,1.22)
                elif g(x+1,y)!=ch and x>W//2: col=sh(col,.8)
            X,Y=x+ox,y+oy
            if 0<=X<img.width and 0<=Y<img.height: img.putpixel((X,Y),col+(255,))
    return line(img) if outline else img
def line(img):
    o=img.copy()
    for y in range(img.height):
        for x in range(img.width):
            if img.getpixel((x,y))[3]==0:
                for a,b in((1,0),(-1,0),(0,1),(0,-1)):
                    if 0<=x+a<img.width and 0<=y+b<img.height and img.getpixel((x+a,y+b))[3]==255:
                        o.putpixel((x,y),OL+(255,));break
    return o
def sheet(name,frames,cols):
    w,h=frames[0].size; n=len(frames)
    s=Image.new('RGBA',(w*cols,h*((n+cols-1)//cols)))
    for i,f in enumerate(frames): s.paste(f,(i%cols*w,i//cols*h))
    s.save(OUT+name+'.png')

# ---------- 주인공 : 32x32, 방향 3(아래/위/옆) x 12장(숨3 걷기2 공격4 마법3)
HEAD={0:grid(['..hhhh','.hhhhh','.hhsss','.hsess','.hssss','..ssss','....ss'],1),
1:grid(['..hhhh','.hhhhh','.hhhhh','.hhhhh','.hhhhh','..hhhh','....ss'],1),
2:['..hhhhhh....','.hhhhhhhh...','.hhhhsssh...','.hhhsses....','.hhhsssss...','..hhssss....','....sss.....']}
TOR={0:grid(['..tttt','.stttt','.stttt','.skkkk'],1),1:grid(['..tttt','.stttt','.stttt','.skkkk'],1),
2:['...ttttt....','...tsttt....','...tsttt....','...kskkk....']}
LEG={0:[grid(['..pppp','..pp..','..bb..'],1),['..pppppppp..','..pp...pp...','..bb........'],['..pppppppp..','...pp...pp..','........bb..']],
2:[['...ppppp....','...pp.pp....','...bb.bbb...'],['...ppppp....','..pp...pp...','..bb....bb..'],['...ppppp....','....pppp....','....bbbb....']]}
LEG[1]=LEG[0]
ARM=[dict(t='c8956e',p='6b5240'),dict(t='7a5636',p='4a3a30'),dict(t='70757f',p='43404c'),dict(t='9aa3b8',p='5a6076')]
def body(d,head=(0,0),tor=(0,0),leg=0,pal=None):
    im=Image.new('RGBA',(32,32))
    # 몸통은 y=8에서 시작, 발끝 y=22
    paint(LEG[d][leg],pal,32,10,20,im,False)
    paint(TOR[d],pal,32,10+tor[0],16+tor[1],im,False)
    paint(HEAD[d],pal,32,10+head[0],9+head[1],im,False)
    return im
WC=[None,('8a6a4a','6b4a30',5),('aab0bc','5a4030',7),('8a8f9c','6a4628',8),('70757f','4a3426',8),('f0e2a0','a3782c',9)]
def stroke(im,x0,y0,ang,L,blade,hilt,big=False):
    for i in range(L):
        x=round(x0+math.cos(ang)*i); y=round(y0+math.sin(ang)*i)
        col=c(hilt) if i<2 else c(blade)
        if 0<=x<32 and 0<=y<32: im.putpixel((x,y),col+(255,))
        if i>=2 and (not big or i>=L-3):
            nx=round(x0+math.cos(ang)*i-math.sin(ang)); ny=round(y0+math.sin(ang)*i+math.cos(ang))
            if 0<=nx<32 and 0<=ny<32: im.putpixel((nx,ny),sh(c(blade),1.25 if not big else .8)+(255,))
def hero(arm,wep):
    fr=[];pal=ARM[arm];W=WC[wep]
    HAND={0:(20,19),1:(11,19),2:(15,19)}
    REST={0:math.radians(-60),1:math.radians(-120),2:math.radians(-50)}
    AIM={0:math.pi/2,1:-math.pi/2,2:0}
    def add(im,ang=None,hand=None,behind=False,smear=None,glow=None):
        if W and ang is not None:
            if behind:
                b=Image.new('RGBA',(32,32)); stroke(b,*hand,ang,W[2],W[0],W[1],wep in(3,4)); b.alpha_composite(im); im=b
            else: stroke(im,*hand,ang,W[2],W[0],W[1],wep in(3,4))
        im=line(im)
        if smear:
            cx,cy,r,a0,a1=smear
            for k in range(40):
                a=a0+(a1-a0)*k/39
                for rr in((r,r-1) if k>14 else (r,)):
                    x=round(cx+math.cos(a)*rr);y=round(cy+math.sin(a)*rr)
                    if 0<=x<32 and 0<=y<32: im.putpixel((x,y),(255,250,225,255) if k>20 else (190,185,190,255))
        if glow:
            for (x,y,col) in glow: 
                if 0<=x<32 and 0<=y<32: im.putpixel((x,y),c(col)+(255,))
        fr.append(im)
    for d in range(3):
        h=HAND[d];bh=d==1
        for off in((0,0),(1,0),(1,1)):   # 숨쉬기
            add(body(d,(0,off[0]),(0,off[1]),0,pal),REST[d],(h[0],h[1]+off[1]),bh)
        for lg in(1,2): add(body(d,(0,-1 if lg==1 else 0),(0,0),lg,pal),REST[d],h,bh)
        a=AIM[d];v=(round(math.cos(a)),round(math.sin(a)))
        L=(W[2] if W else 4)+3
        # 공격: 젖히기 - 휘두르기 - 뻗기 - 거두기
        add(body(d,(-v[0],-v[1]),(-v[0],0),0,pal),a-2.2,(h[0]-v[0],h[1]-2),bh)
        add(body(d,(v[0],v[1]),(v[0],0),1,pal),a-.8,(h[0]+v[0],h[1]),bh,(h[0]+v[0],h[1],L,a-1.9,a-.5) if W else None)
        im=body(d,(2*v[0],v[1]),(v[0],max(0,v[1])),1,pal)
        if not W:
            for i in range(5):
                x=h[0]+v[0]*(i+1);y=h[1]+v[1]*(i+1)-1
                for q in(0,1): im.putpixel((x+(q if v[1] else 0),y+(q if v[0] else 0)),c('d2a07a')+(255,))
        add(im,a+.1,(h[0]+2*v[0],h[1]+v[1]),bh,(h[0]+v[0],h[1],L,a-1.1,a+.9) if W else None)
        add(body(d,(0,0),(0,0),0,pal),a+.9,h,bh)
        # 마법: 모으기 - 들어올리기 - 터뜨리기
        for k in range(3):
            im=body(d,(0,-k//2),(0,0),0,pal)
            for sx in(10,21):
                for i in range(k+2): im.putpixel((sx,18-i),c('d2a07a')+(255,))
            R=3+k*4;gl=[]
            for i in range(6+k*5):
                aa=i*6.283/(6+k*5)+k; gl.append((round(16+math.cos(aa)*R),round(15+math.sin(aa)*R),'9fd6ff' if i%2 else 'f6e6a8'))
            add(im,None,None,False,None,gl)
    return fr
allf=[]
for a in range(4):
    for w in range(6): allf+=hero(a,w)
sheet('hero',allf,36)

# ---------- 몬스터 24x24 : 숨3 공격3
M={}
M['rat']=(grid(['............','...mm.......','..mmmm...mm.','..mxmmmmmmm.','mmmmmmmmmmmm','.wmmmmmmmmmm','...m.m..m.m.']),dict(m='6e5a50'))
M['skel']=(grid(['..qqqq','.qqqqq','.qeeqq','.qexqq','..qqqe','...qeq','....qq','.qqqqq','.q.eee','.q.qqq','.q.eee','...qqq','...q..','..qq..'],1),{})
M['bat']=(grid(['..........','v.......v.','vv....vvvv','vvvv.vvxvv','vvvvvvvvvv','.vv.vvvvww','.....vvvvv','......v.vv'],1),dict(v='5a3f66'))
M['zomb']=(grid(['..kkkk','.kknnn','.nnnnn','.nxnnn','.nnnnn','..nnee','...nnn','nnpppp','n.pppp','n.pppp','nnpppr','..dddd','..dd..','..bb..'],1),dict(p='4d4a3c',n='7f9466'))
M['wolf']=(grid(['..g.g...........','..ggg...........','.gxggg........gg','gggggggggggggggg','kgggggggggggggg.','.ww.gggggggggg..','....ggggggggg...','....gg.g..gg.g..','....g..g..g..g..','...gg.gg.gg.gg..']),dict(g='565a6c'))
M['spid']=(grid(['.k..k...','k..k..kk','k.k..kkk','.kkkkkrk','k..kkkkk','.kkkkxkx','k..kkkkk','k.k..kww','.k.k....'],1),dict(k='4b3a48',r='b03a3a'))
M['wraith']=(grid(['...uuuu','..uuuuu','.uukkkk','.ukklkk','.ukkkkk','.uukkkk','uuuuuuu','uuuuuuu','u.uuuuu','..uuuuu','..uu.uu','.u...u.','.....u.'],1),dict(u='6f86a8',k='151822'))
M['knight']=(grid(['....rr','..gggg','.ggggg','.gkkkg','.gkxkg','.ggggg','..gggg','gggggg','gddggg','gd.ggg','gd.gyy','...ddd','..gg..','..gg..'],1),dict(g='848a9a'))
M['priest']=(grid(['....rr','...rrr','..rrrr','..rkkk','..rkxk','..rkkk','.rrrrr','rrrrry','rrrrry','s.rryy','..rrry','..rrry','.rrrrr','.rrrrr'],1),dict(r='7c2430',k='160e14'))
M['imp']=(grid(['.y....','.yy.ff','..ffff','.fffff','.fxxff','.fffff','..fzzz','...fff','f.ffff','ffffoo','f.ffoo','..ffff','..ff..','.kk...'],1),dict(f='9c3b28'))
names=list(M)
def mon(rows,pal,size=24):
    fr=[];H=len(rows)
    cut=H*3//5
    for k in range(3):   # 숨쉬기: 윗몸이 1칸 내려앉음
        r=list(rows)
        if k: 
            blank='.'*len(rows[0]); r=[blank]+rows[:cut-1]+rows[cut:] if k==1 else [blank]+rows[:cut]+rows[cut+1:]
        fr.append(paint(r,pal,size,None,size-H-3))
    p2=dict(pal); 
    fr.append(paint(rows,pal,size,None,size-H-5))
    fr.append(paint(rows,pal,size,None,size-H-2))
    im=paint(rows,pal,size,None,size-H-2)
    n=size
    for i in range(3):      # 할퀸 자국
        for j in range(6):
            x=n//2-6+i*4+j//2;y=n-10+j
            if 0<=x<n and y<n: im.putpixel((x,y),(255,244,220,255))
    fr.append(im); return fr
fs=[]
for n in names: fs+=mon(*M[n])
sheet('mons',fs,6)
BOSS=grid(['......yy.y','.....yyyyy','....kkkkkk','...kkqqqqq','...kqeeqqq','...kqexqqq','...kkqqqqe','....kqeqeq','..vvkkkqqq','.vvvvvvvkk','vvvvvvvvvv','vvkvvvvyyy','vvkvvvyyyy','qv.vvvyyyy','qq.vvyyyyy','q..vvyyyyy','..vvvyyyyy','..vvvvvvkk','..vvvvvvvv','.vvvvvvvvv','.vvv.vvvvv','.vv..vv.vv'],1)
fs=[]
for v,y in(('4a3a5e','c09040'),('3c5038','a88a3c'),('5a4a40','d0c8b0'),('3a587a','a8d8e8'),('6a2a22','e08030')): fs+=mon(BOSS,dict(v=v,y=y),32)
sheet('boss',fs,6)

# ---------- 바닥·벽 16x16 : 구역 5개 x (바닥4 벽윗면3 벽앞면2)
random.seed(7)
Z=[('3b3a34','26302a','6d6a70'),('3a3226','1b2a1e','3f5a34'),('45414c','1d1a24','5a5262'),('5c6c80','25323f','8fb4c8'),('3c2e2c','1c1214','6b4438')]
def noise(col,amt=.09):
    im=Image.new('RGBA',(16,16))
    for y in range(16):
        for x in range(16): im.putpixel((x,y),sh(c(col),1+random.choice((-amt,0,0,0,amt)))+(255,))
    return im
def rect(im,x0,y0,x1,y1,col):
    for y in range(max(0,y0),min(16,y1)):
        for x in range(max(0,x0),min(16,x1)): im.putpixel((x,y),col+(255,))
tiles=[]
for z,(fl,bg,pr) in enumerate(Z):
    for v in range(4):
        im=noise(fl)
        if z in(0,2):    # 깔린 돌
            rows=[(0,5),(5,11),(11,16)]
            for i,(a,b) in enumerate(rows):
                xs=[0,random.randint(4,7),random.randint(9,12),16]
                for j in range(3):
                    f=random.uniform(.88,1.16)
                    for y in range(a,b):
                        for x in range(xs[j],xs[j+1]):
                            e=y==b-1 or x==xs[j+1]-1
                            t=y==a or x==xs[j]
                            im.putpixel((x,y),sh(c(fl),f*(.6 if e else 1.13 if t else 1))+(255,))
        else:
            for _ in range(7):
                x,y=random.randint(1,13),random.randint(1,14); f=random.choice((.75,1.25))
                rect(im,x,y,x+random.randint(1,3),y+1,sh(c(fl),f))
            if z==3:
                for i in range(5): im.putpixel((random.randint(0,15),random.randint(0,15)),(200,225,235,255))
            if z==4 and v%2:
                x,y=3,random.randint(2,12)
                while x<14: im.putpixel((x,y),(226,102,36,255)); x+=1; y=max(0,min(15,y+random.choice((-1,0,1))))
        tiles.append(im)
    def prop(kind):
        im=noise(bg,.12)
        o=Image.new('RGBA',(16,16))
        if kind=='tomb': paint(grid(['...gg','..ggg','.gggg','.ggdg','.gddd','.ggdg','.ggdg','.gggg','.gggg','nnggg'],1),dict(g=pr,d='3c3a42',n='3c4a34'),16,3,4,o)
        if kind=='cross': paint(grid(['...g','...g','.ggg','.ggg','...g','...g','...g','..nn'],1),dict(g='777480',n='3c4a34'),16,4,5,o)
        if kind=='dead': paint(['..m....m....','m..m..m...m.','.m.m..m..m..','..mm.mm.mm..','...mmm.mm...','....mmmm....','.....mm.....','.....mm.....','.....mm.....','....mmmm....','...mm..mm...'],dict(m='54443a'),16,2,4,o)
        if kind=='tree': paint(grid(['....n','...nn','..nnn','..nnn','.nnnn','.nnnn','nnnnn','.nnnn','nnnnn','nnnnn','...mm','...mm','..mmm'],1),dict(n=random.choice(('35502f','2c4630','41552c')),m='4a3626'),16,3,2,o)
        if kind=='rock': paint(['....ggg.....','...ggggg....','..gggggggg..','.ggggggggg..','.gggggggggg.','ggggggggggg.','gggggggggggg','.gggggggggg.'],dict(g=pr),16,2,6,o)
        if kind=='ice': paint(['.....l......','....lll..l..','....lll..ll.','.l..lll.lll.','.ll.llllll..','.lllllllll..','.llllllllll.','lllllllllll.'],dict(l=pr),16,2,6,o)
        if kind=='pillar': paint(grid(['.gggg','.gggg','..ggg','..ggg','..ggg','..ggg','..ggg','..ggg','.gggg','.gggg'],1),dict(g=pr),16,3,4,o)
        im.alpha_composite(o); return im
    def brick(front):
        im=noise(bg if not front else pr,.08)
        if front:
            for y in range(16):
                for x in range(16):
                    r=y//4; e=y%4==3 or (x+r%2*4)%8==7
                    im.putpixel((x,y),sh(c(pr),(.5 if e else 1.1 if y%4==0 else .9)*(1.25-y*.035))+(255,))
            rect(im,0,0,16,2,sh(c(pr),1.5))
        return im
    P=[['tomb','cross','dead'],['tree','tree','dead'],None,['ice','rock','ice'],['rock','dead','rock']][z]
    if P: tiles+=[prop(k) for k in P]+[prop(P[0]),prop(P[1])]
    else: tiles+=[brick(0),brick(0),prop('pillar'),brick(1),brick(1)]
sheet('tiles',tiles,9)

# ---------- 물건 16x16
S={}
def put(n,rows,pal=None,mirror=False,dy=0): S[n]=paint(grid(rows,mirror),pal,16,None,16-len(rows)-1-dy)
put('chest',['.mmmmm','mmmmmm','mmmmmm','yyyyyy','mmmmyy','mmmmyk','mmmmmm','mmmmmm'],dict(m='7a4c2a'),1)
put('chest_open',['mmmmmm','mkkkkk','mkkkkk','yyyyyy','mmmmyy','mmmmmm','mmmmmm'],dict(m='5c3a22'),1)
def spikes(up):
    im=Image.new('RGBA',(16,16))
    for (x,y) in((3,6),(8,6),(13,6),(3,12),(8,12),(13,12)):
        rect(im,x-1,y,x+2,y+2,(18,14,20))
        if up:
            for i in range(6): rect(im,x-(1 if i<2 else 0),y-i,x+1,y-i+1,sh(c('aab0bc'),.8+i*.08))
    return im
S['spike0']=spikes(0);S['spike1']=spikes(1)
im=Image.new('RGBA',(16,16))
for a,b in((4,5),(5,4),(6,5),(10,9),(11,10),(9,10),(5,11),(6,11),(11,4)): im.putpixel((a,b),(12,9,14,150))
S['trap']=im
im=Image.new('RGBA',(16,16)); rect(im,3,4,13,13,(18,14,20)); rect(im,4,5,12,12,(120,40,40)); rect(im,6,7,10,10,(18,14,20)); S['trap_on']=im
put('shrine',['...ggg','..gggg','..gzgg','..gggg','...ggg','..gggg','.ggggg','.ggddd','.ggggg','gggggg'],dict(g='7a7688',z='7ff0d0'),1)
put('shrine_off',['...ggg','..gggg','..gkgg','..gggg','...ggg','..gggg','.ggggg','.ggddd','.ggggg','gggggg'],dict(g='55525e'),1)
put('coin',['..yy','.yyy','yyzy','yyyy','.yyy','..yy'],None,1,2)
put('potion',['..mm','..qq','..qq','.qrr','qrrr','qrrr','qrrr','.rrr'],dict(r='c2303a',q='c8d4dc'),1,1)
put('scroll',['mmmmmm','.qqqqq','.qrrrq','.qqqqq','.qrrqq','.qqqqq','mmmmmm'],dict(q='d8c79a',m='8a5a30'),1,1)
put('altar',['.x....','.q....','.q.rrr','gggggg','gggggg','.ggrgg','.gggrg','.ggggg','gggggg'],dict(g='6a6472',x='ffb040'),1)
put('corpse',['................','.qqq............','qqeqq.ppppp.....','qqqqqpppppppppp.','.qqq.ppppppppbb.','..qqppppp.rrr...','...rrr..........'],dict(p='4a4438'),0,1)
put('well',['mmmmmm','.m....','.m....','.m.ggg','gggggg','gukkkk','gggggg','gggggg','.ggggg'],dict(g='70707c'),1)
put('crow',['....kkk.....','...kkxkk....','.yykkkkk....','....kkkkkk..','....kkkkkkk.','.....kkkkkkk','.....kkkkk.k','......y.y...','..mmmmmmmmmm','.....mm.....'],dict(k='34303e'))
put('coffin',['...mmm','..mmmm','.mmmyy','.mmyyy','.mmmyy','.mmmyy','.mmmmm','..mmmm','..mmmm','..mmmm','...mmm'],dict(m='573824'),1)
for i,r in enumerate((['.....x......','....xx.x....','...xzxxx....','...xzzxx....','..xxzzzxx...','.mmmzzmmmm..','mm.mmmmm.mm.'],['......x.....','...x.xx.....','...xxxzx....','...xxzzx....','..xxzzzxx...','.mmmzzmmmm..','mm.mmmmm.mm.'])): put('fire%d'%i,r,dict(x='e8702a'),0,1)
put('mush',['..vvvv','.vvzvv','vvvvvv','vvvvzv','...qqq','...qqq','..qqqq'],dict(v='7a3a86'),1,1)
put('gamble',['..qqqq','.qqqqq','.qeeqq','.qexqq','..qqqe','..qqqq','.kkkkk','kkkkkk','mmmmmm','mmmmmm'],dict(k='43324e'),1)
put('shop',['....vv','...vvv','..vvvv','..vkkk','..vkzk','..vkkk','.vvvvv','vvvvyv','vvvvvv','mmmmmm','myymmm','mmmmmm'],dict(v='49336a',k='120e18'),1)
put('cage',['....gg','.ggggg','.g.g.g','.g.sss','.g.ses','.g.sss','.g.ppp','.g.ppp','.ggggg','ggggggg'[:6]],None,1)
put('gate',['....gg','..gggg','.ggggg','.ggkkk','ggkkyy','ggkyyy','ggkyyy','ggyyyy','ggkkky','ggkkkk','ggkkkk','ggkkkk','ggkkkk'],dict(g='85808f'),1)
im=Image.new('RGBA',(16,16)); x=8
for y in range(1,15):
    x+=random.choice((-1,0,1)); im.putpixel((x,y),(6,5,8,255)); im.putpixel((x+1,y),(190,180,170,110))
    if y in(5,10):
        for i in range(1,4): im.putpixel((x-i,y+i%2),(6,5,8,255))
S['crack']=im
put('drop',['.mmmm','.mddm','mmmmm','mmmmm','mmmmm','.mmmm'],dict(m='6a5034'),1,2)
# 단축 그림(기술·상태) 
put('i_fire',['.....x....','....xx.x..','...xxxxx..','..xxzxxx..','..xzzzxxx.','.xxzzzzxx.','.xxzzzzxx.','..xxzzxx..','...xxxx...'],dict(x='e8602a'),0,2)
put('i_frost',['l...l','.l..l','..l.l','...ll','lllll','...ll','..l.l','.l..l','l...l'],None,1,2)
put('i_smash',['...gggggg','...gggggg','...gggggg','...ggmggg','.....m...','....m....','...m.....','..m......','.m.......'],None,0,2)
put('i_bolt',['....zzzz','...zzz..','..zzz...','.zzzzzz.','...zzz..','..zzz...','..zz....','.zz.....','.z......'],None,0,2)
put('i_heal',['.xxx','xxxx','xxxx','.xxx','..xx','...x'],None,1,3)
put('i_time',['yyyyy','.yqqq','..yqq','...yq','...yy','..yqq','.yqqq','yyyyy'],None,1,2)
put('i_blink',['..vvv','.vv..','vv.vv','v.vzz','v.vzz','vv.vv','.vv..','..vvv'],dict(v='9a6ad0'),1,2)
put('i_atk',['.......qq','......qqq','.....qqq.','....qqq..','y..qqq...','.yqqq....','..yq.....','.m.yy....','m........'],None,0,2)
put('i_def',['ggggg','guuuu','guuuu','guuyy','guuuu','.guuu','..guu','...gg'],None,1,2)
put('i_poison',['..qqq','.qqqq','.qeeq','.qeeq','..qqq','...qe'],dict(q='8fc05a'),1,3)
put('i_weak',['...vv...','...vv...','...vv...','.vvvvvv.','..vvvv..','...vv...'],dict(v='a05ac0'),0,3)
put('i_dark',['.....','...qq','..qqk','.qqkk','..qqk','...qq'],None,1,4)
put('i_foot',['..mmm....','..mmm....','..mmm....','..mmmm...','..mmmmmm.','..mmmmmmm','..bbbbbbb'],None,0,3)
put('i_soul',['...l','..ll','..lz','.llz','.lzz','.lzz','..ll'],None,1,3)
names2=list(S)
sheet('objs',[S[n] for n in names2],10)
im=Image.new('RGBA',(16,16),(0,0,0,0))
open('art_index.gd','w').write('extends RefCounted\nconst OBJ := %s\nconst MON := %s\n'%(str({n:i for i,n in enumerate(names2)}).replace("'",'"'),str(names).replace("'",'"')))
# ---------- 등불 빛: 점무늬로 어두워지는 가림막 (가운데가 주인공)
B=[[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]]
for name,R in(('light',106),('light_s',56)):
    im=Image.new('RGBA',(640,800)); px=im.load()
    for y in range(0,800):
        for x in range(0,640):
            d=math.hypot(x-319.5,(y-399.5)*1.0)/R
            v=min(1,max(0,(d-.45)/.6))*5
            lv=int(v); 
            if (v-lv)*16>B[y%4][x%4]+.5: lv+=1
            px[x,y]=(5,5,9,[0,60,115,170,220,255][min(5,lv)])
    im.save(OUT+name+'.png')
ic=Image.new('RGBA',(32,32),c('1a1622')+(255,)); ic.alpha_composite(hero(0,2)[0],(0,0)); ic.resize((512,512),0).save('icon.png')
