extends RefCounted
# 화면과 상관없는 게임 규칙. 자동 플레이 시험도 이 파일만 돌린다.
const D := preload("res://data.gd")
const Du := preload("res://dungeon.gd")
const Story := preload("res://story.gd")
const W := Du.W
const DIRS: Array[Vector2i] = [Vector2i(0,1), Vector2i(0,-1), Vector2i(-1,0), Vector2i(1,0)] # 아래 위 왼 오른
var rng := RandomNumberGenerator.new()
var seed_ := 0
var du            # 지금 층(dungeon.gd)
var grid := PackedByteArray()
var seen := PackedByteArray()   # 가 본 칸 0/1
var vis := {}                   # 지금 보이는 칸
var depth := 1
var objs := {}
var mons := []
var p := {}
var turn := 0
var swung := false # 이번 턴에 때렸는가
var kills := 0
var bosses := 0
var nid := 1
var stop_t := 0
var ev := []        # 화면에서 재생할 일들
var pend := {}      # 고르기 창
var lvq := 0
var dead := false
var won := false
var killer := ""
var mode := "free"      # free 일반 / story 스토리(지하 30층에서 위로)
var slain := []         # 쓰러뜨린 옛 동료(부활해도 남는다)
var met := []           # 말을 나눠 본 옛 동료
var zone := []          # 다음 턴에 터질 자리들 [{c:[칸], v:피해, who:id, bomb}]
var haz := {}           # 불길·독안개가 깔린 칸 {칸: {k, n}}
func cap() -> int: return 4 + int(p.get("bagx", 0)) - (3 if p.get("vow", "") == "bag" else 0) + (relics().size() if has("together") else 0) + (1 if has("back") else 0) - (1 if has("empty") and p.get("vow", "") == "bag" else (2 if has("empty") else 0)) # 가방 칸
func relics() -> Array: return p.scr.filter(func(k): return D.SCROLL[k].has("relic"))
func cdl(k: String) -> int: return p.cd if k == "smash" else int(p.cds.get(k, 0)) # 기술마다 남은 턴
func has(k: String) -> bool: return p.tt.has(k)
var ft := 0             # 이 층에 머문 턴
var been := {}          # 이 층에서 들어가 본 방 {번호: true}
var nt := {}            # 이번 판에 되새기는 수첩 줄 {이름: 1 또는 2(밑줄)}
var learn := []         # 이번 판에 새로 적을 줄
var rec := []           # 마지막 다섯 턴 [턴, 한 일, [[누가, 피해]], 남은 생명력]
var did := ""; var hurts := []   # 이번 턴에 한 일과 맞은 것
var trace := {}         # 앞선 짐꾼의 흔적 {tae: 찾은 수}
var hint := {}          # 옛 동료의 흔적
var boon := {}          # 쓰러뜨린 동료에게서 {thief: "wep" 또는 "name"}
var lose := {}          # 동료마다 진 횟수
var gave := {}          # 돌려준 유품
var mine := []          # 내가 그린 마법진 {c, v}
var gift := {}          # 지난번의 내가 남긴 것 {k, depth, who}
var found := []         # 이번 판에 처음 해 본 섞기
var stone := {}         # 석상: 옛 동료를 쓰러뜨리고 올라선 층과 그때의 나 {d, p}
var rnd := {}           # 잠깐 기억: hit 방금 맞음, wait 방금 대기, free 층에서 맞은 수, zz 잠든 적 처치, pot 물약
func note(k: String) -> int: return nt.get(k, 0)
func nv(k: String, a: float, b: float, o := 0.0) -> float: return [o, a, b][note(k)] # 수첩 줄에 따른 값

func ix(x: int, y: int) -> int: return y * W + x
func pos(i: int) -> Vector2i: return Vector2i(i % W, i / W)
func say(s: String, c := "w") -> void: ev.append({t="say", s=s, c=c})

# ------------------------------------------------ 새 판
func new_run(s: int, meta: Dictionary) -> void:
	seed_ = s
	rng.seed = hash([s, "play"])
	var vw: String = meta.get("vow", "") if meta.get("mode", "free") == "free" else ""
	var ps: Dictionary = meta.get("pas", {}) if vw != "noring" else {}
	p = {x=0, y=0, dir=0, hp=32, mhp=32, mp=6, mmp=6, atk=5 + int(ps.get("atk", 0)), def=int(ps.get("def", 0)), lv=1, xp=0, coin=0,
		wep=0, arm=0, skill={}, cd=0, pot=1, scr=[], buff={}, tr="", luck=int(ps.get("luck", 0))}
	p.mhp += 3 * int(ps.get("hp", 0)); p.hp = p.mhp
	p.mmp += 2 * int(ps.get("mp", 0)); p.mp = p.mmp
	match str(meta.get("start", "")):
		"potion": p.pot += 2
		"bolt": p.scr.append("bolt")
		"wep": p.wep = 1
		"arm": p.arm = 1
		"fire": p.skill["fire"] = 1
		"bomb": p.scr.append_array(["bomb", "bomb"])
		"trinket": p.tr = D.TRINK.keys()[rng.randi() % D.TRINK.size()]
	mode = meta.get("mode", "free"); slain = meta.get("slain", []).duplicate(); met = meta.get("met", []).duplicate(); zone = []
	p.mhp += 5 * slain.size(); p.hp = p.mhp; p.atk += slain.size() # 반지가 기억하는 힘
	turn = 0; kills = 0; bosses = 0; nid = 1; dead = false; won = false; pend = {}; lvq = 0; stop_t = 0; ev = []; depth = 1; learn = []; rec = []; did = ""; hurts = []; rnd = {}; p.grit = 0.0; p.edge = false; p.tt = {}; p.w = int(meta.get("weight", 0)); gift = meta.get("gift", {}).duplicate(); found = []; mine = []; p.cds = {}; p.rum = int(meta.get("deaths", meta.get("runs", 0)))
	trace = meta.get("trace", {}).duplicate(); hint = meta.get("hint", {}).duplicate(); boon = meta.get("boon", {}).duplicate(); lose = meta.get("lose", {}).duplicate(); gave = meta.get("relic", {}).duplicate()
	if mode != "story": hint = {}; boon = {}
	p.vow = vw; p.bagx = int(ps.get("bag", 0)); p.mhp += 3 * int(meta.get("bonus", 0)); p.friend = false
	match vw:
		"fist": p.wep = 0; p.atk += 3
		"relic": for k in ["r_diary", "r_shoe"]: p.scr.append(k)
		"noring": p.w = 0
		"bag": p.pot = 0; p.scr = []
		"glass": p.mhp = maxi(12, p.mhp / 2)
		"famous": p.rum = 40
	p.hp = p.mhp
	if trace.get("tae", 0) >= 5: p.def += 1
	if trace.get("so", 0) >= 5: p.pot += 1
	for k in boon: if boon[k] == "wep": p.skill[D.SPOIL[k][1]] = 1
	nt = {}; for k in meta.get("pick", []).slice(0, 3 + int(ps.get("note4", 0))): if D.NOTE.has(k): nt[k] = clampi(int(meta.get("note", {}).get(k, 1)), 1, 2)
	p.pz = ps.duplicate(); stone = meta.get("stone", {}).duplicate(true) if mode == "story" else {}
	if meta.get("from", "") == "stone" and stone.size(): _rise()
	enter_floor()
	if meta.get("friend", false): _near({k="chest", rich=true}); p.pot += 1; say("구해 준 모험가가 먼저 와 있었다. '이번엔 내 차례야.'", "y")

func enter_floor() -> void:
	_build(); zone = []; haz = {}; p.buff.erase("bind"); ft = 0; been = {}; rnd.free = 0; rnd.first = true; rnd.crumb = false; rnd.snore = 0; rnd.flood = -1; mine = []; rnd.block = false
	grid = du.g.duplicate(); objs = {}; mons = []
	seen = PackedByteArray(); seen.resize(W * W); seen.fill(0)
	p.x = du.start.x; p.y = du.start.y; p.dir = 0
	_populate(); _extra(); look()
	for i in du.rooms.size(): if du.rooms[i].k == "start": been[i] = true

func _extra() -> void: # 특성, 반지의 무게, 지난번의 내가 남긴 것
	_story_extra()
	if has("hiss"):
		for m in mons: if m.st == "sleep": m.st = "roam"
		_reveal(false)
	if zone_no() == 2: for m in mons: if not m.foe and not m.boss and m.k != "hollow" and rng.randf() < .3: m.sh = true
	if p.tr == "purse" and turn > 0: _coin(6)
	_sense()
	if p.w >= 10 and depth > 1 and foe_key() == "" and rng.randf() < .4:
		var l := []; var rd: Dictionary = du.reach(du.start)
		for i in rd: if rd[i] >= 14 and grid[i] == 1 and not objs.has(i) and mon_at(pos(i)).is_empty(): l.append(i)
		if l.size(): var m := _mon("shadow", pos(l[rng.randi() % l.size()]), false); m.st = "roam"; say("원망이 그림자가 되어 이 층을 떠돈다.", "r")
	if p.get("debt", 0) == depth: p.debt = 0; _near({k="chest", rich=true}); say("도와준 모험가가 상자를 두고 갔다. '고마웠어.'", "y")
	if gift.get("depth", 0) == depth and gift.k != "weak":
		if gift.k == "item": _near({k="chest", rich=true}); say("지난번의 내가 숨겨 둔 상자다.", "y")
		else: _reveal(true); say("지난번의 내가 벽에 지도를 그려 두었다.", "y")
		gift = {}
func _sense() -> void: # 방의 낌새: 어디부터 갈지 고르게
	var o := {}; var l := []
	for i in du.rooms.size():
		var a: Dictionary = du.rooms[i]; var n := mons.filter(func(m): return m.k != "hollow" and a.r.has_point(Vector2i(m.x, m.y))).size()
		if a.k == "exit" and foe_key() != "": o[i] = "낯익은 기척"
		elif n >= 3 and a.k != "snore": l.append([i, "피 냄새"])
		elif D.SENSE.has(a.k): l.append([i, D.SENSE[a.k]])
	while l.size() and o.size() < 4: var q: Array = l.pop_at(rng.randi() % l.size()); o[q[0]] = q[1]
	rnd.sense = o
func _any(o: Dictionary) -> void: # 계단·상점 아닌 아무 방
	var l: Array = du.rooms.filter(func(a): return not a.k in ["start", "shop", "exit", "flood", "armor"])
	if l.size(): _put(l[rng.randi() % l.size()], o)
func _story_extra() -> void:
	if has("watch") and turn > 0: p.buff["def"] = maxi(15, int(p.buff.get("def", 0)))
	if boon.get("thief", "") == "name": p.coin += 4
	if trace.get("do", 0) >= 5:
		for a in du.rooms: if a.k == "shop": for y in range(a.r.position.y - 1, a.r.end.y + 1): for x in range(a.r.position.x - 1, a.r.end.x + 1): seen[ix(x, y)] = 1
	if relics().is_empty() and depth >= 2 and rng.randf() < (.4 if mode == "free" else .28): # 유품
		var l: Array = D.SCROLL.keys().filter(func(k): return D.SCROLL[k].has("relic")); var nw: Array = l.filter(func(k): return not gave.has(k))
		if nw.size() and rng.randf() < .8: l = nw
		_any({k="relic", s=l[rng.randi() % l.size()]})
	if relics().size() and not objs.values().any(func(o): return o.k == "event" and o.s == "fire") and rng.randf() < .55: _any({k="event", s="fire"})
	var pl: Array = D.PORTER.keys().filter(func(k): return trace.get(k, 0) < 5)
	if pl.size() and depth >= 2 and rng.randf() < (.38 if mode == "free" else .2): _any({k="trace", s=pl[rng.randi() % pl.size()]})
	if mode == "story":
		for d in Story.FOES: # 만나기 두 층 전부터 흔적이 있다
			var f: String = Story.FOES[d]
			if depth <= d and depth > d - 3 and not f in slain and hint.get(f, 0) < 3: _any({k="hint", s=f})
		for m in mons:
			if not m.foe: continue
			m.help = hint.get(m.k, 0) >= 3
			if lose.get(m.k, 0) >= 6: m.hp = int(m.mhp * .85)
	if p.rum >= 18 and rng.randf() < .07: _any({k="event", s="hunterman"})
	if p.rum >= 25 and rng.randf() < .25:
		say("구경꾼 괴물이 손가락으로 함정들을 가리킨다.", "g")
		for o in objs.values(): if o.k == "trap": o.seen = true
	if p.rum >= 40 and depth == 1 and turn == 0: _near({k="chest", rich=true}); say("벽의 내 낙서 앞에 누가 상자를 두고 갔다.", "y")
func _near(o: Dictionary) -> void: # 시작한 자리 가까이에 놓는다
	var rd: Dictionary = du.reach(du.start)
	for i in rd: if rd[i] >= 2 and grid[i] == 1 and not objs.has(i) and mon_at(pos(i)).is_empty(): objs[i] = o; return
func _reveal(trap: bool) -> void:
	for t in W * W:
		if grid[t] == 0 or grid[t] == Du.BLOCK: continue
		for y in range(-1, 2):
			for x in range(-1, 2): seen[t + y * W + x] = 1
	if trap: for o in objs.values(): if o.k == "trap": o.seen = true
func mix(k: String) -> void: # 섞기를 알아냈다
	if not k in found: found.append(k); say("섞기: %s. %s!" % D.MIX[k], "y")
func zone_room(k: String) -> Dictionary: # 지금 서 있는 방이 그 방인가
	for a in du.rooms: if a.k == k and a.r.has_point(pv()): return a
	return {}
func _build() -> void:
	du = Du.new(); du.big = mode == "story"; du.build(seed_, depth)
	if mode != "story" or depth != int(rnd.get("d0", 1)): return
	for d in [Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0)]: # 되살아나는 석상
		var c: Vector2i = du.start + d; var i := ix(c.x, c.y)
		if du.g[i] != 1: continue
		var n: int = du.reach(du.start).size(); du.g[i] = Du.BLOCK
		if du.reach(du.start).size() == n - 1: du.block[i] = "idol"; return
		du.g[i] = 1
func floor_no() -> int: return Story.LAST + 1 - depth if mode == "story" else depth
func foe_key() -> String: # 이 층을 지키는 옛 동료
	var k: String = Story.FOES.get(depth, "") if mode == "story" else ""
	return "" if k in slain else k
func _spots(rm: Dictionary) -> Array: # 물건·괴물을 놓을 빈 칸(문 앞은 비운다)
	var o := []; var r: Rect2i = rm.r
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := Vector2i(x, y)
			if grid[ix(x, y)] != 1 or objs.has(ix(x, y)) or not mon_at(c).is_empty(): continue
			var ok := true
			for d: Vector2i in DIRS: if grid[ix(x + d.x, y + d.y)] in [2, 3, 5, 6]: ok = false
			if ok: o.append(c)
	return o
func _put(rm: Dictionary, o: Dictionary) -> void:
	var l := _spots(rm)
	if l.size(): var c: Vector2i = l[rng.randi() % l.size()]; objs[ix(c.x, c.y)] = o
func _trap() -> Dictionary:
	var l := ["spike", "dart", "rock", "curse", "warp"]
	if depth >= 2: l.append_array(["web", "alarm"])
	if depth >= 2 and mode == "free": l.append("pit") # 스토리는 위로 올라가는 이야기라 떨어지는 함정이 없다
	if depth >= 3: l.append_array(["fire", "gas"])
	var t: String = l[rng.randi() % l.size()]
	return {k="trap", s=t, seen=t == "spike" or rng.randf() < .3 + .2 * p.luck}
