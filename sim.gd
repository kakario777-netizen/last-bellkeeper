extends RefCounted
# 화면과 상관없는 게임 규칙. 자동 플레이 시험도 이 파일만 돌린다.
const D := preload("res://data.gd")
const W := 256
const DIRS := [Vector2i(0,1), Vector2i(0,-1), Vector2i(-1,0), Vector2i(1,0)] # 아래 위 왼 오른
var rng := RandomNumberGenerator.new()
var seed_ := 0
var grid := PackedByteArray()  # 0 벽 1 길 2 금 간 벽
var zone := PackedByteArray()
var dist := PackedInt32Array()
var main := {}                 # 큰길 칸 -> 순서
var order: Array[int] = []     # 큰길 칸 목록
var objs := {}
var mons := []
var p := {}
var turn := 0
var kills := 0
var bosses := 0
var nid := 1
var far := 0
var stop_t := 0
var ev := []        # 화면에서 재생할 일들
var pend := {}      # 고르기 창
var lvq := 0
var dead := false
var won := false
var killer := ""

func ix(x: int, y: int) -> int: return y * W + x
func pos(i: int) -> Vector2i: return Vector2i(i % W, i / W)
func say(s: String, c := "w") -> void: ev.append({t="say", s=s, c=c})

# ------------------------------------------------ 지도
func make_map(s: int) -> void:
	seed_ = s
	var r := RandomNumberGenerator.new()
	r.seed = s
	grid.resize(W * W); grid.fill(0)
	zone.resize(W * W); zone.fill(255)
	dist.resize(W * W); dist.fill(-1)
	main.clear(); order.clear()
	var N := 20
	var node := []
	for j in N:
		for i in N: node.append(Vector2i(13 + i * 12 + r.randi_range(-3, 3), 13 + j * 12 + r.randi_range(-3, 3)))
	# 갈래 없는 긴 길을 얻으려고 깊이 우선으로 나무를 만든 뒤 가장 긴 줄기를 쓴다
	var adj := []
	for i in N * N: adj.append([])
	var seen := {}
	var st := [r.randi() % (N * N)]
	seen[st[0]] = true
	while st.size():
		var a: int = st[-1]
		var c := []
		for d: Vector2i in DIRS:
			var q := Vector2i(a % N, a / N) + d
			if q.x >= 0 and q.y >= 0 and q.x < N and q.y < N and not seen.has(q.y * N + q.x): c.append(q.y * N + q.x)
		if c.is_empty(): st.pop_back(); continue
		var b: int = c[r.randi() % c.size()]
		seen[b] = true; adj[a].append(b); adj[b].append(a); st.append(b)
	var e1: Array = _far(adj, 0)
	var e2: Array = _far(adj, e1[-1])
	var route: Array = e2
	var on := {}
	for n in route: on[n] = true
	var last := -1
	for k in route.size():
		if k > 0: _carve(node[route[k - 1]], node[route[k]], 2 if r.randf() < .35 else 1, r)
	var ends := []
	for k in range(1, route.size() - 1):
		for b in adj[route[k]]:
			if not on.has(b) and r.randf() < .55:
				var secret := r.randf() < .45
				_carve(node[route[k]], node[b], 1, r)
				ends.append([node[route[k]], node[b], secret])
	var start: Vector2i = node[route[0]]
	_bfs(start, dist)
	# 큰길 순서: 끝에서 거꾸로 따라온다
	var cur: Vector2i = node[route[-1]]
	while cur != start:
		order.append(ix(cur.x, cur.y))
		for d: Vector2i in DIRS:
			var q: Vector2i = cur + d
			if dist[ix(q.x, q.y)] == dist[ix(cur.x, cur.y)] - 1: cur = q; break
	order.append(ix(start.x, start.y)); order.reverse()
	for i in order.size(): main[order[i]] = i
	for i in order.size():
		var q := pos(order[i])
		for y in range(-7, 8):
			for x in range(-7, 8):
				var a := q + Vector2i(x, y)
				if a.x >= 0 and a.y >= 0 and a.x < W and a.y < W and zone[ix(a.x, a.y)] == 255: zone[ix(a.x, a.y)] = (maxi(0, i - (a.x * 7 + a.y * 13) % 9) / D.ZLEN) % 5 # 경계가 들쭉날쭉 섞인다
	for e in ends:
		var z2 := zone[ix(e[0].x, e[0].y)]
		for y in range(-7, 8):
			for x in range(-7, 8):
				var a: Vector2i = e[1] + Vector2i(x, y)
				if a.x >= 0 and a.y >= 0 and a.x < W and a.y < W and zone[ix(a.x, a.y)] == 255: zone[ix(a.x, a.y)] = z2
	set_meta("ends", ends); set_meta("start", start)

