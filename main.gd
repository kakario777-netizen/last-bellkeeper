extends Node2D
# 화면·조작·연출. 규칙은 sim.gd 에 있다.
const Sim := preload("res://sim.gd")
const D := preload("res://data.gd")
const A := preload("res://art_index.gd")
const PX := preload("res://px_index.gd")
const T16 := 16
const PS := 2.0 / 3.0   # 새 그림 24점 = 한 칸(16)
const INK := Color("e8e0cc"); const DIM := Color("8c8494"); const GOLD := Color("e6b450"); const RED := Color("e4574a"); const GRN := Color("8fc26a"); const BLU := Color("6fa0e0")
const COL := {"w": INK, "y": GOLD, "r": RED, "g": GRN}
var f9: FontFile; var f11: FontFile
var tx := {}
var s = null
var meta := {cred=0, pas={}, start="", best=0, deep=0, runs=0}
var scr := "title"
var hits := []         # [Rect2, 이름, 값]
var press := {}        # 손가락 -> 이름
var held := -1
var known := {}       # 지금 보이는 괴물
var trav := -1       # 손가락으로 찍은 목적지
var want := []         # 연출 중에 누른 것: 끝나면 바로 실행
var lock_t := 0.0      # 창이 뜨자마자 잘못 눌리는 것 막기
var act := {}
var tl := []; var tt := 0.0; var tend := 0.0
var fxs := []; var flo := []; var logs := []
var clock := 0.0
var shake := 0.0; var flash := 0.0
var pop := ""          # info / menu
var pop_t := 0.0
var last := {}
var top_in := 0.0
var VS := Vector2(180, 390)
var view_hp := 0

func _ready() -> void:
	f9 = load("res://fonts/Galmuri9.ttf"); f11 = load("res://fonts/Galmuri11.ttf")
	for f in [f9, f11]:
		f.antialiasing = TextServer.FONT_ANTIALIASING_NONE; f.hinting = TextServer.HINTING_NONE; f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	tx["dungeon"] = load("res://art/px/dungeon.png")
	for n in ["objs"]: tx[n] = load("res://art/%s.png" % n)
	for n in PX.CHARS: tx["c_" + n] = load("res://art/px/%s.png" % n)
	for n in PX.IMG: tx["p_" + n] = load("res://art/px/%s.png" % n)
	var fi := FileAccess.open("user://meta.dat", FileAccess.READ)
	if fi: meta.merge(fi.get_var(), true)
	var sa := DisplayServer.get_display_safe_area()
	var ws := DisplayServer.window_get_size()
	if OS.has_feature("mobile") and ws.x > 0: top_in = ceilf(sa.position.y * get_viewport_rect().size.x / float(ws.x))

func save_meta() -> void:
	var f := FileAccess.open("user://meta.dat", FileAccess.WRITE); f.store_var(meta)
func save_run() -> void:
	if s == null or scr != "play": return
	if s.dead or s.won: return
	var f := FileAccess.open("user://run.dat", FileAccess.WRITE); f.store_var(s.dump())
func has_run() -> bool: return FileAccess.file_exists("user://run.dat")
func kill_run() -> void: if has_run(): DirAccess.remove_absolute("user://run.dat")
func _notification(w: int) -> void:
	if w in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT]: save_run()
	if w == NOTIFICATION_WM_GO_BACK_REQUEST and scr == "play": pop = "" if pop != "" else "menu"

func start_run() -> void:
	s = Sim.new(); s.new_run(randi() % 1000000000, meta)
	meta.start = ""; meta.runs += 1; save_meta(); _enter()
	add_log("눈을 떠 보니 던전이다. 살아서 나가자.", INK)
func load_run() -> void:
	var f := FileAccess.open("user://run.dat", FileAccess.READ)
	s = Sim.new()
	if s.restore(f.get_var()): _enter()
	else: kill_run()
func _enter() -> void:
	scr = "play"; pop = ""; held = -1; want = []; tl = []; tend = 0; fxs = []; flo = []; logs = []; sync()
	save_run()
func finish() -> void:
	var c: int = s.credit() + (20 if s.won else 0)
	last = {won=s.won, why=s.killer, turn=s.turn, deep=s.depth, lv=s.p.lv, kills=s.kills, cred=c, rec=s.turn > meta.best}
	meta.cred += c; meta.best = maxi(meta.best, s.turn); meta.deep = maxi(meta.deep, s.depth); save_meta(); kill_run()
	scr = "dead"; pop = ""; pop_t = clock; held = -1

# ------------------------------------------------ 연출 순서
func sync() -> void:
	act.clear()
	known = {}
	for m in s.mons: if s.sees(Vector2i(m.x, m.y)): known[m.id] = true
	act[0] = {k="hero", p=Vector2(s.p.x, s.p.y), dir=s.p.dir, an="idle", at=0.0, sh=0.0, fz=0}
	for m in s.mons: act[m.id] = mact(m)
	view_hp = s.p.hp
func mact(m: Dictionary) -> Dictionary: return {k=m.k, p=Vector2(m.x, m.y), hp=m.hp, mhp=m.mhp, fl=m.fl, fz=m.fz, boss=m.boss, st=m.st, an="idle", at=0.0, sh=0.0, aw=m.aw, dir=0}
func play_events() -> void:
	tl = []; tt = 0.0
	var base := 0.0; var par := 0.0
	var DUR := {"atk": .17, "hit": .17, "miss": .15, "cast": .26, "shot": .16, "fx": .06, "die": .12, "warp": .2, "alert": .1, "spawn": .15, "flash": .05}
	for e in s.ev:
		if e.t == "move": tl.append([base, e]); par = maxf(par, base + .15)
		else:
			base = maxf(base, par); tl.append([base, e]); base += DUR.get(e.t, 0.0)
		if e.t in ["alert", "spawn", "warp"] or (e.t == "hit" and e.who == 0): held = -1; trav = -1
	tend = maxf(base, par)
	s.ev.clear()
	for m in s.mons: if not act.has(m.id): var a := mact(m); a.hide = true; act[m.id] = a
