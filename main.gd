extends Node2D
# 화면·조작·연출. 규칙은 sim.gd 에 있다.
const Sim := preload("res://sim.gd")
const D := preload("res://data.gd")
const A := preload("res://art_index.gd")
const PX := preload("res://px_index.gd")
const T16 := 16
const PS := 2.0 / 3.0   # 새 그림 24점 = 한 칸(16)
const INK := Color("e8e0cc"); const DIM := Color("8c8494"); const GOLD := Color("e6b450"); const RED := Color("e4574a"); const GRN := Color("8fc26a"); const BLU := Color("6fa0e0")
const NI := "i_note" # 수첩 그림
const COL := {"w": INK, "y": GOLD, "r": RED, "g": GRN}
var fnt := {}
var tx := {}
var s = null
const ST := preload("res://story.gd")
var meta := {note={}, pick=[], mix={}, friend=false, vow="", vows={}, trace={}, relic={}, weight=0, gift={}, cred=0, pas={}, start="", best=0, deep=0, runs=0, story={}}
const STORY0 := {friend=false, title="", ends={}, jd=0, stone={}, hint={}, boon={}, lose={}, weight=0, gift={}, cred=0, pas={}, start="", best=0, deep=0, runs=0, slain=[], met=[], deaths=0, intro=false, revived=false, clear=false, turns=0}
var md := meta          # 지금 고른 모드의 기록
var mode := "free"
var cutx                # 이야기 장면
var snd: Node           # 소리(snd.gd)
var sure := ""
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
var info_tab := 0
var hpage := 0
var npage := 0; var nback := "mode"; var nfull := -9.0; var nread := "" # 수첩
var last := {}
var li := 0.0; var ri := 0.0   # 카메라 구멍을 피할 좌우 여백
var cv: CanvasItem          # 지금 그리는 층(세상 또는 글자·단추)
var ui: Node2D; var dark: ColorRect; var fogt: ImageTexture
var fv := PackedFloat32Array(); var fs := PackedFloat32Array(); var fogk := []
var lamps := []; var L := []; var woff := Vector2.ZERO
var VS := Vector2(390, 180)
var view_hp := 0

func _ready() -> void:
	for k in FN:
		var f: FontFile = load(FN[k][0]); fnt[k] = f
		f.antialiasing = TextServer.FONT_ANTIALIASING_NONE; f.hinting = TextServer.HINTING_NONE; f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	tx["dungeon"] = load("res://art/px/dungeon.png")
	for k in ZONE.size(): tx["zone%d" % k] = load("res://art/px/zone%d.png" % k) if k and ResourceLoader.exists("res://art/px/zone%d.png" % k) else tx.dungeon
	for n in ["objs"]: tx[n] = load("res://art/%s.png" % n)
	for n in PX.CHARS: tx["c_" + n] = load("res://art/px/%s.png" % n)
	for n in PX.IMG: tx["p_" + n] = load("res://art/px/%s.png" % n)
	for n in ["map", "bag", "menu", "lock", "skull", "moon", "stair", "x", "tri", "bell"]: tx["g_" + n] = load("res://art/ui/g_%s.png" % n)
	for k in SKIN: tx[k + "_pad"] = load("res://art/ui/%s_pad.png" % k)
	var fi := FileAccess.open("user://meta.dat", FileAccess.READ)
	if fi: meta.merge(fi.get_var(), true)
	var st0 := STORY0.duplicate(true); st0.merge(meta.story, true); meta.story = st0
	cutx = load("res://cut.gd").new(self)
	snd = load("res://snd.gd").new(); add_child(snd); snd.on.sfx = not meta.get("nosfx", false); snd.on.bgm = not meta.get("nobgm", false)
	var sa := DisplayServer.get_display_safe_area(); var ws := DisplayServer.window_get_size()
	if OS.has_feature("mobile") and ws.x > 0:
		var k: float = get_viewport_rect().size.x / float(ws.x)
		li = ceilf(maxf(0, sa.position.x) * k); ri = ceilf(maxf(0, ws.x - sa.end.x) * k)
	dark = ColorRect.new(); dark.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(dark)
	var mt := ShaderMaterial.new(); mt.shader = load("res://fog.gdshader"); dark.material = mt
	fogt = ImageTexture.create_from_image(Image.create(48, 48, false, Image.FORMAT_RG8)); mt.set_shader_parameter("fog", fogt)
	fv.resize(48 * 48); fs.resize(48 * 48)
	ui = Node2D.new(); add_child(ui); ui.draw.connect(_draw_ui)

func light(dt: float) -> void: # 안개가 스르르 걷히고 덮이게
	dark.visible = scr == "play"
	if scr != "play": return
	var key := [s.seed_, s.depth]
	var snap := key != fogk
	if snap: fogk = key; fv.fill(0); fs.fill(0)
	var by := PackedByteArray(); by.resize(48 * 48 * 2); var up := 1.0 if snap else minf(1, dt * 7); var dn := minf(1, dt * 3.5)
	for i in 48 * 48:
		var a := 1.0 if s.vis.has(i) else 0.0
		fv[i] += (a - fv[i]) * (up if a > fv[i] else dn)
		if s.seen[i]: fs[i] += (1.0 - fs[i]) * up
		by[i * 2] = int(fv[i] * 255); by[i * 2 + 1] = int(fs[i] * 255)
	fogt.update(Image.create_from_data(48, 48, false, Image.FORMAT_RG8, by))
	dark.size = VS
	var m: ShaderMaterial = dark.material; var fl := sin(clock * 7.0) * .10 + sin(clock * 17.0) * .05
	m.set_shader_parameter("vs", VS); m.set_shader_parameter("off", woff); m.set_shader_parameter("t", clock)
	m.set_shader_parameter("hero", act[0].p + Vector2(.5, .4)); m.set_shader_parameter("rad", (3.2 if s.p.buff.has("dark") else (7.4 if s.p.tr == "candle" else 6.4)) + fl)
	var lp := []
	for q in lamps.slice(0, 24): lp.append(Vector4(q.x, q.y, q.z + fl * .7, .62 + fl * .5))
	m.set_shader_parameter("nl", lp.size())
	while lp.size() < 24: lp.append(Vector4.ZERO)
	m.set_shader_parameter("lamp", lp)

func save_meta() -> void:
	var f := FileAccess.open("user://meta.dat", FileAccess.WRITE); f.store_var(meta)
func set_mode(k: String) -> void: mode = k; md = meta.story if k == "story" else meta; sure = ""
func rf(k := "") -> String: return "user://run_story.dat" if (mode if k == "" else k) == "story" else "user://run.dat"
func save_run() -> void:
	if s == null or scr != "play": return
	if s.dead or s.won: return
	var f := FileAccess.open(rf(), FileAccess.WRITE); f.store_var(s.dump())
func has_run(k := "") -> bool: return FileAccess.file_exists(rf(k))
func kill_run() -> void: if has_run(): DirAccess.remove_absolute(rf())
func _notification(w: int) -> void:
	if w == NOTIFICATION_APPLICATION_PAUSED: AudioServer.set_bus_mute(0, true)
	if w == NOTIFICATION_APPLICATION_RESUMED: AudioServer.set_bus_mute(0, false)
	if w in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT]: save_run()
	if w == NOTIFICATION_WM_GO_BACK_REQUEST: back()
func back() -> void: # 폰의 뒤로 가기: 한 단계씩만 물러난다. 이야기 장면에서는 실수로 꺼지지 않게 아무 일도 없다
	if cutx == null or cutx.on() or scr == "dead": return
	if pop != "": pop = ""
	elif scr == "play": pop = "menu"
	elif scr == "title": save_meta(); get_tree().quit()
	elif scr == "vow": scr = "mode"
	elif scr == "note": scr = nback
	else: scr = "title" if scr in ["mode", "help"] else "mode"; sure = ""

func start_run(from := "") -> void:
	if mode == "story" and md.slain.size() >= 5: md.slain = []; md.met = []; md.jd = 0; md.stone = {} # 결말을 본 뒤 다시 오르기
	s = Sim.new(); var cfg := md.duplicate(); cfg.bonus = records() / 25; cfg.mode = mode; cfg.vow = meta.vow; cfg.trace = meta.trace; cfg.relic = meta.relic; cfg.note = meta.note; cfg.pick = meta.pick; cfg.from = from; s.new_run(randi() % 1000000000, cfg)
	md.start = ""; md.friend = false; md.runs += 1; save_meta(); _enter()
	add_log("눈을 떠 보니 던전이다. 살아서 나가자." if mode == "free" else "위로 올라가야 한다. 출구는 지하 1층이다.", INK)
func load_run() -> void:
	var f := FileAccess.open(rf(), FileAccess.READ)
	s = Sim.new()
	if s.restore(f.get_var()): _enter()
	else: kill_run()
func _enter() -> void:
	zlast = -1; scr = "play"; pop = ""; held = -1; want = []; tl = []; tend = 0; fxs = []; flo = []; logs = []; sync()
	save_run()
func records() -> int: # 모은 기록: 수첩 40 + 섞기 10 + 유품 20 + 짐꾼 15 + 동료의 흔적 15
	var n: int = meta.note.size() + meta.mix.size() + meta.relic.size()
	for k in meta.trace: n += meta.trace[k]
	for k in meta.story.hint: n += meta.story.hint[k]
	return n
func stoned() -> int: return ST.LAST + 1 - int(md.stone.d) if md.get("stone", {}).size() and md.slain.size() < 5 else 0 # 석상이 선 층
func pickmax() -> int: return 3 + maxi(int(meta.pas.get("note4", 0)), int(meta.story.pas.get("note4", 0)))
func which_end() -> String: # 반지가 무거우면 어두운 결말, 세 사람을 다 찾고 가벼우면 진짜 결말
	if s.p.w >= 15: return "ending_dark"
	return "ending_true" if s.p.w <= 4 and D.PORTER.keys().all(func(k): return s.trace.get(k, 0) >= 5) else "ending"
func finish() -> void:
	var en := which_end() if s.won and mode == "story" else ""
	var c: int = s.credit() + (20 if s.won else 0)
	var nl := []
	for k in s.learn: # 수첩에 적는다. 같은 까닭이 또 나오면 밑줄
		var n: int = meta.note.get(k, 0); meta.note[k] = mini(9, n + 1)
		if n < 2: nl.append([k, n + 1])
		if n == 0 and meta.pick.size() < pickmax(): meta.pick.append(k)
	for k in s.found: meta.mix[k] = true
	keep_finds()
	md.weight = int(s.p.w * .6); md.gift = s.gift.duplicate() if not s.won else {}
	var gw := "" # 나를 죽인 놈
	for k in D.MON: if s.killer.ends_with(D.MON[k].n): gw = k
	var dk: String = s.why_key(s.killer); nl.sort_custom(func(a, b): return a[0] == dk and b[0] != dk)
	last = {who=gw, depth=s.depth, gave="", w0=s.p.w, five=s.rec, notes=nl, won=s.won, why=s.killer, turn=s.turn, deep=s.floor_no(), lv=s.p.lv, kills=s.kills, cred=c, rec=s.turn > md.best}
	if s.p.friend: md.friend = true
	if mode == "free" and s.p.vow != "": var vb: Array = meta.vows.get(s.p.vow, [0, 0]); meta.vows[s.p.vow] = [maxi(vb[0], s.depth), maxi(vb[1], s.turn)]
	if en != "": # 적게 죽은 사람에게 이름을 붙여 준다
		var tb: Array = ["죽음이 낯선 사람", 60] if md.jd <= 3 else (["빨리 배우는 사람", 30] if md.jd <= 8 else ["악으로 깡으로", 10])
		if not md.ends.has(en): c += 20
		md.ends[en] = true; c += tb[1]; last.cred = c; md.title = tb[0]
	md.cred += c; md.best = maxi(md.best, s.turn); md.deep = maxi(md.deep, s.depth); keep_story()
	if mode == "story": md.turns += s.turn; md.deaths += 0 if s.won else 1; md.jd += 0 if s.won else 1; md.clear = md.clear or s.won
	save_meta(); kill_run(); pop = ""; pop_t = clock; held = -1; scr = "dead"
	if mode == "story":
		if s.won: tale(en, func(): scr = "dead")
		elif not md.revived: md.revived = true; save_meta(); tale("first_death", func(): scr = "dead")
func keep_finds() -> void: # 찾은 흔적과 돌려준 유품은 죽어도, 그만두어도 남는다
	meta.trace = s.trace.duplicate(); meta.relic = s.gave.duplicate()
	if mode == "story": md.hint = s.hint.duplicate(); md.boon = s.boon.duplicate(); md.lose = s.lose.duplicate()
func keep_story() -> void: # 쓰러뜨린 동료는 죽어도 남는다
	if mode != "story" or s == null: return
	md.slain = s.slain.duplicate(); md.met = s.met.duplicate(); md.stone = s.stone.duplicate(true); keep_finds()
func tale(n: String, cb: Callable) -> void: scr = "scene"; cutx.start(n, func(): scr = "title"; cb.call())
func story_go(from := "") -> void: # 이야기 시작: 처음이면 인트로부터
	if md.intro: start_run(from)
	else: tale("intro", func(): md.intro = true; save_meta(); start_run())

# ------------------------------------------------ 연출 순서
func sync() -> void:
	act.clear()
	known = {}
	for m in s.mons: if s.sees(Vector2i(m.x, m.y)): known[m.id] = true
	act[0] = {k="hero", p=Vector2(s.p.x, s.p.y), dir=s.p.dir, an="idle", at=0.0, sh=0.0, fz=0}
	for m in s.mons: act[m.id] = mact(m)
	view_hp = s.p.hp
func mact(m: Dictionary) -> Dictionary: return {k=m.k, p=Vector2(m.x, m.y), hp=m.hp, mhp=m.mhp, fl=m.fl, fz=m.fz, boss=m.boss, foe=m.foe, guard=m.get("guard", false) or m.get("sh", false), st=m.st, an="idle", at=0.0, sh=0.0, aw=m.aw, dir=0}
func play_events() -> void:
	tl = []; tt = 0.0
	if s.ev.any(func(e): return e.t == "floor"): # 다른 층으로 넘어갔다(계단, 구덩이)
		if mode == "story": keep_story(); save_meta() # 석상이 섰을 수 있다
		for e in s.ev: if e.t == "say": add_log(e.s, COL[e.c])
		if not s.ev.any(func(e): return e.t == "snd" and e.k == "fall"): snd.play("stairs")
		else: snd.play("fall")
		s.ev.clear(); tend = 0; sync(); flash = -.7; fxs = []; flo = []; trav = -1; held = -1; return
	var base := 0.0; var par := 0.0
	var DUR := {"atk": .17, "hit": .17, "miss": .15, "cast": .26, "shot": .16, "fx": .06, "die": .12, "warp": .2, "alert": .1, "spawn": .15, "flash": .05, "pull": .14, "hop": .12, "mheal": .1}
	for e in s.ev:
		if e.t == "move": tl.append([base, e]); par = maxf(par, base + .15)
		else:
			base = maxf(base, par); tl.append([base, e]); base += DUR.get(e.t, 0.0)
		if e.t in ["alert", "spawn", "warp"] or (e.t == "hit" and e.who == 0): held = -1; trav = -1
	tend = maxf(base, par)
	s.ev.clear()
	for m in s.mons: if not act.has(m.id): var a := mact(m); a.hide = true; act[m.id] = a
