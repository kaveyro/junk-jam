extends Slap
# Side view of a bathtub. The water is a row of springs (u height, w speed); everything floats on it by its real depth.
const HW := 15.0                              # half the tub
const NW := 48
const DX := 2 * HW / (NW - 1)
const TALL := 1.0
const EVERY := 13.0
const JUNK := ["duck", "crate", "melon", "washer", "duck", "anvil", "cow", "bowling", "piano"]
const GOLD := ["gold", "cup", "vase"]
const FLOATS := {"duck": 3.0, "anvil": .25, "bowling": .4, "gold": .5, "washer": .8, "piano": 1.25}
var pl := {}
var pts := {}
var raft := 0
var u := PackedFloat32Array()
var w := PackedFloat32Array()
var things := {}                              # slot -> [kind, radius, age]
var next_g := 1.5
var next_j := 6.0
var num := 0
var check := EVERY
var gust := 0.0                               # a big wave is being made, at the left (+) or right (-) end
var gusts := [20.0, 36.0, 50.0, 62.0, 71.0]
# picture
var deck: Node3D
var sea: ShaderMaterial
var hs := PackedFloat32Array()
var clock: Label3D
var said := 99

func rw() -> float: return [0, 0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0, 16.0][ids.size()]
func rad() -> float: return .52 * clampf(kn("size"), .8, 1.3)
func setup() -> void:
	start(-20); ph.nap = false; limit = 80; u.resize(NW); w.resize(NW)
	for s: float in [-1.0, 1.0]: ph.body(Vector2(s * (HW + 1), 4), [Phys.box(2, 40)], {"type": 0, "fr": 0.0})
	raft = ph.body(Vector2(0, .2), [Phys.box(rw(), TALL, Vector2.ZERO, 0, .1)], {"dens": .17, "fr": .55, "ad": .6, "tag": "raft"})
	for n in ids.size(): pts[ids[n]] = 0; pl[ids[n]] = {"b": ph.body(Vector2((n - (ids.size() - 1) / 2.0) * 1.5, 1.6), [Phys.ball(rad())], {"dens": .9 / (PI * rad() * rad()), "fix": true, "fr": .06, "re": .1, "ld": 0.0, "tag": ids[n]}), "f": 1.0, "stun": 0.0, "cd": 0.0, "air": 0.0, "wet": 0.0, "wave": 0.0}
	pack()
func sea_at(x: float) -> float: var q := clampf((x + HW) / DX, 0, NW - 1.01); var k := int(q); return lerpf(u[k], u[k + 1], q - k)
func stir(x: float, v: float, wide := 2) -> void: var k := clampi(roundi((x + HW) / DX), 0, NW - 1); for q in range(maxi(0, k - wide), mini(NW, k + wide + 1)): w[q] += v * (1 - absf(q - k) / (wide + 1.0))
func dry(i: int) -> bool: var b: int = pl[i].b; return pl[i].wet <= 0 and ph.pos[b].y > sea_at(ph.pos[b].x) and absf(ph.to_local(raft, ph.pos[b]).x) < rw() / 2 + .4