func fire(e: Dictionary) -> void:
	var a: Dictionary = act.get(e.get("who", 0), {})
	match e.t:
		"say": add_log(e.s, COL[e.c])
		"move":
			if a.is_empty(): return
			a.dir = maxi(0, s.DIRS.find(Vector2i(e.x - e.fx, e.y - e.fy)))
			a.fr = Vector2(e.fx, e.fy); a.to = Vector2(e.x, e.y); a.an = "move"; a.at = clock
			if a.k == "hero": a.dir = s.DIRS.find(Vector2i(a.to - a.fr))
			elif e.x != e.fx: a.fl = e.x > e.fx
		"atk":
			if a.is_empty(): return
			a.an = "atk"; a.at = clock; a.dir = e.dir
			if a.k != "hero" and e.dir >= 2: a.fl = e.dir == 3
		"cast": act[0].an = "cast"; act[0].at = clock
		"hit":
			if e.who == 0: view_hp = e.hp; shake = maxf(shake, .22)
			elif not a.is_empty(): a.hp = e.hp
			if e.crit: shake = maxf(shake, .16)
			if not a.is_empty(): a.sh = clock
			pushf(("%d!" if e.crit else "%d") % e.v, Vector2(e.x, e.y), RED if e.who == 0 else (GOLD if e.crit else INK))
		"miss": pushf("빗나감", Vector2(e.x, e.y), DIM)
		"heal": view_hp = e.hp; pushf("+%d" % e.v, act[0].p + Vector2(.5, 0), GRN)
		"pick": pushf(e.s, act[0].p, GOLD)
		"die":
			fxs.append({k="die", x=e.x, y=e.y, t=clock})
			if e.who != 0: act.erase(e.who)
			else: act[0].gone = true
		"warp": act[0].p = Vector2(e.x, e.y); act[0].an = "idle"; fxs.append({k="level", x=e.x, y=e.y, t=clock})
		"spawn": if not a.is_empty(): a.hide = false; fxs.append({k="die", x=e.x, y=e.y, t=clock})
		"alert": if not a.is_empty(): pushf("!", a.p, RED)
		"flash": flash = .18
		"night": flash = -.5
		"shot", "fx": var c := e.duplicate(); c.erase("t"); c.t = clock; c.sh = e.t == "shot"; fxs.append(c)
func pushf(t: String, p: Vector2, c: Color) -> void: # 숫자가 겹치지 않게 위로 쌓는다
	var n := 0
	for f in flo: if f.p.distance_to(p) < .8 and clock - f.t < .45: n += 1
	flo.append({s=t, p=p - Vector2(0, n * .75), t=clock, c=c})
func add_log(t: String, c: Color) -> void:
	logs.append([t, c, clock])
	if logs.size() > 3: logs.pop_front()
func anim() -> bool: return tl.size() > 0 or tt < tend

func _process(dt: float) -> void:
	clock += dt; shake = maxf(0, shake - dt); flash = move_toward(flash, 0, dt)
	VS = get_viewport_rect().size
	if scr == "play":
		if anim():
			tt += dt
			while tl.size() and tl[0][0] <= tt: fire(tl.pop_front()[1])
			if not anim(): sync(); lock_t = clock
		if not anim():
			if s.dead or s.won:
				if clock - pop_t > .9: finish()
			elif s.pend.is_empty() and pop == "":
				pop_t = clock
				lock_t = clock
				if want.size():
					var q := want; want = []
					match q[0]:
						"dir": go(q[1])
						_: tap(q[0], q[1])
				elif held >= 0: go(held)
				elif trav >= 0: walk_to()
			else: held = -1; want = []; trav = -1
		else: pop_t = clock
		for a in act.values():
			if a.an == "move":
				var k := minf(1, (clock - a.at) / .15)
				a.p = a.fr.lerp(a.to, k)
				if k >= 1: a.an = "idle"
			elif a.an == "atk" and clock - a.at > .32: a.an = "idle"
			elif a.an == "cast" and clock - a.at > .32: a.an = "idle"
	fxs = fxs.filter(func(f): return clock - f.t < .55)
	flo = flo.filter(func(f): return clock - f.t < .8)
	queue_redraw()

func go(d: int) -> void:
	if anim() or s.busy() or pop != "": return
	if d == 4: did(s.wait()); return
	var c: Vector2i = s.pv() + s.DIRS[d]
	did(s.move(d)); act[0].dir = d
	# 보이는 함정 앞에서는 저절로 멈춘다
	var o: Dictionary = s.objs.get(s.ix(c.x + s.DIRS[d].x, c.y + s.DIRS[d].y), {})
	if o.get("k", "") == "trap" and o.seen and not o.get("done", false): held = -1
	if o.get("k", "") in ["event", "shrine"]: held = -1
func walk_to() -> void: # 가 본 길로만 찾아가고, 새 괴물이 보이면 멈춘다
	var st: int = s.ix(s.p.x, s.p.y)
	if trav == st: trav = -1; return
	var from := {trav: -1}; var q := [trav]; var h := 0
	while h < q.size() and not from.has(st):
		var a: int = q[h]; h += 1
		for d: int in [s.W, -s.W, -1, 1]:
			if s.seen[a + d] and s.Du.walk(s.grid[a + d]) and not from.has(a + d):
				var o: Dictionary = s.objs.get(a + d, {})
				if o.get("k", "") == "trap" and o.seen and a + d != st: continue
				from[a + d] = a; q.append(a + d)
	if not from.has(st) or from[st] < 0: trav = -1; return
	var k: int = s.DIRS.find(s.pos(from[st]) - s.pv())
	if not s.mon_at(s.pv() + s.DIRS[k]).is_empty(): trav = -1; return
	var t := trav; var old := known.duplicate()
	go(k)
	for m in s.mons: if s.sees(Vector2i(m.x, m.y)) and not old.has(m.id): t = -1
	trav = t if trav >= 0 else -1
func did(ok: bool) -> void:
	play_events()
	if ok and s.turn % 5 == 0: save_run()

# ------------------------------------------------ 손가락
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			for i in range(hits.size() - 1, -1, -1):
				if hits[i][0].has_point(e.position): press[e.index] = hits[i][1]; tap(hits[i][1], hits[i][2]); return
			if scr == "play" and pop == "" and s.pend.is_empty():
				if e.position.y > top_in + 44 and e.position.y < VS.y - 98:
					var c: Vector2i = Vector2i(((e.position - center() + Vector2(8, 8)) / T16).floor()) + s.pv(); var v: Vector2i = c - s.pv()
					trav = -1
					if c.x < 1 or c.y < 1 or c.x > s.W - 2 or c.y > s.W - 2: return
					if v == Vector2i.ZERO: want = ["dir", 4]
					elif absi(v.x) + absi(v.y) == 1: want = ["dir", s.DIRS.find(v)]
					elif s.seen[s.ix(c.x, c.y)] and s.Du.walk(s.grid[s.ix(c.x, c.y)]): trav = s.ix(c.x, c.y)
		else:
			if press.get(e.index, "") == "dir": held = -1
			press.erase(e.index)
	elif e is InputEventKey and not e.echo:
		var k: int = {KEY_DOWN: 0, KEY_UP: 1, KEY_LEFT: 2, KEY_RIGHT: 3, KEY_SPACE: 4}.get(e.keycode, -1)
		if k >= 0:
			held = k if e.pressed else -1
			if e.pressed: want = ["dir", k]
