# 일레븐랩스용 대사 목록: story.gd 에서 뽑아 연기 지시(태그)를 붙인다 -> voice/lines.json, /tmp/voice/index.html
import re,json,base64,io,os
from PIL import Image
t=open('story.gd').read(); L=[]
for l in t[t.index('const SCENE'):].split('\n'):
    m=re.match(r'"(\w+)": \[',l)
    if m: cur=m[1]; i=0
    for a,b in re.findall(r'\["(\w*)", "((?:[^"\\]|\\.)*)"[,\]]',l): L.append([f'{cur}_{i:03d}',a or 'n',b]); i+=1
TAG={}
def T(s):
    for x in s.strip().split('\n'): k,v=x.split(' ',1); TAG[k]=v
# 말하는 투(영어 태그). 앞의 intro_ 는 줄여 씀
T('''000 [deep voice] [slowly]
001 [slowly] [solemn]
002 [quietly] [wry]
003 [calm] [storytelling]
004 [softly] [lonely]
005 [softly] [wistful]
006 [quietly] [hopeful]
007 [warmly] [cheerful]
008 [shy] [polite]
009 [hesitant] [apologetic]
010 [quietly] [matter of fact]
011 [gruff] [teasing]
012 [gentle] [shy]
013 [worried] [softly]
014 [quietly] [slowly]
015 [hesitant] [softly]
016 [wry] [warmly]
017 [gruff] [sighs]
018 [pleading] [polite]
019 [gruff] [warmly]
020 [calm] [quietly]
021 [quietly] [firm]
022 [exhausted] [breathless]
023 [sad] [slowly]
024 [quietly] [resigned]
025 [storytelling] [slowly]
026 [wry] [softly]
027 [panting] [tired] [happy]
028 [softly] [slowly]
029 [quietly] [sad]
030 [softly] [lonely]
031 [tired] [softly]
032 [quietly] [sad] [slowly]
033 [wistful] [softly]
034 [calm] [softly]
035 [softly] [sincere]
036 [lonely] [hesitant]
037 [curious] [quietly]
038 [whispers] [excited] [nervous]
039 [calm] [confident]
040 [startled] [nervous]
041 [casual] [cold]
042 [playful] [casual]
043 [calm] [kind]
044 [warmly] [moved]
045 [warmly] [softly]
046 [laughs] [loud] [cheerful]
047 [annoyed] [mumbling]
048 [whispers] [moved]
049 [low voice] [serious]
050 [confused] [softly]
051 [sighs] [resigned]
052 [calm] [warmly]
053 [eager] [bright]
054 [amused] [dry]
055 [warmly] [softly]
056 [shy] [hopeful]
057 [long pause] [flat] [cold]
058 [ominous] [quietly]
059 [ominous] [slowly]
060 [whispers] [nervous]
061 [low voice] [commanding]
062 [ominous] [slowly]
063 [quietly] [tense]
064 [shouting] [panicked]
065 [breathless] [cold]
067 [calm] [chilling]
068 [confused] [softly]
069 [tense] [quietly]
070 [weak voice] [in pain] [shocked]
071 [cold] [emotionless]
072 [awkward] [quietly]
073 [quietly] [guilty]
074 [quietly] [slowly] [desolate]
075 [bleak] [quietly]
076 [weak voice] [bitter]
077 [whispers] [trembling voice] [crying]
078 [slowly] [strained]
079 [tense] [quietly]
080 [breathless] [tense]
081 [quietly] [slowly]
082 [ominous] [whispers]
083 [weak voice] [puzzled]
084 [quietly] [mysterious]
085 [very weak voice] [breathless] [sad]
086 [softly] [slowly] [sad]
087 [deep voice] [whispers] [slowly]
088 [very weak voice] [whispers]
089 [deep voice] [slowly] [soothing] [cruel]
090 [low voice] [tempting] [slowly]
091 [trembling voice] [suppressed anger]
092 [deep voice] [solemn] [slowly]
093 [deep voice] [solemn] [slowly]
094 [weak voice] [resolved]
095 [quietly] [determined]
096 [quietly] [hazy] [slowly]
097 [whispers] [disbelief]
098 [quietly] [amazed]
099 [ominous] [slowly]
100 [panicked] [breathless]
101 [deep voice] [calm] [indifferent]
102 [shouting] [frightened]
103 [quietly] [cold]
104 [sighs] [self mocking]
105 [quietly] [steady]
106 [low voice] [determined] [slowly]''')
T={('intro_'+k if len(k)==3 else k):v for k,v in TAG.items()}
T.update({k:v for k,v in (x.split(' ',1) for x in '''first_death_001 [whispers, many layers, eerie]
first_death_003 [deep, slow, amused]
first_death_005 [whispers, confused]
first_death_008 [quiet, realizing]
first_death_009 [determined, through gritted teeth]
meet_thief_000 [shocked, whispering]
meet_thief_001 [calm, tired]
meet_thief_002 [nervous, forced smirk]
fall_thief_000 [weak, sobbing, making excuses]
fall_thief_001 [quiet, bitter]
fall_thief_002 [deep, satisfied]
meet_archer_000 [sad, calm]
meet_archer_001 [bitter, restrained]
meet_archer_002 [guilty, resolute]
fall_archer_000 [weak, crying softly]
fall_archer_002 [deep, satisfied]
meet_guard_000 [heavy, reluctant]
meet_guard_001 [quiet anger]
meet_guard_002 [low, resigned]
fall_guard_000 [weak, regretful]
fall_guard_001 [flat, holding back tears]
fall_guard_002 [deep, satisfied]
meet_mage_000 [sharp, suspicious]
meet_mage_001 [cold, sarcastic]
meet_mage_002 [cold, decisive]
fall_mage_000 [gasping, urgent warning]
fall_mage_001 [startled, demanding]
fall_mage_002 [deep, then suddenly cold and sharp]
meet_leader_000 [mocking, relaxed]
meet_leader_001 [calm, unshaken]
meet_leader_002 [cold, contemptuous]
meet_leader_003 [quiet, fearless]
fall_leader_000 [gasping, disbelief, fear]
fall_leader_001 [flat, exhausted]
fall_leader_002 [deep, solemn, pleased]
again_001 [dry, tired]
ending_004 [gentle, relieved sigh]
ending_005 [cheerful, then gasps in shock]
ending_006 [soft, warm, smiling]
ending_007 [tearful, warm]
ending_011 [whispers, eerie, very close]'''.split('\n'))})
SAY={'intro_009':'음... 지하 일 층 슬라임 청소가 남아 있어요.','intro_010':'그의 등급은 맨 아래. 삼 년째 그대로였다.','intro_062':'지하 육 층. 팔 층. 그리고 십 층.',
 'intro_048':'이런 게... 동료구나.','intro_060':'무섭다. 하지만, 이제 혼자가 아니니까.','intro_022':'구백구십팔... 구백구십구... 천...!',
 'first_death_001':'일어나라... 약한 자여... 일어나라...','ending_011':'아직... 끝나지 않았다...'}
