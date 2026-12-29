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
func bgs() -> void: # 새로 만든 배경 장면만
	var c = m.cutx; m.set_mode("story"); c.start("intro", func(): pass); m.scr = "scene"
	for k in c.l.size():
		var last: bool = k == c.l.size() - 1
		if c.bg in ["guild", "inn", "deep"]: c.t = c.dur() - 1.0; for n in c.a: c.a[n].x = c.a[n].tx; c.a[n].y = c.a[n].ty
		if c.bg in ["guild", "inn", "deep"]: c.bt = 2; c.ft = 2; await snap("anim_bg_%03d_%s" % [k, c.bg])
		if not last: c.next()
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
	for q in [["thief", 3], ["mage", 12], ["leader", 15]]:
		for sd in range(1, 40):
			m.s = m.Sim.new(); m.s.new_run(sd, {mode="story", pas={hp=5, atk=3, def=2, mp=4}, slain=["thief", "archer", "guard", "mage"].filter(func(f): return m.ST.FOES.find_key(f) < q[1]), met=[]}); m.s.depth = q[1]; m.s.p.skill = {"fire": 2, "frost": 1}; m.s.p.hp = 60; m.s.p.mhp = 60; m.s.enter_floor(); m.scr = "play"
			for z in 1500:
				if m.s.dead or m.s.pend.get("k", "") == "scene": break
				Bot.step(m.s)
			if m.s.pend.get("k", "") == "scene": break
		m.s.ev.clear(); m._enter(); await process_frame; await process_frame; m.cutx.t = 5; await snap("42_meet_" + q[0]); m.cutx.t = 5; m.cutx.end()
		for z in 200:
			if m.s.dead or m.s.zone.size() or m.s.pend.get("k", "") == "scene": break
			Bot.step(m.s)
		m.s.ev.clear(); m.sync(); m.cutx.id = ""; m.tl = []; m.tend = 0
		await snap("43_fight_" + q[0])
	m.set_mode("free")
func stage(sd: int, dep: int, foes: Array) -> bool: # 넓은 방 한가운데에 세워 놓고 찍는다
	m.s = m.Sim.new(); m.s.new_run(sd, m.meta); m.s.depth = dep; m.s.p.hp = 40; m.s.p.mhp = 46; m.s.p.lv = 9; m.s.p.skill = {"fire": 1, "frost": 1}; m.s.p.pot = 2; m.s.p.coin = 57; m.s.enter_floor(); m.scr = "play"
	for r in m.s.du.rooms:
		if r.r.size.x < 7 or r.r.size.y < 6: continue
		var c: Vector2i = r.r.get_center(); var fr := []
		for y in range(-2, 3): for x in range(-3, 4): if m.s.grid[m.s.ix(c.x + x, c.y + y)] == 1: fr.append(Vector2i(x, y))
		if fr.size() < 33: continue
		m.s.mons.clear(); for q in fr: m.s.objs.erase(m.s.ix(c.x + q.x, c.y + q.y))
		m.s.p.x = c.x; m.s.p.y = c.y
		for f in foes: var q: Dictionary = m.s._mon(f[0], c + f[1], false); q.st = "hunt"; q.met = true
		m.s.look(); m.s.ev.clear(); m._enter(); return true
	return false
func st(dep: int, foes: Array) -> void:
	for sd in range(1, 80): if stage(sd, dep, foes): return
	print("방 못 찾음")
