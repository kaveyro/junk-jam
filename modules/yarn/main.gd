extends Arena
const STEP := .4; const LONG := 44; const SLOTS := 24
const VAL := [1, 2, 4]       # button, moth, golden button
var line := {}               # seat -> points, newest last
var pts := {}
var tied := {}               # seat -> [seconds, by whom]
var it: Array = []           # things {k, p, d, t}
var paw := {}                # {p, t}: the cat's paw, t < 0 = shadow only
var paw_in := 18.0
# picture
var mm := {}
var inode := []
var ikind := []
var ropes := {}
var paw_n: Node3D
var shade: MeshInstance3D
var knot := {}

func setup() -> void:
	area = Rect2(-13, -7.5, 26, 15); circle_spawn(5.5)
	for i in ids: line[i] = []; pts[i] = 0
	for k in SLOTS: it.append(thing())
	put()
func thing(gold := false) -> Dictionary:
	var r := rng.randf(); return {"k": 2 if gold or r < .06 else 1 if r < .26 else 0, "p": Vector2(rng.randf_range(-12, 12), rng.randf_range(-6.6, 6.6)), "d": rng.randf() * TAU, "t": rng.randf_range(0, .6)}
static func pack2(a: Array) -> PackedByteArray:       # places on the table, one byte per direction
	var b := PackedByteArray(); for v: Vector2 in a: b.append(clampi(roundi((v.x + 13.5) / 27 * 255), 0, 255)); b.append(clampi(roundi((v.y + 8) / 16 * 255), 0, 255))
	return b
static func un(b: PackedByteArray, k: int) -> Vector2: return Vector2(b[k * 2] / 255.0 * 27 - 13.5, b[k * 2 + 1] / 255.0 * 16 - 8)
func put() -> void:
	var l := {}; for i in ids: l[i] = pack2(line[i])
	var ty := {}; for i in tied: ty[i] = tied[i][1]
	var kd := PackedByteArray(); for x in it: kd.append(x.k if x.t <= 0 else 9)
	S = {"l": l, "i": pack2(it.map(func(x: Dictionary) -> Vector2: return x.p)), "k": kd, "s": pts, "t": ty, "c": [paw.p, paw.t] if paw else []}; pack()
func flat(i: int) -> Vector2: return Vector2(pl[i].p.x, pl[i].p.z)
func tick(dt: float) -> void:
	for x in it:
		x.t -= dt
		if x.k == 1 and x.t <= 0: x.d += rng.randf_range(-3, 3) * dt * 2; x.p += Vector2.from_angle(x.d) * 1.6 * dt; if absf(x.p.x) > 12.3 or absf(x.p.y) > 6.9: x.d = (-x.p).angle()
	for i in ids:
		var o: Dictionary = pl[i]; var was := flat(i)
		if tied.has(i):
			tied[i][0] -= dt; o.stun = .1; if tied[i][0] <= 0: tied.erase(i); o.stun = 0.0; o.safe = 1.8; o.v.y = 7; o.air = true; snd("pop"); fx("burst", [o.p + Vector3.UP, Game.me.color(i), 12])
		walk(i, pad(i), dt, 7.4); if pad(i).hit[0] and dash(i, 15, 1.4): remember(i, "cut", time + .4)
		thread(i, was)
	bump(); cat(dt)
	if left() < 20 and left() + dt >= 20:
		fx("say", [["Gold rush!", "Goldrausch!"], UI.GOLD]); snd("whistle"); for x in it: if x.k == 0 and rng.randf() < .6: x.k = 2
	put()
func thread(i: int, was: Vector2) -> void:
	var l: Array = line[i]; var now := flat(i)
	if tied.has(i): return
	if l.is_empty() or l[-1].distance_to(now) >= STEP: l.append(now); if l.size() > LONG: l.pop_front()
	if was.distance_to(now) < .001: return
	for k in l.size() - 9:                                        # own thread: the loop closes
		if l.size() < 10: break
		var h: Variant = Geometry2D.segment_intersects_segment(was, now + (now - was).normalized() * .25, l[k], l[k + 1])
		if h != null: close(i, PackedVector2Array(l.slice(k + 1) + [h])); line[i] = [now]; return
	if mem(i, "cut", 0.0) < time: return
	for e in ids:                                                 # foreign thread, only while dashing: snip, its older part is gone
		if e == i or tied.has(e): continue
		var q: Array = line[e]
		for k in range(q.size() - 5, -1, -1):
			if Geometry2D.segment_intersects_segment(was, now, q[k], q[k + 1]) != null: line[e] = q.slice(k + 2); snd("tick", 1.8); fx("snip", [q[k], e]); break