func tap(n: String, v) -> void:
	match n:
		"dir": held = v; trav = -1; want = ["dir", v]
		"new": start_run()
		"cont": load_run()
		"altar": scr = "altar"
		"help": scr = "help"
		"title": save_run(); scr = "title"; pop = ""
		"pop": pop = v; held = -1
		"skill", "pot", "scr":
			if anim(): want = [n, v]; return
			did(s.skill(v) if n == "skill" else (s.potion() if n == "pot" else s.scroll(v)))
		"giveup": s.dead = true; s.killer = "스스로 등불을 껐다"; finish()
		"pick":
			if anim() or clock - lock_t < .3: return
			s.choose(v)
			if s.ev.any(func(e): return e.t == "floor"):
				for e in s.ev: if e.t == "say": add_log(e.s, COL[e.c])
				s.ev.clear(); sync(); flash = -.7; fxs = []; flo = []; trav = -1
			else: play_events()
			save_run()
		"pas":
			var c: Array = D.PASSIVE[v].c; var l := int(meta.pas.get(v, 0))
			if l < c.size() and meta.cred >= c[l]: meta.cred -= c[l]; meta.pas[v] = l + 1; save_meta()
		"sitem":
			if meta.start == "" and meta.cred >= D.START[v].c: meta.cred -= D.START[v].c; meta.start = v; save_meta()

# ------------------------------------------------ 그리기 도구
func tw(t: String, big := false) -> float: return (f11 if big else f9).get_string_size(t, 0, -1, 12 if big else 10).x
func txt(x: float, y: float, t: String, c := INK, al := 0, big := false, mul := 1) -> void:
	var f := f11 if big else f9; var sz := (12 if big else 10) * mul
	var w := f.get_string_size(t, 0, -1, sz).x
	var p := Vector2(roundf(x - w * al / 2.0), roundf(y + (9 if not big else 11) * mul))
	draw_string(f, p + Vector2(0, mul), t, 0, -1, sz, Color(0, 0, 0, c.a))
	draw_string(f, p + Vector2(mul, 0), t, 0, -1, sz, Color(0, 0, 0, c.a))
	draw_string(f, p, t, 0, -1, sz, c)
func cut(t: String, w: float) -> Array:
	var o := []; var l := ""
	for word in t.split(" "):
		var n: String = word if l == "" else l + " " + word
		if tw(n) > w and l != "": o.append(l); l = word
		else: l = n
	o.append(l); return o
func box(r: Rect2, bg := Color("15121c"), ed := Color("6b5a3c")) -> void:
	r = Rect2(r.position.round(), r.size.round())
	draw_rect(r, Color("050409")); draw_rect(r.grow(-1), ed); draw_rect(r.grow(-2), bg)
	draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, 1)), bg.lightened(.1))
	for c in [Vector2(1, 1), Vector2(r.size.x - 3, 1), Vector2(1, r.size.y - 3), r.size - Vector2(3, 3)]: draw_rect(Rect2(r.position + c, Vector2(2, 2)), ed.lightened(.35))
func btn(r: Rect2, n: String, v = null, on := true) -> void:
	box(r, Color("2b2333") if on else Color("17141d"), Color("9a7b45") if on else Color("3c3642"))
	if on: hits.append([r, n, v])
func tbtn(r: Rect2, t: String, n: String, v = null, on := true) -> void:
	btn(r, n, v, on); txt(r.get_center().x, r.position.y + (r.size.y - 11) / 2 , t, INK if on else DIM, 1)
func obj(n: String, p: Vector2, mod := Color.WHITE) -> void:
	if pimg("o_" + n, p + Vector2(8, 8), PS, mod, false): return
	if not A.OBJ.has(n): return
	var i: int = A.OBJ[n]; draw_texture_rect_region(tx.objs, Rect2(p.round(), Vector2(16, 16)), Rect2(i % 10 * 16, i / 10 * 16, 16, 16), mod)
func pimg(n: String, p: Vector2, sc := PS, mod := Color.WHITE, foot := true) -> bool: # 새 그림이 있으면 그린다. foot: p 가 발밑 가운데
	if not PX.IMG.has(n): return false
	var z := Vector2(PX.IMG[n][0], PX.IMG[n][1]) * sc
	draw_texture_rect(tx["p_" + n], Rect2((p - Vector2(z.x / 2, z.y if foot else z.y / 2)).round(), z), false, mod); return true
func wobj(n: String, p: Vector2, mod := Color.WHITE) -> void: # 길 위의 물건
	if not pimg("o_" + n, p + Vector2(8, 15), PS, mod): obj(n, p, mod)
func bar(r: Rect2, k: float, c: Color) -> void:
	draw_rect(r, Color("050409")); draw_rect(r.grow(-1), Color("241e2a"))
	var w := roundf((r.size.x - 2) * clampf(k, 0, 1))
	draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(w, r.size.y - 2)), c); draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(w, 1)), c.lightened(.3))
func center() -> Vector2: return Vector2(floorf(VS.x / 2), floorf((top_in + 44 + VS.y - 98) / 2))

func _draw() -> void:
	hits = []
	match scr:
		"title": d_title()
		"play": d_world(); d_hud(); d_pop()
		"dead": d_dead()
		"altar": d_altar()
		"help": d_help()

