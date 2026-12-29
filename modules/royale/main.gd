extends Arena
# weapon: damage, pause, ammo, range, speed, push
const W := {"fist": [9, .45, 999, 1.9, 0, 8], "band": [6, .24, 22, 13, 25, 2], "corn": [5, .9, 8, 7.5, 21, 3], "plunger": [34, 1.05, 6, 18, 18, 15], "balloon": [27, .85, 6, 9, 11, 10], "chicken": [18, .62, 10, 2.5, 0, 17]}
const LOOT := ["band", "corn", "plunger", "balloon", "chicken", "plaster", "lid"]
const COL := {"band": Color("#e8604a"), "corn": Color("#e8b33a"), "plunger": Color("#c0493a"), "balloon": Color("#4aa8e0"), "chicken": Color("#f2d04a"), "plaster": Color("#e8b08a"), "lid": Color("#a9b6bd")}
var hp := {}
var lid := {}
var gun := {}                # seat -> [weapon, ammo]
var lost := {}
var kills := {}
var last := {}               # who hit whom last
var loot: Array = []         # [n, kind, pos]
var sh: Array = []           # {n, p, v, k, by, left, h, to, t, len}
var num := 0
var eye := Vector3.ZERO      # middle of the storm
var eye_to := Vector3.ZERO
var r0 := 18.0
var sr := 18.0
var parcel := 14.0
# picture
var ln := {}
var bn := {}
var item := {}
var bars := {}
var devil := {}
var fog: ShaderMaterial
var puffs: MultiMeshInstance3D
var look := Vector4.ZERO     # x, z, radius shown

func setup() -> void:
	var n := ids.size(); r0 = 10.5 + n * .95; sr = r0; area = Rect2(-21, -13, 42, 26); fence = true; circle_spawn(r0 * .62)
	for i in ids: hp[i] = 100.0; lid[i] = 0.0; gun[i] = ["fist", 999]; kills[i] = 0
	var blocks := []
	for k in 200:
		if blocks.size() >= 6 + n: break
		var big: Vector2 = [Vector2(2.2, 2.2), Vector2(3.6, 1.4), Vector2(1.4, 3.6), Vector2(2.2, 2.2), Vector2(4.6, 1.2)][rng.randi() % 5]; var p := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (r0 - 2) - big / 2; var w := Rect2(p, big)
		if pl.values().any(func(o: Dictionary) -> bool: return w.grow(1.6).has_point(Vector2(o.p.x, o.p.z))) or blocks.any(func(b: Array) -> bool: return (b[0] as Rect2).grow(1.8).intersects(w)): continue
		if w.position.y < -11.5 or w.end.y > 11.5: continue
		blocks.append([w, rng.randi() % 100])
	K = {"w": blocks, "r": r0}; walls = blocks.map(func(b: Array) -> Rect2: return b[0]); eye_to = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-.7, .7)) * r0 * .5
	for k in 7 + n * 2: drop(LOOT[k % 7], r0 * .92)
	put()
func blocked(p: Vector3, m := .7) -> bool: return walls.any(func(w: Rect2) -> bool: return w.grow(m).has_point(Vector2(p.x, p.z)))
func drop(k: String, r: float, high := false) -> void:
	for q in 30:
		var a := rng.randf() * TAU; var p := eye + Vector3(cos(a), 0, sin(a)) * sqrt(rng.randf()) * r; p.x = clampf(p.x, -19, 19); p.z = clampf(p.z, -11.5, 11.5)
		if not blocked(p, 1.0) and loot.all(func(l: Array) -> bool: return l[2].distance_to(p) > 1.8): num += 1; loot.append([num, k, p]); if high: fx("burst", [p + Vector3.UP, COL[k], 18]); snd("pop", .7)
		if loot and loot[-1][0] == num and loot[-1][2] == p: return
func put() -> void:
	S = {"e": [eye, sr], "l": loot, "h": hp, "a": lid, "g": gun, "b": sh.map(func(x: Dictionary) -> Array: return [x.n, x.p, x.k]), "d": lost.keys()}; pack()