const HIDE := {"skel": "bone", "acorn": "bone", "snail": "bone", "mimic": "bone", "knight": "clink", "slime": "squish", "frog": "squish", "shroom": "squish"}
var swing := -9.0; var swing_big := false; var crits := false
func sound(e: Dictionary, a: Dictionary) -> void: # 연출마다 어울리는 소리
	var me: bool = e.get("who", 0) == 0
	match e.t:
		"snd": snd.play(e.k)
		"move": if me: snd.play("step")
		"atk":
			if me: swing = clock; swing_big = e.get("big", false); snd.play("swing")
			elif not a.is_empty() and snd.clock - snd.at.get("v_all", -9.0) > .8: snd.at["v_all"] = snd.clock; snd.voice(a.k, false, a.boss)
		"hit":
			if me: snd.play("hurt")
			elif clock - swing < .3:
				var w: int = s.p.wep; snd.play("crit" if e.crit else ("heavy" if swing_big or w in [3, 4] else ("punch" if w == 0 else "blade")))
				var body: String = HIDE.get(a.get("k", ""), "") # 단단한 적은 딱·챙, 물컹한 적은 철퍽
				if body != "" and (body == "squish" or w > 0): snd.play(body, -5.0 if e.crit or swing_big else -2.0)
			else: snd.play("soft")
		"miss": snd.play("miss")
		"heal": if e.v >= 5: snd.play("heal")
		"pick": snd.play("coin" if e.k == "coin" else "pick")
		"die":
			if me: snd.play("dead")
			elif not a.is_empty(): snd.voice(a.k, true, a.boss)
		"warp": snd.play("blink")
		"hop": snd.play("v_wisp")
		"spawn", "alert": if not a.is_empty(): snd.play("alert"); snd.voice(a.k, false, a.boss)
		"mheal": snd.play("good", -4)
		"night": snd.play("night")
		"cast": snd.play("cast")
		"shot": snd.play({"fire": "fire", "dark": "dark", "arrow": "arrow", "tongue": "tongue", "bomb": "throw"}.get(e.k, "cast"))
		"grit": snd.play("heart")
		"fx": snd.play({"boom": "boom", "bolt": "bolt", "frost": "frost", "rock": "", "ring": "", "smoke": "", "chest": "chest", "shrine": "shrine", "level": "level", "leaf": "grass"}.get(e.k, ""))
func ambience() -> void: # 지금 화면에 맞는 바닥 소리와 음악
	var b := {}; var g := ""
	if cutx.on() and cutx.full():
		var c: String = cutx.bg; b = {"rain": {"a_rain": 1.0}, "campnight": {"a_fire": 1.0, "a_wind": .4}, "cliff": {"a_wind": 1.0}, "tomb": {"a_drops": .9}, "deep": {"a_deep": .8}, "gate": {"a_wind": .8}, "void": {"a_deep": 1.0}, "tavern": {"a_fire": .5, "a_tavern": 1.0}, "store": {"a_drops": .6, "a_wind": .4}, "bridge": {"a_wind": 1.0}, "shields": {"a_fire": .3, "a_deep": .5}, "ritual": {"a_deep": .8}, "exit": {"a_wind": .9}, "smith": {"a_fire": .8}, "town": {"a_night": .8}, "market": {"a_market": 1.0}, "guild": {"a_tavern": .7}, "train": {"a_night": 1.0}, "shallow": {"a_drops": .8, "a_wind": .5}, "inn": {"a_night": .6}, "shrine": {"a_forest": .9}, "forest": {"a_forest": 1.0}, "dawn": {"a_forest": .7, "a_wind": .4}}.get(c, {})
		g = {"town": "town", "guild": "town", "market": "town", "smith": "town", "train": "town", "shallow": "town", "forest": "town", "inn": "lonely", "rain": "lonely", "shrine": "lonely", "tavern": "tavern", "campnight": "tavern", "gate": "betray", "deep": "betray", "cliff": "betray", "tomb": "ring", "void": "ring", "dawn": "ending", "store": "betray", "bridge": "betray", "shields": "betray", "ritual": "betray", "exit": "betray"}.get(c, snd.song)
	elif scr == "play":
		var dp: int = s.floor_no(); b = {"a_wind": .8, "a_drops": .7} if dp <= (8 if s.mode == "story" else 4) else {"a_deep": .8, "a_drops": .5}
		for i in s.objs: if s.objs[i].k == "event" and s.objs[i].s == "fire": var q: Vector2i = s.pos(i) - s.pv(); var d := q.length(); if d < 7: b.a_fire = 1 - d / 7.5
		g = "dungeon1" if dp <= (8 if s.mode == "story" else 4) else "dungeon2"
		if s.mons.any(func(m): return (m.foe or m.boss) and m.st == "hunt" and s.sees(Vector2i(m.x, m.y))) or (snd.song == "boss" and s.mons.any(func(m): return (m.foe or m.boss) and m.st == "hunt")): g = "boss"
		elif s.pend.get("k", "") == "shop": g = "shop"
	elif scr == "dead": g = "dead" if not last.get("won", false) else "ending"
	else: b = {"a_fire": .7, "a_wind": .5}; g = "title"
	snd.bed(b); snd.music(g)
func fire(e: Dictionary) -> void:
	var a: Dictionary = act.get(e.get("who", 0), {})
	sound(e, a)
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
		"pull": act[0].fr = Vector2(e.fx, e.fy); act[0].to = Vector2(e.x, e.y); act[0].an = "move"; act[0].at = clock; shake = maxf(shake, .16)
		"hop":
			if a.is_empty(): return
			for q in [a.p, Vector2(e.x, e.y)]: fxs.append({k="wisp", x=q.x, y=q.y, t=clock})
			a.p = Vector2(e.x, e.y); a.an = "idle"
		"mheal":
			if not a.is_empty(): a.hp = e.hp
			pushf("+%d" % e.v, Vector2(e.x, e.y), GRN); fxs.append({k="mheal", x=e.x, y=e.y, t=clock})
		"spawn": if not a.is_empty(): a.hide = false; fxs.append({k="die", x=e.x, y=e.y, t=clock})
		"alert": if not a.is_empty(): pushf("!", a.p, RED)
		"open": if not a.is_empty(): pushf("빈틈!", a.p, GOLD); snd.play("good")
		"flash": flash = .18
		"slain": keep_story(); save_meta()
		"night": flash = -.5
		"grit":
			pushf("깡!", act[0].p, GOLD); flash = -.25
			if not meta.get("gut", false): meta.gut = true; save_meta(); add_log("이를 악물자 힘이 솟는다. 깡 단추를 눌러 보자.", GOLD)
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
	VS = get_viewport_rect().size; ghost = maxf(view_hp, move_toward(ghost, view_hp, dt * maxf(10, (ghost - view_hp) * 3)))
	if scr == "scene" or cutx.on(): cutx.step(dt)
	if scr == "play":
		if s.pend.get("k", "") == "scene" and not anim() and not s.dead and not cutx.on(): cutx.start(s.pend.s, func(): s.choose(0); play_events(); save_run())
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
	light(dt); ambience(); queue_redraw(); ui.queue_redraw()

func go(d: int) -> void:
	if anim() or s.busy() or pop != "": return
	if d == 4: did(s.wait()); return
	if d == 5: # 공격 단추: 붙어 있는 적을 알아서 고른다
		d = target()
		if d < 0: held = -1; add_log("옆에 붙은 적이 없다.", DIM); return
	var c: Vector2i = s.pv() + s.DIRS[d]
	did(s.move(d)); act[0].dir = d
	# 보이는 함정 앞에서는 저절로 멈춘다
	var o: Dictionary = s.objs.get(s.ix(c.x + s.DIRS[d].x, c.y + s.DIRS[d].y), {})
	if o.get("k", "") == "trap" and o.seen and not o.get("done", false): held = -1
	if o.get("k", "") in ["event", "shrine"]: held = -1
func target() -> int: # 보고 있는 쪽 먼저, 없으면 가장 약한 적
	var b := -1; var bh := 1e9
	for k in 4:
		var q: Dictionary = s.mon_at(s.pv() + s.DIRS[k])
		if not q.is_empty() and (-1.0 if k == s.p.dir else float(q.hp)) < bh: b = k; bh = -1.0 if k == s.p.dir else float(q.hp)
	var f: Vector2i = s.pv() + s.DIRS[s.p.dir]
	return s.p.dir if b < 0 and s.grid[s.ix(f.x, f.y)] == 3 else b
func walk_to() -> void: # 가 본 길로만 찾아가고, 새 괴물이 보이면 멈춘다
	var st: int = s.ix(s.p.x, s.p.y)
	if trav == st: trav = -1; return
	var from := {trav: -1}; var q := [trav]; var h := 0
	while h < q.size() and not from.has(st):
		var a: int = q[h]; h += 1
		for d: int in [s.W, -s.W, -1, 1]:
			if s.seen[a + d] and s.Du.walk(s.grid[a + d]) and not from.has(a + d):
				var o: Dictionary = s.objs.get(a + d, {})
				if a + d != st and ((o.get("k", "") == "trap" and o.seen and not o.get("done", false)) or (o.get("k", "") == "ice" and s.p.tr != "boots") or s.danger(a + d)): continue
				from[a + d] = a; q.append(a + d)
	if not from.has(st) or from[st] < 0: trav = -1; return
	var k: int = s.DIRS.find(s.pos(from[st]) - s.pv())
	if not s.mon_at(s.pv() + s.DIRS[k]).is_empty(): trav = -1; return
	var t := trav; var old := known.duplicate(); var c0: Vector2i = s.pv()
	go(k)
	if (s.pv() - c0).length() > 1.1: t = -1 # 미끄러졌으면 멈춘다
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
				if hits[i][0].has_point(e.position / US): press[e.index] = hits[i][1]; tap(hits[i][1], hits[i][2]); return
			if scr == "play" and pop == "" and s.pend.is_empty():
				if true:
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
	if not n in ["dir", "none", "talk", "skill", "pot", "scr", "pick", "npick", "gift", "sfx", "pas", "sitem"]: snd.play("open" if n == "pop" and v != "" else ("page" if n in ["tab", "hpage"] else "tap"))
	match n:
		"sfx", "bgm":
			snd.on[n] = not snd.on[n]; meta["no" + n] = not snd.on[n]; save_meta(); snd.song = "?"; snd.play("tap")
		"dir": held = v; trav = -1; want = ["dir", v]
		"mode": set_mode(v); scr = "mode"
		"new":
			if mode == "story": story_go(str(v) if v != null else "")
			else: start_run()
		"talk": cutx.tap()
		"skip":
			if cutx.on(): cutx.end()
		"intro": tale("intro", func(): scr = "mode")
		"reset":
			if sure != "reset": sure = "reset"; return
			var keep: bool = md.clear; kill_run(); meta.story = STORY0.duplicate(true); meta.story.clear = keep; set_mode("story"); save_meta(); story_go()
		"cont": load_run()
		"altar": scr = "altar"
		"help": scr = "help"; hpage = 0
		"title": save_run(); scr = "title" if v == null else "mode"; pop = ""; sure = ""
		"pop": pop = v; held = -1
		"skill", "pot", "scr":
			if anim(): want = [n, v]; return
			if n == "skill" and v in ["smash", "steal"] and target() >= 0: s.p.dir = target(); act[0].dir = s.p.dir
			did(s.skill(v) if n == "skill" else (s.potion() if n == "pot" else s.scroll(v)))
		"giveup": s.dead = true; s.killer = "스스로 등불을 껐다"; finish()
		"pick":
			if anim() or clock - lock_t < .3: return
			var c0: int = s.p.coin; var sh: bool = s.pend.get("k", "") == "shop"
			s.choose(v)
			if sh and v != -1: snd.play("buy" if s.p.coin < c0 else "no")
			else: snd.play("tap")
			play_events(); save_run()
		"tab": info_tab = v
		"gut":
			if anim(): want = [n, v]; return
			pop = ""; did(s.gut(v)); save_run()
		"note": nback = scr; scr = "note"; npage = 0
		"gift":
			last.gave = v; md.gift = {k=v, depth=last.depth, who=last.who}; save_meta(); snd.play("page")
		"nclose": scr = nback
		"vow": scr = "vow"
		"vset": meta.vow = "" if meta.vow == v else v; save_meta()
		"npage": npage = v; nread = ""
		"nread": nread = v
		"npick":
			if v in meta.pick: meta.pick.erase(v)
			elif meta.pick.size() < pickmax(): meta.pick.append(v)
			else: snd.play("no"); nfull = clock; return
			save_meta()
		"hpage": hpage = v
		"pas":
			var c: Array = D.PASSIVE[v].c; var l := int(md.pas.get(v, 0))
			if l < c.size() and md.cred >= c[l]: md.cred -= c[l]; md.pas[v] = l + 1; save_meta(); snd.play("level")
			else: snd.play("no")
		"sitem":
			if md.start == "" and md.cred >= D.START[v].c: md.cred -= D.START[v].c; md.start = v; save_meta(); snd.play("equip")
			else: snd.play("no")

# ------------------------------------------------ 그리기 도구 (화면 글·틀은 그림과 같은 도트 크기: UV 좌표)
const FN := {7: ["res://fonts/Galmuri7.ttf", 8, 7], 9: ["res://fonts/Galmuri9.ttf", 10, 9], 11: ["res://fonts/Galmuri11.ttf", 12, 10], 12: ["res://fonts/Galmuri11-Bold.ttf", 12, 10], 14: ["res://fonts/Galmuri14.ttf", 15, 13]}
const SKIN := {
	"a": {ink=Color("e8e0cc"), dim=Color("958da0"), hi=Color("ecb95a"), good=Color("93c56e"), bad=Color("e4604f"), blu=Color("7fb0ea"), tag=Color("f6dfae"), bg=Color("0c0a11")},
	"b": {ink=Color("24150c"), dim=Color("3f2c19"), hi=Color("6b1d1a"), good=Color("2f4d1d"), bad=Color("7a1a16"), blu=Color("1f3f6b"), tag=Color("f6dfae"), bg=Color("120b08")},
	"c": {ink=Color("e4dccb"), dim=Color("857d8c"), hi=Color("e9ae56"), good=Color("8fc26a"), bad=Color("dd5c4c"), blu=Color("74a5e2"), tag=Color("e9ae56"), bg=Color("060509")},
}
var W := {}            # 창 안 글자색
var SK := "a"          # UI 벌
var US := 2.0 / 3.0    # UI 한 점이 화면 단위로 얼마인가
var UV := Vector2(585, 270); var UL := 0.0; var UR := 0.0
var ghost := 0.0       # 방금 잃은 생명력 자국
var sbx := {}
func ui_fit() -> void: # 한 점이 늘 정수 픽셀이 되면서 520x240 이 들어가는 가장 큰 크기
	var k: float = get_viewport().get_stretch_transform().get_scale().x
	var n: float = maxf(1, floorf(minf(VS.x * k / 520.0, VS.y * k / 240.0) + .01))
	US = n / k; UV = (VS / US).floor(); UL = ceilf(li / US); UR = ceilf(ri / US); W = SKIN[SK]
	ui.scale = Vector2(US, US)
func tw(t: String, k := 11) -> float: return fnt[k].get_string_size(t, 0, -1, FN[k][1]).x
func txt(x: float, y: float, t: String, c := INK, al := 0, k := 11, mul := 1) -> void: # y = 글자 윗선
	var f: FontFile = fnt[k]; var sz: int = FN[k][1] * mul; var w := f.get_string_size(t, 0, -1, sz).x
	var p := Vector2(roundf(x - w * al / 2.0), roundf(y + FN[k][2] * mul))
	if c.get_luminance() > .36:
		var sc := Color(.02, .015, .03, c.a * .9)
		cv.draw_string(f, p + Vector2(0, mul), t, 0, -1, sz, sc); cv.draw_string(f, p + Vector2(mul, 0), t, 0, -1, sz, sc); cv.draw_string(f, p + Vector2(mul, mul), t, 0, -1, sz, sc)
	cv.draw_string(f, p, t, 0, -1, sz, c)
func mid(r: Rect2, t: String, c := INK, k := 11) -> void: txt(r.get_center().x, floorf(r.get_center().y - FN[k][2] / 2.0) + 1, t, c, 1, k)
func cut(t: String, w: float, k := 11) -> Array:
	var o := []; var l := ""
	for word in t.split(" "):
		var n: String = word if l == "" else l + " " + word
		if tw(n, k) > w and l != "": o.append(l); l = word
		else: l = n
	o.append(l); return o
