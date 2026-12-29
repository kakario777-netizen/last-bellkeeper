extends RefCounted
# 랜덤 던전 한 층. 같은 씨앗이면 같은 층이 나온다.
# 만들고 나서 check() 로 스스로 검사하고, 어긋나면 씨앗을 바꿔 다시 짓는다. 끝내 안 되면 plain() 으로 반드시 되는 층을 만든다.
const W := 48
const WALL := 0
const FLOOR := 1
const DOOR := 2
const SECRET := 3   # 금 간 벽: 부딪히면 부서진다
const BLOCK := 4    # 책장·통처럼 못 지나가는 물건(시야는 안 막음)
const UP := 5
const DOWN := 6
const HOLE := 7     # 낭떠러지: 걸어서는 못 가고, 밀리면 떨어진다
const N4 := [Vector2i(0, 1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0)]
var g := PackedByteArray()
var rooms: Array = []   # {r: Rect2i(안쪽), k: 종류, deg: 문 수, doors: []}
var start := Vector2i.ZERO
var exit := Vector2i.ZERO
var block := {}         # 막는 물건 칸 -> 그림 이름
var tries := 0
var rng := RandomNumberGenerator.new()

static func ix(c: Vector2i) -> int: return c.y * W + c.x
static func pos(i: int) -> Vector2i: return Vector2i(i % W, i / W)
static func walk(t: int) -> bool: return t in [FLOOR, DOOR, UP, DOWN]
func at(c: Vector2i) -> int: return g[c.y * W + c.x] if c.x >= 0 and c.y >= 0 and c.x < W and c.y < W else WALL

var big := false        # 이야기 모드의 넓은 층
func build(sd: int, depth: int) -> void:
	for t in 40:
		tries = t + 1
		rng.seed = hash([sd, depth, t])
		if _attempt(depth) and check() == "": return
	tries = 99; rng.seed = hash([sd, depth, "plain"]); plain()

func _clear() -> void:
	g.resize(W * W); g.fill(WALL); rooms = []; block = {}

# ------------------------------------------------ 방 놓기 → 잇기 → 꾸미기
func _attempt(depth: int) -> bool:
	_clear()
	var nx := 3; var ny := 3; var sw := 12; var sh := 11 # 방 6~8개짜리 작은 층
	var many := 6 if depth == 1 else rng.randi_range(6, 8)
	if big: nx = 4; ny = 4 if depth > 12 else 3; many = rng.randi_range(8, 10) if depth <= 6 else (rng.randi_range(9, 11) if depth <= 18 else rng.randi_range(10, 12)) # 깊이 갈수록 방이 는다
	var cells := range(nx * ny); var cut := nx * ny - many
	for i in cut: cells.erase(cells[rng.randi() % cells.size()])
	for y in ny:
		for x in nx:
			if not y * nx + x in cells: continue
			var w := rng.randi_range(4, mini(7, sw - 5)); var h := rng.randi_range(4, mini(6, sh - 5))
			var px := x * sw + rng.randi_range(2, sw - w - 2); var py := y * sh + rng.randi_range(3, sh - h - 1)
			rooms.append({r=Rect2i(px, py, w, h), k="", deg=0, doors=[]})
	if rooms.size() < 6: return false
	for a in rooms: _fill(a.r, FLOOR)
	var ring := {}
	for a in rooms:
		var q: Rect2i = a.r.grow(1)
		for y in range(q.position.y, q.end.y):
			for x in range(q.position.x, q.end.x): ring[ix(Vector2i(x, y))] = true
	# 가장 가까운 방끼리 잇되 모두 한 덩어리가 되게(최소 연결) + 돌아가는 길 조금
	var done := [0]; var edges := []
	while done.size() < rooms.size():
		var best := [1 << 30, -1, -1]
		for a in done:
			for b in rooms.size():
				if b in done: continue
				var d := _gap(a, b) + rng.randi_range(0, 4)
				if d < best[0]: best = [d, a, b]
		done.append(best[2]); edges.append([best[1], best[2]])
	for a in rooms.size():
		for b in range(a + 1, rooms.size()):
			if not [a, b] in edges and not [b, a] in edges and _gap(a, b) < 17 and rng.randf() < .22: edges.append([a, b])
	for e in edges:
		if not _link(e[0], e[1], ring): return false
	# 시작과 끝: 서로 가장 먼 방
	var s0 := rng.randi() % rooms.size()
	start = _mid(rooms[s0].r)
	var dist := reach(start, true)
	var far := s0; var fd := -1
	for i in rooms.size():
		var d: int = dist.get(ix(_mid(rooms[i].r)), -1)
		if d > fd and i != s0: fd = d; far = i
	if fd < 0: return false
	exit = _mid(rooms[far].r)
	rooms[s0].k = "start"; rooms[far].k = "exit"
	g[ix(start)] = UP; g[ix(exit)] = DOWN
	# 막다른 방은 보물방, 하나는 숨은 상점
	var ends := []
	for i in rooms.size(): if rooms[i].k == "" and rooms[i].deg == 1: ends.append(i)
	if ends.size() and rng.randf() < .55:
		var i: int = ends[rng.randi() % ends.size()]; ends.erase(i)
		rooms[i].k = "shop"; g[ix(rooms[i].doors[0])] = SECRET
	for i in ends: rooms[i].k = "treasure"
	var kinds := ["grass", "library", "store", "pillar", "camp", "plain", "shrine", "event", "event", "event", "snore", "runner", "flood", "echo", "armor"]
	for a in rooms: if a.k == "": a.k = kinds[rng.randi() % kinds.size()]
	for a in rooms: _dress(a)
	return true

