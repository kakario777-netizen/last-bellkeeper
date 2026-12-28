extends SceneTree
# 치고 빠지기(강타만 쓰고 계속 물러나기)가 이득인지 본다.
const Bot := preload("res://bot.gd")
func _init() -> void:
	var Sim = load("res://sim.gd")
	for kite in [false, true]:
		var fs := []; var hurt := 0; var kill := 0
		for i in 24:
			var s = Sim.new(); s.new_run(5000 + i, {pas={hp=2, atk=1}}); s.p.skill = {"smash": 2}; var g := 0
			while not s.dead and g < 2500:
				g += 1
				if kite and s.pend.is_empty() and s.p.cd > 0:
					var adj := false
					for k in 4: if not s.mon_at(s.pv() + s.DIRS[k]).is_empty(): adj = true
					if adj:
						var ok := false
						for k in 4:
							var q: Vector2i = s.pv() + s.DIRS[k]
							if s.open(q) and s.mon_at(q).is_empty() and not s.danger(s.ix(q.x, q.y)):
								var near := false
								for m in s.mons: if absi(m.x - q.x) + absi(m.y - q.y) <= 1: near = true
								if not near: s.ev.clear(); s.move(k); ok = true; break
						if ok: continue
				Bot.step(s)
			fs.append(s.depth); kill += s.kills
		fs.sort(); print("치고 빠지기" if kite else "보통", " 층 ", fs[2], "/", fs[12], "/", fs[21], " 평균 잡은 수 ", kill / 24.0)
	quit()