func bal(t: String, w: float, k := 11) -> Array: # 마지막 줄에 한 단어만 떨어지지 않게 고르게 나눈다
	var o := cut(t, w, k); var n := o.size()
	while n > 1 and w > 60:
		w -= 5; var q := cut(t, w, k)
		if q.size() > n or q.any(func(l): return tw(l, k) > w): break
		o = q
	return o
func nine(n: String, r: Rect2, a := 1.0) -> void: # 모서리는 그대로, 가운데만 이어 붙인다
	var key := SK + "_" + n
	if not sbx.has(key):
		var b := StyleBoxTexture.new(); b.texture = load("res://art/ui/%s.png" % key); b.set_texture_margin_all(12)
		b.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE; b.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE; sbx[key] = b
	var m := 12.0 if minf(r.size.x, r.size.y) >= 30 else floorf(minf(r.size.x, r.size.y) / 3)
	sbx[key].set_texture_margin_all(m); sbx[key].modulate_color = Color(1, 1, 1, a)
	sbx[key].draw(cv.get_canvas_item(), Rect2(r.position.round(), r.size.round()))
func gly(n: String, c: Vector2, col := INK, sc := 1) -> void:
	var t: Texture2D = tx["g_" + n]; var z := t.get_size() * sc; var p := (c - z / 2).round()
	cv.draw_texture_rect(t, Rect2(p + Vector2(sc, sc), z), false, Color(0, 0, 0, col.a * .8) if col.get_luminance() > .2 else Color(0, 0, 0, 0)); cv.draw_texture_rect(t, Rect2(p, z), false, col)
func ic(n: String, c: Vector2, sc := 1.0, mod := Color.WHITE) -> void: # 아이콘: 가운데 기준, 그림 한 점 = UI 한 점
	if not PX.IMG.has(n if n.begins_with("o_") else "o_" + n): return
	var z := Vector2(PX.IMG["o_" + n][0], PX.IMG["o_" + n][1]) * sc
	cv.draw_texture_rect(tx["p_o_" + n], Rect2((c - z / 2).round(), z), false, mod)
func chr(n: String, foot: Vector2, sc: float, f := 0, mod := Color.WHITE) -> void: # 창 안에 세우는 캐릭터
	var c: Dictionary = PX.CHARS[n]
	cv.draw_texture_rect_region(tx["c_" + n], Rect2((foot - Vector2(c.cx, c.foot) * sc).round(), Vector2(c.w, c.h) * sc), Rect2((c.a.idle[0] + f) * c.w, 0, c.w, c.h), mod)
func btn(r: Rect2, n: String, v = null, on := true) -> void:
	nine("btn" if on else "btnoff", r)
	if on: hits.append([r, n, v])
func tbtn(r: Rect2, t: String, n: String, v = null, on := true, main := false) -> void:
	if main and SK != "c": nine("tag", r); hits.append([r, n, v])
	else: btn(r, n, v, on)
	mid(r, t, (W.tag if main else INK) if on else (DIM if SK != "b" else Color("3d2d1b")), 12 if main else 11)
func obj(n: String, p: Vector2, mod := Color.WHITE) -> void:
	if pimg("o_" + n, p + Vector2(8, 8), PS, mod, false): return
	if not A.OBJ.has(n): return
	var i: int = A.OBJ[n]; cv.draw_texture_rect_region(tx.objs, Rect2(p.round(), Vector2(16, 16)), Rect2(i % 10 * 16, i / 10 * 16, 16, 16), mod)
func pimg(n: String, p: Vector2, sc := PS, mod := Color.WHITE, foot := true) -> bool: # 새 그림이 있으면 그린다. foot: p 가 발밑 가운데
	if not PX.IMG.has(n): return false
	var z := Vector2(PX.IMG[n][0], PX.IMG[n][1]) * sc
	cv.draw_texture_rect(tx["p_" + n], Rect2((p - Vector2(z.x / 2, z.y if foot else z.y / 2)).round(), z), false, mod); return true
func wobj(n: String, p: Vector2, mod := Color.WHITE) -> void: # 길 위의 물건
	if not pimg("o_" + n, p + Vector2(8, 15), PS, mod): obj(n, p, mod)
func rc(x: float, y: float, w: float, h: float, c: Color) -> void: cv.draw_rect(Rect2(x, y, w, h), c)
func bar(r: Rect2, k: float, c: Color, g := 0.0) -> void: # 위는 밝고 아래는 어두운 막대, g = 방금 줄어든 자국
	r = Rect2(r.position.round(), r.size.round()); var x := r.position.x; var y := r.position.y; var h := r.size.y
	cv.draw_rect(r, Color("050409")); cv.draw_rect(r.grow(-1), Color("221b26")); rc(x + 1, y + 1, r.size.x - 2, 1, Color("120d16"))
	var w := roundf((r.size.x - 2) * clampf(k, 0, 1))
	if k > 0: w = maxf(1, w)
	if g > k: rc(x + 1, y + 1, roundf((r.size.x - 2) * clampf(g, 0, 1)), h - 2, Color("e9cfa0"))
	rc(x + 1, y + 1, w, h - 2, c)
	if h >= 6: rc(x + 1, y + 1, w, 1, c.lightened(.35)); rc(x + 1, y + h - 1 - maxf(1, floorf(h / 4)), w, maxf(1, floorf(h / 4)), c.darkened(.28))
	if w > 2 and k < 1: rc(x + w, y + 1, 1, h - 2, c.lightened(.45))
func center() -> Vector2: return Vector2(floorf((UL + 122 + UV.x - UR - 200) / 2 * US), floorf(VS.y / 2)) # 이동판과 단추 사이 한가운데: 단추가 길을 가리지 않게

func _draw() -> void:
	cv = self
	if scr == "play": d_world()
func _draw_ui() -> void:
	cv = ui; hits = []; ui_fit()
	match scr:
		"title": d_title()
		"mode": d_mode()
		"scene": cutx.draw()
		"play":
			d_over()
			if cutx.on(): cutx.draw()
			elif s.pend.is_empty() and pop in ["", "gut"] or anim() or s.dead or s.won or s.pend.get("k", "") == "scene": d_hud()
			else: d_pop()
			if pop == "gut" and s.pend.is_empty() and not anim(): d_gut()
		"dead": d_dead()
		"altar": d_altar()
		"help": d_help()
		"note": d_note()
		"vow": d_vow()

# ------------------------------------------------ 길과 괴물
func d_world() -> void:
	var cen := center()
	var h: Vector2 = act[0].p
	var off := cen - Vector2(8, 8) - (h * T16).round()
	if shake > 0: off += Vector2(roundf(sin(clock * 70) * 2), roundf(cos(clock * 57) * 1.5))
	cv.draw_rect(Rect2(Vector2.ZERO, VS), TOP)
	var nx := int(VS.x / 32) + 5; var ny := int(VS.y / 32) + 2
	woff = off; lamps = []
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
	for i in s.haz: if s.vis.has(i): d_haz(s.haz[i], i, off + Vector2(i % s.W, i / s.W) * T16)
	for z in s.mine:
		for i in z.c: if s.vis.has(i): var zq := off + Vector2(i % s.W, i / s.W) * T16; cv.draw_rect(Rect2(zq + Vector2(1, 1), Vector2(14, 14)), Color(.25, .5, 1, .3 + .2 * sin(clock * 8))); cv.draw_rect(Rect2(zq + Vector2(1, 1), Vector2(14, 14)), Color(.5, .75, 1, .9), false, 1)
	for z in s.zone:
		var soon: bool = z.get("n", 0) == 0; var zk := .35 + .25 * sin(clock * 9) if soon else .22 # 주황은 한 턴 더 남았다
		for i in z.c:
			if not s.vis.has(i): continue
			var zp := off + Vector2(i % s.W, i / s.W) * T16; cv.draw_rect(Rect2(zp + Vector2(1, 1), Vector2(14, 14)), Color(1, .18, .12, zk) if soon else Color(1, .6, .1, zk)); cv.draw_rect(Rect2(zp + Vector2(1, 1), Vector2(14, 14)), Color(1, .5, .3, .9) if soon else Color(1, .75, .3, .55), false, 1)
	L = act.values().filter(func(a): return not a.get("hide", false) and not a.get("gone", false) and (a.k == "hero" or s.sees(Vector2i(a.p.round()))))
	L.sort_custom(func(a, b): return a.p.y < b.p.y)
	for a in L: d_act(a, off)
	for f in fxs: d_fx(f, off)
func d_haz(z: Dictionary, i: int, p: Vector2) -> void: # 불길과 독안개, 차오른 물
	if z.k == "water":
		rc(p.x, p.y, 16, 16, Color(.16, .34, .55, .42))
		for k in 2: var t := fmod(clock * .6 + i * .37 + k * .5, 1.0); rc(roundf(p.x + 2 + t * 9), p.y + 4 + k * 7, 4, 1, Color(.7, .88, 1, .45 * sin(t * PI)))
		return
	if z.k == "fire":
		lamps.append(Vector3(i % s.W + .5, i / s.W + .5, 2.6)); wobj("flame%d" % ((int(clock * 7) + i % 3) % 3), p)
	else:
		for k in 5: var t := clock * .7 + i * 1.7 + k * 1.3; var q := (p + Vector2(8 + sin(t) * 5, 9 + cos(t * .8 + k) * 4)).round(); var r := 3 + (k + i) % 2; rc(q.x - r, q.y - r + 1, r * 2, r * 2 - 2, Color(.52, .74, .24, .34)); rc(q.x - r + 1, q.y - r, r * 2 - 2, r * 2, Color(.62, .82, .32, .26))
func d_over() -> void: # 어둠 위에 또렷하게 보여야 하는 것
	for a in L:
		var q: Vector2 = ((woff + a.p * T16) / US).round()
		if a.k != "hero" and a.st == "sleep" and fmod(clock + a.p.x * .3, 1.6) < 1.1: txt(q.x + 20, q.y - 16 - roundf(fmod(clock + a.p.x * .3, 1.6) * 6), "z", Color("b9a6e0"))
		if a.get("guard", false): ic("i_def", q + Vector2(12, -22))
		if a.k == "hero" or a.hp >= a.mhp: continue
		bar(Rect2(q + Vector2(0, -12), Vector2(24, 5)), float(a.hp) / a.mhp, RED)
	for m in s.mons: # 우두머리: 단단한 자세와 빈틈
		if not s.pat(m) or m.st in ["stand", "sleep", "roam"] or not act.has(m.id) or not s.sees(Vector2i(m.x, m.y)): continue
		var q: Vector2 = ((woff + act[m.id].p * T16) / US).round()
		if m.get("open", 0) > 0: txt(q.x + 12, q.y - 27 - (1 if fmod(clock, .4) < .2 else 0), "빈틈 %d" % m.open, GOLD, 1, 12)
		else: ic("i_def", q + Vector2(12, -22))
	for f in flo:
		var k: float = (clock - f.t) / .8; var q: Vector2 = (woff + f.p * T16) / US; var num: bool = f.s.length() < 5
		txt(q.x + 12, q.y - 22 - roundf(k * 16), f.s, Color(f.c, 1.0 if k < .7 else (1 - k) / .3), 1, 14 if num else 12)
	if flash > 0: cv.draw_rect(Rect2(Vector2.ZERO, UV), Color(1, 1, .9, flash * 3))
	elif flash < 0: cv.draw_rect(Rect2(Vector2.ZERO, UV), Color(.25, 0, .1, -flash * .8))
	if view_hp < s.p.mhp * .3: # 위험: 가장자리가 붉게
		var a := .16 + .10 * sin(clock * 5)
		for i in 8: cv.draw_rect(Rect2(Vector2(i * 2, i * 2), UV - Vector2(i * 4, i * 4)), Color(.8, .05, .05, a * (1 - i / 8.0)), false, 2)
const TOP := Color("0e0c15")
func d_cell(x: int, y: int, p: Vector2) -> void:
	var i: int = s.ix(x, y); var g: PackedByteArray = s.grid; var W: int = s.W; var t: int = g[i]
	var rnd: int = absi((x * 73856093) ^ (y * 19349663) ^ (s.depth * 83492791)) >> 4 & 1023
	if t == 0 or t == 3:
		if y < W - 1 and not g[i + W] in [0, 3]: # 아래가 트인 벽은 앞면이 보인다
			var k := rnd % 2
			if t == 3: k = 3
			elif rnd % 100 < 7: k = 4 + rnd % 2
			elif rnd % 100 < 15 and g[i + W] == 1: k = 6; lamps.append(Vector3(x + .5, y + .6, 3.4))
			elif rnd % 100 < 19: k = 12
			elif rnd % 100 < 22: k = 14
			tile(k, 1, p)
		else:
			cv.draw_rect(Rect2(p, Vector2(16, 16)), TOP)
			for e in [[-1, Rect2(0, 0, 2, 16)], [1, Rect2(14, 0, 2, 16)], [-W, Rect2(0, 0, 16, 2)], [W, Rect2(0, 13, 16, 3)]]:
				var j: int = i + e[0]
				if j < 0 or j >= W * W or not s.seen[j]: continue
				var front: bool = e[0] == W and g[j] in [0, 3] and j + W < W * W and not g[j + W] in [0, 3]
				if not g[j] in [0, 3] or front: cv.draw_rect(Rect2(p + e[1].position, e[1].size), ZONE[s.zone_no()][1])
			if t == 3: obj("crack", p)
		return
	if t == 7: # 낭떠러지
		rc(p.x, p.y, 16, 16, Color("07070f")); if g[i - W] != 7: tile(2, 0, p); rc(p.x, p.y + 4, 16, 12, Color("07070f")); rc(p.x, p.y + 4, 16, 2, Color("1a2234"))
		for e in [[-1, 0], [1, 15]]: if g[i + e[0]] != 7: rc(p.x + e[1], p.y + 4, 1, 12, Color("2a3850"))
		return
	var fk := rnd % 2
	if t == 5: fk = 15 if s.mode != "story" else (12 if s.depth > 1 else fk)
	elif t == 6: fk = 12 if s.mode != "story" else 15
	elif rnd % 100 < 4: fk = 2 + rnd % 2
	elif rnd % 100 < 8: fk = 4 + rnd % 2
	elif rnd % 100 < 12: fk = 6 + rnd % 2
	elif rnd % 100 < 13: fk = 10
	tile(fk, 0, p)
	if t == 2:
		var shut: bool = s.opaque(Vector2i(x, y))
		if g[i - 1] in [0, 3] and g[i + 1] in [0, 3]: tile(8 if shut else 11, 1, p)
		else: cv.draw_texture_rect(tx["p_o_door_side" if shut else "p_o_door_side_open"], Rect2(p, Vector2(16, 16)), false)
	elif g[i - W] in [0, 3]: cv.draw_rect(Rect2(p, Vector2(16, 2)), Color(0, 0, 0, .28)) # 벽 그림자
