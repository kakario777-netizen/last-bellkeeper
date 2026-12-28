# 픽셀랩 결과(pixellab/out) -> 게임용 그림(art/px) + px_index.gd
# 늘이거나 줄이지 않는다. 그림 24점 = 게임 한 칸. 덜 뽑힌 것은 빼고, 게임은 예전 그림을 그대로 쓴다.
import json,glob,os,sys
from PIL import Image
SRC=sys.argv[1] if len(sys.argv)>1 else "pixellab/out"; DST="art/px"; os.makedirs(DST,exist_ok=True)
DIR=["south","north","west"]; NEED={"idle":3,"walk":4,"atk":4,"cast":3}
idx={"chars":{},"img":{}}; warn=[]
def op(p): return Image.open(p).convert("RGBA")
def check(im,name):
    a=im.getchannel("A"); b=a.getbbox()
    if not b: warn.append(f"{name}: 비어 있음"); return
    if b[0]==0 or b[1]==0 or b[2]==im.width or b[3]==im.height: warn.append(f"{name}: 가장자리에 닿음(잘렸을 수 있음)")
    W,H=im.size; px=a.load(); seen=set(); st=[(x,y) for x in range(W) for y in(0,H-1)]+[(x,y) for y in range(H) for x in(0,W-1)]
    while st:
        x,y=st.pop()
        if (x,y) in seen or not(0<=x<W and 0<=y<H) or px[x,y]>40: continue
        seen.add((x,y)); st+=[(x+1,y),(x-1,y),(x,y+1),(x,y-1)]
    hole=sum(1 for x in range(W) for y in range(H) if px[x,y]<=40 and (x,y) not in seen)
    if hole>W*H*.02: warn.append(f"{name}: 안쪽이 뚫림 {hole}점")
def pick(n,k): return [min(n-1,round(i*(n-1)/(k-1))) for i in range(k)] if n>=k else [i%n for i in range(k)]
for f in sorted(glob.glob(f"{SRC}/*/id.json")):
    n=os.path.basename(os.path.dirname(f)); rot={}
    if n.count("__"): continue
    for d in DIR:
        p=f"{SRC}/{n}/{d}.png"
        if os.path.exists(p): rot[d]=op(p)
    if len(rot)<3: warn.append(f"{n}: 방향 그림 부족"); continue
    W,H=rot["south"].size; anims={}; cols=0; cells=[]
    for a,k in NEED.items():
        F={d:sorted(glob.glob(f"{SRC}/{n}__{a}/{d}_*.png"),key=lambda p:int(p.rsplit("_",1)[1][:-4])) for d in DIR}
        if all(F.values()): fr={d:[op(F[d][i]) for i in pick(len(F[d]),k)] for d in DIR}
        elif a=="idle": fr={d:[rot[d]] for d in DIR}; k=1
        else: continue
        anims[a]=[cols,k]; cols+=k; cells.append((fr,k))
    allf=[im for fr,k in cells for d in DIR for im in fr[d]]+list(rot.values())
    W=max(i.width for i in allf); H=max(i.height for i in allf)   # 동작마다 캔버스 크기가 달라서 가운데를 맞춘다
    def mid(im): c=Image.new("RGBA",(W,H)); c.paste(im,((W-im.width)//2,(H-im.height)//2)); return c
    rot={d:mid(v) for d,v in rot.items()}
    S=Image.new("RGBA",(cols*W,3*H)); x=0
    for fr,k in cells:
        for r,d in enumerate(DIR):
            for i,im in enumerate(fr[d]):
                S.paste(mid(im),((x+i)*W,r*H))
        x+=k
    for d in DIR: check(rot[d],f"{n} {d}")
    b=rot["south"].getchannel("A").getbbox()
    S.save(f"{DST}/{n}.png"); idx["chars"][n]={"w":W,"h":H,"foot":b[3],"cx":(b[0]+b[2])//2,"top":b[1],"a":anims}
for f in sorted(glob.glob(f"{SRC}/*/img.png")):
    n=os.path.basename(os.path.dirname(f)); im=op(f)
    if not n.startswith(("floor","wall")): check(im,n); im=im.crop(im.getchannel("A").getbbox() or (0,0,1,1))
    im.save(f"{DST}/{n}.png"); idx["img"][n]=[im.width,im.height]
open("px_index.gd","w").write("extends RefCounted\n# tools/pack_px.py 가 만든다\nconst CHARS := "+json.dumps(idx["chars"])+"\nconst IMG := "+json.dumps(idx["img"])+"\n")
print("캐릭터",len(idx["chars"]),"그림",len(idx["img"])); print("\n".join("확인: "+w for w in warn))
