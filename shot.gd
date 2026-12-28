extends SceneTree
# 화면 찍기(개발용)
const Bot := preload("res://bot.gd")
var m; var n := 0
func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	run()
func snap(name: String) -> void:
	RenderingServer.render_loop_enabled = true  # --fixed-fps 필요
	for i in (3 if name.begins_with("anim") else 16): await process_frame # 안개가 걷힐 때까지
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
func story() -> void: # 인트로 모든 줄을 한 장씩 + 스토리 화면들
	var c = m.cutx; m.set_mode("story"); m.scr = "scene"
	for n in ["intro", "first_death", "ending"]:
		c.start(n, func(): pass); m.scr = "scene"; var sum := 0.0
		for k in c.l.size():
			sum += c.dur(); RenderingServer.render_loop_enabled = false
			while c.t < c.dur() - .62: await process_frame
			RenderingServer.render_loop_enabled = true
			for z in 2: await process_frame
			root.get_texture().get_image().save_png("res://shots/s_%s_%03d.png" % [n, k])
			if k < c.l.size() - 1: c.next()
		print(n, " 길이 ", sum, "초"); c.id = ""
	m.meta.story.merge({intro=true, deaths=12, slain=["thief", "archer"], met=["thief", "archer", "guard"], cred=4, best=1432}, true); m.md = m.meta.story
	m.scr = "title"; await snap("40_modes"); m.scr = "mode"; await snap("41_story_menu")
	for q in [["thief", 2], ["mage", 8], ["leader", 10]]:
		for sd in range(1, 40):
			m.s = m.Sim.new(); m.s.new_run(sd, {mode="story", pas={hp=5, atk=3, def=2, mp=4}, slain=["thief", "archer", "guard", "mage"].filter(func(f): return m.ST.FOES.find_key(f) < q[1]), met=[]}); m.s.depth = q[1]; m.s.p.skill = {"fire": 2, "frost": 1}; m.s.p.hp = 60; m.s.p.mhp = 60; m.s.enter_floor(); m.scr = "play"
			for z in 1500:
				if m.s.dead or m.s.pend.get("k", "") == "scene": break
				Bot.step(m.s)
			if m.s.pend.get("k", "") == "scene": break
		m.s.ev.clear(); m._enter(); await process_frame; await process_frame; m.cutx.t = 5; await snap("42_meet_" + q[0]); m.cutx.t = 5; m.cutx.end()
		for z in 200:
			if m.s.dead or not m.s.zone.is_empty() or m.s.pend.get("k", "") == "scene": break
			Bot.step(m.s)
		m.s.ev.clear(); m.sync(); m.cutx.id = ""; m.tl = []; m.tend = 0
		await snap("43_fight_" + q[0])
	m.set_mode("free")
