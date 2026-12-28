import os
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
# --- 새 방향(12-28): 귀여운 아시아 게임풍, 살아남는 모험가, 24~32점 작은 도트
CUTE=("cute Japanese and Korean indie game style pixel art, super-deformed chibi with a big round head and tiny body (two heads tall), big simple dark eyes, "
 "crisp readable silhouette, bold 1px near-black outline, few flat colors with one shadow tone, bright character colors that stand out on a dark dungeon floor, no dithering, no gore, no background, no shadow. ")
HERO2=("young man, an ordinary novice adventurer who is barely surviving in a dungeon, not a hero. Soft fluffy chestnut hair, round friendly face, slightly worried but brave look, "
 "worn cream shirt with rolled sleeves, faded teal scarf, brown short trousers, small brown shoes, tiny leather backpack. Empty hands, no armor, no weapon, no cape. Standing still facing the viewer, symmetrical relaxed stance. Exactly one character, centered.")
MON5=[("slime","round squishy mint-green slime, glossy highlight on top, two big dot eyes, tiny smile, water-drop shape","cat"),
("rat","chubby little grey-brown dungeon mouse, huge round pink ears, big front teeth, thin curly tail, grumpy eyebrows, sitting low on four short legs","cat"),
("bat","fluffy round violet bat, small ball body with little spread wings, big yellow eyes, one tiny fang, floating","mannequin"),
("skel","small cute skeleton, oversized round white skull with big black eye holes, tiny bone body, wearing a dented little pot as a helmet","mannequin"),
("shroom","walking mushroom creature, big red cap with cream dots, chubby cream stem body with sleepy face, two tiny feet","mannequin")]
def flash(b,n,desc,sz,tpl="mannequin"): add(b,n,"char","/create-character-pro-flash",dict(description=CUTE+desc,name=n,view="low top-down",image_size=dict(width=sz,height=sz),template_id=tpl),25)
def v3(b,n,desc,sz,tpl="mannequin"): add(b,n,"char","/create-character-v3",dict(description=CUTE+desc,name=n,view="low top-down",image_size=dict(width=sz,height=sz),template_id=tpl,outline="single color black outline",detail="low detail"),4)
flash("A_주인공후보","try_f24",HERO2,24); flash("A_주인공후보","try_f32",HERO2,32); v3("A_주인공후보","try_v32",HERO2,32)
add("A_주인공후보","try_s24","char","/create-character-with-4-directions",dict(description=CUTE+HERO2,image_size=dict(width=24,height=24),view="low top-down",outline="single color black outline",shading="basic shading",detail="low detail",proportions=dict(type="preset",name="chibi")),1)
for n,d,tp in MON5: flash("B_몬스터5","mf_"+n,d+". Standing still facing the viewer. Exactly one creature, centered.",32,tp)
for n,d,tp in MON5: v3("C_몬스터5v3","mv_"+n,d+". Standing still facing the viewer. Exactly one creature, centered.",32,tp)
SM=" It is a small creature, only about 20 pixels wide, with a lot of empty space around it, feet near the bottom of the canvas. Exactly one creature, centered, facing the viewer."
v3("D_몬스터다시","mv_slime2","a simple blob of mint-green jelly shaped like a water drop with a flat bottom resting on the floor. The blob has absolutely nothing sticking out: smooth round outline only. Two big dot eyes, tiny smile, glossy highlight."+SM,32,"cat")
v3("D_몬스터다시","mv_rat2","chubby little grey-brown dungeon mouse on four short legs, big round pink ears, thin pink tail, grumpy eyes, two front teeth."+SM,32,"cat")
v3("D_몬스터다시","mv_bat2","tiny fluffy round violet bat flying in the air with both wide leathery wings spread out to the sides, big yellow eyes, one tiny fang, small pointed ears, no legs visible."+SM,32)
HERO3=("young man, an ordinary novice adventurer who is barely surviving in a dungeon, not a hero. Soft fluffy chestnut hair, round cute face. Expression: tense and serious, NOT smiling, "
 "mouth is just one tiny closed flat dark pixel line, slightly worried eyebrows, big dark eyes. Teal scarf, worn cream shirt, brown trousers, small brown shoes, small orange-brown leather backpack. "
 "Empty hands, no armor, no weapon, no cape. Standing still facing the viewer, symmetrical relaxed stance. Exactly one character, centered.")
for k in (11,22,33,44):
    v3("E_주인공표정",f"hero_n{k}",HERO3,32); T[-1]["body"]["seed"]=k
add("E_주인공표정","hero_edit","state","/create-character-state",dict(edit_description="Change only the mouth: closed, one tiny flat dark line, serious and nervous, no smile, no open mouth. Keep everything else exactly the same.",state_name="serious",no_background=True,use_color_palette_from_reference=True),25,char="try_v32")
BEAST=("cute Japanese RPG monster pixel art, very simple shape, crisp readable silhouette, solid 1px black outline all around, few flat bright colors with one shadow tone, big dark eyes, no dithering, no gore, no background, no shadow. ")
for n,d,tp in [("slime3","a slime: one single dome-shaped blob of mint-green jelly sitting on the floor, wide flat bottom, smooth outline, like a drop of water. It has only a face: two big dot eyes and a tiny flat mouth. Glossy highlight. No arms, no legs, no feet.","cat"),
 ("rat3","a small round grey-brown mouse standing low on all four short legs, body horizontal, big pink ears, thin pink tail, grumpy eyes.","cat"),
 ("bat3","a small round violet bat hovering in the air, wide leathery wings fully spread to both sides, pointed ears, big yellow eyes, one tiny fang.","mannequin")]:
    for sz in (24,32):
        add("F_작은몬스터",f"mf_{n}_{sz}","char","/create-character-pro-flash",dict(description=BEAST+d+" Exactly one creature, centered, facing the viewer.",name=n,view="low top-down",image_size=dict(width=sz,height=sz),template_id=tp),8)