func _far(adj: Array, s: int) -> Array:
	var par := {s: -1}
	var q := [s]
	var h := 0
	while h < q.size():
		for b in adj[q[h]]:
			if not par.has(b): par[b] = q[h]; q.append(b)
		h += 1
	var out := []
	var c: int = q[-1]
	while c != -1: out.append(c); c = par[c]
	out.reverse()
	if out[-1] == s: out.reverse()
	return out

func _carve(a: Vector2i, b: Vector2i, w: int, r: RandomNumberGenerator) -> void:
	var c := a
	var hor := absi(b.x - a.x) > absi(b.y - a.y)
	var mid := r.randi_range(3, 7)
	var n := 0
	while c != b:
		_dig(c, w, hor)
		if hor:
			if (n >= mid or c.x == b.x) and c.y != b.y: c.y += signi(b.y - c.y)
			else: c.x += signi(b.x - c.x); n += 1
		else:
			if (n >= mid or c.y == b.y) and c.x != b.x: c.x += signi(b.x - c.x)
			else: c.y += signi(b.y - c.y); n += 1
	_dig(b, w, hor)

func _dig(c: Vector2i, w: int, _hor: bool) -> void:
	grid[ix(c.x, c.y)] = 1
	if w == 2:
		for o in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]: grid[ix(c.x + o.x, c.y + o.y)] = 1

func _bfs(s: Vector2i, out: PackedInt32Array, lim := 1 << 30) -> void:
	var q := [ix(s.x, s.y)]
	out[q[0]] = 0
	var h := 0
	while h < q.size():
		var a: int = q[h]; h += 1
		if out[a] >= lim: continue
		for o: int in [W, -W, -1, 1]:
			if grid[a + o] == 1 and out[a + o] < 0: out[a + o] = out[a] + 1; q.append(a + o)

# ------------------------------------------------ 새 판
func new_run(s: int, meta: Dictionary) -> void:
	make_map(s)
	rng.seed = s + 99
	var ps: Dictionary = meta.get("pas", {})
	var st: Vector2i = get_meta("start")
	p = {x=st.x, y=st.y, dir=0, hp=32, mhp=32, mp=6, mmp=6, atk=5 + int(ps.get("atk", 0)), def=int(ps.get("def", 0)), lv=1, xp=0, coin=0,
		wep=0, arm=0, skill={}, cd=0, pot=1, scr=[], buff={}, luck=int(ps.get("luck", 0))}
	p.mhp += 3 * int(ps.get("hp", 0)); p.hp = p.mhp
	p.mmp += 2 * int(ps.get("mp", 0)); p.mp = p.mmp
	match str(meta.get("start", "")):
		"potion": p.pot += 2
		"bolt": p.scr.append("bolt")
		"wep": p.wep = 1
		"arm": p.arm = 1
		"fire": p.skill["fire"] = 1
	objs.clear(); mons.clear(); turn = 0; kills = 0; bosses = 0; nid = 1; far = 0; dead = false; won = false; pend = {}; lvq = 0; stop_t = 0; ev = []
	_populate()

