extends Module
# Minigolf without turns. The figures balance on their balls. A hole: outline, walls [a, b], posts [c, r], spoons [centre, blades, length, speed], blocks [a, b, shift, speed], gate [centre, r, speed], sand, start, cup, way for the bots.
const Junk = preload("res://kits/junk.gd")
const HOLES := [
	{"name": ["Round the ruler", "Ums Lineal"], "out": [Vector2(-14, -7.5), Vector2(11, -7.5), Vector2(14, -4.5), Vector2(14, 4.5), Vector2(11, 7.5), Vector2(-14, 7.5)], "walls": [[Vector2(-14, 0), Vector2(6, 0)]], "posts": [[Vector2(-1, -2.6), .8], [Vector2(-5.5, -5.2), .8], [Vector2(1.5, 5.3), .8]],
		"spoons": [[Vector2(10.3, 0), 3, 2.9, 1.3]], "blocks": [], "gate": [], "sand": [Rect2(3, -7, 4, 3)], "start": Vector2(-11.5, 3.8), "cup": Vector2(-11.8, -4.4), "way": [Vector2(8, 4.6), Vector2(12.3, 0), Vector2(8, -4.6)]},
	{"name": ["Stop and go", "Berufsverkehr"], "out": [Vector2(-14, -7.5), Vector2(14, -7.5), Vector2(14, 7.5), Vector2(-14, 7.5)], "walls": [[Vector2(-7, -7.5), Vector2(-7, 1.2)], [Vector2(0, 7.5), Vector2(0, -1.2)], [Vector2(7, -7.5), Vector2(7, 1.2)]], "posts": [[Vector2(-11.2, 1.0), .7], [Vector2(3.5, .5), .9]],
		"spoons": [], "blocks": [[Vector2(-7, 3.6), Vector2(-7, 5.0), Vector2(0, 1.6), 1.2], [Vector2(0, -5.0), Vector2(0, -3.6), Vector2(0, -1.6), 1.5], [Vector2(7, 3.6), Vector2(7, 5.0), Vector2(0, 1.6), 1.8]], "gate": [], "sand": [Rect2(-5.4, -6.9, 3.4, 3)], "start": Vector2(-10.5, -5), "cup": Vector2(10.8, -4.8), "way": [Vector2(-9, 5), Vector2(-3.5, 4), Vector2(-3, -4.8), Vector2(3, -4.8), Vector2(4.5, 5), Vector2(9.6, 5)]},
	{"name": ["Pinball", "Flipper"], "out": [Vector2(-6, -7.5), Vector2(6, -7.5), Vector2(13, -3.5), Vector2(13, 3.5), Vector2(6, 7.5), Vector2(-6, 7.5), Vector2(-13, 3.5), Vector2(-13, -3.5)], "walls": [[Vector2(-3.2, -3.4), Vector2(-1.7, -2.6)], [Vector2(3.2, -3.4), Vector2(1.7, -2.6)]], "posts": [[Vector2(0, .6), 1.0], [Vector2(-4.2, 1.2), .8], [Vector2(4.2, 1.2), .8], [Vector2(-8.6, -2.2), .9], [Vector2(8.6, -2.2), .9]],
		"spoons": [[Vector2(-8, 3), 2, 2.2, 1.8], [Vector2(8, 3), 2, 2.2, -1.8]], "blocks": [], "gate": [], "sand": [], "start": Vector2(0, 6), "cup": Vector2(0, -5.6), "way": [Vector2(-1.9, 1.4), Vector2(0, -1.6)]},
	{"name": ["The carousel", "Karussell"], "out": [Vector2(-9, -7.5), Vector2(9, -7.5), Vector2(14, 0), Vector2(9, 7.5), Vector2(-9, 7.5), Vector2(-14, 0)], "walls": [], "posts": [[Vector2(-8, 0), .9], [Vector2(8, 0), .9]],
		"spoons": [], "blocks": [], "gate": [Vector2(0, 0), 3.3, .75], "sand": [Rect2(-1.5, 4.6, 3, 2.2), Rect2(-1.5, -6.8, 3, 2.2)], "start": Vector2.INF, "cup": Vector2(0, 0), "way": []}]