LOOK=" Every view must be easy to read. Exactly one creature, centered, facing the viewer."
G2=[("rat4","a small brown-grey mouse standing on all four short legs, long low horizontal body, two medium round pink ears, short pink tail, one little front tooth, grumpy eyebrows. Not sitting, not standing upright.","cat"),
("bat4","a small round violet bat hovering in the air, one ball-shaped fluffy body without a separate belly, two short pointed ears, two wide dark violet wings always spread open, big yellow eyes, one tiny white fang. No legs, no feet, no tail.","mannequin"),
("skel4","a small cute skeleton, big round white skull with two black eye holes, wearing a dented round grey iron pot as a hat. Simple readable body: short white spine with two ribs, two thick white arm bones, two thick white leg bones standing clearly apart.","mannequin")]
for n,d,tp in G2:
    for sd in range(1,7):
        v3("G_다시고르기",f"g_{n}_{sd}",d+LOOK,32,tp); T[-1]["body"]["description"]=BEAST+d+LOOK; T[-1]["body"]["seed"]=sd*101
# --- 던전 필드 (첫 구역: 오래된 지하 던전)
def tiles(b,n,desc,sd,view="top-down"): add(b,n,"tiles","/create-tiles-pro",dict(description=desc,tile_type="square_topdown",tile_size=24,tile_view=view,tile_depth_ratio=0.0,outline_mode="segmentation",seed=sd),25)
FS="Cute Japanese RPG dungeon pixel art, 24x24 tiles, few flat colors, soft low contrast so characters stand out, cool blue-grey stone (#4a5268, #3e4559, #565f78), no black outlines, the surface fills the whole tile. "
WS="Cute Japanese RPG dungeon pixel art, 24x24 tiles, few flat colors, each tile is a flat straight-on front view of a dungeon wall that fills the whole tile, warm-grey purple stone bricks (#6d6680, #5a5470, #8a829c), lighter top row, darker bottom row, all tiles share exactly the same brick layout. "
for sd in (7,21,58):
    tiles("H_타일",f"floor_{sd}",FS+"1). plain large square flagstones seen from directly above 2). the same flagstones with one thin crack 3). the same flagstones with a small patch of green moss in one corner 4). the same flagstones with three tiny pebbles 5). the same flagstones slightly worn and lighter 6). round iron drain grate set in the flagstones 7). dark square hole in the floor with stone steps going down 8). stone steps going up, seen from above",sd)
    tiles("H_타일",f"wall_{sd}",WS+"1). plain brick wall 2). brick wall with a few cracked bricks 3). brick wall with green moss hanging from the top 4). brick wall with a small iron torch bracket and a bright orange flame in the middle 5). closed wooden plank door with iron bands and a round handle set in the brick wall 6). open doorway in the brick wall, pitch dark inside 7). brick wall with a small barred window 8). brick wall with a faded teal cloth banner",sd)
OB=("cute Japanese RPG dungeon item pixel art, solid 1px black outline, few flat bright colors with one shadow tone, simple chunky shape, seen slightly from above, one single object centered, no background, no shadow, no text: ")
FO=[("chest","small closed wooden treasure chest with gold bands",24),("chest_open","small open wooden treasure chest, lid up, empty inside",24),("barrel","small wooden barrel with two iron rings",24),("pot","round brown clay jar",24),
("crate","small wooden crate",24),("bones","tiny pile of two clean white bones and a small round skull",24),("grass","tuft of tall green dungeon grass",24),("shroomlet","three tiny pale blue glowing mushrooms",24),
("fire0","small campfire, three logs and orange flame",24),("shrine","small mossy grey stone guardian statue with glowing teal eyes",24),("coin","three gold coins",24),("potion","round glass bottle of red potion with cork",24),
("scroll","rolled parchment scroll with red ribbon",24),("bookshelf","wooden bookshelf full of colorful books, front view",24),("table","small round wooden table with a candle",24),("key","golden key",24),
("shop","friendly mysterious little merchant in a violet hooded cloak with glowing yellow eyes and a huge backpack",32),("spike","square iron plate with nine sharp steel spikes sticking up",24)]
for n,d,z in FO:
    for sd in (1,2,3): add("I_물건",f"f_{n}_{sd}","img","/create-image-pixen",dict(description=OB+d,image_size=dict(width=z,height=z),outline="single color black outline",detail="low detail",view="low top-down",no_background=True,seed=sd*37),1)
FR=("cute Japanese RPG dungeon item pixel art, solid 1px black outline, few flat bright colors with one shadow tone, simple chunky shape, perfectly symmetrical flat straight-on front view, no perspective, not isometric, no side faces visible, one single object centered, no background, no shadow, no text: ")
F2=[("chest2","closed wooden treasure chest with rounded lid, gold bands and a gold lock in the middle"),("chest2_open","open wooden treasure chest, lid raised behind, dark empty inside, gold bands"),("crate2","square wooden crate with a diagonal plank"),
("altar","small stone altar with a red cloth and two lit candles"),("corpse","small leather travel bag dropped on the ground with a rolled blanket"),("well","round stone well with a small wooden roof and a bucket"),("crow","cute round black crow sitting on a short wooden post"),
("coffin","upright wooden coffin with a small gold cross"),("mush","one big plump purple mushroom with pale dots"),("gamble","tiny wooden table with two white dice and a small skull"),("cage","small iron birdcage-shaped prison cage with a little fairy light inside"),
("trap","square stone pressure plate with a red rune"),("spikes","row of three short sharp steel spikes standing up"),("door_side","")]
for n,d in F2:
    if d:
        for sd in (1,2,3): add("J_물건2",f"f_{n}_{sd}","img","/create-image-pixen",dict(description=(OB if n in("corpse","crow","mush","trap") else FR)+d,image_size=dict(width=24,height=24),outline="single color black outline",detail="low detail",view="low top-down" if n in("corpse","trap") else "side",no_background=True,seed=sd*53),1)