NT={'intro_059':'[ominous, slow]','intro_069':'[quiet, tense]','intro_080':'[breathless]','intro_086':'[very soft, slow]','first_death_000':'[cold, quiet]','ending_002':'[warm, moved]','ending_008':'[warm, soft]','ending_010':'[low, uneasy]'}
SC=dict(intro='인트로',first_death='첫 죽음',meet_thief='하루와 마주침',fall_thief='하루를 쓰러뜨림',meet_archer='시아와 마주침',fall_archer='시아를 쓰러뜨림',meet_guard='태오와 마주침',fall_guard='태오를 쓰러뜨림',meet_mage='리안과 마주침',fall_mage='리안을 쓰러뜨림',meet_leader='가온과 마주침',fall_leader='가온을 쓰러뜨림',again='같은 상대를 다시 만남',ending='결말')
BG={'black':'어둠','town':'마을','guild':'길드','market':'시장','smith':'대장간','train':'훈련장','shallow':'얕은 던전','rain':'비 오는 골목','inn':'다락방','shrine':'신사','tavern':'주점','forest':'숲길','campnight':'야영','gate':'던전 입구','deep':'깊은 던전','cliff':'낭떠러지','tomb':'석상의 방','void':'어둠 속','dawn':'새벽'}
place={}; b=''; cur=''
for l in t[t.index('const SCENE'):].split('\n'):
    m=re.match(r'"(\w+)": \[',l)
    if m: cur=m[1]; i=0; b=''
    for seg in re.findall(r'\["\w*", "(?:[^"\\]|\\.)*"(?:, \{.*?bg="\w+")?',l):
        g=re.search(r'bg="(\w+)"',seg); b=g[1] if g else b; place[f'{cur}_{i:03d}']=BG.get(b,''); i+=1