func tick(dt: float) -> void:
	for q in 2:                                                # water
		var h := dt / 2
		for k in NW: w[k] += ((u[maxi(k - 1, 0)] + u[mini(k + 1, NW - 1)] - 2 * u[k]) * 210 - u[k] * 5) * h; w[k] *= 1 - .55 * h
		for k in NW: u[k] = clampf(u[k] + w[k] * h, -2.4, 2.6)
	if gusts and time > gusts[0]: gusts.pop_front(); gust = 1.3 * (1 if rng.randf() < .5 else -1); fx("say", [["Big wave!", "Große Welle!"], Color("#7fe0ff")]); snd("whoosh", .6)
	if gust != 0: var k0 := 0 if gust > 0 else NW - 1; for k in 5: w[absi(k0 - k)] += 22 * dt * (1 + time / limit); gust = move_toward(gust, 0, dt)
	var r := rw(); var cell := r / 9                             # raft: nine columns of water below it
	for k in 9:
		var p := ph.at(raft, Vector2((k - 4) * cell, 0)); var d := clampf(sea_at(p.x) - p.y + TALL / 2, 0, TALL)
		if d > 0: var v := ph.speed_at(raft, p); ph.push(raft, Vector2(-v.x * .25, 20 * d - v.y * 1.6) * cell * dt, p); stir(p.x, v.y * dt * .8, 1)
	ph.push(raft, Vector2(-ph.pos[raft].x * .5 * dt * 5, 0)); if absf(ph.ang[raft]) > .5: ph.om[raft] -= (ph.ang[raft] - signf(ph.ang[raft]) * .5) * 30 * dt
	for i in ids: walk(i, dt)
	for s: int in things.keys():
		var t: Array = things[s]; var b: int = slots[s]; swim(b, t[1], FLOATS.get(t[0], 1.5), dt); t[2] += dt
		if ph.pos[b].y < -6 or t[2] > 24: fx("burst", [v3(ph.pos[b], .5), Color("#cdeefa"), 8]); snd("bubble"); toss(s); things.erase(s); continue
		if t[0] in GOLD:
			for i in ids:
				if ph.pos[pl[i].b].distance_to(ph.pos[b]) < rad() + t[1] + .2 and pl[i].stun <= 0: var n := 2 if t[0] != "gold" else 3; pts[i] += n; snd("coin", 1 + .1 * n); fx("at", [v3(ph.pos[b], .8), "+%d" % n, Game.me.color(i)]); fx("burst", [v3(ph.pos[b], .8), UI.GOLD, 10]); toss(s); things.erase(s); break
	next_g -= dt; next_j -= dt; var x := ph.pos[raft].x + rng.randf_range(-.46, .46) * r
	if next_g <= 0: next_g = rng.randf_range(2.0, 3.4) * 5 / (ids.size() + 2); rain(GOLD[rng.randi() % 3], x, .85)
	if next_j <= 0: next_j = lerpf(5.0, 2.6, time / limit); rain(JUNK[num % JUNK.size()], x, .95); num += 1
	check -= dt
	if check <= 0:
		check = EVERY; var last := left() < EVERY; var n := 5 if last else 2; snd("bell"); snd("camera"); fx("flash", [])
		for i in ids: if dry(i): pts[i] += n; fx("at", [v3(ph.pos[pl[i].b] + Vector2.UP, .8), ["Dry! +%d" % n, "Trocken! +%d" % n], Game.me.color(i)])
	ph.step(dt); thuds(dt, 5.0)
	pack()
func rain(k: String, x: float, s: float) -> void:
	var sh := Prop.shapes(k, s); var i := put(ph.body(Vector2(x, 13), sh, Prop.opt(k, {"dens": .3 if FLOATS.get(k, 1.5) > 1 else .85, "fr": .35, "ang": rng.randf_range(-.4, .4), "vel": Vector2(0, -6), "tag": k})), k); things[i] = [k, .45 if k in GOLD else .65, 0.0]; fx("mark", [x])
func swim(b: int, r: float, fl: float, dt: float) -> float:   # -> how deep, 0..1
	var p := ph.pos[b]; var lv := sea_at(p.x); var deep := clampf((lv - p.y + r) / (2 * r), 0, 1); if deep <= 0: return 0.0
	var v := ph.vel[b]; if v.y < -4 and deep < .6: stir(p.x, v.y * .22 * minf(2, r * 2), 1); fx("burst", [Vector3(p.x, lv, .8), Color("#cdeefa"), 7]); snd("splash", rng.randf_range(.9, 1.3)); ph.vel[b].y *= .45
	ph.vel[b] += Vector2((sea_at(p.x - .6) - sea_at(p.x + .6)) * 7, 20 * fl) * deep * dt; ph.vel[b] *= 1 - 2.6 * deep * dt; ph.om[b] *= 1 - 2 * deep * dt; return deep

