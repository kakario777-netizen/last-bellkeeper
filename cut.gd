extends RefCounted
# 이야기 장면 재생. bg 가 있으면 전체 화면 연출, 없으면 던전 위에 대화만 띄운다. 가만두면 저절로 넘어가고, 누르면 빨리 넘어간다.
const S := preload("res://story.gd")
const CPS := 16.0      # 1초에 찍히는 글자
const HOLD := 1.48     # 다 찍힌 뒤 머무는 시간
const AUTO := ["intro", "first_death", "ending"] # 저절로 넘어가는 장면. 나머지(옛 동료)는 눌러야 넘어간다
const OUT := 1.0; const HUSH := .5; const IN := 1.1 # 장소가 바뀔 때: 어두워지고, 멈췄다가, 밝아진다
var m                  # main.gd
var id := ""; var l := []; var i := 0; var t := 0.0; var after := Callable()
var bg := ""; var bt := 9.0; var a := {}; var o := []; var li := []; var fx := ""; var ft := 9.0; var total := 0.0
var tr := 0; var tt := 0.0; var quick := false; var wait := 0.0 # 화면 전환 단계 / 대사 앞의 동작 시간
var blood := false; var drip := []; var sk := 0.0; var hb := 0.0; var hbt := 0.0; var hbk := 0.0; var veg: ImageTexture # 핏자국, 흔들림, 심장 소리
var glow: ImageTexture; var gk := []; var btx := {}
func _init(mm) -> void: m = mm
func start(n: String, cb: Callable) -> void:
	id = n; l = S.SCENE[n]; i = -1; after = cb; bg = ""; a = {}; o = []; li = []; fx = ""; tr = 0; wait = 0; blood = false; hb = 0; hbk = 0; sk = 0; drip = []; next()
func on() -> bool: return id != ""
func full() -> bool: return bg != ""
func cps() -> float: return CPS if vl <= 0 else clampf(l[i][1].length() / (vl * .85), 7.0, 22.0) # 목소리가 있으면 말하는 빠르기로 찍힌다
func dur() -> float: return (l[i][1].length() / CPS + HOLD if vl <= 0 else maxf(vl + .5, l[i][1].length() / cps() + .5)) + (float(l[i][2].get("w", 0)) if l[i].size() > 2 else 0.0)
var vl := 0.0 # 지금 줄의 목소리 길이. voice/<장면>_<세 자리 번호>.mp3(.ogg)가 있으면 저절로 읽는다
func say() -> void:
	vl = m.snd.speak("" if i >= l.size() else "%s_%03d" % [id, i])
func cue() -> Dictionary: return l[i][2] if l[i].size() > 2 else {}
func next() -> void:
	t = 0; quick = false
	if i + 1 >= l.size():
		if full(): tr = 4; tt = 0; m.snd.speak("")
		else: end()
		return
	i += 1
	if cue().has("bg"):
		m.snd.speak(""); vl = 0; tt = 0
		if bg == "": _put(); tr = 3
		else: tr = 1
	else:
		_put()
		if wait <= 0: say()
func _put() -> void: # 이번 줄의 연출을 무대에 올린다
	var c := cue(); wait = c.get("pre", 0.0); 
	if fx == "rage": hb = 0
	fx = c.get("fx", ""); ft = 0
	for n in a.keys(): if a[n].f == "X": a.erase(n)
	if c.has("bg"): bg = c.bg; bt = 0; a = {}; o = []; li = []; drip = []
	if c.has("o"): o = c.o
	if c.has("li"): li = c.li
	if c.has("hb"): hb = c.hb; hbt = 0
	if fx == "violet": blood = false
	if fx == "rage": hb = .52; hbt = 0; m.snd.play("boom", -7)
	if fx == "shake": sk = .45
	m.snd.play({"shake": "thud", "violet": "ring", "fall": "whoosh"}.get(fx, ""), -6.0 if vl > 0 else 0.0)
	for n in c.get("a", {}):
		var v: Array = c.a[n]; var f: String = v[3] if v.size() > 3 else ""
		if not a.has(n): a[n] = {x=float(v[4] if v.size() > 4 else v[0]), y=float(v[1]), mv=false, f="", new=true}
		var low: bool = a[n].f in ["S", "K", "N", "R", "L", "H"]
		a[n].merge({tx=float(v[0]), ty=float(v[1]), d=v[2], s0=(5 if f == "L" else 3) if low else 0, still=f == "L" and (a[n].f == "L" or a[n].has("new")), f=f, at=0.0, e=0.0}, true); a[n].erase("new")