func close(i: int, poly: PackedVector2Array) -> void:
	var a := 0.0
	for k in poly.size(): a += poly[k].cross(poly[(k + 1) % poly.size()])
	if absf(a) / 2 < 1.6: return
	var n := 0; var won := 0; var mid := Vector2.ZERO; for v in poly: mid += v / poly.size()
	for k in it.size():
		var x: Dictionary = it[k]
		if x.t <= 0 and Geometry2D.is_point_in_polygon(x.p, poly): n += 1; won += VAL[x.k]; it[k] = thing(left() < 20 and rng.randf() < .3); it[k].t = rng.randf_range(.8, 2.5)
	for e in ids:
		if e == i or tied.has(e) or pl[e].safe > 0 or not Geometry2D.is_point_in_polygon(flat(e), poly): continue
		tied[e] = [2.4, i]; line[e] = []; n += 1; won += 4; pl[e].v = Vector3.ZERO; fx("act", [e, "hurt"]); fx("at", [pl[e].p, ["Wrapped!", "Verschnürt!"], Game.me.color(i).lightened(.25)]); snd("buzz", 1.4); fx("shake", [.35])
	if n >= 4: won += n - 1                                        # a rich catch pays extra
	pts[i] += won; fx("loop", [poly, i]); snd("right" if won else "whoosh", minf(1.8, .9 + won * .06))
	if won: fx("at", [Vector3(mid.x, .3, mid.y), "+%d" % won, UI.GOLD]); snd("coin")
func cat(dt: float) -> void:
	if paw.is_empty():
		paw_in -= dt
		if paw_in <= 0: var o := ids.duplicate(); o.sort_custom(func(x: int, y: int) -> bool: return pts[x] > pts[y]); var v := flat(o[rng.randi() % mini(2, o.size())]); paw = {"p": Vector3(v.x, 0, v.y), "t": -1.4}; snd("buzz", .6)     # it likes the leader best
		return
	var was: float = paw.t; paw.t += dt
	if was < 0 and paw.t >= 0:
		fx("shake", [.6]); snd("kick", .5); fx("burst", [paw.p + Vector3.UP * .3, Color("#f0e0c8"), 22])
		for i in ids:
			var d: Vector3 = pl[i].p - paw.p; d.y = 0; if d.length() < 2.9: push(i, (d.normalized() if d.length() > .2 else Vector3.RIGHT) * 14 + Vector3.UP * 8, .7)
			for k in range(line[i].size() - 1, -1, -1): if line[i][k].distance_to(Vector2(paw.p.x, paw.p.z)) < 2.4: line[i] = line[i].slice(k + 1); break
	if paw.t > .8: paw = {}; paw_in = maxf(4.0, 9.0 - time * .05)
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return "%d" % S.s[id] if S.has("s") else ""
func bot(id: int, p: Pad, dt: float) -> void:
	var o: Dictionary = pl[id]; p.move = Vector2.ZERO
	if tied.has(id): remember(id, "r", 0.0); return
	var me_ := flat(id)
	if paw and paw.t < 0 and me_.distance_to(Vector2(paw.p.x, paw.p.z)) < 3.4 and id % 4: var d := me_ - Vector2(paw.p.x, paw.p.z); p.move = d.normalized() if d.length() > .1 else Vector2.RIGHT; return
	var r: float = mem(id, "r", 0.0); var w: float = mem(id, "w", 0.0) - dt; remember(id, "w", w)
	if r <= 0 or w <= 0:                                           # look for a rich spot nearby
		var best := Vector2.ZERO; var bs := -INF
		for k in 7:
			var c := Vector2(rng.randf_range(-10.5, 10.5), rng.randf_range(-5, 5)); var e := near(id)
			if k == 6 and e and not tied.has(e) and pl[e].safe <= 0: c = flat(e) + Vector2(pl[e].v.x, pl[e].v.z) * .3
			c = c.clamp(Vector2(-10.3, -5), Vector2(10.3, 5)); var s := -c.distance_to(me_) * .35
			for x in it: if x.t <= 0 and x.p.distance_to(c) < 2.0: s += VAL[x.k]
			for i in ids: if i != id and not tied.has(i) and flat(i).distance_to(c) < 1.6: s += 1.4
			if s > bs: bs = s; best = c
		remember(id, "c", best); remember(id, "r", rng.randf_range(1.5, 2.2)); remember(id, "w", 4.5); remember(id, "way", 1 if rng.randf() < .5 else -1); remember(id, "n", line[id].size()); r = mem(id, "r")
	var c2: Vector2 = mem(id, "c"); var d2 := me_ - c2; var turn: int = mem(id, "way", 1)
	if d2.length() > r + 1.2: p.move = (c2 - me_).normalized().rotated(asin(minf(1, r / d2.length())) * turn); remember(id, "a", d2.angle()); remember(id, "sum", 0.0)
	else:
		var a := d2.angle(); var s: float = mem(id, "sum", 0.0) + absf(angle_difference(mem(id, "a", a), a)); remember(id, "a", a); remember(id, "sum", s)
		p.move = Vector2.from_angle(a - turn * (PI / 2 + clampf((d2.length() - r) * .8, -.8, .8))); if s > TAU + .5: p.move = -d2.normalized(); if d2.length() < .5: remember(id, "r", 0.0)
	if line[id].size() < 2 and mem(id, "had", 0) > 9: remember(id, "r", 0.0)
	remember(id, "had", line[id].size()); if rng.randf() < .004: p.tap(0)