const HT := 34.0; const CUP := .82
var b := {}                     # seat -> {p, v, f, ch, in, shots, by}
var pts := {}; var hole := 0; var ht := 0.0; var wait := 0.0; var inn := []; var tot := {}
var figs := {}; var balls := {}; var arrow := {}; var set_: Node3D; var spin_ := []; var shown := -1; var tv := 0.0; var flag: Node3D

func rad() -> float: return .5 * lerpf(1, kn("size"), .7)
func setup() -> void:
	var o := range(HOLES.size()); for i in range(o.size() - 1, 0, -1): var j := rng.randi() % (i + 1); var x: int = o[i]; o[i] = o[j]; o[j] = x
	K = {"h": o.slice(0, 3), "n": 0}; for i in ids: pts[i] = 0; tot[i] = 0.0
	tee(); snap()
func H() -> Dictionary: return HOLES[K.h[K.n]]
func tee() -> void:
	var h := H(); inn.clear(); ht = HT + 1.4 * h.way.size(); b.clear()
	for k in ids.size():
		var p: Vector2 = Vector2.from_angle(TAU * k / ids.size() + .5) * Vector2(9, 6) if not h.start.is_finite() else h.start + Vector2((k % 3 - 1) * 1.25, (k / 3 - 1) * 1.25 + (.6 if ids.size() < 4 else 0.0)); var d: Vector2 = ((h.way[0] if h.way else h.cup) - p).normalized(); b[ids[k]] = {"p": p, "v": Vector2.ZERO, "f": d, "ch": 0.0, "up": true, "in": false, "shots": 0, "cd": 0.0}
func segs(h: Dictionary, t: float) -> Array:                 # everything that is a wall right now: [a, b, speed of the wall at a point, or null]
	var a := []; var n: int = h.out.size()
	for i in n: a.append([h.out[i], h.out[(i + 1) % n], 0.0, Vector2.ZERO])
	for w in h.walls: a.append([w[0], w[1], 0.0, Vector2.ZERO])
	for w in h.blocks: var s: Vector2 = w[2] * sin(t * w[3]); a.append([w[0] + s, w[1] + s, 0.0, w[2] * cos(t * w[3]) * w[3]])
	for w in h.spoons: for k in w[1]: a.append([w[0], w[0] + Vector2.from_angle(t * w[3] + TAU * k / w[1]) * w[2], w[3], Vector2.ZERO])
	if h.gate: for k in 6: if k != 0 and k != 3: a.append([h.gate[0] + Vector2.from_angle(t * h.gate[2] + TAU * k / 6) * h.gate[1], h.gate[0] + Vector2.from_angle(t * h.gate[2] + TAU * (k + 1) / 6) * h.gate[1], h.gate[2], Vector2.ZERO])
	return a
func roll(o: Dictionary, h: Dictionary, sg: Array, dt: float, real := false) -> void:        # one step of one ball
	var fr := .45 + .55 * kn("fric"); var sand: bool = h.sand.any(func(r: Rect2) -> bool: return r.has_point(o.p)); var l: float = o.v.length()
	if l > 0: o.v = o.v / l * maxf(0, l - ((4.2 + l * .55) * fr + (13.0 if sand else 0.0)) * dt)
	o.p += o.v * dt; var r := rad() + .2
	for s in sg:
		var q := Geometry2D.get_closest_point_to_segment(o.p, s[0], s[1]); var d: Vector2 = o.p - q; l = d.length()
		if l >= r or l < .0001: continue
		d /= l; o.p = q + d * r; var wv: Vector2 = s[3]; if s[2]: wv = (q - s[0]).orthogonal() * -s[2] if not h.gate else q.orthogonal() * -s[2]
		var rel: float = (o.v - wv).dot(d)
		if rel < 0: o.v -= d * rel * 1.78; if real and rel < -4: snd("tick", .7); fx("burst", [Vector3(q.x, .5, q.y), Color("#e8d6ae"), 5])
	for s in h.posts:
		var d: Vector2 = o.p - s[0]; l = d.length()
		if l < s[1] + rad() and l > .001: d /= l; o.p = s[0] + d * (s[1] + rad()); o.v = o.v.bounce(d) if o.v.dot(d) < 0 else o.v; o.v += d * 5; if real: fx("post", [h.posts.find(s)]); snd("pop", 1.2)
