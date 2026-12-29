extends SceneTree
# 보스만 따로: 패턴을 아는가 x 성장했는가
const S := preload("res://sim.gd"); const Bot := preload("res://bot.gd"); const D := preload("res://data.gd"); const St := preload("res://story.gd")
func _init() -> void:
	var F := {}; for k in St.MID: F[k] = St.MID[k][0]
	for k in St.FOES: F[k] = St.FOES[k]
	var ks := F.keys(); ks.sort()
	for dp in ks:
		var line := "%2d %s " % [dp, F[dp]]
		for g in [0, 1]: # 성장: 제 층의 레벨과 장비 / 그 절반
			var w := 0; var tn := 0
			for i in 24:
				var s = S.new(); s.new_run(i * 77 + dp, {mode="story", pas={hp=mini(5, dp / 5), atk=mini(3, dp / 9), def=mini(2, dp / 12)}, slain=St.FOES.keys().filter(func(q): return q < dp).map(func(q): return St.FOES[q])})
				var lv: int = dp + 3 if dp < 20 else dp + 2
				if g: lv = lv * 6 / 10
				s.p.lv = lv; s.p.mhp = 30 + int(lv * 4.6); s.p.atk = 4 + lv; s.p.def = lv / 8
				s.p.wep = clampi(1 + dp / 4 - g * 2, 0, D.WEP.size() - 1); s.p.arm = clampi(1 + dp / 6 - g, 0, D.ARM.size() - 1); s.p.skill = {"smash": 1}
				s.depth = dp; s.p.hp = s.p.mhp; s.p.pot = 2; s.enter_floor()
				var m = s.mons.filter(func(q): return q.k == F[dp])[0]; s.mons = [m]; s.objs = {}; var r = null
				for d in s.DIRS: 
					for n in [3, 2]:
						var c = Vector2i(m.x, m.y) + d * n; if r == null and s.open(c) and s.open(Vector2i(m.x, m.y) + d): r = c
				if r == null: continue
				s.p.x = r.x; s.p.y = r.y; m.st = "hunt"; m.hi = true; s.look(); var t0: int = s.turn
				for n in 400:
					if s.dead or not m in s.mons or (s.pend.get("k", "") == "scene" and str(s.pend.s).begins_with("fall")): break
					Bot.step(s)
				w += 0 if s.dead or m in s.mons else 1; tn += s.turn - t0
			line += " | %s 이김 %2d/24 %3d턴" % [["제 성장", "덜 자람"][g], w, tn / 24]
		print(line)
	quit()