func news() -> void: # 새 몬스터·함정·물건
	m.meta.note = {"rat": 2, "skel": 1, "spike": 1, "acorn": 3, "explore": 1, "edge": 1, "slime": 1}; m.meta.pick = ["rat", "skel"]
	m.meta.trace = {"tae": 3, "so": 5}; m.meta.relic = {"r_bell": true, "r_diary": true, "r_shoe": true}; m.meta.story.merge({hint={"thief": 3, "archer": 1}, boon={"thief": "wep"}, lose={"archer": 2}, slain=["thief"], met=["thief", "archer"], deaths=9}, true)
	m.scr = "note"; m.npage = 5; await snap("83_relic"); m.nread = "r_diary"; await snap("84_relic2"); m.nread = ""; m.npage = 7; await snap("85_people"); m.npage = 0; await snap("70_note"); m.npage = 4; await snap("71_note3"); m.npage = 0
	for w in ["free", "story"]:
		m.set_mode(w); m.s = m.Sim.new(); m.s.new_run(12, {mode=w, note=m.meta.note, pick=m.meta.pick})
		if w == "story": m.md.merge({intro=true, revived=true}, true)
		while not m.s.dead: Bot.step(m.s)
		m.finish(); await snap("72_dead_" + w); m.scr = "mode"; await snap("73_mode_" + w)
	m.set_mode("free")
	var V := func(x, y): return Vector2i(x, y)
	st(5, [["wisp", V.call(-2, -1)], ["frog", V.call(0, -2)], ["acorn", V.call(2, -1)], ["snail", V.call(2, 1)]]); m.s.p.tr = "candle"; m.s.p.scr = ["bomb", "smoke", "bread", "map"]; await snap("50_mobs1")
	st(7, [["shaman", V.call(-2, -1)], ["ghost", V.call(0, -2)], ["knight", V.call(1, 0)], ["mimic", V.call(2, 2)]]); m.s.p.tr = "thorn"; m.s.p.scr = ["bolt", "bomb"]; m.s.p.wep = 6; await snap("51_mobs2")
	st(6, [["skel", V.call(1, 0)]]); m.s.p.hp = 12; m.s.p.grit = 9.5; m.s.p.skill = {"smash": 1}; m.s.p.scr = ["bomb"]; m.sync(); await snap("74_gutbtn"); m.pop = "gut"; await snap("75_gut"); m.pop = "info"; m.info_tab = 2; m.s.nt = {"rat": 2, "skel": 1}; await snap("76_info3"); m.info_tab = 0; m.pop = ""
	st(6, [["shadow", V.call(2, 0)], ["runner", V.call(-2, 1)]]); for y in range(-2, 3): for x in range(-3, 1): m.s.haz[m.s.ix(m.s.p.x + x, m.s.p.y + y)] = {k="water", n=99}
	m.s.p.tt = {"back": true, "chip": true, "grudge": true, "five": true}; m.s.p.scr = ["bomb", "bread", "bolt", "map", "smoke"]; m.s.p.w = 7; await snap("78_water"); m.pop = "info"; m.info_tab = 1; await snap("79_traits"); m.info_tab = 0; m.pop = ""
	m.s.pend = {k="level", o=["fist", "attic", "grudge"]}; await snap("80_level"); m.s.pend = {k="level", o=["fire", "heart", "payback"]}; await snap("81_level")
	for e in ["scale", "doors", "notes", "party", "hurtman", "ringroom", "fire"]: m.s.pend = {k="event", s=e, c=0}; await snap("82_" + e)
	st(6, [["skel", V.call(2, 0)]]); m.s.p.skill = {"fire": 1, "frost": 1, "smash": 1, "steal": 1, "shot": 1, "brace": 1, "circle": 1}; m.s.p.scr = ["r_bell", "bomb"]; m.s.objs[m.s.ix(m.s.p.x - 2, m.s.p.y)] = {k="relic", s="r_shoe"}; m.s.objs[m.s.ix(m.s.p.x - 2, m.s.p.y + 1)] = {k="trace", s="tae"}; m.s.objs[m.s.ix(m.s.p.x - 1, m.s.p.y + 1)] = {k="hint", s="thief"}; m.s.skill("circle"); m.s.ev.clear(); m.sync(); await snap("86_skills")
	m.s.pend = {k="spoil", s="archer"}; await snap("87_spoil"); m.s.pend = {}; m.s.objs[m.s.ix(m.s.p.x, m.s.p.y)] = {k="trace", s="do"}; m.s.trace = {"do": 4}; m.s._step(); m.s.ev.clear(); await snap("88_trace"); m.s.pend = {}; m.s._effect(["relic", 1]); m.s.ev.clear(); await snap("89_story"); m.s.pend = {k="level", o=["shield", "hp", "blood"]}; await snap("90_name"); m.s.pend = {}
	var zi := 0
	for q in [[5, "bridge", "chain", "lampthief", "goblinking"], [9, "shields", "mask", "packrat", "facestone"], [13, "library", "bookworm", "mask", "threeshade"], [17, "dawn", "moth", "chain", "whisper"]]:
		st(q[0], [[q[2], V.call(-2, -1)], [q[3], V.call(2, 0)], [q[4], V.call(0, -2)]])
		m.s.p.wep = [0, 2, 0, 2][zi]; m.s.p.arm = [0, 0, 1, 1][zi]; m.s.mons[2].boss = true; m.sync(); zi += 1; await snap("91_zone_" + q[1])
	m.meta.vows = {"fist": [7, 900]}; m.meta.vow = "glass"; m.scr = "vow"; await snap("92_vow"); m.meta.vow = ""; m.scr = "altar"; await snap("93_altar"); m.set_mode("story"); m.md.clear = true; m.md.ends = {"ending": true}; m.md.title = "빨리 배우는 사람"; m.scr = "mode"; await snap("94_story_menu"); m.set_mode("free"); m.scr = "mode"; await snap("95_free_menu")
	for q in [[13, "rune"], [17, "light"], [6, "armor"]]:
		st(q[0], [["hollow", V.call(1, 1)]] if q[1] == "armor" else []); var i2 := 0
		for y in range(-2, 3): for x in range(-3, 4):
			if (x + y * 2) % 3 != 0 or (x == 0 and y == 0): continue
			i2 += 1; m.s.objs[m.s.ix(m.s.p.x + x, m.s.p.y + y)] = {"rune": {k="rune", c=i2 % 3}, "light": {k="light", n=10}, "armor": {k="trap", s="spike", seen=true, ph=0}}[q[1]]
		if q[1] == "armor": m.s.mons[0].st = "hollow"
		m.s.look(); m.sync(); await snap("96_" + q[1])
	for sd in range(1, 60): # 낭떠러지가 있는 층
		m.s = m.Sim.new(); m.s.new_run(sd, m.meta); m.s.depth = 5; m.s.enter_floor(); var hl: Array = range(m.s.W * m.s.W).filter(func(i): return m.s.grid[i] == 7)
		if hl.size() < 6: continue
		for i in hl: for d in [1, -1, m.s.W, -m.s.W]: if m.s.grid[i + d] == 1 and m.s.mon_at(m.s.pos(i + d)).is_empty(): m.s.p.x = (i + d) % m.s.W; m.s.p.y = (i + d) / m.s.W
		m.s.look(); m.s.ev.clear(); m._enter(); break
	await snap("97_hole"); m.pop = "map"; await snap("98_sense"); m.pop = ""
	st(6, []); m.s.ft = 205; await snap("77_hunter")
	st(4, [["acorn", V.call(1, 0)], ["rat", V.call(2, 0)]]); m.s.wait(); m.play_events(); await snap("52_fuse")
	st(4, [["slime", V.call(-2, 0)]]); var i := 0
	for t in ["dart", "rock", "curse", "warp", "web", "alarm", "pit", "fire", "gas"]: var q: Vector2i = m.s.pv() + Vector2i(-3 + i % 5, -2 + i / 5); i += 1; m.s.objs[m.s.ix(q.x, q.y)] = {k="trap", s=t, seen=true}
	for y in range(1, 3): for x in range(-1, 3): m.s.objs[m.s.ix(m.s.p.x + x, m.s.p.y + y)] = {k="ice"}
	await snap("53_traps")
	st(4, [["rat", V.call(1, 1)], ["shroom", V.call(-3, 0)]]); m.s._spread("fire", 2, 4); m.s.p.x += 3; m.s.look(); m.sync(); await snap("54_fire")
	st(4, [["rat", V.call(1, 1)]]); m.s._spread("gas", 2, 6); m.s.p.buff = {"poison": 3, "bind": 3}; await snap("55_gas")
	m.s.p.buff = {}; m.s.haz = {}; m.s.p.tr = "fang"; m.s.p.wep = 3; m.s.p.arm = 2; m.s.p.scr = ["bomb", "smoke", "bread", "map"]; m.pop = "info"; await snap("56_info"); m.info_tab = 1; m.s.p.buff = {"hide": 6}; await snap("57_info2"); m.info_tab = 0; m.pop = ""
	m.s.pend = {k="trinket", s="boots"}; await snap("58_trinket")
	for e in ["cat", "mirror", "anvil", "grave"]: m.s.pend = {k="event", s=e, c=0}; await snap("59_" + e)
	m.pop = "menu"; m.s.pend = {}; await snap("61_menu"); m.pop = ""; m.scr = "title"; await snap("62_title")
	m.scr = "help"; m.hpage = 1; await snap("60_help2")
