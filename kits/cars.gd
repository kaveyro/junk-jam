class_name Cars extends Arena
# Kit for everything on wheels. The car turns towards the stick, so nobody has to learn steering.
var cn := {}
var anchor := {}
var smoke := {}
func drive(id: int, p: Pad, dt: float, top := 13.0, acc := 30.0, grip := 5.5, turn := 5.0) -> void:
	var o: Dictionary = pl[id]; o.stun = maxf(0, o.stun - dt); o.safe = maxf(0, o.safe - dt); o.cd = maxf(0, o.cd - dt); o["fuel"] = clampf(o.get("fuel", 1.0) + dt * .16, 0, 1)
	var want: bool = p.move.length() > .2 and o.stun <= 0; var boost: bool = p.down(0) and o.fuel > .02 and o.stun <= 0; o.dash = .1 if boost else 0.0
	if boost: o.fuel -= dt * .62
	if want and not o.air: o.f = rotate_toward(o.f, atan2(p.move.x, p.move.y), turn * dt * clampf(.45 + Vector2(o.v.x, o.v.z).length() / 9, 0, 1))
	var d := Vector3(sin(o.f), 0, cos(o.f)); var h := Vector3(o.v.x, 0, o.v.z)
	if not o.air: 
		if want or boost: h += d * acc * (1.7 if boost else 1.0) * dt * (.45 + .55 * kn("fric"))
		var along := h.dot(d); var side := h - d * along; h = d * along * exp(-dt * (.9 if want or boost else 2.2 * kn("fric"))) + side * exp(-grip * kn("fric") * dt)
	elif boost: h += d * acc * .7 * dt
	h = h.limit_length(top * kn("speed") * (1.55 if boost else 1.0)) if h.length() < top * 2 else h * exp(-3 * dt)
	o.v = Vector3(h.x, o.v.y - 30 * kn("grav") * dt, h.z); o.p += o.v * dt; var fl := floor_at(o.p)
	if o.p.y <= fl and o.p.y > fl - .7: o.p.y = fl; o.v.y = maxf(0, o.v.y); o.air = false
	else: o.air = true
	if fence:
		var r := rad()
		if absf(o.p.x - area.get_center().x) > area.size.x / 2 - r: o.p.x = clampf(o.p.x, area.position.x + r, area.end.x - r); o.v.x *= -.4
		if absf(o.p.z - area.get_center().y) > area.size.y / 2 - r: o.p.z = clampf(o.p.z, area.position.y + r, area.end.y - r); o.v.z *= -.4
func rad() -> float: return .95 * kn("size")
func crash(power := 1.25) -> void:         # cars bounce off each other, the faster one wins
	var a := alive()
	for i in a.size(): for j in range(i + 1, a.size()):
		var x: Dictionary = pl[a[i]]; var y: Dictionary = pl[a[j]]; var d: Vector3 = y.p - x.p
		if absf(d.y) > 1.5: continue
		d.y = 0; var l := d.length()
		if l >= rad() * 2 or l < .001: continue
		d /= l; var k := rad() * 2 - l; x.p -= d * k / 2; y.p += d * k / 2; var rel: float = (x.v - y.v).dot(d)
		if rel <= 0: continue
		x.v -= d * rel * power * (.6 if x.dash > 0 else 1.0); y.v += d * rel * power * (.6 if y.dash > 0 else 1.0); x["by"] = a[j]; y["by"] = a[i]; x["byt"] = time; y["byt"] = time
		if rel > 6: snd("hit", .8); fx("burst", [(x.p + y.p) / 2 + Vector3.UP * .6, UI.GOLD, int(minf(24, rel))]); fx("shake", [minf(.5, rel * .025)]); x.stun = maxf(x.stun, .12 if x.dash > 0 else .25); y.stun = maxf(y.stun, .12 if y.dash > 0 else .25)
func make_cars() -> void:
	for i in ids:
		var c: Color = Game.me.color(i) if team.is_empty() else Game.TEAMS[team[i]]; var n := Node3D.new(); add_child(n); var b := Node3D.new(); n.add_child(b)
		Make.box(b, Vector3(1.5, .5, 2.1), c, Vector3(0, .5, 0), .24, .25); Make.box(b, Vector3(1.2, .3, .9), c.lightened(.25), Vector3(0, .85, -.45), .14); Make.box(b, Vector3(1.66, .22, .3), Color("#efe7d6"), Vector3(0, .42, 1.05), .1); Make.box(b, Vector3(1.4, .08, .4), c.darkened(.3), Vector3(0, 1.25, -1.0), .03)
		for x: float in [-.42, .42]: Make.add(b, Make.ball(.14), Make.mat(Color("#fff4c8"), .3, 1.2), Vector3(x, .55, 1.03)); Make.add(b, Make.tube(.05, .05, .4), Make.mat(c.darkened(.3)), Vector3(x, 1.05, -1.0))
		for x: float in [-.78, .78]: for z: float in [-.68, .7]: Make.add(b, Make.tube(.32, .32, .3), Make.mat(Color("#2b2726"), .8), Vector3(x, .32, z), Vector3.ONE, Vector3(0, 0, PI / 2)); Make.add(b, Make.tube(.15, .15, .32), Make.mat(Color("#d9d3c7")), Vector3(x, .32, z), Vector3.ONE, Vector3(0, 0, PI / 2))
		var f := Fig.of(i); f.scale = Vector3.ONE * .62; f.position = Vector3(0, .55, -.05); f.mood = "sit"; f.set_dark(knob.has("dark")); b.add_child(f); f.tag.scale = Vector3.ONE * 2.2; f.tag.position.y += .5; figs[i] = f
		var s := CPUParticles3D.new(); s.mesh = Make.ball(.16); s.material_override = Make.mat(Color("#ffb14a"), .3, 2.5); s.position = Vector3(0, .5, -1.2); s.direction = Vector3.BACK * -1; s.direction = Vector3(0, .2, -1); s.spread = 14; s.initial_velocity_min = 4; s.initial_velocity_max = 7; s.lifetime = .3; s.amount = 18; s.gravity = Vector3.ZERO; s.emitting = false; s.scale_amount_max = 1.2; s.scale_amount_min = .4; b.add_child(s); smoke[i] = s
		n.scale = Vector3.ONE * kn("size"); n.position = S.p[i][0]; n.rotation.y = S.p[i][1]; n.set_meta("b", b); cn[i] = n; anchor[i] = n
func show_cars(dt: float) -> void:
	var k := 1 - exp(-20 * dt)
	for i in S.p:
		var a: Array = S.p[i]; var n: Node3D = cn[i]; n.visible = a[2] & ALIVE and (not a[2] & SAFE or fmod(time, .2) < .13); n.position = n.position.lerp(a[0] + a[3] * .03, k) if n.position.distance_to(a[0]) < 5 else a[0]
		var old := n.rotation.y; n.rotation.y = lerp_angle(old, a[1], k); var b: Node3D = n.get_meta("b"); b.rotation.z = lerpf(b.rotation.z, clampf(angle_difference(old, n.rotation.y) / maxf(dt, .001) * .05, -.22, .22), .2); b.rotation.x = lerpf(b.rotation.x, -.16 if a[2] & AIR else -.05 if a[2] & DASH else 0.0, .2); smoke[i].emitting = bool(a[2] & DASH)