func radius_at(t: float) -> float: return r0 if t < 8 else lerpf(r0, 3.2, (t - 8) / 74.0) if t < 82 else maxf(0, 3.2 - (t - 82) * .15)
func hurt(i: int, d: float, by: int, v := Vector3.ZERO) -> void:
	if not pl[i].on or pl[i].safe > 0: return
	d *= [1, 1, .15, .21, .27, .31, .33, .34, .35][ids.size()]; var a := minf(lid[i], d); lid[i] -= a; hp[i] -= d - a; if by: last[i] = by
	if v != Vector3.ZERO: pl[i].v = v; pl[i].stun = maxf(pl[i].stun, minf(.3, v.length() * .02)); fx("act", [i, "hurt"])
	if hp[i] <= 0: out(i)
func out(i: int) -> void:
	hp[i] = 0.0; pl[i].on = false; lost[i] = time; fx("boom", [pl[i].p + Vector3.UP * .5, 2.2]); fx("burst", [pl[i].p + Vector3.UP, Game.me.color(i), 26]); fx("say", [[Game.me.nm(i) + " is out!", Game.me.nm(i) + " ist raus!"], Game.me.color(i)])
	var by: int = last.get(i, 0); if by and by != i: kills[by] += 1; hp[by] = minf(100, hp[by] + 25); fx("at", [pl[by].p, "+25", Color("#8fe07a")])
	if gun[i][0] != "fist": num += 1; loot.append([num, gun[i][0], pl[i].p * Vector3(1, 0, 1)])
func target(i: int, r: float, wide: float) -> int:             # friendly aim: who stands in front
	var o: Dictionary = pl[i]; var f := Vector3(sin(o.f), 0, cos(o.f)); var b := 0; var bs := INF
	for e in alive():
		if e == i: continue
		var d: Vector3 = pl[e].p - o.p; d.y = 0; var c := d.normalized().dot(f); if d.length() < r and c > wide: var s := d.length() * (2.2 - c); if s < bs: bs = s; b = e
	return b
func attack(i: int, o: Dictionary) -> void:
	var k: String = gun[i][0]; var w: Array = W[k]; o.cd = w[1] / kn("speed"); gun[i][1] -= 1; var e := target(i, w[3] + 2, .45 if w[4] else .1)
	if e: o.f = atan2(pl[e].p.x - o.p.x, pl[e].p.z - o.p.z)
	var d := Vector3(sin(o.f), 0, cos(o.f)); fx("act", [i, "punch" if w[4] == 0 else "throw"])
	match k:
		"fist", "chicken":
			o.v += d * 5; snd("whoosh", 1.2 if k == "fist" else .8); if k == "chicken": snd("buzz", 2.4)
			for q in alive(): var v: Vector3 = pl[q].p - o.p; v.y = 0; if q != i and v.length() < w[3] * kn("size") and v.normalized().dot(d) > .2: hurt(q, w[0], i, d * w[5] + Vector3.UP * 5); fx("burst", [pl[q].p + Vector3.UP, COL.get(k, Color.WHITE), 8]); snd("hit")
		"balloon": var far: float = clampf(pl[e].p.distance_to(o.p), 2.5, w[3]) if e else 7.0; num += 1; sh.append({"n": num, "p": o.p + Vector3.UP, "k": k, "by": i, "to": o.p + d * far, "a": o.p + Vector3.UP, "t": 0.0, "len": .35 + far * .06}); snd("whoosh")
		_:
			for q in (6 if k == "corn" else 1):
				var v := d.rotated(Vector3.UP, rng.randf_range(-.28, .28) if k == "corn" else rng.randf_range(-.07, .07)); num += 1; sh.append({"n": num, "p": o.p + Vector3.UP * .8 + d * .7, "v": v * w[4] * (rng.randf_range(.8, 1.1) if k == "corn" else 1.0), "k": k, "by": i, "left": w[3]})
			snd({"band": "tick", "corn": "smg", "plunger": "kick"}[k], 1.3); o.v -= d * {"band": .6, "corn": 6.0, "plunger": 4.0}[k]
	if gun[i][1] <= 0: gun[i] = ["fist", 999]; snd("empty"); fx("at", [o.p, ["Empty!", "Leer!"], UI.CREAM])