func run() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m)
	for a in OS.get_cmdline_user_args(): if a.begins_with("skin="): m.SK = a.substr(5)
	await process_frame
	m.meta = {cred=9, pas={hp=2, atk=1}, start="", best=512, deep=4, runs=4, story=m.STORY0.duplicate(true)}
	m.md = m.meta
	if "stouch" in OS.get_cmdline_user_args(): await story_touch(); await ending(); quit(); return
	if "only" in OS.get_cmdline_user_args(): await story(); quit(); return
	await snap("01_title")
	m.scr = "altar"; await snap("02_altar"); m.scr = "help"; await snap("03_help")
	find(func(s): return s.turn == 3); await snap("04_start")
	find(func(s): return s.pend.get("k", "") == "event"); await snap("05_event")
	find(func(s): return s.pend.get("k", "") == "level" and s.p.skill.size() > 0); await snap("06_level")
	var n := 0
	for kd in ["library", "store", "grass", "shrine", "treasure", "camp", "pillar", "event"]:
		n += 1
		find(func(s): return s.pend.is_empty() and s.du.rooms.any(func(r): return r.k == kd and r.r.has_point(s.pv())) and s.objs.values().size() > 0 and s.turn > n * 12)
		await snap("1%d_%s" % [n, kd])
	find(func(s): return s.pend.is_empty() and s.depth > 1 and s.seen_mons(4).size() > 1); await snap("20_fight")
	var sp = m.s.p; sp.hp = 9; sp.pot = 2; sp.mp = 3; sp.skill = {"fire": 2, "frost": 1, "smash": 1}; sp.cd = 5; sp.coin = 128; sp.lv = 12; sp.buff = {"atk": 28, "poison": 5, "dark": 12, "def": 104}; m.sync()
	for q in m.s.mons: if m.s.sees(Vector2i(q.x, q.y)): q.boss = true; q.hp = int(q.hp * .4); m.act[q.id].hp = q.hp; m.act[q.id].boss = true; break
	m.add_log("독이 온몸에 퍼진다.", m.RED); m.add_log("해골 병사가 문을 부수고 들어왔다!", m.INK); await snap("27_danger"); m.pop = "info"; await snap("28_info"); m.pop = "menu"; await snap("29_menu"); m.pop = ""
	find(func(s): return s.pend.get("k", "") == "stairs"); await snap("21_stairs"); m.s.pend = {}; m.pop = "map"; await snap("22_map"); m.pop = "info"; await snap("25_info"); m.pop = ""
	find(func(s): return s.pend.get("k", "") == "shop"); m.s.p.coin = maxi(m.s.p.coin, 24); await snap("23_shop")
	find(func(s): return s.pend.is_empty() and s.grid[s.ix(s.p.x, s.p.y)] == 2 and s.turn > 40); await snap("26_door")
	find(func(s): return s.turn > 150); m.s.dead = true; m.s.killer = "생쥐"; m.finish(); await snap("24_dead")
	for k in 6: # 무작위 층 여섯 개 전체 모습
		m.s = m.Sim.new(); m.s.seed_ = 900 + k; m.s.rng.seed = k; m.s.new_run(900 + k, m.meta); m.s.depth = 1 + k * 2; m.s.enter_floor(); m.s.seen.fill(0)
		for i in m.s.W * m.s.W:
			if m.s.grid[i]: for d in [0, 1, -1, m.s.W, -m.s.W, m.s.W + 1, m.s.W - 1, -m.s.W + 1, -m.s.W - 1]: m.s.seen[i + d] = 1
		m._enter(); m.pop = "map"; await snap("30_map%d" % k)
	m.pop = ""
	if "story" in OS.get_cmdline_user_args(): await story()
	if "touch" in OS.get_cmdline_user_args(): await touch()
	quit()