func tile(k: int, row: int, p: Vector2) -> void: cv.draw_texture_rect_region(tx["zone%d" % (s.zone_no() if s != null and scr == "play" else 0)], Rect2(p, Vector2(16, 16)), Rect2(k * 24, row * 24, 24, 24))
func d_obj(o: Dictionary, p: Vector2) -> void:
	match o.k:
		"trap":
			if not o.seen: return
			if o.s == "spike":
				wobj("spike1" if s.spike_up(o) else "spike0", p)
				if s.spike_up(o, s.turn + 1) and fmod(clock, .5) < .3: cv.draw_rect(Rect2(p + Vector2(1, 1), Vector2(14, 14)), Color(RED, .8), false, 1)
			elif o.get("done", false): wobj("trap_on" if o.s != "web" else "trap_web", p, Color.WHITE if o.s != "web" else Color(1, 1, 1, .3))
			else: wobj("trap_" + o.s, p)
		"ice": wobj("ice%d" % (int(p.x - woff.x + p.y - woff.y) / 16 % 2), p)
		"chest":
			if o.get("mimic", false): # 가끔 들썩인다. 돋보기가 있으면 붉게 보인다
				if fmod(clock, 3.4) < .28: p.y -= int(clock * 14) % 2
				wobj("chest", p, Color(1.3, .6, .6) if s.p.tr == "lens" else Color.WHITE)
			else: wobj("chest_open" if o.get("open", false) else "chest", p)
		"shrine": wobj("shrine_off" if o.get("done", false) else "shrine", p)
		"event":
			if o.s == "fire": lamps.append(Vector3((p.x - woff.x) / 16 + .5, (p.y - woff.y) / 16 + .5, 4.2))
			wobj(D.EVENT[o.s].get("pic", o.s) if o.s != "fire" else "fire%d" % (int(clock * 5) % 2), p)
		"rune":
			var rcol: Color = [Color("ff6a5a"), Color("6ab0ff"), Color("ffd060")][o.c]; var ra := .55 + .25 * sin(clock * 3 + o.c * 2)
			for q in [[4, 2, 8, 1], [4, 13, 8, 1], [2, 4, 1, 8], [13, 4, 1, 8], [3, 3, 1, 1], [12, 3, 1, 1], [3, 12, 1, 1], [12, 12, 1, 1]]: rc(p.x + q[0], p.y + q[1], q[2], q[3], Color(rcol, ra))
			match int(o.c): # 색을 못 가려도 모양으로 알 수 있게
				0: rc(p.x + 7, p.y + 5, 2, 6, Color(rcol, ra)); rc(p.x + 5, p.y + 7, 6, 2, Color(rcol, ra))
				1: rc(p.x + 5, p.y + 5, 6, 1, Color(rcol, ra)); rc(p.x + 5, p.y + 10, 6, 1, Color(rcol, ra)); rc(p.x + 5, p.y + 5, 1, 6, Color(rcol, ra)); rc(p.x + 10, p.y + 5, 1, 6, Color(rcol, ra))
				2: rc(p.x + 7, p.y + 4, 2, 2, Color(rcol, ra)); rc(p.x + 4, p.y + 9, 2, 2, Color(rcol, ra)); rc(p.x + 10, p.y + 9, 2, 2, Color(rcol, ra))
		"light":
			var la: float = (.16 + .05 * sin(clock * 2)) * clampf(o.n / 6.0, .3, 1); lamps.append(Vector3((p.x - woff.x) / 16 + .5, (p.y - woff.y) / 16 + .5, 2.4)); rc(p.x, p.y, 16, 16, Color(1, .92, .6, la)); rc(p.x + 3, p.y + 3, 10, 10, Color(1, .95, .7, la))
		"relic": wobj(D.SCROLL[o.s].i, p + Vector2(0, roundf(sin(clock * 3)))); if fmod(clock, 1.6) < .5: px(p + Vector2(12, 1), 2, Color("bfe6ff"))
		"trace", "hint": wobj(o.k, p); if fmod(clock, 1.4) < .7: px(p + Vector2(7, -3), 2, Color("7fe0d0") if o.k == "trace" else Color("ff8a70"))
		"coin", "potion": wobj(o.k, p + Vector2(0, roundf(sin(clock * 4))))
		_: wobj(o.k, p)
func d_act(a: Dictionary, off: Vector2) -> void:
	var p: Vector2 = off + a.p * T16
	var el: float = clock - a.at
	if a.an == "move" and not PX.CHARS[hero_look() if a.k == "hero" else mk(a.k)].a.has("walk"): p.y -= roundf(sin(minf(1, el / .15) * PI) * 2)
	if a.an == "atk":
		var k := sin(clampf(el / .3, 0, 1) * PI); p += Vector2(s.DIRS[a.dir]) * roundf(k * 7)
	var mod := Color.WHITE
	if a.fz > 0: mod = Color(.6, .85, 1.5)
	elif a.k == "shadow": mod = Color(.34, .2, .52, .8 + .12 * sin(clock * 5))
	elif a.k == "runner": p.y -= absf(roundf(sin(clock * 11) * 2)) if a.st != "sleep" else 0.0
	elif a.k == "ghost": mod.a = .55 if s.opaque(Vector2i(a.p.round())) else .88
	elif a.k == "acorn" and s._marked({id=act.find_key(a)}) and fmod(clock, .24) < .12: mod = Color(2.2, 1.3, 1.1)
	elif a.k == "hero" and s.p.buff.has("hide"): mod.a = .55
	var st: float = clock - a.sh
	if a.sh > 0 and st < .25: # 맞으면 움찔 + 흔들 + 번쩍
		p.x += roundf(sin(st * 80) * 2.5 * (1 - st / .25))
		if st < .09: mod = Color(5, 5, 5)
	p = p.round()
	cv.draw_rect(Rect2(p + Vector2(3, 14), Vector2(10, 2)), Color(0, 0, 0, .4))
	if a.get("boss", false) and mod == Color.WHITE and not a.k in D.BOSS: mod = Color(1.25, .8, .8)
	d_px(a, p, el, mod)
	if a.k == "hero" and s.p.buff.has("bind"): # 발을 감은 거미줄
		for k in 3: cv.draw_line(p + Vector2(1, 9 + k * 3), p + Vector2(15, 11 + k * 2 - k % 2 * 3), Color(.92, .92, .96, .8), 1)
		cv.draw_line(p + Vector2(5, 7), p + Vector2(3, 15), Color(.92, .92, .96, .6), 1); cv.draw_line(p + Vector2(11, 7), p + Vector2(13, 15), Color(.92, .92, .96, .6), 1)
# 다섯 구역: 이름, 벽 위 테두리 색
const ZONE := [["버려진 창고", Color("6f6786")], ["끊어진 다리", Color("4f6788")], ["방패의 방", Color("7d6e60")], ["붉은 서고", Color("6d4a78")], ["새벽 계단", Color("9a8d78")]]
var zt := 0.0; var zlast := -1 # 구역 이름을 띄운 때
static func mk(k) -> String: return {"shadow": "hero_a0w0", "runner": "m_mimic"}.get(k, "m_" + str(k)) # 그림을 함께 쓰는 괴물
func hero_look() -> String: # 갑옷·무기에 맞는 모습, 아직 없으면 가까운 것
	var ar := 1 if s.p.arm > 0 else 0; var we := 1 if s.p.wep > 0 else 0
	for n in ["hero_a%dw%d" % [ar, we], "hero_a0w%d" % we, "hero_a0w0"]: if PX.CHARS.has(n): return n
	return ""
func d_px(a: Dictionary, p: Vector2, el: float, mod: Color) -> bool:
	var n: String = hero_look() if a.k == "hero" else mk(a.k)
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
	cv.draw_texture_rect_region(tx["c_" + n], Rect2(p + Vector2(8 - cx * PS, 15 - c.foot * PS), Vector2(c.w, c.h) * PS), sr, mod)
	return true
func px(p: Vector2, n: int, c: Color) -> void: cv.draw_rect(Rect2(p.round(), Vector2(n, n)), c)
func d_fx(f: Dictionary, off: Vector2) -> void:
	var k: float = (clock - f.t) / .5
	var p: Vector2 = off + Vector2(f.x, f.y) * T16 + Vector2(8, 8)
	if f.get("sh", false):
		var q: Vector2 = off + Vector2(f.fx, f.fy) * T16 + Vector2(8, 6)
		var kk := minf(1, (clock - f.t) / .16); var c := q.lerp(p, kk)
		if f.k == "arrow":
			if kk < 1: var dv := (p - q).normalized(); for i in 7: px(c - dv * i * 1.5, 1 if i else 2, Color("e8e0cc") if i < 2 else Color("9a6a3a"))
			return
		if f.k == "tongue":
			var e := q.lerp(p, sin(minf(1, k * 1.6) * PI)); cv.draw_line(q, e, Color("a83a52"), 4); cv.draw_line(q, e, Color("f07a92"), 2); px(e - Vector2(2, 2), 5, Color("f07a92")); return
		if f.k == "bomb":
			if kk < 1: pimg("o_i_bomb", c - Vector2(0, sin(kk * PI) * 14), PS * .8)
			return
		var c1 := Color("ff8a2c") if f.k == "fire" else Color("a04ad0"); var c2 := Color("ffe9a0") if f.k == "fire" else Color("e0a8ff")
		if kk < 1:
			for i in 4: px(c + (q - p).normalized() * i * 4 + Vector2(-3 + i % 2, -3 + i % 3), 6 - i, Color(c1, 1 - i * .2))
			px(c - Vector2(2, 2), 4, c2)
		elif k < 1:
			for i in 12: px(p + Vector2.from_angle(i * .52) * k * 14, 3 if k < .5 else 2, c1 if i % 2 else c2)
		return
	if k > 1: return
	match f.k:
		"boom":
			for i in 14: px(p + Vector2.from_angle(i * .45) * (2 + k * 11), 4 if k < .3 else 2, Color("ff5a3c", 1 - k) if i % 3 else Color("ffd08a", 1 - k))
			if k < .25: cv.draw_rect(Rect2(p - Vector2(8, 8), Vector2(16, 16)), Color(1, .5, .3, .7))
		"frost":
			for i in 28: px(p + Vector2.from_angle(i * .2244) * (6 + k * 34), 3 if i % 2 else 2, Color("bfeaff") if i % 3 else Color("5fa8e0"))
		"bolt":
			var x := p.x
			for i in 26:
				var yy := p.y + 4 - i * 5; x += [-2, 0, 2, 1, -1][(i + int(clock * 30)) % 5]
				if k < .6: cv.draw_rect(Rect2(roundf(x), yy, 3, 5), Color("fff6b0")); cv.draw_rect(Rect2(roundf(x) + 1, yy, 1, 5), Color.WHITE)
		"rock":
			for i in 8: px(p + Vector2((i - 3.5) * 3 * (.5 + k), -10 + k * 20 - absf(i - 3.5) * 2 * (1 - k)), 3 if i % 2 else 2, Color("8a8072") if i % 3 else Color("5a5248"))
		"smoke":
			for i in 7: var v := p + Vector2.from_angle(i * .9 + f.x) * (3 + k * 7); var r := roundf(4 + k * 3); rc(roundf(v.x) - r, roundf(v.y) - r, r * 2, r * 2, Color(.72, .74, .8, .4 * (1 - k)))
		"ring":
			for j in 3: cv.draw_arc(p, 6 + (k + j * .2) * 34, 0, TAU, 28, Color(1, .85, .4, maxf(0, .8 - k)), 1)
		"wisp":
			for i in 10: px(p + Vector2.from_angle(i * .63) * (2 + k * 9), 2, Color("8fd0ff", 1 - k) if i % 2 else Color("e0f6ff", 1 - k))
		"mheal":
			for i in 6: px(p + Vector2(i * 3 - 8, 6 - k * 16 - i % 3 * 3), 2, Color("9fe070", 1 - k))
		"die":
			for i in 16: px(p + Vector2.from_angle(i * 2.4) * (3 + i % 4) * (.6 + k * 2) + Vector2(0, -k * 8), 3 if k < .4 else 2, Color("d8cfe8", 1 - k) if i % 3 else Color("8a3040", 1 - k))
		_:
			for i in 14: px(p + Vector2((i * 7 % 17) - 8, 8 - fmod(k * 26 + i * 5, 26)), 2, Color("ffe08a", 1 - k * .7))