func tick(dt: float) -> void:
	sr = radius_at(time * (1.15 if kn("speed") > 1 else 1.0)); eye = eye.lerp(eye_to, dt * .035); parcel -= dt
	if time > 8 and time - dt <= 8: fx("say", [["The dust is coming!", "Der Staub kommt!"], Color("#cbb8e8")]); snd("whistle", .6)
	if parcel <= 0 and sr > 4: parcel = 7.0; drop(LOOT[rng.randi() % 7], sr * .6, true)
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i)
		if not o.on:                                                # whirlwind: only pushes
			o.cd = maxf(0, o.cd - dt); o.p += Vector3(p.move.x, 0, p.move.y) * 7.5 * dt; o.p.x = clampf(o.p.x, -20, 20); o.p.z = clampf(o.p.z, -12, 12)
			if p.hit[0] and o.cd <= 0:
				o.cd = 2.6; fx("gust", [i]); snd("whoosh", .6)
				for e in alive(): var d: Vector3 = pl[e].p - o.p; d.y = 0; if d.length() < 3.4: push(e, d.normalized() * 13 + Vector3.UP * 6, .3)
			continue
		walk(i, p, dt, 6.5 if not p.down(0) else 5.0)
		if p.hit[1]: var c: float = o.cd; o.cd = 0.0; if mem(i, "roll", 0.0) <= time and dash(i, 15, c): remember(i, "roll", time + 1.6)
		if p.down(0) and o.cd <= 0 and o.stun <= 0: attack(i, o)
		if Vector2(o.p.x - eye.x, o.p.z - eye.z).length() > sr:
			hp[i] -= (5 + time * .11) * dt; if fmod(time, .5) < dt: fx("burst", [o.p + Vector3.UP, Color("#b0a0c4"), 4])
			if hp[i] <= 0: out(i); continue
		for l in loot.duplicate():
			if o.p.distance_to(l[2]) > 1.15 * maxf(1, kn("size")): continue
			match l[1]:
				"plaster": if hp[i] >= 100: continue
				"lid": if lid[i] >= 40: continue
				_: if gun[i][0] == l[1] and gun[i][1] >= W[l[1]][2] or mem(i, "got", 0.0) > time: continue
			loot.erase(l); snd("reload"); fx("burst", [l[2] + Vector3.UP * .5, COL[l[1]], 10])
			match l[1]:
				"plaster": hp[i] = minf(100, hp[i] + 45); fx("at", [o.p, "+45", Color("#8fe07a")])
				"lid": lid[i] = 40.0; fx("at", [o.p, ["Pot lid!", "Topfdeckel!"], COL.lid])
				_: gun[i] = [l[1], W[l[1]][2]]; remember(i, "got", time + 1.2); fx("at", [o.p, {"band": ["Rubber bands!", "Gummibänder!"], "corn": ["Popcorn!", "Popcorn!"], "plunger": ["Plunger!", "Pömpel!"], "balloon": ["Water balloons!", "Wasserbomben!"], "chicken": ["Rubber chicken!", "Gummihuhn!"]}[l[1]], COL[l[1]]])
	bump()
	for x in sh.duplicate():
		if x.k == "balloon":
			x.t += dt / x.len; x.p = (x.a as Vector3).lerp(x.to, x.t) + Vector3.UP * sin(minf(1, x.t) * PI) * 3.2
			if x.t >= 1:
				sh.erase(x); fx("splash", [x.to]); snd("splash")
				for e in alive(): var d: Vector3 = pl[e].p - x.to; d.y = 0; if d.length() < 2.5: hurt(e, W.balloon[0] * (1 if e != x.by else .4), x.by, d.normalized() * 10 + Vector3.UP * 5)
			continue
		x.p += x.v * dt; x.left -= x.v.length() * dt; var gone: bool = x.left <= 0
		if blocked(x.p, .05): gone = true; fx("burst", [x.p, COL[x.k], 4])
		for e in alive():
			if e == x.by or gone: continue
			var d: Vector3 = pl[e].p + Vector3.UP * .8 - x.p; d.y = 0
			if d.length() < rad() + .25: gone = true; hurt(e, W[x.k][0], x.by, x.v.normalized() * W[x.k][5] + Vector3.UP * (4 if x.k == "plunger" else 0)); fx("burst", [x.p, COL[x.k], 6]); snd("hit" if x.k == "plunger" else "pop", 1.2); if x.k == "plunger": fx("at", [pl[e].p, ["Plop!", "Plopp!"], COL.plunger.lightened(.3)])
		if gone: sh.erase(x)
	put()
	if alive().size() <= 1: over = true
