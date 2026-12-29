extends Arena
const CELL := .2
var gw := 0
var gh := 0
var occ := PackedInt32Array()       # tick the cell was taken + owner * 100000
var tickn := 0
var pts := {}
var rnd := 0
var pause := 1.0
var mm := {}
var lastp := {}
var ends := {}
var wipe := 0                      # counts up whenever all cables vanish
var vac: Variant = null            # the vacuum cleaner swallows every cable
var vt := 7.0
var vn: Node3D
func setup() -> void:
	var k := 1.0 + maxi(0, ids.size() - 3) * .09; area = Rect2(-15 * k, -9 * k, 30 * k, 18 * k); K = {"a": area}
	gw = int(area.size.x / CELL); gh = int(area.size.y / CELL); occ.resize(gw * gh)
	for i in ids: pts[i] = 0
	new_round(); S = {"r": wipe, "s": pts, "g": {}, "v": vac}; pack()
func new_round() -> void:
	rnd += 1; wipe += 1; occ.fill(0); tickn = 0; pause = 1.3; vac = null; vt = 7.0
	for i in ids: var a := rng.randf() * TAU; var o := add_pl(i, Vector3(rng.randf_range(-.75, .75) * area.size.x / 2, 0, rng.randf_range(-.7, .7) * area.size.y / 2)); o.f = atan2(-o.p.x + sin(a) * 4, -o.p.z + cos(a) * 4); o["gap"] = rng.randf_range(1, 3); o["boost"] = 1.0
func cell(p: Vector3) -> int: var x := int((p.x - area.position.x) / CELL); var y := int((p.z - area.position.y) / CELL); return y * gw + x if x >= 0 and y >= 0 and x < gw and y < gh else -1
func blocked(p: Vector3, id: int, me_ago := 14) -> bool:
	var c := cell(p); var v := 100000000 if c < 0 else occ[c]
	return c < 0 or v > 0 and (v / 100000 != id or v % 100000 < tickn - me_ago)
func tick(dt: float) -> void:
	pause -= dt; var g := {}
	if pause > 0 and alive().size() <= 1 and pause < .1: new_round()
	elif pause <= 0:
		tickn += 1; vt -= dt; var fast := 1 + minf(.45, tickn / 60.0 * .013)
		if vt <= 0: vt = 11.0; vac = Vector3(rng.randf_range(-.7, .7) * area.size.x / 2, 0, rng.randf_range(-.6, .6) * area.size.y / 2) if vac == null else vac; fx("wave", [vac, 2.0, UI.GOLD]); snd("ding")
		for i in alive():
			var o: Dictionary = pl[i]; var p := pad(i); var boost: bool = p.down(0) and o.boost > 0; o.boost = clampf(o.boost + (-dt if boost else dt * .18), 0, 1)
			if p.move.length() > .3: o.f = rotate_toward(o.f, atan2(p.move.x, p.move.y), 3.9 * dt * kn("speed") / sqrt(kn("size")))
			var d := Vector3(sin(o.f), 0, cos(o.f)); o.v = d * (9.5 if boost else 5.6) * fast * kn("speed"); o.p += o.v * dt; o.gap -= dt
			if o.gap < -.28: o.gap = rng.randf_range(1.6, 3.4)
			if vac != null and vac.distance_to(o.p) < 1.3: fx("wave", [vac, 14.0, UI.CREAM]); fx("say", [["Slurp! All tidy.", "Schlürf! Aufgeräumt."], Game.me.color(i)]); snd("whoosh", .6); vac = null; vt = 11.0; occ.fill(0); wipe += 1
			var r := .16 * kn("size"); var dead := false
			for s: float in [-.8, 0, .8]: if blocked(o.p + d.rotated(Vector3.UP, s) * (r + .22), i): dead = true
			if dead:
				o.on = false; fx("boom", [o.p + Vector3.UP * .4, 1.4]); fx("burst", [o.p + Vector3.UP * .5, UI.GOLD, 16]); fx("shake", [.35]); snd("buzz")
				for e in alive(): pts[e] += 1; fx("at", [pl[e].p, "+1", Game.me.color(e).lightened(.4)])
				continue
			if o.gap > 0: for y in range(-1, 2): for x in range(-1, 2): var c := cell(o.p + Vector3(x, 0, y) * r); if c >= 0: occ[c] = i * 100000 + tickn
			g[i] = o.gap > 0
		if alive().size() <= 1: pause = 1.5; for e in alive(): fx("say", [Game.me.nm(e) + "!", Game.me.color(e)]); snd("win")
	S = {"r": wipe, "s": pts, "g": g, "v": vac}; pack()
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return str(S.get("s", {}).get(id, 0))
func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]
	if not o.on or int(time * 60 + id) % 5: return
	var best := -1.0; var bf: float = o.f; var sp: float = 5.6 * (1 + minf(.45, tickn / 60.0 * .013)) * kn("speed"); var tr: float = 3.9 * kn("speed") / sqrt(kn("size")); var goal: Vector3 = vac if vac != null else Vector3(sin(id + time * .2) * 8, 0, cos(id * 2 + time * .15) * 5)
	for k in 9:                                        # drive the real curve in thought
		var a: float = o.f + [0, .3, -.3, .8, -.8, 1.5, -1.5, 2.6, -2.6][k]; var f: float = o.f; var q: Vector3 = o.p; var free := 0.0
		for s in 22:
			f = rotate_toward(f, a, tr * .055); var d := Vector3(sin(f), 0, cos(f)); q += d * sp * .055
			if blocked(q + d * .3, id) or blocked(q + d.rotated(Vector3.UP, .8) * .42, id) or blocked(q + d.rotated(Vector3.UP, -.8) * .42, id): break
			free = s * .055 * sp
		free = minf(free, 6.5) - k * .06 + rng.randf() * .5 - minf(goal.distance_to(q) * (.09 if vac != null else .03), 1.5); if free > best: best = free; bf = a
	p.move = Vector2(sin(bf), cos(bf)); p.press(0, best > 5.5 and rng.randf() < .04)
