# 픽셀랩 생성기: run.json 에 적힌 묶음(batches)만 plan.json 에서 골라 뽑는다.
# - batches 가 비어 있으면 남은 횟수만 확인한다(생성 없음).
# - 이미 뽑은 것은 건너뛴다. 다시 뽑으려면 run.json 의 "redo" 에 이름을 적는다.
# - 쓴 횟수가 max_spend 에 닿으면 멈춘다.
import json, os, sys, time, base64, urllib.request, urllib.error
API = os.environ.get("PIXELLAB_API", "https://api.pixellab.ai/v2")
T = os.environ.get("PIXELLAB_TOKEN", "").strip()
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = f"{HERE}/out"; os.makedirs(OUT, exist_ok=True)
WAIT = float(os.environ.get("PIXELLAB_WAIT", "5"))
log = {"time": time.strftime("%Y-%m-%d %H:%M UTC", time.gmtime()), "tasks": []}
def finish(msg, code=0):
    log["result"] = msg; json.dump(log, open(f"{OUT}/_log.json", "w"), ensure_ascii=False, indent=1); print(msg); sys.exit(code)
def req(method, path, body=None):
    url = path if path.startswith("http") else API + path
    h = {"Content-Type": "application/json", "Accept": "*/*", "User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/131.0 Safari/537.36"}
    if url.startswith(API): h["Authorization"] = "Bearer " + T
    r = urllib.request.Request(url, data=None if body is None else json.dumps(body).encode(), headers=h, method=method)
    for k in range(30):
        try:
            with urllib.request.urlopen(r, timeout=120) as f:
                d = f.read(); return json.loads(d) if f.headers.get_content_type() == "application/json" else d
        except urllib.error.HTTPError as e:
            t = e.read()[:600].decode(errors="replace"); print("HTTP", e.code, method, path, t)
            if e.code == 429 or (e.code >= 500 and method == "GET"): time.sleep(WAIT * 4); continue
            return {"_error": e.code, "_text": t}
        except OSError as e:
            print("연결 오류", e)
            if method != "GET": return {"_error": 0, "_text": str(e)}   # 돈이 두 번 나가지 않게 생성 요청은 되풀이하지 않는다
            time.sleep(WAIT)
    return {"_error": 429, "_text": "계속 바쁨"}
def left():
    b = req("GET", "/balance"); log["balance_raw"] = b
    return None if "_error" in b else (b.get("subscription") or {}).get("generations")
def png(obj, path):
    if isinstance(obj, dict) and obj.get("base64"): d = base64.b64decode(obj["base64"].split(",")[-1])
    elif isinstance(obj, str) and obj.startswith("http"): d = req("GET", obj)
    else: return 0
    if not isinstance(d, bytes) or d[:4] != b"\x89PNG": return 0
    os.makedirs(os.path.dirname(path), exist_ok=True); open(path, "wb").write(d); return 1
def find(o):   # 응답 안의 첫 그림
    if isinstance(o, dict):
        if o.get("base64"): return o
        for v in o.values():
            f = find(v)
            if f: return f
    elif isinstance(o, list):
        for v in o:
            f = find(v)
            if f: return f
    elif isinstance(o, str) and o.startswith("http") and ".png" in o: return o
def wait(r):
    ok = True; last = None
    for j in r.get("background_job_ids") or ([r["background_job_id"]] if r.get("background_job_id") else []):
        for _ in range(240):
            s = req("GET", f"/background-jobs/{j}")
            if s.get("status") not in ("processing", "pending", "queued"): break
            time.sleep(WAIT)
        last = s; ok = ok and s.get("status") == "completed"; print("  작업", j, s.get("status"))
    return ok, last
def fill(o):   # {"file": "경로"} -> 그림
    if isinstance(o, dict):
        if set(o) == {"file"}: return {"type": "base64", "base64": base64.b64encode(open(f"{HERE}/../{o['file']}", "rb").read()).decode(), "format": "png"}
        return {k: fill(v) for k, v in o.items()}
    return [fill(v) for v in o] if isinstance(o, list) else o
def cid(name):
    f = f"{OUT}/{name}/id.json"; return json.load(open(f))["id"] if os.path.exists(f) else None

if not T: finish("키가 없습니다. PIXELLAB_API_KEY 를 등록하세요.")
run = json.load(open(f"{HERE}/run.json")); plan = json.load(open(f"{HERE}/plan.json"))
start = left(); log["before"] = start; print("남은 횟수:", start)
if start is None: finish("키가 맞지 않거나 접속이 안 됩니다.")
if run.get("schema"):   # 요청 규격만 받아 둔다(횟수 안 씀)
    D = req("GET", "/openapi.json"); C = D["components"]["schemas"]; o = {}
    def ref(x):
        for m in __import__("re").findall(r'schemas/([A-Za-z0-9_]+)', json.dumps(x)):
            if m not in o: o[m] = C[m]; ref(C[m])
    for p in run["schema"]: v = D["paths"][p]["post"]; o[p] = v.get("description"); ref(v["requestBody"])
    json.dump(o, open(f"{OUT}/_schema.json", "w"), ensure_ascii=False, indent=1)