func run() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m)
	for a in OS.get_cmdline_user_args(): if a.begins_with("skin="): m.SK = a.substr(5)
	await process_frame
	m.meta.merge({note={}, pick=[], mix={"gasfire": true, "icepush": true}, weight=0, gift={}, cred=9, pas={hp=2, atk=1}, start="", best=512, deep=4, runs=4, story=m.STORY0.duplicate(true)}, true)
	m.md = m.meta
	if "stouch" in OS.get_cmdline_user_args(): await story_touch(); await ending(); quit(); return
	if "pats" in OS.get_cmdline_user_args(): await pats(); quit(); return
	if "new" in OS.get_cmdline_user_args(): await news(); quit(); return
	if "bgs" in OS.get_cmdline_user_args(): await bgs(); quit(); return
	if "ends" in OS.get_cmdline_user_args():
		var c = m.cutx; m.set_mode("story")
		for n0 in ["ending_dark", "ending_true"]:
			c.start(n0, func(): pass); m.scr = "scene"
			for k in c.l.size():
				RenderingServer.render_loop_enabled = false
				while c.t < c.dur() - .62: await process_frame
				RenderingServer.render_loop_enabled = true
				for z in 2: await process_frame
				root.get_texture().get_image().save_png("res://shots/anim_e_%s_%02d.png" % [n0, k])
				if k < c.l.size() - 1: c.next()
		quit(); return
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
	m.set_mode("story"); m.s = m.Sim.new(); m.s.new_run(7, {mode="story", slain=["thief", "archer", "guard", "mage"], met=[]}); m.s.depth = 30; m.s.enter_floor(); m._enter()
	var f = m.s.mons.filter(func(q): return q.foe); print("대장 ", f.size(), " ", f[0].k, " 막힘 ", m.s.foe_key()); var b4 := [m.s.pv(), m.s.mons.size(), m.s.grid]; m.save_run(); m.load_run(); print("대장 층 이어하기 ", b4 == [m.s.pv(), m.s.mons.size(), m.s.grid], " ", m.s.mode, " ", m.s.slain)
	m.s.p.x = f[0].x; m.s.p.y = f[0].y; f = m.s.mons.filter(func(q): return q.foe)[0]; m.s._hurt(f, 9999, false); m.s.choose(0); m.s.pend = {k="stairs"}; m.s.choose(0); print("나감 ", m.s.won)
	for z in 90: await wait_f(1)
	print("결말 ", m.scr, " ", m.cutx.id); await hit("skip"); await wait_f(4); print(m.scr); await snap("45_end"); await hit("title"); await wait_f(3); await snap("46_clear"); print(m.scr, " 동료 ", m.md.slain, " 완주 ", m.md.clear)
	for d in range(1, 31): for sd in 20: # 스토리 층마다 동료와 석상이 반드시 놓이는가
		var q = m.Sim.new(); q.new_run(sd * 31, {mode="story"}); q.depth = d; q.enter_floor()
		if (d % 6 == 0) != q.mons.any(func(z): return z.foe) or (d % 6 == 3) != q.mons.any(func(z): return z.boss) or (d == 1 and not "idol" in q.du.block.values()): print("빠짐 ", d, " ", sd)