func build() -> void:
	area = K.a; Make.world(self, Color("#1c3b4c"), Color("#52a6a8"), knob.has("dark")); camera(Vector3(0, area.size.x * .8, area.size.x * .4), Vector3(0, 0, -.35), 40)
	board(Vector3(area.size.x, 1, area.size.y), Color("#24303c"), Color("#efe0bf")); for i in range(1, 10): Make.box(self, Vector3(.05, .02, area.size.y), Color("#31424f"), Vector3(area.position.x + area.size.x * i / 10, .0, 0), .005); Make.box(self, Vector3(area.size.x, .02, .05), Color("#31424f"), Vector3(0, .0, area.position.y + area.size.y * i / 10), .005)
	decor(Junk.TOOLS, Color("#6d5a52"), area, -1.3, 6)
	vn = Node3D.new(); add_child(vn); var j := Junk.new(); j.box(Vector3(1.3, .7, 1.0), Color("#e0533c"), Vector3(0, .45, 0), Vector3.ZERO, .25); j.tube(.3, .3, .2, Color("#2b2b33"), Vector3(-.5, .3, .5), Vector3(PI / 2, 0, 0)); j.tube(.3, .3, .2, Color("#2b2b33"), Vector3(.5, .3, .5), Vector3(PI / 2, 0, 0)); j.tube(.1, .1, 1.3, Color("#8b929a"), Vector3(.9, .75, 0), Vector3(0, 0, -.8)); j.box(Vector3(.5, .14, .9), Color("#2b2b33"), Vector3(1.4, .25, 0), Vector3.ZERO, .05); j.bake(vn); Make.add(vn, Make.ring(1.2, 1.4), Make.mat(UI.GOLD, .3, 1.0), Vector3.UP * .06)
	for i in ids:
		var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.mesh = Make.pill(.17 * kn("size"), .62 * kn("size")); m.instance_count = 3000; m.visible_instance_count = 0
		var n := MultiMeshInstance3D.new(); n.multimesh = m; n.material_override = Make.mat(Game.me.color(i), .3, .45); n.custom_aabb = AABB(Vector3(-30, -1, -20), Vector3(60, 4, 40)); add_child(n); mm[i] = m
		var e := Node3D.new(); add_child(e); Make.box(e, Vector3(.7, .5, .7), Game.me.color(i), Vector3(0, .25, .1), .14); for x: float in [-.17, .17]: Make.box(e, Vector3(.09, .12, .45), Color("#e8e4da"), Vector3(x, .25, .6), .02); Make.add(e, Make.ball(.1), Make.mat(Color.WHITE), Vector3(x, .55, .2)); Make.add(e, Make.ball(.055), Make.mat(Color("#111111")), Vector3(x, .57, .28))
		e.scale = Vector3.ONE * kn("size") * 1.45; ends[i] = e; Make.label(e, Game.me.nm(i), Vector3(0, 1.3, 0), 44, Game.me.color(i).lightened(.35)); if knob.has("dark"): var l := OmniLight3D.new(); l.position = Vector3(0, 2, 1); l.omni_range = 7; l.light_energy = 2.2; l.light_color = Color("#ffe2a8"); e.add_child(l)
	set_meta("r", 0)
func view(_dt: float) -> void:
	if S.r != get_meta("r"): set_meta("r", S.r); lastp.clear(); for i in mm: mm[i].visible_instance_count = 0
	vn.visible = S.v != null; if vn.visible: vn.position = S.v; vn.rotation.y += _dt * 1.5
	for i in ids:
		var p: Vector3 = S.p[i][0]; ends[i].position = ends[i].position.lerp(p, .5) if ends[i].position.distance_to(p) < 2 else p; ends[i].rotation.y = S.p[i][1]; ends[i].visible = S.p[i][2] & ALIVE
		if not S.g.get(i, false) or not S.p[i][2] & ALIVE: lastp.erase(i); continue
		if not lastp.has(i): lastp[i] = p; continue
		var d: Vector3 = p - lastp[i]; var l := d.length()
		while l > .22 and mm[i].visible_instance_count < 3000:
			var q: Vector3 = lastp[i] + d.normalized() * .22; var b := Basis(Vector3.UP.cross(d).normalized(), PI / 2); mm[i].set_instance_transform(mm[i].visible_instance_count, Transform3D(b, q + Vector3.UP * .18)); mm[i].visible_instance_count += 1; lastp[i] = q; d = p - q; l = d.length()