func _populate() -> void:
	_zone_rule()
	var evs: Array = D.EVENT.keys().filter(func(k): return mode == "story" or not D.EVENT[k].has("story")); evs.erase("fire"); evs.erase("ringroom"); evs.erase("hunterman")
	var safe: Dictionary = du.reach(du.start)
	for rm in du.rooms:
		match rm.k:
			"treasure":
				_put(rm, {k="chest", rich=true})
				if rng.randf() < .5: _put(rm, _trap())
			"shop": _put(rm, {k="shop"}); _put(rm, {k="coin", v=rng.randi_range(4, 9) + depth})
			"library": if rng.randf() < .55: _put(rm, {k="scroll"})
			"store": _put(rm, {k=["coin", "potion", "chest"][rng.randi() % 3], v=3 + depth, rich=false})
			"camp": _put(rm, {k="event", s="fire"})
			"shrine": _put(rm, {k="shrine"})
			"event":
				if p.w >= 5 and rng.randf() < .3: _put(rm, {k="event", s="ringroom"})
				else: _put(rm, {k="event", s=evs[rng.randi() % evs.size()]})
			"snore": # 잠든 괴물 사이의 보물
				_put(rm, {k="chest", rich=true}); _put(rm, {k="coin", v=6 + depth * 2})
				for n in 3: var l := _spots(rm); if l.size() > 2: var m := _mon(_pick(), l[rng.randi() % l.size()], false); m.st = "sleep"
			"runner": var l := _spots(rm); if l.size(): var m := _mon("runner", l[rng.randi() % l.size()], false); m.st = "sleep"
			"echo": _put(rm, {k="coin", v=4 + depth}); for n in 2: var l := _spots(rm); if l.size(): _mon(_pick(), l[rng.randi() % l.size()], false)
			"armor":
				for n in 3: _put(rm, {k="trap", s="spike", seen=true, ph=0})
				var l := _spots(rm); if l.size(): var m := _mon("hollow", l[rng.randi() % l.size()], false); m.st = "hollow"
			"flood": for n in 3: _put(rm, {k="chest", rich=false} if n else {k="scroll"})
			"pillar", "plain":
				_put(rm, [{k="coin", v=2 + depth}, {k="chest", rich=false}, _trap(), _trap()][rng.randi() % 4])
				if depth >= 3 and rng.randf() < .3: _put(rm, _trap())
				if depth >= 2 and rng.randf() < .22: _ice(rm)
		if rm.k == "grass":
			for c in _spots(rm): if rng.randf() < .45: objs[ix(c.x, c.y)] = {k="grass"}
		elif rng.randf() < .3 and rm.k != "start": _put(rm, {k="coin", v=rng.randi_range(1, 3) + depth / 2})
	for i in objs: # 상자인 척하는 괴물
		if objs[i].k == "chest" and depth >= 3 and rng.randf() < .16: objs[i].mimic = true
	# 복도 함정 조금: 계단·문 앞은 빼고, 외길이라 늘 눈에 보이는 가시만
	var hall := []
	for i in W * W:
		if grid[i] != 1 or safe.get(i, 0) < 8: continue
		var inroom := false
		for rm in du.rooms: if rm.r.has_point(pos(i)): inroom = true
		if not inroom and not (grid[i - 1] == 2 or grid[i + 1] == 2 or grid[i - W] == 2 or grid[i + W] == 2): hall.append(i)
	for n in mini(1 + depth / 3, hall.size() / 12): objs[hall[rng.randi() % hall.size()]] = {k="trap", s="spike", seen=true}
	# 괴물은 적지만 하나하나 위험하게
	var rs: Array = du.rooms.filter(func(a): return not a.k in ["start", "shop"])
	for n in mini(7, 3 + (depth + 1) / 3):
		var rm: Dictionary = rs[rng.randi() % rs.size()]
		var l := _spots(rm).filter(func(c): return safe.get(ix(c.x, c.y), 0) >= 9)
		if l.is_empty(): continue
		var nm := _mon(_pick(), l[rng.randi() % l.size()], rng.randf() < .3)
		if depth >= 4 and rng.randf() < (.55 if p.vow == "famous" else .1 + depth * .008): _habit(nm, D.HABIT.keys()[rng.randi() % D.HABIT.size()])
	if mode == "story":
		var k := foe_key()
		if k != "":
			var rd: Dictionary = du.reach(du.exit); var at := Vector2i(-1, -1)
			for i in rd: if rd[i] >= 1 and grid[i] == 1 and not objs.has(i) and mon_at(pos(i)).is_empty(): at = pos(i); break
			var m := _mon(k, at); m.foe = true; m.st = "stand"; m.hi = false; m.n = 0
	var bl: Array = Story.MID.get(depth, []) if mode == "story" else ([D.BOSS[(depth / 5 - 1) % 4]] if depth % 5 == 0 else [])
	for b in bl:
		var l2 := _spots(du.rooms.filter(func(a): return a.k == "exit")[0])
		if l2.size():
			var m := _mon(b, l2[rng.randi() % l2.size()], false)
			m.boss = true; m.st = "roam"
			if bl.size() > 1: m.hp = int(m.hp * .65); m.mhp = m.hp; m.atk *= .85
func _zone_rule() -> void: # 구역마다 다른 규칙. 물건을 놓기 전에 부른다
	var z := zone_no(); var lr: Array = du.rooms.filter(func(a): return not a.k in ["start", "exit", "shop", "flood", "armor"])
	if lr.is_empty(): return
	match z:
		0:
			for n in 2: _any({k="coin", v=2 + depth})
			if depth > 1 and rng.randf() < .45:
				var l := _spots(lr[rng.randi() % lr.size()]); if l.size(): _mon("packrat", l[rng.randi() % l.size()], false)
		1: # 방 안에 낭떠러지를 판다. 길이 끊기지 않을 때만
			for a in lr:
				if a.r.size.x < 5 or a.r.size.y < 4 or rng.randf() < .3: continue
				var c := Vector2i(rng.randi_range(a.r.position.x + 1, a.r.end.x - 2), rng.randi_range(a.r.position.y + 1, a.r.end.y - 2))
				for n in rng.randi_range(3, 6):
					var i := ix(c.x, c.y)
					if du.g[i] == 1 and c != du.start and c != du.exit:
						var n0: int = du.reach(du.start, true).size(); du.g[i] = Du.HOLE
						if du.reach(du.start, true).size() == n0 - 1: grid[i] = Du.HOLE
						else: du.g[i] = 1
					var q: Vector2i = c + DIRS[rng.randi() % 4]
					if q.x > a.r.position.x and q.y > a.r.position.y and q.x < a.r.end.x - 1 and q.y < a.r.end.y - 1: c = q
		3: for a in lr: if rng.randf() < .5: for n in 5: _put(a, {k="rune", c=rng.randi() % 3})
		4: for n in 3: _any({k="light", n=10})
	rnd.rune = -1
	if depth == 1 or _zone_of(depth - 1) != z: say(D.ZRULE[z], "y")
func _zone_of(d: int) -> int:
	var o := depth; depth = d; var z := zone_no(); depth = o; return z
func _wind() -> void: # 끊어진 다리: 바람이 모두를 한 칸 민다
	if zone_no() != 1: return
	var t := ft % 15
	if t == 12: rnd.wd = rng.randi() % 4; say("바람 소리가 커진다. 곧 %s 불어온다." % ["아래로", "위로", "왼쪽으로", "오른쪽으로"][rnd.wd], "r")
	if t != 0 or not rnd.has("wd") or ft < 12: return
	var d: Vector2i = DIRS[rnd.wd]; snd("whoosh"); say("거센 바람이 몰아쳤다!", "w")
	for m in mons.duplicate():
		if m.foe or m.boss or m.k == "hollow": continue
		var q := Vector2i(m.x, m.y) + d
		if grid[ix(q.x, q.y)] == Du.HOLE: _fallen(m)
		elif open(q) and mon_at(q).is_empty() and q != pv() and not grid[ix(q.x, q.y)] in [5, 6]: ev.append({t="move", who=m.id, fx=m.x, fy=m.y, x=q.x, y=q.y}); m.x = q.x; m.y = q.y
	var c := pv() + d
	if grid[ix(c.x, c.y)] == Du.HOLE: _fall()
	elif open(c) and mon_at(c).is_empty() and not grid[ix(c.x, c.y)] in [5, 6]: ev.append({t="pull", who=0, fx=p.x, fy=p.y, x=c.x, y=c.y}); p.x = c.x; p.y = c.y; _step()
func _fallen(m: Dictionary) -> void:
	mons.erase(m); kills += 1; ev.append({t="die", who=m.id, x=m.x, y=m.y}); say(mname(m) + _iga(mname(m)) + " 낭떠러지로 떨어졌다!", "y"); _xp(m.xp)
func _fall() -> void:
	snd("fall"); say("발밑이 허공이었다! 간신히 붙잡고 기어올랐다.", "r"); _harm(maxi(3, p.mhp / 6), "낭떠러지")
	if not dead and mon_at(du.start).is_empty(): ev.append({t="warp", x=du.start.x, y=du.start.y}); p.x = du.start.x; p.y = du.start.y
func _hollow(d: int) -> void: # 빈 갑옷이 내 걸음을 흉내 낸다
	for m in mons:
		if m.k != "hollow" or zone_room("armor").is_empty(): continue
		_shove(m, DIRS[d]); return
func _shove(m: Dictionary, d: Vector2i) -> bool:
	var q := Vector2i(m.x, m.y) + d
	if not open(q) or q == pv() or not mon_at(q).is_empty() or grid[ix(q.x, q.y)] in [2, 5, 6]: return false
	ev.append({t="move", who=m.id, fx=m.x, fy=m.y, x=q.x, y=q.y}); m.x = q.x; m.y = q.y
	var o: Dictionary = objs.get(ix(q.x, q.y), {})
	if o.get("k", "") == "trap" and o.s == "spike": mons.erase(m); objs.erase(ix(q.x, q.y)); snd("clink"); ev.append({t="die", who=m.id, x=q.x, y=q.y}); say("갑옷이 가시에 걸려 무너졌다. 안에서 장비가 쏟아졌다!", "y"); _gear(); _coin(5 + depth)
	return true
func _habit(m: Dictionary, h: String) -> void:
	var u: Array = D.HABIT[h]; m.hb = h; m.hp = maxi(3, int(m.hp * u[1])); m.mhp = m.hp; m.atk *= u[2]; m.xp = int(m.xp * u[3])
	if h == "sleepy": m.st = "sleep"
	if h == "twin":
		for d: Vector2i in DIRS:
			var c := Vector2i(m.x, m.y) + d
			if open(c) and grid[ix(c.x, c.y)] == 1 and mon_at(c).is_empty() and not objs.has(ix(c.x, c.y)) and c != pv(): var t := _mon(m.k, c, false); t.hb = h; t.hp = m.hp; t.mhp = m.hp; t.atk = m.atk; t.xp = m.xp; t.st = m.st; return
func zone_no() -> int: return clampi((depth - 1) / 6, 0, 4) if mode == "story" else (depth - 1) / 4 % 5 # 다섯 구역
func dd() -> int: return (depth + 1) / 2 if mode == "story" else depth # 이야기는 층이 두 배라 반으로 센다
func _pick() -> String:
	var q := dd(); var l := D.POOL.filter(func(a): return q >= a[1] and q <= a[2]); var t := 0
	for a in l: t += a[3]
	var x := rng.randi() % t
	for a in l:
		x -= a[3]
		if x < 0: return a[0]
	return "slime"
func _ice(rm: Dictionary) -> void: # 방 한가운데 얼음판. 얼음을 피해 돌아가는 길이 반드시 남을 때만 깐다
	var r: Rect2i = rm.r
	if r.size.x < 5 or r.size.y < 5: return
	var c := []
	for y in range(r.position.y + 1, r.end.y - 1):
		for x in range(r.position.x + 1, r.end.x - 1):
			var i := ix(x, y)
			if grid[i] == 1 and not objs.has(i) and mon_at(Vector2i(x, y)).is_empty(): c.append(i)
	if c.size() < 6: return
	var n0: int = du.reach(du.start).size(); var g0: PackedByteArray = du.g.duplicate()
	for i in c: du.g[i] = Du.BLOCK
	var ok: bool = du.reach(du.start).size() == n0 - c.size()
	du.g = g0
	if ok: for i in c: objs[i] = {k="ice"}

# ------------------------------------------------ 시야
func look() -> void:
	vis = {ix(p.x, p.y): true}
	var R := sight()
	for i in range(-R, R + 1):
		for e in [Vector2i(i, -R), Vector2i(i, R), Vector2i(-R, i), Vector2i(R, i)]: _ray(e, R)
	for i in vis:
		seen[i] = 1
		if objs.has(i) and objs[i].k == "trap" and (p.tr == "lens" or has("coward") or (note("rock") > 0 and (pos(i) - pv()).length() < nv("rock", 1.5, 3.5))): objs[i].seen = true
func _ray(e: Vector2i, R: int) -> void:
	for k in range(1, R + 1):
		var c := Vector2i(roundi(p.x + float(e.x) * k / R), roundi(p.y + float(e.y) * k / R))
		if c.x < 0 or c.y < 0 or c.x >= W or c.y >= W: return
		if Vector2(c - pv()).length() > R + .4: return
		vis[ix(c.x, c.y)] = true
		if opaque(c): return
func opaque(c: Vector2i) -> bool: # 벽과, 아무도 서 있지 않은 문은 시야를 막는다
	var t := grid[ix(c.x, c.y)]
	return t in [0, 3] or (t == 2 and c != pv() and mon_at(c).is_empty())
func sees(c: Vector2i) -> bool: return vis.has(ix(c.x, c.y))

const HPF := .0072; const HPS := .0074; const ATF := .0050; const ATS := .0059
const DA := 68; const DB := 34 # 이야기 층마다 세지는 정도: 9층까지, 그 뒤
func hard() -> int: return prog() if mode == "free" else int(mini(depth - 1, 8) * DA + maxi(0, depth - 9) * DB) # 이야기: 앞은 가파르고 뒤는 완만하게
func prog() -> int: return (depth - 1) * (78 if mode == "free" else 31)
func rooms_all() -> int: return du.rooms.filter(func(a): return a.k != "shop").size()
func hunt_at() -> int: return (90 if p.vow == "hunt" else (D.HUNT if mode == "free" else D.HUNT + 130)) + (70 if p.tr == "sand" else 0) + int(nv("hunter", 40, 80))
func _mon(k: String, at: Vector2i, awake := false) -> Dictionary:
	var i := hard()
	var b: Dictionary = D.MON[k]
	var f := 1.0 + i * (HPF if mode == "free" else HPS)
	var m := {id=nid, k=k, x=at.x, y=at.y, hp=int(b.hp * f), foe=false, n=0, guard=false, atk=b.atk * (1.0 + i * (ATF if mode == "free" else ATS)), def=b.def + int(i / 260.0), xp=int(b.xp * (1 + i * .003)), aw=awake, met=false, fz=0, fl=false, boss=false, st="hunt" if awake else ("sleep" if rng.randf() < .6 else "roam"), to=-1, lost=0}
	m.mhp = m.hp
	nid += 1; mons.append(m); return m
func mname(m: Dictionary) -> String: return (D.HABIT[m.hb][0] + " " if m.get("hb", "") != "" else "") + ("우두머리 " if m.boss else ("추격자 " if m.get("hunter", false) else "")) + D.MON[m.k].n