IC2=[("i_fire","orange fireball"),("i_frost","pale blue snowflake"),("i_smash","iron hammer"),("i_bolt","yellow lightning bolt"),("i_heal","red heart"),("i_time","hourglass with yellow sand"),("i_blink","violet spiral swirl"),
("i_atk","short iron sword, diagonal"),("i_def","small blue round shield"),("i_poison","green poison droplet"),("i_weak","broken grey sword"),("i_dark","dark crescent moon"),("i_soul","pale blue little ghost flame"),("i_foot","brown leather boot")]
for n,d in IC2:
    for sd in (1,2): add("J_물건2",f"f_{n}_{sd}","img","/create-image-pixen",dict(description="tiny game icon, cute pixel art, solid 1px black outline, few flat bright colors, very simple bold shape filling the canvas, no background, no text: "+d,image_size=dict(width=24,height=24),outline="single color black outline",detail="low detail",no_background=True,seed=sd*71),1)
for n,d in [("i_def2","medieval knight heater shield, flat top and pointed bottom, blue field with a yellow cross, silver rim"),("i_weak2","purple downward pointing arrow")]:
    for sd in (1,2,3): add("K_아이콘다시",f"f_{n}_{sd}","img","/create-image-pixen",dict(description="tiny game inventory icon, pixel art object, solid 1px black outline, few flat bright colors, no face, no eyes, filling the canvas, no background, no text: "+d,image_size=dict(width=24,height=24),outline="single color black outline",detail="low detail",no_background=True,seed=sd*91),1)
# --- 스토리 모드(12-28): 배신한 옛 동료 5명, 석상, 반지, 바깥 풍경
PEOPLE=("cute Japanese and Korean indie game style pixel art, super-deformed chibi with a big round head and tiny body (two heads tall), big simple dark eyes, crisp readable silhouette, bold 1px near-black outline, few flat colors with one shadow tone, "
 "colors that stand out on a dark dungeon floor, no dithering, no gore, no background, no shadow. A human adventurer who betrayed a friend. Expression: cold and serious, NOT smiling, mouth is one tiny flat dark line. ")
P5=[("thief","slim young man thief, dark navy hood up with short black bangs showing, dark navy short cloak, grey scarf, black trousers, holding one short dagger in his right hand"),
("archer","young woman archer, long green ponytail hair, forest green tunic, brown leather belt and boots, holding a small wooden bow in her left hand"),
("guard","big sturdy young man, short blond hair, heavy grey steel armor, holding a large round iron shield in his left hand, no helmet"),
("mage","slender young man with silver-white hair, long deep purple robe with gold trim, holding a wooden staff with a glowing red gem in his right hand"),
("leader","tall confident young man swordsman, slicked back crimson red hair, black armor with gold trim, long dark red cape, holding a long shining silver sword in his right hand")]
for n,d in P5:
    for sd in (1,2,3):
        v3("L_배신자",f"p_{n}_{sd}",d+". Standing still facing the viewer. Exactly one character, centered.",32); T[-1]["body"]["description"]=PEOPLE+d+". Standing still facing the viewer. Exactly one character, centered."; T[-1]["body"]["seed"]=sd*113
for n,d,z in [("idol","tall ancient dark stone statue of a hooded faceless figure holding out both cupped hands, cracked, faint violet glow in the hands",32),("ring","one thick black iron ring with a glowing violet gem, game item icon",24)]:
    for sd in (1,2,3): add("M_석상반지",f"f_{n}_{sd}","img","/create-image-pixen",dict(description=FR+d,image_size=dict(width=z,height=z),outline="single color black outline",detail="low detail",view="side",no_background=True,seed=sd*61),1)
for sd in (1,2,3): add("N_바깥",f"dawn_{sd}","img","/create-image-pixflux",dict(description="wide pixel art landscape at first dawn seen from the mouth of a dungeon, soft pale orange horizon, dark blue sky with last stars, misty pine forest hills silhouettes, narrow path going down, quiet and lonely mood, muted colors, no people, no text",image_size=dict(width=256,height=112),view="side",outline="lineless",shading="medium shading",detail="medium detail",seed=sd*17),1)
# --- 인트로 배경(12-28): 일본 판타지 만화풍 마을과 길드
BGS=("wide pixel art background for a Japanese fantasy manga RPG cutscene, cozy isekai adventurer town style, low-resolution chunky pixels, muted moody colors, dim light, soft shadows, eye-level side view, "
 "the lower third is empty flat ground for characters to stand on, no people, no characters, no text, no letters, no user interface. ")
BG=[("town","medieval fantasy town main street at early morning, timber-framed houses with orange roofs, hanging shop signs without letters, stone road, distant castle"),
("guild","inside of an adventurer guild hall, long wooden reception counter, big quest board covered with paper notes on the wall, hanging lanterns, wooden beams, banners"),
("tavern","inside of a fantasy tavern at night, wooden tables with beer mugs, barrels, fireplace, warm lantern light in a dark room"),
("inn","tiny shabby attic inn room at night, narrow bed, small window with moonlight, one candle on a small desk, old backpack, wooden floor"),
("market","fantasy town market street at noon, colorful cloth stalls with fruits and potions, crates, stone road"),
("smith","inside of a blacksmith shop, glowing forge, anvil, swords and shields hanging on a dark brick wall"),
("train","training yard behind a town wall at sunset, straw training dummies, wooden swords on a rack, long shadows, orange sky"),
("shrine","small quiet Japanese shrine on a hill at dusk, red torii gate, stone lanterns, stone steps, cedar trees"),
("forest","path through a deep misty forest in the morning, tall cedar trees, light rays, wooden signpost without letters"),
("gate","huge ancient dungeon entrance in a cliff, round stone arch, stairs going down into black darkness, two torches, dead trees, cloudy evening"),
("shallow","shallow dungeon corridor with mossy blue-grey brick walls, two wall torches, puddles, stone floor"),
("campnight","small camp in a night forest, starry sky, tents, dark trees, stone ring for a campfire"),
("deep","huge deep dungeon cavern hall, broken giant pillars, dark violet mist, very dark, ancient ruins, cracked stone floor"),
("cliff","edge of a bottomless chasm inside a dark cave, broken stone bridge, blue-black darkness, very dark"),
("tomb","hidden ancient underground shrine chamber, very dark, cracked round altar floor, broken arches, faint violet light from above"),
("rain","dark alley of a medieval town at night in heavy rain, wet stone road, one dim window light, puddles")]
for n,d in BG:
    for sd in (1,2): add("O_인트로배경",f"bg_{n}_{sd}","img","/create-image-pixflux",dict(description=BGS+d,image_size=dict(width=320,height=144),view="side",outline="lineless",shading="medium shading",detail="medium detail",seed=sd*29),1)
