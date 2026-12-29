extends Talk
# Every computer plays the song itself and judges its own players against its own ears, so that no network delay counts. The result travels in Pad.ext.
const AHEAD := 1.9
const WIN := .17
const LEAD_ := 1.6            # silence before the song
const WORD := [["Miss", "Daneben"], ["OK", "Okay"], ["Good!", "Gut!"], ["Perfect!", "Perfekt!"]]
const WCOL := [Color("#ff8a7a"), Color("#e9d8b8"), Color("#8fd0ff"), Color("#ffd84a")]
var HAND := Game.testing and OS.get_cmdline_user_args().has("hand")
var chart := {}
var js := {}                  # seat -> own judgement of the seats at this computer (host: bots too)
var res := {}                 # host: seat -> [score, streak, count, last word, best streak, hits]
var song: AudioStreamPlayer
var now := -9.0
var going := false
var road: Road
var words := {}
var was := {}
var arm := {}
func load_chart(k: int) -> void: chart = JSON.parse_string(FileAccess.get_file_as_string("res://modules/beat/chart.json"))[k]
func fresh() -> Dictionary: return {"s": 0, "c": 0, "q": 0, "j": 0, "b": 0, "h": 0, "done": {}, "off": 0.0, "ds": [], "miss": 0}
func setup() -> void:
	start_talk(3.6); K["song"] = rng.randi() % 2; load_chart(K.song); say(["I composed this. With a saucepan.", "Das hab ich komponiert. Mit einem Kochtopf."])
	for i in ids: res[i] = [0, 0, 0, 0, 0, 0]
func next(s: String) -> void:
	if s == "hello": say(["", ""]); begin("song", LEAD_ + chart.len + 1.2, false)
	elif s == "song":
		for i in ids: score(i, res[i][0])
		K["res"] = res.duplicate(true); var l := leader(); cheer([l]); tell(["%s has rhythm. The rest has fun." % Game.me.nm(l), "%s hat Rhythmus. Der Rest hat Spaß." % Game.me.nm(l)]); begin("show", 8.0, false, 1.2)
	else: over = true
func bot(i: int, p: Pad, _dt: float) -> void:       # only for the test of the judge: hands that are 90 ms late
	p.move = Vector2.ZERO
	if HAND and js.has(i): for k in chart.n.size(): if not js[i].done.has(k) and absf(now - chart.n[k][0] - .09) < .012: p.tap(int(chart.n[k][1]))
func lit() -> Array: return ids.filter(func(i: int) -> bool: return res[i][1] >= 10) if step_ == "song" else []
func tick(dt: float) -> void:
	if step_ == "song":
		var t: float = time - (limit - LEAD_ - chart.len - 1.2) - LEAD_; var most: int = chart.n.filter(func(n: Array) -> bool: return n[0] < t + 1.0).size()
		for i in ids:
			if Game.is_bot(Game.me.seat(i)) and not HAND: bot_play(i, t); res[i] = out(js[i]); continue
			var e: Array = pad(i).ext
			if e.size() == 6 and e.all(func(x: Variant) -> bool: return x is int and x >= 0) and e[0] <= most * 40 and e[4] <= most and e[5] <= most and e[3] < 4: res[i] = e.duplicate()
		S["b"] = ids.map(func(i: int) -> Array: return res[i].slice(0, 4))
	super(dt)
func out(j: Dictionary) -> Array: return [j.s, j.c, j.q, j.j, j.b, j.h]
func note_(j: Dictionary, k: int, q: int) -> void:         # note k is judged with quality 0..3
	j.done[k] = 1; j.q = (j.q + 1) % 1000; j.j = q
	if q == 0: j.c = 0; j.miss += 1; return
	j.c += 1; j.h += 1; j.b = maxi(j.b, j.c); j.s += [0, 4, 7, 10][q] * mult(j.c)
static func mult(c: int) -> int: return mini(4, 1 + c / 10)
func bot_play(i: int, t: float) -> void:
	if not js.has(i): js[i] = fresh()
	var j: Dictionary = js[i]; var k: int = j.done.size()
	if k < chart.n.size() and t > chart.n[k][0] + .03 + (i * 13 + k * 7) % 5 * .012: var g := rng.randf() + .07 * sin(i * 7.7); note_(j, k, 0 if g < .1 else 1 if g < .2 else 2 if g < .5 else 3)
