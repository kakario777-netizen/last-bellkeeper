# 대본(story.gd)을 고친 뒤: python3 tools/voice_sync.py [옛 대본]  -> 목소리 파일 번호를 새 순서로 옮기고 voice/lines.json 갱신. 새 줄은 voice/tags.txt 의 태그를 쓴다
import re,sys,os,json,subprocess,difflib
def parse(t):
    L=[]; cur=None
    for l in t[t.index('const SCENE'):].split('\n'):
        m=re.match(r'"(\w+)": \[',l)
        if m: cur=m[1]; i=0
        for a,b in re.findall(r'\["(\w*)", "((?:[^"\\]|\\.)*)"[,\]]',l): L.append((f'{cur}_{i:03d}',a or 'n',b)); i+=1
    return L
old=parse(open(sys.argv[1]).read() if len(sys.argv)>1 else subprocess.run(['git','show','HEAD:story.gd'],capture_output=True,text=True).stdout); new=parse(open('story.gd').read())
sm=difflib.SequenceMatcher(None,[x[1:] for x in old],[x[1:] for x in new],autojunk=False); mp={}
for a,b,n in sm.get_matching_blocks():
    for k in range(n): mp[old[a+k][0]]=new[b+k][0]
J=json.load(open('voice/lines.json')); T={l['id']:l['text'] for c in J for l in c['lines']}; P={c['who']:c for c in J}
files=[f[:-4] for f in os.listdir('voice') if f.endswith('.ogg')]
for f in files: os.rename(f'voice/{f}.ogg',f'voice/{f}.tmp')
for f in files:
    if f in mp: os.rename(f'voice/{f}.tmp',f'voice/{mp[f]}.ogg')
    else: os.remove(f'voice/{f}.tmp'); print('안 쓰게 된 목소리',f,T.get(f))
for f in os.listdir('voice'):
    if f.endswith('.import'): os.remove('voice/'+f)
G=dict(l.rstrip('\n').split(' ',1) for l in open('voice/tags.txt') if l.strip()) if os.path.exists('voice/tags.txt') else {}
SAY={'...속닥... ...속닥...':'일어나라... 약한 자여... 일어나라...','...속닥...':'아직... 끝나지 않았다...'}
inv={v:k for k,v in mp.items()}; need=[]; out={w:[] for w in P}
for i,w,t in new:
    if t=='......': continue
    o=inv.get(i); have=os.path.exists(f'voice/{i}.ogg')
    x=T[o] if o in T and have else (G[i] if i in G and '|' in G[i] else (G.get(i,'')+' '+SAY.get(t,t.strip('()')))).split('|')[-1].strip()
    out[w].append(dict(id=i,text=x))
    if not have: need.append((i,w,x))
for w in P: P[w]['lines']=out[w]
json.dump(J,open('voice/lines.json','w'),ensure_ascii=False,indent=1)
print('새로 뽑을 줄',len(need)); [print(*n) for n in need]