# ------------------------------------------------ 길과 괴물
func d_world() -> void:
	var cen := center()
	var h: Vector2 = act[0].p
	var off := cen - Vector2(8, 8) - (h * T16).round()
	if shake > 0: off += Vector2(roundf(sin(clock * 70) * 2), roundf(cos(clock * 57) * 1.5))
	draw_rect(Rect2(Vector2.ZERO, VS), TOP)
	var nx := int(VS.x / 32) + 2; var ny := int(VS.y / 32) + 2
	var hx := roundi(h.x); var hy := roundi(h.y)
	for y in range(maxi(0, hy - ny), mini(s.W, hy + ny)):
		for x in range(maxi(0, hx - nx), mini(s.W, hx + nx)):
			if s.seen[s.ix(x, y)]: d_cell(x, y, off + Vector2(x, y) * T16)
	for y in range(maxi(0, hy - ny), mini(s.W, hy + ny)):
		for x in range(maxi(0, hx - nx), mini(s.W, hx + nx)):
			var i: int = s.ix(x, y)
			if not s.seen[i]: continue
			var p := off + Vector2(x, y) * T16
			if s.du.block.has(i): wobj(s.du.block[i], p)
			var o: Dictionary = s.objs.get(i, {})
			if not o.is_empty(): d_obj(o, p)
	for y in range(maxi(0, hy - ny), mini(s.W, hy + ny)): # 지금 안 보이는 곳은 어둡게
		for x in range(maxi(0, hx - nx), mini(s.W, hx + nx)):
			if s.seen[s.ix(x, y)] and not s.vis.has(s.ix(x, y)): draw_rect(Rect2(off + Vector2(x, y) * T16, Vector2(16, 16)), Color(.055, .047, .082, .6))
	var L := act.values().filter(func(a): return not a.get("hide", false) and not a.get("gone", false) and (a.k == "hero" or s.sees(Vector2i(a.p.round()))))
	L.sort_custom(func(a, b): return a.p.y < b.p.y)
	for a in L: d_act(a, off)
	for f in fxs: d_fx(f, off)
	for a in L:
		if a.k != "hero" and a.st == "sleep" and fmod(clock + a.p.x * .3, 1.6) < 1.1: txt(off.x + a.p.x * T16 + 14, off.y + a.p.y * T16 - 11 - roundf(fmod(clock + a.p.x * .3, 1.6) * 4), "z", DIM)
		if a.k == "hero" or a.hp >= a.mhp: continue
		var bp: Vector2 = off + a.p * T16 + Vector2(0, -9)
		bar(Rect2(bp.round(), Vector2(16, 4)), float(a.hp) / a.mhp, RED)
	for f in flo:
		var k: float = (clock - f.t) / .8
		txt(off.x + f.p.x * T16 + 8, off.y + f.p.y * T16 - 14 - k * 12, f.s, Color(f.c, 1.0 if k < .7 else (1 - k) / .3), 1, f.s.length() < 5)
	if flash > 0: draw_rect(Rect2(Vector2.ZERO, VS), Color(1, 1, .9, flash * 3))
	elif flash < 0: draw_rect(Rect2(Vector2.ZERO, VS), Color(.25, 0, .1, -flash * .8))
	if view_hp < s.p.mhp * .3:
		var a := .25 + .15 * sin(clock * 5)
		for i in 4: draw_rect(Rect2(Vector2(i * 2, i * 2), VS - Vector2(i * 4, i * 4)), Color(.8, .05, .05, a * (1 - i * .25)), false, 2)
const TOP := Color("0e0c15")
func d_cell(x: int, y: int, p: Vector2) -> void:
	var i: int = s.ix(x, y); var g: PackedByteArray = s.grid; var W: int = s.W; var t: int = g[i]
	var rnd: int = absi((x * 73856093) ^ (y * 19349663) ^ (s.depth * 83492791)) >> 4 & 1023
	if t == 0 or t == 3:
		if y < W - 1 and not g[i + W] in [0, 3]: # 아래가 트인 벽은 앞면이 보인다
			var k := rnd % 2
			if t == 3: k = 3
			elif rnd % 100 < 7: k = 4 + rnd % 2
			elif rnd % 100 < 16 and g[i + W] == 1: k = 6
			elif rnd % 100 < 19: k = 12
			elif rnd % 100 < 22: k = 14
			tile(k, 1, p)
		else:
			draw_rect(Rect2(p, Vector2(16, 16)), TOP)
			for e in [[-1, Rect2(0, 0, 2, 16)], [1, Rect2(14, 0, 2, 16)], [-W, Rect2(0, 0, 16, 2)], [W, Rect2(0, 13, 16, 3)]]:
				var j: int = i + e[0]
				if j < 0 or j >= W * W or not s.seen[j]: continue
				var front: bool = e[0] == W and g[j] in [0, 3] and j + W < W * W and not g[j + W] in [0, 3]
				if not g[j] in [0, 3] or front: draw_rect(Rect2(p + e[1].position, e[1].size), Color("6f6786"))
			if t == 3: obj("crack", p)
		return
	var fk := rnd % 2
	if t == 5: fk = 15
	elif t == 6: fk = 12
	elif rnd % 100 < 4: fk = 2 + rnd % 2
	elif rnd % 100 < 8: fk = 4 + rnd % 2
	elif rnd % 100 < 12: fk = 6 + rnd % 2
	elif rnd % 100 < 13: fk = 10
	tile(fk, 0, p)
	if t == 2:
		var shut: bool = s.opaque(Vector2i(x, y))
		if g[i - 1] in [0, 3] and g[i + 1] in [0, 3]: tile(8 if shut else 11, 1, p)
		else: draw_texture_rect(tx["p_o_door_side" if shut else "p_o_door_side_open"], Rect2(p, Vector2(16, 16)), false)
	elif g[i - W] in [0, 3]: draw_rect(Rect2(p, Vector2(16, 2)), Color(0, 0, 0, .28)) # 벽 그림자
func tile(k: int, row: int, p: Vector2) -> void: draw_texture_rect_region(tx.dungeon, Rect2(p, Vector2(16, 16)), Rect2(k * 24, row * 24, 24, 24))
func d_obj(o: Dictionary, p: Vector2) -> void:
	match o.k:
		"trap":
			if not o.seen: return
			if o.s == "spike":
				wobj("spike1" if s.spike_up(o) else "spike0", p)
				if s.spike_up(o, s.turn + 1) and fmod(clock, .5) < .3: draw_rect(Rect2(p + Vector2(1, 1), Vector2(14, 14)), Color(RED, .8), false, 1)
			else: wobj("trap_on" if o.get("done", false) else "trap", p)
		"chest": wobj("chest_open" if o.get("open", false) else "chest", p)
		"shrine": wobj("shrine_off" if o.get("done", false) else "shrine", p)
		"event": wobj(o.s if o.s != "fire" else "fire%d" % (int(clock * 5) % 2), p)
		"coin", "potion": wobj(o.k, p + Vector2(0, roundf(sin(clock * 4))))
		_: wobj(o.k, p)