NPC=("cute Japanese and Korean indie game style pixel art, super-deformed chibi with a big round head and tiny body (two heads tall), big simple dark eyes, crisp readable silhouette, bold 1px near-black outline, few flat colors with one shadow tone, no dithering, no background, no shadow. ")
for n,d in [("recep","young woman guild receptionist, light brown short bob hair, white blouse, dark green vest with a small ribbon, long skirt, gentle face"),("smithy","stocky old blacksmith man, bald head, big grey beard, brown leather apron, thick arms"),("vet","old veteran adventurer man, grey messy hair, eye patch, worn brown coat, holding a wooden beer mug")]:
    for sd in (1,2): v3("P_마을사람",f"p_{n}_{sd}",d,32); T[-1]["body"]["description"]=NPC+d+". Standing still facing the viewer. Exactly one character, centered."; T[-1]["body"]["seed"]=sd*131
# --- 동작(12-28): 손질한 그림(48x48 로 여백을 둠)에서 시작해 8장을 뽑고 3~4장을 고른다
def clip(b,n,d,a,subj,pose,text,seed=7): add(b,f"c_{n}_{a}_{d}","clip","/animate-pixminimax",dict(first_frame=dict(file=f"pixellab/start/{n}_{d}.png"),description=text,frame_count=8,no_background=True,direction=d,view="low top-down",subject_description=subj,initial_pose=pose,seed=seed),1)
STAY=" The character stays in the same spot at the center, same size, same colors, crisp pixel art."
CL=dict(
hero=("a cute chibi pixel art young man with chestnut hair, teal scarf and orange backpack","standing still with empty hands at his sides",
  dict(walk="walking in place with small quick steps: left foot forward, then right foot forward, arms swinging a little, body bobbing one pixel. Seamless loop.",atk="throws one quick straight punch forward: pulls the fist back, punches forward with a short lunge, holds, then returns to the starting pose.",cast="casts a spell: raises both hands above his head, then thrusts both open palms forward, holds, then returns to the starting pose. No magic effects drawn.")),
slime=("a round mint green slime blob with two eyes","sitting flat on the ground",dict(walk="hops in place: squashes flat and wide, then stretches tall, then lands and squashes again. Seamless loop.",atk="crouches down flat, then springs forward stretching its body to tackle, then returns to its starting shape.")),
rat=("a small grey brown mouse on four legs with big pink ears","standing on four short legs",dict(walk="scurrying in place, the four short legs move quickly back and forth, tail swaying. Seamless loop.",atk="lowers its body, then lunges forward with an open mouth to bite, then returns.")),
bat=("a small round violet bat with wide wings","hovering in the air with wings spread",dict(walk="flaps its wings up and down while hovering in place. Seamless loop.",atk="raises both wings high, then dives forward and bites, then returns to hovering.")),
skel=("a small cute skeleton wearing a round iron pot as a hat","standing still with empty hands",dict(walk="walking in place, bony legs stepping left and right, arms swinging. Seamless loop.",atk="raises one bony arm up high, then slams it down forward, then returns to the starting pose.")),
shroom=("a chubby walking mushroom with a red cap with cream dots","standing still on two tiny feet",dict(walk="waddling in place, tilting left and right on two tiny feet. Seamless loop.",atk="leans back, then headbutts forward with its big red cap, then returns to the starting pose.")),
thief=("a chibi pixel art thief in a dark navy hood holding a dagger","standing still holding a dagger low",dict(walk="walking in place with quick sneaky steps, cloak swaying. Seamless loop.",atk="pulls the dagger back, then makes one fast stab forward, holds, then returns to the starting pose.")),
archer=("a chibi pixel art woman archer with a long green ponytail holding a small wooden bow","standing still holding a bow",dict(walk="walking in place with small steps, ponytail swaying. Seamless loop.",atk="raises the bow, pulls the bowstring back, then releases it, then lowers the bow. No arrow flying.")),
guard=("a chibi pixel art knight with short blond hair, grey steel armor and a big round shield","standing still holding a round shield",dict(walk="walking in place with heavy steps. Seamless loop.",atk="pulls the round shield back, then bashes it hard forward, holds, then returns to the starting pose.")),
mage=("a chibi pixel art mage with silver hair, purple robe and a wooden staff with a red gem","standing still holding a staff",dict(walk="walking in place with small steps, robe swaying. Seamless loop.",atk="lifts the staff up high, then thrusts it forward, holds, then returns to the starting pose. No magic effects drawn.")),
leader=("a chibi pixel art swordsman with crimson hair, black armor, red cape and a long silver sword","standing still holding a long sword",dict(walk="walking in place with confident steps, cape swaying. Seamless loop.",atk="raises the long sword above his head, then slashes it down forward, holds, then returns to the starting pose.")))
for n,(su,po,A) in CL.items():
    for a,x in A.items():
        for d in ("south","north","west"): clip("Q_동작",n,d,a,su,po,x+STAY)
BK=dict(hero="pulls one arm back, then punches straight up and away from the viewer, short hop forward, then returns",thief="lifts the dagger beside the hood, then stabs straight up and away from the viewer, then returns",archer="raises the bow in front of herself above her head, both elbows spread wide, releases, then lowers it. No arrow",
guard="raises the round shield above his head, then bashes it up and away from the viewer, then returns",mage="lifts the staff straight up above his head, holds it high, then lowers it",leader="raises the long sword straight up above his head, then swings it down in front of himself away from the viewer, cape flaring, then returns")
for n,x in BK.items():
    for sd in (3,11): add("R_뒤공격",f"c_{n}_atk_north_{sd}","clip","/animate-pixminimax",dict(first_frame=dict(file=f"pixellab/start/{n}_north.png"),last_frame=dict(file=f"pixellab/start/{n}_north.png"),
        description="Seen strictly from behind during the whole motion. Only the back of the head and the back are visible, the face is never shown, the body never turns sideways. The character "+x+"."+STAY,frame_count=8,no_background=True,direction="north",view="low top-down",subject_description=CL[n][0]+", seen from behind, back view, face not visible",initial_pose="standing with the back to the viewer",seed=sd),1)