func _populate() -> void:
	for e in get_meta("ends"):
		var b: Vector2i = e[1]
		if e[2]:
			objs[ix(b.x, b.y)] = {k="shop"}
			# 큰길에서 갈라지는 첫 칸을 금 간 벽으로 막는다
			var c := b
			while true:
				var nx := c
				for d: Vector2i in DIRS:
					var q: Vector2i = c + d
					if grid[ix(q.x, q.y)] == 1 and dist[ix(q.x, q.y)] == dist[ix(c.x, c.y)] - 1: nx = q; break
				if nx == c or _wide_near(nx): break
				c = nx
			if c != b: grid[ix(c.x, c.y)] = 2
		else:
			objs[ix(b.x, b.y)] = {k="chest", rich=true}
	var i := 7
	var lastk := ""
	while i < order.size() - 3:
		var c: int = order[i]
		if i % D.ZLEN >= D.ZLEN - 6 and i % D.ZLEN <= D.ZLEN - 2:
			i = i - i % D.ZLEN + D.ZLEN - 3
			_mon("boss", pos(order[i]), i); i += 8; lastk = ""; continue
		var r := rng.randf()
		var k := ""
		if r < .47: k = "mon"
		elif r < .63: k = "trap"
		elif r < .72: k = "chest"
		elif r < .83: k = "event"
		elif r < .90: k = "shrine"
		elif r < .96: k = "coin"
		else: k = "potion"
		if k == lastk and k in ["event", "chest", "shrine", "potion"]: k = "mon"
		lastk = k
		if i < 14 and k == "trap": k = "coin"
		match k:
			"mon":
				var z := (i / D.ZLEN) % 5
				var pool: Array = D.ZMON[z]
				_mon(pool[rng.randi() % pool.size()], pos(c), i)
				if i > 160 and rng.randf() < .18 and i + 2 < order.size(): _mon(pool[rng.randi() % pool.size()], pos(order[i + 2]), i)
			"trap":
				var t: String = ["spike", "spike", "dart", "rock", "curse", "warp"][rng.randi() % 6]
				objs[c] = {k="trap", s=t, seen=t == "spike" or rng.randf() < .25 + .2 * p.luck}
				if t == "spike" and rng.randf() < .5 and i + 2 < order.size(): objs[order[i + 2]] = {k="trap", s="spike", seen=true, ph=1}
			"chest": objs[c] = {k="chest", rich=false}
			"event": objs[c] = {k="event", s=D.EVENT.keys()[rng.randi() % D.EVENT.size()]}
			"shrine": objs[c] = {k="shrine"}
			"coin": objs[c] = {k="coin", v=rng.randi_range(2, 5) + i / 200}
			"potion": objs[c] = {k="potion"}
		i += rng.randi_range(4, 8)
	objs[order[-1]] = {k="gate"}

func _wide_near(c: Vector2i) -> bool: return main.has(ix(c.x, c.y)) or _open_n(c) > 2
func _open_n(c: Vector2i) -> int:
	var n := 0
	for d: Vector2i in DIRS: if grid[ix(c.x + d.x, c.y + d.y)] == 1: n += 1
	return n

func night() -> int: return turn / D.NIGHT
func _mon(k: String, at: Vector2i, i: int, awake := false) -> Dictionary:
	var b: Dictionary = D.MON[k]
	var f := 1.0 + i * .0042 + night() * .10
	var m := {id=nid, k=k, x=at.x, y=at.y, hp=int(b.hp * f), atk=b.atk * (1.0 + i * .0028 + night() * .075), def=b.def + int(i / 260.0), xp=int(b.xp * (1 + i * .003)), aw=awake, met=false, fz=0, fl=false, z=zone[ix(at.x, at.y)]}
	m.mhp = m.hp
	nid += 1; mons.append(m); return m
func mname(m: Dictionary) -> String: return D.BOSS[m.z % 5] if m.k == "boss" else D.MON[m.k].n

# ------------------------------------------------ 계산
func atk() -> float:
	var a: float = p.atk + D.WEP[p.wep][1]
	if p.buff.has("atk"): a *= 1.3
	if p.buff.has("weak"): a *= .7
	return a
