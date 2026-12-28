# 픽셀랩 주문서 만들기 -> pixellab/plan.json , 요약 출력
import json
OLK="1px near-black outline #0b0910"
ST=("dark medieval fantasy roguelike game sprite, low-resolution chunky readable pixels, limited muted palette of about 16 colors, "
    f"{OLK}, light from the top-left with one darker shade on the right side, clean flat clusters, no dithering, no text, no ground, no shadow. ")
ONE=" Exactly one creature, centered. Head and body point the same way, relaxed symmetrical stance, standing still."
T=[]
def add(b,n,kind,path,body,est,**k): T.append(dict(batch=b,name=n,kind=kind,path=path,est=est,body=body,**k))
def char(b,n,desc,size=32,tpl=None,prop=None):
    body=dict(description=ST+desc+ONE,image_size=dict(width=size,height=size),view="low top-down",outline="single color black outline",shading="basic shading",detail="medium detail")
    if tpl: body["template_id"]=tpl
    if prop: body["proportions"]=dict(type="preset",name=prop)
    add(b,n,"char","/create-character-with-4-directions",body,1)
def anim(b,c,a,text,dirs=("south","north","west"),frames=4):
    add(b,f"{c}__{a}","anim","/animate-character",dict(mode="pixminimax",action_description=text,animation_name=a,frame_count=frames,keep_first_frame=True,directions=list(dirs)),len(dirs),char=c)
BR="breathing slowly in place, chest and shoulders rise and sink by one pixel, feet do not move"
# --- 1. 주인공 기본자세
HERO=("young bell keeper, slightly big head, messy dark brown hair #4a3226, light tan skin #d2a07a, serious small dark eyes, slim build. "
      "Bare chest and bare arms, ragged brown cloth trousers #5b4636, rope belt, bare feet. Both hands are empty. His back is bare skin.")
char("1_주인공기본","hero_a0w0",HERO,32,None,"chibi")
# --- 2. 주인공 모습 3가지 더
KEEP=" Keep the same face, hair, body size, pose and pixel style."
def state(n,src,text): add("2_주인공모습",n,"state","/create-character-state",dict(edit_description=text+KEEP,state_name=n,no_background=True,use_color_palette_from_reference=False),10,char=src)
state("hero_a0w1","hero_a0w0","He holds one short plain iron sword in his right hand, blade pointing down beside his leg.")
state("hero_a1w0","hero_a0w0","He now wears a dark brown studded leather vest, leather bracers and brown boots. Hands are empty.")
state("hero_a1w1","hero_a1w0","He holds one short plain iron sword in his right hand, blade pointing down beside his leg.")
# --- 3. 주인공 동작
for h,w in(("hero_a0w0",0),("hero_a0w1",1),("hero_a1w0",0),("hero_a1w1",1)):
    b="3_주인공동작"
    anim(b,h,"idle",BR)
    anim(b,h,"walk","walking in place, small quick steps")
    anim(b,h,"atk","quick overhead sword chop forward: raises the sword, swings down hard, holds, returns" if w else "quick straight punch forward: pulls the fist back, punches, holds, returns")
    anim(b,h,"cast","casting a spell: raises both hands above the head, then thrusts both open palms forward")
# --- 4. 몬스터 10종  (이름은 게임 data.gd 와 같음)
M=[("rat","starving giant rat, dirty grey-brown fur #6e5a50, long pink tail, red eyes, low body on four legs","cat",24,"lunges forward and bites"),
("skel","skeleton soldier, yellowish bones #d8d2c0, hollow black eye sockets with red dots, torn loincloth, empty hands",None,32,"slashes forward with one bony claw hand"),
("bat","vampire bat hovering at chest height, wide dark purple wings #5a3f66 spread, red eyes, tiny fangs","bat",32,"dives forward and bites"),
("zomb","rotting zombie, sickly green skin #7f9466, torn dark grey clothes, one arm hanging lower, slouched",None,32,"swings both arms forward to grab"),
("wolf","shadow wolf, dark blue-grey fur #565a6c, black mane, red eyes, lean body on four legs","dog",32,"leaps forward and bites"),
("spid","giant grave spider, black-violet hairy body #4b3a48, red mark on the abdomen, eight legs, many red eyes","spider",32,"rears up and stabs forward with its front legs"),
("wraith","floating wraith, pale blue-grey torn hood and cloak #6f86a8, black empty face with two pale blue eyes, no legs, ragged hem",None,32,"sweeps a long sleeve forward"),
("knight","fallen knight in dull steel plate armor #848a9a, closed helmet with a red glowing slit, short red plume, one broad sword held in the right hand",None,32,"heavy overhead sword chop forward"),
("priest","heretic priest in a long dark red hooded robe #7c2430, black hidden face with red eyes, gold cross pendant on the chest, empty hands",None,32,"thrusts one hand forward and casts dark magic"),
("imp","ember demon, dark red skin #9c3b28, two curved yellow horns, glowing orange belly, small claws, short stocky body",None,32,"throws a small fireball forward")]
for n,d,tpl,sz,at in M:
    tp=tpl if tpl in("cat","dog") else None
    char("4_몬스터기본","m_"+n,d,sz,tp,None if tp else "chibi")
    anim("5_몬스터동작","m_"+n,"idle","flapping its wings, hovering in place" if n=="bat" else "floating in place, cloak swaying" if n=="wraith" else BR)
    anim("5_몬스터동작","m_"+n,"atk",at)
