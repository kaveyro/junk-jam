extends Cars
const TR := [[Vector2(-16, 9), Vector2(-3, 10.5), Vector2(4, 6), Vector2(12, 10), Vector2(19, 6), Vector2(17, -2), Vector2(9, -1), Vector2(6, -7), Vector2(-2, -10), Vector2(-8, -5), Vector2(-4, 1), Vector2(-10, 3.5), Vector2(-14, -4), Vector2(-20, -3), Vector2(-20.5, 5)],
	[Vector2(-18, 8), Vector2(0, 10.5), Vector2(17, 9), Vector2(20, 2), Vector2(12, -.5), Vector2(3, 3.5), Vector2(-4, 1.5), Vector2(0, -4), Vector2(11, -6.5), Vector2(9, -10.5), Vector2(-6, -10), Vector2(-16, -8.5), Vector2(-20, -1)],
	[Vector2(-15, 10), Vector2(-8, 4), Vector2(0, 9.5), Vector2(9, 9.5), Vector2(11, 3), Vector2(19, 4), Vector2(20, -5), Vector2(12, -10), Vector2(5, -5), Vector2(-2, -9), Vector2(-9, -3), Vector2(-16, -9), Vector2(-20.5, -2), Vector2(-20, 6)]]
const LAPS := 5
const HALF := 2.5
var cv := PackedVector2Array()
var prog := {}                  # distance driven along the track
var items := {}
var boxes: Array = []           # [track index, wait]
var oil: Array = []             # [pos, owner]
var roc: Array = []             # [pos, vel, owner, n, target]
var done := []
var n := 0
var bx := []
var on_ := {}
var rn := {}
var tags := {}
var grace := 14.0                # once the winner is home the others have this long
var place := {}
func curve() -> void:
	var a: Array = TR[K.t]; cv.clear()
	for i in a.size(): for k in 12: cv.append(a[i].cubic_interpolate(a[(i + 1) % a.size()], a[i - 1], a[(i + 2) % a.size()], k / 12.0))
func setup() -> void:
	K = {"t": rng.randi() % TR.size()}; curve(); area = Rect2(-24, -13.5, 48, 27)
	for k in ids.size(): var i := cv.size() - 4 - k * 2; var d := (cv[(i + 1) % cv.size()] - cv[i]).normalized(); var p := cv[i] + d.orthogonal() * (1.0 if k % 2 else -1.0); add_pl(ids[k], Vector3(p.x, 0, p.y), atan2(d.x, d.y)); prog[ids[k]] = i - cv.size(); items[ids[k]] = ""
	for i in 3: var c := int(cv.size() * (i + .6) / 3.3); for s: float in [-1.4, 0, 1.4]: boxes.append([c, s, 0.0])
	S = {"b": boxes.map(func(b: Array) -> bool: return true), "o": oil, "r": roc, "i": items, "g": prog, "d": done, "w": {}}; pack()
func pads() -> Array: return [int(cv.size() * .16), int(cv.size() * .5), int(cv.size() * .83)]
func bpos(b: Array) -> Vector3: var d: Vector2 = (cv[(b[0] + 1) % cv.size()] - cv[b[0]]).normalized().orthogonal() * b[1]; return Vector3(cv[b[0]].x + d.x, 0, cv[b[0]].y + d.y)
func nearest(p: Vector3, around: int, span := 12) -> int:
	var b := around; var bd := INF
	for k in range(-span, span + 1):
		var d := cv[posmod(around + k, cv.size())].distance_squared_to(Vector2(p.x, p.z))
		if d < bd: bd = d; b = around + k
	return b
