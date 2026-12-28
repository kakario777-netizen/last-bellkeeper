# 이야기 연출 동작(12-29) -> art/px/x_*.png. 48x48 칸 9장, 왼쪽 보기(추락만 앞). b = 피 묻은 모습
from PIL import Image
O='pixellab/out/c_'
def bl(c): return c[3] and c[0]>100 and c[1]<62 and 18<c[2]<95 and c[0]>c[2]*1.7
def tidy(im):
    im=im.convert('RGBA'); px=im.load(); on=set()
    for y in range(im.height):
        for x in range(im.width):
            r,g,b,a=px[x,y]; px[x,y]=(r,g,b,255) if a>=128 else (0,0,0,0)
            if a>=128: on.add((x,y))
    left=set(on)
    while left:
        st=[left.pop()]; c=[st[0]]
        while st:
            x,y=st.pop()
            for q in((x+i,y+j) for i in(-1,0,1) for j in(-1,0,1)):
                if q in left: left.remove(q); st.append(q); c.append(q)
        if len(c)<=6 and not all(bl(px[p]) for p in c):
            for p in c: px[p]=(0,0,0,0)
    return im
def clean(im): # 다 나은 모습: 핏자국을 둘레 색으로 덮는다
    px=im.load()
    for _ in range(6):
        ch={}
        for y in range(1,47):
            for x in range(1,47):
                if bl(px[x,y]):
                    n=[px[x+i,y+j] for i in(-1,0,1) for j in(-1,0,1) if (i or j)]; n=[c for c in n if c[3] and not bl(c) and sum(c[:3])>90]
                    if n: ch[x,y]=max(set(n),key=n.count)
        for p,c in ch.items(): px[p]=c
    return im
def sheet(out,src,cl=False):
    S=Image.new('RGBA',(432,48))
    for k in range(9): f=tidy(Image.open(f'{O}{src}/{k}.png')); S.paste(clean(f) if cl else f,(k*48,0))
    S.save(f'art/px/x_{out}.png'); return S
J=dict(stab='stab_5',hurtb='hurt_17',downb='down_17',limpb='limp_5',kneelb='kneel_5',dropb='drop_17',crawlb='crawl_5',kn_thief='kn_thief_17',kn_archer='kn_archer_5',kn_guard='kn_guard_17',kn_mage='kn_mage_17',kn_leader='kn_leader_5',
 punch='punch_5',run='run_5',pant='pant_29',faintb='limpfall_5',toppleb='topple_17',s_hit='slimehit_5',s_jump='slimejump_17',toast_hero='toast_hero_17',toast_thief='toast_thief_5',toast_guard='toast_guard_5',toast_archer='toast_archer_17')
if __name__=='__main__':
    A=[sheet(o,s) for o,s in J.items()]+[sheet('down','down_17',True),sheet('kneel','kneel_5',True)]
    A+=[Image.open(f'pixellab/out/c_crawl_{s}/{k}.png') for s in () for k in ()]
    tidy(Image.open('pixellab/out/f_dummy2_5/img.png')).save('art/px/x_dummy.png')
    V=Image.new('RGB',(1296,(len(A)+2)*120),(70,72,92))
    for i,a in enumerate(A): b=a.crop((0,6,432,46)).resize((1296,120),0); V.paste(b,(0,i*120),b)
    for j,s in enumerate((5,29)):
        for k in range(9): b=Image.open(f'{O}crawl_{s}/{k}.png').convert('RGBA').crop((0,6,48,46)).resize((144,120),0); V.paste(b,(k*144,(len(A)+j)*120),b)
    V.save('/tmp/acts.png')