# ------------------------------------------------ 계산
func atk() -> float:
	var a: float = p.atk + D.WEP[p.wep][1]
	if p.buff.has("atk"): a *= 1.3
	if p.buff.has("weak"): a *= .7
	if p.buff.has("rage"): a *= 1.3
	if has("empty"): a += 4
	if p.tr == "glove": a += 5 if p.wep == 0 else 2
	if p.vow == "glass": a *= 1.5
	if p.buff.has("dark"): a *= 1 + nv("lampthief", .4, .7)
	if note("goblinking"): a *= 1 + maxi(0, cap() - p.scr.size()) * nv("goblinking", .04, .07)
	if note("moth") and seen_mons(7).size() == 1: a *= 1 + nv("moth", .15, .25)
	if has("four") and relics().size(): a *= 1.25
	if has("backs") and DIRS.filter(func(d): return not mon_at(pv() + d).is_empty()).size() >= 2: a *= 1.25
	if has("finger"): a += p.w / 2
	if has("blood"): a *= 1 + .7 * (1 - float(p.hp) / p.mhp)
	if has("flee") and rnd.get("back", -9) >= turn - 1: a *= 1.5
	if p.buff.has("poison"): a *= 1 + nv("shroom", .3, .5)
	if p.hp < p.mhp * .3: a *= 1 + nv("edge", .25, .4)
	if rnd.get("hit", -9) >= turn - 1: a *= 1 + nv("rat", .3, .5)
	if rnd.get("wait", -9) >= turn - 1: a *= 1 + nv("bat", .5, .8)
	return a
func dfn() -> int:
	var v: int = p.def + D.ARM[p.arm][1] - (2 if has("mist") else 0) - (1 if has("payback") else 0)
	if p.tr == "scarf": v += 1
	if note("threeshade") and seen_mons(7).size() >= 3: v += int(nv("threeshade", 3, 5))
	if has("tag"): v += mini(3, gave.size() / 3)
	if has("rats") and mons.filter(func(m): return m.st == "hunt" and sees(Vector2i(m.x, m.y))).size() >= 2: v += 2
	return v
func sight() -> int: return 3 if p.buff.has("dark") else (8 if p.tr == "candle" else 7) + note("archer") - (3 if p.vow == "dark" else 0)
func danger(i: int) -> bool: # 곧 터지거나 타고 있는 칸
	for z in zone: if i in z.c: return true
	return haz.has(i) and haz[i].k != "water"
func need() -> int: return 10 + p.lv * 9 + p.lv * p.lv
func credit() -> int: return int(((0 if turn < 40 else 1) + turn / 250 + (depth - int(rnd.get("d0", 1)) + 1) / 2 + bosses) * (1.5 if p.get("vow", "") != "" else 1.0))
func pv() -> Vector2i: return Vector2i(p.x, p.y)
func mon_at(c: Vector2i) -> Dictionary:
	for m in mons: if m.x == c.x and m.y == c.y: return m
	return {}
func spike_up(o: Dictionary, t := -1) -> bool: return ((turn if t < 0 else t) + int(o.get("ph", 0))) % 3 == 0
func open(c: Vector2i) -> bool: return Du.walk(grid[ix(c.x, c.y)])
func seen_mons(r := 6) -> Array:
	var o := []
	for m in mons: if absi(m.x - p.x) + absi(m.y - p.y) <= r and sees(Vector2i(m.x, m.y)): o.append(m)
	return o

# ------------------------------------------------ 내 행동 (true = 턴 씀)
func busy() -> bool: return dead or won or not pend.is_empty()
func move(d: int) -> bool:
	if busy(): return false
	p.dir = d
	var c: Vector2i = pv() + DIRS[d]
	var m := mon_at(c)
	if not m.is_empty() and m.k == "hollow": # 때려도 소용없다. 밀거나 자리를 바꾼다
		did = "밀기"; snd("clink")
		if not _shove(m, DIRS[d]): var oc := pv(); ev.append({t="move", who=0, fx=p.x, fy=p.y, x=c.x, y=c.y}); ev.append({t="move", who=m.id, fx=m.x, fy=m.y, x=oc.x, y=oc.y}); p.x = m.x; p.y = m.y; m.x = oc.x; m.y = oc.y
		_end(); return true
	if not m.is_empty():
		if not zone_room("echo").is_empty(): rnd.echo = rnd.get("echo", []) + [[turn + 3, ix(c.x, c.y), atk() * .8, d]]
		ev.append({t="atk", who=0, dir=d}); swung = true; did = "공격"; _guts(1)
		p.buff.erase("hide")
		if m.k in ["bat", "thief"] and not m.get("help", false) and m.fz <= 0 and rng.randf() < .2: ev.append({t="miss", who=m.id, x=m.x, y=m.y})
		else:
			var sneak: bool = m.st == "sleep"
			if sneak: say("잠든 틈을 노렸다!", "y")
			var wt: String = D.WEP[p.wep][2]
			if wt == "stun" and rng.randf() < .18: m.fz = maxi(m.fz, 1); say("묵직하게 들어갔다. 기절!", "y")
			_hurt(m, atk() * ((2.0 if wt == "sneak" else 1.4) + (.5 if note("sleep") > 1 else 0.0) if sneak else 1.0) - arm(m) + rng.randi_range(-1, 1), sneak or _first() or rng.randf() < (.22 if wt == "crit" else .08) + (.12 if p.tr == "needle" else 0.0) + (.035 * (7 - p.wep) if has("chip") else 0.0))
			_after(m)
			if wt == "burn" and m.hp > 0: _hurt(m, 3 + p.lv * .4, false)
			if wt == "sweep":
				for k in 4:
					var q := mon_at(pv() + DIRS[k])
					if not q.is_empty() and q.id != m.id and q.st != "stand": _hurt(q, atk() * .5 - q.def, false)
			if wt == "reach":
				var q := mon_at(c + DIRS[d])
				if not q.is_empty() and q.id != m.id and q.st != "stand": _hurt(q, atk() * .6 - q.def, false)
		_end(); return true
	var g := grid[ix(c.x, c.y)]
	if g == 3:
		grid[ix(c.x, c.y)] = 1
		ev.append({t="atk", who=0, dir=d}); snd("crack"); ev.append({t="fx", k="rock", x=c.x, y=c.y})
		say("금 간 벽이 무너지고 숨은 길이 드러났다!", "y"); _end(); return true
	if not Du.walk(g): return false
	did = "이동"
	if p.buff.has("bind"): snd("web"); p.buff["bind"] = maxi(1, p.buff["bind"] - 1); say("거미줄을 뜯어낸다.", "w"); _end(); return true
	var c0 := pv()
	if objs.get(ix(c.x, c.y), {}).get("k", "") == "ice" and p.tr != "boots" and not has("wet"): snd("slide")
	if g == 2: snd("door")
	while objs.get(ix(c.x, c.y), {}).get("k", "") == "ice" and p.tr != "boots" and not has("wet"): # 얼음 위에서는 멈출 때까지 미끄러진다
		var q: Vector2i = c + DIRS[d]
		if not open(q) or not mon_at(q).is_empty(): break
		c = q
	ev.append({t="move", who=0, fx=c0.x, fy=c0.y, x=c.x, y=c.y})
	for k in 4: if not mon_at(c0 + DIRS[k]).is_empty(): rnd.back = turn + 1
	p.x = c.x; p.y = c.y
	_step(); _hollow(d); _end(); return true
func wait() -> bool:
	if busy(): return false
	did = "대기"; rnd.wait = turn + 1
	_step_spike()
	for y in range(p.y - 2, p.y + 3): # 기다리면 주변을 살핀다
		for x in range(p.x - 2, p.x + 3):
			var o: Dictionary = objs.get(ix(x, y), {})
			if o.get("k", "") == "trap" and not o.seen and sees(Vector2i(x, y)) and rng.randf() < .5 + .15 * p.luck: o.seen = true; say("숨은 함정을 찾아냈다!", "g")
	_end(); return true
func skill(k: String) -> bool:
	if busy() or not p.skill.has(k): return false
	var s: Dictionary = D.SKILL[k]
	if p.mp < s.mp: say("마나가 모자라다.", "r"); return false
	if s.cd > 0 and cdl(k) > 0: say("아직 쓸 수 없다. (%d턴)" % cdl(k), "r"); return false
	var rk: int = p.skill[k]
	var fw: Vector2i = DIRS[p.dir]
	match k:
		"fire":
			var c := pv(); var hit := {}
			for i in 5:
				if not open(c + fw): break
				c += fw; hit = mon_at(c)
				if not hit.is_empty(): break
			if hit.is_empty(): say("그 방향에는 적이 없다.", "r"); return false
			ev.append({t="cast", dir=p.dir}); ev.append({t="shot", k="fire", fx=p.x, fy=p.y, x=c.x, y=c.y})
			if hit.k == "acorn": mix("fireacorn"); zone = zone.filter(func(z): return z.who != hit.id); mons.erase(hit); kills += 1; ev.append({t="die", who=hit.id, x=c.x, y=c.y}); _xp(hit.xp); _boom(c, 12 + p.lv * 2.5)
			var tr: Dictionary = objs.get(ix(c.x, c.y), {})
			if tr.get("k", "") == "trap" and tr.s == "web": mix("webfire"); objs.erase(ix(c.x, c.y)); _spread("fire", 1, 3, c)
			elif tr.get("k", "") == "grass": objs.erase(ix(c.x, c.y)); haz[ix(c.x, c.y)] = {k="fire", n=3}
			if haz.get(ix(c.x, c.y), {}).get("k", "") == "gas": _ignite(ix(c.x, c.y))
			_hurt(hit, (4 + p.lv * 1.4 + rk * 4 + atk() * .5) * (1 + nv("fire", .2, .4)), false)
		"frost":
			var hs := []
			for m in mons: if maxi(absi(m.x - p.x), absi(m.y - p.y)) <= 2: hs.append(m)
			if hs.is_empty(): say("가까운 적이 없다.", "r"); return false
			ev.append({t="cast", dir=p.dir}); ev.append({t="fx", k="frost", x=p.x, y=p.y})
			for m in hs:
				m.fz = (1 if m.boss or m.foe else 2) + (1 if rk >= 3 else 0); m.aw = true
				if water(ix(m.x, m.y)): mix("waterfrost"); m.fz += 2
				_hurt(m, 2 + p.lv * .8 + rk * 2.5 + atk() * .3, false)
		"smash":
			var m := mon_at(pv() + fw)
			if m.is_empty(): say("바로 앞에 적이 없다.", "r"); return false
			ev.append({t="atk", who=0, dir=p.dir, big=true})
			m.fz = 1
			_hurt(m, atk() * (1.7 + rk * .3) - arm(m), true); _push(m, fw); _after(m); p.cd = s.cd + 1
		"steal":
			var m := mon_at(pv() + fw)
			if m.is_empty(): say("바로 앞에 적이 없다.", "r"); return false
			ev.append({t="atk", who=0, dir=p.dir}); m.atk *= .75; _coin(2 + depth / 3); buff("atk", 9); _hurt(m, atk() * .6 - arm(m), false)
		"shot":
			var c := pv(); var hit := {}
			for i in 5:
				if not open(c + fw): break
				c += fw; hit = mon_at(c)
				if not hit.is_empty(): break
			if hit.is_empty(): say("그 방향에는 적이 없다.", "r"); return false
			ev.append({t="cast", dir=p.dir}); ev.append({t="shot", k="arrow", fx=p.x, fy=p.y, x=c.x, y=c.y}); _hurt(hit, atk() * 1.3 + p.lv - arm(hit), false)
		"brace": ev.append({t="fx", k="ring", x=p.x, y=p.y}); snd("block"); rnd.brace = turn + 1; say("발을 단단히 딛고 막을 준비를 했다.", "y")
		"circle":
			var l := seen_mons(5).filter(func(m): return m.st != "stand")
			if l.is_empty(): say("가까운 적이 없다.", "r"); return false
			l.sort_custom(func(a, b): return absi(a.x - p.x) + absi(a.y - p.y) < absi(b.x - p.x) + absi(b.y - p.y))
			var cs := []
			for d in [Vector2i.ZERO] + DIRS: var q: Vector2i = Vector2i(l[0].x, l[0].y) + d; if open(q): cs.append(ix(q.x, q.y))
			ev.append({t="cast", dir=p.dir}); mine.append({c=cs, v=12 + p.lv * 3 + atk() * .6, t=turn}); say("푸른 마법진을 그렸다. 다음 턴에 터진다.", "y")
	if s.has("foe"): p.cds[k] = s.cd + 1
	if s.mp > 0 and rng.randf() < nv("mage", .3, .5): say("숨을 고르니 마나가 들지 않았다.", "g")
	else: p.mp -= s.mp
	did = s.n; _guts(1); swung = true; _end(); return true
func potion() -> bool:
	if busy() or p.pot <= 0: return false
	if has("dry"): # 메마른 손
		var hs := seen_mons(2)
		if hs.is_empty(): say("가까운 적이 없다. 이 손으로는 마실 수 없다.", "r"); return false
		did = "독 뿌리기"; p.pot -= 1; snd("gas"); say("물약이 손에서 독으로 변해 튀었다!", "y"); ev.append({t="cast", dir=p.dir})
		for m in hs: _hurt(m, 14 + p.lv * 3, false)
		swung = true; _end(); return true
	if p.hp >= p.mhp: say("이미 멀쩡하다.", "w"); return false
	if has("drink"): buff("atk", 11)
	did = "물약"; rnd.pot = rnd.get("pot", 0) + 1; if rnd.pot == 4: _learn("potion")
	snd("potion"); p.pot -= 1; _heal(int(p.mhp * .45 * (1 + nv("potion", .3, .5)) * (1.35 if p.tr == "herb" else 1.0) * (1.5 if has("solo") and seen_mons(7).is_empty() else 1.0))); p.buff.erase("poison"); say("물약을 마셨다.", "g"); _end(); return true