func d_act(a: Dictionary, off: Vector2) -> void:
	var p: Vector2 = off + a.p * T16
	var el: float = clock - a.at
	if a.an == "move": p.y -= roundf(sin(minf(1, el / .15) * PI) * 2)
	if a.an == "atk":
		var k := sin(clampf(el / .3, 0, 1) * PI); p += Vector2(s.DIRS[a.dir]) * roundf(k * 7)
	var mod := Color.WHITE
	if a.fz > 0: mod = Color(.6, .85, 1.5)
	var st: float = clock - a.sh
	if a.sh > 0 and st < .25: # 맞으면 움찔 + 흔들 + 번쩍
		p.x += roundf(sin(st * 80) * 2.5 * (1 - st / .25))
		if st < .09: mod = Color(5, 5, 5)
	p = p.round()
	draw_rect(Rect2(p + Vector2(3, 14), Vector2(10, 2)), Color(0, 0, 0, .4))
	if a.get("boss", false) and mod == Color.WHITE: mod = Color(1.25, .8, .8)
	d_px(a, p, el, mod)
func hero_look() -> String: # 갑옷·무기에 맞는 모습, 아직 없으면 가까운 것
	var ar := 1 if s.p.arm > 0 else 0; var we := 1 if s.p.wep > 0 else 0
	for n in ["hero_a%dw%d" % [ar, we], "hero_a0w%d" % we, "hero_a0w0"]: if PX.CHARS.has(n): return n
	return ""
func d_px(a: Dictionary, p: Vector2, el: float, mod: Color) -> bool:
	var n: String = hero_look() if a.k == "hero" else "m_" + str(a.k)
	if not PX.CHARS.has(n): return false
	var c: Dictionary = PX.CHARS[n]; var an: String = {"move": "walk", "idle": "idle", "atk": "atk", "cast": "cast"}[a.an]
	if not c.a.has(an): an = "idle"
	var k: int = c.a[an][1]; var f := 0
	match an:
		"idle": f = [0, 1, 2, 1][int(clock * 3.2 + a.p.x) % 4] % k if a.fz <= 0 else 0
		"walk": f = int(clock / .09) % k
		"atk": f = mini(k - 1, int(el / .08))
		"cast": f = mini(k - 1, int(el / .1))
	var d: int = a.dir
	if a.k != "hero" and a.an == "idle": d = 0   # 몬스터는 서 있을 때 앞을 본다
	var sr := Rect2((c.a[an][0] + f) * c.w, mini(d, 2) * c.h, c.w, c.h)
	if d == 3: sr.size.x = -sr.size.x
	var cx: float = c.cx if d != 3 else c.w - c.cx
	draw_texture_rect_region(tx["c_" + n], Rect2(p + Vector2(8 - cx * PS, 15 - c.foot * PS), Vector2(c.w, c.h) * PS), sr, mod)
	return true
func px(p: Vector2, n: int, c: Color) -> void: draw_rect(Rect2(p.round(), Vector2(n, n)), c)
func d_fx(f: Dictionary, off: Vector2) -> void:
	var k: float = (clock - f.t) / .5
	var p: Vector2 = off + Vector2(f.x, f.y) * T16 + Vector2(8, 8)
	if f.get("sh", false):
		var q: Vector2 = off + Vector2(f.fx, f.fy) * T16 + Vector2(8, 6)
		var kk := minf(1, (clock - f.t) / .16); var c := q.lerp(p, kk)
		var c1 := Color("ff8a2c") if f.k == "fire" else Color("a04ad0"); var c2 := Color("ffe9a0") if f.k == "fire" else Color("e0a8ff")
		if kk < 1:
			for i in 4: px(c + (q - p).normalized() * i * 4 + Vector2(-3 + i % 2, -3 + i % 3), 6 - i, Color(c1, 1 - i * .2))
			px(c - Vector2(2, 2), 4, c2)
		elif k < 1:
			for i in 12: px(p + Vector2.from_angle(i * .52) * k * 14, 3 if k < .5 else 2, c1 if i % 2 else c2)
		return
	if k > 1: return
	match f.k:
		"frost":
			for i in 28: px(p + Vector2.from_angle(i * .2244) * (6 + k * 34), 3 if i % 2 else 2, Color("bfeaff") if i % 3 else Color("5fa8e0"))
		"bolt":
			var x := p.x
			for i in 26:
				var yy := p.y + 4 - i * 5; x += [-2, 0, 2, 1, -1][(i + int(clock * 30)) % 5]
				if k < .6: draw_rect(Rect2(roundf(x), yy, 3, 5), Color("fff6b0")); draw_rect(Rect2(roundf(x) + 1, yy, 1, 5), Color.WHITE)
		"rock":
			for i in 8: px(p + Vector2((i - 3.5) * 3 * (.5 + k), -10 + k * 20 - absf(i - 3.5) * 2 * (1 - k)), 3 if i % 2 else 2, Color("8a8072") if i % 3 else Color("5a5248"))
		"die":
			for i in 16: px(p + Vector2.from_angle(i * 2.4) * (3 + i % 4) * (.6 + k * 2) + Vector2(0, -k * 8), 3 if k < .4 else 2, Color("d8cfe8", 1 - k) if i % 3 else Color("8a3040", 1 - k))
		_:
			for i in 14: px(p + Vector2((i * 7 % 17) - 8, 8 - fmod(k * 26 + i * 5, 26)), 2, Color("ffe08a", 1 - k * .7))

