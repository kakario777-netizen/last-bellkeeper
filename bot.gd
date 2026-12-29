extends SceneTree
# 자동 플레이 시험: godot --headless -s bot.gd -- 판수
const Sim := preload("res://sim.gd")
static var SK := float(OS.get_environment("SK")) if OS.has_environment("SK") else .85 # 큰 공격을 제대로 피할 확률
func _init() -> void:
	var n := 60
	var a := OS.get_cmdline_user_args()
	if a.size(): n = int(a[0])
	if a.size() > 1 and a[1] == "story": story(n, int(a[2]) if a.size() > 2 else 0); quit(); return
	var metas := {"처음": {}, "강화 중간": {pas={hp=3, atk=1, def=1, mp=2, luck=1}, start="wep"}, "강화 끝": {pas={hp=5, atk=3, def=2, mp=4, luck=3}, start="fire"}}
	for name in metas:
		var ts := []; var fs := []; var cs := []; var lv := []; var ks := {}
		for i in n:
			var s := Sim.new()
			s.new_run(1000 + i, metas[name]); play(s)
			ts.append(s.turn); fs.append(s.depth); cs.append(s.credit()); lv.append(s.p.lv); ks[s.killer] = ks.get(s.killer, 0) + 1
		ts.sort(); fs.sort(); cs.sort(); lv.sort()
		print("%s | 턴 %d/%d/%d | 층 %d/%d/%d | 레벨 %d/%d | 크레딧 %d/%d/%d | %s" % [name, ts[n / 10], ts[n / 2], ts[n * 9 / 10], fs[n / 10], fs[n / 2], fs[n * 9 / 10], lv[n / 2], lv[-1], cs[n / 10], cs[n / 2], cs[n * 9 / 10], ks])
	quit()
static func play(s, lim := 20000) -> void:
	var guard := 0
	while not s.dead and not s.won and guard < lim: guard += 1; step(s)
	if guard >= lim: print("멈춤! ", s.rec.slice(-2), " w ", s.p.w, " tt ", s.p.tt.keys(), " fl ", s.rnd.flood, " hp ", s.p.hp, "/", s.p.mhp, " near ", s.seen_mons(7).map(func(q): return [q.k, q.st, q.hp, q.x, q.y]), " g ", goal(s), " ", s.p.buff, " seed ", s.seed_, " turn ", s.turn, " pos ", s.pv(), " 층 ", s.depth, " pend ", s.pend)