func press(i: int, lane: int) -> void:
	var j: Dictionary = js[i]; var t: float = now - j.off; var b := -1; var other := false
	for k in chart.n.size():
		var d: float = t - chart.n[k][0]
		if d < -WIN: break
		if d > WIN or j.done.has(k): continue
		if int(chart.n[k][1]) != lane: other = true; continue
		if b < 0 or absf(d) < absf(t - chart.n[b][0]): b = k
	if b < 0:
		if other: j.c = 0; j.q = (j.q + 1) % 1000; j.j = 0; Sfx.play("empty", 1.4, -10)
		return
	var dd: float = t - chart.n[b][0]; note_(j, b, 3 if absf(dd) <= .06 else 2 if absf(dd) <= .11 else 1); j.ds.append(now - chart.n[b][0]); road.hit(lane, Game.me.color(i), b)
	if j.ds.size() > 14: j.ds.pop_front()
	if j.ds.size() >= 5: var s: Array = j.ds.duplicate(); s.sort(); j.off = clampf(lerpf(j.off, s[s.size() / 2], .35), -.08, .22)       # slow television, slow phone, slow finger
func judge() -> void:
	for x in Game.me.seats if HAND else Game.me.my_seats():
		var i: int = x.id
		if not i in ids or Game.is_bot(x) and not HAND: continue
		var p := pad(i)
		if not js.has(i): js[i] = fresh(); was[i] = p.cnt.duplicate(); arm[i] = false
		for b in 3: if p.cnt[b] != was[i][b]: press(i, b)
		was[i] = p.cnt.duplicate()
		if p.move.length() < .4: arm[i] = true
		elif p.move.length() > .6 and arm[i]: arm[i] = false; press(i, 1 if absf(p.move.y) > absf(p.move.x) else 0 if p.move.x < 0 else 2)
		for k in chart.n.size():
			if chart.n[k][0] > now - js[i].off - WIN: break
			if not js[i].done.has(k): note_(js[i], k, 0)
		p.ext = out(js[i])
func build() -> void: super(); song = AudioStreamPlayer.new(); add_child(song)
func view(dt: float) -> void:
	super(dt)
	if K.ph != "song":
		if going: going = false; song.stop()
		return
	if not going:
		going = true; js = js if ids.any(func(i: int) -> bool: return js.has(i) and Game.is_bot(Game.me.seat(i))) else {}; now = -LEAD_; load_chart(K.song); song.stream = load("res://modules/beat/%s.ogg" % ["jam", "attic"][K.song]); song.volume_db = linear_to_db(maxf(.3, Cfg.d.music)); Sfx.cur = ""
		if Sfx.mus: Sfx.mus.create_tween().tween_property(Sfx.mus, "volume_db", -60.0, .7)
	now += dt
	if now >= 0 and not Game.testing:
		if not song.playing and now < .5: song.play(now)
		if song.playing: var at := song.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency(); now = at if absf(at - now) > .12 else lerpf(now, at, .06)
	judge(); road.now = now; road.queue_redraw()
	var b: Array = S.get("b", [])
	for k in b.size():
		var i: int = ids[k]; var w: Dictionary = words.get(i, {}); figs[i].mood = "dance" if now > 0 else ""; shown[i] = b[k][0]; desks[i].pts.text = str(b[k][0])
		if w.is_empty() or not is_instance_valid(w.l) or w.q == b[k][2]: continue
		w.q = b[k][2]; w.l.text = L.p(WORD[b[k][3]]); w.l.add_theme_color_override("font_color", WCOL[b[k][3]]); UI.bounce(w.l, .7, .15); w.n.text = "×%d" % mult(b[k][1]) + ("  %d" % b[k][1] if b[k][1] > 2 else "") if b[k][1] > 0 else " "
		if b[k][3] == 0: figs[i].act("hurt")