func scroll(i: int) -> bool:
	if busy() or i >= p.scr.size(): return false
	var k: String = p.scr[i]
	if D.SCROLL[k].has("relic"): say(D.SCROLL[k].n + ". 모닥불까지 가져가자.", "w"); return false
	var hs := seen_mons(7)
	if k in ["bolt", "bomb", "rope", "oil", "horn"] and hs.is_empty(): say("보이는 적이 없다.", "r"); return false
	p.scr.remove_at(i); did = D.SCROLL[k].n
	snd({"bread": "eat", "bomb": "throw", "smoke": "smoke", "time": "time", "blink": "blink"}.get(k, "scroll"))
	ev.append({t="cast", dir=p.dir}); say(D.SCROLL[k].n + _j(D.SCROLL[k].n, "을", "를") + " " + D.SCROLL[k].v + "!", "y")
	if note("bookworm") and k in ["bolt", "heal", "time", "blink", "map"]: _heal(int(p.mhp * nv("bookworm", .1, .16)))
	hs.sort_custom(func(a, b): return absi(a.x - p.x) + absi(a.y - p.y) < absi(b.x - p.x) + absi(b.y - p.y))
	match k:
		"stone":
			var l := []; for t in vis: if grid[t] == 1 and mon_at(pos(t)).is_empty() and (pos(t) - pv()).length() >= 4: l.append(t)
			if l.is_empty(): l = [ix(p.x, p.y)]
			var t: int = l[rng.randi() % l.size()]; ev.append({t="shot", k="bomb", fx=p.x, fy=p.y, x=t % W, y=t / W})
			for m in mons: if not m.foe and not m.boss and m.st in ["hunt", "roam"] and not m.get("hunter", false): m.st = "roam"; m.met = false; m.to = t; m.lost = 0
			buff("hide", 4)
		"salve":
			for b in ["poison", "weak", "dark", "bind"]: p.buff.erase(b)
			_heal(int(p.mhp * .15))
		"rope": hs[0].fz = 4 if not (hs[0].foe or hs[0].boss) else 2; hs[0].aw = true; ev.append({t="shot", k="tongue", fx=p.x, fy=p.y, x=hs[0].x, y=hs[0].y})
		"oil": var at := Vector2i(hs[0].x, hs[0].y); ev.append({t="shot", k="bomb", fx=p.x, fy=p.y, x=at.x, y=at.y}); _spread("fire", 1, 4, at); haz.erase(ix(p.x, p.y))
		"horn": for m in hs: if not m.foe and not m.boss: m.st = "roam"; m.met = false; m.to = ix(du.start.x, du.start.y); m.lost = 0
		"dice":
			var x := rng.randi_range(1, 6); say("%d이 나왔다!" % x, "y")
			match x:
				1: buff("weak", 12)
				2: _harm(mini(p.hp - 1, p.mhp / 8), "주사위") if p.hp > 1 else null
				3: _coin(15)
				4: _heal(p.mhp / 3)
				5: buff("atk", 30)
				6: _trinket()
		"bolt":
			ev.append({t="flash"})
			for m in hs: ev.append({t="fx", k="bolt", x=m.x, y=m.y}); if water(ix(m.x, m.y)): mix("waterbolt"); _hurt(m, (14 + p.lv * 3) * (2 if water(ix(m.x, m.y)) else 1), true)
		"heal": _heal(int(p.mhp * .6)); p.buff.erase("poison")
		"time": stop_t = 5
		"bread":
			_heal(int(p.mhp * .25 * (1.35 if p.tr == "herb" else 1.0) * (1.5 if has("solo") and hs.is_empty() else 1.0))); buff("regen", 12)
			for m in hs: if m.k == "rat": m.fz = 4; mix("breadrat")
		"map":
			for t in W * W:
				if grid[t] == 0 or grid[t] == Du.BLOCK: continue
				for y in range(-1, 2):
					for x in range(-1, 2): seen[t + y * W + x] = 1
			for o in objs.values(): if o.k == "trap": o.seen = true
		"smoke":
			for y in range(-1, 2):
				for x in range(-1, 2): if open(pv() + Vector2i(x, y)): ev.append({t="fx", k="smoke", x=p.x + x, y=p.y + y})
			for m in mons: if not m.foe and m.st == "hunt": m.st = "roam"; m.met = false; m.lost = 0; m.to = -1
			buff("hide", 8)
			var near := mons.filter(func(m): return not m.foe and maxi(absi(m.x - p.x), absi(m.y - p.y)) <= 3 and sees(Vector2i(m.x, m.y)))
			if near.size() >= 2: mix("smoke"); for j in near.size(): _hurt(near[j], near[(j + 1) % near.size()].atk * 1.5, false); if near[j].hp > 0: near[j].st = "roam"; near[j].met = false
		"bomb":
			hs.sort_custom(func(a, b): return absi(a.x - p.x) + absi(a.y - p.y) < absi(b.x - p.x) + absi(b.y - p.y))
			var c := Vector2i(hs[0].x, hs[0].y); ev.append({t="shot", k="bomb", fx=p.x, fy=p.y, x=c.x, y=c.y}); if hs[0].k == "mimic" and hs[0].hp <= 26 + p.lv * 4: mix("bombmimic"); _hurt(hs[0], 999, false); _gear()
			_boom(c, 12 + p.lv * 2.5)
		"blink":
			var l := []
			for t in du.reach(pv()): if not vis.has(t) and grid[t] == 1 and not objs.has(t) and mon_at(pos(t)).is_empty(): l.append(t)
			if l.size():
				var c := pos(l[rng.randi() % l.size()]); ev.append({t="warp", x=c.x, y=c.y}); p.x = c.x; p.y = c.y
	if has("arrows") and rng.randf() < .25 and p.scr.size() < cap(): p.scr.append(k); say(D.SCROLL[k].n + _j(D.SCROLL[k].n, "을", "를") + " 다시 주웠다.", "g")
	_end(); return true

func _boom(c: Vector2i, v: float) -> void: # 둘레 3x3 폭발. 금 간 벽도 무너진다
	for y in range(-1, 2):
		for x in range(-1, 2):
			var q := c + Vector2i(x, y); var i := ix(q.x, q.y)
			if grid[i] == 3: snd("crack"); grid[i] = 1; say("폭발에 금 간 벽이 무너졌다!", "y")
			if not open(q): continue
			ev.append({t="fx", k="boom", x=q.x, y=q.y})
			if objs.get(i, {}).get("k", "") == "grass": objs.erase(i)
			var m := mon_at(q)
			if v > 0 and not m.is_empty() and m.st != "stand": _hurt(m, v, false)
func _first() -> bool:
	var f: bool = (has("first") or p.tr == "anklet") and rnd.get("first", false); rnd.first = false; return f
func _after(m: Dictionary) -> void: # 때린 뒤에 붙는 특성
	if has("fist"):
		rnd.cn = rnd.get("cn", 0) + 1 if rnd.get("cid", -1) == m.id else 1; rnd.cid = m.id
		if rnd.cn >= 4: rnd.cn = 0; if m.hp > 0: say("천 번째 주먹!", "y"); _hurt(m, atk() - arm(m), true)
	if has("five"):
		rnd.five = rnd.get("five", 0) + 1
		if rnd.five >= 5: rnd.five = 0; say("다섯. 반지가 터졌다!", "r"); _boom(pv(), 6 + p.lv * 1.5); _harm(mini(p.hp - 1, 2 + p.lv / 4), "반지") if p.hp > 1 else null
	if has("payback"): rnd.pay = 0
func _push(m: Dictionary, d: Vector2i) -> void: # 강타에 밀려난다
	if m.hp <= 0 or m.foe or m.boss or not mons.has(m): return
	var c := Vector2i(m.x, m.y); var q := c + d
	if grid[ix(q.x, q.y)] == Du.HOLE: _fallen(m); return
	if not open(q) or not mon_at(q).is_empty() or grid[ix(q.x, q.y)] in [5, 6]: return
	var ice := false
	while objs.get(ix(q.x, q.y), {}).get("k", "") == "ice" and open(q + d) and mon_at(q + d).is_empty() and not grid[ix(q.x + d.x, q.y + d.y)] in [5, 6]: ice = true; q += d
	ev.append({t="move", who=m.id, fx=m.x, fy=m.y, x=q.x, y=q.y}); m.x = q.x; m.y = q.y
	var o: Dictionary = objs.get(ix(q.x, q.y), {})
	if ice or objs.get(ix(q.x, q.y), {}).get("k", "") == "ice": mix("icepush"); _hurt(m, 6 + p.lv * 1.5, false)
	if o.get("k", "") == "trap" and o.s == "spike": mix("spikepush"); _hurt(m, 10 + p.lv * 2.5, true)
func arm(m: Dictionary) -> int: return maxi(0, m.def - int(nv("knight", 2, 4)))
func _guts(v: float) -> void: # 깡: 생명력이 절반 아래일 때만 찬다
	if dead or p.hp * 2 >= p.mhp: return
	var a := int(p.grit) / D.GRIT
	p.grit = minf(D.GRIT * 3, p.grit + v * (1.5 if p.tr == "stone" else 1.0) * (1 + nv("leader", .5, 1.0)))
	if int(p.grit) / D.GRIT > a: ev.append({t="grit", v=a + 1})
func guts() -> int: return int(p.grit) / D.GRIT
func gut(i: int) -> bool: # 턴을 쓰지 않는다
	if busy() or guts() <= i: return false
	p.grit = 0.0 if i == 2 else p.grit - D.GRIT * (i + 1)
	ev.append({t="cast", dir=p.dir}); snd("rage" if i == 2 else "good")
	match i:
		0: p.buff["grit"] = 9; say("이를 악물었다. 아직은 쓰러질 수 없다.", "y")
		1: stop_t = maxi(stop_t, 3); say("몸을 비틀어 틈을 만들었다! 두 번 더 움직일 수 있다.", "y")
		2: p.buff["rage"] = 3; say("악으로 깡으로!", "y")
	return true
static func why_key(w: String) -> String: # 죽은 까닭 -> 수첩 줄
	if w.begins_with("추격자"): return "hunter"
	for k in D.BOSS: if w.ends_with(D.MON[k].n): return k
	if w.begins_with("우두머리"): return "boss"
	if D.WHY.has(w): return D.WHY[w]
	for k in D.MON: if w == D.MON[k].n or w.ends_with(" " + D.MON[k].n): return k if D.NOTE.has(k) else ""
	return ""
func _learn(k: String) -> void: # 수첩에 적을 줄(한 판에 한 번씩)
	if not k in learn: learn.append(k)
func _hurt(m: Dictionary, v: float, crit: bool) -> void:
	if m.hp <= 0 or m.k == "hollow": return
	if m.get("sh", false): m.sh = false; m.aw = true; m.st = "hunt"; m.lost = 0; snd("block"); say("방패가 튕겨 나갔다! 이제 막을 것이 없다.", "y"); return
	if note("mask") and rnd.get("kinds", {}).has(m.k): v *= 1 + nv("mask", .12, .2)
	if m.hp >= m.mhp: v *= 1 + nv("frog", .4, .6)
	if has("grudge") and rnd.has("hitter"): v *= 1.6 if rnd.hitter == m.id else .8
	if has("payback"): v += rnd.get("pay", 0) * .6; rnd.pay = 0
	if gift.get("k", "") == "weak" and gift.who == m.k: v *= 1.3
	if m.hp > p.hp: v *= 1 + nv("boss", .15, .25)
	var z: bool = m.st == "sleep"
	if m.get("guard", false): snd("block"); v *= .3; say(D.MON[m.k].n + "의 방패에 막혔다!", "w")
	if pat(m) and m.st != "stand":
		if m.get("open", 0) > 0: v *= 1.6
		else:
			v *= D.PAT[m.k].k; snd("clink")
			if not rnd.has("tough"): rnd.tough = true; say("자세가 단단하다. 큰 공격을 피하고 빈틈을 노리자.", "y")
	var d := maxi(1, int(round(v * (1.6 if crit and v > 0 else 1.0))))
	if p.buff.has("rage"): _heal(int(ceil(mini(d, m.hp) * .5)))
	m.hp -= d; m.aw = true; m.met = true; m.st = "hunt"; m.lost = 0
	ev.append({t="hit", who=m.id, v=d, crit=crit, hp=maxi(0, m.hp), x=m.x, y=m.y})
	if m.k == "goblinking" and m.hp > 0: p.coin += 3; ev.append({t="pick", k="coin", s="+3"}); if int(4.0 * (m.hp + d) / m.mhp) > int(4.0 * m.hp / m.mhp): say("짐이 쏟아졌다! 도깨비가 가벼워졌다.", "y"); _item_drop(ix(m.x, m.y)) if not objs.has(ix(m.x, m.y)) else null
	if m.k == "threeshade" and m.hp > 0 and int(3.0 * (m.hp + d) / m.mhp) > int(3.0 * m.hp / m.mhp):
		for dv: Vector2i in DIRS:
			var q := Vector2i(m.x, m.y) + dv
			if open(q) and mon_at(q).is_empty() and q != pv(): var h := _mon("shadow", q, true); h.hp = h.hp / 2; h.mhp = h.hp; h.atk *= .6; h.xp = 5; ev.append({t="spawn", who=h.id, x=q.x, y=q.y}); say("그림자 하나가 떨어져 나왔다!", "r"); break
	if m.k == "runner" and m.hp > 0: p.coin += 2 + depth / 3; ev.append({t="pick", k="coin", s="+%d" % (2 + depth / 3)})
	if m.hp > 0 and m.k == "wisp" and m.fz <= 0 and rng.randf() < .55: # 맞으면 근처로 훌쩍 옮겨 간다
		var l := []
		for i in vis:
			var q := pos(i); var dd := absi(q.x - p.x) + absi(q.y - p.y)
			if grid[i] == 1 and dd >= 2 and dd <= 4 and mon_at(q).is_empty() and du.reach_ok(q): l.append(q)
		if l.size(): var q: Vector2i = l[rng.randi() % l.size()]; m.x = q.x; m.y = q.y; m.met = false; ev.append({t="hop", who=m.id, x=q.x, y=q.y})
	if m.hp <= 0:
		mons.erase(m); kills += 1
		if not rnd.has("kinds"): rnd.kinds = {}
		rnd.kinds[m.k] = true
		if not m.boss and not m.foe and m.k != "mask": rnd.lastk = m.k # 웃는 가면이 흉내 낼 것
		if m.get("bag", 0) > 0: _coin(m.bag * 2); say("훔쳐 간 것을 되찾고 덤까지 챙겼다.", "y")
		if m.get("ate", "") != "": _scroll(m.ate)
		if m.get("hb", "") == "full": _item_drop(ix(m.x, m.y))
		if m.get("hb", "") == "grudge" and maxi(absi(m.x - p.x), absi(m.y - p.y)) <= 1 and not dead: say("원망이 터져 나왔다!", "r"); _harm(maxi(1, int(m.atk * .5)), mname(m))
		if z: rnd.zz = rnd.get("zz", 0) + 1; if rnd.zz == 3: _learn("sleep")
		if has("breath"): _heal(maxi(1, p.mhp / 10))
		if note("shaman"): _heal(int(nv("shaman", 2, 4)))
		if note("wisp"): p.mp = mini(p.mmp, p.mp + note("wisp"))
		if p.hp <= 3 and not p.edge and not dead: p.edge = true; _learn("edge"); say("구사일생! 다음 상자에서 더 좋은 것이 나올 것 같다.", "y")
		if p.tr == "fang": _heal(3)
		ev.append({t="die", who=m.id, x=m.x, y=m.y})
		var c := ix(m.x, m.y)
		if m.foe:
			bosses += 1; slain.append(m.k); p.mhp += 5; p.atk += 1; _heal(int(p.mhp * .5)); ev.append({t="slain"}); zone = []
			pend = {k="scene", s="fall_" + m.k}; lose.erase(m.k); mine = []
		elif m.boss:
			bosses += 1; say(mname(m) + " 쓰러뜨렸다! 크레딧 +1", "y")
			if not objs.has(c) and grid[c] == 1: objs[c] = {k="chest", rich=true}
		elif m.k == "runner": say("상자를 붙잡았다! 안에 든 것이 쏟아졌다.", "y"); _gear(); _coin(6 + depth)
		elif m.k == "shadow" and m.xp > 5: say("그림자가 흩어지며 무언가를 남겼다.", "y"); _trinket()
		elif m.k == "mimic": say("삼켰던 물건을 뱉어 냈다!", "y"); _gear()
		elif not objs.has(c) and grid[c] == 1 and rng.randf() < nv("thief", .7, .92, .45): objs[c] = {k="coin", v=rng.randi_range(1, 4) + depth / 2}
		elif not objs.has(c) and grid[c] == 1 and rng.randf() < .08: objs[c] = {k="potion"}
		_xp(m.xp)
func _item_drop(c: int) -> void:
	if not objs.has(c) and grid[c] == 1: objs[c] = {k="potion"} if rng.randf() < .5 else {k="scroll"}
func _xp(v: int) -> void:
	if p.vow == "relic": v = int(v * 1.2)
	p.xp += v
	while p.xp >= need():
		p.xp -= need(); p.lv += 1; p.mhp += 3; p.atk += 1 if p.lv % 2 == 0 else 0; _heal(int(p.mhp * .35)); p.mp = mini(p.mmp, p.mp + 3); lvq += 1
		ev.append({t="fx", k="level", x=p.x, y=p.y}); say("레벨 %d!" % p.lv, "y")