# --- picture ---
func build() -> void:
	area = Rect2(-13, -7.5, 26, 15); Make.world(self, Color("#a85f7f"), Color("#f0d9c4"), knob.has("dark")); camera(Vector3(0, 21.5, 15), Vector3(0, 0, .5), 41)
	var j := Junk.new(); j.box(Vector3(28.8, 1.4, 17.8), Color("#8a4e3a"), Vector3(0, -.95, 0), Vector3.ZERO, .45); j.box(Vector3(27, .4, 16), Color("#6f9a92"), Vector3(0, -.2, 0), Vector3.ZERO, .1)
	for k in 26: j.box(Vector3(.05, .02, 16) if k % 5 else Vector3(.1, .022, 16), Color("#a9c9c0"), Vector3(k - 12.5, .004, 0), Vector3.ZERO, .01)         # cutting mat
	for k in 15: j.box(Vector3(27, .02, .05) if k % 5 != 2 else Vector3(27, .022, .1), Color("#a9c9c0"), Vector3(0, .004, k - 7.0), Vector3.ZERO, .01)
	j.box(Vector3(25, .2, 1.5), Color("#e8c04a"), Vector3(-1, -.1, -9.9), Vector3(0, .02, 0), .06); for k in 48: j.box(Vector3(.06, .02, .75 if k % 4 == 0 else .4), Color("#4a3128"), Vector3(-12.8 + k * .5, .01, -9.5 if k % 4 else -9.65), Vector3.ZERO, .01)      # ruler
	for k in 7: j.thing(["spool", "button", "spool", "spool", "button", "spool", "spool"][k], Vector3([-16.4, -16.8, -16.2, 16.6, 16.2, 16.9, 16.3][k], -1, [-5.5, -1.6, 2.4, 5.4, 2.4, -1.4, -5.4][k]), k * .7, 1.35, k)
	j.ball(1.9, Color("#c9503f"), Vector3(-8.5, -.6, -12.6), Vector3(1.2, .8, 1)); for k in 7: var a := Vector3(-8.5 + (k - 3) * .5, 1.2 + (k % 2) * .4, -12.4); j.box(Vector3(.05, 1.4, .05), Color("#c9cfd3"), a, Vector3(0, 0, (3 - k) * .16), .02); j.ball(.15, Junk.COL[k], a + Vector3((k - 3) * .11, .75, 0))
	for s: float in [-1, 1]: j.part(Make.ring(.75, 1.1), Color("#3f7fc0"), Vector3(9.5 + s * 1.05, -.6, -11.6), Vector3(1, 1, 1.25)); j.box(Vector3(.5, .16, 5), Color("#c9cfd3"), Vector3(6.6 - s * .2, -.6, -12.4 + s * .5), Vector3(0, PI / 2 + s * .2, 0), .08)      # scissors
	j.bake(self); make_figs(); var wool := Make.pill(.13, .66)
	for i in ids:
		var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.mesh = wool; m.instance_count = LONG + 1; m.visible_instance_count = 0; var q := MultiMeshInstance3D.new(); q.multimesh = m; q.material_override = Make.mat(Game.me.color(i), .85, .12); add_child(q); mm[i] = m
		var b := Node3D.new(); b.position = Vector3(0, .85, -.6); figs[i].add_child(b); Make.add(b, Make.ball(.34), Make.mat(Game.me.color(i).lightened(.12), .9), Vector3.ZERO); for k in 3: Make.add(b, Make.ring(.3, .38), Make.mat(Game.me.color(i).darkened(.15), .9), Vector3.ZERO, Vector3.ONE, Vector3(k * 1.05, 0, k * .9))
		knot[i] = b; var r := Node3D.new(); add_child(r); for k in 6: Make.add(r, Make.ring(.5, .7), Make.mat(Color.WHITE, .85), Vector3(0, .35 + k * .24, 0), Vector3(1.05, 1, 1.05), Vector3(sin(k * 2.0) * .22, 0, cos(k * 2.0) * .22))
		ropes[i] = r
	for k in SLOTS: var n := Node3D.new(); add_child(n); inode.append(n); ikind.append(-1)
	paw_n = Node3D.new(); add_child(paw_n); var fur := Make.mat(Color("#d9924a"), .95); Make.add(paw_n, Make.pill(1.25, 12), fur, Vector3(0, 5.0, -4.2), Vector3.ONE, Vector3(-.75, 0, 0)); Make.add(paw_n, Make.ball(1.75), fur, Vector3(0, .85, 0), Vector3(1.1, .62, 1.05))
	for k in 4: Make.add(paw_n, Make.ball(.62), Make.mat(Color("#f4e4cc"), .95), Vector3((k - 1.5) * .85, .5, 1.5 - absf(k - 1.5) * .3), Vector3(1, .8, 1.1)); Make.add(paw_n, Make.tube(0, .12, .5, 8), Make.mat(Color("#fff8ea")), Vector3((k - 1.5) * .85, .4, 2.2 - absf(k - 1.5) * .3), Vector3.ONE, Vector3(1.9, 0, 0))
	for k in 3: Make.add(paw_n, Make.ring(1.05, 1.36), Make.mat(Color("#a8602c"), .95), Vector3(0, 3.4 + k * 1.6, -2.7 - k * 1.5), Vector3(1, 2, 1), Vector3(-.75, 0, 0))
	shade = Make.add(self, Make.tube(2.6, 2.6, .03, 40), Make.mat(Color(.12, .05, .08, .5), .9), Vector3.ZERO)