func end() -> void:
	m.snd.speak(""); var cb := after; id = ""; bg = ""; tr = 0; hb = 0; cb.call()
func busy() -> bool: # 힘겹게 움직이는 동안은 다음 줄로 넘어가지 않는다
	for n in a: if (a[n].f in ["W", "R", "E"] and a[n].mv) or (a[n].f == "E" and a[n].e < 1.5): return true
	return false
func step(dt: float) -> void:
	if not on(): return
	total += dt; sk = maxf(0, sk - dt); hbk = move_toward(hbk, 1.0 if hb > 0 else 0.0, dt * 1.2)
	if hb > 0:
		hbt += dt
		if hbt >= hb: hbt -= hb; m.snd.play("heart", -2.0 if tr == 0 else -5.0)
	if tr > 0:
		tt += dt * (4.0 if quick else 1.0)
		if tr == 1 and tt >= OUT: tr = 2; tt = 0
		elif tr == 2 and tt >= HUSH: _put(); tr = 3; tt = 0
		elif tr == 3 and tt >= (IN if fx != "slam" else .3):
			tr = 0; bt = 0
			if wait <= 0: say()
		elif tr == 4 and tt >= OUT: end()
		return
	bt += dt; var f0 := ft; ft += dt
	if fx == "stab" and f0 < 1.0 and ft >= 1.0: sk = .5; blood = true; m.snd.play("slash"); m.snd.play("hurt", -4)
	if fx == "slam" and f0 < 1.0 and ft >= 1.0: sk = .9; m.snd.play("boom", 2); m.snd.play("thud", 2)
	for n in a:
		var q: Dictionary = a[n]; var v := Vector2(q.tx - q.x, q.ty - q.y); q.at += dt
		q.mv = v.length() > .5
		var slow: bool = q.f in ["W", "R", "E"]
		if q.mv and full() and not slow and int(total * 3.2) != int((total - dt) * 3.2): m.snd.play("step", -4)
		if q.mv and slow and int(total * .9) != int((total - dt) * .9): m.snd.play("slide" if q.f == "R" else "step", -6)
		if q.mv:
			var s := v.limit_length(dt * {"X": 58.0, "W": 11.0, "E": 11.0, "R": 7.0}.get(q.f, 38.0)); q.x += s.x; q.y += s.y
			if slow and blood and (drip.is_empty() or absf(drip[-1].x - q.x) > 7): drip.append(Vector2(q.x + (drip.size() * 5) % 4 - 2, q.y + (drip.size() * 3) % 3 - 1))
		elif q.f == "X": q.f = "D"
		elif q.f == "E":
			if q.e < .5 and q.e + dt >= .5: m.snd.play("whoosh")
			q.e += dt
	if wait > 0:
		wait -= dt
		if wait <= 0: t = 0; say()
		return
	t += dt
	if t > dur() and id in AUTO and not busy(): next()
func tap() -> void:
	if tr > 0: quick = true; return
	if wait > 0 or t < .25: return
	if t * cps() < l[i][1].length(): t = l[i][1].length() / cps()
	else: next()
func spr(n: String) -> String: return m.hero_look() if n == "hero" else (n if n.begins_with("m_") else "m_" + n)