func rank() -> Array: return rank_by(func(i: int) -> float: return snappedf(lost[i], .5) if lost.has(i) else 1000 + snappedf(hp[i], 1))
func chip(id: int) -> String: return "" if not S.has("h") else "✕" if S.h[id] <= 0 else "%d" % ceili(S.h[id])
func steer(id: int, p: Pad, to: Vector3, stop := .6) -> float:
	var d: Vector3 = to - pl[id].p; d.y = 0; p.move = Vector2.ZERO; if d.length() < stop: return d.length()
	for a: float in [0.0, .5, -.5, 1.0, -1.0, 1.6, -1.6]:
		var v := d.normalized().rotated(Vector3.UP, a * (1 if id % 2 else -1)); if not blocked(pl[id].p + v * .9, .55) and not blocked(pl[id].p + v * 1.8, .55): p.move = Vector2(v.x, v.z); break
	if p.move == Vector2.ZERO: p.move = Vector2(d.x, d.z).normalized()
	return d.length()
func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; p.aim = Vector2.ZERO
	if not o.on:
		var g := alive(); if g: var e := near(id, g); var d: Vector3 = pl[e].p - o.p; p.move = Vector2(d.x, d.z).limit_length(1); if d.length() < 2.6 and rng.randf() < .03: p.tap(0)
		return
	p.press(0, false); var c: Vector3 = eye - o.p; c.y = 0
	if c.length() > sr - 1.6:
		steer(id, p, eye); if c.length() > sr + 1 and rng.randf() < .02: p.tap(1)
	else:
		var w: Array = W[gun[id][0]]; var e := near(id); var want: Array = []; var bd := 12.0 if gun[id][0] == "fist" else 5.0
		for l in loot:
			var good: bool = l[1] == "plaster" and hp[id] < 70 or l[1] == "lid" and lid[id] < 10 or l[1] in W and gun[id][0] == "fist"
			var d: float = l[2].distance_to(o.p); if good and d < bd and l[2].distance_to(eye) < sr - .5: bd = d; want = l
		if want: steer(id, p, want[2], .2)
		elif e:
			var q: Vector3 = pl[e].p - o.p; q.y = 0; var keep: float = 1.2 if w[4] == 0 else minf(w[3] * .6, 6.5); var side := Vector3(-q.z, 0, q.x).normalized() * sin(time * .9 + id * 2) * 3
			steer(id, p, pl[e].p - q.normalized() * keep + side)
		if e and (time > 7 or gun[id][0] != "fist"):
			var q: Vector3 = pl[e].p - o.p; q.y = 0; var clear := true
			for k in 5: if blocked(o.p + q * (k + 1) / 6.0, .0): clear = false
			if q.length() < w[3] * .95 and (clear or gun[id][0] == "balloon"): var a := q.normalized().rotated(Vector3.UP, sin(time * 3.1 + id) * .16); p.aim = Vector2(a.x, a.z); p.press(0, fmod(time * .8 + id * .37, 1.0) < .7)
			if q.length() < 3 and rng.randf() < .008: p.tap(1)