func walk(i: int, dt: float) -> void:
	var o: Dictionary = pl[i]; var p := pad(i); var b: int = o.b
	for k: String in ["stun", "cd", "wave"]: o[k] = maxf(0, o[k] - dt)
	var g := ph.gnd[b]; var mx := p.move.x if o.stun <= 0 else 0.0; o.air = 0.0 if g >= 0 else o.air + dt; var sp := kn("speed")
	if absf(mx) > .2: o.f = signf(mx)
	var deep := swim(b, rad(), 1.55, dt); var was: float = o.wet; o.wet = .3 if deep > .35 else maxf(0, o.wet - dt)
	if was <= 0 and o.wet > 0: fx("at", [v3(ph.pos[b] + Vector2.UP, .8), ["Splash!", "Platsch!"], Game.me.color(i)]); snd("splash", .7); fx("act", [i, "hurt"])
	if deep > .3:
		ph.vel[b].x = move_toward(ph.vel[b].x, mx * 5.2 * sp, 22 * dt); var under := absf(ph.to_local(raft, ph.pos[b]).x) < rw() / 2 and ph.pos[b].y < ph.pos[raft].y
		if under: ph.vel[b].x += signf(ph.pos[b].x - ph.pos[raft].x) * 14 * dt; ph.vel[b].y = minf(ph.vel[b].y, 1)
		if p.hit[0] and o.wave <= 0 and o.stun <= 0: o.wave = .9; ph.vel[b].y = 11.5 if not under else 2.0; stir(ph.pos[b].x, 7.5, 3); snd("splash", 1.3); fx("act", [i, "jump"]); fx("burst", [v3(ph.pos[b], .9), Color("#cdeefa"), 10])
	elif g >= 0:
		var up_ := ph.gn[b]; var tn := Vector2(up_.y, -up_.x); var base := ph.speed_at(g, ph.pos[b] - up_ * rad()).dot(tn); var v := ph.vel[b].dot(tn); var hold := maxf(3.5, 30 - absf(tn.y) * 62) * (.4 if kn("fric") < 1 else 1.0) * (1.0 if o.stun <= 0 else .3)      # steep and wet: no grip
		ph.vel[b] += tn * (move_toward(v, base + mx * 6.4 * sp, hold * dt) - v); if p.hit[0] and o.stun <= 0: hop(o, i)
	else:
		ph.vel[b].x = move_toward(ph.vel[b].x, mx * 6.2 * sp, 20 * absf(mx) * dt)
		if p.hit[0] and o.stun <= 0 and o.air < .12: hop(o, i)
	if p.hit[1] and o.cd <= 0 and o.stun <= 0:
		o.cd = .8; fx("act", [i, "punch"]); ph.vel[b].x += o.f * 3; var hit := false
		for e in ids:
			var d := ph.pos[pl[e].b] - ph.pos[b]
			if e == i or d.length() > 1.9 * maxf(1, kn("size")) or d.x * o.f < -.2 or pl[e].stun > 0: continue
			hit = true; pl[e].stun = .45; ph.vel[pl[e].b] += Vector2(o.f * 7.5, 4); fx("act", [e, "hurt"]); fx("burst", [v3(ph.pos[pl[e].b], .8), Color.WHITE, 6])
		snd("boing" if hit else "whoosh")
func hop(o: Dictionary, i: int) -> void: var b: int = o.b; o.air = 1.0; ph.vel[b].y = maxf(ph.vel[b].y, 0) * .5 + 9.5; ph.push(raft, Vector2(0, -2.2), ph.pos[b]) if ph.gnd[b] == raft else null; fx("act", [i, "jump"]); snd("jump")

