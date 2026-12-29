extends SceneTree
# 새 괴물·함정·물건이 말한 대로 움직이는지: godot --headless -s tools/rules.gd
const S := preload("res://sim.gd"); const D := preload("res://data.gd"); const Bot := preload("res://bot.gd")
var bad := 0
func ok(n: String, v: bool) -> void:
	if not v: bad += 1
	print("  " if v else "✗ ", n)
func room(foes: Array, dep := 6) -> Variant: # 텅 빈 넓은 방
	for sd in range(1, 300):
		var s = S.new(); s.new_run(sd, {}); s.depth = dep; s.enter_floor()
		for r in s.du.rooms:
			if r.k in ["start", "exit", "shop"]: continue
			var c: Vector2i = r.r.get_center()
			if c.x < 7 or c.y < 7 or c.x > 40 or c.y > 40 or maxi(absi(c.x - s.du.start.x), absi(c.y - s.du.start.y)) < 7: continue
			for y in range(-2, 3): for x in range(-3, 4): s.grid[s.ix(c.x + x, c.y + y)] = 1; s.du.g[s.ix(c.x + x, c.y + y)] = 1
			s.objs.clear(); s.mons.clear(); s.p.x = c.x; s.p.y = c.y; s.p.mhp = 200; s.p.hp = 200; s.p.mp = 6; s.haz = {}
			for f in foes: var m: Dictionary = s._mon(f[0], c + f[1], true); m.st = "hunt"; m.met = true; m.aw = true
			s.look(); s.ev.clear(); return s
	return null
func prep(foes: Array) -> Variant:
	var q0 = room(foes); q0.p.lv = 5; q0.p.mp = 30; q0.p.mmp = 30
	for m in q0.mons: m.hp = 400; m.mhp = 400
	return q0