# ------------------------------------------------ 던전 화면의 정보와 단추
func d_hud() -> void:
	var p: Dictionary = s.p; var x := UL + 6; var low: bool = view_hp < p.mhp * .35
	# 왼쪽 위: 얼굴·생명력·마나·동전
	nine("plate", Rect2(x, 6, 190, 48)); hits.append([Rect2(x, 6, 190, 48), "pop", "info"])
	nine("slot", Rect2(x + 3, 9, 42, 42)); var hc: Dictionary = PX.CHARS[hero_look()]
	var hurt: float = clock - act[0].sh if act[0].sh > 0 else 9.0
	rc(x + 7, 13, 34, 34, Color("3a1a1e") if low else Color("2a2f3b"))
	cv.draw_texture_rect_region(tx["c_" + hero_look()], Rect2(x + 7 + (roundf(sin(hurt * 70) * 2) if hurt < .25 else 0.0), 13, 34, 34), Rect2(hc.cx - 9, hc.top + 1, 17, 17), Color(1.6, .7, .7) if hurt < .25 else Color.WHITE)
	nine("tag" if SK != "c" else "inset", Rect2(x, 40, 19, 16)); txt(x + 10, 44, str(p.lv), W.tag, 1, 9)
	var bx := x + 49
	bar(Rect2(bx, 11, 135, 14), float(view_hp) / p.mhp, Color("b03a36") if not low or fmod(clock, .8) < .5 else Color("e2574a"), ghost / p.mhp)
	txt(bx + 67, 14, "%d / %d" % [view_hp, p.mhp], INK, 1, 9)
	bar(Rect2(bx, 27, 86, 13), float(p.mp) / p.mmp, Color("3f66b4")); txt(bx + 43, 29, "%d / %d" % [p.mp, p.mmp], INK, 1, 9)
	bar(Rect2(bx, 43, 135, 5), float(p.xp) / s.need(), Color("c0923a"))
	ic("coin", Vector2(bx + 99, 34)); txt(bx + 110, 29, str(p.coin), GOLD, 0, 11)
	# 걸린 효과: 아이콘 + 남은 턴
	var bfx := x
	for k in p.buff:
		var g: bool = D.BUFF[k].good; var bw := 42 if p.buff[k] < 100 else 50; nine("plate", Rect2(bfx, 59, bw, 22)); rc(bfx + 4, 77, bw - 8, 1, GRN if g else RED)
		ic(D.BUFF[k].i, Vector2(bfx + 13, 69), 1.0); txt(bfx + 31 + (bw - 42) / 2, 65, str(p.buff[k]), GRN if g else Color("f08a7a"), 1, 9); bfx += bw + 2
	# 가운데 위: 층, 밤이 깊어지는 정도
	var cx := floorf(maxf(UV.x / 2, UL + 262)); nine("tag", Rect2(cx - 42, 5, 84, 20)); mid(Rect2(cx - 42, 5, 84, 20), "지하 %d층" % s.floor_no(), W.tag, 12)
	# 살핀 방 수와, 추격자가 오기까지
	var ha: int = s.hunt_at(); var hk := clampf(float(s.ft) / ha, 0, 1); var hc2: Color = Color("b9a6e0") if s.ft < ha - 30 else (RED if fmod(clock, .8) < .5 or s.ft >= ha else Color("f0a08e"))
	txt(cx - 40, 29, "방 %d/%d" % [s.been.size(), s.rooms_all()], GRN if s.been.size() >= s.rooms_all() else Color("c9bba6"), 0, 9)
	gly("skull", Vector2(cx + 6, 34), hc2); bar(Rect2(cx + 14, 31, 27, 6), hk, Color("7a63b0") if s.ft < ha - 30 else RED)
	# 지금 상대하는 적
	var foe := {}; var fd := 99.0
	for m in s.mons:
		var q := Vector2i(m.x, m.y); var di: float = absi(q.x - s.p.x) + absi(q.y - s.p.y) + float(m.hp) / m.mhp * .5 # 같은 거리면 다친 쪽
		if di < fd and di < 6 and m.k != "hollow" and m.st != "sleep" and s.sees(q) and act.has(m.id): fd = di; foe = m
	if not foe.is_empty():
		var a: Dictionary = act[foe.id]; var r := Rect2(x, 84, 124, 27); nine("plate", r) # 길을 가리지 않게 왼쪽에
		var cc: Dictionary = PX.CHARS[mk(foe.k)]; cv.draw_texture_rect_region(tx["c_" + mk(foe.k)], Rect2(r.position + Vector2(4, 3), Vector2(20, 20)), Rect2(cc.cx - 10, mini(cc.top - 1, cc.foot - 20), 20, 20))
		txt(r.position.x + 28, r.position.y + 5, cutw(D.MON[foe.k].n, 74, 9), INK if not (foe.boss or foe.foe) else Color("f08a7a"), 0, 9); txt(r.end.x - 6, r.position.y + 5, "%d" % maxi(0, a.hp), Color("f0a08e"), 2, 9)
		bar(Rect2(r.position.x + 27, r.position.y + 16, 91, 6), float(a.hp) / a.mhp, RED)
	# 오른쪽 위: 작은 지도, 가방, 메뉴
	var mr := Rect2(UV.x - UR - 6 - 94, 6, 94, 64); nine("slot", mr); hits.append([mr, "pop", "map"]); mini_map(mr.grow(-5))
	for k in 2:
		var r := Rect2(mr.position.x - 36 - k * 36, 6, 33, 33); nine("slot", r); hits.append([r, "pop", ["menu", "info"][k]]); gly(["menu", "bag"][k], r.get_center(), INK)
	d_log(); d_gutbtn()
	if s.rnd.get("sense", {}).size() and s.ft < 12: txt(mr.position.x + 47, mr.end.y + 4, "낌새 %d곳" % s.rnd.sense.size(), Color("d9c4f2"), 1, 9)
	if s.zone_no() != zlast: zlast = s.zone_no(); zt = clock
	if clock - zt < 3.0: var za := clampf(minf((clock - zt) * 2, 3.0 - (clock - zt)), 0, 1); txt(cx, 48, ZONE[zlast][0], Color(1, .9, .7, za), 1, 14)
	# 왼손: 이동판
	var o := Vector2(UL + 8, UV.y - 118); cv.draw_texture(tx[SK + "_pad"], o)
	for d in [[1, 36, 0], [2, 0, 36], [3, 72, 36], [0, 36, 72]]:
		var r := Rect2(o + Vector2(d[1], d[2]), Vector2(38, 38)); hits.append([r.grow(3), "dir", d[0]])
		var on: bool = held == d[0]
		if on: rc(r.position.x + 5, r.position.y + 5, 28, 28, Color(1, .75, .35, .22))
		var v := Vector2(s.DIRS[d[0]]); var q := Vector2(v.y, v.x).abs(); var c := r.get_center().round() + v * (4 if on else 3)
		for z in 2:
			for i in 7: var e := c + v * (4 - i) - q * i + Vector2(0, 1 - z); cv.draw_rect(Rect2(e, Vector2(1, 1) + q * i * 2), Color("050409") if z == 0 else (Color("fff0c4") if on else Color("d9ad62")))
	var wr := Rect2(o + Vector2(37, 37), Vector2(36, 36)); hits.append([wr, "dir", 4]); mid(wr, "대기", INK if held == 4 else Color("a79fae"), 9)
	# 오른손: 위 기술, 아래 물건
	var S := 40.0; var ox := UV.x - UR - S * 3 - 80; var oy := UV.y - S * 3 - 15; var n := 0
	var ra := Rect2(UV.x - UR - 69, UV.y - 73, 62, 62); var tg := target() >= 0; nine("btn" if tg else "slot", ra); hits.append([ra.grow(4), "dir", 5]) # 공격
	ic("i_fist" if p.wep == 0 else "w_%d" % p.wep, ra.get_center() - Vector2(0, 5), 2, Color.WHITE if tg else Color(.62, .6, .66)); txt(ra.get_center().x, ra.end.y - 14, "공격", INK if tg else DIM, 1, 9)
	if tg: cv.draw_rect(ra.grow(-3), Color(1, .72, .3, .35 + .25 * sin(clock * 6)), false, 1)
	if held == 5: rc(ra.position.x + 5, ra.position.y + 5, 52, 52, Color(1, .75, .35, .18))
	for k in D.SKILL:
		if not p.skill.has(k): continue # 가진 것만 그려 길을 가리지 않는다. 공격 단추 쪽부터 채운다
		var r := Rect2(ox + ((2 - n % 3) if n < 6 else -1) * (S + 3), oy - (n / 3 if n < 6 else 0) * (S + 3) + (S + 3 if p.scr.is_empty() else 0.0), S, S); n += 1
		var cdn: int = s.cdl(k)
		var sk: Dictionary = D.SKILL[k]; var ok: bool = p.mp >= sk.mp and (sk.cd == 0 or cdn <= 0)
		nine("slot", r); hits.append([r, "skill", k]); ic(sk.i, r.get_center() - Vector2(0, 2), 1.0, Color.WHITE if ok else Color(.38, .36, .42))
		if sk.cd and cdn > 0:
			var hh := minf(30, roundf(30.0 * cdn / sk.cd)); rc(r.position.x + 5, r.position.y + 5, 30, hh, Color(0, 0, 0, .55)); mid(r, str(cdn), INK, 14)
		elif sk.mp: chip(r, str(sk.mp), Color("9cc4ff") if ok else Color("f08a7a"))
	for i in p.scr.size(): # 가방: 가운뎃줄 셋, 넷째는 물약 옆
		var r := Rect2(ox + (2 - i if i < 3 else (1 if i == 3 else -1)) * (S + 3), oy + (1 if i != 3 else 2) * (S + 3), S, S)
		nine("slot", r); hits.append([r, "scr", i]); var sheet: bool = p.scr[i] in ["bolt", "heal", "time", "blink"]
		if sheet: ic("scroll", r.get_center() - Vector2(4, 2), 1.0, Color(.62, .58, .55))
		ic(D.SCROLL[p.scr[i]].i, r.get_center() + (Vector2(4, 3) if sheet else Vector2.ZERO))
	oy += (S + 3) * 2
	if p.tr != "": # 장신구: 늘 켜져 있다
		var rt := Rect2(ox, oy, S, S); nine("inset", rt); hits.append([rt, "pop", "info"]); ic(D.TRINK[p.tr].i, rt.get_center())
	if p.pot > 0:
		var rp := Rect2(ox + 2 * (S + 3), oy, S, S); nine("slot", rp); ic("potion", rp.get_center() - Vector2(0, 1))
		hits.append([rp, "pot", null]); chip(rp, "x%d" % p.pot, INK)
		if low: cv.draw_rect(rp.grow(-2), Color(1, .8, .35, .35 + .35 * sin(clock * 6)), false, 2) # 위험할 때 알려 준다
func gutbtn() -> Rect2: return Rect2(UV.x - UR - 58, UV.y - 126, 44, 46)
func d_gutbtn() -> void: # 깡: 조금이라도 차면 나타난다
	var p: Dictionary = s.p; var g: int = s.guts()
	if p.grit <= 0: return
	var r := gutbtn(); nine("btn" if g > 0 else "slot", r)
	if g > 0: hits.append([r.grow(3), "pop", "gut"]); cv.draw_rect(r.grow(-3), Color(1, .45, .25, .35 + .3 * sin(clock * 6)), false, 1)
	txt(r.get_center().x, r.position.y + 10, "깡", Color("ff9a6a") if g > 0 else DIM, 1, 14)
	for i in 3: var q := Rect2(r.position.x + 7 + i * 10, r.end.y - 14, 9, 6); rc(q.position.x, q.position.y, 9, 6, Color("050409")); var k := clampf(p.grit / D.GRIT - i, 0, 1); rc(q.position.x + 1, q.position.y + 1, roundf(7 * k), 4, Color("e8643c") if k >= 1 else Color("8a4a3a"))
func d_gut() -> void: # 깡 쓰기: 턴을 쓰지 않는다
	var r := win(352, 172, "깡", true); txt(r.position.x + 18, r.position.y + 20, "지금 %d칸. 턴을 쓰지 않는다." % s.guts(), W.dim)
	for i in 3:
		var u: Array = D.GUTS[i]; var on: bool = s.guts() > i; var b := Rect2(r.position + Vector2(14, 38 + i * 41), Vector2(324, 38)); btn(b, "gut", i, on)
		ic(u[1], b.position + Vector2(22, 19), 1, Color.WHITE if on else Color(.4, .38, .44)); txt(b.position.x + 42, b.position.y + 7, u[0], GOLD if on else DIM, 0, 12); txt(b.position.x + 42, b.position.y + 23, u[2], INK if on else DIM, 0, 9)
		for j in 3: rc(b.end.x - 42 + j * 11, b.position.y + 9, 9, 6, Color("e8643c") if j <= i else Color("2a2430"))
func chip(r: Rect2, t: String, c: Color) -> void: # 칸 오른쪽 아래 작은 숫자
	var w := tw(t, 9) + 5; rc(r.end.x - w - 3, r.end.y - 14, w, 11, Color(.03, .025, .05, .85)); txt(r.end.x - 5, r.end.y - 13, t, c, 2, 9)
func d_log() -> void:
	var ly := UV.y - 8; var wmax := UV.x - UL - UR - 350
	for i in logs.size():
		var g: Array = logs[-1 - i]; var al: float = clampf(5 - (clock - g[2]), 0, 1) * (1.0 if i == 0 else .65)
		if al <= 0: continue
		var ls := cut(g[0], wmax); ly -= ls.size() * 15
		for j in ls.size():
			var w := tw(ls[j]) + 14; var q := Vector2(roundf(UL + 126 + wmax / 2 + 6), ly + j * 15)
			rc(q.x - w / 2, q.y - 2, w, 15, Color(0, 0, 0, .55 * al)); txt(q.x, q.y, ls[j], Color(g[1], al), 1)
func mcol(i: int) -> Color:
	var t: int = s.grid[i]
	if t == 0 or t == 3: return Color("4a4260")
	if t == 2: return Color("c08048")
	return Color("8f98b0") if s.vis.has(i) else Color("5d6580")
func mpoi(i: int) -> bool:
	var q: Dictionary = s.objs.get(i, {}); return q.get("k", "") in ["chest", "event", "shop", "shrine", "potion", "scroll", "relic", "trace", "hint", "light"] and not q.get("open", false) and not q.get("done", false)
func mini_map(r: Rect2) -> void: # 내 둘레만, 한 칸 = 2점
	cv.draw_rect(r, Color("07060b")); var hw := int(r.size.x / 4); var hh := int(r.size.y / 4)
	for dy in range(-hh, hh):
		for dx in range(-hw, hw):
			var x: int = s.p.x + dx; var y: int = s.p.y + dy
			if x < 0 or y < 0 or x >= s.W or y >= s.W: continue
			var i: int = s.ix(x, y)
			if not s.seen[i]: continue
			var c := mcol(i)
			if s.grid[i] == 6: c = GOLD
			elif mpoi(i): c = Color("9fe070")
			rc(r.position.x + (dx + hw) * 2, r.position.y + (dy + hh) * 2, 2, 2, c)
	for m in s.mons:
		var v := Vector2i(m.x - s.p.x, m.y - s.p.y)
		if s.sees(Vector2i(m.x, m.y)) and absi(v.x) < hw and absi(v.y) < hh: rc(r.position.x + (v.x + hw) * 2, r.position.y + (v.y + hh) * 2, 2, 2, Color("ff5a48"))
	rc(r.position.x + hw * 2 - 1, r.position.y + hh * 2 - 1, 4, 4, Color.BLACK); rc(r.position.x + hw * 2, r.position.y + hh * 2, 2, 2, Color.WHITE)

# ------------------------------------------------ 창
func win(w: float, h: float, title: String, close := false) -> Rect2: # 돌려주는 값은 창 안쪽
	cv.draw_rect(Rect2(Vector2.ZERO, UV), Color(0, 0, 0, .5)); hits.append([Rect2(Vector2.ZERO, UV), "pop" if close else "none", "" if close else null])
	var r := Rect2(floorf((UV.x - w) / 2), floorf((UV.y - h) / 2) + 5, w, h); nine("win", r); hits.append([r, "none", null])
	if title != "":
		var tww := maxf(96, tw(title, 12) + 40); var t := Rect2(floorf(UV.x / 2 - tww / 2), r.position.y - 9, tww, 22); nine("tag", t); mid(t, title, W.tag, 12)
	if close: var b := Rect2(r.end.x - 31, r.position.y + 5, 26, 26); btn(b, "pop", ""); gly("x", b.get_center()); hits.append([b.grow(5), "pop", ""])
	return r
func scene(r: Rect2, n: String, sc := 3.0) -> void: # 등불 아래 물건 하나: 사건·상점·계단 그림칸
	nine("inset", r); var q := r.grow(-3); var gy := q.end.y - 26
	for x in ceili(q.size.x / 24):
		for y in ceili((gy - q.position.y) / 24): reg(Rect2(q.position.x + x * 24, gy - (y + 1) * 24, 24, 24), q, (x * 7 + y * 3) % 2, 1)
		reg(Rect2(q.position.x + x * 24, gy, 24, 24), q, (x * 5) % 2, 0); reg(Rect2(q.position.x + x * 24, gy + 24, 24, 24), q, (x * 3 + 1) % 2, 0)
	var c := Vector2(q.get_center().x, gy); var fl := sin(clock * 7) * 1.5
	if n.begins_with("stairs"): cv.draw_texture_rect_region(tx.dungeon, Rect2(c - Vector2(24, 26), Vector2(48, 48)), Rect2((15 if n == "stairs_up" else 12) * 24, 0, 24, 24))
	for y in ceili(q.size.y / 4):
		for x in ceili(q.size.x / 4):
			var pp := q.position + Vector2(x, y) * 4; var l := 1.0 - (pp + Vector2(2, 2)).distance_to(c - Vector2(0, 14)) / (62 + fl); var z := (q.end - pp).min(Vector2(4, 4))
			cv.draw_rect(Rect2(pp, z), Color(.03, .02, .06, clampf(.92 - l * 1.1, .12, .92))); if l > .1: cv.draw_rect(Rect2(pp, z), Color(1, .5, .15, l * .13))
	if not n.begins_with("stairs"):
		var z := Vector2(PX.IMG["o_" + n][0], PX.IMG["o_" + n][1]) * sc; rc(c.x - z.x * .4, c.y + 7, z.x * .8, 4, Color(0, 0, 0, .4)); cv.draw_texture_rect(tx["p_o_" + n], Rect2((c - Vector2(z.x / 2, z.y - 10)).round(), z), false)
func reg(r: Rect2, clip: Rect2, k: int, row: int) -> void: # 그림칸 밖으로 안 나가게 잘라 붙인다
	var q := r.intersection(clip)
	if q.has_area(): cv.draw_texture_rect_region(tx.dungeon, q, Rect2(Vector2(k * 24, row * 24) + q.position - r.position, q.size))
func ask(title: String, pic: String, t: String, col: Color, opts: Array) -> void: # 그림 + 글 + 고를 것
	var ls := bal(t, 226); var ch := 22 + ls.size() * 16 + 10 + opts.size() * 33; var h := maxf(150, ch + 10)
	var r := win(376, h, title); scene(Rect2(r.position + Vector2(12, 20), Vector2(112, h - 32)), pic)
	var x := r.position.x + 134; var y := r.position.y + 24
	for l in ls: txt(x, y, l, col); y += 16
	y = r.end.y - 12 - opts.size() * 33 + 3
	for o in opts:
		var b := Rect2(x, y, 230, 30); btn(b, "pick", o[1], o[2]); gly("tri", Vector2(x + 13, y + 15), GOLD if o[2] else Color("5a5260")); txt(x + 23, y + 9, o[0], INK if o[2] else (DIM if SK != "b" else Color("3d2d1b"))); y += 33
