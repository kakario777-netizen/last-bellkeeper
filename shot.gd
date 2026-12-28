extends SceneTree
# 화면 찍기(개발용)
const Bot := preload("res://bot.gd")
var m; var n := 0
func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	run()
func snap(name: String) -> void:
	RenderingServer.render_loop_enabled = true  # --fixed-fps 필요
	await process_frame; await process_frame
	root.get_texture().get_image().save_png("res://shots/%s.png" % name)
	RenderingServer.render_loop_enabled = false
func until(seedn: int, cond: Callable, lim := 3000) -> bool:
	m.s = m.Sim.new(); m.s.new_run(seedn, m.meta); m.scr = "play"
	for i in lim:
		if m.s.dead: return false
		if cond.call(m.s): m.s.ev.clear(); m._enter(); return true
		Bot.step(m.s)
	return false
func find(cond: Callable) -> void:
	for sd in range(1, 60): if until(sd, cond): return
	print("못 찾음")
func run() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m)
	await process_frame
	m.meta = {cred=9, pas={hp=2, atk=1}, start="", best=512, far=341, runs=4}
	await snap("01_title")
	m.scr = "altar"; await snap("02_altar"); m.scr = "help"; await snap("03_help")
	find(func(s): return s.turn == 3); m.add_log("등불 하나 들고, 맨몸으로 길에 섰다.", m.INK); await snap("04_start")
	find(func(s): return s.pend.get("k", "") == "event"); await snap("05_event")
	find(func(s): return s.pend.get("k", "") == "level" and s.p.skill.size() > 0); await snap("06_level")
	for z in 5:
		if z == 4: m.meta.pas = {hp=5, atk=3, def=2, mp=4}; m.meta.start = "fire"
		find(func(s): return s.zone[s.ix(s.p.x, s.p.y)] == z and s.pend.is_empty() and s.seen_mons(3).size() > 0 and s.p.skill.size() > 1 and s.p.hp > 9)
		await snap("1%d_zone" % z)
	m.meta.start = ""; find(func(s): return s.pend.is_empty() and s.seen_mons(2).any(func(q): return q.k == "boss")); await snap("20_boss")
	m.pop = "info"; await snap("21_info"); m.pop = "menu"; await snap("22_menu"); m.pop = ""
	# 상점
	find(func(s): return s.far > 60 and s.pend.is_empty())
	for i in m.s.objs:
		if m.s.objs[i].k == "shop": var q: Vector2i = m.s.pos(i); m.s.p.x = q.x; m.s.p.y = q.y; m.s.p.coin = 31; m.s._step(); break
	m.s.ev.clear(); m.sync(); await snap("23_shop")
	find(func(s): return s.far > 150); m.s.dead = true; m.s.killer = "묘지기 왕"; m.finish(); await snap("24_dead")
	await demo()
	if "touch" in OS.get_cmdline_user_args(): await touch()
	quit()
func demo_at(s) -> int:
	for i in range(8, 180):
		var q := func(k): return s.pos(s.order[k])
		if range(1, 9).all(func(d): return q.call(i + d) == q.call(i) + Vector2i(d, 0)): return i
	return -1
func demo() -> void: # 무대 하나를 차려 놓고 기술을 차례로 보여 준다
	m.meta.pas = {}
	m.s = m.Sim.new(); var s = m.s
	var at := -1
	for sd in range(1, 60):
		if at >= 0: break
		s.new_run(sd, m.meta)
		at = demo_at(s)
	s.mons.clear(); s.objs.clear()
	var a: Vector2i = s.pos(s.order[at]); s.p.x = a.x; s.p.y = a.y; s.p.dir = 3
	s.p.wep = 2; s.p.arm = 1; s.p.skill = {"fire": 2, "frost": 1, "smash": 1}; s.p.mmp = 20; s.p.mp = 20; s.p.hp = 40; s.p.mhp = 44; s.p.scr = ["bolt"]; s.p.lv = 3
	for k in [["skel", 4], ["zomb", 6], ["spid", 8]]:
		var c: Vector2i = s.pos(s.order[at + k[1]]); var q = s._mon(k[0], c, 30); q.hp = {"skel": 34, "zomb": 40, "spid": 44}[k[0]]; q.mhp = q.hp
	m._enter()
	var acts := [["go", 4], ["go", 3], ["go", 4], ["go", 3], ["skill", "smash"], ["skill", "fire"], ["go", 3], ["skill", "frost"], ["go", 3], ["skill", "fire"], ["go", 3], ["scr", 0], ["go", 3], ["go", 3]]
	var t := 0; var hold := 0
	while t < 170:
		if not m.anim() and hold <= 0 and acts.size():
			if not s.pend.is_empty(): break
			var x: Array = acts.pop_front(); hold = 7
			if x[0] == "go": m.go(x[1])
			else: m.tap(x[0], x[1])
		hold -= 1
		await snap("demo_%03d" % t); t += 1
func finger(p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = 0; e.position = p; e.pressed = down; m._input(e)
func hit(n: String, v = null) -> bool:
	for h in m.hits: if h[1] == n and (v == null or h[2] == v): finger(h[0].get_center(), true); await process_frame; finger(h[0].get_center(), false); return true
	return false
func wait_f(n: int) -> void:
	RenderingServer.render_loop_enabled = true
	for i in n: await process_frame
func touch() -> void:
	m.scr = "title"; await wait_f(3)
	print("새로 시작 ", await hit("new"), " ", m.scr)
	var tr := 0; var same := false
	for i in 6000:
		await wait_f(1)
		if m.scr != "play": break
		if m.anim(): continue
		if not m.s.pend.is_empty():
			var v := 0
			if m.s.pend.k == "shop": v = -1
			elif m.s.pend.k == "event" and not m.s.can(0): v = m.s.Dlast()
			await hit("pick", v)
		else:
			var k: int = m.s.main.get(m.s.ix(m.s.p.x, m.s.p.y), 0)
			await hit("dir", m.s.DIRS.find(m.s.pos(m.s.order[k + 1]) - m.s.pv())); tr += 1
		if tr == 25:
			tr += 1; await wait_f(20); m.save_run()
			var b4 := [m.s.turn, m.s.pv(), m.s.p.hp, m.s.mons.size(), m.s.objs.size(), m.s.rng.state]
			await hit("pop", "menu"); await wait_f(3); await hit("title"); await wait_f(3)
			print("저장 후 첫 화면 ", m.scr, " 이어하기 ", await hit("cont"))
			print("이어하기 같은가 ", b4 == [m.s.turn, m.s.pv(), m.s.p.hp, m.s.mons.size(), m.s.objs.size(), m.s.rng.state])
	print("끝 화면 ", m.scr, " 기록 ", m.last, " 크레딧 ", m.meta.cred)