func _heal(v: int) -> void:
	if has("blood"): v = ceili(v / 2.0)
	var a: int = p.hp
	p.hp = mini(p.mhp, p.hp + v)
	if p.hp > a: ev.append({t="heal", v=p.hp - a, hp=p.hp})
func _harm(v: int, why: String) -> void:
	v = maxi(1, v)
	if v >= p.hp and p.buff.has("grit"): v = p.hp - 1; p.buff.erase("grit"); say("이를 악물고 버텼다!", "y"); snd("block")
	if v >= p.hp and has("heart") and not p.get("heart", false):
		p.heart = true; p.hp = p.mhp / 2; say("두 번째 심장이 뛰기 시작했다!", "y"); snd("revive"); ev.append({t="heal", v=p.hp, hp=p.hp}); return
	if has("payback"): rnd.pay = rnd.get("pay", 0) + v
	p.hp -= v; rnd.hit = turn; hurts.append([why, v]); _guts(1)
	if v <= 0: return
	if has("crumb") and p.hp > 0 and p.hp <= maxi(3, p.mhp / 10) and not rnd.get("crumb", false):
		rnd.crumb = true
		if p.scr.size() < cap(): p.scr.append("bread"); say("주머니에서 빵 하나가 나왔다.", "g")
	ev.append({t="hit", who=0, v=v, crit=false, hp=maxi(0, p.hp), x=p.x, y=p.y})
	if p.hp <= 0 and not dead:
		dead = true; killer = why; _flush(); for fm in mons: if (fm.foe and fm.st != "stand") or (fm.boss and fm.st == "hunt"): lose[fm.k] = lose.get(fm.k, 0) + 1
	if dead: var wk := why_key(why); if wk != "": _learn(wk)
	if dead: ev.append({t="die", who=0, x=p.x, y=p.y})
func buff(k: String, n: int) -> void:
	if k == "poison" and note("poison") > 1: say("독이 듣지 않는다.", "g"); return
	if k == "weak" and p.tr == "scarf": say("목도리가 떨림을 잡아 주었다.", "g"); return
	if k in ["weak", "dark"] and note("ghost"):
		n = n / 2
		if note("ghost") > 1: say("마음을 다잡아 떨쳐 냈다.", "g"); return
	if D.BUFF[k].good and k != "hide": snd("good")
	elif k in ["weak", "dark"]: snd("bad")
	if k == "dark" and p.tr == "candle": say("양초가 어둠을 밀어냈다.", "g"); return
	p.buff[k] = maxi(int(p.buff.get(k, 0)), n)
	say("%s (%d턴) - %s" % [D.BUFF[k].n, n, D.BUFF[k].d], "g" if D.BUFF[k].good else "r")

# ------------------------------------------------ 밟았을 때
func _trapv() -> int: return maxi(1, int((3 + int(prog() / (55.0 if mode == "free" else 50.0))) * (.5 if p.tr == "boots" else 1.0) * nv("spike", .5, .2, 1.0)))
func _step_spike() -> void:
	var o: Dictionary = objs.get(ix(p.x, p.y), {})
	if o.get("k", "") == "trap" and o.s == "spike" and spike_up(o, turn + 1): snd("spike"); _harm(_trapv(), "가시 함정"); say("가시가 솟아올랐다!", "r")
var up := 0 # 구사일생 뒤의 상자는 한 단계 좋은 장비
func _step() -> void:
	var c := ix(p.x, p.y)
	if grid[c] == 6:
		if foe_key() != "": say("%s 길을 막고 있다. 지나갈 수 없다." % (D.MON[foe_key()].n + _iga(D.MON[foe_key()].n)), "r"); return
		pend = {k="stairs"}; return
	if not objs.has(c): return
	var o: Dictionary = objs[c]
	match o.k:
		"trap":
			if o.s == "spike": _step_spike(); return
			o.seen = true
			if o.get("done", false): return
			o.done = true; snd({"dart": "arrow", "fire": "flame", "warp": "blink", "pit": "fall"}.get(o.s, o.s))
			match o.s:
				"dart": say("독침이 날아왔다!", "r"); _harm(_trapv() / 2 + 1, "독침 함정"); buff("poison", 5)
				"rock": say("머리 위에서 돌이 떨어졌다!", "r"); ev.append({t="fx", k="rock", x=p.x, y=p.y}); _harm(int(_trapv() * 1.4), "낙석 함정")
				"curse": say("바닥의 문양이 검게 타올랐다!", "r"); buff(["weak", "dark"][rng.randi() % 2], 25)
				"web":
					if p.tr == "boots" or has("wet"): say("발이 거미줄을 가볍게 털어 냈다.", "g")
					else: say("끈끈한 거미줄에 걸렸다!", "r"); buff("bind", 4)
				"alarm":
					say("딸랑! 방울 소리가 층 전체에 울렸다.", "r"); ev.append({t="fx", k="ring", x=p.x, y=p.y}); p.buff.erase("hide")
					for m in mons:
						if m.foe: continue
						m.st = "hunt"; m.aw = true; m.lost = -16
						if sees(Vector2i(m.x, m.y)): ev.append({t="alert", who=m.id})
				"fire": say("바닥에서 불길이 치솟았다!", "r"); _spread("fire", 2, 4)
				"gas": say("쉬익, 독안개가 퍼진다!", "r"); _spread("gas", 2, 7)
				"pit":
					say("바닥이 꺼졌다! 아래층으로 떨어졌다.", "r"); _harm(_trapv(), "구덩이")
					if not dead: depth += 1; enter_floor(); ev.append({t="floor"})
				"warp":
					var q: Vector2i = du.start
					if mon_at(q).is_empty(): say("발밑이 꺼지더니 층 입구로 돌아왔다!", "r"); ev.append({t="warp", x=q.x, y=q.y}); p.x = q.x; p.y = q.y
		"coin":
			var cv: int = o.v + (ceili(o.v * .5) if p.tr == "clover" else 0) + int(o.v * nv("packrat", .3, .6)); cv = maxi(1, cv / 2) if p.vow == "debt" else cv; p.coin += cv; objs.erase(c); ev.append({t="pick", k="coin", s="+%d" % cv})
		"relic":
			if p.scr.size() >= cap() and not has("together"): say("가방이 꽉 차서 %s 못 들었다." % (D.SCROLL[o.s].n + _j(D.SCROLL[o.s].n, "을", "를")), "r"); return
			objs.erase(c); snd("pick"); p.scr.append(o.s); pend = {k="read", n=D.SCROLL[o.s].n, pic=D.SCROLL[o.s].i, t="누군가의 유품이다. 버리고 갈 수 없었다. 모닥불까지 가져가 내려놓자. 그때까지 가방 한 칸을 차지한다.", b="가방에 넣는다"}
		"rune":
			var rc: int = o.c; objs.erase(c)
			if rnd.get("rune", -1) == rc: say("같은 색을 밟았다! 마법진이 터졌다.", "r"); ev.append({t="fx", k="boom", x=p.x, y=p.y}); _harm(_trapv(), "마법진"); rnd.rune = -1
			else: rnd.rune = rc; ev.append({t="fx", k="ring", x=p.x, y=p.y}); snd("cast"); p.mp = mini(p.mmp, p.mp + 2); _heal(1 + p.mhp / 25)
		"trace":
			objs.erase(c); var pr: Array = D.PORTER[o.s]; var n: int = trace.get(o.s, 0); if n >= 5: return
			trace[o.s] = n + 1; snd("page"); _xp(6)
			var nm: String = pr[0] if n >= 1 else "이름 모를 짐꾼"
			if n == 4 and o.s == "tae": p.def += 1
			if n == 4 and o.s == "so": p.pot += 1
			_read(nm + "의 흔적 %d/5" % (n + 1), pr[1], pr[2][n] + ("  " + pr[0] + "의 흔적을 모두 찾았다. " + pr[3] + "." if n == 4 else ""))
		"hint":
			objs.erase(c); var n: int = hint.get(o.s, 0); if n >= 3: return
			hint[o.s] = n + 1; snd("page")
			_read("붉은 매의 흔적 %d/3" % (n + 1), {"thief": "coin", "archer": "i_bow", "guard": "i_brace", "mage": "scroll", "leader": "idol"}[o.s], D.HINT[o.s][n] + ("  " + D.HINT[o.s][3] + "." if n == 2 else ""))
		"potion": p.pot += 1; objs.erase(c); ev.append({t="pick", k="potion", s="물약"}); say("물약을 주웠다.", "g")
		"chest":
			if o.get("open", false): return
			if o.get("mimic", false): objs.erase(c); say("상자가 이빨을 드러냈다!", "r"); _effect(["ambush", "mimic"]); return
			o.open = true; ev.append({t="fx", k="chest", x=p.x, y=p.y}); if note("mimic"): _coin(4 * note("mimic"))
			if p.edge: p.edge = false; o.rich = true; up = 1; _gear(); up = 0; return
			var r := rng.randf() - (.22 if o.rich else 0.0)
			if o.rich and rng.randf() < .3: _trinket()
			elif r < .30: _gear()
			elif r < .45: _scroll()
			elif r < .62: p.pot += 1; say("상자에서 물약이 나왔다.", "g")
			elif r < .90: _coin(rng.randi_range(5, 10) + prog() / 60)
			elif p.tr == "clover": say("상자가 터지려다 말았다. 운이 좋다.", "g"); _coin(5)
			else: say("상자가 폭발했다!", "r"); _harm(_trapv(), "함정 상자")
		"shrine":
			if o.get("done", false): return
			o.done = true; ev.append({t="fx", k="shrine", x=p.x, y=p.y}); say("석상의 눈이 빛난다.", "y")
			if rng.randf() < .62: buff(["atk", "def", "regen"][rng.randi() % 3], 45)
			else: buff(["weak", "dark", "poison"][rng.randi() % 3] , 18 if rng.randf() < .5 else 12)
		"event": pend = {k="event", s=o.s, c=c}
		"shop":
			if not o.has("items"): o.items = _stock()
			pend = {k="shop", c=c, items=o.items}
		"scroll": objs.erase(c); _scroll()
		"grass": objs.erase(c); ev.append({t="fx", k="leaf", x=p.x, y=p.y}); if rng.randf() < .07: objs[c] = {k="coin", v=1}
func water(i: int) -> bool: return haz.get(i, {}).get("k", "") == "water"
func _ignite(i: int) -> void: # 독안개에 불이 붙었다
	mix("gasfire"); var g := haz.keys().filter(func(a): return haz[a].k == "gas" and absi(a % W - i % W) + absi(a / W - i / W) <= 6)
	for a in g: haz.erase(a); ev.append({t="fx", k="boom", x=a % W, y=a / W})
	for a in g:
		var m := mon_at(pos(a))
		if not m.is_empty() and m.st != "stand": _hurt(m, 12 + p.lv * 2.0, false)
		if a == ix(p.x, p.y) and not dead: _harm(_trapv() + 2, "불길")
		if dead: return
func _spread(k: String, r: int, n: int, at := Vector2i(-1, -1)) -> void: # 벽을 넘지 않고 퍼진다
	if at.x < 0: at = pv()
	var o := {ix(at.x, at.y): 0}; var q := [ix(at.x, at.y)]; var h := 0
	while h < q.size():
		var a: int = q[h]; h += 1; haz[a] = {k=k, n=n + rng.randi() % 2}
		if o[a] >= r: continue
		for d: int in [W, -W, -1, 1]: if Du.walk(grid[a + d]) and not grid[a + d] in [5, 6] and not o.has(a + d): o[a + d] = o[a] + 1; q.append(a + d)
func _haz() -> void: # 불길·독안개는 괴물도 가리지 않는다
	for i in haz.keys():
		if not haz.has(i) or dead: continue
		var z: Dictionary = haz[i]
		if z.k == "water": continue
		if z.k == "fire" and [W, -W, -1, 1].any(func(d): return haz.get(i + d, {}).get("k", "") == "gas"): _ignite(i); if dead: return
		if z.k == "fire": for d: int in [W, -W, -1, 1]: var tw: Dictionary = objs.get(i + d, {}); if tw.get("k", "") == "trap" and tw.s == "web": mix("webfire"); objs.erase(i + d); haz[i + d] = {k="fire", n=4}
		if z.k == "fire":
			for d: int in [W, -W, -1, 1]: if objs.get(i + d, {}).get("k", "") == "grass": objs.erase(i + d); haz[i + d] = {k="fire", n=3}
		var m := mon_at(pos(i))
		if not m.is_empty() and m.st != "stand" and not (z.k == "gas" and m.k in ["shroom", "ghost", "skel", "knight"]): _hurt(m, 3 + prog() / 60.0 if z.k == "fire" else 2.0, false)
		if i == ix(p.x, p.y) and not dead:
			if z.k == "fire":
				if note("fire") == 0: _harm(maxi(1, _trapv() * 2 / 3), "불길")
			else: p.buff["poison"] = maxi(int(p.buff.get("poison", 0)), 3)
		z.n -= 1
		if z.n <= 0: haz.erase(i)
func _read(n: String, pic: String, t: String) -> void:
	if pend.is_empty(): pend = {k="read", n=n, pic=pic, t=t, b="수첩에 적는다"}
func _trinket() -> void:
	var l: Array = D.TRINK.keys(); l.erase(p.tr); var k: String = l[rng.randi() % l.size()]
	if p.tr == "" or not pend.is_empty(): _wear(k)
	else: pend = {k="trinket", s=k}
func _wear(k: String) -> void: snd("equip"); p.tr = k; say("%s 착용! %s" % [D.TRINK[k].n, D.TRINK[k].d], "y")
func _coin(v: int) -> void:
	if v > 0 and p.tr == "clover": v += ceili(v * .5)
	p.coin = maxi(0, p.coin + v); say(("동전 %d개를 얻었다." if v > 0 else "동전 %d개를 썼다.") % absi(v), "y")
func _scroll(k := "") -> void:
	if k == "": k = _item()
	if p.scr.size() >= cap(): say(D.SCROLL[k].n + ", 가방이 꽉 차서 팔았다.", "w"); _coin(6)
	else: snd("pick"); p.scr.append(k); say(D.SCROLL[k].n + _j(D.SCROLL[k].n, "을", "를") + " 얻었다!", "y")
func _item() -> String:
	var t := 0
	for k in D.SCROLL: t += D.SCROLL[k].w
	var x := rng.randi() % t
	for k in D.SCROLL:
		x -= D.SCROLL[k].w
		if x < 0: return k
	return "heal"
func gcap(k: String) -> int: # 이야기에서는 깊이 갈수록 좋은 것이 나온다. 끝까지 바꿀 것이 남게
	var l: Array = D.WEP if k == "wep" else D.ARM
	return l.size() - 1 if mode == "free" else clampi(1 + (depth / 4 if k == "wep" else depth / 6), 1, l.size() - 1)
func _gear() -> void:
	var top := 1 + prog() / 120 + up
	if rng.randf() < .55 and p.vow != "fist":
		var w := clampi(rng.randi_range(maxi(1, top - 1), top + 1), 1, gcap("wep"))
		if w > p.wep: snd("equip"); p.wep = w; say("%s 장착! 공격 +%d%s" % [D.WEP[w][0], D.WEP[w][1], ". " + D.WEP[w][3] if D.WEP[w][3] != "" else ""], "y")
		else: say("낡은 무기는 고철로 팔았다."); _coin(4 + w * 2)
	else:
		var a := clampi(rng.randi_range(maxi(1, top / 2), 1 + top / 2), 1, gcap("arm"))
		if a > p.arm: p.arm = a; say("%s 장착! 방어 +%d" % [D.ARM[a][0], D.ARM[a][1]], "y")
		else: say("낡은 갑옷은 고철로 팔았다."); _coin(4 + a * 3)