P=[('me','주인공 (나)','20살 청년','외톨이에 늘 약하다는 소리를 듣지만 포기를 모름. 앞에서는 수줍고 공손하다가, 배신 뒤로는 말수가 줄고 낮고 담담해짐. 악을 쓰기보다 속으로 참는 편','맑고 조금 여린 청년 목소리. 허세 없음','A gentle, earnest young Korean man, around 20 years old. Soft, slightly husky tenor voice, shy and polite, a little tired but quietly stubborn. Natural conversational Korean, close microphone, understated acting, never theatrical. Clean studio quality.'),
('n','해설','40대 남성','오래된 동화책을 덤덤히 읽어 주듯. 불쌍해하지 않고, 조용히 지켜보는 느낌','낮고 잔잔함. 느린 호흡','A calm Korean male storyteller in his 40s. Low, warm, slightly gravelly voice, slow and quiet pacing with long pauses, melancholic and restrained, like reading an old dark fairy tale at night. Intimate close microphone, studio quality.'),
('v','??? (반지의 목소리)','나이 알 수 없음','다정하게 달래는 것 같지만 속은 차가움. 절대 소리치지 않음. 복수가 하나 끝날 때마다 조금씩 만족스러워함','아주 낮고 느린 속삭임. 서두르지 않음','An ancient, inhuman male voice speaking Korean. Extremely deep, slow and breathy, almost whispering, seductive yet cold, with a faint hollow echo. Calm and patient, never shouting, unsettling and hypnotic.'),
('recep','길드 접수원','20대 초반 여성','매일 주인공을 맞아 주는 유일한 사람. 걱정이 많고 정이 깊음. 놀라면 말을 더듬음','밝고 따뜻함. 너무 높지 않게','A kind young Korean woman in her early 20s, a guild receptionist. Warm, bright but soft voice in a medium register, polite and caring, slightly shy, easily flustered. Not high-pitched, not cutesy. Natural and gentle.'),
('leader','가온 (대장·검사)','20대 후반 남성','자신감 있고 여유로움. 사람을 도구로 봄. 화내지 않아서 더 무서움. 마지막에만 처음으로 겁먹음','낮고 매끄러움. 차갑고 또렷함','A confident Korean man in his late 20s, leader of an elite adventurer party. Smooth, low, commanding baritone, relaxed and charismatic on the surface but cold and calculating underneath. Speaks slowly and clearly, never raises his voice.'),
('thief','하루 (도적)','20대 초반 남성','건들거리고 농담이 많지만 겁이 많음. 불리하면 변명함','가볍고 약간 코에 걸린 소리. 말이 빠름','A slim young Korean man in his early 20s, a sly thief. Light, slightly nasal and raspy voice, quick and casual, smirking tone that hides cowardice. Playful but untrustworthy.'),
('archer','시아 (궁수)','20대 중반 여성','차분하고 다정한 언니 같지만 결정적일 때 눈을 돌림. 죄책감을 안고 삶','중저음의 차분한 여자 목소리. 끝이 살짝 떨림','A calm Korean woman in her mid 20s, an archer. Low, clear and composed alto voice, quiet and kind with a trace of guilt and sadness. Speaks softly with short pauses.'),
('guard','태오 (방패병)','20대 후반 남성','덩치 크고 호탕함. 명령을 어기지 못하는 우직한 사람. 후회가 많음','굵고 울림 있는 소리. 웃을 땐 크게','A big, sturdy Korean man in his late 20s, a shield bearer. Thick, resonant chesty bass voice, hearty and loud when happy, heavy and slow when troubled. Honest and simple.'),
('mage','리안 (마법사)','20대 중반 남성','예민하고 까칠함. 똑똑하고 말이 짧음. 반지의 정체를 눈치챈 유일한 사람','얇고 서늘한 남자 목소리. 나른함','A slender Korean man in his mid 20s, an aloof mage. Thin, cool, slightly breathy tenor voice, languid and sharp-tongued, intellectual and easily annoyed. Precise pronunciation, low energy.'),
('vet','늙은 모험가','60대 남성','산전수전 다 겪은 술꾼. 툴툴대지만 눈치가 빠르고 뭔가를 알고 있음','걸걸하고 쉰 소리. 술기운','A Korean man in his 60s, a retired veteran adventurer. Hoarse, gravelly, whiskey-worn voice, gruff and teasing, slightly drunk, with hidden seriousness. Slow and weary.'),
('smithy','대장장이','50대 남성','무뚝뚝하지만 속정 깊음. 짧게 말함','굵고 투박함. 헛기침 섞임','A stocky Korean blacksmith in his 50s. Deep, rough and blunt voice, plain-spoken and grumpy but warm-hearted, like a caring uncle. Short, heavy phrases.')]
def pic(k):
    if k in('v','n'): im=Image.open('art/px/o_ring.png' if k=='v' else 'art/px/o_i_map.png'); c=Image.new('RGBA',(24,24)); c.paste(im,((24-im.width)//2,(24-im.height)//2)); im=c
    else:
        n='hero_a0w0' if k=='me' else 'm_'+k; q=json.loads(re.search(r'CHARS := (.*)',open('px_index.gd').read())[1])[n]; im=Image.open(f'art/px/{n}.png').crop((q['cx']-12,q['top']-1,q['cx']+12,q['top']+23))
    b=io.BytesIO(); im.resize((96,96),0).save(b,'PNG'); return 'data:image/png;base64,'+base64.b64encode(b.getvalue()).decode()
out=[]
for k,name,age,per,snd,pr in P:
    ln=[]
    for i,a,s in L:
        if a!=k or s.strip('.')=='': continue
        tg=T.get(i) or (NT.get(i,'') if k=='n' else ''); assert tg or k=='n',i
        sc=i.rsplit('_',1)[0]; ln.append(dict(id=i,w=SC[sc]+(' · '+place[i] if place.get(i) else ''),s=SAY.get(i,s),t=tg))
    out.append(dict(k=k,name=name,age=age,per=per,snd=snd,pr=pr,pic=pic(k),l=ln)); print(name,len(ln),sum(len(x['s'])+len(x['t']) for x in ln))
json.dump([dict(who=o['k'],name=o['name'],prompt=o['pr'],lines=[dict(id=x['id'],text=(x['t']+' '+x['s']).strip()) for x in o['l']]) for o in out],open('voice/lines.json','w'),ensure_ascii=False,indent=1)
os.makedirs('/tmp/voice',exist_ok=True); h=open('tools/voice_page.html').read().replace('/*DATA*/',json.dumps(out,ensure_ascii=False)); open('/tmp/voice/index.html','w').write(h)
print('줄',sum(len(o['l']) for o in out),'글자',sum(len(x['s'])+len(x['t'])+1 for o in out for x in o['l']))