func draw() -> void:
	var cv: CanvasItem = m.cv; var U: Vector2 = m.UV; var H := 78.0
	m.hits.append([Rect2(Vector2.ZERO, U), "talk", null])
	if full(): _stage(cv, Rect2(0, 0, U.x, U.y - H))
	if full() and bg != "void": m.rc(0, U.y - H, U.x, H, Color("050409"))
	var w: String = l[i][0]; var s: String = l[i][1].substr(0, int(t * cps())); var cx := floorf(U.x / 2)
	if not full(): # 던전 위의 대화
		var low := false # 상대가 아래쪽에 있으면 창을 위로
		for q in m.s.mons: if q.foe and q.y > m.s.p.y: low = true
		var r := Rect2(cx - 240, 34.0 if low else U.y - 86, 480, 78); m.rc(0, 0, U.x, U.y, Color(0, 0, 0, .35)); m.nine("win", r); _say(r.grow(-10), w, s)
	elif tr == 0 and wait <= 0: _say(Rect2(cx - 236, U.y - H + 4, 472, H - 10), w, s)
	if tr == 0 and wait <= 0 and t * cps() > l[i][1].length() and fmod(m.clock, .8) < .5: m.gly("tri", Vector2(cx + 226, U.y - 20), Color("b89a5a"))
	var sr := Rect2(U.x - m.UR - 84, 6, 78, 24); m.btn(sr, "skip"); m.mid(sr, "건너뛰기", m.INK, 9); m.hits.append([sr.grow(6), "skip", null])
func _say(r: Rect2, w: String, s: String) -> void:
	var x := r.position.x; var y := r.position.y; var cx := r.get_center().x
	if w in ["", "v"]:
		var ls: Array = m.bal(l[i][1], 400); y += (r.size.y - ls.size() * 17) / 2 - 2; var n := s.length()
		if w == "v": m.txt(cx, r.position.y, "???", Color("8a5ad0"), 1, 9)
		for q in ls: # 다 찍혔을 때의 자리에서 한 자씩 나타난다
			var p: String = q.substr(0, maxi(0, n)); n -= q.length() + 1
			m.txt(cx - m.tw(q) / 2, y + (4 if w == "v" else 0), p, Color("c79bff") if w == "v" else Color("d8cfbd")); y += 17
		return
	var k := spr("hero" if w == "me" else w); var c: Dictionary = m.PX.CHARS[k]
	m.nine("slot", Rect2(x, y + 1, 56, 56)); m.rc(x + 5, y + 6, 46, 46, Color("262b38"))
	m.cv.draw_texture_rect_region(m.tx["c_" + k], Rect2(x + 5, y + 6, 46, 46), Rect2(c.cx - 11, c.top - 1, 23, 23))
	m.txt(x + 68, y + 4, S.NAME[w], Color("8fd0c8") if w == "me" else (Color("f08a7a") if w in S.FOES.values() else Color("e6b450")), 0, 12)
	var n := s.length(); y += 23
	for q in m.bal(l[i][1], r.size.x - 84): m.txt(x + 68, y, q.substr(0, maxi(0, n)), m.INK); n -= q.length() + 1; y += 16