func tick(dt: float) -> void:
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i); var fin: bool = i in done
		if fin: p = Pad.new(); aim_track(i, p, 5)
		var g := nearest(o.p, prog[i]); if g > prog[i] or g > prog[i] - 6:
			if not fin and g / cv.size() > prog[i] / cv.size() and prog[i] >= 0 and g / cv.size() == LAPS - 1 and not o.get("last", false): o["last"] = true; fx("at", [o.p, ["Last lap!", "Letzte Runde!"], UI.GOLD]); snd("ding")
			prog[i] = g
		o["pad"] = o.get("pad", 0.0) - dt
		for q: int in pads(): if o.pad <= 0 and absi(posmod(g, cv.size()) - q) < 2 and Vector2(o.p.x, o.p.z).distance_to(cv[q]) < 1.5: var e: Vector2 = (cv[(q + 1) % cv.size()] - cv[q]).normalized(); o.pad = 1.0; o.v += Vector3(e.x, 0, e.y) * 11; snd("boost"); fx("wave", [o.p, 1.6, Color("#7fe0ff")])
		var off := cv[posmod(g, cv.size())].distance_to(Vector2(o.p.x, o.p.z)); drive(i, p, dt, (12.0 if off < HALF else 6.5) * (.7 if fin else 1.0) * (1 + .0025 * clampf(lead() - g, 0, 40)), 26, 5.0, 5.2)
		if off > 6: var c := cv[posmod(g, cv.size())]; o.p = Vector3(c.x, 3, c.y); o.v = Vector3.ZERO; o.safe = 1
		if prog[i] >= cv.size() * LAPS and not fin: done.append(i); snd("right"); fx("say", ["%d. %s" % [done.size(), Game.me.nm(i)], Game.me.color(i)]); fx("burst", [o.p + Vector3.UP, Game.me.color(i), 30]); if done.size() == 1: snd("win"); fx("wave", [o.p, 5.0, UI.GOLD])
		for b in boxes: if b[2] <= 0 and bpos(b).distance_to(o.p) < 1.4: b[2] = 5.0; snd("coin"); if items[i] == "": var back := float(place.get(i, 1)) / ids.size(); items[i] = "oil" if rng.randf() > .25 + back * .65 else ["rocket", "boost"][rng.randi() % 2]
		for x in oil.duplicate(): if x[0].distance_to(o.p) < 1.2 and (x[1] != i or time > x[2] + 1.5) and o.safe <= 0: oil.erase(x); spin(i)
		if p.hit[1] and items[i] != "" and not fin:
			var d := Vector3(sin(o.f), 0, cos(o.f))
			match items[i]:
				"oil": oil.append([o.p - d * 1.8, i, time]); snd("splash")
				"boost": o.v += d * 14; o.fuel = 1.0; snd("boost")
				"rocket":
					n += 1; var tgt := 0; var bd := 1e9
					for e in ids: if prog[e] > prog[i] and prog[e] - prog[i] < bd and not e in done: bd = prog[e] - prog[i]; tgt = e
					roc.append([o.p + d * 1.8 + Vector3.UP * .6, d * 20, i, n, tgt, 0.0]); snd("whoosh")
			items[i] = ""
	for b in boxes: b[2] -= dt
	for r in roc.duplicate():
		r[5] += dt
		if r[4]: r[1] = r[1].slerp((pl[r[4]].p + Vector3.UP * .6 - r[0]).normalized() * 20, minf(1, dt * 5)) if r[1].normalized().dot((pl[r[4]].p - r[0]).normalized()) > -.98 else r[1].rotated(Vector3.UP, dt * 4)
		r[0] += r[1] * dt
		for i in ids: if i != r[2] and roc.has(r) and pl[i].safe <= 0 and pl[i].p.distance_to(r[0]) < 1.4: roc.erase(r); fx("boom", [r[0], 1.8]); spin(i)
		if r[5] > 2.6: roc.erase(r)
	crash(.9); S = {"b": boxes.map(func(b: Array) -> bool: return b[2] <= 0), "o": oil.map(func(x: Array) -> Vector3: return x[0]), "r": roc.map(func(r: Array) -> Array: return [r[0], r[1], r[3]]), "i": items, "g": prog, "d": done, "w": place}; pack()
	var r := rank(); for k in r.size(): place[r[k][0]] = k + 1
	if done: grace -= dt
	if done.size() >= maxi(1, ids.size() - 1) or grace <= 0: over = true
func lead() -> int: return prog.values().max()
func spin(i: int) -> void: pl[i].stun = 1.0; pl[i].v = pl[i].v * .2 + Vector3.UP * 8; pl[i].safe = 1.6; snd("wrong")
func rank() -> Array: var r := done.map(func(i: int) -> Array: return [i]); var a := ids.filter(func(i: int) -> bool: return not i in done); a.sort_custom(func(x: int, y: int) -> bool: return prog[x] > prog[y]); return r + a.map(func(i: int) -> Array: return [i])
func chip(id: int) -> String: return "" if not S.has("g") else "%d." % (S.d.find(id) + 1) if id in S.d else "%s%d/%d %s" % ["%d· " % S.w[id] if S.w.has(id) else "", clampi(S.g[id] / cv.size() + 1, 1, LAPS), LAPS, {"rocket": "➹", "oil": "●", "boost": "»", "": ""}[S.i[id]]]
func aim_track(id: int, p: Pad, ahead: int) -> void: var t := cv[posmod(prog[id] + ahead, cv.size())]; p.move = (t + Vector2(sin(id * 3.0), cos(id * 5.0)) * .9 - Vector2(pl[id].p.x, pl[id].p.z)).normalized()
func bot(id: int, p: Pad, _dt: float) -> void:
	aim_track(id, p, 5 + id % 3); var a := (cv[posmod(prog[id] + 4, cv.size())] - cv[posmod(prog[id], cv.size())]).angle_to(cv[posmod(prog[id] + 12, cv.size())] - cv[posmod(prog[id] + 8, cv.size())]); p.press(0, absf(a) < .35 and pl[id].get("fuel", 1.0) > .3)
	if items[id] != "" and rng.randf() < .012: p.tap(1)