for sd in (1,2,3): add("S_주먹",f"f_i_fist_{sd}","img","/create-image-pixen",dict(description="tiny game action icon, pixel art object, solid 1px black outline, few flat bright colors, very simple bold shape filling the canvas, no face, no background, no text: one clenched human fist punching toward the viewer, light skin, short teal sleeve cuff at the wrist",image_size=dict(width=24,height=24),outline="single color black outline",detail="low detail",no_background=True,seed=sd*37),1)
# --- 두 번째 몬스터 8종과 물건(12-28 밤)
MOB=("cute Japanese and Korean indie game style pixel art monster, tiny low-resolution sprite, simple rounded readable silhouette, big simple dark eyes, bold 1px near-black outline, few flat colors with one shadow tone, "
 "colors that stand out on a dark dungeon floor, a little mischievous, not scary, no gore, no dithering, no background, no shadow. ")
M2=[("wisp","small round pale blue ghost flame spirit floating in the air, teardrop flame shape with a curled tip, two dark eyes, no arms, no legs"),
("frog","chubby round olive green frog sitting on four short legs, big bulging eyes on top of the head, wide closed mouth, pale yellow belly"),
("snail","small snail with a big heavy grey rock spiral shell, soft pale tan body, two short eye stalks"),
("acorn","round walking acorn bomb creature, brown acorn body, dark brown cap with a short burning fuse on top, two tiny feet, angry eyebrows, no arms"),
("ghost","small bedsheet ghost, white sheet with a wavy bottom hem floating in the air, two dark round eyes, a small stitched patch, no legs"),
("mimic","small wooden treasure chest monster with brass bands, lid slightly open showing small white square teeth and a pink tongue, two round eyes in the dark gap, two tiny feet"),
("shaman","tiny shaman wearing a big round wooden mask with two eye holes and three colored feathers, small dark red robe, holding a short crooked stick"),
("knight","small stubby walking suit of dull steel armor with a round bucket helmet with one dark horizontal slit, tiny red plume, holding a short wide sword, nobody inside")]
for n,d in M2:
    for sd in (1,2,3): v3("T_새몬스터",f"p_{n}_{sd}",d,32); T[-1]["body"]["description"]=MOB+d+". Standing still facing the viewer. Exactly one creature, centered."; T[-1]["body"]["seed"]=sd*151
IC2=dict(i_map="unrolled old parchment map with a red cross mark",i_bomb="round black bomb with a short lit fuse",i_smoke="small grey cloth pouch with a puff of grey smoke",i_bread="one round golden brown bread loaf",i_web="white spider web",
t_clover="four-leaf green clover",t_fang="one white curved fang on a red string necklace",t_boots="pair of small light brown leather boots",t_socks="pair of thick soft blue wool socks",t_thorn="dark green vest covered with small thorns",t_lens="round magnifying glass with a brass handle",t_candle="short thick white candle with a bright flame in a brass holder",
cat="small orange tabby cat sitting, facing the viewer",mirror="tall standing oval mirror with a cracked glass and a dark wooden frame",anvil="black iron blacksmith anvil on a tree stump with a small hammer on top",grave="small mossy grey round-top gravestone with a tiny flower in front")
for n,d in IC2.items():
    for sd in (1,2): add("U_새물건",f"f_{n}_{sd}","img","/create-image-pixen",dict(description="tiny game object icon, cute Japanese indie game style pixel art, flat straight-on front view, no side faces, solid 1px black outline, few flat colors, simple bold shape filling the canvas, no face unless it is an animal, no background, no text: "+d,image_size=dict(width=24,height=24),outline="single color black outline",detail="low detail",no_background=True,seed=sd*43),1)
# --- 새 몬스터 동작(정지 그림을 고른 뒤) + 다시 뽑기
CL2=dict(
wisp=("a small round blue ghost flame with two dark eyes","floating in the air",dict(walk="floats and bobs up and down in place, the flame tip flickers and sways. Seamless loop.",atk="shrinks back, then darts forward flaring its flame bigger, then returns to its starting shape.")),
frog=("a chubby olive green frog with big round eyes","sitting on four legs",dict(walk="hops in place: crouches low, then jumps up a little, then lands. Seamless loop.",atk="leans back, then opens its wide mouth and shoots its pink tongue forward, then pulls it back and returns.")),
snail=("a small tan snail with a big grey spiral rock shell","resting on the ground",dict(walk="crawls slowly in place, the soft body stretches and shrinks, the eye stalks sway. Seamless loop.",atk="pulls its head back into the shell, then rams the heavy shell forward, then returns to the starting pose.")),
acorn=("a round walking acorn with a brown cap and a burning fuse on top","standing on two tiny feet",dict(walk="marches in place angrily, tiny feet stepping left and right, the fuse spark flickers. Seamless loop.",atk="puffs up round and trembles, the fuse spark grows brighter, then returns to the starting pose.")),
ghost=("a small white bedsheet ghost with two dark eyes","floating in the air",dict(walk="floats in place, the wavy sheet hem ripples from side to side. Seamless loop.",atk="rises up and spreads the sheet wide, then swoops forward, then returns to the starting pose.")),
mimic=("a small wooden treasure chest monster with two eyes and two tiny feet","standing with the lid slightly open",dict(walk="waddles in place on tiny feet, the lid clacks open and shut. Seamless loop.",atk="opens the lid wide, then lunges forward and snaps the lid shut, then returns to the starting pose.")),
shaman=("a tiny creature in a violet hooded robe with a white round mask, holding a staff with golden bells","standing still holding the staff",dict(walk="walking in place with small steps, robe swaying, the bells swing. Seamless loop.",atk="lifts the staff high and shakes the bells, then points it forward, then returns to the starting pose. No magic effects drawn.")),
knight=("a small stubby hollow suit of steel armor with a bucket helmet and a red plume","standing still holding a short sword",dict(walk="walking in place with heavy clanking steps. Seamless loop.",atk="raises the short sword, then slashes it down forward, holds, then returns to the starting pose.")))
for n,(su,po,A) in CL2.items():
    for a,x in A.items():
        for d in ("south","north","west"):
            if os.path.exists(f"pixellab/start/{n}_{d}.png"): clip("V_동작2" if n not in ("shaman","knight") else "X_동작3",n,d,a,su+(", seen from behind, back view, face not visible" if d=="north" else ""),po,("Seen strictly from behind during the whole motion, the face is never shown. " if d=="north" else "")+x+STAY)
