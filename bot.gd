extends SceneTree
# 자동 플레이 시험: godot --headless -s bot.gd -- 판수
const Sim := preload("res://sim.gd")
func _init() -> void:
	var n := 60
	var a := OS.get_cmdline_user_args()
	if a.size(): n = int(a[0])
	var metas := {"처음": {}, "강화 중간": {pas={hp=3, atk=1, def=1, mp=2, luck=1}, start="wep"}, "강화 끝": {pas={hp=5, atk=3, def=2, mp=4, luck=3}, start="fire"}}
	for name in metas:
		var ts := []; var fs := []; var cs := []; var lv := []; var ks := {}; var wins := 0; var len_ := 0; var shops := 0
		for i in n:
			var s := Sim.new()
			s.new_run(1000 + i, metas[name])
			len_ += s.order.size()
			for o in s.objs.values(): if o.k == "shop": shops += 1
			play(s)
			if s.won: wins += 1
			ts.append(s.turn); fs.append(s.far); cs.append(s.credit()); lv.append(s.p.lv); ks[s.killer] = ks.get(s.killer, 0) + 1
		ts.sort(); fs.sort(); cs.sort(); lv.sort()
		print("%s | 길이 %d 상점 %.1f | 턴 %d/%d/%d | 걸음 %d/%d/%d | 레벨 %d/%d | 크레딧 %d/%d/%d | 완주 %d | %s" % [name, len_ / n, float(shops) / n, ts[n / 10], ts[n / 2], ts[n * 9 / 10], fs[n / 10], fs[n / 2], fs[n * 9 / 10], lv[n / 2], lv[-1], cs[n / 10], cs[n / 2], cs[n * 9 / 10], wins, ks])
	quit()
static func play(s, lim := 20000) -> void:
	var guard := 0
	while not s.dead and not s.won and guard < lim: guard += 1; step(s)
	if guard >= lim: print("멈춤! seed ", s.seed_, " turn ", s.turn, " pos ", s.pv(), " far ", s.far)
static func step(s) -> void:
	s.ev.clear()
	if not s.pend.is_empty():
		match s.pend.k:
			"level": s.choose(s.rng.randi() % 3)
			"event":
				var i: int = 0 if s.can(0) and s.p.hp > s.p.mhp * .5 or s.pend.s == "fire" else s.Dlast()
				s.choose(i)
			"shop":
				for i in s.pend.items.size(): s.choose(i)
				s.choose(-1)
		return
	var near: Array = s.seen_mons(2)
	var adj := -1
	for k in 4: if not s.mon_at(s.pv() + s.DIRS[k]).is_empty(): adj = k
	if s.p.hp < s.p.mhp * .4:
		if s.p.pot > 0 and s.potion(): return
		var h: int = s.p.scr.find("heal")
		if h >= 0 and s.scroll(h): return
		var b: int = s.p.scr.find("bolt")
		if b >= 0 and near.size() and s.scroll(b): return
	if adj >= 0:
		s.p.dir = adj
		if s.p.skill.has("smash") and s.p.cd == 0 and s.skill("smash"): return
		if s.p.skill.has("fire") and s.p.mp >= 4 and s.skill("fire"): return
		if s.p.skill.has("frost") and s.p.mp >= 5 and s.skill("frost"): return
		s.move(adj); return
	if near.size() == 0 and s.p.hp < s.p.mhp * .6 and s.turn % 60 < 45: s.wait(); return
	var i: int = s.main.get(s.ix(s.p.x, s.p.y), -1)
	if i < 0:
		for k in 4:
			var c: Vector2i = s.pv() + s.DIRS[k]
			if s.dist[s.ix(c.x, c.y)] >= 0 and s.dist[s.ix(c.x, c.y)] < s.dist[s.ix(s.p.x, s.p.y)] and s.open(c): s.move(k); return
		s.wait(); return
	var nx: Vector2i = s.pos(s.order[i + 1])
	var o: Dictionary = s.objs.get(s.order[i + 1], {})
	if o.get("k", "") == "trap" and o.s == "spike" and s.spike_up(o, s.turn + 1): s.wait(); return
	s.move(s.DIRS.find(nx - s.pv()))