# --- picture ---
const FOG := "shader_type spatial; render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never; uniform vec2 c; uniform float r; uniform vec3 a : source_color; varying vec2 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() { vec2 d = w - c; float an = atan(d.y, d.x); float l = length(d) + sin(an * 9.0 + TIME * 1.4) * .22 + sin(an * 23.0 - TIME * 2.2) * .12; float s = sin(w.x * .9 + TIME * 2.0 + sin(w.y * .7 + TIME)) * sin(w.y * 1.1 - TIME * 1.3); float e = smoothstep(r, r + .25, l); ALBEDO = mix(a * 1.5, a + s * .05, smoothstep(r, r + .8, l)); ALPHA = e * (.52 + s * .1); }"
func build() -> void:
	area = Rect2(-21, -13, 42, 26); walls = K.w.map(func(b: Array) -> Rect2: return b[0]); Make.world(self, Color("#6d5f9a"), Color("#e6cfb8"), knob.has("dark")); look = Vector4(0, 0, K.r, 0); aim_cam(0)
	var j := Junk.new(); var tile := [Color("#b9c98e"), Color("#a8bd86"), Color("#d8bd86"), Color("#9db9b4")]
	for x in 11: for z in 7: j.box(Vector3(3.94, .3, 3.94), tile[(x * 3 + z * 5 + x * z) % 4], Vector3(x * 4 - 20, -.15, z * 4 - 12), Vector3.ZERO, .08)
	j.box(Vector3(45, 1, 29), Color("#8a5a3a"), Vector3(0, -.85, 0), Vector3.ZERO, .3)
	for b in K.w:
		var w: Rect2 = b[0]; var c := Vector3(w.get_center().x, 0, w.get_center().y); var col: Color = Junk.COL[b[1] % 7]
		if absf(w.size.x - w.size.y) < .1: j.box(Vector3(w.size.x, 2.0, w.size.y), Color("#d9b27c"), c + Vector3.UP * 1.0, Vector3.ZERO, .16); j.box(Vector3(w.size.x - .5, .1, w.size.y - .5), col, c + Vector3.UP * 1.99, Vector3.ZERO, .04); j.box(Vector3(w.size.x - .5, 1.4, .1), col, c + Vector3(0, 1.0, w.size.y / 2), Vector3.ZERO, .04)
		elif w.size.x > w.size.y * 3.5:
			j.box(Vector3(w.size.x, 1.3, w.size.y), Color("#2f2a33"), c + Vector3.UP * .65, Vector3.ZERO, .15); for k in 5: j.ball(.17, Color("#efe6d2"), c + Vector3([-1.6, -.7, .7, 1.2, 1.7][k], 1.28, [-.3, .3, 0, -.3, .3][k]), Vector3(1, .3, 1))
		else:
			j.box(Vector3(w.size.x, 1.5, w.size.y), col, c + Vector3.UP * .75, Vector3.ZERO, .14); var lx := w.size.x > w.size.y
			for k in 6: j.tube(.28, .28, .25, col, c + Vector3((k % 3 - 1) * 1.1 if lx else (k / 3 - .5) * .62, 1.58, (k / 3 - .5) * .62 if lx else (k % 3 - 1) * 1.1), Vector3.ZERO, 14)
	j.bake(self); decor(Junk.TOYS, Color("#7a5236"), Rect2(-22.5, -14.5, 45, 29), -1.2, 7, 1.5)
	for b in K.w: var w: Rect2 = b[0]; if absf(w.size.x - w.size.y) < .1: var l := Make.label(self, "ABCDEFGHJKLMNPRSTUXZ"[b[1] % 20], Vector3(w.get_center().x, 2.06, w.get_center().y), 150, Color("#f8ebcf"), false); l.rotation.x = -PI / 2; l.outline_size = 0
	make_figs()
	for i in ids:
		figs[i].scale *= 1.18; item[i] = [Node3D.new(), ""]; item[i][0].position = Vector3(.5, .85, .55); figs[i].add_child(item[i][0])
		var b := Node3D.new(); b.position.y = 2.15; figs[i].add_child(b); Make.box(b, Vector3(1.5, .26, .06), UI.DARK, Vector3.ZERO, .03)
		var f := Make.add(b, Make.round_box(Vector3(1.4, .16, .1), .03), Make.mat(Color("#7ed05a"), .5, .5), Vector3(0, 0, .02)); var g := Make.add(b, Make.round_box(Vector3(1.4, .1, .12), .03), Make.mat(Color("#cfe2ec"), .4, .5), Vector3(0, .19, .02)); bars[i] = [b, f, g]
		if figs[i].tag: figs[i].tag.position.y = 2.7
		var d := Node3D.new(); d.visible = false; add_child(d); devil[i] = d; for k in 5: Make.add(d, Make.ring(.16 + k * .13, .3 + k * .19), Make.mat(Color(Game.me.color(i).lightened(.2), .75), .8), Vector3(sin(k * 1.3) * .12, .2 + k * .36, cos(k * 1.3) * .12))
	fog = ShaderMaterial.new(); var s := Shader.new(); s.code = FOG; fog.shader = s; fog.set_shader_parameter("a", Color("#8d7da6") if not knob.has("dark") else Color("#3a3150")); var pm := PlaneMesh.new(); pm.size = Vector2(110, 80); Make.add(self, pm, fog, Vector3(0, .07, 0)); Make.add(self, pm, fog, Vector3(0, 1.1, 0))
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Junk.BIG; mm.instance_count = 64; puffs = MultiMeshInstance3D.new(); puffs.multimesh = mm; puffs.material_override = Make.mat(Color("#a898c0"), .95); puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(puffs)
func aim_cam(dt: float) -> void:
	if S.has("e"): var to := Vector4(S.e[0].x, S.e[0].z, maxf(6.5, S.e[1]), 0); look = look.lerp(to, 1 - exp(-1.5 * dt)) if dt > 0 else to
	var r := look.z; var m := clampf((r - 6.5) / 8, 0, 1); var c := Vector3(look.x, 0, look.y).lerp(Vector3.ZERO, m * .5); camera(c + Vector3(0, 6.5 + r * 1.42, 5.0 + r * 1.0), c + Vector3(0, 0, .3 + r * .07), 42)
