extends SceneTree
# 자동 플레이를 영상으로: 몬스터와 옛 동료 싸움
const Bot := preload("res://bot.gd")
var m
func _init() -> void: go()
func wait_scene() -> void:
	while m.anim(): await process_frame
func play(depth: int, key: String, secs: int) -> void:
	for sd in range(1, 80):
		m.s = m.Sim.new(); m.s.new_run(sd, {mode="story", pas={hp=5, atk=3, def=2, mp=4}, slain=["thief", "archer", "guard", "mage"].filter(func(f): return m.ST.FOES.find_key(f) < depth), met=m.ST.FOES.values()}); m.s.depth = depth
		m.s.p.skill = {"fire": 2, "frost": 1, "smash": 1}; m.s.p.mhp = 90; m.s.p.hp = 90; m.s.p.mmp = 30; m.s.p.mp = 30; m.s.p.lv = 6; m.s.enter_floor()
		var ok := false
		for z in 900:
			if m.s.dead: break
			var near: Array = m.s.seen_mons(4)
			if near.any(func(q): return q.k == key and q.st == "hunt"): ok = true; break
			Bot.step(m.s)
		if ok and m.s.p.hp > 40: break
	m.s.ev.clear(); m.s.pend = {}; m._enter(); var t0: float = m.clock; var idle: float = m.clock
	while m.clock - t0 < secs and not m.s.dead:
		await process_frame
		if m.anim(): continue
		if m.cutx.on(): m.cutx.end(); continue
		if m.s.pend.get("k", "") == "scene": m.s.choose(0); m.s.ev.clear(); break
		if m.s.seen_mons(6).any(func(q): return q.st == "hunt"): idle = m.clock
		elif m.clock - idle > .7: break
		for z in 3: await process_frame
		Bot.step(m.s); m.play_events()
func go() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_mode("story"); m.md.revived = true
	for q in [[3, "slime", 5], [3, "rat", 5], [5, "bat", 5], [5, "shroom", 6], [7, "skel", 6], [2, "thief", 6], [6, "guard", 6], [8, "mage", 7], [10, "leader", 9]]: await play(q[0], q[1], q[2])
	quit()