func dress(n: Node3D, k: int, s: int) -> void:
	for c in n.get_children(): c.queue_free()
	if k == 9: return
	var g := Node3D.new(); g.name = "g"; n.add_child(g)
	if k == 1:
		Make.add(g, Make.pill(.13, .8), Make.mat(Color("#6b5a6a")), Vector3(0, .5, 0), Vector3.ONE, Vector3(PI / 2, 0, 0)); for x: float in [-1, 1]: var w := Node3D.new(); w.position.y = .55; g.add_child(w); Make.add(w, Make.ball(.42), Make.mat(Color("#cdb8d8"), .8), Vector3(x * .42, 0, -.05), Vector3(1, .12, .95)); Make.add(w, Make.ball(.13), Make.mat(Color("#7a5aa0"), .8), Vector3(x * .45, .04, -.05), Vector3(1, .3, 1))
	else:
		var c: Color = UI.GOLD if k == 2 else Junk.COL[[0, 3, 4, 5, 6, 0][s % 6]]; var r := .5 if k == 2 else .4; Make.add(g, Make.tube(r, r, .16), Make.mat(c, .25, .5 if k == 2 else 0.0), Vector3(0, .14, 0)); Make.add(g, Make.ring(r * .78, r * 1.05), Make.mat(c.lightened(.2), .3, .4 if k == 2 else 0.0), Vector3(0, .2, 0), Vector3(1, .8, 1))
		for a in 4: Make.add(g, Make.tube(.055, .055, .02, 8), Make.mat(Color("#2b1d18")), Vector3([-.11, .11, -.11, .11][a], .235, [-.11, -.11, .11, .11][a]))
	g.scale = Vector3.ONE * .1; g.create_tween().tween_property(g, "scale", Vector3.ONE, .35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
func view(dt: float) -> void:
	show_figs(dt); if not S.has("l"): return
	var k := 1 - exp(-18 * dt)
	for q in SLOTS:
		var v := un(S.i, q); var n: Node3D = inode[q]; var kd: int = S.k[q]; var to := Vector3(v.x, 0, v.y)
		if ikind[q] != kd: ikind[q] = kd; dress(n, kd, q); n.position = to
		var d := to - n.position; n.position = n.position.lerp(to, k)
		if kd == 1 and n.has_node("g"): if d.length() > .01: n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.z), k * .5); var g := n.get_node("g"); g.position.y = .5 + sin(time * 5 + q) * .15; for w in g.get_child_count(): if w > 0 and g.get_child(w) is Node3D and not g.get_child(w) is MeshInstance3D: g.get_child(w).rotation.z = sin(time * 26 + q) * .6 * (1 if w == 1 else -1)
	for i in ids:
		var b: PackedByteArray = S.l[i]; var n := b.size() / 2; var m: MultiMesh = mm[i]; m.visible_instance_count = n; var f: Fig = figs[i]
		for q in n:
			var a := un(b, q); var e := un(b, q + 1) if q + 1 < n else Vector2(f.position.x, f.position.z); var d := e - a; var l := d.length(); var c := (a + e) / 2; var thin := clampf(q / 6.0, .35, 1.0)
			m.set_instance_transform(q, Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)) * Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(thin, clampf((l + .24) / .66, .1, 3), thin)), Vector3(c.x, .13 + sin(q * 1.7) * .02, c.y)))
		var t: bool = S.t.has(i); var r: Node3D = ropes[i]; r.visible = t; knot[i].visible = not t; knot[i].rotation.x -= f.vel.length() * dt * 1.5
		if t:
			r.position = f.position; r.scale = r.scale.lerp(Vector3.ONE * kn("size"), k); r.rotation.z = sin(time * 14) * .05; for q in r.get_children(): q.material_override = Make.mat(Game.me.color(S.t[i]), .85)
		else: r.scale = Vector3(2, 1, 2)
	paw_n.visible = false; shade.visible = false
	if S.c: var u: float = S.c[1]; shade.visible = u < .5; shade.position = S.c[0] + Vector3.UP * .04; shade.scale = Vector3.ONE * clampf(1.3 + u * .25, .5, 1.1); paw_n.visible = u > -.22; paw_n.position = S.c[0] + Vector3(0, maxf(0, -u) * 45 + maxf(0, u - .35) * 30, 0); paw_n.scale = Vector3(1, 1 - .25 * maxf(0, .15 - absf(u - .1)) * 5, 1)
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	if DisplayServer.get_name() == "headless": return
	match n:
		"snip": FX.burst(self, Vector3(a[0].x, .3, a[0].y), Game.me.color(a[1]), 6, 4)
		"loop":
			var p: PackedVector2Array = a[0]; var ix := Geometry2D.triangulate_polygon(p); if ix.is_empty(): return
			var v := PackedVector3Array(); for q in p: v.append(Vector3(q.x, 0, q.y))
			var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_INDEX] = ix; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.cull_mode = BaseMaterial3D.CULL_DISABLED; mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.albedo_color = Color(Game.me.color(a[1]).lightened(.15), .75)
			var q := Make.add(self, am, mt, Vector3.UP * .08); var t := q.create_tween(); t.tween_property(mt, "albedo_color:a", 0.0, .7); t.tween_callback(q.queue_free)