if not run["batches"]: finish("확인만 했습니다. 생성 없음.")
if run.get("fetch_tiles"):   # 이미 만든 타일을 다시 받기(횟수 안 씀)
    L = req("GET", "/tiles-pro?limit=30"); json.dump(L, open(f"{OUT}/_tiles_list.json", "w"), ensure_ascii=False, indent=1)
    for x in L.get("tiles") or []:
        i = x.get("id") or x.get("tile_id")
        if run["fetch_tiles"] not in json.dumps(x, ensure_ascii=False): continue
        g = req("GET", f"/tiles-pro/{i}"); c = 0
        for k, u in (g.get("storage_urls") or {}).items(): c += png(u, f"{OUT}/tl_{i[:8]}/{str(k).split('_')[-1]}.png")
        log["tasks"].append([f"tl_{i[:8]}", c, str(x)[:160], [str(v)[:80] for v in g][:12]])
todo = [t for t in plan["tasks"] if t["batch"] in run["batches"] and (t["name"] in run.get("redo", []) or not os.path.exists(f"{OUT}/{t['name']}/done.json"))]
if sum(t["est"] for t in todo) > run["max_spend"]: finish(f"예상 {sum(t['est'] for t in todo)}회가 한도 {run['max_spend']}회를 넘어 시작하지 않음")
def one(t):
    n = t["name"]; done = f"{OUT}/{n}/done.json"
    body = fill(t["body"])
    if t.get("char"):
        body["character_id"] = cid(t["char"])
        if not body["character_id"]: log["tasks"].append([n, "먼저 만들 캐릭터가 없음"]); return
    print("==", n); r = req("POST", t["path"], body)
    if "_error" in r: log["tasks"].append([n, r]); return
    ok, last = wait(r); saved = 0
    if t["kind"] in ("char", "state"):
        c = r.get("character_id") or (last or {}).get("character_id") or ((last or {}).get("last_response") or {}).get("character_id")
        if c:
            i = req("GET", f"/characters/{c}")
            for d, u in (i.get("rotation_urls") or {}).items():
                if u: saved += png(u, f"{OUT}/{n}/{d}.png")
            os.makedirs(f"{OUT}/{n}", exist_ok=True); json.dump({"id": c, "size": i.get("size")}, open(f"{OUT}/{n}/id.json", "w"))
    elif t["kind"] == "anim":
        i = req("GET", f"/characters/{body['character_id']}"); g = r.get("animation_group_id")
        A = i.get("animations") or []
        S = [a for a in A if g and g == a.get("animation_group_id")] or [a for a in A if a.get("display_name") == t["body"].get("animation_name")][:1]
        json.dump(A, open(f"{OUT}/{t['char']}/animations.json", "w"), ensure_ascii=False, indent=1)
        for a in S:
            for d in a["directions"]:
                for k, u in enumerate(d["frames"]): saved += png(u, f"{OUT}/{n}/{d['direction']}_{k}.png")
    elif t["kind"] == "tiles":
        i = r.get("tile_id") or (last or {}).get("tile_id") or ((last or {}).get("last_response") or {}).get("tile_id")
        g = req("GET", f"/tiles-pro/{i}")
        for k, u in (g.get("storage_urls") or {}).items(): saved += png(u, f"{OUT}/{n}/{str(k).split('_')[-1]}.png")
        if not saved: print(str(r)[:300], str(g)[:300])
    elif t["kind"] == "clip":   # 시작 그림 하나로 만든 동작: 0번은 시작 그림
        for k, u in enumerate(((last or {}).get("last_response") or {}).get("images") or []): saved += png(u, f"{OUT}/{n}/{k}.png")
        if not saved: log["tasks"].append([n, str(last)[:400]])
    else: saved += png(find(last) or find(r), f"{OUT}/{n}/img.png")
    log["tasks"].append([n, "완료" if ok and saved else "실패", saved])
    if ok and saved: os.makedirs(f"{OUT}/{n}", exist_ok=True); json.dump({"saved": saved}, open(done, "w"))
from concurrent.futures import ThreadPoolExecutor
def safe(t):
    try: one(t)
    except Exception as e: log["tasks"].append([t["name"], "오류 " + repr(e)[:200]])
for dep in (False, True):   # 캐릭터를 먼저, 그 캐릭터를 쓰는 동작은 다음에
    with ThreadPoolExecutor(5) as ex: list(ex.map(safe, [t for t in todo if bool(t.get("char")) == dep]))
end = left(); log["after"] = end; log["used"] = start - end if end is not None else None
finish(f"끝. 남은 횟수 {end}, 사용 {log['used']}")