func tick(dt: float) -> void:
	var h := H()
	if wait > 0:
		wait -= dt
		if wait <= 0:
			if K.n >= 2: over = true
			else: K.n += 1; touch(); tee(); fx("say", [h_name(), UI.CREAM]); snd("go", 1.2)
		snap(); return
	ht -= dt; var sg := segs(h, time); var act := ids.filter(func(i: int) -> bool: return not b[i].in)
	for i in act:
		var o: Dictionary = b[i]; var p := pad(i); var can: bool = o.v.length() < 1.3; o.cd = maxf(0, o.cd - dt); var m := p.aim if p.aim.length() > .3 else p.move
		if m.length() > .25: var a: float = (o.f as Vector2).angle(); o.f = Vector2.from_angle(rotate_toward(a, m.angle(), (3.2 if o.ch > 0 else 9.0) * dt))
		if can and p.down(0): o.ch += dt * 1.05 * (1 if o.up else -1) * kn("speed"); o.up = false if o.ch >= 1 else true if o.ch <= .04 else o.up; o.ch = clampf(o.ch, .03, 1)
		elif o.ch > 0:
			if can: o.v = o.f * lerpf(3.5, 27, o.ch); o.shots += 1; fx("act", [i, "jump"]); snd("kick", 1.5 - o.ch * .5)
			o.ch = 0.0; o.up = true
		for k in 2: roll(o, h, sg, dt / 2, true)
		var d: Vector2 = h.cup - o.p; var l := d.length()
		if l < CUP * 1.9: o.v += d.normalized() * 13 * dt
		if l < CUP and o.v.length() < 15: sink_(i)
	for x in act.size(): for y in range(x + 1, act.size()):
		var u: Dictionary = b[act[x]]; var w: Dictionary = b[act[y]]
		if u.in or w.in: continue
		var d: Vector2 = w.p - u.p; var l := d.length(); if l >= rad() * 2 or l < .0001: continue
		d /= l; var k := rad() * 2 - l; u.p -= d * k / 2; w.p += d * k / 2; var rel: float = (u.v - w.v).dot(d)
		if rel > 0: u.v -= d * rel * .95; w.v += d * rel * .95; if rel > 3: snd("hit", 1.4); fx("burst", [Vector3(u.p.x + d.x * .5, .8, u.p.y + d.y * .5), Color.WHITE, 6]); fx("act", [act[y], "hurt"])
	if inn.size() >= maxi(1, int(ids.size() * .6)) and ht > 9: ht = 9.0; if inn.size() < ids.size(): fx("say", [["Last putts!", "Letzte Schläge!"], UI.GOLD]); snd("beep")
	if ht <= 0 or inn.size() >= ids.size():
		for i in ids: if not b[i].in: tot[i] += 60.0 + remain(h, b[i].p)
		wait = 2.4; snd("gong", 1.2)
	snap()
func h_name() -> Array: return HOLES[K.h[K.n]].name
func sink_(i: int) -> void:
	var o: Dictionary = b[i]; o.in = true; o.v = Vector2.ZERO; o.ch = 0.0; inn.append(i); var n := ids.size() - inn.size() + 1; tot[i] += 45.0 - ht; var one: bool = o.shots == 1
	pts[i] += n + (2 if one else 0); fx("at", [Vector3(o.p.x, .5, o.p.y), "+%d" % (n + (2 if one else 0)), Game.me.color(i)]); fx("burst", [Vector3(H().cup.x, .6, H().cup.y), Game.me.color(i), 26]); fx("flag"); snd("right"); if one: fx("say", [["HOLE IN ONE!", "ASS!"], Game.me.color(i)]); snd("win")
func snap() -> void:
	var d := {}; for i in b: var o: Dictionary = b[i]; d[i] = [o.p, o.v, o.f, o.ch, o.in, o.v.length() < 1.3]
	S = {"b": d, "s": pts, "t": ht, "w": wait > 0}
func rank() -> Array: return rank_by(func(i: int) -> float: return pts[i] - tot[i] * .001)
func chip(id: int) -> String: return str(S.s[id]) if S.has("s") else ""

func clear_(h: Dictionary, p: Vector2, q: Vector2) -> bool:
	for w in h.walls: if Geometry2D.segment_intersects_segment(p, q, w[0], w[1]) != null: return false
	return true
