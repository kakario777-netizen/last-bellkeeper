extends SceneTree
# 이야기 장면을 영상으로: SC=intro FROM=78 TO=95 godot --write-movie /tmp/x.avi --fixed-fps 15 -s tools/movie.gd
# 눌러야 넘어가는 장면은 다 읽으면 저절로 누른다
var m
func _init() -> void: go()
func go() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	var c = m.cutx; var e := OS.get_environment("SC"); var fr := int(OS.get_environment("FROM")); var to := int(OS.get_environment("TO"))
	m.tale(e if e != "" else "intro", func(): quit())
	if fr > 0: c.tr = 0; c.i = fr - 1; c.bg = ""; c.next()
	while true:
		await process_frame
		if not c.on() or (to > 0 and c.i > to): quit(); return
		if not c.id in c.AUTO and c.tr == 0 and c.t > c.dur() and not c.busy(): c.next()