func _fill(r: Rect2i, t: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x): g[y * W + x] = t
func _mid(r: Rect2i) -> Vector2i: return r.position + r.size / 2
func _gap(a: int, b: int) -> int:
	var d := (_mid(rooms[a].r) - _mid(rooms[b].r)).abs(); return d.x + d.y

func _doors(a: Dictionary) -> Array: # [문 칸, 문 바로 바깥 칸] 후보. 모서리와 다른 문 옆은 뺀다
	var o := []; var r: Rect2i = a.r
	for x in range(r.position.x + 1, r.end.x - 1):
		o.append([Vector2i(x, r.position.y - 1), Vector2i(x, r.position.y - 2)]); o.append([Vector2i(x, r.end.y), Vector2i(x, r.end.y + 1)])
	for y in range(r.position.y + 1, r.end.y - 1):
		o.append([Vector2i(r.position.x - 1, y), Vector2i(r.position.x - 2, y)]); o.append([Vector2i(r.end.x, y), Vector2i(r.end.x + 1, y)])
	return o.filter(func(d):
		if d[1].x < 1 or d[1].y < 2 or d[1].x > W - 2 or d[1].y > W - 2: return false
		for q in a.doors: if (q - d[0]).abs().x + (q - d[0]).abs().y < 3: return false
		return true)

func _link(a: int, b: int, ring: Dictionary) -> bool:
	var da := _doors(rooms[a]); var db := _doors(rooms[b])
	var best := []; var bs := 1 << 30
	for p in da:
		if ring.has(ix(p[1])): continue
		for q in db:
			if ring.has(ix(q[1])): continue
			var v: Vector2i = (p[1] - q[1]).abs(); var s := (v.x + v.y) * 2 + rng.randi_range(0, 7)
			if s < bs: bs = s; best = [p, q]
	if best.is_empty(): return false
	var path := _route(best[0][1], best[1][1], ring)
	if path.is_empty(): return false
	for i in path: g[i] = FLOOR
	for k in 2:
		var d: Vector2i = best[k][0]; g[ix(d)] = DOOR
		var rm: Dictionary = rooms[[a, b][k]]; rm.deg += 1; rm.doors.append(d)
	return true

func _route(s: Vector2i, t: Vector2i, ring: Dictionary) -> Array: # 방을 뚫지 않는 가장 싼 길, 이미 있는 복도는 싸게
	var cost := {ix(s): 0}; var from := {}; var open := {0: [ix(s)]}; var c := 0; var top := 0
	while c <= top:
		var l: Array = open.get(c, [])
		if l.is_empty(): c += 1; continue
		var a: int = l.pop_back()
		if cost[a] < c: continue
		if a == ix(t):
			var o := [a]
			while from.has(a): a = from[a]; o.append(a)
			return o
		for d: Vector2i in N4:
			var q := pos(a) + d
			if q.x < 1 or q.y < 2 or q.x > W - 2 or q.y > W - 2 or ring.has(ix(q)): continue
			var n := c + (2 if g[ix(q)] == FLOOR else 3)
			if n < cost.get(ix(q), 1 << 30):
				cost[ix(q)] = n; from[ix(q)] = a; top = maxi(top, n)
				if not open.has(n): open[n] = []
				open[n].append(ix(q))
	return []