func dfn() -> int: return p.def + D.ARM[p.arm][1]
func sight() -> int: return 3 if p.buff.has("dark") else 6
func need() -> int: return 10 + p.lv * 9 + p.lv * p.lv
func credit() -> int: return (0 if turn < 60 else 1) + turn / 180 + bosses
func pv() -> Vector2i: return Vector2i(p.x, p.y)
func mon_at(c: Vector2i) -> Dictionary:
	for m in mons: if m.x == c.x and m.y == c.y: return m
	return {}
func spike_up(o: Dictionary, t := -1) -> bool: return ((turn if t < 0 else t) + int(o.get("ph", 0))) % 3 == 0
func open(c: Vector2i) -> bool: return grid[ix(c.x, c.y)] == 1
func seen_mons(r := 6) -> Array:
	var o := []
	for m in mons: if absi(m.x - p.x) + absi(m.y - p.y) <= r: o.append(m)
	return o

# ------------------------------------------------ 내 행동 (true = 턴 씀)
func busy() -> bool: return dead or won or not pend.is_empty()
func move(d: int) -> bool:
	if busy(): return false
	p.dir = d
	var c: Vector2i = pv() + DIRS[d]
	var m := mon_at(c)
	if not m.is_empty():
		ev.append({t="atk", who=0, dir=d})
		if m.k == "bat" and m.fz <= 0 and rng.randf() < .2: ev.append({t="miss", who=m.id, x=m.x, y=m.y})
		else: _hurt(m, atk() - m.def + rng.randi_range(-1, 1), rng.randf() < .08)
		_end(); return true
	var g := grid[ix(c.x, c.y)]
	if g == 2:
		grid[ix(c.x, c.y)] = 1
		ev.append({t="atk", who=0, dir=d}); ev.append({t="fx", k="rock", x=c.x, y=c.y})
		say("금 간 벽이 무너지고 숨은 길이 드러났다!", "y"); _end(); return true
	if g == 0: return false
	ev.append({t="move", who=0, fx=p.x, fy=p.y, x=c.x, y=c.y})
	p.x = c.x; p.y = c.y
	far = maxi(far, main.get(ix(c.x, c.y), 0))
	_step(); _end(); return true
func wait() -> bool:
	if busy(): return false
	_step_spike(); _end(); return true
func skill(k: String) -> bool:
	if busy() or not p.skill.has(k): return false
	var s: Dictionary = D.SKILL[k]
	if p.mp < s.mp: say("마나가 모자라다.", "r"); return false
	if s.cd > 0 and p.cd > 0: say("아직 쓸 수 없다. (%d턴)" % p.cd, "r"); return false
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
			_hurt(hit, 4 + p.lv * 1.4 + rk * 4 + atk() * .5, false)
		"frost":
			var hs := []
			for m in mons: if maxi(absi(m.x - p.x), absi(m.y - p.y)) <= 2: hs.append(m)
			if hs.is_empty(): say("가까운 적이 없다.", "r"); return false
			ev.append({t="cast", dir=p.dir}); ev.append({t="fx", k="frost", x=p.x, y=p.y})
			for m in hs:
				m.fz = (1 if m.k == "boss" else 2) + (1 if rk >= 3 else 0); m.aw = true
				_hurt(m, 2 + p.lv * .8 + rk * 2.5 + atk() * .3, false)
		"smash":
			var m := mon_at(pv() + fw)
			if m.is_empty(): say("바로 앞에 적이 없다.", "r"); return false
			ev.append({t="atk", who=0, dir=p.dir, big=true})
			if m.k != "boss": m.fz = 1
			_hurt(m, atk() * (1.7 + rk * .3) - m.def, true); p.cd = s.cd + 1
	p.mp -= s.mp
	_end(); return true
func potion() -> bool:
	if busy() or p.pot <= 0: return false
	if p.hp >= p.mhp: say("이미 멀쩡하다.", "w"); return false
	p.pot -= 1; _heal(int(p.mhp * .45)); p.buff.erase("poison"); say("물약을 마셨다.", "g"); _end(); return true