func pats() -> void: # 우두머리의 큰 공격과 석상
	var ks := {"thief": "dash", "archer": "line", "mage": "ring", "leader": "check", "threeshade": "three", "whisper": "plus"}
	for k in ks:
		st(6, []); var ok := false
		for rm in m.s.du.rooms:
			if rm.r.size.x >= 6 and rm.r.size.y >= 5: m.s.p.x = rm.r.position.x + 2; m.s.p.y = rm.r.position.y + 2; ok = true; break
		m.s.mons = []; m.s.objs = {}; var b: Dictionary = m.s._mon(k, m.s.pv() + Vector2i(2, 0), true); b.met = true; b.foe = k in ["thief", "archer", "mage", "leader"]; b.boss = not b.foe; b.st = "hunt"; b.hp = int(b.hp * .7)
		m.s.look(); print(k, " ", m.s._shape(b, ks[k])); m.sync(); m.play_events(); await snap("p_" + k)
		if k == "thief": m.s.zone = []; b.open = 2; await snap("p_open")
	m.set_mode("story"); m.md.intro = true; m.md.deaths = 5; m.md.slain = ["thief"]; m.md.met = ["thief"]; m.md.lose = {archer=2}; m.md.stone = {d=7, p={}}; m.scr = "mode"; await snap("p_mode")