func page() -> void:
	if K.ph == "song":
		road = Road.new(); box.add_child(road); road.size = Vector2(900, 560); road.position = Vector2(box.size.x / 2 + 168 - 450, 84); road.notes = chart.n if chart.has("n") else []; road.bpm = 118.0 if K.song == 0 else 108.0
		if road.notes.is_empty(): load_chart(K.song); road.notes = chart.n
		for i in ids:
			var v := at_(Vector3(desks[i].at.x, 2.5, .9), 150); var l := UI.outline(UI.text(" ", 26, UI.CREAM, 1000, true), 12); var n := UI.outline(UI.text(" ", 24, UI.GOLD, 900, true), 10); v.add_child(l); v.add_child(n); words[i] = {"l": l, "n": n, "q": 0}
		return
	var v := sheet(1200); title(v, L.t("Applause!", "Applaus!"), 60, UI.ORANGE); var o: Array = K.res.keys(); o.sort_custom(func(x: int, y: int) -> bool: return K.res[x][0] > K.res[y][0]); var g := grid(v, 2 if o.size() > 4 else 1); g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for k in o.size():
		var i: int = o[k]; var c := card(g, "%d.  %s   %d" % [k + 1, Game.me.nm(i), K.res[i][0]], Game.me.color(i), 32, 540); small_(c, L.t("Best streak %d  ·  %d %% hit", "Beste Serie %d  ·  %d %% getroffen") % [K.res[i][4], roundi(100.0 * K.res[i][5] / chart.n.size())], 22, ink(Game.me.color(i))).custom_minimum_size.x = 480; pop_in(c.get_parent(), .2 + (o.size() - k) * .22, "pop", 1 + (o.size() - k) * .08)

class Road extends Control:
	const COL := [Color("#4f9bf0"), Color("#f7c325"), Color("#f0604f")]
	var now := -9.0
	var notes := []
	var bpm := 120.0
	var hits := []
	var gone := {}
	func hit(l: int, c: Color, k: int) -> void:
		hits.append([l, c, now])
		if Game.me.own_screen(): gone[k] = 1
	func at(l: float, t: float) -> Array:          # lane, seconds until the line -> place and size
		var u := clampf(1 - t / AHEAD, 0, 1.12); u = u * u * .72 + u * .28; var s := lerpf(.34, 1, u); return [Vector2(size.x / 2 + (l - 1) * 215 * s, lerpf(10, size.y - 85, u)), s]
	func quad(l0: float, l1: float, t0: float, t1: float, c: Color) -> void: draw_colored_polygon(PackedVector2Array([at(l0, t0)[0], at(l1, t0)[0], at(l1, t1)[0], at(l0, t1)[0]]), c)
	func mark(l: int, p: Vector2, r: float, c: Color) -> void:
		var d: Vector2 = [Vector2.LEFT, Vector2.UP, Vector2.RIGHT][l]; var n := d.orthogonal(); draw_colored_polygon(PackedVector2Array([p + d * r * .55, p - d * r * .35 + n * r * .5, p - d * r * .35 - n * r * .5]), c)
	func _draw() -> void:
		for q in 12: quad(-.62, 2.62, AHEAD * (1 - q / 12.0), AHEAD * (1 - (q + 1) / 12.0), Color("#2a1f3d"))
		quad(-.62, 2.62, 0, -.22, Color("#2a1f3d"))
		for l in 3: for q in 8: quad(l - .47, l + .47, AHEAD * (1 - q / 8.0), AHEAD * (1 - (q + 1) / 8.0), COL[l].darkened(.62))
		var bt := 60 / bpm; var b := ceilf(now / bt)
		while b * bt - now < AHEAD: var a := at(-.6, b * bt - now); var c := at(2.6, b * bt - now); draw_line(a[0], c[0], Color(1, 1, 1, .32 if int(b) % 4 == 0 else .1), 3 if int(b) % 4 == 0 else 2); b += 1
		for l in 3: var a := at(l, 0); draw_circle(a[0], 62, UI.DARK, true, -1, true); draw_circle(a[0], 54, COL[l].darkened(.45), true, -1, true); mark(l, a[0], 50, COL[l].lightened(.2))
		for h in hits: var e: float = (now - h[2]) / .28; var a := at(h[0], 0); draw_arc(a[0], 58 + e * 46, 0, TAU, 40, Color(h[1], 1 - e), 12 * (1 - e) + 2, true)
		hits = hits.filter(func(h: Array) -> bool: return now - h[2] < .28)
		for k in range(notes.size() - 1, -1, -1):
			var t: float = notes[k][0] - now
			if t > AHEAD or t < -.2 or gone.has(k): continue
			var l := int(notes[k][1]); var a := at(l, t); var r: float = 52 * a[1]; var al := 1.0 if t > 0 else 1 + t / .2; draw_circle(a[0] + Vector2(0, 7 * a[1]), r, Color(COL[l].darkened(.5), al), true, -1, true); draw_circle(a[0], r, Color(COL[l], al), true, -1, true); draw_circle(a[0], r * .72, Color(UI.CREAM, al), true, -1, true); mark(l, a[0], r * .9, Color(UI.DARK, al))