func ev(s, t: String) -> bool: return s.ev.any(func(e): return e.t == t)
func _init() -> void:
	var s
	s = room([["acorn", Vector2i(1, 0)], ["rat", Vector2i(2, 0)]]); s.wait(); ok("도토리: 심지에 불", s.zone.size() == 1); var rh: int = s.mons[1].hp; s.ev.clear(); var hp: int = s.p.hp; s.wait()
	ok("도토리: 터지며 나와 쥐가 다침", s.p.hp < hp and s.mons.all(func(m): return m.k != "acorn") and (s.mons.is_empty() or s.mons[0].hp < rh))
	s = room([["acorn", Vector2i(1, 0)]]); s.wait(); s.move(2); hp = s.p.hp; ok("도토리: 한 칸 물러서면 안 다침", hp == 200 and s.mons.is_empty())
	s = room([["frog", Vector2i(3, 0)]]); s.turn = 20; for i in 3: s.wait()
	ok("개구리: 혀로 당김", ev(s, "pull") and absi(s.mons[0].x - s.p.x) <= 1)
	s = room([["snail", Vector2i(3, 0)]]); var x0: int = s.mons[0].x; for i in 2: s.wait()
	ok("돌달팽이: 두 턴에 한 칸", x0 - s.mons[0].x == 1)
	s = room([["shaman", Vector2i(3, 0)], ["snail", Vector2i(3, 1)]]); s.mons[1].hp = 2; for i in 4: s.wait()
	ok("주술사: 동료 치료", s.mons[1].hp > 2 and ev(s, "mheal"))
	s = room([["knight", Vector2i(1, 0)]]); s.p.wep = 1; var g := false; for i in 4: s.wait(); g = g or s.mons[0].guard
	ok("깡통 기사: 방패 들기", g)
	s = room([["ghost", Vector2i(2, 0)]]); var q: Dictionary = s.mons[0]; q.x = s.p.x; var y := 0 # 벽 속에서 다가오나
	for k in range(1, 40): if s.p.y - k > 1 and s.grid[s.ix(s.p.x, s.p.y - k)] == 0: y = k; break
	q.y = s.p.y - y; q.st = "hunt"; for i in 20: s.wait()
	ok("유령: 벽을 지나옴", s.p.hp < 200)
	s = room([["wisp", Vector2i(1, 0)]]); q = s.mons[0]; q.hp = 90; q.mhp = 90; var hop := false; 
	for i in 20:
		if absi(q.x - s.p.x) + absi(q.y - s.p.y) == 1: s.move(s.DIRS.find(Vector2i(q.x - s.p.x, q.y - s.p.y))); hop = hop or ev(s, "hop")
		else: s.wait()
	ok("도깨비불: 옮겨 다님, 마나", hop)
	for t in ["dart", "rock", "curse", "warp", "web", "alarm", "pit", "fire", "gas"]:
		s = room([]); s.objs[s.ix(s.p.x + 1, s.p.y)] = {k="trap", s=t, seen=false}; var dp: int = s.depth; 
		if t == "alarm": var far: Dictionary = s._mon("rat", s.du.start, false); far.st = "sleep"
		s.move(3)
		var r: bool = {"dart": s.p.hp < 200 and s.p.buff.has("poison"), "rock": s.p.hp < 200, "curse": s.p.buff.size() > 0, "warp": ev(s, "warp"), "web": s.p.buff.has("bind"), "alarm": s.mons.size() > 0 and s.mons[0].st == "hunt", "pit": s.depth == dp + 1 and ev(s, "floor"), "fire": s.haz.size() > 4 and s.p.hp < 200, "gas": s.haz.size() > 4 and s.p.buff.has("poison")}[t]
		ok("함정 " + t, r)
		if t == "web": var px: int = s.p.x; s.move(3); ok("거미줄: 못 움직임", s.p.x == px); for i in 6: s.move(3)
		if t == "web": ok("거미줄: 풀림", not s.p.buff.has("bind"))
		if t == "fire": for i in 8: s.wait()
		if t == "fire": ok("불길: 꺼짐", s.haz.is_empty())
	s = room([]); for i in range(1, 3): s.objs[s.ix(s.p.x + i, s.p.y)] = {k="ice"}
	x0 = s.p.x; s.move(3); ok("얼음: 미끄러짐", s.p.x == x0 + 3); s.p.x = x0; s.p.tr = "boots"; s.move(3); ok("장화: 안 미끄러짐", s.p.x == x0 + 1)
	s = room([["rat", Vector2i(3, 0)], ["rat", Vector2i(3, 1)]]); s.mons[0].hp = 60; s.mons[1].hp = 60; s.p.scr = ["bomb", "smoke", "bread", "map"]; s.scroll(0); ok("폭탄: 둘 다 피해", s.mons.all(func(m): return m.hp < 60)); s.scroll(0); ok("연막: 놓침", s.mons.all(func(m): return m.st != "hunt"))
	s.p.hp = 50; s.scroll(0); ok("빵", s.p.hp >= 95); s.scroll(0); ok("지도", s.seen[s.ix(s.du.start.x, s.du.start.y)] == 1 and s.p.scr.is_empty())
	s = room([]); s.objs[s.ix(s.p.x + 1, s.p.y)] = {k="chest", rich=false, mimic=true}; s.move(3); ok("덥석 상자", s.mons.any(func(m): return m.k == "mimic"))
	# 수첩과 깡
	s = room([["slime", Vector2i(1, 0)]]); s.p.hp = 60; for i in 8: s.mons[0].hp = 90; s.move(3); s.p.hp = 60
	ok("깡이 찬다", s.guts() >= 1); s.p.grit = 12.0; ok("이 악물기", s.gut(0) and s.guts() == 2); s.p.hp = 2; s._harm(50, "생쥐"); ok("1 남기고 버팀", s.p.hp == 1 and not s.dead)
	hp = s.p.hp; s.p.hp = 60; ok("발버둥", s.gut(1) and s.guts() == 0); s.wait(); s.wait(); ok("두 번 더 움직임", s.p.hp == 60)
	s.p.hp = 60; s.p.grit = 12.0; s.gut(2); s.mons[0].hp = 90; s.move(3); ok("악으로 깡으로", ev(s, "heal"))
	s = room([["rat", Vector2i(1, 0)]]); s.p.hp = 1; s.wait(); s.wait(); ok("죽으면 수첩에 적힘", s.dead and s.learn == ["rat"] and s.rec.size() > 0 and s.rec[-1][3] == 0)
	s = room([]); s.ft = s.hunt_at() - 1; s.wait(); ok("추격자", s.mons.size() == 1 and s.mname(s.mons[0]).begins_with("추격자")); s.p.hp = 1; s._harm(9, s.mname(s.mons[0])); ok("추격자 줄", s.learn == ["hunter"])
	s = room([]); for i in s.du.rooms.size(): if s.du.rooms[i].k != "shop" and not s.du.rooms[i].r.has_point(s.pv()): s.been[i] = true
	s.wait(); ok("다 살피면 상자", s.objs.values().any(func(o): return o.k == "chest") and "explore" in s.learn)
	# 특성·섞기·새 방
	s = prep([["skel", Vector2i(1, 0)]]); s.p.skill = {"smash": 1}; s.p.dir = 3; s.objs[s.ix(s.p.x + 2, s.p.y)] = {k="ice"}; s.skill("smash"); ok("섞기 얼음", "icepush" in s.found)
	s = prep([["skel", Vector2i(1, 0)]]); s.p.skill = {"smash": 1}; s.p.dir = 3; s.objs[s.ix(s.p.x + 2, s.p.y)] = {k="trap", s="spike", seen=true}; s.skill("smash"); ok("섞기 가시", "spikepush" in s.found)
	s = prep([["skel", Vector2i(2, 0)]]); s.haz[s.ix(s.p.x + 2, s.p.y)] = {k="water", n=99}; s.p.scr = ["bolt"]; s.scroll(0); s.p.skill = {"frost": 1}; s.haz[s.ix(s.mons[0].x, s.mons[0].y)] = {k="water", n=99}; s.skill("frost"); ok("섞기 물", "waterbolt" in s.found and "waterfrost" in s.found)
	s = prep([["rat", Vector2i(2, 0)], ["rat", Vector2i(2, 1)]]); s.p.hp = 90; s.p.scr = ["bread", "smoke"]; s.scroll(0); s.scroll(0); ok("섞기 빵·연막", "breadrat" in s.found and "smoke" in s.found)
	s = prep([["mimic", Vector2i(2, 0)]]); s.mons[0].hp = 20; s.p.scr = ["bomb"]; s.scroll(0); ok("섞기 덥석", "bombmimic" in s.found and s.mons.is_empty())
	s = prep([["acorn", Vector2i(3, 0)]]); s.p.skill = {"fire": 1}; s.p.dir = 3; s.skill("fire"); ok("섞기 도토리", "fireacorn" in s.found and s.mons.is_empty())
	s = prep([]); s._spread("gas", 2, 7); s.p.x += 3; s.haz[s.ix(s.p.x - 1, s.p.y)] = {k="fire", n=3}; s.wait(); ok("섞기 독안개", "gasfire" in s.found and not s.haz.values().any(func(z): return z.k == "gas"))
	s = prep([]); s.objs[s.ix(s.p.x + 2, s.p.y)] = {k="trap", s="web", seen=true}; s.haz[s.ix(s.p.x + 3, s.p.y)] = {k="fire", n=3}; s.wait(); ok("섞기 거미줄", "webfire" in s.found)
	s = prep([["runner", Vector2i(1, 0)]]); for i in 12: s.wait()
	ok("달아나는 상자가 사라짐", s.mons.is_empty())
	s = prep([]); s._trait("heart"); s.p.hp = 5; s._harm(50, "생쥐"); ok("두 번째 심장", not s.dead and s.p.hp > 5); s._harm(999, "생쥐"); ok("심장은 한 번뿐", s.dead)
	for g0 in ["item", "map"]: s = S.new(); s.new_run(5, {gift={k=g0, depth=1, who="rat"}}); ok("다음의 나 " + g0, s.gift.is_empty() and s.ev.any(func(e): return e.t == "say" and "지난번" in e.s))
	# 새 괴물·우두머리·버릇
	s = prep([["packrat", Vector2i(1, 0)]]); s.p.coin = 40; for i in 3: s.wait()
	ok("짐 진 쥐: 훔침", s.p.coin < 40); var pk = s.mons[0] if s.mons.size() else null; hp = s.p.coin; if pk != null: pk.hp = 1; s._hurt(pk, 99, false)
	ok("짐 진 쥐: 되찾음", s.p.coin > hp)
	s = prep([["bookworm", Vector2i(1, 0)]]); s.p.scr = ["bomb"]; for i in 3: s.wait()
	ok("책벌레: 먹음", s.p.scr.is_empty()); s._hurt(s.mons[0], 999, false); ok("책벌레: 뱉음", s.p.scr == ["bomb"])
	s = prep([["chain", Vector2i(3, 0)]]); for i in 3: s.wait()
	ok("사슬: 당김", ev(s, "pull"))
	s = prep([["moth", Vector2i(1, 0)]]); s.wait(); s.wait(); ok("나방: 때리고 물러남", s.p.hp < 200)
	for bk in D.BOSS:
		s = prep([[bk, Vector2i(2, 0)]]); s.mons[0].boss = true; for i in 30: s.wait(); s.p.hp = maxi(s.p.hp, 90)
		ok("우두머리 " + bk, s.p.hp < 200); s._hurt(s.mons.filter(func(m): return m.k == bk)[0], 9999, false); ok("  쓰러짐", s.bosses == 1)
	for h in D.HABIT: s = prep([["skel", Vector2i(2, 0)]]); s._habit(s.mons[0], h); ok("버릇 " + s.mname(s.mons[0]), s.why_key(s.mname(s.mons[0])) == "skel"); for i in 8: Bot.step(s)
	# 마무리: 구역 규칙, 새 방, 새 물건, 각오, 결말
	s = prep([["skel", Vector2i(1, 0)]]); s.p.skill = {"smash": 1}; s.p.dir = 3; s.grid[s.ix(s.p.x + 2, s.p.y)] = 7; s.skill("smash"); ok("낭떠러지로 밀기", s.mons.is_empty())
	s = prep([]); s.grid[s.ix(s.p.x + 1, s.p.y)] = 7; hp = s.p.hp; s._fall(); ok("낭떠러지에 떨어짐", s.p.hp < hp and s.pv() == s.du.start)
	s = prep([["skel", Vector2i(2, 1)]]); s.depth = 5; s.ft = 14; s.rnd.wd = 3; hp = s.p.x; s._wind(); s.ft = 14; s.depth = 5; s.ft = 15; s._wind(); ok("바람이 민다", s.p.x == hp + 1)
	s = prep([]); for c in [0, 1, 1]: s.objs[s.ix(s.p.x, s.p.y)] = {k="rune", c=c}; hp = s.p.hp; s._step()
	ok("마법진: 같은 색이면 터짐", s.p.hp < hp)
	s = prep([["hollow", Vector2i(1, 0)]]); s.mons[0].st = "hollow"; s.objs[s.ix(s.p.x + 2, s.p.y)] = {k="trap", s="spike", seen=true}; s.move(3); ok("빈 갑옷: 가시로 밀면 무너짐", s.mons.is_empty())
	for it in ["stone", "salve", "rope", "oil", "horn", "dice"]: for r3 in 4: s = prep([["skel", Vector2i(2, 0)], ["rat", Vector2i(-2, 0)]]); s.p.scr = [it]; s.p.buff = {"weak": 5}; ok("물건 " + it, s.scroll(0)); for i in 5: Bot.step(s)
	for tk in D.TRINK: s = S.new(); s.new_run(91, {pas={hp=5, atk=2}}); s._wear(tk); for i in 120: Bot.step(s)
	for v in D.VOW: s = S.new(); s.new_run(92, {vow=v, mode="free"}); ok("각오 " + v, s.p.vow == v and s.p.hp == s.p.mhp); for i in 200: Bot.step(s)
	for dp in range(1, 24): for sd in 6:
		s = S.new(); s.new_run(sd * 13 + dp, {}); s.depth = dp; s.enter_floor(); if not s.du.reach(s.du.start).has(s.ix(s.du.exit.x, s.du.exit.y)): ok("길이 끊김 %d" % dp, false)
	s = room([["whisper", Vector2i(1, 0)]], 6); s.depth = 20; s.mons[0].boss = true; s._hurt(s.mons[0], 9999, false); ok("20층 뒤에도 이어진다", not s.won and s.pend.get("k", "") != "scene")
	s = S.new(); s.new_run(5, {mode="story", slain=["thief"]}); s.depth = 6; s.p.lv = 9; s.p.mhp = 90; s.pend = {k="stairs"}; s.choose(0); ok("석상이 선다", s.stone.get("d", 0) == 7 and s.floor_no() == 24)
	var s9 = S.new(); s9.new_run(8, {mode="story", slain=["thief"], stone=s.stone, from="stone", pas={hp=2, atk=1}}); ok("석상에서 일어난다", s9.depth == 7 and s9.p.lv == 9 and s9.p.mhp == 96 and s9.p.hp == 96 and s9.p.atk == s.p.atk + 1 and s9.credit() == 0)
	var s8 = S.new(); ok("석상 저장", s8.restore(bytes_to_var(var_to_bytes(s9.dump()))) and s8.depth == 7 and s8.du.g == s9.du.g and s8.stone.d == 7); for i in 200: Bot.step(s9)
	# 유품·흔적·동료의 기술
	for k in D.SCROLL: if D.SCROLL[k].has("relic"): s = prep([]); s.p.scr = [k]; s.p.w = 5; s.objs[s.ix(s.p.x, s.p.y)] = {k="event", s="fire"}; s.pend = {k="event", s="fire", c=s.ix(s.p.x, s.p.y)}; var cn: bool = s.can(2); s.choose(2); ok("유품 " + k, cn and s.gave.has(k) and s.p.w < 5 and not k in s.p.scr and s.pend.get("k", "") in ["read", "level", "trinket"])
	s = prep([]); for i in 5: s.pend = {}; s.objs[s.ix(s.p.x, s.p.y)] = {k="trace", s="tae"}; s._step()
	ok("짐꾼 흔적", s.trace.tae == 5 and s.p.def == 1)
	s = prep([["skel", Vector2i(1, 0)]]); s.p.dir = 3; for k in ["steal", "shot", "brace", "circle"]: s.p.skill[k] = 1
	hp = s.mons[0].hp; ok("슬쩍", s.skill("steal") and s.cdl("steal") == 12 and s.mons[0].hp < hp); hp = s.mons[0].hp; ok("비껴 쏘기", s.skill("shot") and s.mons[0].hp < hp); hp = s.mons[0].hp; s.p.hp = 200; s.skill("brace"); ok("버티기", s.mons[0].hp < hp and s.p.hp > 196)
	hp = s.mons[0].hp; s.skill("circle"); s.wait(); ok("마법진", s.mons[0].hp < hp - 10 and s.mine.is_empty())
	for f in ["thief", "archer", "guard", "mage"]: for c in 2: s = prep([["rat", Vector2i(1, 0)]]); s.pend = {k="scene", s="fall_" + f}; s.choose(0); var sp: bool = s.pend.get("k", "") == "spoil"; s.choose(c); ok("동료에게서 " + f, sp and s.boon.has(f)); s.p.hp = 20; s.wait(); s.wait()
	for dp in range(1, 31): for sd in 4: s = S.new(); s.new_run(sd * 7 + dp, {mode="story", deaths=50, weight=12, hint={thief=3}, trace={do=5}, lose={mage=7}}); s.depth = dp; s.enter_floor(); if s.objs.keys().any(func(i): return s.grid[i] != 1): ok("물건이 벽에 %d" % dp, false)
	for k in D.TRAIT: for sd in 3: # 특성 하나씩 넣고 돌려 본다
		s = S.new(); s.new_run(70 + sd, {pas={hp=5, atk=2}, weight=12}); s._trait(k); for i in 80: Bot.step(s)
	for k in D.NOTE: for lv in [1, 2]: # 모든 줄을 넣고 오류 없이 돌아가나
		s = S.new(); s.new_run(77, {note={k: lv}, pick=[k], pas={hp=5, atk=2}}); for i in 60: Bot.step(s)
		if s.nt != {k: lv}: ok("수첩 줄 " + k, false)
	for kir in 24 * D.EVENT.size():
		var k: String = D.EVENT.keys()[kir / 24]; var i: int = kir % 24 / 6; var r: int = kir % 6
		if i >= D.EVENT[k].o.size(): continue
		s = room([]); s.p.coin = 50; s.p.pot = 2; s.p.tr = ["", "fang"][r % 2]; s.objs[s.ix(s.p.x, s.p.y)] = {k="event", s=k}; s.pend = {k="event", s=k, c=s.ix(s.p.x, s.p.y)}; s.choose(i)
		var z := 0
		while not s.pend.is_empty() and z < 5: s.choose(0); z += 1
		if not s.pend.is_empty(): ok("사건 막힘 " + k, false)
	# 마구 누르기 + 도중에 저장했다 이어하기
	var st := 0; var ln := 0
	for r in 60:
		s = S.new(); s.new_run(5000 + r, {pas={hp=5, atk=3, def=2, mp=4}, mode="story" if r % 3 == 0 else "free"}); var rg := RandomNumberGenerator.new(); rg.seed = r; s.p.mhp = 400; s.p.hp = 400
		for i in 700:
			if s.dead or s.won: break
			st += 1; s.p.hp = maxi(s.p.hp, 200)
			if rg.randf() < .75: Bot.step(s)
			elif not s.pend.is_empty(): s.choose(rg.randi_range(-1, 3) if s.pend.k == "shop" else rg.randi() % (2 if s.pend.k in ["stairs", "trinket"] else 3))
			else:
				match rg.randi() % 5:
					0: s.scroll(rg.randi() % 4)
					1: s.skill(["fire", "frost", "smash"][rg.randi() % 3])
					2: s.potion()
					_: s.move(rg.randi() % 4)
			if s.grid[s.ix(s.p.x, s.p.y)] in [0, 3, 4]: ok("벽 속에 있음 %d %d" % [r, i], false); break
			var at := {}
			for m in s.mons: 
				if at.has(Vector2i(m.x, m.y)) or Vector2i(m.x, m.y) == s.pv(): ok("겹침 %s %d %d" % [m.k, r, i], false)
				at[Vector2i(m.x, m.y)] = 1
			if i % 90 == 89:
				var d: Dictionary = bytes_to_var(var_to_bytes(s.dump())); var s2 = S.new()
				if not s2.restore(d): ok("이어하기 실패", false); break
				if s2.zone != s.zone or s2.haz != s.haz or s2.p != s.p or s2.objs.size() != s.objs.size(): ok("이어하기 다름", false)
				s = s2
		ln += s.depth
	print("무작위 ", st, "턴, 층 합 ", ln); print("틀린 것 ", bad); quit()