func d_pop() -> void:
	if not s.pend.is_empty():
		var q: Dictionary = s.pend
		match q.k:
			"level":
				var r := win(424, 186, "레벨 %d" % s.p.lv); txt(UV.x / 2, r.position.y + 20, "하나를 골라 몸에 익힌다", W.dim, 1)
				for i in 3:
					var k: String = q.o[i]; var b := Rect2(r.position + Vector2(13 + i * 134, 38), Vector2(130, 136)); btn(b, "pick", i)
					var u: Dictionary = D.LEVELUP.get(k, D.SKILL.get(k, D.TRAIT.get(k))); var rg: bool = u.get("ring", false); var lv: int = s.p.skill.get(k, 0); var c := b.position.x + 65
					nine("inset" if SK != "b" else "slot", Rect2(c - 24, b.position.y + 10, 48, 48)); ic(u.i, Vector2(c, b.position.y + 34), 2)
					txt(c, b.position.y + 65, u.n, GOLD if not rg else Color("d39bff"), 1, 12)
					if u.get("name", false): nine("tag", Rect2(c - 54, b.position.y - 7, 108, 17)); txt(c, b.position.y - 2, "이름을 아는 사람", Color("7fe0d0"), 1, 9)
					if rg: # 반지의 제안
						cv.draw_rect(b.grow(-2), Color(.66, .36, .95, .55 + .25 * sin(clock * 4)), false, 1); nine("tag", Rect2(c - 50, b.position.y - 7, 100, 17)); txt(c, b.position.y - 2, "반지의 제안", Color("d39bff"), 1, 9)
						var l1 := bal(u.d, 118, 9); var l2 := bal(u.b, 118, 9); var yy := b.position.y + 81
						for t in l1: txt(c, yy, t, INK, 1, 9); yy += 12
						yy += 2
						for t in l2: txt(c, yy, t, Color("f08a7a"), 1, 9); yy += 12
						continue
					if D.SKILL.has(k): txt(c, b.position.y + 81, "새 기술" if lv == 0 else "%d단계 > %d단계" % [lv, lv + 1], GRN, 1, 9)
					var ls := bal(u.d, 114); var y := b.position.y + (97 if D.SKILL.has(k) else 88)
					for j in ls.size(): txt(c, y + j * 13, ls[j], INK, 1, 11 if ls.size() < 3 else 9)
			"stairs":
				var room: int = s.mons.filter(func(m): return m.st == "hunt").size()
				var up: bool = s.mode == "story"; var out: bool = up and s.depth >= ST.LAST
				var tt := "아래에서 찬 바람이 올라온다. 내려가면 다시 올라올 수 없다."
				if out: tt = "계단 끝에서 바깥 빛이 새어 든다."
				elif room: tt = "괴물이 쫓아온다! 지금 %s 따돌릴 수 있다." % ("올라가면" if up else "내려가면")
				elif up: tt = "위쪽 공기가 조금 더 맑다. 올라가면 다시 내려올 수 없다."
				ask("올라가는 계단" if up else "내려가는 계단", "stairs_up" if up else "stairs", tt, W.ink if room == 0 or out else W.bad, [["밖으로 나간다" if out else ("지하 %d층으로 " % (s.floor_no() + (-1 if up else 1)) + ("올라간다" if up else "내려간다")), 0, true], ["아직 둘러본다", 1, true]])
			"trinket":
				var a: Dictionary = D.TRINK[q.s]; var b: Dictionary = D.TRINK[s.p.tr]
				ask(a.n, a.i, "%s. 지금 찬 %s: %s." % [a.d, b.n, b.d], W.ink, [["바꿔 찬다", 0, true], ["그냥 판다 (동전 8)", 1, true]])
			"read": ask(q.n, q.pic, q.t, W.ink, [[q.b, 0, true]])
			"spoil":
				var u: Array = D.SPOIL[q.s]; var sk: Dictionary = D.SKILL[u[1]]; var fn: String = D.MON[q.s].n
				var r := win(424, 190, fn + "에게서", false); txt(UV.x / 2, r.position.y + 20, "하나만 가져갈 수 있다. 죽어도 남는다.", W.dim, 1)
				for i in 2:
					var b := Rect2(r.position + Vector2(13 + i * 201, 38), Vector2(197, 140)); btn(b, "pick", i); var c := b.position.x + 98
					nine("inset", Rect2(c - 24, b.position.y + 10, 48, 48))
					if i == 0: ic(sk.i, Vector2(c, b.position.y + 34), 2)
					else: ic("ring", Vector2(c, b.position.y + 34), 2, Color(.6, .9, .85))
					txt(c, b.position.y + 65, u[i * 2], GOLD, 1, 12); txt(c, b.position.y + 82, "새 기술: " + sk.n if i == 0 else "늘 켜져 있음", GRN, 1, 9)
					var ls := bal(sk.d if i == 0 else u[3], 176, 9); for j in ls.size(): txt(c, b.position.y + 96 + j * 12, ls[j], INK, 1, 9)
					if i == 0: txt(c, b.position.y + 124, "반지 무게 +1", Color("d39bff"), 1, 9)
			"event":
				var e: Dictionary = D.EVENT[q.s]; var o := []
				for i in e.o.size(): o.append([e.o[i][0], i, s.can(i)])
				ask(e.n, e.get("pic", q.s) if q.s != "fire" else "fire%d" % (int(clock * 5) % 2), e.t, W.ink, o)
			"shop":
				var r := win(460, 196, "비밀 상점"); scene(Rect2(r.position + Vector2(12, 20), Vector2(112, 118)), "shop")
				var ls := cut("나가면 두 번 다시 못 만날 걸세.", 110)
				for j in ls.size(): txt(r.position.x + 68, r.position.y + 146 + j * 15, ls[j], W.dim, 1)
				var x := r.position.x + 134; txt(x, r.position.y + 25, "이번 판 동전으로만 살 수 있다", W.dim); ic("coin", Vector2(r.end.x - 44, r.position.y + 30)); txt(r.end.x - 14, r.position.y + 25, str(s.p.coin), W.hi, 2, 12)
				for i in q.items.size():
					var it: Array = q.items[i]; var sold: bool = it.size() > 4; var can: bool = not sold and s.p.coin >= it[3]
					var b := Rect2(x + i % 2 * 158, r.position.y + 42 + i / 2 * 54, 155, 51); btn(b, "pick", i, can); nine("slot" if can else "off", Rect2(b.position + Vector2(6, 8), Vector2(34, 34))); ic(it[2], b.position + Vector2(23, 25), 1, Color.WHITE if not sold else Color(.35, .33, .38))
					var nl: PackedStringArray = it[1].split(" ("); var nc: Color = INK if can else (DIM if SK != "b" else Color("3d2d1b"))
					txt(b.position.x + 46, b.position.y + 11, nl[0], nc)
					if nl.size() > 1: txt(b.end.x - 9, b.end.y - 16, nl[1].trim_suffix(")"), GRN if can else nc, 2, 9)
					if sold: txt(b.end.x - 9, b.end.y - 17, "팔렸다", DIM, 2, 9)
					else: ic("coin", Vector2(b.position.x + 53, b.end.y - 12), 1, Color.WHITE if can else Color(.5, .48, .5)); txt(b.position.x + 64, b.end.y - 18, str(it[3]), GOLD if can else Color("e07a68"), 0, 12)
				tbtn(Rect2(x, r.end.y - 41, 313, 29), "떠난다", "pick", -1)
	elif pop == "map": d_map()
	elif pop == "menu":
		var r := win(236, 194, "잠시 멈춤", true)
		txt(UV.x / 2, r.position.y + 22, "%d턴째 · 지금 끝나면 %s %d" % [s.turn, cn(), s.credit()], W.dim, 1, 9)
		var y := r.position.y + 42
		for a in [["계속하기", "pop", "", true], ["저장하고 나가기", "title", true, false], ["이번 판 포기하기", "giveup", null, false]]: tbtn(Rect2(r.position.x + 14, y, 208, 32), a[0], a[1], a[2], true, a[3]); y += 36
		sbtn(Rect2(r.position.x + 14, y, 102, 28), "sfx"); sbtn(Rect2(r.position.x + 120, y, 102, 28), "bgm")
	elif pop == "info": d_info()
func d_map() -> void:
	var r := win(470, 222, "", true); var q := Rect2(r.position + Vector2(12, 12), Vector2(312, 198)); nine("inset", q)
	var a := Vector2i(99, 99); var b := Vector2i(-1, -1)
	for i in s.W * s.W: if s.seen[i]: var v := Vector2i(i % s.W, i / s.W); a = a.min(v); b = b.max(v)
	for k in s.rnd.get("sense", {}): var rq: Rect2i = s.du.rooms[k].r; a = a.min(rq.position); b = b.max(rq.end)
	var n := b - a + Vector2i.ONE; var z := clampi(int(minf(300.0 / n.x, 186.0 / n.y)), 3, 7); var o := (q.get_center() - Vector2(n) * z / 2).round() - Vector2(a) * z
	for i in s.W * s.W: if s.seen[i]: rc(o.x + i % s.W * z, o.y + i / s.W * z, z, z, mcol(i))
	for i in s.W * s.W:
		if not s.seen[i]: continue
		var c := o + (Vector2(i % s.W, i / s.W) + Vector2(.5, .5)) * z
		if s.grid[i] == 6: gly("stair", c, GOLD)
		elif s.grid[i] == 5: rc(c.x - 2, c.y - 2, 5, 5, Color("7fb0ea"))
		elif mpoi(i): rc(c.x - 3, c.y - 3, 6, 6, Color.BLACK); rc(c.x - 2, c.y - 2, 4, 4, Color("9fe070"))
	for k in s.rnd.get("sense", {}): # 아직 안 가 본 방의 낌새
		if s.been.has(k) or k >= s.du.rooms.size(): continue
		var rq: Rect2i = s.du.rooms[k].r; var c := o + Vector2(rq.get_center()) * z; var tx0: String = s.rnd.sense[k]; var w0 := tw(tx0, 9) + 8; c.x = clampf(c.x, q.position.x + w0 / 2 + 3, q.end.x - w0 / 2 - 3); c.y = clampf(c.y, q.position.y + 9, q.end.y - 9)
		rc(c.x - w0 / 2, c.y - 7, w0, 13, Color(.10, .08, .14, .92)); cv.draw_rect(Rect2(c.x - w0 / 2, c.y - 7, w0, 13).abs(), Color("8a6fb0"), false, 1); txt(c.x, c.y - 5, tx0, Color("d9c4f2"), 1, 9)
	for m in s.mons: if s.sees(Vector2i(m.x, m.y)): var c := o + (Vector2(m.x, m.y) + Vector2(.5, .5)) * z; rc(c.x - 3, c.y - 3, 6, 6, Color.BLACK); rc(c.x - 2, c.y - 2, 4, 4, Color("ff5a48"))
	var hc: Dictionary = PX.CHARS[hero_look()]; var h := o + (Vector2(s.p.x, s.p.y) + Vector2(.5, .5)) * z + Vector2(0, roundf(sin(clock * 5)))
	cv.draw_texture_rect_region(tx["c_" + hero_look()], Rect2((h - Vector2(10, 12)).round(), Vector2(20, 17)), Rect2(hc.cx - 10, hc.top, 20, 17)) # 내 얼굴이 내 자리
	var x := q.end.x + 14; var y := r.position.y + 16; txt(x, y + 4, "지하 %d층" % s.floor_no(), W.hi, 0, 12); y += 34
	for k in 5:
		var c := Vector2(x + 6, y + 6)
		match k:
			0: cv.draw_texture_rect_region(tx["c_" + hero_look()], Rect2(c - Vector2(10, 9), Vector2(20, 17)), Rect2(hc.cx - 10, hc.top, 20, 17))
			1: gly("stair", c, GOLD)
			_: rc(c.x - 3, c.y - 3, 7, 7, Color.BLACK); rc(c.x - 2, c.y - 2, 5, 5, [Color("9fe070"), Color("c08048"), Color("ff5a48")][k - 2])
		txt(x + 22, y + 1, ["나", "올라가는 계단" if s.mode == "story" else "내려가는 계단", "살펴볼 곳", "문", "괴물"][k], W.ink); y += 21
	txt(x, r.end.y - 30, "가 본 곳을 누르면", W.dim, 0, 9); txt(x, r.end.y - 18, "알아서 걸어가요", W.dim, 0, 9)
func d_info() -> void:
	var r := win(484, 224, "내 가방", true); var x := r.position.x + 14; var y := r.position.y + 22; var p: Dictionary = s.p
	nine("inset", Rect2(x, y, 82, 92)); rc(x + 23, y + 78, 36, 5, Color(0, 0, 0, .5)); chr(hero_look(), Vector2(x + 41, y + 82), 2, [0, 1, 2, 1][int(clock * 3) % 4])
	for k in 2: # 무기, 갑옷
		var yy := y + k * 47; var have: bool = (p.wep if k == 0 else p.arm) > 0
		nine("slot" if have else "off", Rect2(x + 88, yy, 40, 40)); ic(("w_%d" % p.wep if k == 0 else "a_%d" % p.arm) if have else ["i_atk", "i_def"][k], Vector2(x + 108, yy + 20), 1, Color.WHITE if have else Color(.26, .24, .3))
		txt(x + 134, yy + 5, ["무기", "갑옷"][k], W.dim, 0, 9); txt(x + 134, yy + 19, D.WEP[p.wep][0] if k == 0 else D.ARM[p.arm][0], W.ink)
	y += 100
	var rows := [["공격", str(roundi(s.atk())), "i_atk"], ["방어", str(s.dfn()), "i_def"], ["쓰러뜨린 적", str(s.kills), ""], ["반지 무게", str(s.p.w), ""], ["생명력", "%d/%d" % [p.hp, p.mhp], ""], ["경험", "%d/%d" % [p.xp, s.need()], ""]]
	for i in rows.size():
		var c := Rect2(x + i % 2 * 104, y + i / 2 * 30, 100, 27); nine("inset", c); txt(c.position.x + 8, c.position.y + 8, rows[i][0], W.dim, 0, 9); var big: bool = tw(rows[i][0], 9) + tw(rows[i][1], 12) < 78; txt(c.end.x - 8, c.position.y + 8, rows[i][1], W.ink, 2, 12 if big else 9)
	var x2 := x + 220; var lst := []; var y0 := r.position.y + 44
	for k in 3: tbtn(Rect2(x2 + k * 70, r.position.y + 13, 67, 26), ["소지품", "기술", "수첩"][k], "tab", k, true, info_tab == k)
	if info_tab == 0:
		if p.tr != "": lst.append([D.TRINK[p.tr].i, D.TRINK[p.tr].n, D.TRINK[p.tr].d])
		for k in p.scr: lst.append([D.SCROLL[k].i, D.SCROLL[k].n, D.SCROLL[k].d])
	elif info_tab == 2:
		for k in s.nt: lst.append([NI, D.NOTE[k][0], D.NOTE[k][s.nt[k]]])
	else:
		if D.WEP[p.wep][3] != "": lst.append(["w_%d" % p.wep, D.WEP[p.wep][0], D.WEP[p.wep][3]])
		for k in p.skill: lst.append([D.SKILL[k].i, "%s %d단계" % [D.SKILL[k].n, p.skill[k]] if not D.SKILL[k].has("foe") else D.SKILL[k].n, D.SKILL[k].d])
		for k in p.tt: lst.append([D.TRAIT[k].i, D.TRAIT[k].n, D.TRAIT[k].d if not D.TRAIT[k].has("b") or fmod(clock, 4) < 2.2 else "대가: " + D.TRAIT[k].b])
		for k in p.buff: lst.append([D.BUFF[k].i, "%s (%d턴)" % [D.BUFF[k].n, p.buff[k]], D.BUFF[k].d])
	for i in 5: # 다섯 줄까지. 넘치면 급한 것(걸린 효과)이 뒤라서 앞을 줄인다
		var q := Rect2(x2, y0 + i * 34, 32, 32)
		if i >= lst.size(): nine("off", q, .6); continue
		var a: Array = lst[i] if lst.size() <= 5 else lst[(int(clock / 3.5) * 5) % (ceili(lst.size() / 5.0) * 5) + i] if (int(clock / 3.5) * 5) % (ceili(lst.size() / 5.0) * 5) + i < lst.size() else []
		if a.is_empty(): nine("off", q, .6); continue
		nine("slot", q); ic(a[0], q.get_center()); txt(x2 + 39, q.position.y + 3, a[1], W.hi, 0, 12); txt(x2 + 39, q.position.y + 19, cutw(a[2], r.end.x - 12 - x2 - 39, 9), W.ink, 0, 9)
	if lst.is_empty(): txt(x2 + 40, y0 + 4, ["아직 주운 물건이 없다.", "아직 배운 기술이 없다.", "되새긴 줄이 없다."][info_tab], W.dim); txt(x2 + 40, y0 + 18, ["상자와 풀숲을 살펴보자.", "레벨이 오르면 고를 수 있다.", "죽고 나면 수첩에 한 줄씩 적힌다."][info_tab], W.dim, 0, 9)