# ------------------------------------------------ 위아래 정보
func d_hud() -> void:
	var p: Dictionary = s.p; var w := VS.x
	box(Rect2(0, top_in, w, 44)); if top_in > 0: draw_rect(Rect2(0, 0, w, top_in), Color("050409"))
	var y := top_in + 5
	txt(6, y, "Lv.%d" % p.lv, GOLD)
	txt(42, y, "밤 %d" % (s.night() + 1), RED)
	txt(w / 2 + 14, y, "%d턴" % s.turn, DIM, 1)
	obj("coin", Vector2(w - 48, y - 4)); txt(w - 7, y, str(p.coin), GOLD, 2)
	bar(Rect2(5, y + 13, w - 10, 11), float(view_hp) / p.mhp, Color("b53a3a")); txt(w / 2, y + 13, "%d / %d" % [view_hp, p.mhp], INK, 1)
	bar(Rect2(5, y + 25, (w - 12) / 2, 11), float(p.mp) / p.mmp, Color("3f62b8")); txt(5 + (w - 12) / 4, y + 25, "%d / %d" % [p.mp, p.mmp], INK, 1)
	bar(Rect2(7 + (w - 12) / 2, y + 25, (w - 12) / 2, 11), float(p.xp) / s.need(), Color("a8842c")); txt(7 + (w - 12) * .75, y + 25, "경험 %d%%" % (100 * p.xp / s.need()), INK, 1)
	var x := 4.0
	for k in p.buff:
		box(Rect2(x, top_in + 46, 20, 29), Color("1c2620") if D.BUFF[k].good else Color("2c161c"), Color("4c7a4c") if D.BUFF[k].good else Color("8a3a40"))
		obj(D.BUFF[k].i, Vector2(x + 2, top_in + 47)); txt(x + 10, top_in + 62, str(p.buff[k]), INK, 1); x += 21
	txt(w - 5, top_in + 47, "지하 %d층" % s.depth, Color(INK, .85), 2)
	# 기록 글
	var ly := VS.y - 98
	for i in logs.size():
		var g: Array = logs[-1 - i]; var al: float = clampf(5 - (clock - g[2]), 0, 1)
		if al <= 0: continue
		var ls := cut(g[0], w - 12); ly -= ls.size() * 12
		for j in ls.size(): txt(6, ly + j * 12, ls[j], Color(g[1], al * (1.0 if i == 0 else .6)))
	# 아래 조작판
	var by := VS.y - 96
	box(Rect2(0, by, w, 96), Color("110e17"))
	var B := 29.0; var o := Vector2(4, by + 4)
	for d in [[1, 1, 0], [2, 0, 1], [3, 2, 1], [0, 1, 2]]:
		var r := Rect2(o + Vector2(d[1], d[2]) * (B + .5), Vector2(B, B)); btn(r, "dir", d[0])
		var c := r.get_center().round(); var v := Vector2(s.DIRS[d[0]]); var q := Vector2(v.y, v.x)
		for i in 5: draw_rect(Rect2(c + v * (4 - i) - q.abs() * i - Vector2(1, 1), Vector2(2, 2) + q.abs() * i * 2), GOLD if held != d[0] else INK)
	var rw := Rect2(o + Vector2(1, 1) * (B + .5), Vector2(B, B)); btn(rw, "dir", 4); txt(rw.get_center().x, rw.position.y + 9, "대기", DIM, 1)
	var S := 26.0; var ox := w - S * 3 - 5
	var i2 := 0
	for k in D.SKILL:
		var r := Rect2(ox + i2 * (S + .5), by + 4, S, S); var has: bool = p.skill.has(k); var sk: Dictionary = D.SKILL[k]
		var ok: bool = has and p.mp >= sk.mp and (sk.cd == 0 or p.cd <= 0)
		btn(r, "skill", k, has)
		if has:
			obj(sk.i, r.position + Vector2(5, 3), Color.WHITE if ok else Color(.4, .4, .45))
			if sk.cd and p.cd > 0: txt(r.get_center().x, r.position.y + 8, str(p.cd), INK, 1)
			elif sk.mp: txt(r.end.x - 4, r.end.y - 12, str(sk.mp), BLU, 2)
		else: draw_rect(Rect2(r.get_center() - Vector2(2, 2), Vector2(4, 4)), Color("3c3642"))
		i2 += 1
	var rp := Rect2(ox, by + 4 + S + 3, S, S); btn(rp, "pot", null, p.pot > 0)
	obj("potion", rp.position + Vector2(5, 3), Color.WHITE if p.pot > 0 else Color(.35, .35, .4)); txt(rp.end.x - 4, rp.end.y - 12, str(p.pot), INK, 2)
	for i in 2:
		var r := Rect2(ox + (i + 1) * (S + .5), by + 4 + S + 3, S, S); var has: bool = i < p.scr.size()
		btn(r, "scr", i, has)
		if has: obj(D.SCROLL[p.scr[i]].i, r.position + Vector2(5, 4))
		else: obj("scroll", r.position + Vector2(5, 4), Color(.25, .25, .3))
	for k in 3: tbtn(Rect2(ox + k * (S + .5), by + 4 + S * 2 + 6, S, 26), ["지도", "상태", "메뉴"][k], "pop", ["map", "info", "menu"][k])

# ------------------------------------------------ 창
func win(h: float, title: String) -> Rect2:
	hits = []; draw_rect(Rect2(Vector2.ZERO, VS), Color(0, 0, 0, .62)); hits.append([Rect2(Vector2.ZERO, VS), "none", null])
	var r := Rect2(floorf(VS.x / 2) - 84, floorf((VS.y - h) / 2), 168, h); box(r); txt(VS.x / 2, r.position.y + 7, title, GOLD, 1, true); return r
