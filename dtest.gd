extends SceneTree
# 랜덤 던전 검사: godot --headless -s dtest.gd -- 층수
const Du := preload("res://dungeon.gd")
func _init() -> void:
	var n := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() else 1000
	var bad := {}; var tr := {}; var kinds := {}; var t0 := Time.get_ticks_msec(); var mx := 0; var sizes := []; var shapes := {}
	for i in n:
		var d := Du.new(); d.big = i % 2 == 0; var t1 := Time.get_ticks_msec(); d.build(i * 7919 + 13, 1 + i % 30); mx = maxi(mx, Time.get_ticks_msec() - t1)
		var c := d.check()
		if c != "": bad[c] = bad.get(c, 0) + 1
		tr[d.tries] = tr.get(d.tries, 0) + 1
		for r in d.rooms: kinds[r.k] = kinds.get(r.k, 0) + 1
		sizes.append(d.rooms.size()); shapes[hash(d.g)] = true
		var e := Du.new(); e.big = d.big; e.build(i * 7919 + 13, 1 + i % 30)
		if e.g != d.g: bad["같은 씨앗인데 다름"] = bad.get("같은 씨앗인데 다름", 0) + 1
	print("층 %d개 | 불합격 %s | 서로 다른 모양 %d | 다시 지은 횟수 %s | 방 %d~%d개 | 평균 %.1fms 최대 %dms" % [n, bad, shapes.size(), tr, sizes.min(), sizes.max(), float(Time.get_ticks_msec() - t0) / n / 2, mx]); print(kinds)
	var p := Du.new(); p.plain(); print("안전장치 층: [", p.check(), "]")
	for s in 2:
		var d := Du.new(); d.build(s + 5, 1 + s * 3); var line := ""
		for y in 48:
			line = ""
			for x in 48: line += [" ", ".", "+", "?", "o", "<", ">"][d.g[y * 48 + x]]
			if line.strip_edges() != "": print(line)
	quit()