# ------------------------------------------------ 첫 화면·죽음·제단
var glow: ImageTexture; var glow_k := Vector2.ZERO
func backdrop() -> void: # 모닥불만 켜진 어두운 복도. 던전과 같은 크기로 그린다
	cv.draw_rect(Rect2(Vector2.ZERO, UV), Color("07060b")); cv.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE / US)
	var gy := VS.y - 64; var c := Vector2(floorf(VS.x * .27), gy + 30)
	for x in int(VS.x / 16) + 1:
		for y in 4: tile(x * 7 % 2 if y < 3 or x % 7 != 3 else 6, 1, Vector2(x * 16, gy - 64 + y * 16))
		for y in 4: tile((x * 5 + y * 3) % 2 if (x * 7 + y * 5) % 11 else 3, 0, Vector2(x * 16, gy + y * 16))
	wobj("fire%d" % (int(clock * 5) % 2), c - Vector2(8, 8)); wobj("chest", Vector2(c.x - 62, gy + 2)); wobj("bones", Vector2(c.x + 46, gy + 38))
	if s == null: s = Sim.new(); s.p = {arm=0, wep=0}
	d_px({k="hero", p=Vector2.ZERO, dir=3, an="idle", at=0.0, sh=0.0, fz=0}, c + Vector2(-34, -7), 0, Color.WHITE)
	for q in [["bat", c.x + 70, gy - 6, 2], ["slime", c.x - 90, gy + 32, 0]]:
		var kp: Dictionary = PX.CHARS["m_" + q[0]]; cv.draw_texture_rect_region(tx["c_m_" + q[0]], Rect2(Vector2(q[1], q[2]) + Vector2(8 - kp.cx * PS, 15 - kp.foot * PS), Vector2(kp.w, kp.h) * PS), Rect2([0, 1, 2, 1][int(clock * 3) % 4] * kp.w, q[3] * kp.h, kp.w, kp.h))
	if glow_k != VS:
		glow_k = VS; var im := Image.create(int(VS.x / 2) + 1, int(VS.y / 2) + 1, false, Image.FORMAT_RGBA8)
		for y in im.get_height():
			for x in im.get_width():
				var p := Vector2(x * 2 + 1, y * 2 + 1); var l := maxf(0, 1.0 - (p - c).length() / 104); var t := 0.0
				for k in range(3, int(VS.x / 16) + 1, 7): t = maxf(t, .5 - p.distance_to(Vector2(k * 16 + 8, gy - 9)) / 70)
				l = maxf(l, t); im.set_pixel(x, y, Color(.30 * l, .10 * l, .03 * l + .012, clampf(.97 - pow(l, 1.35) * 1.12, 0, .97)).blend(Color(1, .42, .10, pow(l, 1.5) * .34)))
		glow = ImageTexture.create_from_image(im)
	cv.draw_texture_rect(glow, Rect2(Vector2.ZERO, glow.get_size() * 2), false, Color(1, 1, 1, 1.0 - .03 * (1 + sin(clock * 7))))
	cv.draw_set_transform(Vector2.ZERO)
func logo(x: float, y: float) -> void:
	var put := func(q: Vector2, w: String, sz: int, gap: float, hi: Color, lo: Color, o: int) -> void:
		for pass_ in 3:
			var xx := q.x
			for ch in w:
				if pass_ == 0:
					for a in range(-1, 2):
						for b in range(-1, 4): cv.draw_string(fnt[12], Vector2(xx + a * o, q.y + b * o), ch, 0, -1, sz, Color("1d0c0d"))
				else: cv.draw_string(fnt[12], Vector2(xx, q.y + (o if pass_ == 1 else 0)), ch, 0, -1, sz, lo if pass_ == 1 else hi)
				xx += sz + gap
	put.call(Vector2(x, y - 14), "던전에서", 24, 3.0, Color("d9c9a8"), Color("7d6a50"), 1)
	put.call(Vector2(x, y + 28), "살아남는", 36, 4.0, Color("f0c060"), Color("9a6028"), 2); put.call(Vector2(x + 174, y + 28), "법", 36, 4.0, Color("f0c060"), Color("9a6028"), 2)
	ic("ring", Vector2(x + 132, y - 24), 2)
func cn() -> String: return "남은 경험" if mode == "story" else "크레딧" # 모드마다 다르게 부르는 이름
func d_title() -> void:
	backdrop(); logo(UL + 34, 60)
	var x := UV.x - UR - 232; var y := floorf(UV.y / 2) - 104; var so: Dictionary = meta.story
	for k in 2:
		var r := Rect2(x, y, 204, 74); nine("tag" if k == 0 and SK != "c" else "btn", r); hits.append([r, "mode", ["story", "free"][k]])
		nine("slot", Rect2(x + 10, y + 14, 46, 46)); ic(["ring", "i_atk"][k], Vector2(x + 33, y + 37), 2 if k == 0 else 1.5)
		txt(x + 66, y + 14, ["스토리 모드", "일반 모드"][k], W.tag if k == 0 else INK, 0, 12)
		var l1: String = "버려진 모험가의 이야기" if k == 0 else "끝없이 내려가며 버티기"; var l2 := ""
		if k == 0 and so.intro: l2 = "옛 동료 %d / 5 · 죽음 %d번" % [so.slain.size(), so.deaths] if not so.clear else "끝까지 봤다 · 죽음 %d번" % so.deaths
		if k == 1 and meta.runs: l2 = "최고 %d턴 · 지하 %d층" % [meta.best, meta.deep]
		txt(x + 66, y + 35, l1, Color("c9bba6"), 0, 9); txt(x + 66, y + 50, l2, GOLD, 0, 9); y += 82
	tbtn(Rect2(x, y, 76, 32), "하는 법", "help"); sbtn(Rect2(x + 80, y, 62, 32), "sfx"); sbtn(Rect2(x + 146, y, 58, 32), "bgm")
	txt(UL + 10, UV.y - 16, "v" + str(ProjectSettings.get_setting("application/config/version")), Color("5e566a"), 0, 9)
func sbtn(r: Rect2, k: String) -> void: # 소리 켜고 끄기
	var on: bool = snd.on[k]; btn(r, k); mid(r, {"sfx": "효과음", "bgm": "음악"}[k] + (" 켬" if on else " 끔"), INK if on else DIM, 9)
func d_mode() -> void:
	backdrop(); var st: bool = mode == "story"; logo(UL + 34, 60)
	if st and md.intro:
		txt(UL + 36, 110, "죽음 %d번" % md.deaths + (" · " + md.title if md.title != "" else ""), Color("b5a994")) # 옛 동료 다섯: 쓰러뜨리면 얼굴이 흐려진다
		for k in 5:
			var f: String = ST.FOES.values()[k]; var c: Dictionary = PX.CHARS["m_" + f]; var q := Rect2(UL + 36 + k * 30, 128, 27, 27); var dn: bool = f in md.slain; var kn: bool = f in md.met or dn
			nine("slot" if not dn else "off", q); cv.draw_texture_rect_region(tx["c_m_" + f], Rect2(q.position + Vector2(4, 4), Vector2(19, 19)), Rect2(c.cx - 10, c.top, 19, 19), Color(.32, .3, .36) if dn else (Color.WHITE if kn else Color(.12, .1, .16)))
			if dn: gly("x", q.get_center(), RED)
		if md.clear: # 본 결말
			for i in 3: var ek: String = ["ending", "ending_true", "ending_dark"][i]; txt(UL + 36, 164 + i * 14, ["이름표", "다녀왔습니다", "아무도 모르는 사람"][i] if md.ends.has(ek) else "??? - " + ["가온을 넘어선다", "세 사람을 모두 찾고, 반지를 가볍게", "반지를 아주 무겁게"][i], GOLD if md.ends.has(ek) else DIM, 0, 9)
	elif md.runs: txt(UL + 36, 110, "최고 %d턴 · 지하 %d층" % [md.best, md.deep], Color("b5a994"))
	var a := []
	if has_run(): a.append(["이어하기", "cont"])
	if st:
		if not has_run():
			if stoned(): a.append(["석상에서 (지하 %d층)" % stoned(), "new", "stone"])
			a.append(["이야기 시작" if not md.intro else ("다시 오른다" if md.slain.size() >= 5 else ("다시 일어난다" if not stoned() else "맨 아래부터 (지하 %d층)" % ST.LAST)), "new"])
		if md.intro: a.append(["몸에 남은 경험", "altar"]); if meta.note.size(): a.append(["살아남는 법", "note"])
		if md.intro: a.append(["인트로 다시 보기", "intro"]); a.append(["처음부터 다시" if sure == "" else "정말요? 기록이 지워져요", "reset"])
	else: a.append(["새로 시작", "new"]); a.append(["각오: " + (D.VOW[meta.vow][0] if meta.vow != "" else "없음"), "vow"]); a.append(["부활 제단", "altar"]); if meta.note.size(): a.append(["살아남는 법", "note"])
	a.append(["뒤로", "title"])
	var h := 34 if a.size() > 6 else (38 if a.size() > 4 else 43); var y := floorf((UV.y - a.size() * h) / 2); var bx := UV.x - UR - 206
	for i in a.size():
		var r := Rect2(bx, y, 176, h - 6); tbtn(r, a[i][0], a[i][1], a[i][2] if a[i].size() > 2 else null, true, i == 0); y += h
		if a[i][1] == "note": txt(r.end.x - 20, r.get_center().y - 5, "%d/%d" % [meta.note.size(), D.NOTE.size()], GOLD, 2, 9)
		if a[i][1] == "altar": ic("i_soul", Vector2(r.end.x - 32, r.get_center().y - 1)); txt(r.end.x - 20, r.get_center().y - 5, str(md.cred), BLU, 0, 12)
func dust(c: Color) -> void:
	cv.draw_rect(Rect2(Vector2.ZERO, UV), W.bg)
	for i in 46: rc((i * 97) % int(UV.x), roundf(fposmod((i * 61) - clock * (4 + i % 5), UV.y)), 1 + i % 2, 1 + i % 2, Color(c, .10 + .08 * (i % 3)))
func d_dead() -> void:
	dust(Color(.8, .28, .22)); var cx := floorf(UV.x / 2); var y := floorf(UV.y / 2) - 116; var big: bool = last.won and mode == "story"
	var sub: String = ("끝까지 버텼다" if mode == "free" else "%d번 죽고, %d턴 만에 나왔다" % [md.deaths, md.turns]) if last.won else ("원인: " + last.why if mode == "free" else ["...속닥... 일어나라, 약한 자여.", "...속닥... 죽음은 너를 붙잡지 못한다.", "...속닥... 아직 끝나지 않았다.", "...속닥... 조금은 나아졌구나."][md.deaths % 4])
	if D.PAT.has(last.who) and not last.won and (mode == "free" or md.lose.get(last.who, 0) >= 2): sub = ("" if mode == "free" else "...속닥... ") + D.PAT[last.who].tip # 두 번 지면 반지가 귀띔한다
	txt(cx, y, ("쓰러졌다" if mode == "free" else "또 한 번 죽었다") if not last.won else "살아 나왔다", RED if not last.won else GOLD, 1, 12, 2); txt(cx, y + 29, sub, DIM, 1); y += 50
	# 왼쪽: 마지막 다섯 턴과 수첩
	var r := Rect2(cx - 256, y, 268, 118); nine("win", r); txt(r.position.x + 14, r.position.y + 11, "마지막 다섯 턴", W.hi, 0, 12)
	for i: int in last.five.size():
		var a: Array = last.five[i]; var yy: float = r.position.y + 29 + i * 16; var end: bool = a[3] <= 0
		if end: rc(r.position.x + 9, yy - 3, 250, 15, Color(.7, .1, .1, .22))
		txt(r.position.x + 14, yy, "%d턴" % a[0], W.dim, 0, 9); txt(r.position.x + 58, yy, cutw(a[1], 62, 9), W.ink, 0, 9)
		var sum := {}
		for h in a[2]: sum[h[0]] = sum.get(h[0], 0) + h[1]
		var l := []
		for k in sum: l.append("%s -%d" % [k, sum[k]] if sum[k] > 0 else k + " 버팀")
		txt(r.position.x + 122, yy, cutw(", ".join(l), 98, 9), Color("f08a7a") if l.size() else W.dim, 0, 9)
		txt(r.end.x - 14, yy, "생명 %d" % a[3], RED if end else W.dim, 2, 9)
	var q := Rect2(cx - 256, y + 122, 268, 60); nine("win", q)
	if last.notes.size():
		var n: Array = last.notes[int((clock - pop_t) / 3.0) % last.notes.size()]; var u: Array = D.NOTE[n[0]]; ic(NI, q.position + Vector2(24, 30), 1)
		txt(q.position.x + 44, q.position.y + 9, ("수첩에 새 줄을 적었다" if n[1] == 1 else "수첩의 줄에 밑줄을 그었다") + (" (%d줄)" % last.notes.size() if last.notes.size() > 1 else ""), W.dim, 0, 9)
		txt(q.position.x + 44, q.position.y + 23, u[0], W.hi, 0, 12); if n[1] > 1: rc(q.position.x + 44, q.position.y + 36, tw(u[0], 12), 1, RED)
		txt(q.position.x + 44, q.position.y + 41, u[n[1]], W.ink, 0, 9)
	else: ic(NI, q.position + Vector2(24, 30), 1, Color(.5, .48, .5)); txt(q.position.x + 44, q.position.y + 25, "이번에는 새로 적을 것이 없었다.", W.dim)
	# 오른쪽: 결과와 단추
	var x := cx + 20; var w := 236.0; r = Rect2(x, y, w, 62); nine("win", r)
	for i in 4: # 두 칸씩
		var c := Vector2(x + 14 + i % 2 * 108, y + 9 + i / 2 * 15); txt(c.x, c.y, ["버틴 시간", "깊이", "레벨", "쓰러뜨림"][i], W.dim, 0, 9); txt(c.x + 100, c.y - 1, ["%d턴" % last.turn, "지하 %d층" % last.deep, str(last.lv), str(last.kills)][i], W.ink, 2, 11)
	ic("i_soul", Vector2(x + 20, y + 47)); txt(x + 32, y + 42, ("크레딧" if mode == "free" else "남은 경험") + " +%d" % last.cred, W.blu, 0, 11); txt(x + w - 14, y + 42, "반지 무게 %d" % last.w0 + (" > %d" % md.weight if md.weight != last.w0 else ""), Color("c39be8"), 2, 9)
	if last.rec: nine("tag", Rect2(r.end.x - 74, y - 17, 66, 18)); mid(Rect2(r.end.x - 74, y - 17, 66, 18), "새 기록!", W.tag, 12)
	y += 66
	if big: tbtn(Rect2(x, y, w, 40), "첫 화면", "title", true); return
	if not last.won: # 다음의 나에게 하나 남긴다
		txt(x + 2, y, "다음의 나에게" if last.gave == "" else D.GIFT[last.gave][1], W.dim if last.gave == "" else W.good, 0, 9); y += 12
		for i in 3:
			var gk: String = D.GIFT.keys()[i]; var on: bool = gk != "weak" or last.who != ""; tbtn(Rect2(x + i * 79, y, 77, 25), D.GIFT[gk][0], "gift", gk, on, last.gave == gk)
		y += 29
	if mode == "story" and stoned(): tbtn(Rect2(x, y, 140, 36), "석상에서 (지하 %d층)" % stoned(), "new", "stone", true, true); tbtn(Rect2(x + 143, y, 93, 36), "맨 아래부터", "new")
	else: tbtn(Rect2(x, y, w, 36), "바로 다시 시작" if mode == "free" else "다시 일어난다", "new", null, true, true)
	y += 39
	for a in [["부활 제단" if mode == "free" else "남은 경험", "altar", null, 82], ["수첩", "note", null, 74], ["나가기", "title", true, 74]]: tbtn(Rect2(x, y, a[3], 36), a[0], a[1], a[2]); x += a[3] + 3