func pack() -> void:
	var l := PackedByteArray(); l.resize(NW); for k in NW: l.encode_s8(k, clampi(roundi(u[k] * 45), -127, 127))
	S = {"d": pack_b(ids.map(func(i: int) -> int: return pl[i].b) + [raft]), "u": l, "v": ids.map(func(i: int) -> Array: var o: Dictionary = pl[i]; return [ph.vel[o.b].snapped(Vector2.ONE * .1), int(o.f > 0) | int(o.stun > 0) << 1 | int(o.air > .1) << 2 | int(o.wet > 0) << 3, pts[i]]), "c": ceili(check)}; send_slots()
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return "%d" % S.v[ids.find(id)][2] if S.has("v") else ""

func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; var b: int = o.b; var q := ph.pos[b]; var half_ := rw() / 2; var lx := ph.to_local(raft, q).x; p.move = Vector2.ZERO
	if o.wet > 0:
		var d := ph.pos[raft].x - q.x; var side := absf(lx) - half_
		if side < 0: p.move.x = signf(lx); return
		p.move.x = signf(d); if side < 1.7 and rng.randf() < .12: p.tap(0)
		return
	var to := -signf(ph.ang[raft]) * minf(4, absf(ph.ang[raft]) * -26) + sin(id * 2.4) * half_ * .45; var best := 6.0
	for s: int in things:
		if things[s][0] in GOLD and ph.pos[slots[s]].y < 7: var d := absf(ph.pos[slots[s]].x - q.x); if d < best and absf(ph.to_local(raft, ph.pos[slots[s]]).x) < half_ - .4: best = d; to = ph.pos[slots[s]].x - ph.pos[raft].x
	if absf(lx) > half_ - 1.4: to = 0.0
	var r := to - lx; p.move.x = clampf(r, -1, 1) if absf(r) > .3 else 0.0
	for e in ids: if e != id and ph.pos[pl[e].b].distance_to(q) < 1.7 and rng.randf() < .03 and (check < 4 or absf(ph.to_local(raft, ph.pos[pl[e].b]).x) > half_ * .5): p.move.x = signf(ph.pos[pl[e].b].x - q.x); p.tap(1)
	if rng.randf() < .004 or absf(ph.vel[b].x) < .3 and absf(r) > 1 and rng.randf() < .08: p.tap(0)