M3=[("shaman","tiny goblin child in a deep violet hooded robe that covers the whole body, wearing a plain smooth round white mask with two black dot eyes and one red dot on the forehead, holding a short wooden staff with three small golden bells"),
("knight","small stubby hollow suit of dull steel armor walking by itself, big round bucket helmet that is completely closed, only one wide black slit with two small glowing yellow eyes inside the black, no face, no skin, tiny red plume, holding a short wide sword down at its side")]
for n,d in M3:
    for sd in (4,5,6): v3("W_다시",f"p_{n}_{sd}",d,32); T[-1]["body"]["description"]=MOB+d+". Standing still facing the viewer. Exactly one creature, centered."; T[-1]["body"]["seed"]=sd*151
for n,d in dict(i_smoke="small brown cloth pouch tied with a string, one round puff of light grey smoke coming out of the top",t_thorn="one sleeveless brown leather vest with a row of white thorns on the shoulders, clothing item, no eyes, no face",cat="small orange tabby kitten sitting, facing the viewer, round face, two big round black eyes, cute and a little sad").items():
    for sd in (3,4,5): add("W_다시",f"f_{n}_{sd}","img","/create-image-pixen",dict(description="tiny game object icon, cute Japanese indie game style pixel art, flat straight-on front view, solid 1px black outline, few flat colors, simple bold shape filling the canvas, no background, no text: "+d,image_size=dict(width=24,height=24),outline="single color black outline",detail="low detail",no_background=True,seed=sd*43),1)
WP=dict(w_1="short rusty dagger with brown rust stains",w_2="old plain iron short sword with a chipped blade",w_3="woodcutter axe with a wooden handle",w_4="heavy square iron war hammer with a wooden handle",w_5="bright holy long sword with a golden guard and a white glowing blade",w_6="silver spear with a long shaft and a leaf-shaped tip",w_7="curved red dragon scale sword with a dark jagged edge",
a_1="brown leather tunic armor",a_2="grey chainmail shirt armor",a_3="shiny steel plate chest armor",a_4="pale blue crystal chest armor")
for n,d in WP.items():
    for sd in (1,2,3): add("Y_장비",f"f_{n}_{sd}","img","/create-image-pixen",dict(description="tiny game item icon, cute Japanese indie game style pixel art, "+("one single weapon drawn diagonally from bottom left to top right, handle at the bottom left" if n[0]=="w" else "one single empty armor piece, front view, nobody wearing it")+", solid 1px black outline, few flat colors, simple bold shape filling the canvas, no face, no hand, no background, no text: "+d,image_size=dict(width=24,height=24),outline="single color black outline",detail="low detail",no_background=True,seed=sd*61),1)
# --- 인트로 배경 다시(12-29): 인물 크기에 맞춘 밑그림(tools/bg_guide.py)을 따라 그린다
BG2=("pixel art game background, Japanese fantasy manga RPG, front view room seen slightly from above, wide empty clear floor across the whole bottom third, small-scale furniture sized for tiny chibi characters, "
 "clean crisp pixels, 1px dark outlines, muted moody colors, soft light pools, dark corners, no people, no characters, no text, no letters. ")
for n,d in dict(guild="inside of an adventurer guild hall at dawn: long low wooden reception counter on the right with papers and a candle, shelf full of ledgers and scrolls behind it, quest board with pinned paper notes, small window, wooden door on the left, hanging warm lanterns, dark wooden beams, plank floor",
 inn="tiny shabby attic bedroom at night: sloped wooden ceiling, single narrow bed with a blue patched blanket on the left, small window with moonlight falling on the plank floor, small desk with one lit candle and a book on the right, wooden stool, an old coat hanging on the wall, black darkness outside the room",
 deep="deep underground dungeon hall, dark violet-grey brick wall, thick cracked stone pillars, one tall black arched passage in the middle, broken stones along the wall, worn stone slab floor with cracks, cold faint violet mist, very dark and ominous").items():
    for st in (90,160,250,420):
        for sd in (1,2): add("Z_배경다시",f"bg2_{n}_{st}_{sd}","img","/create-image-pixflux",dict(description=BG2+d,image_size=dict(width=320,height=144),init_image=dict(file=f"pixellab/guide/{n}.png"),init_image_strength=st,outline="single color black outline",shading="medium shading",detail="medium detail",seed=sd*73),1)
# --- 이야기 연출 동작(12-29): 찌르기·찔림·기기·절뚝걸음·추락·쓰러짐, 그리고 나머지 배경
HB=CL["hero"][0]+", wounded, a red stain on his chest"
def act(b,n,src,d,subj,pose,text,seeds=(5,17,29),stay=" Same size, same colors, crisp pixel art, no effects, no shadow.",last=None):
    for sd in seeds:
        add(b,f"c_{n}_{sd}","clip","/animate-pixminimax",dict(first_frame=dict(file=f"pixellab/start/{src}_{d}.png"),description=text+stay,frame_count=8,no_background=True,direction=d,view="low top-down",subject_description=subj,initial_pose=pose,seed=sd),1)
        if last: T[-1]["body"]["last_frame"]=dict(file=f"pixellab/start/{last}.png")