func gear(to: Node3D, k: String) -> void:
	var c: Color = COL.get(k, Color.WHITE)
	match k:
		"band": Make.box(to, Vector3(.16, .16, 1.1), Color("#c98d53"), Vector3(0, .1, .1), .05); Make.box(to, Vector3(.16, .45, .2), Color("#c98d53"), Vector3(0, -.12, -.3), .05); Make.add(to, Make.ring(.13, .19), Make.mat(c), Vector3(0, .2, .1), Vector3(1, 1, 3.2))
		"corn":
			Make.box(to, Vector3(.6, .75, .6), Color("#d9402f"), Vector3(0, .1, 0), .08)
			for a in 3: Make.box(to, Vector3(.1, .77, .62), Color("#f4e9cc"), Vector3(-.2 + a * .2, .1, 0), .02)
			for a in 5: Make.add(to, Make.ball(.17), Make.mat(Color("#f7e9b0")), Vector3(cos(a * 1.3) * .17, .53, sin(a * 1.3) * .17))
		"plunger": Make.add(to, Make.tube(.05, .05, 1.0), Make.mat(Color("#d9a566")), Vector3(0, .1, 0), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(to, Make.tube(.13, .34, .3), Make.mat(c), Vector3(0, .1, .6), Vector3.ONE, Vector3(-PI / 2, 0, 0))
		"balloon": Make.add(to, Make.ball(.36), Make.mat(c, .1), Vector3(0, .2, .05), Vector3(1, 1.12, 1)); Make.add(to, Make.tube(.02, .1, .15), Make.mat(c), Vector3(0, .62, .05))
		"chicken": Make.add(to, Make.ball(.28), Make.mat(c), Vector3(0, .1, .1), Vector3(.9, .9, 1.6)); Make.add(to, Make.pill(.11, .7), Make.mat(c), Vector3(0, .32, .6), Vector3.ONE, Vector3(1.1, 0, 0)); Make.add(to, Make.ball(.15), Make.mat(c), Vector3(0, .48, .9)); Make.add(to, Make.ball(.1), Make.mat(Color("#e0402f")), Vector3(0, .64, .88), Vector3(.5, 1, 1.3)); Make.add(to, Make.tube(0, .08, .22), Make.mat(Color("#f08a2a")), Vector3(0, .47, 1.08), Vector3.ONE, Vector3(PI / 2, 0, 0))
		"plaster": Make.box(to, Vector3(1.0, .14, .4), c, Vector3(0, .1, 0), .07); Make.box(to, Vector3(.36, .17, .36), Color("#f4e2cc"), Vector3(0, .1, 0), .04)
		"lid": Make.add(to, Make.tube(.32, .5, .16), Make.mat(c, .25, 0, .5), Vector3(0, .1, 0)); Make.add(to, Make.ball(.11), Make.mat(Color("#2f2a33")), Vector3(0, .24, 0))
func view(dt: float) -> void:
	show_figs(dt); if not S.has("e"): return
	aim_cam(dt); var c: Vector3 = S.e[0]; var r: float = S.e[1]; fog.set_shader_parameter("c", Vector2(c.x, c.z)); fog.set_shader_parameter("r", r)
	for k in 64: var a := k * TAU / 64 + time * .5 + sin(k * 7.0) * .06; var q := r + .75 + sin(k * 3.7 + time * 2) * .35; var z := .3 + .32 * absf(sin(k * 5.1)); puffs.multimesh.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(z, z * .8, z)), c + Vector3(cos(a) * q, .15 + absf(sin(k * 2.3 + time * 3)) * .5, sin(a) * q)))
	sync(ln, S.l, func(l: Array) -> Node3D: var n := Node3D.new(); n.position = l[2]; add_child(n); Make.add(n, Make.tube(.8, .85, .07), Make.mat(COL[l[1]], .5, .25), Vector3(0, .04, 0)); var g := Node3D.new(); g.name = "g"; g.scale = Vector3.ONE * 1.25; n.add_child(g); gear(g, l[1]); return n)
	for l in S.l: var g: Node3D = ln[l[0]].get_node("g"); g.position.y = .65 + sin(time * 3 + l[0]) * .12; g.rotation.y += dt * 1.8
	sync(bn, S.b, func(b: Array) -> Node3D: var n := Node3D.new(); n.position = b[1]; add_child(n); shot(n, b[2]); return n)
	for b in S.b:
		var n: Node3D = bn[b[0]]; var d: Vector3 = b[1] - n.position; if d.length() > .02 and b[2] != "balloon": n.rotation.y = atan2(d.x, d.z)
		n.position = n.position.lerp(b[1], 1 - exp(-32 * dt))
	for i in ids:
		var g: Array = item[i]; if g[1] != S.g[i][0]: g[1] = S.g[i][0]; for x in g[0].get_children(): x.queue_free(); 
		if g[0].get_child_count() == 0 and g[1] != "fist": gear(g[0], g[1])
		var b: Array = bars[i]; b[0].global_rotation = Vector3(-.95, 0, 0); var v := clampf(S.h[i] / 100.0, .01, 1); b[1].scale.x = v; b[1].position.x = -(1 - v) * .7; b[1].material_override = Make.mat(Color("#7ed05a") if v > .5 else UI.GOLD if v > .25 else Color("#ee4b3a"), .5, .5); var s: float = S.a[i] / 40.0; b[2].visible = s > 0; b[2].scale.x = maxf(.01, s); b[2].position.x = -(1 - s) * .7
		var dv: Node3D = devil[i]; dv.visible = i in S.d
		if dv.visible: dv.position = dv.position.lerp(S.p[i][0] * Vector3(1, 0, 1), 1 - exp(-15 * dt)); for k in 5: var q: Node3D = dv.get_child(k); q.rotation = Vector3(sin(time * 7 + k) * .2, 0, cos(time * 7 + k) * .2); q.position.x = sin(time * 6 + k * .9) * .16 * k * .5
func shot(n: Node3D, k: String) -> void:
	match k:
		"band": Make.add(n, Make.ring(.13, .22), Make.mat(COL.band, .4, .5), Vector3.ZERO, Vector3(1, 1, 1.8))
		"corn": Make.add(n, Make.ball(.18), Make.mat(Color("#f7e9b0"), .5, .3))
		"plunger": var g := Node3D.new(); n.add_child(g); gear(g, k)
		_: Make.add(n, Make.ball(.38), Make.mat(COL.balloon, .1, .2))
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	if n == "splash": FX.burst(self, a[0] + Vector3.UP * .3, COL.balloon, 24, 8); ring_(a[0], 2.5, COL.balloon)
	elif n == "gust": ring_(devil[a[0]].position, 3.4, Game.me.color(a[0]).lightened(.3))
func ring_(p: Vector3, r: float, c: Color) -> void:
	if DisplayServer.get_name() == "headless": return
	var q := Make.add(self, Make.ring(.86, 1.0), Make.mat(c, .3, 1.0), p + Vector3.UP * .25, Vector3(.2, .5, .2)); var t := q.create_tween(); t.tween_property(q, "scale", Vector3(r, .5, r), .3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC); t.tween_callback(q.queue_free)
