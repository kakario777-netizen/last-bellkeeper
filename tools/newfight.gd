extends SceneTree
# 새 괴물·함정 영상: 넓은 방에 세워 놓고 정해진 대로 움직인다
var m; var Bot := preload("res://bot.gd")
func _init() -> void: go()
func fr(n: int) -> void: for i in n: await process_frame
func stage(foes: Array, objs: Array, look: Dictionary) -> void:
	for sd in range(1, 200):
		m.s = m.Sim.new(); m.s.new_run(sd, m.meta); m.s.depth = look.get("d", 5); m.s.enter_floor(); var hitr := false
		for r in m.s.du.rooms:
			if r.r.size.x < 7 or r.r.size.y < 6: continue
			var c: Vector2i = r.r.get_center(); var fine := true
			for y in range(-2, 3): for x in range(-3, 4): if m.s.grid[m.s.ix(c.x + x, c.y + y)] != 1: fine = false
			if not fine: continue
			m.s.mons.clear(); m.s.objs.clear(); var p: Dictionary = m.s.p; p.x = c.x + look.get("x", 0); p.y = c.y + look.get("y", 0); p.mhp = 60; p.hp = 54; p.mmp = 20; p.mp = 20; p.lv = 7; p.atk = look.get("atk", 7); p.pot = 2; p.wep = look.get("w", 0); p.scr = look.get("s", []); p.tr = look.get("t", ""); p.skill = {"fire": 1, "frost": 1}
			for f in foes: var q: Dictionary = m.s._mon(f[0], c + Vector2i(f[1], f[2]), false); q.st = "hunt"; q.met = false
			for o in objs: m.s.objs[m.s.ix(c.x + o[0], c.y + o[1])] = o[2].duplicate()
			hitr = true; break
		if hitr: break
	m.s.look(); m.s.ev.clear(); m._enter(); await fr(26)
func acts(l: Array) -> void: # 0~3 이동, 4 대기, "s0" 가방, "b" 알아서
	for a in l:
		if m.s.dead or not m.s.pend.is_empty(): break
		if a is int: m.did(m.s.wait() if a == 4 else m.s.move(a))
		elif a == "b": Bot.step(m.s); m.play_events()
		elif a == "f": m.s.p.dir = 3; m.did(m.s.skill("fire"))
		else: m.did(m.s.scroll(int(a.substr(1))))
		await process_frame
		while m.anim(): await process_frame
		await fr(5)
	await fr(16)
func go() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_mode("free")
	m.scr = "title"; await fr(50); m.tap("mode", "free"); await fr(30)
	await stage([["slime", 3, 0], ["bat", 4, 1]], [[1, 0, {k="coin", v=5}], [0, 1, {k="chest", rich=false}]], {x=-1, atk=6, w=2, d=1}); await acts([3, 3, 3, 3, "b", "b", "b", "b", "b", "b"])
	await stage([["frog", 3, 0]], [], {atk=14}); await acts([4, 4, 3, 3, 3, 3, 3])
	await stage([["acorn", 2, 0], ["rat", 3, 0]], [], {}); await acts([4, 4, 2, 2, 4])
	await stage([["wisp", 2, 0]], [], {atk=9}); await acts(["b", "b", "b", "b", "b", "b", "b", "b"])
	await stage([["ghost", -3, -4]], [], {atk=12}); await acts([4, 4, 4, 4, "b", "b", "b", "b", "b"])
	await stage([["knight", 1, 0], ["shaman", 3, 1]], [], {w=3, d=4, atk=9}); await acts([3, 3, 3, 3, 3, 3])
	await stage([["snail", 3, 0]], [], {d=4}); await acts([4, 4, "f", 4, "f"])
	await stage([], [[1, 0, {k="chest", rich=false, mimic=true}]], {atk=16}); await fr(50); await acts([3, "b", "b", "b", "b", "b"])
	await stage([], [[-1, 0, {k="ice"}], [0, 0, {k="ice"}], [1, 0, {k="ice"}], [-1, 1, {k="ice"}], [0, 1, {k="ice"}], [1, 1, {k="ice"}], [3, -1, {k="trap", s="web", seen=true}]], {x=-2}); await acts([3, 3, 1, 1, 2, 2, 2, 2])
	await stage([["rat", 3, 0], ["skel", 3, 1]], [[0, 0, {k="trap", s="fire", seen=true}]], {x=-1}); await acts([3, 2, 2, 4, 4])
	await stage([["slime", 2, 0], ["rat", 2, 1], ["shroom", 3, 0]], [], {s=["bomb", "smoke"], d=2}); await acts(["s0", 4, "s0", 2, 2, 4])
	await stage([], [[1, 0, {k="trap", s="pit", seen=true}]], {d=3}); await acts([3]); await fr(30); quit()
