extends Node
# 소리: 효과음(sfx/), 바닥에 깔리는 소리(a_*), 배경음악(music/이름.ogg 또는 .mp3 가 있으면 저절로 나온다)
const N := preload("res://sfx_index.gd").N
const JIT := {"step": .10, "grass": .08, "swing": .08, "punch": .07, "blade": .07, "hurt": .06, "coin": .05, "tap": .04} # 칠 때마다 조금씩 다른 높이
const GAP := {"boom": .5, "bolt": .3, "soft": .09, "alert": .25, "good": .3, "bad": .3, "equip": .3} # 한꺼번에 여럿이 나도 한 번만
const VOICE := {"packrat": "rat", "lampthief": "wisp", "mask": "ghost", "chain": "knight", "bookworm": "snail", "moth": "bat", "shadow": "ghost", "runner": "mimic", "goblinking": "mimic", "facestone": "snail", "threeshade": "ghost", "whisper": "ghost", "thief": "man", "archer": "woman", "guard": "man", "mage": "man", "leader": "man"}
const FALL := {"stab": "slash", "mug": "block", "collapse": "thud", "v_woman": "v_man", "d_woman": "d_man"} # 새 소리가 아직 없으면 대신 내는 것
var on := {sfx=true, bgm=true}
var st := {}; var pool := []; var k := 0; var lastv := {}; var at := {}; var clock := 0.0
var lay := {} # 겹쳐 흐르는 소리: 이름 -> [재생기, 목표 크기, 지금 크기]
var song := ""; var log := [] # log 는 시험용
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_effect_count(0) == 0: var lm := AudioEffectHardLimiter.new(); lm.ceiling_db = -1.5; AudioServer.add_bus_effect(0, lm) # 겹쳐도 깨지지 않게
	for n in N: for i in N[n]: st["%s_%d" % [n, i]] = load("res://sfx/%s_%d.ogg" % [n, i])
	for i in 14: var p := AudioStreamPlayer.new(); add_child(p); pool.append(p)
func play(n: String, db := 0.0, pit := 1.0) -> void:
	if not N.has(n): n = FALL.get(n, n)
	log.append(n)
	if log.size() > 400: log = log.slice(200)
	if not on.sfx or not N.has(n) or clock - at.get(n, -9.0) < GAP.get(n, .045): return
	at[n] = clock
	var i: int = randi() % N[n]
	if N[n] > 1 and i == lastv.get(n, -1): i = (i + 1) % N[n]
	lastv[n] = i
	var p: AudioStreamPlayer = pool[k]; k = (k + 1) % pool.size()
	p.stream = st["%s_%d" % [n, i]]; p.volume_db = db; var j: float = JIT.get(n, .04); p.pitch_scale = pit * randf_range(1 - j, 1 + j); p.play()
func voice(kind: String, die := false, boss := false) -> void:
	var g: String = ("d_" if die else "v_") + VOICE.get(kind, kind)
	if boss: play("d_boss" if die else "v_boss")
	if N.has(g) or FALL.has(g): play(g, 0.0, .8 if boss else 1.0)
var mouth: AudioStreamPlayer; var ring := false; var duck := 1.0 # 말하는 동안 배경 소리와 음악을 살짝 낮춘다
func speak(n: String) -> float: # 대사 읽기. 돌려주는 값은 길이(초)
	if mouth: # 다음 줄로 넘어가도 남은 울림은 뚝 끊지 않고 스르르
		var old := mouth; mouth = null
		if old.playing: var tw := old.create_tween(); tw.tween_property(old, "volume_db", -45.0, .9 if ring else .06); tw.tween_callback(old.queue_free)
		else: old.queue_free()
	ring = false
	if n == "" or not on.sfx: return 0.0
	for e in [".ogg", ".mp3"]:
		var f: String = "res://voice/" + n + e
		if ResourceLoader.exists(f):
			if mouth == null: mouth = AudioStreamPlayer.new(); add_child(mouth)
			mouth.stream = load(f); mouth.play(); return mouth.stream.get_length()
	return 0.0
func bed(want: Dictionary) -> void: # {a_wind: 1.0, ...} 만 남기고 스르르 바꾼다
	for n in want:
		if lay.has(n) or not on.sfx or not ResourceLoader.exists("res://sfx/%s.ogg" % n): continue
		var s = load("res://sfx/%s.ogg" % n); s.loop = true
		var p := AudioStreamPlayer.new(); add_child(p); p.stream = s; p.volume_db = -60; p.play(randf() * s.get_length() * .5); lay[n] = [p, 0.0, 0.0]
	for n in lay: if n.begins_with("a_"): lay[n][1] = want.get(n, 0.0) if on.sfx else 0.0
func path(n: String) -> String:
	for e in [".ogg", ".mp3"]: if ResourceLoader.exists("res://music/" + n + e): return "res://music/" + n + e
	return ""
func music(n: String) -> void:
	if not on.bgm: n = ""
	if n == song: return
	song = n; log.append("bgm:" + n)
	for q in lay: if not q.begins_with("a_"): lay[q][1] = 0.0
	if n == "" or path(n) == "": return
	if not lay.has(n):
		var s = load(path(n)); s.loop = not n in ["dead"]
		var p := AudioStreamPlayer.new(); add_child(p); p.stream = s; p.volume_db = -60; p.play(); lay[n] = [p, 0.0, 0.0]
	lay[n][1] = .28 # 음악은 발소리·물방울 뒤에 깔리는 정도로만
func _process(dt: float) -> void:
	clock += dt; duck = move_toward(duck, .55 if mouth and mouth.playing else 1.0, dt * (3.0 if mouth and mouth.playing else .8))
	for n in lay.keys():
		var l: Array = lay[n]; l[2] = move_toward(l[2], l[1], dt * ((.6 if l[1] > l[2] else .45) if n.begins_with("a_") else .12)); l[0].volume_db = linear_to_db(maxf(.0008, l[2] * duck))
		if l[1] == 0.0 and l[2] <= 0.0: l[0].queue_free(); lay.erase(n)