# ---------------------------------------------------------------- picture
func picture(kind: String, _s: int) -> Node3D: var n := Prop.node(kind); n.scale = Vector3.ONE * (.85 if kind in GOLD else .95); return n
func build() -> void:
	Make.world(self, Color("#6fb7c4"), Color("#e9f0ea"), dark(), Color("#fff1d6"), Vector3(-42, -26, 0), -30); camera(Vector3(0, 6.2, 27), Vector3(0, 3.9, 0), 38); var W := Color("#f4efe4")
	var j := Junk.new(); var g := RandomNumberGenerator.new(); g.seed = 3
	for x in 22: for y in 9: j.box(Vector3(2.32, 2.32, .3), Color("#58aeb2").lightened(.06 * ((x * 3 + y * 5) % 4)) if y != 5 else Color("#f0c96a"), Vector3((x - 10.5) * 2.4, y * 2.4 - 1.0, -7), Vector3.ZERO, .08)
	j.box(Vector3(60, 24, .2), Color("#dfe9e2"), Vector3(0, 8, -7.2), Vector3.ZERO, .02)
	j.box(Vector3(34.5, 9, .8), W, Vector3(0, -2.6, -3.6), Vector3.ZERO, .3); j.box(Vector3(35, .8, 1.5), W.lightened(.3), Vector3(0, 2.2, -3.7), Vector3.ZERO, .35); j.box(Vector3(35, 3, 8), W.darkened(.06), Vector3(0, -8, 0), Vector3.ZERO, .4)
	for s: float in [-1.0, 1.0]: j.box(Vector3(1.4, 10.5, 8), W, Vector3(s * (HW + .8), -2.6, 0), Vector3.ZERO, .4); j.box(Vector3(1.9, .8, 8.6), W.lightened(.3), Vector3(s * (HW + .9), 2.6, 0), Vector3.ZERO, .36)
	var M := Color("#d9b04a"); j.tube(.4, .4, 4.2, M, Vector3(12.4, 4.4, -4.2)); j.tube(.36, .36, 2.6, M, Vector3(12.4, 6.4, -3.1), Vector3(PI / 2, 0, 0)); j.tube(.5, .4, .8, M, Vector3(12.4, 6.0, -1.9)); for s: float in [-1.4, 1.4]: j.tube(.18, .18, 1.5, M, Vector3(12.4 + s, 4.5, -4.2), Vector3(0, 0, PI / 2)); j.ball(.42, Color("#e8564a") if s < 0 else Color("#4a8fd0"), Vector3(12.4 + s * 1.5, 4.5, -4.2))
	j.thing("soap", Vector3(-10.5, 2.6, -3.8), .3, 1.1); j.thing("jar", Vector3(-13.2, 2.6, -3.8), .3, 1.0, 1); j.thing("sock", Vector3(6.8, 2.6, -3.8), .5, .9, 2); j.thing("tree", Vector3(-7.4, 2.6, -3.9), 0, .7)
	j.box(Vector3(5.4, .25, .25), M, Vector3(-9.4, 10.6, -6.3), Vector3.ZERO, .1); j.box(Vector3(3.8, 4.2, .3), Color("#e8705a"), Vector3(-9.4, 8.6, -6.2), Vector3.ZERO, .12); for k in 3: j.box(Vector3(3.84, .35, .32), Color("#f6e3bd"), Vector3(-9.4, 7.4 + k * .8, -6.18), Vector3.ZERO, .08)
	j.tube(2.0, 2.0, .4, Color("#8a5535"), Vector3(0, 9.6, -6.6), Vector3(PI / 2, 0, 0), 32); j.tube(1.75, 1.75, .44, Color("#fbf6ea"), Vector3(0, 9.6, -6.6), Vector3(PI / 2, 0, 0), 32)
	j.bake(self, .45); clock = Make.label(self, "", Vector3(0, 9.6, -6.2), 190, UI.DARK, false); clock.outline_size = 0
	deck = Node3D.new(); add_child(deck); var d := Junk.new(); var r := rw(); var cs := [Color("#e8564a"), Color("#f6e3bd")]; var c := int(r)
	for k in c: d.box(Vector3(r / c - .04, TALL * .62, 4.4), cs[k % 2], Vector3((k + .5) * r / c - r / 2, TALL * .19, 0), Vector3.ZERO, .12); for z: float in [-2.35, 2.35]: d.box(Vector3(.16, .12, .5), Color("#f6e3bd"), Vector3((k + .5) * r / c - r / 2, TALL * .2, z), Vector3.ZERO, .04)
	for s: float in [-1.0, -.34, .34, 1.0]: for z: float in [-1.4, 1.4]: var y := Color("#f7c531"); var q := Vector3(s * (r / 2 - 1.0), -TALL * .3, z); d.ball(.62, y, q, Vector3(1.25, .85, 1)); if absf(s) == 1: d.ball(.4, y, q + Vector3(s * 1.1, .42, 0)); d.ball(.16, Color("#ef6a2f"), q + Vector3(s * 1.5, .36, 0), Vector3(1.4, .5, 1)); d.ball(.07, UI.DARK, q + Vector3(s * 1.3, .55, .3))
	d.bake(deck, .8)
	for i in ids: var f := Fig.of(i); f.scale = Vector3.ONE * 1.25 * clampf(kn("size"), .8, 1.3); f.set_dark(dark()); add_child(f); figs[i] = f
	hs.resize(NW); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 94:
		var x0 := -HW + k * HW / 47; var x1 := x0 + HW / 47
		for q: Array in [[Vector3(x0, -7, 2.9), Vector3(x1, -7, 2.9), Vector3(x1, 0, 2.9), Vector3(x0, 0, 2.9), 0.0], [Vector3(x0, 0, 2.9), Vector3(x1, 0, 2.9), Vector3(x1, 0, -3.1), Vector3(x0, 0, -3.1), 1.0]]:
			for v: int in [0, 2, 1, 0, 3, 2]: st.set_uv(Vector2(q[4], 1.0 if q[v].y == 0 else 0.0)); st.add_vertex(q[v])
	sea = ShaderMaterial.new(); sea.shader = Shader.new(); sea.shader.code = "shader_type spatial; render_mode unshaded, cull_disabled, shadows_disabled; uniform float h[48]; uniform float lum = 1.0; varying vec3 p; void vertex(){ float q = clamp((VERTEX.x + 15.0) / 30.0 * 47.0, 0.0, 46.99); int k = int(q); float y = mix(h[k], h[k + 1], q - float(k)); VERTEX.y += y * UV.y; p = vec3(VERTEX.x, UV.y > .5 ? 0.0 : -7.0, VERTEX.z); } void fragment(){ if (UV.x > .5) { float s = sin(p.x * 1.7 + TIME * 1.3 + sin(p.z * 2.0)) * sin(p.z * 2.6 - TIME); ALBEDO = mix(vec3(.45, .84, .93), vec3(.9, .99, 1.0), smoothstep(.72, .8, s)) * lum; ALPHA = .8; } else { ALBEDO = mix(vec3(.10, .42, .62), vec3(.32, .74, .88), smoothstep(0.0, 1.0, UV.y)) * lum; if (UV.y > .965) ALBEDO = vec3(.93, 1.0, 1.0) * lum; ALPHA = .52 + .4 * step(.965, UV.y); } }"
	sea.set_shader_parameter("lum", .35 if dark() else 1.0); var m := MeshInstance3D.new(); m.mesh = st.commit(); m.material_override = sea; m.extra_cull_margin = 4; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m)
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	if n == "flash": FX.ring(self, Vector3(0, 9.6, -6), 3.5, Color.WHITE); said = 99
	if n == "mark": FX.burst(self, Vector3(a[0], 12, 0), Color.WHITE, 3)