func _stock() -> Array:
	var f := (1.0 + prog() * .002) * nv("chest", .8, .65, 1.0) * (2.0 if has("lost") else 1.0) * (.85 if p.rum >= 7 else 1.0) * (.7 if p.tr == "mask" else 1.0) * (2.0 if p.vow == "debt" else 1.0)
	var o := [["potion", "물약", "potion", int(8 * f)], ["heal", "생명력 전부 회복", "i_heal", int(14 * f)]]
	var s: String = _item()
	o.append(["s_" + s, D.SCROLL[s].n, D.SCROLL[s].i, int(15 * f)])
	if p.tr == "" and rng.randf() < .5:
		var t: String = D.TRINK.keys()[rng.randi() % D.TRINK.size()]; o.append(["t_" + t, D.TRINK[t].n + " (장신구)", D.TRINK[t].i, int(26 * f)])
	elif p.wep < gcap("wep") and p.vow != "fist": o.append(["wep", "%s (공격 +%d)" % D.WEP[p.wep + 1].slice(0, 2), "w_%d" % (p.wep + 1), int((16 + p.wep * 9) * f)])
	elif p.arm < gcap("arm"): o.append(["arm", "%s (방어 +%d)" % D.ARM[p.arm + 1], "a_%d" % (p.arm + 1), int((18 + p.arm * 14) * f)])
	return o

# ------------------------------------------------ 고르기 창
func choose(i: int) -> void:
	if pend.is_empty(): return
	match pend.k:
		"level":
			var k: String = pend.o[i]
			var rg: bool = pend.o.any(func(q): return D.TRAIT.has(q) and D.TRAIT[q].get("ring", false))
			if rg and note("whisper") and not (D.TRAIT.has(k) and D.TRAIT[k].get("ring", false)): _heal(int(p.mhp * nv("whisper", .2, .35))); say("대답하지 않았다. 마음이 놓인다.", "g")
			pend = {}
			match k:
				"hp": p.mhp += 6; _heal(6)
				"atk": p.atk += 1
				"def": p.def += 1
				"mp": p.mmp += 4; p.mp = p.mmp
				_ when D.TRAIT.has(k): _trait(k)
				_: p.skill[k] = int(p.skill.get(k, 0)) + 1; say("%s %s" % [D.SKILL[k].n, "습득!" if p.skill[k] == 1 else "강화!"], "y")
			_next()
		"trinket":
			var k: String = pend.s; pend = {}
			if i == 0: _wear(k)
			else: say(D.TRINK[k].n + _j(D.TRINK[k].n, "은", "는") + " 팔았다."); _coin(8)
			_next()
		"stairs":
			pend = {}
			if i == 0 and mode == "story" and depth >= Story.LAST: won = true; return
			if i == 0 and has("thanks"): var c: int = mons.filter(func(m): return not m.foe and m.st != "hunt").size(); _xp(4 * c); if c: say("싸우지 않은 %d마리가 멀어진다. 고마웠어." % c, "g")
			if i == 0 and has("home"): _heal(int(p.mhp * .15))
			if i == 0: depth += 1; enter_floor(); ev.append({t="floor"}); say("지하 %d층으로 %s." % [floor_no(), "올라왔다" if mode == "story" else "내려왔다"], "y"); _stone()
			else: _next()
		"scene":
			if pend.s.begins_with("meet_") or pend.s.begins_with("again"):
				for m in mons: if m.foe and not m.hi: m.hi = true; m.st = "hunt"; m.met = true; if met.count(m.k) < 2: met.append(m.k); ev.append({t="slain"})
			var sc: String = pend.s
			var f: String = pend.s.trim_prefix("fall_") if pend.s.begins_with("fall_") else ""
			pend = {}
			if D.SPOIL.has(f) and not boon.has(f): pend = {k="spoil", s=f}
			_next()
		"read": pend = {}; _next()
		"spoil":
			var f: String = pend.s; pend = {}; boon[f] = "wep" if i == 0 else "name"
			if i == 0: p.skill[D.SPOIL[f][1]] = 1; _weigh(1); say("%s: %s" % [D.SKILL[D.SPOIL[f][1]].n, D.SKILL[D.SPOIL[f][1]].d], "y")
			else: say(D.SPOIL[f][3] + ".", "g")
			ev.append({t="slain"}); _next()
		"event":
			if i < 0 or i >= D.EVENT[pend.s].o.size() or not can(i): return
			var o: Array = D.EVENT[pend.s].o[i][1]
			objs.erase(pend.c); pend = {}
			var tot := 0
			for r in o: tot += r[0]
			var x := rng.randi() % tot
			if has("wish"): # 나쁘게 끝나면 한 번 다시
				var y := x
				for r in o:
					y -= r[0]
					if y >= 0: continue
					if o.size() > 1 and r[2].any(func(e): return e[0] == "ambush" or (e[0] == "buff" and not D.BUFF[e[1]].good)): x = rng.randi() % tot; say("빌었던 소원이 스쳐 간다. 다시 한 번.", "y")
					break
			for r in o:
				x -= r[0]
				if x < 0: say(r[1], "y"); for e in r[2]: _effect(e)
				if x < 0: break
			_next()
		"shop":
			if i < 0: 
				objs.erase(pend.c); pend = {}; say("돌아보니 상인은 사라지고 없었다.", "w"); _next(); return
			var it: Array = pend.items[i]
			if p.coin < it[3] or it.size() > 4: return
			p.coin -= it[3]; it.append(true)
			if it[0] == "potion": p.pot += 1
			elif it[0] == "heal": _heal(999)
			elif it[0] == "wep": p.wep += 1
			elif it[0] == "arm": p.arm += 1
			elif it[0].begins_with("t_"): _wear(it[0].substr(2))
			else: _scroll(it[0].substr(2))
func Dlast() -> int: return 0 if pend.k != "event" else D.EVENT[pend.s].o.size() - 1
func can(i: int) -> bool:
	if pend.k != "event": return true
	if pend.s == "fire" and D.EVENT.fire.o[i][1][0][2].any(func(e): return e[0] == "relic"): return relics().size() > 0
	for r in D.EVENT[pend.s].o[i][1]:
		for e in r[2]: if (e[0] == "coin" and p.coin < -e[1]) or (e[0] == "potion" and p.pot < -e[1]): return false
	return true
func _trait(k: String) -> void:
	var u: Dictionary = D.TRAIT[k]; p.tt[k] = true; say("%s. %s." % [u.n, u.d], "y")
	match k:
		"heart": p.mhp = maxi(10, int(p.mhp * .75)); p.hp = mini(p.hp, p.mhp)
		"finger": p.mmp = maxi(2, p.mmp / 2); p.mp = mini(p.mp, p.mmp)
		"hiss": _reveal(false); for m in mons: if m.st == "sleep": m.st = "roam"
	while p.scr.size() > cap(): p.scr.pop_back(); _coin(5)
	if u.get("ring", false): _weigh(1); say("'%s'" % D.WHISPER[rng.randi() % D.WHISPER.size()], "r"); snd("dark")
func _weigh(v: int) -> void:
	p.w = maxi(0, p.w + v); say("반지의 무게 %d" % p.w, "r" if v > 0 else "g")
func _rings() -> Array: return D.TRAIT.keys().filter(func(k): return D.TRAIT[k].get("ring", false) and not has(k))
func _effect(e: Array) -> void:
	match e[0]:
		"weight": if p.w > 0: _weigh(e[1])
		"friend": p.friend = true
		"grit": p.grit = minf(D.GRIT * 3, p.grit + e[1]); say("깡이 차올랐다.", "y")
		"scar": _xp(8 + mini(40, p.rum))
		"hint":
			var f := ""
			for d in Story.FOES: if f == "" and depth <= d and hint.get(Story.FOES[d], 0) < 3 and not Story.FOES[d] in slain: f = Story.FOES[d]
			if f != "": objs[ix(p.x, p.y)] = {k="hint", s=f}; _step()
			else: _coin(6)
		"traceup":
			var pl: Array = D.PORTER.keys().filter(func(k): return trace.get(k, 0) < 5)
			if pl.size(): objs[ix(p.x, p.y)] = {k="trace", s=pl[rng.randi() % pl.size()]}; _step()
			else: _xp(12)
		"mhp": p.mhp += e[1]; _heal(e[1])
		"mmp": p.mmp += e[1]; p.mp = mini(p.mmp, p.mp + e[1])
		"atk": p.atk += e[1]; say("공격 +%d" % e[1], "y")
		"relic":
			var l := relics()
			if l.size():
				var u: Dictionary = D.SCROLL[l[0]]; p.scr.erase(l[0]); gave[l[0]] = true
				for q in u.r: _effect(q)
				_read(u.n, u.i, u.s)
		"debt": p.debt = depth + e[1]
		"bread": _scroll("bread")
		"ring": var l := _rings(); _weigh(e[1] - 1); if l.size(): _trait(l[rng.randi() % l.size()])
		"hp":
			if e[1] > 0: _heal(int(p.mhp * e[1] / 100.0))
			else: _harm(mini(p.hp - 1, int(p.mhp * -e[1] / 100.0)), "제단") if p.hp > 1 else null
		"mp": p.mp = p.mmp
		"coin": _coin(e[1])
		"xp": _xp(e[1])
		"potion": p.pot += e[1]
		"scroll": _scroll()
		"gear": _gear()
		"trinket": _trinket()
		"wepup": p.wep = mini(D.WEP.size() - 1, p.wep + 1); say("%s! 공격 +%d" % D.WEP[p.wep].slice(0, 2), "y")
		"armup": p.arm = mini(D.ARM.size() - 1, p.arm + 1); say("%s! 방어 +%d" % D.ARM[p.arm], "y")
		"buff": buff(e[1], e[2])
		"wait": turn += e[1]
		"ambush":
			for d: Vector2i in DIRS:
				var c: Vector2i = pv() + d
				if open(c) and mon_at(c).is_empty():
					var m := _mon(e[1], c, true)
					ev.append({t="spawn", who=m.id, x=c.x, y=c.y}); break
func _next() -> void:
	if dead or not pend.is_empty() or lvq <= 0: return
	lvq -= 1
	var pool: Array = ["hp", "atk", "def", "mp"]
	if p.def >= 6: pool.erase("def")
	for k in D.SKILL: if not D.SKILL[k].has("foe") and int(p.skill.get(k, 0)) < 5: pool.append(k); if not p.skill.has(k): pool.append(k)
	for k in D.TRAIT: if not D.TRAIT[k].get("ring", false) and not has(k) and (gave.size() > 0 or not D.TRAIT[k].has("name")): pool.append(k)
	var o := []; var rl: Array = _rings() if p.vow != "noring" else []; var last := []
	if p.lv >= 3 and rl.size(): last.append(rl[rng.randi() % rl.size()]) # 셋째 칸은 반지의 제안
	if p.w >= 15 and rl.size() > 1:
		var k2: String = rl[rng.randi() % rl.size()]; if not k2 in last: last.append(k2)
	while o.size() < 3 - last.size():
		var k: String = pool[rng.randi() % pool.size()]
		if not k in o: o.append(k)
	pend = {k="level", o=o + last}

# ------------------------------------------------ 턴 끝: 몬스터 차례
func _end() -> void:
	turn += 1; ft += 1
	if p.cd > 0 and (swung or not mons.any(func(m): return m.st == "hunt" and m.fz <= 0 and sees(Vector2i(m.x, m.y)))): p.cd -= 1 # 쫓기는 동안에는 때린 턴에만 다시 찬다
	swung = false
	for k in p.cds.keys(): p.cds[k] -= 1; if p.cds[k] <= 0: p.cds.erase(k)
	for z in mine.duplicate(): # 내가 그린 마법진
		if turn - z.t < 2: continue
		mine.erase(z); snd("boom")
		for i in z.c:
			ev.append({t="fx", k="boom", x=i % W, y=i / W}); var m := mon_at(pos(i))
			if not m.is_empty() and m.st != "stand": _hurt(m, z.v, false)
	if stop_t > 0: stop_t -= 1
	look()
	if not dead and haz.size(): _haz()
	if not dead and stop_t <= 0: _mons_turn()
	look()
	if not dead:
		if p.buff.has("poison"): _harm(1 + dd() / 4, "독")
		if p.buff.has("regen") and turn % 3 == 0: _heal(1 + p.mhp / 25)
		_wind()
		var lt: Dictionary = objs.get(ix(p.x, p.y), {})
		if lt.get("k", "") == "light" and p.hp < p.mhp and p.w < 15: _heal(1 + p.mhp / 30); lt.n -= 1; if lt.n <= 0: objs.erase(ix(p.x, p.y)); say("빛이 스르르 사라졌다.", "w")
		for q in rnd.get("echo", []).duplicate(): # 메아리의 방: 세 턴 뒤 같은 공격이 되풀이된다
			if turn < q[0]: continue
			rnd.echo.erase(q); var em := mon_at(pos(q[1])); ev.append({t="fx", k="ring", x=q[1] % W, y=q[1] / W})
			if not em.is_empty() and not dead: say("메아리가 따라 때렸다!", "y"); _hurt(em, q[2] - arm(em), false)
		if turn % 15 == 0 and p.vow != "still" and not has("breath"): _heal(1)
		if has("attic") and did == "대기" and seen_mons(7).is_empty() and turn % 3 == 0: _heal(1 + p.mhp / 40)
		_rooms()
		if turn % 7 == 0: p.mp = mini(p.mmp, p.mp + 1)
		for k in p.buff.keys():
			p.buff[k] -= 1
			if p.buff[k] <= 0: p.buff.erase(k)
		if p.buff.has("poison") and note("poison"): p.buff["poison"] = maxi(1, p.buff["poison"] - 1)
		_hunter(); _room(); _saved()
		if pend.is_empty() and not dead:
			for m in mons: if m.foe and not m.hi and sees(Vector2i(m.x, m.y)) and absi(m.x - p.x) + absi(m.y - p.y) <= 6: pend = {k="scene", s="meet_" + m.k if not m.k in met else ("again" if met.count(m.k) > 1 else "again_" + m.k)}
	_flush(); _next()
func _saved() -> void: # 이름을 아는 사람들이 한 번씩 돕는다
	if p.hp * 4 > p.mhp or dead: return
	var l := seen_mons(7).filter(func(m): return m.st == "hunt")
	if l.is_empty(): return
	if boon.get("archer", "") == "name" and not p.get("rain", false):
		p.rain = true; say("어디선가 화살비가 쏟아졌다. 시아다.", "y")
		for m in l: ev.append({t="shot", k="arrow", fx=p.x, fy=p.y, x=m.x, y=m.y}); _hurt(m, 16 + p.lv * 3, false)
	elif has("call") and not p.get("called", false):
		p.called = true; stop_t = 4; say("이름을 부르자 누군가 대답했다. 적들이 멈춰 섰다.", "y")
func _flush() -> void: # 마지막 다섯 턴만 적어 둔다
	if did == "" and hurts.is_empty(): return
	if dead and rec.size() and rec[-1][0] == turn: rec[-1][2].append_array(hurts); rec[-1][3] = maxi(0, p.hp)
	else: rec.append([turn, did, hurts, maxi(0, p.hp)])
	if rec.size() > 5: rec.pop_front()
	did = ""; hurts = []