func _stage(cv: CanvasItem, r: Rect2) -> void: # 한 점 = UI 두 점
	m.rc(0, 0, m.UV.x, m.UV.y, Color("050409")); var Z := 2.0; var V := r.size / Z; var sh := Vector2.ZERO
	if sk > 0: sh = Vector2(sin(sk * 80) * 5, cos(sk * 63) * 4) * minf(1, sk) 
	var tex: Texture2D = null
	if not bg in ["black", "void"]:
		if not btx.has(bg): btx[bg] = load("res://art/bg/%s.png" % bg)
		tex = btx[bg]
	var h := minf(V.y, tex.get_height() if tex else 144.0); var top := floorf((V.y - h) / 2); var bot := top + h; var cx := floorf(V.x / 2)
	cv.draw_set_transform(sh * Z, 0, Vector2(Z, Z))
	if bg == "dawn": cv.draw_rect(Rect2(0, top, V.x, h), Color("050a26"))
	if tex:
		var tw := minf(V.x, tex.get_width()); cv.draw_texture_rect_region(tex, Rect2(cx - floorf(tw / 2), top, tw, h), Rect2((tex.get_width() - tw) / 2, tex.get_height() - h, tw, h))
		var gp := ceilf((V.x - tw) / 2) # 화면이 배경보다 넓으면 양옆을 거울처럼 이어 붙인다
		if gp > 0:
			var sy := tex.get_height() - h
			cv.draw_texture_rect_region(tex, Rect2(cx - floorf(tw / 2) - gp, top, gp, h), Rect2(0, sy, -gp, h)); cv.draw_texture_rect_region(tex, Rect2(cx - floorf(tw / 2) + tw, top, gp, h), Rect2(tw - gp, sy, -gp, h))
		if bg in ["town", "market", "guild", "forest", "train"]: cv.draw_rect(Rect2(0, top, V.x, h), Color(.05, .04, .12, .26)) # 밝은 곳도 차분하게
	if bg == "rain": for k in 60: var rx := fposmod(k * 53.0 - m.clock * 60, V.x); var ry := fposmod(k * 37.0 + m.clock * 240, h); cv.draw_line(Vector2(rx, top + ry), Vector2(rx - 1, top + minf(h, ry + 6)), Color(.6, .7, .9, .35))
	if bg == "void": _void(cv, V)
	if fx == "fall": for k in 40: var fy := fposmod(k * 41.0 - ft * (160 + k % 5 * 40), V.y + 30); cv.draw_rect(Rect2(fposmod(k * 71.0, V.x), fy, 1, 8 + k % 9), Color(.45, .42, .6, .5))
	if fx == "fall": _chr(cv, "hero", {x=0, y=0, d=0, f="G", mv=false, at=ft}, Vector2(cx + roundf(sin(ft * 1.7) * 5), V.y / 2 + 14 + sin(ft * 3) * 4 - 90 * maxf(0, 1 - ft / .6)))
	var by: float = bot - 16
	for q in drip: cv.draw_rect(Rect2((Vector2(cx, by) + q).round(), Vector2(2, 1)), Color(.45, .05, .1, .8))
	var dr := []
	for q in o: dr.append([by + q[2], q[0], q])
	for n in a: dr.append([by + a[n].y, n, null])
	dr.sort_custom(func(p, q): return p[0] < q[0])
	for q in dr:
		if q[2] != null:
			var n: String = "o_" + q[1] if q[1] != "fire" else "o_fire%d" % (int(m.clock * 5) % 2); var z: Array = m.PX.IMG[n]; var fy := roundf(sin(m.clock * 2) * 2) if q[1] == "ring" else 0.0
			if q[1] == "ring": for k in 3: cv.draw_circle(Vector2(cx + q[2][1], q[0] - 6 + fy), 16 - k * 4, Color(.6, .3, 1, .10))
			cv.draw_texture_rect(m.tx["p_" + n], Rect2((Vector2(cx + q[2][1] - z[0] / 2.0, q[0] - z[1] + fy)).round(), Vector2(z[0], z[1])), false)
		else: _chr(cv, q[1], a[q[1]], Vector2(cx + a[q[1]].x, q[0]))
	if fx == "slam" and ft > 1.0 and ft < 2.0: _dust(cv, Vector2(cx + a.hero.x, by + a.hero.y), ft - 1.0)
	if li.size(): _light(cv, V, Vector2(cx + (roundf(a.hero.x / 2) * 2 if li.size() > 4 and a.has("hero") else float(li[0])), by + li[1] - 8), li[2], li[3])
	cv.draw_set_transform(Vector2.ZERO)
	if fx == "stab" and ft >= 1.0 and ft < 1.8: m.rc(0, 0, m.UV.x, r.size.y, Color(.75, .05, .08, .75 * (1 - (ft - 1.0) / .8)))
	if fx == "rage" and ft < .5: m.rc(0, 0, m.UV.x, r.size.y, Color(.8, .08, .05, .5 * (1 - ft / .5)))
	if hbk > 0: _beat(cv, r)
	if fx == "violet" and ft < 1.6: m.rc(0, 0, m.UV.x, r.size.y, Color(.55, .25, 1, .8 * (1 - ft / 1.6)))
	var k := 0.0 # 어두워진 정도
	match tr:
		1, 4: k = tt / OUT
		2: k = 1.0
		3: k = 1.0 - tt / (IN if fx != "slam" else .3)
	if fx == "slam" and tr == 0: k = clampf((ft - 2.2) / .8, 0, 1) if ft < 3.4 else clampf(1 - (ft - 3.4) / IN, 0, 1) # 떨어진 뒤 정신을 잃는다
	if k > 0: m.rc(0, 0, m.UV.x, r.size.y, Color(.02, .015, .035, smoothstep(0.0, 1.0, k)))
func _dust(cv: CanvasItem, p: Vector2, u: float) -> void: # 쿵: 돌가루와 먼지
	for k in 22:
		var s := -1.0 if k % 2 else 1.0; var z := 6 + k * 1.9; var q := p + Vector2(s * (8 + z * sqrt(u)), -sin(minf(1, u * 1.4) * PI) * (4 + k * 7 % 17))
		cv.draw_rect(Rect2(q.round(), Vector2(1 + k % 3, 1 + k % 2)), Color(.62, .58, .72, .9 * (1 - u)))