static func s_j(w: String) -> String: return Sim._j(w, "을", "를")
func d_vow() -> void: # 각오 고르기
	dust(Color(.9, .4, .3)); var r := Rect2(floorf(UV.x / 2) - 258, floorf(UV.y / 2) - 112, 516, 232); nine("win", r); var t := Rect2(UV.x / 2 - 66, r.position.y - 9, 132, 22); nine("tag", t); mid(t, "각오", W.tag, 12)
	txt(r.position.x + 14, r.position.y + 14, "하나를 걸고 시작한다. 크레딧이 1.5배, 기록은 따로 남는다.", W.dim, 0, 9)
	var ks: Array = D.VOW.keys()
	for i in ks.size():
		var u: Array = D.VOW[ks[i]]; var on: bool = meta.vow == ks[i]; var c := Rect2(r.position + Vector2(12 + i % 2 * 247, 28 + i / 2 * 33), Vector2(245, 31)); nine("btn" if on else "inset", c); hits.append([c, "vset", ks[i]])
		if on: cv.draw_rect(c.grow(-2), Color(GOLD, .8), false, 1)
		ic(u[1], c.position + Vector2(18, 15), .8); txt(c.position.x + 36, c.position.y + 3, u[0], GOLD if on else W.ink, 0, 12); txt(c.position.x + 36, c.position.y + 18, u[2], INK if on else W.dim, 0, 9)
		var vb: Array = meta.vows.get(ks[i], [0, 0]); if vb[0] > 0: txt(c.end.x - 10, c.position.y + 5, "지하 %d층" % vb[0], W.good, 2, 9)
	tbtn(Rect2(r.end.x - 132, r.end.y - 37, 120, 28), "돌아가기", "title", true, true, true); txt(r.position.x + 14, r.end.y - 27, "다시 누르면 내려놓는다", W.dim, 0, 9)
func d_people(r: Rect2) -> void: # 앞선 짐꾼 셋, 옛 동료 다섯, 소문
	var y := r.position.y + 28
	for i in 3:
		var k: String = D.PORTER.keys()[i]; var u: Array = D.PORTER[k]; var n: int = meta.trace.get(k, 0); var c := Rect2(r.position.x + 12, y + i * 33, 245, 31); nine("inset" if n else "off", c)
		txt(c.position.x + 12, c.position.y + 3, u[0] if n > 1 else "이름 모를 짐꾼", W.hi if n else DIM, 0, 12); txt(c.end.x - 10, c.position.y + 4, "%d/5" % n, W.dim, 2, 9)
		txt(c.position.x + 12, c.position.y + 18, cutw(u[2][n - 1] if n and n < 5 else (u[3] if n else "아직 흔적을 못 찾았다"), 222, 9), W.good if n >= 5 else W.dim, 0, 9)
	var so: Dictionary = meta.story
	for i in 5:
		var f: String = ST.FOES.values()[i]; var n: int = so.hint.get(f, 0); var c := Rect2(r.position.x + 259, y + i * 33, 245, 31); var kn: bool = f in so.met or f in so.slain; nine("inset" if n or kn else "off", c)
		txt(c.position.x + 12, c.position.y + 3, D.MON[f].n if kn or n else "?", W.hi if kn or n else DIM, 0, 12); txt(c.end.x - 10, c.position.y + 4, "넘어섰다" if f in so.slain else "흔적 %d/3" % n, W.dim, 2, 9)
		var bo: String = so.boon.get(f, ""); var t: String = "" if bo == "" else (D.SKILL[D.SPOIL[f][1]].n + s_j(D.SKILL[D.SPOIL[f][1]].n) + " 얻었다" if bo == "wep" else D.SPOIL[f][3])
		if t == "": t = D.HINT[f][3] if n >= 3 else ("%d번 졌다" % so.lose[f] if so.lose.has(f) else ("" if not (n or kn) else "흔적을 셋 모으면 싸움이 쉬워진다"))
		txt(c.position.x + 12, c.position.y + 18, cutw(t, 222, 9), W.good if bo != "" or n >= 3 else W.dim, 0, 9)
	var c2 := Rect2(r.position.x + 12, y + 99, 245, 64); nine("inset", c2); var dn: int = so.deaths; txt(c2.position.x + 12, c2.position.y + 7, "소문", W.hi, 0, 12); txt(c2.end.x - 10, c2.position.y + 8, "죽음 %d번" % dn, W.dim, 2, 9)
	var cur := "아직 아무도 나를 모른다"; var nx := ""
	for q in D.RUMOR:
		if dn >= q[0]: cur = q[1]
		elif nx == "": nx = "다음 소문은 %d번째 죽음에" % q[0]
	txt(c2.position.x + 12, c2.position.y + 25, cutw(cur, 222, 9), W.ink, 0, 9); txt(c2.position.x + 12, c2.position.y + 42, nx, W.dim, 0, 9)
func cutw(t: String, w: float, k: int) -> String: # 칸을 넘으면 줄인다
	if tw(t, k) <= w: return t
	while t != "" and tw(t + "..", k) > w: t = t.substr(0, t.length() - 1)
	return t + ".."
func d_note() -> void: # 살아남는 법 수첩: 세 줄까지 되새긴다
	dust(Color(.9, .7, .3)); var r := Rect2(floorf(UV.x / 2) - 258, floorf(UV.y / 2) - 112, 516, 232); nine("win", r)
	var t := Rect2(UV.x / 2 - 66, r.position.y - 9, 132, 22); nine("tag", t); mid(t, "살아남는 법", W.tag, 12)
	var full := clock - nfull < 1.2
	txt(r.position.x + 14, r.position.y + 14, "%d줄을 골라 되새긴다. 다음 판부터 몸이 기억한다." % pickmax() if npage < 4 else ["던전과 물건이 서로 부딪치면 일이 생긴다.", "모닥불에 내려놓은 유품이 사연을 들려준다.", "모닥불에 내려놓은 유품이 사연을 들려준다.", "앞서 간 사람과, 두고 간 사람."][npage - 4], W.dim, 0, 9); txt(r.end.x - 14, r.position.y + 13, "되새긴 줄 %d/%d" % [meta.pick.size(), pickmax()] if npage < 4 else "모은 기록 %d/100" % records(), RED if full else W.hi, 2)
	var all: Array = D.NOTE.keys(); var ks: Array = all.filter(func(k): return meta.note.has(k)) + all.filter(func(k): return not meta.note.has(k))
	if npage == 4:
		var mk2: Array = D.MIX.keys()
		for i in mk2.size():
			var c := Rect2(r.position + Vector2(12 + i % 2 * 247, 28 + i / 2 * 33), Vector2(245, 31)); var have: bool = meta.mix.has(mk2[i]); nine("inset" if have else "off", c)
			txt(c.position.x + 12, c.position.y + (3 if have else 11), D.MIX[mk2[i]][0] if have else "? + ?", W.hi if have else DIM, 0, 12)
			if have: txt(c.position.x + 12, c.position.y + 18, D.MIX[mk2[i]][1], W.dim, 0, 9)
	if npage in [5, 6]:
		var rl: Array = D.SCROLL.keys().filter(func(k): return D.SCROLL[k].has("relic")).slice((npage - 5) * 10, (npage - 4) * 10)
		for i in rl.size():
			var c := Rect2(r.position + Vector2(12 + i % 2 * 247, 28 + i / 2 * 33), Vector2(245, 31)); var have: bool = meta.relic.has(rl[i]); var u: Dictionary = D.SCROLL[rl[i]]; nine("inset" if have else "off", c)
			if not have: txt(c.position.x + 12, c.position.y + 11, "?", DIM, 0, 12); continue
			ic(u.i, c.position + Vector2(17, 15), .8); txt(c.position.x + 33, c.position.y + 3, u.n, W.hi, 0, 12); hits.append([c, "nread", rl[i]]); txt(c.position.x + 33, c.position.y + 18, cutw(u.s, 204, 9), W.dim, 0, 9)
	if npage == 7: d_people(r)
	if nread != "" and npage in [5, 6]: # 사연 전체
		var u: Dictionary = D.SCROLL[nread]; var ls := bal(u.s, 290); var b := Rect2(floorf(UV.x / 2) - 170, r.position.y + 60, 340, 44 + ls.size() * 16); hits.append([Rect2(Vector2.ZERO, UV), "nread", ""]); cv.draw_rect(Rect2(Vector2.ZERO, UV), Color(0, 0, 0, .6)); nine("win", b); txt(UV.x / 2, b.position.y + 13, u.n, W.hi, 1, 12)
		for j in ls.size(): txt(UV.x / 2, b.position.y + 32 + j * 16, ls[j], W.ink, 1)
		return
	for i in 10:
		if npage * 10 + i >= ks.size(): break
		var k: String = ks[npage * 10 + i]; var u: Array = D.NOTE[k]; var n: int = mini(2, meta.note.get(k, 0)); var on: bool = k in meta.pick
		var c := Rect2(r.position + Vector2(12 + i % 2 * 247, 28 + i / 2 * 33), Vector2(245, 31))
		if n == 0: nine("off", c); txt(c.position.x + 12, c.position.y + 11, "?", DIM, 0, 12); txt(c.position.x + 28, c.position.y + 11, u[3], Color("6c6474"), 0, 9); continue
		nine("btn" if on else "inset", c); hits.append([c, "npick", k])
		if on: cv.draw_rect(c.grow(-2), Color(GOLD, .8), false, 1)
		txt(c.position.x + 12, c.position.y + 3, u[0], GOLD if on else W.ink, 0, 12); if n > 1: rc(c.position.x + 12, c.position.y + 15, tw(u[0], 12), 1, RED)
		txt(c.position.x + 12, c.position.y + 18, u[n], INK if on else W.dim, 0, 9)
	var y := r.end.y - 37
	for k in 8: tbtn(Rect2(r.position.x + 12 + k * 28 + maxi(0, k - 4) * 8, y, 27 if k < 4 else 35, 28), ["1", "2", "3", "4", "섞기", "유품", "유품", "사람"][k], "npage", k, true, npage == k)
	txt(UV.x / 2 + 82, y + 10, "적힌 줄 %d/%d" % [meta.note.size(), ks.size()] if npage < 4 else ["섞기 %d/10" % meta.mix.size(), "유품 %d/20" % meta.relic.size(), "유품 %d/20" % meta.relic.size(), ""][npage - 4], W.dim, 1); tbtn(Rect2(r.end.x - 106, y, 94, 28), "돌아가기", "nclose", null, true, true)
func d_altar() -> void:
	dust(Color(.35, .5, .9)); var r := Rect2(floorf(UV.x / 2) - 254, floorf(UV.y / 2) - 112, 508, 234); nine("win", r)
	var t := Rect2(r.position.x + 206, r.position.y - 9, 96, 22); nine("tag", t); mid(t, "부활 제단" if mode == "free" else "남은 경험", W.tag, 12)
	var x := r.position.x + 14; var y := r.position.y + 15; txt(x, y, "몸에 새기는 힘", W.hi, 0, 12); y += 17
	for k in D.PASSIVE:
		var u: Dictionary = D.PASSIVE[k]; var l := int(md.pas.get(k, 0)); var mx: bool = l >= u.c.size()
		nine("inset", Rect2(x, y, 268, 26)); ic(u.i, Vector2(x + 16, y + 13), .8); txt(x + 32, y + 2, u.n, W.ink, 0, 12); txt(x + 32, y + 15, u.d, W.dim, 0, 9)
		for i in u.c.size(): rc(x + 166 + i * 9, y + 10, 7, 7, Color("050409")); rc(x + 167 + i * 9, y + 11, 5, 5, Color("e8b04c") if i < l else Color("3a3344"))
		cost(Rect2(x + 216, y + 2, 49, 23), "끝" if mx else str(u.c[l]), "pas", k, not mx and md.cred >= u.c[l], mx); y += 28 if y < r.position.y + 100 else 27
	x += 280; y = r.position.y + 15; txt(x, y, "챙겨 갈 물건", W.hi, 0, 12); ic("i_soul", Vector2(r.end.x - 48, y + 5)); txt(r.end.x - 15, y, str(md.cred), W.blu, 2, 12); y += 17
	for k in D.START:
		var u: Dictionary = D.START[k]; var own: bool = md.start == k
		nine("inset", Rect2(x, y, 200, 20)); ic(u.i, Vector2(x + 14, y + 11), .7); txt(x + 28, y + 6, u.n, W.ink)
		if own: txt(x + 191, y + 6, "챙겼다", W.good, 2, 12)
		else: cost(Rect2(x + 149, y, 49, 20), str(u.c), "sitem", k, md.start == "" and md.cred >= u.c)
		y += 22
	y = r.end.y - 41; tbtn(Rect2(x, y, 98, 33), "뒤로", "title", true); tbtn(Rect2(x + 102, y, 98, 33), "이어하기" if has_run() else ("새로 시작" if mode == "free" else "다시 일어난다"), "cont" if has_run() else "new", "stone" if mode == "story" and stoned() else null, true, true)
func cost(r: Rect2, t: String, n: String, v, on: bool, done := false) -> void:
	btn(r, n, v, on)
	if done: mid(r, t, DIM if SK != "b" else Color("3d2d1b"), 9); return
	ic("i_soul", r.position + Vector2(14, r.size.y / 2 - 1), 1, Color.WHITE if on else Color(.42, .42, .48)); txt(r.end.x - 9, r.get_center().y - 5, t, INK if on else (DIM if SK != "b" else Color("3d2d1b")), 2)
func d_help() -> void:
	dust(Color(.8, .6, .3)); var r := Rect2(floorf(UV.x / 2) - 254, floorf(UV.y / 2) - 112, 508, 234); nine("win", r)
	var t := Rect2(r.position.x + 204, r.position.y - 9, 100, 22); nine("tag", t); mid(t, "하는 법", W.tag, 12)
	var a := [["i_foot", "한 번 움직이면 적도 한 번", "가 본 곳을 누르면 알아서 걸어가요."], ["i_atk", "적 쪽으로 움직이면 공격", "공격 단추를 눌러도 돼요. 마주친 다음 턴부터 한 대씩 주고받아요."], ["i_dark", "잠든 괴물은 z", "피해 가거나 먼저 때리세요. 문을 지나 도망치면 놓치기도 해요."], ["spike1", "가시는 3턴마다", "붉은 테두리가 뜨면 밟지 마세요."], ["shop", "금 간 벽은 부서져요", "비밀 상점이 숨어 있기도 해요."], ["i_soul", "오래 버틸수록 크레딧", "동전은 그 판에서만, 크레딧은 부활 제단에서 써요."]]
	if hpage == 1: a = [["trap_fire", "불길과 독안개", "번지는 동안 물러서세요. 괴물도 다치니 끌어들여도 좋아요."], ["trap_web", "거미줄", "몇 턴 동안 못 걸어요. 공격은 할 수 있어요."], ["ice0", "얼음 바닥", "밟으면 막힐 때까지 쭉 미끄러져요. 둘레로 돌아갈 수 있어요."], ["i_bomb", "붉은 칸은 곧 터져요", "도토리 심지에 불이 붙으면 한 칸 떨어지세요. 다른 괴물도 휘말려요."], ["chest", "들썩이는 상자", "가끔 혼자 움직이는 상자는 괴물이에요. 이기면 장비가 나와요."], ["t_clover", "장신구는 하나만", "차고만 있으면 늘 효과가 있어요. 소모품은 네 개까지 들 수 있어요."]]
	for i in a.size():
		var c := Rect2(r.position + Vector2(13 + i / 3 * 242, 22 + i % 3 * 56), Vector2(239, 53)); nine("inset", c); ic(a[i][0], c.position + Vector2(23, 26)); txt(c.position.x + 44, c.position.y + 8, a[i][1], W.hi, 0, 12)
		var ls := bal(a[i][2], 186, 9); for j in ls.size(): txt(c.position.x + 44, c.position.y + 24 + j * 12, ls[j], W.ink, 0, 9)
	tbtn(Rect2(UV.x / 2 - 164, r.end.y - 41, 160, 30), "함정과 물건" if hpage == 0 else "앞으로", "hpage", 1 - hpage); tbtn(Rect2(UV.x / 2 + 4, r.end.y - 41, 160, 30), "돌아가기", "title", null, true, true)