B1="AA_이야기동작"
act(B1,"stab","leader","west",CL["leader"][0],"standing still, side view facing left","draws the long sword and holds it level at the hip with the blade pointing left, pulls it back, then steps forward and thrusts the blade straight forward to the left like a spear, arm fully stretched, sword perfectly horizontal, and holds the thrust. A straight stab, not a slash.")
act(B1,"hurt","herob","west",HB,"standing, side view facing left","is hit in the chest: the whole body jolts backward to the right, head thrown back, then he bends forward clutching his chest with both hands, his knees give way and he drops down onto both knees, head hanging low, and stays kneeling.")
act(B1,"down","herob","west",HB,"standing weakly, side view facing left","loses all strength: knees buckle, he sinks to his knees, then slowly topples forward and falls flat on his stomach on the ground, and lies there completely flat and still with his head to the left and his legs to the right.")
act(B1,"limp","herob","west",HB,"standing, side view facing left, hunched","limping forward in place very weakly, hunched over with one hand pressed on his chest wound, head hanging down, dragging one leg behind, body dipping low on every step. Seamless loop."+" He stays at the center.")
act(B1,"kneel","herob","west",HB,"standing weakly, side view facing left","slowly sinks down onto one knee, reaches one trembling hand forward and up to take something, then pulls the closed hand to his chest and stays kneeling with his head bowed.")
act(B1,"drop","herob","south",HB,"standing, facing the viewer","is falling through the air: both arms fly up above his head and wave, legs kick and dangle, hair and scarf blow straight upward, mouth open in shock. He keeps falling, flailing arms and legs, never touches any ground.")
FOEK=dict(thief="the dagger falls from his hand",archer="the bow hangs down from her hand",guard="he leans on the edge of his round shield",mage="he leans on his staff, then lets it sink",leader="he stabs the sword into the ground and leans on it")
for n,x in FOEK.items(): act(B1,f"kn_{n}",n,"west",CL[n][0],"standing still, side view facing left","is defeated and exhausted: staggers, "+x+", the knees give way and the character drops down onto both knees, head hanging low, shoulders slumped, and stays kneeling, breathing heavily.",(5,17))
BGD=dict(town="medieval village street at sunset: row of half-timbered houses with warm lit windows and tiled roofs, one round tree, hanging lantern, cobblestone street",
market="village market street in the afternoon: three wooden stalls with striped cloth awnings in red, blue and yellow, piles of fruit and small potion bottles on the counters, old brick wall behind, cobblestone floor",
smith="inside of a blacksmith workshop: big stone forge with a glowing fire, swords hanging on a wooden rack, workbench, iron anvil on a stump, barrel and crates, dark brick wall, stone floor",
train="fenced training yard at red sunset: wooden palisade fence, straw training dummies on wooden posts, wooden practice swords leaning on the fence, packed earth ground, purple hills",
shallow="first floor of an old dungeon: mossy violet-grey brick wall, stone stairs going up in an arched doorway on the left, two wall torches with warm light, hanging vines, small rocks, stone slab floor",
rain="dark narrow village street at night in the rain: half-timbered houses with a few dim lit windows, one street lamp, wet cobblestones with puddles reflecting the light",
shrine="small Japanese style shrine on a forest hill at dusk: red torii gate, tiny wooden shrine with a grey roof behind it, two stone lanterns glowing, stone path in the middle, dark green pine trees, grass",
tavern="inside of a cozy medieval tavern at night: stone fireplace with a fire in the middle, shelf of colorful bottles above a wooden bar, stacked barrels, hanging lanterns, long tables with beer mugs, plank floor",
forest="path through a deep green forest in the morning: tall thick tree trunks, dense leaves above, pale green light haze between the trees, bushes, dirt path across the bottom",
campnight="night camp in a forest clearing: starry dark blue sky with a full moon, dark pine tree line, two canvas tents left and right, log seats and a small crate, dark grass, empty space in the middle",
gate="entrance of a nameless deep dungeon in a rocky mountain at dusk: huge old carved stone arch with a pitch black opening, two wall torches, grey cliffs, dead trees, stone paving",
cliff="edge of a bottomless chasm deep inside a dark cave: rough dark blue rock wall on the left, broken stone ledge ending abruptly in the middle, pitch black emptiness on the right, small loose stones",
tomb="hidden ancient underground shrine chamber: huge black arched niche in the middle with a low stone altar step, thick stone pillars, two candles with violet flames, broken stones, cracked stone floor, faint violet light",
dawn="wide grassy hill outside at sunrise: big pale sun behind violet mountains, pink and orange sky, pine trees on both sides, green meadow with tiny white flowers, peaceful",
store="abandoned dungeon storage room: wooden shelves with dusty jars and boxes, stacked wooden crates and a barrel, small open treasure chest with a few scattered gold coins, one wall torch, dark brick wall, stone floor",
bridge="broken ancient stone bridge over a black underground abyss: low stone parapet with square posts, one gap where the bridge has collapsed on the right side, blue hanging lamps on chains, far dark rock spires, very dark",
shields="old guard room in a dungeon: many rusty round and kite shields hanging in a row on a dark brick wall, heavy arched wooden door with iron bands on the right, two torches, fallen shields on the stone floor",
ritual="forbidden underground library: tall bookshelves full of old books, dark arched niche in the middle, big glowing violet magic circle drawn flat on the stone floor, small candles with violet flames around it",
exit="last hall of a dungeon with the exit: wide stone staircase going up into bright warm dawn light in the middle right, thick stone pillars, dark violet brick walls on both sides, light falling on the stone floor")
for n,d in BGD.items():
    for st in (170,250):
        for sd in (1,2): add("AB_이야기배경",f"bg2_{n}_{st}_{sd}","img","/create-image-pixflux",dict(description=BG2.replace("front view room","front view scene").replace("small-scale furniture","small-scale things")+d,image_size=dict(width=320,height=144),init_image=dict(file=f"pixellab/guide/{n}.png"),init_image_strength=st,outline="single color black outline",shading="medium shading",detail="medium detail",seed=sd*73),1)