func _beat(cv: CanvasItem, r: Rect2) -> void: # 두근, 두근. 가장자리부터 붉게
	if veg == null:
		var im := Image.create(96, 48, false, Image.FORMAT_RGBA8)
		for y in 48:
			for x in 96: im.set_pixel(x, y, Color(1, 1, 1, smoothstep(.45, 1.3, Vector2(x / 47.5 - 1, y / 23.5 - 1).length())))
		veg = ImageTexture.create_from_image(im)
	var p := exp(-hbt * 6.0) + (.7 * exp(-(hbt - .26) * 6.0) if hbt > .26 else 0.0)
	cv.draw_texture_rect(veg, r, false, Color(.72, .02, .06, hbk * clampf(.16 + .46 * p, 0, .62)))
func act(n: String, q: Dictionary) -> Array: # 연출 동작: [그림, 칸]. 없으면 빈 배열
	var b := "b" if blood else ""; var u: float = q.at
	match q.f:
		"T":
			if u > 3.0: return []
			return ["stab", 0 if u < .25 else (2 if u < .5 else (3 if u < .9 else (4 if u < .98 else (5 + mini(3, int((u - .98) / .14)) if u < 2.6 else 3))))]
		"S":
			if u < 1.0: return []
			var k := 1
			for e in [.2, .45, .85, 1.3, 1.75, 2.2, 2.7]: if u - 1.0 > e: k += 1
			return ["hurtb", k]
		"L":
			if fx == "slam" and ft < 1.0: return ["dropb", 5]
			return ["down" + b, 8 if q.still else mini(8, int(q.s0) + int(u / .32))]
		"U":
			var k := 8 - int(u / .3)
			return ["down", k] if k > 0 else []
		"W", "E":
			if q.f == "E" and q.e >= .5: return ["dropb", 2 + int(m.clock / .1) % 6]
			return ["limpb", 1 + int(m.clock / .19) % 8 if q.mv else 0]
		"R": return ["crawlb", 1 + int(m.clock / .26) % 8 if q.mv else 0]
		"N": return ["kneel" + b, mini(8, int(q.s0) + int(u / .3))]
		"K", "H": return ["kn_" + n, mini(7, int(u / .17)) if q.f == "K" and u < 1.3 else 7 + int(m.clock * 1.1) % 2]
		"G": return ["dropb", 2 + int(m.clock / .1) % 6]
	return []