func d_pop() -> void:
	if anim() or s.dead or s.won: return
	if not s.pend.is_empty():
		var q: Dictionary = s.pend
		match q.k:
			"level":
				var r := win(24 + 3 * 45, "레벨 %d! 하나를 고르세요" % s.p.lv)
				for i in 3:
					var k: String = q.o[i]; var b := Rect2(r.position + Vector2(6, 24 + i * 44), Vector2(156, 41)); btn(b, "pick", i)
					var u: Dictionary = D.LEVELUP.get(k, D.SKILL.get(k)); obj(u.i, b.position + Vector2(5, 12))
					var lv: int = s.p.skill.get(k, 0)
					txt(b.position.x + 25, b.position.y + (9 if tw(u.d) <= 126 else 5), u.n + ("" if D.LEVELUP.has(k) else (" (새 기술)" if lv == 0 else " %d단계" % (lv + 1))), GOLD)
					var ls := cut(u.d, 126)
					for j in ls.size(): txt(b.position.x + 25, b.position.y + (22 if ls.size() == 1 else 17) + j * 11, ls[j], INK)
			"stairs":
				var r := win(112, "내려가는 계단"); var room: int = s.mons.filter(func(m): return m.st == "hunt").size()
				txt(VS.x / 2, r.position.y + 26, "내려가면 올라올 수 없다." if room == 0 else "쫓아오는 괴물을 따돌릴 수 있다!", INK if room == 0 else RED, 1)
				tbtn(Rect2(r.position + Vector2(6, 46), Vector2(156, 28)), "지하 %d층으로 내려간다" % (s.depth + 1), "pick", 0); tbtn(Rect2(r.position + Vector2(6, 78), Vector2(156, 28)), "아직 둘러본다", "pick", 1)
			"event":
				var e: Dictionary = D.EVENT[q.s]; var ls := cut(e.t, 150)
				var r := win(50 + ls.size() * 13 + e.o.size() * 29, e.n)
				obj(q.s if q.s != "fire" else "fire%d" % (int(clock * 5) % 2), Vector2(VS.x / 2 - 8, r.position.y + 21))
				for j in ls.size(): txt(VS.x / 2, r.position.y + 41 + j * 13, ls[j], INK, 1)
				for i in e.o.size(): tbtn(Rect2(r.position + Vector2(6, 45 + ls.size() * 13 + i * 29), Vector2(156, 26)), e.o[i][0], "pick", i, s.can(i))
			"shop":
				var r := win(66 + q.items.size() * 29 + 30, "비밀 상점")
				obj("shop", Vector2(r.position.x + 8, r.position.y + 20)); txt(r.position.x + 28, r.position.y + 24, "'나가면 두 번 다시"); txt(r.position.x + 28, r.position.y + 36, "못 만날 걸세.'")
				obj("coin", Vector2(r.end.x - 46, r.position.y + 45)); txt(r.end.x - 8, r.position.y + 48, str(s.p.coin), GOLD, 2)
				for i in q.items.size():
					var it: Array = q.items[i]; var sold: bool = it.size() > 4
					var b := Rect2(r.position + Vector2(6, 62 + i * 29), Vector2(156, 26)); btn(b, "pick", i, not sold and s.p.coin >= it[3])
					obj(it[2], b.position + Vector2(4, 4)); txt(b.position.x + 23, b.position.y + 8, it[1], DIM if sold else INK); txt(b.end.x - 6, b.position.y + 8, "판매됨" if sold else str(it[3]), DIM if sold else GOLD, 2)
				tbtn(Rect2(r.position + Vector2(6, r.size.y - 31), Vector2(156, 25)), "떠난다", "pick", -1)
	elif pop == "map":
		var r := win(204, "지하 %d층 지도" % s.depth); var o := r.position + Vector2(12, 24)
		draw_rect(Rect2(o - Vector2(1, 1), Vector2(146, 146)), Color("08070c"))
		for i in s.W * s.W:
			if not s.seen[i]: continue
			var t: int = s.grid[i]; var c := Color("7a84a0")
			if t == 0 or t == 3: c = Color("3b3550")
			elif t == 2: c = Color("c08048")
			elif t == 5: c = BLU
			elif t == 6: c = GOLD
			var q: Dictionary = s.objs.get(i, {})
			if q.get("k", "") in ["chest", "event", "shop", "shrine", "potion", "scroll"] and not q.get("open", false) and not q.get("done", false): c = GRN
			draw_rect(Rect2(o + Vector2(i % s.W, i / s.W) * 3, Vector2(3, 3)), c)
		for m in s.mons: if s.sees(Vector2i(m.x, m.y)): draw_rect(Rect2(o + Vector2(m.x, m.y) * 3, Vector2(3, 3)), RED)
		if fmod(clock, .6) < .4: draw_rect(Rect2(o + Vector2(s.p.x, s.p.y) * 3 - Vector2(1, 1), Vector2(5, 5)), INK)
		tbtn(Rect2(r.position + Vector2(6, 174), Vector2(156, 25)), "닫기", "pop", "")
	elif pop == "menu":
		var r := win(140, "잠시 멈춤")
		txt(VS.x / 2, r.position.y + 23, "지금 끝나면 크레딧 %d" % s.credit(), DIM, 1)
		tbtn(Rect2(r.position + Vector2(6, 40), Vector2(156, 28)), "계속하기", "pop", "")
		tbtn(Rect2(r.position + Vector2(6, 72), Vector2(156, 28)), "저장하고 첫 화면으로", "title")
		tbtn(Rect2(r.position + Vector2(6, 104), Vector2(156, 28)), "이번 판 포기하기", "giveup")
	elif pop == "info":
		var rows := [["공격", "%d" % roundi(s.atk())], ["방어", str(s.dfn())], ["무기", D.WEP[s.p.wep][0]], ["갑옷", D.ARM[s.p.arm][0]], ["지금 있는 곳", "지하 %d층" % s.depth], ["쓰러뜨린 적", str(s.kills)]]
		var n := 0
		for k in s.p.skill: n += 1
		var r := win(26 + rows.size() * 14 + n * 38 + s.p.scr.size() * 26 + 34, "내 상태")
		var y := r.position.y + 24
		for a in rows: txt(r.position.x + 10, y, a[0], DIM); txt(r.end.x - 10, y, a[1], INK, 2); y += 14
		y += 3
		for k in s.p.skill:
			obj(D.SKILL[k].i, Vector2(r.position.x + 7, y + 6)); txt(r.position.x + 27, y, "%s %d단계" % [D.SKILL[k].n, s.p.skill[k]], GOLD)
			var ls := cut(D.SKILL[k].d, 132)
			for j in ls.size(): txt(r.position.x + 27, y + 12 + j * 11, ls[j])
			y += 38
		for k in s.p.scr: obj(D.SCROLL[k].i, Vector2(r.position.x + 7, y + 3)); txt(r.position.x + 27, y, D.SCROLL[k].n, GOLD); txt(r.position.x + 27, y + 12, D.SCROLL[k].d); y += 26
		tbtn(Rect2(r.position + Vector2(6, r.size.y - 30), Vector2(156, 24)), "닫기", "pop", "")

# ------------------------------------------------ 첫 화면·죽음·제단
func backdrop() -> void:
	draw_rect(Rect2(Vector2.ZERO, VS), Color("0a0912"))
	for i in 60: px(Vector2((i * 97) % int(VS.x), (i * 61) % int(VS.y * .55)), 1, Color(1, 1, 1, .2 + .25 * sin(clock * 1.5 + i)))
	var gy := floorf(VS.y * .5)
	draw_rect(Rect2(0, gy + 32, VS.x, VS.y), Color("08070d"))
	for x in int(VS.x / 16) + 1:
		tile(6 if x % 4 == 1 else x * 7 % 2, 1, Vector2(x * 16, gy - 16)); tile(x * 5 % 2, 0, Vector2(x * 16, gy)); tile(x * 3 % 2, 0, Vector2(x * 16, gy + 16))
	wobj("chest", Vector2(floorf(VS.x * .8), gy + 8)); wobj("fire%d" % (int(clock * 5) % 2), Vector2(floorf(VS.x * .28), gy + 8))
	if s == null: s = Sim.new(); s.p = {arm=0, wep=0}
	for q in [["hero", .5, 0], ["bat", .12, -12], ["slime", .66, 4]]:
		var a := {k=q[0], p=Vector2.ZERO, dir=0, an="idle", at=0.0, sh=0.0, fz=0}
		d_px(a, Vector2(floorf(VS.x * q[1]) - 8, gy + 8 + q[2]), 0, Color.WHITE)