func remain(h: Dictionary, p: Vector2) -> float:             # way left for a ball at p
	var w: Array = h.way + [h.cup]; var l := 0.0
	for k in range(w.size() - 1, -1, -1):
		if clear_(h, p, w[k]): return p.distance_to(w[k]) + l
		if k > 0: l += w[k].distance_to(w[k - 1])
	return l + 50
func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = b.get(id, {}); if o.is_empty() or o.in or wait > 0: p.press(0, false); return
	if o.v.length() > 1.2: p.press(0, false); o["plan"] = null; o["at"] = time + rng.randf_range(.1, .7); return
	if o.get("plan") == null:
		if time < o.get("at", time + .1 + fmod(id * .37, .5)): o["at"] = o.get("at", time + .1 + fmod(id * .37, .5)); return
		var h := H(); var best := INF; var pick := [Vector2.RIGHT, .5]; var to: Vector2 = h.cup; for w in h.way + [h.cup]: if clear_(h, o.p, w): to = w
		for k in 12:                                          # tries a few shots in its head
			var d: Vector2 = (to - o.p).normalized() if k == 0 else Vector2.from_angle((to - o.p).angle() + rng.randfn(0, .5)) if k < 8 else Vector2.from_angle(rng.randf() * TAU); var pw := clampf(sqrt((to - o.p).length()) * .19 + rng.randf_range(-.12, .2), .12, 1); var q := {"p": o.p, "v": d * lerpf(3.5, 27, pw)}; var got := 0.0
			for n in 45:
				if n % 6 == 0: got = 0.0
				roll(q, h, segs(h, time + .8 + n / 24.0) if h.spoons or h.gate or h.blocks else segs(h, 0), 1 / 24.0)
				if q.p.distance_to(h.cup) < CUP and q.v.length() < 13: got = -20.0; break
				if q.v.length() < 1: break
			var s := remain(h, q.p) + got + rng.randf_range(0, 3.5)
			if s < best: best = s; pick = [d, pw]
		o["plan"] = [(pick[0] as Vector2).rotated(rng.randfn(0, .045)), clampf(pick[1] + rng.randfn(0, .05), .08, 1)]; return
	p.move = o.plan[0]
	if (o.f as Vector2).dot(o.plan[0]) > .995 or p.down(0): p.press(0, o.ch < o.plan[1])

# ---------------------------------------------------------------- picture
func build() -> void:
	Make.world(self, Color("#4f7a3e"), Color("#f2e2b4"), knob.has("dark")); camera(Vector3(0, 20.5, 12.6), Vector3(0, 0, .55), 41)
	Make.add(self, Make.round_box(Vector3(46, 1, 32), .4), Course.pattern("check", Color("#c14a3c"), Color("#d9cdb4"), .25, false, .95), Vector3(0, -1.05, 0))
	for i in ids:
		var c := Game.me.color(i); var n := Node3D.new(); add_child(n); balls[i] = n; Make.add(n, Make.ball(rad()), Make.mat(c, .25)); for k in 5: Make.add(n, Make.ball(rad() * .34), Make.mat(c.lightened(.4), .4), Vector3(sin(k * 2.5), cos(k * 1.9), cos(k * 2.5)).normalized() * rad() * .76)
		var f := Fig.of(i); f.scale = Vector3.ONE * .78 * kn("size"); f.set_dark(knob.has("dark")); add_child(f); figs[i] = f
		var a := Node3D.new(); add_child(a); arrow[i] = a; var am := Make.mat(c.lightened(.1), .5, .5); Make.add(a, Make.round_box(Vector3(.3, .06, 1), .02), am, Vector3(0, 0, .5)); Make.add(a, Make.tube(0, .42, .8, 3), am, Vector3(0, 0, 1.3), Vector3(1, 1, .2), Vector3(PI / 2, 0, 0))
	on_key("")