func view(dt: float) -> void:
	show_slots(dt); glide(deck, p_of(S.d, ids.size()), a_of(S.d, ids.size()), dt)
	for k in NW: hs[k] = lerpf(hs[k], S.u.decode_s8(k) / 45.0, 1 - exp(-28 * dt))
	sea.set_shader_parameter("h", hs); clock.scale = clock.scale.lerp(Vector3.ONE, 1 - exp(-8 * dt))
	if S.c != said: said = S.c; clock.text = str(S.c); clock.modulate = Color("#d9432f") if S.c <= 3 else UI.DARK; clock.scale = Vector3.ONE * (1.5 if S.c <= 3 else 1.1); if S.c <= 3 and S.c > 0: Sfx.play("tick", 1.0)
	for n in ids.size():
		var i: int = ids[n]; var f: Fig = figs[i]; var v: Array = S.v[n]; var p := p_of(S.d, n); var q := Vector3(p.x, p.y - rad(), .5 + (n % 3 - 1) * .5); f.position = q if f.position.distance_to(q) > 4 else f.position.lerp(q, 1 - exp(-30 * dt)); f.rotation.y = lerp_angle(f.rotation.y, 1.0 if v[1] & 1 else -1.0, 1 - exp(-14 * dt)); f.rotation.z = lerp_angle(f.rotation.z, a_of(S.d, ids.size()) * .8 if not v[1] & 12 else 0.0, 1 - exp(-12 * dt))
		f.vel = Vector3(v[0].x, 0, 0); f.air = v[1] & 12
		if Game.me.flow.phase == "play": f.mood = "stun" if v[1] & 2 else "scared" if v[1] & 8 else ""