act("AC_기기","crawl","herolie","west",HB,"lying flat on his stomach on the ground, head to the left","crawls forward to the left very slowly on his stomach: stretches one arm out in front, pulls his body forward, then the other arm, legs dragging behind, head low. Always flat on the ground, never stands up. Seamless loop. He stays at the center.")
# --- 이야기 배경 3차(12-29): 밑그림 없이 수치 규격만으로. 344x144, 땅 시작 y=104, 아래 40줄은 인물이 서는 빈 바닥
SPEC=("Hand-pixelled background plate for a cutscene of a dark fantasy RPG, in the quality of the best late 16-bit Japanese RPG towns and dungeons. Eye-level front view, seen very slightly from above. "
"CANVAS: 344 x 144 px, strict 1 px grid, no blur, no smooth gradients, no anti-aliasing halos. "
"ROWS: y 0-47 = upper part, only secondary scenery (it is often cropped away). y 48-103 = the main scenery, all important things are complete inside this band. y 104 = the line where scenery meets the ground, straight and level over the full width. y 104-143 = open walkable ground, 40 px high, with nothing standing on it. "
"SCALE: a grown person would be 27 px tall. Door 34 px high and 18 px wide, window 12 x 13 px, barrel 13 x 16 px, crate 15 x 15 px, table 12 px high, lantern 6 x 9 px, brick 10 x 5 px, floor slab 22 x 9 px. "
"PIXEL STYLE: 1 px outlines in a very dark tint of each material, not pure black; every material has a 5-step colour ramp with hue shift (cool violet shadows, warm highlights); visible texture made of 1-3 px clusters: wood grain, chipped plaster, moss, worn stone edges. Shapes are irregular and hand-made, no two neighbours identical. Depth in 3 layers: dark detailed foreground edges, clear middle, paler far layer. Soft cast shadows on the ground 3-5 px deep below every object. "
"FORBIDDEN: people, animals, faces, text, letters, signs with writing, frame, border, black bars, UI, flat empty rectangles, copy-pasted repeating shapes, objects standing on the open ground. SCENE: ")
SC3=dict(
town="Small poor village at the edge of the continent at dusk. Four different crooked half-timbered houses side by side with narrow gaps, x 6-84, 96-160, 176-258, 272-338, each a different height, roof ridges between y 18 and y 34, eaves at y 52-58. Uneven clay-tile and slate roofs with missing tiles and moss, bent brick chimneys with thin smoke, dark timber beams 4 px thick over cream plaster with cracks, one door each, small leaded windows, 5 of them glowing warm amber #ffc56a, the others dark blue. Flower boxes, ivy climbing one corner, a rain barrel at x 166, a stack of firewood under the eaves at x 262, laundry line in one gap, a wrought-iron street lamp 40 px high at x 90 with a warm halo. Behind the gaps: far blue-violet hills and a church tower. Sky: deep blue at the top to dusty orange at the horizon, painted as ragged cloud bands. Ground: old rounded cobblestones 7 x 4 px in warm grey, worn, grass tufts in the joints, amber light pools below the lit windows.",
forest="Path through an old deep forest in the early morning. Seven massive ancient trees at irregular distances, trunks 16 to 26 px wide at x 14, 62, 108, 170, 226, 268, 322, slightly leaning, thick twisted roots spreading 10 px over the ground line, rough bark with vertical cracks, knot holes, moss on the left side and small shelf mushrooms. The crowns are above the picture: hanging branches with leaf clusters of 3-5 px in 5 greens fill y 0-40 with a ragged lower edge and small sky holes. Between the trunks two paler layers of thinner trunks fading into blue-green mist #9fc4ae. Undergrowth y 86-104: ferns with separate fronds, thorny bushes, a fallen mossy log at x 130-160, tiny white flowers. Five slanted pale sun rays falling from the upper left. Ground: packed earth path y 112-138 with two wheel ruts, small stones, fallen leaves, short grass edges above and below.",
train="Shabby training yard behind an adventurer guild at sunset. Back edge: an old palisade of uneven rough logs, each 6-8 px wide, tops at different heights between y 54 and y 64, some cracked, tied with rope at y 74 and y 92, one gap with a view to far purple hills. A weapon rack with 4 worn wooden training swords at x 30-62, a round straw archery target 22 px wide on a wooden tripod at x 86, a hay bale stack at x 262-300 with 3 bales, a barrel at x 312, a stone wall corner of the guild with a lit window at x 322-344, an old oak branch reaching in from the upper left. Sky: heavy orange and violet sunset clouds with lit lower edges, low sun partly hidden behind the hills at x 214. Ground: trampled dry earth in ochre and brown with footprints, scattered straw, scratches and long violet shadows of the palisade. Leave the middle x 110-250 in front of the palisade free, no dummies.")
def bg3(b,names,seeds,pro=True):
    for n in names:
        for sd in seeds:
            if pro: add(b,f"bg3_{n}_{sd}","img","/generate-image-v2",dict(description=SPEC+SC3[n],image_size=dict(width=344,height=144),no_background=False,seed=sd*41),40)
            else: add(b,f"bg3x_{n}_{sd}","img","/create-image-pixen",dict(description=SPEC+SC3[n],image_size=dict(width=344,height=144),detail="highly detailed",no_background=False,seed=sd*41),1)
bg3("BA_배경시험",("town","forest","train"),(1,2)); bg3("BB_배경시험x",("town","forest","train"),(1,2),False)
json.dump({"tasks":T},open("pixellab/plan.json","w"),ensure_ascii=False,indent=1)
if __name__=="__main__":
    from collections import OrderedDict
    s=OrderedDict()
    for t in T: a=s.setdefault(t["batch"],[0,0]); a[0]+=1; a[1]+=t["est"]
    for k,v in s.items(): print(k,"작업",v[0],"예상",v[1])
    print("합계",sum(v[0] for v in s.values()),sum(v[1] for v in s.values()), "글 길이 최대",max(len(t["body"].get("description",""))for t in T))