func on_key(_n: String) -> void:
	if shown == K.n or balls.is_empty(): return
	shown = K.n; if set_: set_.queue_free()
	set_ = Node3D.new(); add_child(set_); spin_.clear(); var h := H(); var out := PackedVector2Array(h.out); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in Geometry2D.triangulate_polygon(out): st.set_normal(Vector3.UP); st.add_vertex(Vector3(out[i].x, 0, out[i].y))
	var gm := Course.pattern("stripes", Color("#5a9f4a"), Color("#529544"), .12, false, .95).duplicate() as StandardMaterial3D; gm.cull_mode = BaseMaterial3D.CULL_DISABLED; Make.add(set_, st.commit(), gm)
	var rail := Course.pattern("planks", Color("#8a5a35"), Color("#c08a4e"), .5, true, .6); var sg := segs(h, 0); var n: int = h.out.size()
	for k in n + h.walls.size(): wall(set_, sg[k][0], sg[k][1], rail if k < n else Course.pattern("stripes", Color("#3a2a24"), Color("#e3b43c"), 1.0, true, .5), .95 if k < n else .8)
	for w in h.blocks: var q := Node3D.new(); set_.add_child(q); wall(q, w[0], w[1], Course.pattern("tape", Color("#cf4433"), Color("#eadfc6"), .6, true), 1.1); spin_.append([q, "b", w])
	for w in h.spoons:
		var q := Node3D.new(); q.position = Vector3(w[0].x, .45, w[0].y); set_.add_child(q); spin_.append([q, "s", w]); Make.add(q, Make.tube(.5, .6, 1.1), Make.mat(Color("#cf4433")), Vector3(0, .1, 0)); Make.add(q, Make.ball(.35), Make.mat(UI.GOLD, .2), Vector3(0, .75, 0))
		for k in w[1]: var d := Vector2.from_angle(TAU * k / w[1]); var a := Node3D.new(); a.rotation.y = -d.angle(); q.add_child(a); Make.add(a, Make.round_box(Vector3(w[2] - .5, .3, .34), .12), Make.mat(Color("#a9b0b6"), .2, 0, .4), Vector3((w[2] - .5) / 2, 0, 0)); Make.add(a, Make.ball(.55), Make.mat(Color("#a9b0b6"), .2, 0, .4), Vector3(w[2] - .5, 0, 0), Vector3(1.3, .5, .9))
	if h.gate:
		var q := Node3D.new(); q.position = Vector3(h.gate[0].x, 0, h.gate[0].y); set_.add_child(q); spin_.append([q, "g", h.gate]); Make.add(q, Make.tube(h.gate[1], h.gate[1], .04, 6), Make.mat(Color("#74b85e"), .9), Vector3(0, .02, 0), Vector3.ONE, Vector3(0, PI / 6, 0))
		for k in 6: if k != 0 and k != 3: wall(q, Vector2.from_angle(TAU * k / 6) * h.gate[1], Vector2.from_angle(TAU * (k + 1) / 6) * h.gate[1], Make.mat([Color("#cf4433"), Color("#e3b43c"), Color("#3f7fb5")][k % 3]), 1.0)
	for w: Rect2 in h.sand: Make.add(set_, Make.round_box(Vector3(w.size.x, .1, w.size.y), .05), Course.pattern("dots", Color("#cfae72"), Color("#dcc089"), .5, false, 1.0), Vector3(w.get_center().x, .0, w.get_center().y))
	for w in h.posts: var q := Node3D.new(); q.position = Vector3(w[0].x, 0, w[0].y); set_.add_child(q); spin_.append([q, "p", w]); Make.add(q, Make.tube(w[1], w[1] * .9, .7), Make.mat(Color("#eadfc6")), Vector3(0, .35, 0)); Make.add(q, Make.ball(w[1] * 1.12), Make.mat(Color("#cf4433"), .25), Vector3(0, .7, 0), Vector3(1, .62, 1)); for k in 5: Make.add(q, Make.ball(.16), Make.mat(Color("#eadfc6")), Vector3(cos(k * 1.26) * w[1] * .65, 1.22, sin(k * 1.26) * w[1] * .65), Vector3(1, .5, 1))
	Make.add(set_, Make.tube(CUP, CUP, .03, 32), Make.mat(Color("#1d1512"), 1.0), Vector3(h.cup.x, .045, h.cup.y)); Make.add(set_, Make.ring(CUP - .02, CUP + .14), Make.mat(Color("#eadfc6")), Vector3(h.cup.x, .04, h.cup.y), Vector3(1, .4, 1))
	flag = Node3D.new(); flag.position = Vector3(h.cup.x, 0, h.cup.y); set_.add_child(flag); Make.add(flag, Make.tube(.07, .07, 4.4), Make.mat(Color("#eadfc6")), Vector3(0, 2.2, 0)); Make.box(flag, Vector3(1.7, 1.0, .08), Color("#cf4433"), Vector3(.9, 3.8, 0), .04); Make.label(flag, str(K.n + 1), Vector3(.9, 3.8, .06), 90, UI.CREAM, false)
	var jk := Junk.new(); var g := RandomNumberGenerator.new(); g.seed = K.h[K.n] + 2
	for k in 22:
		var a := TAU * k / 22; var q := Vector2(cos(a) * 18.2, sin(a) * 11.6); if q.y > 9: continue
		if q.y > 7: continue          # would stand in front of the picture
		jk.thing(Junk.PICNIC[g.randi() % Junk.PICNIC.size()], Vector3(q.x, -.55, q.y), g.randf() * TAU, g.randf_range(.75, 1.0), k)
	jk.bake(set_)