func build() -> void:
	curve(); Make.world(self, Color("#e0733f"), Color("#fbe3b2"), knob.has("dark")); camera(Vector3(0, 34, 20), Vector3(0, 0, -.6), 42); board(Vector3(50, 1, 29), Color("#b87848"), Color("#5c3b2a"));
	for layer in 2:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP); var w := HALF + (.35 if layer == 0 else 0.0)
		for i in cv.size() + 1: var a := cv[i % cv.size()]; var d := (cv[(i + 1) % cv.size()] - cv[(i - 1 + cv.size()) % cv.size()]).normalized().orthogonal(); st.set_normal(Vector3.UP); st.add_vertex(Vector3(a.x + d.x * w, .02 + layer * .02, a.y + d.y * w)); st.set_normal(Vector3.UP); st.add_vertex(Vector3(a.x - d.x * w, .02 + layer * .02, a.y - d.y * w))
		var m := Make.mat([Color("#f8ebcf"), Color("#4c4a52")][layer], .8).duplicate() as StandardMaterial3D; m.cull_mode = BaseMaterial3D.CULL_DISABLED; Make.add(self, st.commit(), m)
	var j := Junk.new(); var wb := func(sz: Vector3, c: Color, p: Vector3, y: float) -> void: j.box(sz, c, p, Vector3(0, y, 0), .005)
	for i in range(0, cv.size(), 4): var d := cv[(i + 1) % cv.size()] - cv[i]; wb.call(Vector3(.14, .02, .9), Color("#e8c36a"), Vector3(cv[i].x, .05, cv[i].y), atan2(d.x, d.y))
	for i in cv.size(): var d := (cv[(i + 1) % cv.size()] - cv[i]).normalized(); for x: float in [-1.0, 1.0]: var q := cv[i] + d.orthogonal() * x * (HALF + .1); wb.call(Vector3(.3, .1, .75), Color("#e0533c") if i % 2 else Color("#f8ebcf"), Vector3(q.x, .05, q.y), atan2(d.x, d.y))
	var s := cv[0]; var sd := cv[1] - cv[0]; for y in 3: for x in 8: var q := Vector3((x - 3.5) * .62, .055, (y - 1) * .62).rotated(Vector3.UP, atan2(sd.x, sd.y)); wb.call(Vector3(.6, .02, .6), Color.WHITE if (x + y) % 2 else Color("#1b1210"), Vector3(s.x, 0, s.y) + q, atan2(sd.x, sd.y))
	for c in pads(): var d := cv[(c + 1) % cv.size()] - cv[c]; var a := atan2(d.x, d.y); wb.call(Vector3(2.6, .05, 2.2), Color("#2f9fc0"), Vector3(cv[c].x, .06, cv[c].y), a); for k in 2: for x: float in [-1.0, 1.0]: wb.call(Vector3(1.0, .03, .28), Color("#d8f4ff"), Vector3(cv[c].x, .1, cv[c].y) + Vector3(x * .33, 0, k * .8 - .5).rotated(Vector3.UP, a), a + x * .7)
	var pr := RandomNumberGenerator.new(); pr.seed = K.t + 3; var put := []
	for k in 160:
		var q := Vector2(pr.randf_range(-22.5, 22.5), pr.randf_range(-12, 12)); var c := INF; for x in cv: c = minf(c, x.distance_to(q))
		if c < HALF + 1.6 or put.any(func(o: Vector2) -> bool: return o.distance_to(q) < 3.2) or put.size() > 16: continue
		put.append(q); j.thing(["domino", "crayon", "button", "brick", "die", "books", "ring", "peg", "tree", "cassette"][pr.randi() % 10], Vector3(q.x, 0, q.y), pr.randf() * TAU, .95, k)
	j.bake(self, .7); decor(Junk.TOYS, Color("#8a5a3c"), Rect2(-25, -14.5, 50, 29), -1.3, 9)
	if S.has("b"):
		for i in 3: var c := int(cv.size() * (i + .6) / 3.3); for x: float in [-1.4, 0, 1.4]: var b := Make.box(self, Vector3.ONE * .85, UI.GOLD, bpos([c, x]) + Vector3.UP * .6, .12); Make.label(b, "?", Vector3(0, .1, 0), 70, UI.DARK).outline_size = 0; bx.append(b)
	make_cars()
func view(dt: float) -> void:
	show_cars(dt)
	for i in bx.size(): bx[i].visible = S.b[i]; bx[i].rotation.y += dt * 2
	sync(on_, S.o.map(func(p: Vector3) -> Array: return [str(p), p]), func(x: Array) -> Node3D: return Make.add(self, Make.tube(1.0, 1.1, .06), Make.mat(Color("#1d1a24"), .05), x[1] + Vector3.UP * .06))
	sync(rn, S.r.map(func(r: Array) -> Array: return [r[2], r[0], r[1]]), rocket)
	for r in S.r: rn[r[2]].position = r[0]; rn[r[2]].basis = Basis(Vector3.UP.cross(r[1]).normalized(), PI / 2)
func rocket(_x: Array) -> Node3D: var q := Make.add(self, Make.pill(.24, 1.1), Make.mat(Color("#ee4b3a"))); Make.add(q, Make.ball(.2), Make.mat(Color("#ffcf3f"), .3, 4), Vector3(0, -.6, 0)); return q