func _chr(cv: CanvasItem, n: String, q: Dictionary, p: Vector2) -> void:
	var k := spr(n); var c: Dictionary = m.PX.CHARS[k]; var d: int = q.d; var f: int = [0, 1, 2, 1][int(m.clock * 3 + q.x * .1) % 4]
	if q.f == "D": return
	if fx == "rage" and n == "hero" and ft < 1.6: p.x += int(m.clock * 30) % 2
	var ac := act(n, q)
	if ac.size():
		var lie: bool = q.f in ["L", "R"] or (q.f == "U" and ac[1] > 5); var key: String = "x_" + ac[0]
		if fx == "slam" and q.f == "L" and ft < 1.0: p.y -= roundf(130 * maxf(0, 1 - ft / 1.0) ** .5) if ft > .7 else 400.0; lie = false
		if q.f == "E" and q.e > .5: p.y += roundf(170 * (q.e - .5) ** 2); p.x += 2
		elif q.f != "G": cv.draw_rect(Rect2(p.round() + (Vector2(-15, -3) if lie else Vector2(-8, -2)), Vector2(30, 4) if lie else Vector2(16, 3)), Color(0, 0, 0, .35))
		if blood and q.f == "L" and (q.still or q.at > 2) and (fx != "slam" or ft > 1.4): # 번지는 핏자국
			var w := minf(13, 4 + q.at * .8); cv.draw_rect(Rect2((p + Vector2(-w * .5 + 3, -2)).round(), Vector2(roundf(w), 3)), Color(.38, .03, .08, .75)); cv.draw_rect(Rect2((p + Vector2(-w * .8 + 3, -1)).round(), Vector2(roundf(w * 1.6), 1)), Color(.38, .03, .08, .75))
		if not btx.has(key): btx[key] = load("res://art/px/%s.png" % key)
		var rs := Rect2(ac[1] * 48, 0, 48, 48)
		if q.d == 3 and not ac[0].begins_with("drop"): rs.size.x = -48
		cv.draw_texture_rect_region(btx[key], Rect2(p.round() + Vector2(-24, -c.foot), Vector2(48, 48)), rs); return
	if q.f == "E": q.f = ""
	if q.f == "C": # 카운터 안쪽: 윗몸만 보인다
		var cs := Rect2(f * c.w, mini(d, 2) * c.h + c.top - 2, c.w, 23); if d == 3: cs.size.x = -cs.size.x
		cv.draw_texture_rect_region(m.tx["c_" + k], Rect2(p + Vector2(-c.cx, -23), Vector2(c.w, 23)), cs); return
	if q.mv: d = 3 if q.tx > q.x + 1 else (2 if q.tx < q.x - 1 else (1 if q.ty < q.y else 0)); f = 0
	var wk: bool = q.mv and c.a.has("walk")
	if q.mv and not wk: p.y -= absf(roundf(sin(m.clock * 13) * 2))
	if q.f == "J" and not q.mv: var j := fmod(q.at, 1.1) if bg == "train" else minf(q.at, 1.1); p.x += (roundf(sin(minf(1, j / .3) * PI) * 9)) * (1 if d == 3 else -1)
	var col: int = c.a.idle[0] + f
	if wk: col = c.a.walk[0] + int(m.clock / .13) % 4
	elif q.f == "J" and c.a.has("atk"): var jt := fmod(q.at, 1.1) if bg == "train" else minf(q.at, 1.1); if jt < .44: col = c.a.atk[0] + int(jt / .11)
	p = p.round(); var src := Rect2(col * c.w, mini(d, 2) * c.h, c.w, c.h); var off := Vector2(-c.cx, -c.foot)
	if d == 3: src.size.x = -src.size.x; off.x = c.cx - c.w
	cv.draw_rect(Rect2(p + Vector2(-8, -2), Vector2(16, 3)), Color(0, 0, 0, .35)); cv.draw_texture_rect_region(m.tx["c_" + k], Rect2(p + off, Vector2(c.w, c.h)), src)
func _void(cv: CanvasItem, V: Vector2) -> void: # 목소리만 있는 어둠: 보랏빛 불티와 느리게 뛰는 고리
	var c := V / 2; var b := .5 + .5 * sin(m.clock * 1.6)
	for k in 5: cv.draw_arc(c, 18 + k * 9 + b * 4, 0, TAU, 40, Color(.55, .3, .95, .30 - k * .055), 1)
	for k in 46:
		var an: float = k * 2.4 + m.clock * (.12 + k % 4 * .05); var rr: float = fposmod(k * 17.0 - m.clock * 9, 100) + 12
		cv.draw_rect(Rect2((c + Vector2.from_angle(an) * Vector2(rr * 1.5, rr * .8)).round(), Vector2(1 + k % 2, 1 + k % 2)), Color(.7, .5, 1, clampf(1.1 - rr / 100, 0, .8)))
	var z: Array = m.PX.IMG["o_ring"]; cv.draw_texture_rect(m.tx["p_o_ring"], Rect2((c - Vector2(z[0], z[1]) / 2).round(), Vector2(z[0], z[1])), false, Color(1, 1, 1, .55 + .45 * b))
func _light(cv: CanvasItem, V: Vector2, c: Vector2, rad: float, dk: float) -> void:
	var key := [V, c, rad, dk]
	if key != gk:
		gk = key; var im := Image.create(int(V.x / 2) + 1, int(V.y / 2) + 1, false, Image.FORMAT_RGBA8)
		for y in im.get_height():
			for x in im.get_width(): im.set_pixel(x, y, Color(.02, .015, .05, dk * smoothstep(.15, 1.0, (Vector2(x * 2, y * 2) - c).length() / rad)))
		glow = ImageTexture.create_from_image(im)
	cv.draw_texture_rect(glow, Rect2(Vector2.ZERO, glow.get_size() * 2), false)