func _rooms() -> void: # 코 고는 방, 물 차는 방
	var a := zone_room("snore")
	if not a.is_empty() and mons.any(func(m): return m.st == "sleep" and a.r.has_point(Vector2i(m.x, m.y))):
		if did != "대기": rnd.snore += 1
		match int(rnd.snore):
			1: say("코 고는 소리가 가득하다. 오래 걸으면 깰 것 같다.", "w")
			6: say("코 고는 소리가 끊겼다가 이어진다...", "r")
			9: say("괴물들이 한꺼번에 눈을 떴다!", "r"); for m in mons: if m.st == "sleep" and a.r.has_point(Vector2i(m.x, m.y)): _wake(m)
	for b in du.rooms:
		if b.k != "flood": continue
		if rnd.flood < 0:
			if not b.r.has_point(pv()): continue
			rnd.flood = turn; say("등 뒤에서 물 새는 소리가 난다. 오래 있으면 잠긴다.", "r"); snd("slide")
		var t: int = turn - rnd.flood; var cells := []
		for y in range(b.r.position.y, b.r.end.y): for x in range(b.r.position.x, b.r.end.x): if grid[ix(x, y)] == 1: cells.append(ix(x, y))
		if t == 6: for i in cells: haz[i] = {k="water", n=99999}
		if t == 6: say("발목까지 물이 찼다.", "r")
		if t == 14:
			for i in cells: if objs.get(i, {}).get("k", "") in ["chest", "scroll", "coin", "potion"] and not objs[i].get("open", false): objs.erase(i)
			say("물이 허리까지 찼다. 남은 물건은 떠내려갔다.", "r")
		if t == 32: for i in cells: if water(i): haz.erase(i)
		if t == 32: say("물이 천천히 빠져나갔다.", "w")
		if t > 14 and t < 32 and b.r.has_point(pv()) and not has("wet"): _harm(maxi(1, p.mhp / 14), "차오른 물")
func _room() -> void: # 상점 말고 모든 방에 들어가 보면 계단 앞에 상자가 놓인다
	if been.size() >= rooms_all(): return
	for i in du.rooms.size():
		if du.rooms[i].k == "shop" or been.has(i) or not du.rooms[i].r.has_point(pv()): continue
		been[i] = true
		if been.size() < rooms_all() or foe_key() != "": return
		var best := -1; var rd: Dictionary = du.reach(du.exit)
		for c in rd: if rd[c] >= 1 and grid[c] == 1 and not objs.has(c) and mon_at(pos(c)).is_empty() and pos(c) != pv(): best = c; break
		if best < 0: return
		objs[best] = {k="chest", rich=note("explore") > 0}; _learn("explore"); say("이 층을 모두 살폈다. 계단 앞에 상자가 놓여 있다.", "y"); ev.append({t="snd", k="shrine"})
		if has("vow"): _heal(p.mhp / 4)
		if note("explore") > 1: p.pot += 1; ev.append({t="pick", k="potion", s="물약"})
		return
func _hunter() -> void: # 한 층에 너무 오래 머물면 쫓아온다
	var h := hunt_at()
	if ft == h - 30: say("멀리서 쇠를 끄는 소리가 들린다. 서둘러야 한다.", "r"); ev.append({t="night"}); return
	if ft < h or (ft - h) % 40 or mons.size() >= 10: return
	var l := []; var rd: Dictionary = du.reach(pv())
	for i in rd: if rd[i] >= 12 and grid[i] == 1 and not vis.has(i) and not objs.has(i) and mon_at(pos(i)).is_empty(): l.append(i)
	if l.is_empty(): return
	var m := _mon(_pick(), pos(l[rng.randi() % l.size()]), true); m.lost = -99999; m.hunter = true # 어디에 있든 냄새를 맡고 쫓아온다
	m.hp = int(m.hp * 1.5); m.mhp = m.hp; m.atk *= 1.25; m.xp = int(m.xp * .5)
	say("추격자가 나타났다! 이 층을 떠나야 한다.", "r"); ev.append({t="night"})

func _near_map(lim: int) -> Dictionary:
	var o := {ix(p.x, p.y): 0}
	var q := [ix(p.x, p.y)]
	var h := 0
	while h < q.size():
		var a: int = q[h]; h += 1
		if o[a] >= lim: continue
		for d: int in [W, -W, -1, 1]:
			if Du.walk(grid[a + d]) and not o.has(a + d): o[a + d] = o[a] + 1; q.append(a + d)
	return o
func _burst() -> void: # 예고한 자리가 터진다
	var zs := zone; zone = []
	for z in zs:
		var o := {}; var bm: bool = z.get("bomb", false)
		for m in mons: if m.id == z.who: o = m
		if dead or (o.is_empty() and bm): continue # 터지기 전에 쓰러뜨렸다
		if bm and o.fz > 0: zone.append(z); continue
		if z.get("n", 0) > 0 and not o.is_empty(): z.n -= 1; zone.append(z); continue
		if o.is_empty() or (o.fz > 0 and not pat(o)): say("공격이 흐트러졌다!", "g"); continue
		_blow(z, o)
func _blow(z: Dictionary, o: Dictionary) -> void:
	if z.get("bomb", false): mons.erase(o); ev.append({t="die", who=o.id, x=o.x, y=o.y}); _boom(Vector2i(o.x, o.y), z.v)
	else: for i in z.c: ev.append({t="fx", k="boom", x=i % W, y=i / W})
	var hit: bool = ix(p.x, p.y) in z.c
	if hit: _harm(int(round(maxf(z.v - dfn(), z.v * .4) * (.6 if boon.get("mage", "") == "name" and not z.get("bomb", false) else 1.0) * (.7 if p.buff.has("def") else 1.0) * nv("acorn", .5, .25, 1.0))), mname(o))
	elif maxi(absi(o.x - p.x), absi(o.y - p.y)) <= 3: _guts(2) # 아슬아슬하게 피했다
	if pat(o) and not dead: _slip(o, z, hit)
func _mark(m: Dictionary, at: Vector2i, l: Array, v: float) -> void:
	var c := []
	for d in l: var q: Vector2i = at + d; if open(q): c.append(ix(q.x, q.y))
	zone.append({c=c, v=v, who=m.id, bomb=m.k == "acorn"}); ev.append({t="alert", who=m.id})
const AROUND: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]
func _marked(m: Dictionary) -> bool:
	for z in zone: if z.who == m.id: return true
	return false
func _trick(m: Dictionary, tr: String, d: int, line: bool) -> bool: # 새 괴물들의 버릇. true 면 이번 턴은 이것으로 끝
	if m.get("hb", "") == "scared" and m.hp * 5 < m.mhp * 2 and d <= 3: tr = "run"
	if tr == "loot": # 훔친 뒤에는 달아난다
		if m.get("bag", 0) == 0: return false
		tr = "run"
	match tr:
		"face": # 보고 있으면 멈추고, 등지면 움직인다
			var f: Vector2i = DIRS[p.dir]; var v := Vector2i(m.x - p.x, m.y - p.y)
			if f.x * v.x + f.y * v.y > 0 and saw_(m) and absi(v.x * f.y) + absi(v.y * f.x) <= absi(v.x * f.x + v.y * f.y): return true
		"chain":
			if line and d >= 2 and d <= 5 and m.get("cd", 0) <= turn:
				if not m.met: m.met = true; return true
				var dv := Vector2i(signi(p.x - m.x), signi(p.y - m.y)); var q := Vector2i(m.x, m.y) + dv
				for i in range(1, d): if not mon_at(Vector2i(m.x, m.y) + dv * i).is_empty(): return false
				m.cd = turn + 7; ev.append({t="atk", who=m.id, dir=DIRS.find(dv)}); say("사슬이 발목을 낚아챘다!", "r"); ev.append({t="pull", who=0, fx=p.x, fy=p.y, x=q.x, y=q.y}); p.x = q.x; p.y = q.y; buff("bind", 2); return true
		"run": # 달아나는 상자: 여덟 번 움직이면 사라진다
			m.n += 1; m.met = false
			if m.n > 9 and m.k in ["runner", "packrat"]: mons.erase(m); ev.append({t="die", who=m.id, x=m.x, y=m.y}); say(D.MON[m.k].n + _iga(D.MON[m.k].n) + " 벽 틈으로 사라졌다.", "w"); return true
			if m.n % 3 == 0: return true
			var best := Vector2i(m.x, m.y); var bd := absi(m.x - p.x) + absi(m.y - p.y)
			for dv: Vector2i in DIRS:
				var q := Vector2i(m.x, m.y) + dv; var dd := absi(q.x - p.x) + absi(q.y - p.y)
				if open(q) and mon_at(q).is_empty() and q != pv() and not grid[ix(q.x, q.y)] in [5, 6] and dd > bd: bd = dd; best = q
			if best != Vector2i(m.x, m.y): ev.append({t="move", who=m.id, fx=m.x, fy=m.y, x=best.x, y=best.y}); m.x = best.x; m.y = best.y
			return true
		"bomb":
			if _marked(m): return true
			if d <= 1: _mark(m, Vector2i(m.x, m.y), AROUND, m.atk * 1.6); snd("fuse"); say("폭탄 도토리 심지에 불이 붙었다! 물러서자.", "r"); return true
		"guard":
			m.guard = false
			if d <= 2:
				m.n += 1
				if m.n % 3 == 0: m.guard = true; ev.append({t="alert", who=m.id}); return true
		"heal":
			m.n += 1
			if m.n % 3 == 0:
				for q in mons:
					if q.id != m.id and not q.foe and q.hp < q.mhp * .75 and maxi(absi(q.x - m.x), absi(q.y - m.y)) <= 5:
						var v := mini(q.mhp - q.hp, maxi(2, q.mhp / 4)); q.hp += v; ev.append({t="atk", who=m.id, dir=0}); ev.append({t="mheal", who=q.id, v=v, hp=q.hp, x=q.x, y=q.y}); return true
		"tongue":
			if line and d >= 2 and d <= 4 and m.get("cd", 0) <= turn:
				if not m.met: m.met = true; return true
				var dv := Vector2i(signi(p.x - m.x), signi(p.y - m.y)); var q := Vector2i(m.x, m.y) + dv
				for i in range(1, d): if not mon_at(Vector2i(m.x, m.y) + dv * i).is_empty(): return false
				m.cd = turn + 5; ev.append({t="atk", who=m.id, dir=DIRS.find(dv)}); ev.append({t="shot", k="tongue", fx=m.x, fy=m.y, x=p.x, y=p.y}); say("개구리 혀에 휙 끌려갔다!", "r")
				ev.append({t="pull", who=0, fx=p.x, fy=p.y, x=q.x, y=q.y}); p.x = q.x; p.y = q.y; p.buff.erase("bind")
				var ob: Dictionary = objs.get(ix(p.x, p.y), {})
				if ob.get("k", "") == "trap" and ob.s != "pit": _step()
				return true
	return false
func saw_(m: Dictionary) -> bool: return sees(Vector2i(m.x, m.y))
func _foe(m: Dictionary, d: int, saw: bool) -> bool: # 옛 동료. true 면 이번 턴은 이것으로 끝
	if m.st == "stand": return true
	if saw and d <= 5 and lose.get(m.k, 0) >= 3 and rng.randf() < .08: say(D.MON[m.k].n + _iga(D.MON[m.k].n) + " 머뭇거린다.", "g"); return true
	return false
# ------------------------------------------------ 우두머리의 큰 공격: 예고 → 피하기 → 빈틈
func pat(m: Dictionary) -> bool: return (m.foe or m.boss) and D.PAT.has(m.k)
func _pattern(m: Dictionary, d: int, saw: bool) -> bool:
	if m.get("open", 0) > 0:
		m.open -= 1
		if m.open == 0: say(D.MON[m.k].n + _iga(D.MON[m.k].n) + " 자세를 다시 잡았다.", "w")
		return true
	if _marked(m): return true
	var sq: Array = m.get("sq", [])
	if sq.is_empty():
		if d > 5 or not saw: return false
		m.n += 1; var pt: Dictionary = D.PAT[m.k]; var h: int = 1 if m.hp * 2 < m.mhp else 0
		if h and not m.get("half", false): m.half = true; m.pi = 0; m.n = 9; say(D.MON[m.k].n + "의 눈빛이 바뀌었다!", "r")
		if m.n < pt.cd[h] + (1 if m.get("help", false) else 0): return false
		var l: Array = pt.b if h else pt.a; sq = l[m.get("pi", 0) % l.size()].duplicate()
	if not _shape(m, sq[0]): # 피할 데가 없으면 다음 수로 넘긴다
		if m.get("sq", []).size(): m.sq = []; m.n = 0
		elif sq[0] != "dash" or rng.randf() < .3: m.pi = m.get("pi", 0) + 1
		return false
	if m.get("sq", []).is_empty(): m.pi = m.get("pi", 0) + 1
	sq.pop_front(); m.sq = sq; m.n = 0; return true
func _ray_(at: Vector2i, dv: Vector2i, n: int) -> Array:
	var l := []; var q := at
	for i in n:
		q += dv
		if not open(q): break
		l.append(q)
	return l
func _shape(m: Dictionary, k: String) -> bool:
	var at := Vector2i(m.x, m.y); var me := pv(); var v := me - at; var l := []; var n := 0
	var ax := Vector2i(signi(v.x), 0) if absi(v.x) >= absi(v.y) else Vector2i(0, signi(v.y))
	match k:
		"dash":
			if v.x != 0 and v.y != 0: return false
			l = _ray_(at, ax, 6)
			if not me in l: return false
		"line": l = [me] + _ray_(me, ax, 6) + _ray_(me, -ax, 6)
		"plus": n = 1; l = [me]; for dv in DIRS: l += _ray_(me, dv, 6)
		"slam": l = AROUND.map(func(a): return at + a)
		"slam2":
			n = 1
			for y in range(-2, 3): for x in range(-2, 3): if x != 0 or y != 0: l.append(at + Vector2i(x, y))
		"cross": n = 1; l = [me]; for dv in DIRS: l += _ray_(me, dv, 2)
		"ring": l = AROUND.map(func(a): return me + a)
		"check": for y in range(-3, 4): for x in range(-3, 4): if (x + y) % 2 == 0: l.append(me + Vector2i(x, y))
		"box": n = 1; l = [me] + AROUND.map(func(a): return me + a)
		"three":
			var sd := Vector2i(ax.y, ax.x)
			for o in [-2, 0, 2]: var c: Vector2i = me + sd * o; if open(c): l += [c] + _ray_(c, ax, 5) + _ray_(c, -ax, 5)
	var c := []
	for q in l: if open(q) and q != at and not ix(q.x, q.y) in c: c.append(ix(q.x, q.y))
	if not ix(p.x, p.y) in c and not k in ["ring", "slam", "slam2"]: return false
	if not _dodge(c, n + 1): return false
	zone.append({c=c, v=m.atk * D.BIG, who=m.id, bomb=false, n=n, dash=k == "dash"}); ev.append({t="alert", who=m.id}); snd("cast")
	say(D.MON[m.k].n + _iga(D.MON[m.k].n) + " " + D.PATSAY[k], "r"); return true
func _dodge(c: Array, n: int) -> bool: # n 걸음 안에 벗어날 칸이 있는가
	var f := {ix(p.x, p.y): 0}; var q := [ix(p.x, p.y)]
	while q.size():
		var i: int = q.pop_front()
		if not i in c: return true
		if f[i] >= n: continue
		for dv in DIRS:
			var t: Vector2i = pos(i) + dv; var j := ix(t.x, t.y)
			if not f.has(j) and Du.walk(grid[j]) and mon_at(t).is_empty(): f[j] = f[i] + 1; q.append(j)
	return false
