extends SceneTree
# 인트로를 영상으로: godot --write-movie /tmp/intro.avi --fixed-fps 15 -s tools/movie.gd
var m
func _init() -> void: go()
func go() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.tale("intro", func(): quit())
	while true: await process_frame