static func step(s) -> void:
	s.ev.clear()
	if not s.pend.is_empty():
		match s.pend.k:
			"level": s.choose(s.rng.randi() % 3)
			"stairs", "scene", "trinket", "read": s.choose(0)
			"spoil": s.choose(s.rng.randi() % 2)
			"event" when s.pend.s == "fire" and s.relics().size(): s.choose(2)
			"event": s.choose(0 if s.can(0) and s.p.hp > s.p.mhp * .5 or s.pend.s == "fire" else s.Dlast())
			"shop":
				for i in s.pend.items.size(): s.choose(i)
				s.choose(-1)
		return
	if s.zone.size() and not OS.has_environment("DUMB") and not s.p.buff.has("bind"): # 큰 공격 피하기. 가끔은 놓친다
		var zc := {}
		for z in s.zone: for i in z.c: zc[i] = true
		if zc.has(s.ix(s.p.x, s.p.y)):
			var fd := {s.ix(s.p.x, s.p.y): -1}; var qq := [s.ix(s.p.x, s.p.y)]; var go := -1
			while qq.size() and go < 0:
				var i: int = qq.pop_front()
				if not zc.has(i): go = i; break
				for dv in s.DIRS:
					var t: Vector2i = s.pos(i) + dv; var j: int = s.ix(t.x, t.y)
					if not fd.has(j) and s.Du.walk(s.grid[j]) and s.mon_at(t).is_empty(): fd[j] = i; qq.append(j)
			if go >= 0 and s.rng.randf() < SK:
				while fd[go] != s.ix(s.p.x, s.p.y): go = fd[go]
				s.move(s.DIRS.find(s.pos(go) - s.pv())); return
		elif s.zone.any(func(z): return z.who != -1) and s.rng.randf() < SK:
			for k in 4: if not s.mon_at(s.pv() + s.DIRS[k]).is_empty(): s.move(k); return
			s.wait(); return
	if not OS.has_environment("DUMB"):
		for m in s.mons: if s.pat(m) and m.get("open", 0) > 0 and s.sees(Vector2i(m.x, m.y)): # 빈틈이면 달려든다
			var b := -1; var bd := absi(m.x - s.p.x) + absi(m.y - s.p.y)
			if bd == 1: break
			for k in 4: var q: Vector2i = s.pv() + s.DIRS[k]; if s.Du.walk(s.grid[s.ix(q.x, q.y)]) and s.mon_at(q).is_empty() and absi(m.x - q.x) + absi(m.y - q.y) < bd: b = k
			if b >= 0: s.move(b); return
	if s.zone.is_empty() and s.danger(s.ix(s.p.x, s.p.y)) and not s.p.buff.has("bind"): # 예고된 자리에서 비킨다
		for k in 4:
			var q: Vector2i = s.pv() + s.DIRS[k]
			if s.open(q) and s.mon_at(q).is_empty() and not s.danger(s.ix(q.x, q.y)): s.move(k); return
	var adj := -1
	for k in 4: if not s.mon_at(s.pv() + s.DIRS[k]).is_empty() and s.mon_at(s.pv() + s.DIRS[k]).k != "hollow": adj = k
	var near: Array = s.seen_mons(7).filter(func(q): return q.k != "hollow")
	if s.p.hp < s.p.mhp * .4:
		if s.p.pot > 0 and s.potion(): return
		var h: int = s.p.scr.find("heal")
		if h >= 0 and s.scroll(h): return
		var b: int = s.p.scr.find("bolt")
		if b >= 0 and near.size() and s.scroll(b): return
		var bl: int = s.p.scr.find("blink")
		if bl >= 0 and near.size() and s.scroll(bl): return
		var sm: int = s.p.scr.find("smoke")
		if sm >= 0 and near.size() and s.scroll(sm): return
	var mp: int = s.p.scr.find("map")
	if mp >= 0 and near.is_empty() and s.scroll(mp): return
	var br: int = s.p.scr.find("bread")
	if br >= 0 and s.p.hp < s.p.mhp * .6 and s.scroll(br): return
	var bo: int = s.p.scr.find("bomb")
	if bo >= 0 and near.any(func(q): return q.st == "hunt" and (q.hp > 25 or near.size() > 1)) and s.scroll(bo): return
	if adj >= 0 and s.p.hp < s.p.mhp * .45 and s.guts() > 0: # 깡
		if s.guts() >= 3: s.gut(2)
		elif s.p.hp < s.p.mhp * .25 and not s.p.buff.has("grit"): s.gut(0)
	if adj >= 0:
		s.p.dir = adj
		if s.p.skill.has("smash") and s.p.cd == 0 and s.skill("smash"): return
		for sk in ["steal", "circle", "shot", "brace"]: if s.p.skill.has(sk) and s.cdl(sk) == 0 and s.skill(sk): return
		if s.p.skill.has("fire") and s.p.mp >= 4 and s.skill("fire"): return
		if s.p.skill.has("frost") and s.p.mp >= 5 and s.skill("frost"): return
		s.move(adj); return
	if s.foe_key() != "" and s.grid[s.ix(s.p.x, s.p.y)] == 6 and near.is_empty(): s.wait(); return
	if near.is_empty() and s.p.hp < s.p.mhp * .45 and s.ft < 140 and s.zone_room("flood").is_empty(): s.wait(); return
	var k := goal(s)
	if k < 0: s.wait(); return
	var c: Vector2i = s.pv() + s.DIRS[k]
	var o: Dictionary = s.objs.get(s.ix(c.x, c.y), {})
	if (o.get("k", "") == "trap" and o.s == "spike" and s.spike_up(o, s.turn + 1)) or s.danger(s.ix(c.x, c.y)): s.wait(); return
	s.move(k)
static func goal(s) -> int: # 보이는 물건 → 안 가 본 곳 → 계단. 함정을 피해 갈 길이 없으면 밟고 간다
	var g := _goal(s, true)
	return g if g >= 0 else _goal(s, false)
