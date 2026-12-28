extends SceneTree
# 소리 시험: 화면째로 자동 플레이하며 어떤 소리가 몇 번 났는지, 없는 이름을 부르지 않는지
const Bot := preload("res://bot.gd")
func _init() -> void: go()
func go() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.save_meta(); var cnt := {}; var bad := {}
	for r in 14:
		m.set_mode("free" if r % 2 else "story"); m.s = m.Sim.new(); m.s.new_run(300 + r, {mode=m.mode, pas={hp=5, atk=3, def=2, mp=4}, slain=[], met=["thief", "archer", "guard", "mage", "leader"]}); m.s.depth = 1 + r % 8; m.s.enter_floor(); m.s.p.wep = r % 8; m.s.p.mhp = 200; m.s.p.hp = 200; m.s.p.scr = ["bomb", "bolt", "smoke", "bread"]; m.s.p.pot = 3; m.s.p.skill = {"fire": 1, "frost": 1, "smash": 1}; m._enter()
		for i in 260:
			if m.s.dead or m.s.won: break
			if m.cutx.on(): m.cutx.end()
			var sh: bool = m.s.pend.get("k", "") == "scene"
			Bot.step(m.s); m.play_events()
			while m.tl.size(): m.fire(m.tl.pop_front()[1])
			m.sync(); m.ambience(); m.snd.clock += .3
			for n in m.snd.log: cnt[n] = cnt.get(n, 0) + 1; if not m.snd.N.has(n) and n != "" and not n.begins_with("bgm"): bad[n] = 1
			m.snd.log.clear(); m.fxs.clear(); m.flo.clear()
	var no := []
	for n in m.snd.N: if not cnt.has(n): no.append(n)
	print("난 소리 ", cnt); print("한 번도 안 난 것 ", no); print("없는 이름 ", bad); quit()