func scroll(i: int) -> bool:
	if busy() or i >= p.scr.size(): return false
	var k: String = p.scr[i]
	var hs := seen_mons(7)
	if k == "bolt" and hs.is_empty(): say("보이는 적이 없다.", "r"); return false
	p.scr.remove_at(i)
	ev.append({t="cast", dir=p.dir}); say(D.SCROLL[k].n + "를 펼쳤다!", "y")
	match k:
		"bolt":
			ev.append({t="flash"})
			for m in hs: ev.append({t="fx", k="bolt", x=m.x, y=m.y}); _hurt(m, 14 + p.lv * 3, true)
		"heal": _heal(int(p.mhp * .6)); p.buff.erase("poison")
		"time": stop_t = 5
		"blink":
			var i0: int = main.get(ix(p.x, p.y), far)
			for n in range(mini(i0 + 8, order.size() - 1), i0, -1):
				var c := pos(order[n])
				if mon_at(c).is_empty() and not objs.has(order[n]):
					ev.append({t="warp", x=c.x, y=c.y}); p.x = c.x; p.y = c.y; far = maxi(far, n); break
	_end(); return true

func _hurt(m: Dictionary, v: float, crit: bool) -> void:
	var d := maxi(1, int(round(v * (1.6 if crit and v > 0 else 1.0))))
	m.hp -= d; m.aw = true; m.met = true
	ev.append({t="hit", who=m.id, v=d, crit=crit, hp=maxi(0, m.hp), x=m.x, y=m.y})
	if m.hp <= 0:
		mons.erase(m); kills += 1
		ev.append({t="die", who=m.id, x=m.x, y=m.y})
		var c := ix(m.x, m.y)
		if m.k == "boss":
			bosses += 1; say(mname(m) + " 쓰러뜨렸다! 크레딧 +1", "y"); objs[c] = {k="chest", rich=true}
		elif not objs.has(c) and rng.randf() < .45: objs[c] = {k="coin", v=rng.randi_range(1, 4) + far / 200}
		elif not objs.has(c) and rng.randf() < .05: objs[c] = {k="potion"}
		_xp(m.xp)
func _xp(v: int) -> void:
	p.xp += v
	while p.xp >= need():
		p.xp -= need(); p.lv += 1; p.mhp += 2; _heal(int(p.mhp * .35)); p.mp = mini(p.mmp, p.mp + 3); lvq += 1
		ev.append({t="fx", k="level", x=p.x, y=p.y}); say("레벨 %d!" % p.lv, "y")
func _heal(v: int) -> void:
	var a: int = p.hp
	p.hp = mini(p.mhp, p.hp + v)
	if p.hp > a: ev.append({t="heal", v=p.hp - a, hp=p.hp})
func _harm(v: int, why: String) -> void:
	v = maxi(1, v); p.hp -= v
	ev.append({t="hit", who=0, v=v, crit=false, hp=maxi(0, p.hp), x=p.x, y=p.y})
	if p.hp <= 0 and not dead:
		dead = true; killer = why; ev.append({t="die", who=0, x=p.x, y=p.y})
func buff(k: String, n: int) -> void:
	p.buff[k] = maxi(int(p.buff.get(k, 0)), n)
	say("%s (%d턴) - %s" % [D.BUFF[k].n, n, D.BUFF[k].d], "g" if D.BUFF[k].good else "r")

# ------------------------------------------------ 밟았을 때
func _trapv() -> int: return 3 + int(far / 70.0) + night() / 2
func _step_spike() -> void:
	var o: Dictionary = objs.get(ix(p.x, p.y), {})
	if o.get("k", "") == "trap" and o.s == "spike" and spike_up(o, turn + 1): _harm(_trapv(), "가시 함정"); say("가시가 솟아올랐다!", "r")