func d_title() -> void:
	backdrop()
	var c := floorf(VS.x / 2)
	txt(c, top_in + 92, "마지막 종지기", GOLD, 1, true, 2)
	txt(c, top_in + 122, "오늘도 한 층만 더 버티자", DIM, 1)
	var y := floorf(VS.y * .5) + 42; var L := []
	if has_run(): L.append(["이어하기", "cont"])
	L.append(["새로 시작", "new"]); L.append(["부활 제단  (크레딧 %d)" % meta.cred, "altar"]); L.append(["하는 법", "help"])
	for a in L: tbtn(Rect2(c - 70, y, 140, 30), a[0], a[1]); y += 34
	if meta.runs: txt(c, VS.y - 16, "최고 기록 %d턴 · 지하 %d층" % [meta.best, meta.deep], DIM, 1)
func d_dead() -> void:
	draw_rect(Rect2(Vector2.ZERO, VS), Color("100a10"))
	for i in 40: px(Vector2((i * 97) % int(VS.x), fposmod((i * 61) - clock * (4 + i % 5), VS.y)), 1 + i % 2, Color(.75, .3, .25, .15 + .1 * (i % 3)))
	var c := floorf(VS.x / 2); var y := floorf(VS.y / 2) - 150
	txt(c, y, "마지막 종이 울렸다" if last.won else "쓰러졌다", GOLD if last.won else RED, 1, true, 2 if not last.won else 1); y += 34
	if not last.won: txt(c, y, "원인: " + last.why, DIM, 1)
	y += 20; box(Rect2(c - 74, y, 148, 82))
	for a in [["버틴 시간", "%d턴" % last.turn], ["내려간 깊이", "지하 %d층" % last.deep], ["레벨", str(last.lv)], ["쓰러뜨린 적", str(last.kills)]]:
		y += 7; txt(c - 64, y, a[0], DIM); txt(c + 64, y, a[1], INK, 2); y += 11
	y += 22
	if last.rec: txt(c, y - 6, "새 기록!", GRN, 1)
	y += 10; obj("i_soul", Vector2(c - 50, y - 4)); txt(c + 6, y, "부활 크레딧 +%d" % last.cred, BLU, 1); y += 20
	tbtn(Rect2(c - 70, y, 140, 30), "부활 제단으로", "altar"); y += 34
	tbtn(Rect2(c - 70, y, 140, 30), "바로 다시 시작", "new"); y += 34
	tbtn(Rect2(c - 70, y, 140, 30), "첫 화면", "title")
func d_altar() -> void:
	draw_rect(Rect2(Vector2.ZERO, VS), Color("0c0a13"))
	var x := floorf(VS.x / 2) - 86; var y := top_in + 7
	txt(x + 86, y, "부활 제단", GOLD, 1, true); obj("i_soul", Vector2(x + 132, y - 2)); txt(x + 168, y + 1, str(meta.cred), BLU, 2); y += 18
	txt(x + 2, y, "영구 능력", DIM); y += 13
	for k in D.PASSIVE:
		var u: Dictionary = D.PASSIVE[k]; var l := int(meta.pas.get(k, 0)); var mx: bool = l >= u.c.size()
		box(Rect2(x, y, 172, 29)); obj(u.i, Vector2(x + 4, y + 5)); txt(x + 23, y + 5, u.n, INK); txt(x + 23, y + 16, u.d, DIM)
		for i in u.c.size(): draw_rect(Rect2(x + 78 + i * 6, y + 8, 4, 4), GOLD if i < l else Color("3a3344"))
		tbtn(Rect2(x + 137, y + 3, 32, 23), "끝" if mx else str(u.c[l]), "pas", k, not mx and meta.cred >= u.c[l]); y += 30
	y += 3; txt(x + 2, y, "다음 판 시작 물건 (한 개만)", DIM); y += 13
	for k in D.START:
		var u: Dictionary = D.START[k]; var own: bool = meta.start == k
		box(Rect2(x, y, 172, 23), Color("1c2620") if own else Color("15121c")); obj(u.i, Vector2(x + 4, y + 3)); txt(x + 23, y + 6, u.n)
		tbtn(Rect2(x + 125 if own else x + 137, y + 2, 44 if own else 32, 19), "준비됨" if own else str(u.c), "sitem", k, meta.start == "" and meta.cred >= u.c); y += 24
	tbtn(Rect2(x, VS.y - 32, 84, 28), "첫 화면", "title"); tbtn(Rect2(x + 88, VS.y - 32, 84, 28), "이어하기" if has_run() else "새로 시작", "cont" if has_run() else "new")
func d_help() -> void:
	draw_rect(Rect2(Vector2.ZERO, VS), Color("0c0a13"))
	var x := floorf(VS.x / 2) - 84; var y := top_in + 10
	txt(x + 84, y, "하는 법", GOLD, 1, true); y += 22
	for a in [["i_foot", "내가 한 번 움직이면 적도 한 번 움직여요. 가 본 곳을 누르면 알아서 걸어가요."], ["i_atk", "적 쪽으로 움직이면 공격해요. 마주친 다음 턴부터 한 대씩 주고받아요."], ["spike1", "가시는 3턴마다 솟아요. 붉은 테두리가 뜨면 밟지 마세요."], ["shop", "금 간 벽은 부술 수 있어요. 비밀 상점이 숨어 있어요."], ["coin", "동전은 이번 판에서만 쓸 수 있어요."], ["i_dark", "잠든 괴물(z)은 피해 가거나 먼저 때리세요. 문을 지나 도망치면 놓치기도 해요."], ["i_soul", "오래 버틸수록 죽을 때 부활 크레딧을 받아요."]]:
		var ls := cut(a[1], 146); obj(a[0], Vector2(x, y + 2))
		for j in ls.size(): txt(x + 22, y + j * 12, ls[j])
		y += maxi(24, ls.size() * 12 + 8)
	tbtn(Rect2(x + 14, VS.y - 34, 140, 28), "돌아가기", "title")