func finger(p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = 0; e.position = p * m.US; e.pressed = down; m._input(e)
func hit(n: String, v = null) -> bool:
	for h in m.hits: if h[1] == n and (v == null or h[2] == v): finger(h[0].get_center(), true); await process_frame; finger(h[0].get_center(), false); return true
	return false
func wait_f(n: int) -> void:
	RenderingServer.render_loop_enabled = true
	for i in n: await process_frame
func touch() -> void:
	m.scr = "title"; await wait_f(3)
	await hit("mode", "free"); await wait_f(3); print("새로 시작 ", await hit("new"), " ", m.scr)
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
			var k: int = Bot.goal(m.s)
			for w in 4: if not m.s.mon_at(m.s.pv() + m.s.DIRS[w]).is_empty(): k = w
			await hit("dir", maxi(k, 0)); tr += 1
		if tr >= 25 and not same and m.s.pend.is_empty() and not m.anim():
			same = true
			m.save_run()
			var b4 := [m.s.turn, m.s.pv(), m.s.p.hp, m.s.mons.size(), m.s.objs.size(), m.s.rng.state]
			await hit("pop", "menu"); await wait_f(3); await hit("title"); await wait_f(3)
			print("저장 후 첫 화면 ", m.scr, " 이어하기 ", await hit("cont"))
			print("이어하기 같은가 ", b4 == [m.s.turn, m.s.pv(), m.s.p.hp, m.s.mons.size(), m.s.objs.size(), m.s.rng.state])
	await story_touch()
	print("끝 화면 ", m.scr, " 기록 ", m.last, " 크레딧 ", m.meta.cred)

func story_touch() -> void: # 손가락으로 스토리: 인트로 → 던전 → 죽음 → 부활 → 다시 던전
	m.meta.story = m.STORY0.duplicate(true); m.set_mode("story"); m.kill_run(); m.scr = "title"; await wait_f(3)
	await hit("mode", "story"); await wait_f(3); print("스토리 고르기 ", m.scr, " ", await hit("new"), " ", m.scr, " ", m.cutx.id)
	await wait_f(20)
	for k in 6: await hit("talk"); await wait_f(12)
	print("누르며 넘기기 ", m.cutx.i, "번째 줄"); await hit("skip"); await wait_f(5); print("인트로 뒤 ", m.scr, " 지하 ", m.s.floor_no(), "층 모드 ", m.s.mode)
	for life in (1 if "stouch" in OS.get_cmdline_user_args() else 3):
		for i in 9000:
			await wait_f(1)
			if m.scr != "play": break
			if m.cutx.on(): await hit("skip"); continue
			if m.anim(): continue
			if m.s.pend.get("k", "") == "scene": continue
			if not m.s.pend.is_empty():
				await hit("pick", -1 if m.s.pend.k == "shop" else (0 if m.s.can(0) else m.s.Dlast()))
				continue
			var g: int = Bot.goal(m.s)
			for w in 4: if not m.s.mon_at(m.s.pv() + m.s.DIRS[w]).is_empty(): g = w
			await hit("dir", maxi(g, 0) if g >= 0 else 4)
		var ln := "%d번째 죽음 %s %s" % [life + 1, m.scr, m.cutx.id]
		if m.cutx.on(): await wait_f(10); await hit("skip"); await wait_f(3)
		print(ln, " -> ", m.scr, " 턴 ", m.last.turn, " 지하 ", m.last.deep, "층 동료 ", m.md.slain, " 죽음 ", m.md.deaths, " 경험 ", m.md.cred)
		await hit("altar"); await wait_f(3); var a: String = m.scr; await hit("cont") if m.has_run() else await hit("new"); await wait_f(3); print("  제단 ", a, " 다시 ", m.scr)
	await hit("pop", "menu"); await wait_f(3); await hit("title"); await wait_f(3); print("나가기 ", m.scr, " 이어하기 ", await hit("cont"), " ", m.scr, " ", m.s.mode)
	m.save_run(); m.set_mode("free"); print("일반 기록은 그대로 ", m.md.runs, " ", m.has_run(), " 스토리 저장 ", m.has_run("story"))
func ending() -> void: # 대장 층 저장·이어하기, 출구, 결말
	m.set_mode("story"); m.s = m.Sim.new(); m.s.new_run(7, {mode="story", slain=["thief", "archer", "guard", "mage"], met=[]}); m.s.depth = 10; m.s.enter_floor(); m._enter()
	var f = m.s.mons.filter(func(q): return q.foe); print("대장 ", f.size(), " ", f[0].k, " 막힘 ", m.s.foe_key()); var b4 := [m.s.pv(), m.s.mons.size(), m.s.grid]; m.save_run(); m.load_run(); print("대장 층 이어하기 ", b4 == [m.s.pv(), m.s.mons.size(), m.s.grid], " ", m.s.mode, " ", m.s.slain)
	m.s.p.x = f[0].x; m.s.p.y = f[0].y; f = m.s.mons.filter(func(q): return q.foe)[0]; m.s._hurt(f, 9999, false); m.s.choose(0); m.s.pend = {k="stairs"}; m.s.choose(0); print("나감 ", m.s.won)
	for z in 90: await wait_f(1)
	print("결말 ", m.scr, " ", m.cutx.id); await hit("skip"); await wait_f(4); print(m.scr); await snap("45_end"); await hit("title"); await wait_f(3); await snap("46_clear"); print(m.scr, " 동료 ", m.md.slain, " 완주 ", m.md.clear)
	for d in range(1, 11): for sd in 60: # 스토리 층마다 동료와 석상이 반드시 놓이는가
		var q = m.Sim.new(); q.new_run(sd * 31, {mode="story"}); q.depth = d; q.enter_floor()
		if (d % 2 == 0) != q.mons.any(func(z): return z.foe) or (d == 1 and not "idol" in q.du.block.values()): print("빠짐 ", d, " ", sd)