func _step() -> void:
	var c := ix(p.x, p.y)
	if not objs.has(c): return
	var o: Dictionary = objs[c]
	match o.k:
		"trap":
			if o.s == "spike": _step_spike(); return
			o.seen = true
			if o.get("done", false): return
			o.done = true
			match o.s:
				"dart": say("독침이 날아왔다!", "r"); _harm(_trapv() / 2 + 1, "독침 함정"); buff("poison", 5)
				"rock": say("머리 위에서 돌이 떨어졌다!", "r"); ev.append({t="fx", k="rock", x=p.x, y=p.y}); _harm(int(_trapv() * 1.4), "낙석 함정")
				"curse": say("바닥의 문양이 검게 타올랐다!", "r"); buff(["weak", "dark"][rng.randi() % 2], 25)
				"warp":
					var i: int = maxi(0, main.get(c, far) - 12)
					var q := pos(order[i])
					if mon_at(q).is_empty(): say("발밑이 꺼지더니 왔던 길로 돌아왔다!", "r"); ev.append({t="warp", x=q.x, y=q.y}); p.x = q.x; p.y = q.y
		"coin": p.coin += o.v; objs.erase(c); ev.append({t="pick", k="coin", s="+%d" % o.v})
		"potion": p.pot += 1; objs.erase(c); ev.append({t="pick", k="potion", s="물약"}); say("물약을 주웠다.", "g")
		"chest":
			if o.get("open", false): return
			o.open = true; ev.append({t="fx", k="chest", x=p.x, y=p.y})
			var r := rng.randf() - (.22 if o.rich else 0.0)
			if r < .30: _gear()
			elif r < .45: _scroll()
			elif r < .62: p.pot += 1; say("상자에서 물약이 나왔다.", "g")
			elif r < .90: _coin(rng.randi_range(5, 10) + far / 60)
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
		"gate": won = true
func _coin(v: int) -> void:
	p.coin = maxi(0, p.coin + v); say(("동전 %d개를 얻었다." if v > 0 else "동전 %d개를 썼다.") % absi(v), "y")
func _scroll(k := "") -> void:
	if k == "": k = D.SCROLL.keys()[rng.randi() % 4]
	if p.scr.size() >= 2: say(D.SCROLL[k].n + ", 가방이 꽉 차서 팔았다.", "w"); _coin(6)
	else: p.scr.append(k); say(D.SCROLL[k].n + "를 얻었다!", "y")
func _gear() -> void:
	var top := 1 + far / 170
	if rng.randf() < .55:
		var w := clampi(rng.randi_range(maxi(1, top - 1), top + 1), 1, 5)
		if w > p.wep: p.wep = w; say("%s 장착! 공격 +%d" % [D.WEP[w][0], D.WEP[w][1]], "y")
		else: say("낡은 무기는 고철로 팔았다."); _coin(4 + w * 2)
	else:
		var a := clampi(rng.randi_range(maxi(1, top / 2), 1 + top / 2), 1, 3)
		if a > p.arm: p.arm = a; say("%s 장착! 방어 +%d" % [D.ARM[a][0], D.ARM[a][1]], "y")
		else: say("낡은 갑옷은 고철로 팔았다."); _coin(4 + a * 3)
func _stock() -> Array:
	var f := 1.0 + far * .002
	var o := [["potion", "물약", "potion", int(8 * f)], ["heal", "생명력 전부 회복", "i_heal", int(14 * f)]]
	var s: String = D.SCROLL.keys()[rng.randi() % 4]
	o.append(["s_" + s, D.SCROLL[s].n, D.SCROLL[s].i, int(15 * f)])
	if p.wep < 5: o.append(["wep", "%s (공격 +%d)" % D.WEP[p.wep + 1], "i_atk", int((16 + p.wep * 9) * f)])
	elif p.arm < 3: o.append(["arm", "%s (방어 +%d)" % D.ARM[p.arm + 1], "i_def", int((18 + p.arm * 14) * f)])
	return o