# --- 6. 보스 5종
B=[("boss0","skeletal grave king, gold crown, purple cape #4a3a5e, gold breastplate, big and broad"),
("boss1","forest-devouring king, wooden antler crown, body of twisted dark roots and moss #3c5038, glowing yellow eyes, big and broad"),
("boss2","bone king, crown of ribs, armor made of piled bones #d0c8b0 over a brown shroud, big and broad"),
("boss3","frost king, tall crown of ice shards, blue frozen armor #3a587a, pale blue beard, big and broad"),
("boss4","ash king, crown of glowing embers, charred black-red armor #6a2a22 with orange cracks, big and broad")]
for n,d in B:
    char("6_보스","m_"+n,d,48,None,"heroic")
    anim("6_보스","m_"+n,"idle",BR); anim("6_보스","m_"+n,"atk","huge two-handed smash forward")
# --- 7. 바닥·벽·주변 물체 (구역 5개)
Z=[("묘지길","worn grey-brown cobblestone path, small uneven stones, thin dark gaps, a little moss","2b362f",[("weathered grey round-top tombstone with a small cross carved in it",32,40),("old grey stone cross on a small base",32,40),("small bare dead tree, thin twisted branches",48,48)]),
("썩은숲","dark brown packed dirt path, a few small pebbles and roots","1f3022",[("dark green pointed fir tree",48,56),("rotten dark olive round-crown tree, thick trunk",48,56),("broken tree stump with mushrooms",32,32)]),
("납골회랑","cold grey-violet square stone floor tiles, chipped corners, thin dark gaps","1d1a24",[("broken grey-violet stone pillar",32,48),("pile of old skulls and bones",32,32),("tall iron candle stand with three lit candles",32,48)]),
("얼어붙은늪","frozen blue-grey ground, thin ice cracks, scattered snow specks","25323f",[("cluster of pale blue ice spikes",32,40),("snow-covered grey boulder",40,32),("dead frozen reeds and a small icy bush",32,32)]),
("재의폐허","dark burnt ash ground with a few thin glowing orange cracks","211417",[("charred black-brown jagged rock with faint ember glow",40,32),("burnt leafless black tree",48,48),("broken burnt wall corner of dark bricks",40,40)])]
for i,(kn,fl,bg,ps) in enumerate(Z):
    add("7_배경",f"floor{i}","img","/create-image-pixflux",dict(description=f"seamless top-down ground texture, {fl}. Even brightness everywhere, no objects, no border, low-resolution chunky pixels, muted dark colors",image_size=dict(width=96,height=96),view="high top-down",outline="lineless",shading="basic shading",detail="low detail"),1)
    for j,(d,w,h) in enumerate(ps):
        add("7_배경",f"prop{i}{'abc'[j]}","img","/map-objects",dict(description=ST+d+". One object only, its base sits at the bottom center.",image_size=dict(width=w,height=h),view="low top-down",outline="single color outline",shading="basic shading",detail="medium detail"),1)
add("7_배경","wall2","img","/create-image-pixflux",dict(description="front face of a cold grey-violet dungeon brick wall, seamless horizontally, lighter worn top edge, darker toward the bottom, low-resolution chunky pixels",image_size=dict(width=96,height=32),view="side",outline="lineless",shading="basic shading",detail="low detail"),1)
# --- 8. 물건
O=[("chest","closed old wooden chest with brass bands and lock, front facing"),("chest_open","the same kind of old wooden chest with brass bands, lid open, empty dark inside"),("shrine","small grey stone idol statue on a pedestal, glowing teal gem in its chest"),
("coin","small pile of three gold coins"),("potion","small round glass bottle of red potion with a cork"),("scroll","rolled parchment scroll with a red wax seal"),
("altar","stone altar stained with dried blood, two lit candles on top"),("corpse","skeleton of a dead pilgrim lying on its side in a grey-brown cloak"),("well","round dark stone well with a small wooden roof and rope"),
("crow","black crow sitting on a short wooden post"),("coffin","closed wooden coffin standing upright, nailed shut, brass cross"),("mush","one big purple mushroom with pale dots"),
("gamble","small wooden table with a skull, dice and coins on it"),("shop","mysterious hooded merchant in a dark violet cloak sitting behind a small wooden counter with bottles"),("cage","rusty iron cage with a ragged prisoner inside"),
("gate","tall grey stone arch with a big golden bell hanging inside"),("fire0","small campfire with stones around it, orange flames")]
for n,d in O: add("8_물건","o_"+n,"img","/map-objects",dict(description=ST+d+". One object only.",image_size=dict(width=32,height=32),view="low top-down",outline="single color outline",shading="basic shading",detail="medium detail"),1)
# --- 9. 아이콘
I=[("i_fire","fireball"),("i_frost","ice snowflake crystal"),("i_smash","heavy iron war hammer"),("i_bolt","yellow lightning bolt"),("i_heal","red heart"),("i_time","brass hourglass"),("i_blink","violet swirling portal"),
("i_atk","iron sword, diagonal"),("i_def","blue steel shield with a gold emblem"),("i_poison","green skull"),("i_weak","violet broken sword"),("i_dark","pale eye wrapped in darkness"),("i_soul","pale blue soul flame")]
for n,d in I: add("9_아이콘","o_"+n,"img","/map-objects",dict(description=ST+f"game skill icon: {d}. Simple bold shape that fills most of the canvas, readable at tiny size.",image_size=dict(width=32,height=32),view="side",outline="single color outline",shading="basic shading",detail="low detail"),1)
json.dump({"tasks":T},open("pixellab/plan.json","w"),ensure_ascii=False,indent=1)
if __name__=="__main__":
    from collections import OrderedDict
    s=OrderedDict()
    for t in T: a=s.setdefault(t["batch"],[0,0]); a[0]+=1; a[1]+=t["est"]
    for k,v in s.items(): print(k,"작업",v[0],"예상",v[1])
    print("합계",sum(v[0] for v in s.values()),sum(v[1] for v in s.values()), "글 길이 최대",max(len(t["body"].get("description",""))for t in T))