static func _goal(s, safe: bool) -> int:
	var w: int = s.W; var st: int = s.ix(s.p.x, s.p.y)
	var from := {st: -1}; var q := [st]; var h := 0; var tgt := -1; var fr := -1; var ex := -1
	var fl := Rect2i()
	if s.rnd.get("flood", -1) >= 0 and s.turn - s.rnd.flood > 11:
		for r in s.du.rooms: if r.k == "flood": fl = r.r
	while h < q.size():
		var a: int = q[h]; h += 1
		var o: Dictionary = s.objs.get(a, {})
		if a != st and not fl.has_point(s.pos(a)):
			if tgt < 0 and s.seen[a] and ((o.get("k", "") == "relic" and s.p.scr.size() < s.cap()) or o.get("k", "") in ["coin", "potion", "scroll", "event", "shop", "trace", "hint"] or (o.get("k", "") in ["chest", "shrine"] and not o.get("open", false) and not o.get("done", false))): tgt = a; break
			if fr < 0 and not s.seen[a]: fr = a
			if s.grid[a] == 6: ex = a; continue
		for d: int in [w, -w, -1, 1]:
			var t: int = s.grid[a + d]
			var oo: Dictionary = s.objs.get(a + d, {})
			if safe and oo.get("k", "") == "ice": continue
			if safe and oo.get("k", "") == "trap" and oo.seen and oo.s != "spike" and not oo.get("done", false): continue
			if (s.Du.walk(t) or t == 3) and not from.has(a + d): from[a + d] = a; q.append(a + d)
	var g := tgt if tgt >= 0 else (fr if fr >= 0 else ex)
	if g < 0: return -1
	while from[g] != st: g = from[g]
	return s.DIRS.find(s.pos(g) - s.pv())

static func story(n: int, base := 0) -> void: # 한 사람이 처음부터 끝까지: 몇 번 죽고 나가는가
	var D := preload("res://data.gd"); var fl := []; var ds := []; var tot := []; var log := {}
	for i in n:
		var meta := {mode="story", pas={}, start="", slain=[], met=[], cred=0, note={}, pick=[]}; var die := 0; var tt := 0
		while die < 200:
			var s := Sim.new(); s.new_run((i + base) * 1000 + die, meta); play(s); tt += s.turn
			if OS.has_environment("DBG"): print(die, " 턴 ", s.turn, " 층 ", s.depth, " ", s.killer, " 렙", s.p.lv, " 생", s.p.mhp, " 공", s.p.atk, " 방", s.p.def, " 무", s.p.wep, " 갑", s.p.arm, " 동료 ", s.slain, " 만남 ", s.met, " ", s.won)
			for k in s.slain: if not k in meta.slain: log[k] = log.get(k, []) + [die]
			meta.weight = int(s.p.w * .6); meta.trace = s.trace; meta.hint = s.hint; meta.boon = s.boon; meta.lose = s.lose; meta.relic = s.gave; meta.deaths = die; for k in s.learn: meta.note[k] = int(meta.note.get(k, 0)) + 1
			var nk: Array = meta.note.keys(); nk.sort_custom(func(a, b): return meta.note[a] > meta.note[b]); meta.pick = nk.slice(0, 3); fl.append(float(s.turn) / (s.depth - int(s.rnd.d0) + 1) if s.rnd.has("d0") else float(s.turn) / s.depth)
			meta.stone = s.stone; meta.from = "stone" if s.stone.size() else ""; meta.slain = s.slain; meta.met = s.met; meta.start = ""
			if s.won: break
			die += 1; meta.cred += s.credit()
			for t in 9: # 가장 싼 능력부터 산다
				var b := ""; var c := 999
				for k in D.PASSIVE:
					var l: int = meta.pas.get(k, 0)
					if k != "luck" and l < D.PASSIVE[k].c.size() and D.PASSIVE[k].c[l] < c: c = D.PASSIVE[k].c[l]; b = k
				if b != "" and c <= meta.cred: meta.cred -= c; meta.pas[b] = int(meta.pas.get(b, 0)) + 1
				else: break
		ds.append(die); tot.append(tt)
	ds.sort(); tot.sort(); print("나가기까지 죽은 횟수 ", ds, " 전체 턴 ", tot); fl.sort(); print("한 층에 머문 턴 ", fl[fl.size() / 2])
	for k in log: log[k].sort(); print(D.MON[k].n, " 를 넘긴 때 ", log[k])