# ------------------------------------------------ 고르기 창
func choose(i: int) -> void:
	if pend.is_empty(): return
	match pend.k:
		"level":
			var k: String = pend.o[i]
			pend = {}
			match k:
				"hp": p.mhp += 6; _heal(6)
				"atk": p.atk += 1
				"def": p.def += 1
				"mp": p.mmp += 4; p.mp = p.mmp
				_: p.skill[k] = int(p.skill.get(k, 0)) + 1; say("%s %s" % [D.SKILL[k].n, "습득!" if p.skill[k] == 1 else "강화!"], "y")
			_next()
		"event":
			var o: Array = D.EVENT[pend.s].o[i][1]
			if i >= 0 and not can(i): return
			objs.erase(pend.c); pend = {}
			var tot := 0
			for r in o: tot += r[0]
			var x := rng.randi() % tot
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
			else: _scroll(it[0].substr(2))
func Dlast() -> int: return D.EVENT[pend.s].o.size() - 1
func can(i: int) -> bool:
	for r in D.EVENT[pend.s].o[i][1]:
		for e in r[2]: if e[0] == "coin" and e[1] < 0 and p.coin < -e[1]: return false
	return true
func _effect(e: Array) -> void:
	match e[0]:
		"hp":
			if e[1] > 0: _heal(int(p.mhp * e[1] / 100.0))
			else: _harm(mini(p.hp - 1, int(p.mhp * -e[1] / 100.0)), "제단") if p.hp > 1 else null
		"mp": p.mp = p.mmp
		"coin": _coin(e[1])
		"xp": _xp(e[1])
		"potion": p.pot += e[1]
		"scroll": _scroll()
		"gear": _gear()
		"buff": buff(e[1], e[2])
		"wait": turn += e[1]
		"ambush":
			for d: Vector2i in DIRS:
				var c: Vector2i = pv() + d
				if open(c) and mon_at(c).is_empty():
					var m := _mon(e[1], c, main.get(ix(c.x, c.y), far), true)
					ev.append({t="spawn", who=m.id, x=c.x, y=c.y}); break
func _next() -> void:
	if dead or not pend.is_empty() or lvq <= 0: return
	lvq -= 1
	var pool: Array = ["hp", "atk", "def", "mp"]
	if p.def >= 6: pool.erase("def")
	for k in D.SKILL: if int(p.skill.get(k, 0)) < 5: pool.append(k); if not p.skill.has(k): pool.append(k)
	var o := []
	while o.size() < 3:
		var k: String = pool[rng.randi() % pool.size()]
		if not k in o: o.append(k)
	pend = {k="level", o=o}

# ------------------------------------------------ 턴 끝: 몬스터 차례
func _end() -> void:
	turn += 1
	if p.cd > 0: p.cd -= 1
	if turn % D.NIGHT == 0: say("밤이 깊어진다. 괴물들이 강해졌다.", "r"); ev.append({t="night"})
	if stop_t > 0: stop_t -= 1
	if not dead and stop_t <= 0: _mons_turn()
	if not dead:
		if p.buff.has("poison"): _harm(1 + far / 200, "독")
		if p.buff.has("regen") and turn % 3 == 0: _heal(1 + p.mhp / 25)
		if turn % 9 == 0: _heal(1)
		if turn % 7 == 0: p.mp = mini(p.mmp, p.mp + 1)
		for k in p.buff.keys():
			p.buff[k] -= 1
			if p.buff[k] <= 0: p.buff.erase(k)
		if turn % 60 == 0: _hunter()
	_next()
func _hunter() -> void: # 가만히 버티지 못하게 뒤에서 쫓아온다
	var i: int = maxi(0, main.get(ix(p.x, p.y), far) - 7)
	var c := pos(order[i])
	if absi(c.x - p.x) + absi(c.y - p.y) < 4 or not mon_at(c).is_empty(): return
	var pool: Array = D.ZMON[zone[order[i]]]
	var m := _mon(pool[rng.randi() % pool.size()], c, far, true)
	ev.append({t="spawn", who=m.id, x=c.x, y=c.y}); say("뒤에서 발소리가 들린다...", "r")