func _dress(a: Dictionary) -> void:
	var r: Rect2i = a.r
	if a.k in ["pillar", "shrine", "event", "plain"] and rng.randf() < .4: # 모서리를 깎아 둥근 방
		for c in [r.position, Vector2i(r.end.x - 1, r.position.y), Vector2i(r.position.x, r.end.y - 1), r.end - Vector2i.ONE]: g[ix(c)] = WALL
	match a.k:
		"pillar":
			if r.size.x >= 5 and r.size.y >= 5:
				for c in [r.position + Vector2i(1, 1), Vector2i(r.end.x - 2, r.position.y + 1), Vector2i(r.position.x + 1, r.end.y - 2), r.end - Vector2i(2, 2)]: _try(c, "WALL")
		"library":
			for x in range(r.position.x, r.end.x): if rng.randf() < .8: _try(Vector2i(x, r.position.y), "bookshelf")
			_try(_mid(r), "table")
		"store":
			for n in rng.randi_range(4, 7): _try(Vector2i(rng.randi_range(r.position.x, r.end.x - 1), rng.randi_range(r.position.y, r.end.y - 1)), ["barrel", "crate", "pot"][rng.randi() % 3])
		"camp": _try(r.position, "barrel"); _try(r.position + Vector2i(1, 0), "crate")
		"plain", "exit", "treasure":
			for c in [r.position, Vector2i(r.end.x - 1, r.position.y)]: if rng.randf() < .4: _try(c, ["pot", "barrel"][rng.randi() % 2])
func _try(c: Vector2i, what: String) -> void: # 놓아도 길이 안 끊길 때만 놓는다
	if at(c) != FLOOR or c == start or c == exit: return
	for d: Vector2i in N4: if at(c + d) in [DOOR, SECRET, UP, DOWN]: return
	var n0 := reach(start, true).size()
	g[ix(c)] = WALL if what == "WALL" else BLOCK
	if reach(start, true).size() != n0 - 1: g[ix(c)] = FLOOR; return
	if what != "WALL": block[ix(c)] = what

func reach(s: Vector2i, secret := false) -> Dictionary: # 걸어서 갈 수 있는 칸 -> 걸음 수
	var o := {ix(s): 0}; var q := [ix(s)]; var h := 0
	while h < q.size():
		var a: int = q[h]; h += 1
		for d: int in [W, -W, -1, 1]:
			var t := g[a + d]
			if (walk(t) or (secret and t == SECRET)) and not o.has(a + d): o[a + d] = o[a] + 1; q.append(a + d)
	return o

var _ok := {}
func reach_ok(c: Vector2i) -> bool: # 입구에서 걸어갈 수 있는 칸인가(순간이동으로 숨은 방에 안 갇히게)
	if _ok.is_empty(): _ok = reach(start)
	return _ok.has(ix(c))
# ------------------------------------------------ 검사: "" 이면 합격
func check() -> String:
	for i in W: if g[i] != WALL or g[W + i] != WALL or g[(W - 1) * W + i] != WALL or g[i * W] != WALL or g[i * W + W - 1] != WALL: return "바깥벽이 뚫림"
	if at(start) != UP or at(exit) != DOWN: return "계단 없음"
	var a := reach(start); var b := reach(start, true)
	if not a.has(ix(exit)): return "내려가는 계단까지 길이 없음"
	if a[ix(exit)] < 12: return "계단이 너무 가까움"
	for i in W * W:
		var t := g[i]
		if (walk(t) or t == SECRET) and not b.has(i): return "갇힌 칸"
		if t == FLOOR and not a.has(i) and not _in_shop(pos(i)): return "숨은 문 뒤에 상점 아닌 곳"
		if t == DOOR or t == SECRET:
			var ns := walk(g[i - W]) and walk(g[i + W]); var ew := walk(g[i - 1]) and walk(g[i + 1])
			if ns == ew: return "문이 어긋남"
	return ""
func _in_shop(c: Vector2i) -> bool:
	for r in rooms: if r.k == "shop" and r.r.has_point(c): return true
	return false

func plain() -> void: # 마지막 안전장치: 한 줄로 늘어선 방 네 개
	_clear()
	for i in 4:
		var r := Rect2i(3 + i * 11, 18, 6, 5); rooms.append({r=r, k=["start", "plain", "event", "exit"][i], deg=1, doors=[]}); _fill(r, FLOOR)
		if i:
			for x in range(r.position.x - 5, r.position.x): g[20 * W + x] = FLOOR
			g[20 * W + r.position.x - 5] = DOOR; g[20 * W + r.position.x - 1] = DOOR
	start = _mid(rooms[0].r); exit = _mid(rooms[3].r); g[ix(start)] = UP; g[ix(exit)] = DOWN