func wall(to: Node3D, a: Vector2, c: Vector2, m: Material, y: float) -> void: var d := c - a; Make.add(to, Make.round_box(Vector3(d.length() + .4, y, .42), .1), m, Vector3((a.x + c.x) / 2, y / 2 - .15, (a.y + c.y) / 2), Vector3.ONE, Vector3(0, -d.angle(), 0))
func on_fx(n: String, a: Array) -> void:
	match n:
		"act": if figs.has(a[0]): figs[a[0]].act(a[1])
		"post": for s in spin_: if s[1] == "p" and s[2] == H().posts[a[0]]: s[0].scale = Vector3(1.35, .75, 1.35)
		"flag": if flag: var t := flag.create_tween(); t.tween_property(flag, "position:y", 1.6, .15); t.tween_property(flag, "position:y", 0.0, .4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
func view(dt: float) -> void:
	tv = time if absf(tv + dt - time) > .2 or Game.me.flow.phase != "play" else lerpf(tv + dt, time, .15); var k := 1 - exp(-26 * dt)
	for s in spin_:
		var n: Node3D = s[0]
		match s[1]:
			"s": n.rotation.y = -tv * s[2][3]
			"g": n.rotation.y = -tv * s[2][2]
			"b": var q: Vector2 = s[2][2] * sin(tv * s[2][3]); n.position = Vector3(q.x, 0, q.y)
			"p": n.scale = n.scale.lerp(Vector3.ONE, 1 - exp(-9 * dt))
	for i in S.b:
		var a: Array = S.b[i]; var n: Node3D = balls[i]; var f: Fig = figs[i]; var to := Vector3(a[0].x, rad(), a[0].y); var old := n.position
		if a[4]: to = Vector3(H().cup.x, -1.6, H().cup.y)
		n.position = old.lerp(to, k) if old.distance_to(to) < 4 else to; var d := n.position - old; d.y = 0; if d.length() > .001 and d.length() < 2: n.rotate(Vector3.UP.cross(d).normalized(), d.length() / rad())
		var v: float = a[1].length(); f.vel = Vector3(-a[1].x, 0, -a[1].y) * .7; f.rotation.y = lerp_angle(f.rotation.y, atan2(a[2].x, a[2].y), k * .5)
		if a[4]: var r := ids.find(i); f.position = f.position.lerp(Vector3(-16.2 + r * 1.35 + (0.0 if r < 4 else 21.5), .0, -7.0 + absf(r - 3.5) * .5), .12); f.vel = Vector3.ZERO; f.mood = "cheer"
		else: f.position = n.position + Vector3(0, rad() * .9, 0); f.mood = "stun" if v > 13 else "aim" if a[3] > 0 else ""
		n.visible = not a[4]; var ar: Node3D = arrow[i]; ar.visible = a[5] and not a[4] and not S.w; ar.position = Vector3(n.position.x, .16, n.position.z) + Vector3(a[2].x, 0, a[2].y) * (rad() + .15); ar.rotation.y = atan2(a[2].x, a[2].y); var l: float = .7 + a[3] * 3.4; ar.get_child(0).scale.z = l; ar.get_child(0).position.z = l / 2; ar.get_child(1).position.z = l + .35