func _near_map(lim: int) -> Dictionary:
	var o := {ix(p.x, p.y): 0}
	var q := [ix(p.x, p.y)]
	var h := 0
	while h < q.size():
		var a: int = q[h]; h += 1
		if o[a] >= lim: continue
		for d: int in [W, -W, -1, 1]:
			if grid[a + d] == 1 and not o.has(a + d): o[a + d] = o[a] + 1; q.append(a + d)
	return o
func _mons_turn() -> void:
	var nm := _near_map(12)
	for m in mons.duplicate():
		if dead: return
		var c := ix(m.x, m.y)
		if not nm.has(c): continue
		var d: int = nm[c]
		if m.fz > 0: m.fz -= 1; continue
		if not m.aw:
			if d <= (2 if m.k == "boss" else 4): m.aw = true; ev.append({t="alert", who=m.id})
			if d > 1: continue
		var b: Dictionary = D.MON[m.k]
		var line: bool = (m.x == p.x or m.y == p.y) and d == absi(m.x - p.x) + absi(m.y - p.y)
		var rng_ok: bool = b.tr == "range" and line and d <= 3 and d > 1
		if d == 1 or rng_ok:
			# 마주친 턴에는 서로 노려보기만 하고, 다음 턴부터 한 대씩
			if not m.met: m.met = true; continue
			var dir: int = DIRS.find(Vector2i(signi(p.x - m.x), signi(p.y - m.y)))
			m.fl = p.x > m.x if p.x != m.x else m.fl
			ev.append({t="atk", who=m.id, dir=dir})
			if rng_ok: ev.append({t="shot", k="dark", fx=m.x, fy=m.y, x=p.x, y=p.y})
			var v: float = m.atk + rng.randi_range(-1, 1) - (0 if b.tr == "pierce" else dfn())
			var big: bool = m.k == "boss" and turn % 4 == 0
			if big: v *= 1.5
			if p.buff.has("def"): v *= .7
			_harm(int(round(maxf(v, m.atk * .25))), mname(m))
			if b.tr == "drain": m.hp = mini(m.mhp, m.hp + 2)
			if b.tr == "poison" and rng.randf() < .3: buff("poison", 4)
			continue
		for s in (2 if b.tr == "fast" else 1):
			var best := -1
			var bd: int = nm[ix(m.x, m.y)]
			if bd <= 1: break
			for k in 4:
				var q: Vector2i = Vector2i(m.x, m.y) + DIRS[k]
				var qi := ix(q.x, q.y)
				if nm.has(qi) and nm[qi] < bd and mon_at(q).is_empty(): bd = nm[qi]; best = k
			if best < 0: break
			var q2: Vector2i = Vector2i(m.x, m.y) + DIRS[best]
			if DIRS[best].x != 0: m.fl = DIRS[best].x > 0
			ev.append({t="move", who=m.id, fx=m.x, fy=m.y, x=q2.x, y=q2.y})
			m.x = q2.x; m.y = q2.y
			if nm[ix(m.x, m.y)] == 1: m.met = true

# ------------------------------------------------ 저장
func dump() -> Dictionary:
	return {v=1, seed=seed_, rs=str(rng.state), p=p, objs=objs, mons=mons, turn=turn, kills=kills, bosses=bosses, nid=nid, far=far, stop=stop_t, pend=pend, lvq=lvq, br=_broken()}
func _broken() -> Array:
	var o := []
	for i in W * W: if grid[i] == 2: o.append(i)
	return o
func restore(d: Dictionary) -> void:
	make_map(d.seed)
	for i in d.br: grid[i] = 2
	rng.seed = 1; rng.state = int(d.rs)
	p = d.p; objs = d.objs; mons = d.mons; turn = d.turn; kills = d.kills; bosses = d.bosses; nid = d.nid; far = d.far; stop_t = d.stop; pend = d.pend; lvq = d.lvq