func _slip(m: Dictionary, z: Dictionary, hit: bool) -> void: # 큰 공격이 끝난 자리
	if z.get("dash", false):
		var to := Vector2i(m.x, m.y)
		for i in z.c:
			var q := pos(i)
			if q == pv() or not mon_at(q).is_empty(): break
			to = q
		if to != Vector2i(m.x, m.y): ev.append({t="move", who=m.id, fx=m.x, fy=m.y, x=to.x, y=to.y}); m.x = to.x; m.y = to.y
	m.met = true
	if hit: m.sq = []; return
	if m.get("sq", []).size(): return
	m.open = D.PAT[m.k].open + (1 if m.get("help", false) else 0); ev.append({t="open", who=m.id}); say("피했다! %s 휘청인다. 지금이다!" % (D.MON[m.k].n + _iga(D.MON[m.k].n)), "y")

func _bite(m: Dictionary, b: Dictionary, d: int, rng_ok: bool) -> void: # 괴물의 한 방
	m.chase = 0
	var dir: int = DIRS.find(Vector2i(signi(p.x - m.x), signi(p.y - m.y)))
	m.fl = p.x > m.x if p.x != m.x else m.fl
	ev.append({t="atk", who=m.id, dir=dir})
	if rng_ok: ev.append({t="shot", k="arrow" if b.tr == "range" else "dark", fx=m.x, fy=m.y, x=p.x, y=p.y})
	var v: float = m.atk + rng.randi_range(-1, 1) - (0 if b.tr == "pierce" else dfn())
	var big: bool = m.boss and not pat(m) and turn % 4 == 0
	if big: v *= 1.5
	if m.k == "archer" and m.get("help", false) and rng.randf() < .4: ev.append({t="miss", who=0, x=p.x, y=p.y}); return
	if has("shield") and not rnd.get("block", false): rnd.block = true; say("태윤의 방패가 막아 주었다.", "g"); snd("block"); return
	if has("mist") and rng.randf() < .33: ev.append({t="miss", who=0, x=p.x, y=p.y}); _guts(1); return
	rnd.hitter = m.id
	if p.buff.has("def"): v *= .7
	v = maxf(v, m.atk * .25)
	if rnd.get("brace", -9) >= turn - 1:
		var back := v * 1.2; v *= .15; snd("block"); rnd.brace = -9; if d == 1: _hurt(m, back + atk() * .4, false)
	if boon.get("guard", "") == "name" and grid[ix(p.x, p.y)] == 2: v *= .75
	if zone_no() == 2 and grid[ix(p.x - DIRS[p.dir].x, p.y - DIRS[p.dir].y)] in [0, 3]: v *= .75 # 벽을 등졌다
	if p.buff.has("bind"): v *= nv("chain", .6, .4, 1.0)
	if d == 1 and DIRS[p.dir] == Vector2i(m.x - p.x, m.y - p.y): v *= nv("facestone", .8, .65, 1.0)
	if grid[ix(p.x, p.y)] == 2: v *= nv("skel", .7, .55, 1.0)
	if d > 1: v *= nv("dart", .7, .5, 1.0)
	if did == "대기": v *= nv("guard", .6, .4, 1.0)
	if note("slime") and rnd.get("free", 0) < nv("slime", 1, 3): rnd.free = rnd.get("free", 0) + 1; v *= .5
	_harm(int(round(v)), mname(m))
	if m.k == "thief" and not m.get("help", false) and p.coin > 0 and not dead: var st := mini(p.coin, 2 + depth / 2); p.coin -= st; say("하루가 동전 %d개를 훔쳤다!" % st, "r")
	if dead: return
	if b.tr == "loot" and p.coin > 0: m.bag = mini(p.coin, 4 + depth); p.coin -= m.bag; m.n = 0; say("짐 진 쥐가 동전 %d개를 훔쳐 달아난다!" % m.bag, "r")
	if b.tr == "douse" and rng.randf() < .5: buff("dark", 6)
	if b.tr == "book" and m.get("ate", "") == "":
		var l: Array = p.scr.filter(func(k): return not D.SCROLL[k].has("relic"))
		if l.size(): m.ate = l[rng.randi() % l.size()]; p.scr.erase(m.ate); say("책벌레가 %s 먹어 버렸다!" % (D.SCROLL[m.ate].n + _j(D.SCROLL[m.ate].n, "을", "를")), "r"); m.atk *= 1.15
	if b.tr == "flit": # 때리고 물러난다
		for dv: Vector2i in DIRS:
			var q := Vector2i(m.x, m.y) + dv
			if open(q) and mon_at(q).is_empty() and absi(q.x - p.x) + absi(q.y - p.y) > 1 and not grid[ix(q.x, q.y)] in [5, 6]: ev.append({t="hop", who=m.id, x=q.x, y=q.y}); m.x = q.x; m.y = q.y; m.met = false; break
	if b.tr == "blink" and p.mp > 0: p.mp = maxi(0, p.mp - 2); say("도깨비불이 마나를 핥아 갔다.", "r")
	if b.tr in ["heal", "phase"] and rng.randf() < .2: buff("weak", 6)
	if p.tr == "thorn" and d == 1 and not dead:
		_hurt(m, 2 + p.lv / 3, false)
		if m.hp <= 0: return
	if b.tr == "drain": m.hp = mini(m.mhp, m.hp + 2)
	if b.tr == "poison" and rng.randf() < .3: buff("poison", 4)
func _mons_turn() -> void:
	_burst()
	if dead: return
	var nm := _near_map(90 if mons.any(func(m): return m.lost < -1 and m.st == "hunt") else 22) # 방울이 울리면 먼 데서도 온다
	for m in mons.duplicate():
		if dead: return
		if not m in mons: continue
		var c := ix(m.x, m.y)
		if m.fz > 0 and pat(m) and turn < m.get("fzr", 0): m.fz = 0 # 큰 놈은 거듭 얼지 않는다
		if m.fz > 0:
			m.fz -= 1; m.fzr = turn + 8
			continue
		if m.k == "hollow": continue
		var b: Dictionary = D.MON[m.k]
		var saw: bool = vis.has(c) and (m.foe or not p.buff.has("hide"))
		var d: int = nm.get(c, 99)
		if b.tr == "copy": b = b.duplicate(); b.tr = D.MON[rnd.get("lastk", "slime")].tr if not D.MON[rnd.get("lastk", "slime")].tr in ["phase", "bomb", "run", "loot"] else "" # 웃는 가면
		if m.k == "goblinking" and m.hp * 2 < m.mhp: b = b.duplicate(); b.tr = "fast"
		if b.tr == "slow" and (turn + m.id) % 2: continue
		var ph: bool = b.tr == "phase"
		if ph: d = absi(m.x - p.x) + absi(m.y - p.y)
		if m.foe:
			m.lost = 0
			if _foe(m, d, saw) or d == 99: continue
		if pat(m) and (m.foe or m.st == "hunt") and _pattern(m, d, saw): continue
		match m.st:
			"sleep":
				if saw and d <= 3 and note("sleep") == 0 and rng.randf() < .28 * (.35 if p.tr == "socks" else 1.0) * (.15 if has("lost") else 1.0) * (1.8 if p.scr.has("r_bell") or p.tr == "anklet" else 1.0): _wake(m)
				continue
			"roam":
				if saw and d <= 6 and rng.randf() < .7 * (.4 if p.tr == "socks" else 1.0) * (.15 if has("lost") else 1.0): _wake(m); continue
				_roam(m); continue
		if saw: m.lost = mini(0, m.lost)
		else: m.lost += 1
		if (m.lost > 7 and not (ph and not open(Vector2i(m.x, m.y)))) or d == 99: m.st = "roam"; m.met = false; m.to = -1; continue # 놓쳤다
		var line: bool = saw and (m.x == p.x or m.y == p.y) and d == absi(m.x - p.x) + absi(m.y - p.y)
		var rng_ok: bool = ((b.tr == "range" and d <= 5) or (b.tr == "heal" and d <= 4)) and line and d > 1
		if _trick(m, b.tr, d, line): continue
		if d == 1 or rng_ok:
			# 마주친 턴에는 서로 노려보기만 하고, 다음 턴부터 한 대씩
			if not m.met: m.met = true; continue
			_bite(m, b, d, rng_ok)
			continue
		if ph: # 벽을 그대로 지나 똑바로 다가온다
			for k in ([3, 2, 0, 1] if absi(p.x - m.x) >= absi(p.y - m.y) else [0, 1, 3, 2]):
				var q: Vector2i = Vector2i(m.x, m.y) + DIRS[k]
				if absi(q.x - p.x) + absi(q.y - p.y) >= d or q == pv() or not mon_at(q).is_empty(): continue
				if DIRS[k].x != 0: m.fl = DIRS[k].x > 0
				ev.append({t="move", who=m.id, fx=m.x, fy=m.y, x=q.x, y=q.y}); m.x = q.x; m.y = q.y
				if d - 1 == 1: m.met = true
				break
			continue
		for s in (2 if b.tr == "fast" else 1):
			var best := -1
			var bd: int = nm[ix(m.x, m.y)]
			if bd <= 1: break
			for k in 4:
				var q: Vector2i = Vector2i(m.x, m.y) + DIRS[k]
				var qi := ix(q.x, q.y)
				if nm.has(qi) and nm[qi] < bd and mon_at(q).is_empty() and q != pv(): bd = nm[qi]; best = k # 혀에 끌려온 뒤에도 겹치지 않게
			if best < 0: break
			var q2: Vector2i = Vector2i(m.x, m.y) + DIRS[best]
			if DIRS[best].x != 0: m.fl = DIRS[best].x > 0
			ev.append({t="move", who=m.id, fx=m.x, fy=m.y, x=q2.x, y=q2.y})
			m.x = q2.x; m.y = q2.y
			if nm[ix(m.x, m.y)] == 1:
				m.met = true; m.chase = m.get("chase", 0) + 1 if m.get("by", false) else 0
				if m.chase >= int(nv("snail", 3, 5, 2)): _bite(m, b, 1, false); break # 등을 보이고 계속 물러나면 따라붙어 때린다(한 번 피하는 건 괜찮다)
	for m in mons: m.by = absi(m.x - p.x) + absi(m.y - p.y) == 1

func _wake(m: Dictionary) -> void:
	if p.rum >= 12 and not m.foe and not m.boss and rng.randf() < .12: m.st = "roam"; m.met = false; say(mname(m) + _iga(mname(m)) + " 나를 알아보고 달아난다.", "g"); return
	if p.rum >= 3 and m.k == "shaman" and not rnd.get("hey", false): rnd.hey = true; say("꼬마 주술사: '또 너냐.'", "w")
	m.st = "hunt"; m.lost = 0; ev.append({t="alert", who=m.id}); ev.append({t="say", s=mname(m) + _iga(mname(m)) + " 눈치챘다!", c="r"})
static func _j(w: String, a: String, b: String) -> String: return a if (w.unicode_at(w.length() - 1) - 0xAC00) % 28 else b
func snd(k: String) -> void: ev.append({t="snd", k=k})
static func _iga(w: String) -> String: return "이" if (w.unicode_at(w.length() - 1) - 0xAC00) % 28 else "가"
func _roam(m: Dictionary) -> void: # 방과 방 사이를 어슬렁거린다
	if m.to < 0 or Vector2i(m.x, m.y) == pos(m.to) or rng.randf() < .03:
		var rs: Array = du.rooms.filter(func(a): return a.k != "shop")
		var r: Rect2i = rs[rng.randi() % rs.size()].r; m.to = ix(r.position.x + r.size.x / 2, r.position.y + r.size.y / 2)
	if m.get("tm", {}).is_empty() or m.get("tt", -1) != m.to: m.tm = du.reach(pos(m.to)); m.tt = m.to
	var bd: int = m.tm.get(ix(m.x, m.y), 999); var best := Vector2i(-1, -1)
	for d: Vector2i in DIRS:
		var q := Vector2i(m.x, m.y) + d
		if m.tm.get(ix(q.x, q.y), 999) < bd and mon_at(q).is_empty() and q != pv() and open(q): bd = m.tm[ix(q.x, q.y)]; best = q
	if best.x < 0: m.to = -1; return
	if best.x != m.x: m.fl = best.x > m.x
	ev.append({t="move", who=m.id, fx=m.x, fy=m.y, x=best.x, y=best.y}); m.x = best.x; m.y = best.y

func _rise() -> void: # 석상에서 깨어난다: 그때의 나로, 그 뒤에 산 능력을 더해서
	var n := p; var o: Dictionary = stone.p.duplicate(true); depth = stone.d; rnd.d0 = depth
	for k in ["hp", "atk", "def", "mp", "luck"]:
		var c: int = int(n.pz.get(k, 0)) - int(o.pz.get(k, 0))
		match k:
			"hp": o.mhp += c * 3
			"mp": o.mmp += c * 2
			_: o[k] += c
	for k in ["pz", "w", "rum", "bagx", "vow", "friend"]: o[k] = n[k]
	for k in n.skill: if not o.skill.has(k): o.skill[k] = n.skill[k]
	if n.tr != "" and o.tr == "": o.tr = n.tr
	stone.n = int(stone.get("n", 0)) + 1; var g: int = mini(12, stone.n - 1); o.mhp += g * 2; o.atk += g / 3 # 거듭 일어날수록 몸이 기억한다
	o.hp = o.mhp; o.mp = o.mmp; o.pot = maxi(o.pot, n.pot + 1); o.buff = {}; o.grit = 0.0; o.edge = false; o.cd = 0; o.cds = {}
	p = o; say("석상 앞에서 눈을 떴다. 지하 %d층이다." % floor_no(), "y")
	if g > 0: say("몸이 지난 죽음을 기억한다. 생명력 +%d%s" % [g * 2, ", 공격 +%d" % (g / 3) if g > 2 else ""], "g")
func _stone() -> void: # 옛 동료를 쓰러뜨리고 다음 층에 올라서면 석상이 선다
	var f: String = Story.FOES.get(depth - 1, "")
	if mode != "story" or not f in slain or depth < stone.get("d", 0) or (depth == stone.get("d", 0) and p.lv <= stone.p.lv): return
	stone = {d=depth, p=p.duplicate(true)}; ev.append({t="slain"}); say("석상이 눈을 떴다. 이제 죽어도 여기서 일어난다.", "y")

# ------------------------------------------------ 저장
func dump() -> Dictionary:
	for m in mons: m.erase("tm")
	return {mode=mode, slain=slain, met=met, zone=zone, haz=haz, v=8, stone=stone, trace=trace, hint=hint, boon=boon, lose=lose, gave=gave, mine=mine, ft=ft, gift=gift, found=found, been=been, nt=nt, learn=learn, rec=rec, rnd=rnd, seed=seed_, depth=depth, rs=str(rng.state), g=grid, seen=seen, p=p, objs=objs, mons=mons, turn=turn, kills=kills, bosses=bosses, nid=nid, stop=stop_t, pend=pend, lvq=lvq}
func restore(d: Dictionary) -> bool:
	if d.get("v", 0) != 8: return false
	rnd = d.rnd; stone = d.stone; seed_ = d.seed; depth = d.depth; mode = d.get("mode", "free"); slain = d.get("slain", []); met = d.get("met", []); _build()
	rng.seed = 1; rng.state = int(d.rs); grid = d.g; seen = d.seen
	for i in W * W: if grid[i] == Du.HOLE: du.g[i] = Du.HOLE
	p = d.p; objs = d.objs; mons = d.mons; turn = d.turn; kills = d.kills; bosses = d.bosses; nid = d.nid; stop_t = d.stop; pend = d.pend; lvq = d.lvq
	zone = d.zone if d.get("zone") is Array else []; haz = d.get("haz", {})
	trace = d.trace; hint = d.hint; boon = d.boon; lose = d.lose; gave = d.gave; mine = d.mine; ft = d.ft; gift = d.gift; found = d.found; been = d.been; nt = d.nt; learn = d.learn; rec = d.rec; rnd = d.rnd
	look(); return true
