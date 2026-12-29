extends Module
# You are the bowling ball. Parallel lanes with gutters, bananas and hurdles, then one wide deck where everybody goes for the same pins. Five throws.
const Junk := preload("res://kits/junk.gd")
const LW := 3.1; const LANE := 1.05; const END := -58.0; const PIT := -84.0; const R := .85; const FRAMES := 5
enum {BOOST, BANANA, HURDLE, DUCK}
enum {AIR = 1, GUTTER = 2, DONE = 4, SPIN = 8, WAIT = 16}
var pl := {}
var pts := {}
var got := {}                 # pins of this throw
var pins: Array = []          # {p, v, by, t, rack}: by 0 = stands
var racks: Array = []         # [Vector2, golden]
var took := {}                # ducks that are gone: row * 16 + lane
var paid := {}
var strikes := 0
var pt := 0.0
var figs := {}; var balls := {}; var pn: Array = []; var things := {}; var shown := 0; var sign_l: Label3D; var cz := 6.0; var rackn: Array = []

func lanes() -> int: return K.ids.size()
func wide() -> float: return maxf(lanes() * LW, 9.5) / 2 + .3
func lane_x(k: int) -> float: return (k - (lanes() - 1) / 2.0) * LW
func lane_of(x: float) -> int: return clampi(roundi(x / LW + (lanes() - 1) / 2.0), 0, lanes() - 1)
func rack_list(c: int, gold: int) -> Array:
	var r := []; var n := clampi(ceili(c * .7) + 1, 3, 6); for k in n: r.append([Vector2((k - (n - 1) / 2.0) * (wide() * 2 - 3.6) / (n - 1), -67.5 - (k % 2) * 6.0), k == gold])
	return r
static func pin_at(k: int) -> Vector2:
	var row := 0
	while (row + 1) * (row + 2) / 2 <= k: row += 1
	return Vector2((k - row * (row + 1) / 2 - row / 2.0) * .92, -row * .8)

func setup() -> void:
	phased = true; K = {"ids": ids.duplicate(), "f": 0, "ph": "go", "ob": [], "gold": 0, "at": {}}; for i in ids: pts[i] = 0
	throw_()
func throw_() -> void:
	K.f += 1; K.ph = "go"; pt = 0; limit = time + 16; took.clear(); paid.clear(); pins.clear(); K.ob = []; var z := -9.0; var last := -1
	while z > END + 5:
		var k := rng.randi() % 4; if k == last: k = (k + 1) % 4
		last = k; K.ob.append([snappedf(z, .1), k, snappedf(rng.randf_range(-.55, .55), .01)]); z -= rng.randf_range(6.5, 9.0) - K.f * .5
	racks = rack_list(ids.size(), 0); K.gold = rng.randi() % racks.size(); racks[K.gold][1] = true
	for r in racks.size(): for k in 10: pins.append({"p": racks[r][0] + pin_at(k), "v": Vector2.ZERO, "by": 0, "t": 0.0, "rack": r})
	for k in ids.size(): var i: int = ids[(k + K.f * 3) % ids.size()]; K.at[i] = k; got[i] = 0; pl[i] = {"p": Vector2(lane_x(k), 0), "v": Vector2.ZERO, "y": 0.0, "vy": 0.0, "g": false, "cd": 0.0, "sp": 0.0, "done": false, "slip": 0.0, "stuck": 0.0}
	if is_inside_tree(): touch(); fx("say", [["Last throw!", "Letzter Wurf!"] if K.f == FRAMES else ["Throw %d" % K.f, "Wurf %d" % K.f], UI.GOLD])
	put()
func put() -> void:
	var d := {}; var b := PackedByteArray()
	for i in ids: var o: Dictionary = pl[i]; d[i] = [Vector3(o.p.x, o.y, o.p.y), o.v, int(o.y > .05) * AIR | int(o.g) * GUTTER | int(o.done) * DONE | int(o.sp > 0) * SPIN | int(pt < 1.6) * WAIT]
	for q in pins: b.append(q.by); if q.by: b.append(clampi(int(q.dir.x * 6) + 128, 0, 255)); b.append(clampi(int(q.dir.y * 6) + 128, 0, 255))
	S = {"p": d, "k": b, "s": pts, "t": took.keys(), "g": got}

func tick(dt: float) -> void:
	pt += dt
	if K.ph == "go":
		if pt < 1.6: put(); return
		if pt - dt < 1.6: snd("go", 1.2); snd("wood", .6)
		for i in ids: if not pl[i].done: roll(i, pl[i], pad(i), dt)
		knock(dt); clash()
		if ids.all(func(i: int) -> bool: return pl[i].done) or time >= limit: K.ph = "sum"; pt = 0; limit = time + 2.6; touch(); sum_up()
	else:
		knock(dt)
		if pt > 2.6:
			if K.f >= FRAMES: over = true
			else: throw_()
	put()
func sum_up() -> void:
	var best := 0; for i in ids: best = maxi(best, got[i])
	if best > 0: for i in ids: if got[i] == best: fx("top", [i, best]); break
	for i in ids: if got[i] == 0: fx("at", [Vector3(clampf(pl[i].p.x, -wide(), wide()), 1, maxf(pl[i].p.y, PIT + 3)), ["Clean miss!", "Pudel!"], Color("#ff8a6a")]); snd("aww")

func roll(i: int, o: Dictionary, p: Pad, dt: float) -> void:
	o.cd = maxf(0, o.cd - dt); o.sp = maxf(0, o.sp - dt); o.slip = maxf(0, o.slip - dt); var sp := kn("speed"); var deck: bool = o.p.y < END; var ground: bool = o.y <= 0
	var goal := -(9.0 - p.move.y * 2.2) * sp; if o.g: goal = -6.2 * sp
	if o.sp > 0: goal *= 1.3
	if ground: o.v.y = move_toward(o.v.y, goal, (7.0 if o.v.y < goal else 9.0) * dt)
	if not o.g: o.v.x += (p.move.x * (17.0 if o.slip <= 0 else 3.0) * (1.0 if ground else .45) - o.v.x * 1.7 * kn("fric")) * dt
	if p.hit[1] and o.cd <= 0 and not o.g: o.cd = 2.6; o.sp = .55; snd("whoosh", 1.2); o.v += Vector2(p.move.x * 6.5, 0) if absf(p.move.x) > .3 else Vector2(0, -4.5)
	if p.hit[0] and ground:
		o.vy = 7.6; o.y = .01; fx("act", [i, "jump"]); snd("jump")
		if o.g: o.g = false; var side := signf(o.p.x - lane_x(lane_of(o.p.x))); var way := signf(p.move.x) if absf(p.move.x) > .3 else -side; o.v.x = way * 3.6
	if o.y > 0 or o.vy > 0:
		o.vy -= 21 * kn("grav") * dt; o.y += o.vy * dt
		if o.y <= 0: o.y = 0.0; o.vy = 0.0; snd("wood", .7); fx("puff", [Vector3(o.p.x, .1, o.p.y)])
	var z0: float = o.p.y; o.p += o.v * dt; var w := wide() - R
	if absf(o.p.x) > w:
		o.p.x = clampf(o.p.x, -w, w)
		if absf(o.v.x) > 2: snd("wood"); fx("act", [i, "hurt"])
		o.v.x *= -.6
	if not deck:
		var k := lane_of(o.p.x); var off: float = o.p.x - lane_x(k)
		if o.y <= 0 and not o.g and absf(off) > LANE: o.g = true; fx("gutter", [i, Vector3(o.p.x, .5, o.p.y)])
		if o.g: o.v.x = 0; o.p.x = lerpf(o.p.x, lane_x(k) + signf(off) * LW / 2, minf(1, dt * 14))
		for r in K.ob.size():
			var ob: Array = K.ob[r]; if not (z0 > ob[0] and o.p.y <= ob[0]) or o.g: continue
			match int(ob[1]):
				BOOST: if o.y < .3: o.v.y -= 5.5; o.sp = maxf(o.sp, .4); snd("boost", 1.4)
				BANANA: if o.y < .35 and absf(off - ob[2]) < .85: o.slip = .7; o.v.x += (3.7 if off >= ob[2] else -3.7); snd("slip"); fx("act", [i, "hurt"]); fx("at", [Vector3(o.p.x, 1.4, o.p.y), ["Whoops!", "Huch!"], Color("#ffe07a")])
				HURDLE: if o.y < .55: o.v.y *= .22; snd("clang", 1.2); fx("bonk", [Vector3(o.p.x, .6, ob[0])]); fx("act", [i, "hurt"])
				DUCK: var id: int = r * 16 + k; if not took.has(id) and absf(off - ob[2] * 1.5) < .95: took[id] = 1; pts[i] += 2; snd("quack"); fx("at", [Vector3(o.p.x, 1.4, o.p.y), "+2", UI.GOLD])
	elif o.g: o.g = false; o.v.y = -7
	if absf(o.v.y) < 1.0: o.stuck += dt
	if o.p.y < PIT or o.stuck > 3: o.done = true; o.v = Vector2.ZERO; fx("pit", [i, Vector3(o.p.x, .5, PIT)])
	if o.p.y < END and o.y < 1.0:
		for q in pins:
			if q.by: continue
			var d: Vector2 = q.p - o.p; if d.length() < R + .3: tip(q, i, d.normalized() * o.v.length() * .55 + o.v * .55); o.v *= .955
func tip(q: Dictionary, i: int, v: Vector2) -> void:
	var g := 2 if racks[q.rack][1] else 1; q.by = i; q.v = v; q.dir = v; q.t = .75; pts[i] += g; got[i] += g; fx("tick", [q.rack])
	var own := {}; var down := 0
	for x in pins: if x.rack == q.rack and x.by: down += 1; own[x.by] = own.get(x.by, 0) + 1
	if down == 10 and not paid.has(q.rack):
		paid[q.rack] = 1; for e in own: if own[e] >= 8: strikes += 1; var b := 10 if own[e] == 10 else 5; pts[e] += b; got[e] += b; fx("strike", [e, b, Vector3(q.p.x, 1.5, q.p.y)])
func knock(dt: float) -> void:                  # falling pins take others along
	for q in pins:
		if q.t <= 0: continue
		q.t -= dt; q.p += q.v * dt; q.v *= exp(-2.0 * dt); if absf(q.p.x) > wide() - .3: q.v.x *= -1
		if q.v.length() < 1.7: continue
		for x in pins: if x.by == 0 and x.p.distance_to(q.p) < .56: var d: Vector2 = (x.p - q.p).normalized(); tip(x, q.by, d * q.v.length() * .58 + q.v * .12); q.v *= .62
func clash() -> void:
	for a in ids.size(): for b in range(a + 1, ids.size()):
		var u: Dictionary = pl[ids[a]]; var v: Dictionary = pl[ids[b]]; if u.done or v.done or absf(u.y - v.y) > 1.2: continue
		var d: Vector2 = v.p - u.p; var l := d.length(); if l > R * 2 or l < .01: continue
		d /= l; u.p -= d * (R * 2 - l) / 2; v.p += d * (R * 2 - l) / 2; var s: float = (u.v - v.v).dot(d)
		if s > 0: var ku := 1.35 if u.sp > 0 else .95; var kv := 1.35 if v.sp > 0 else .95; u.v -= d * s * kv; v.v += d * s * ku; if s > 2.5: snd("wood", 1.5); fx("bonk", [Vector3((u.p.x + v.p.x) / 2, 1, (u.p.y + v.p.y) / 2)]); u.g = false; v.g = false
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return str(S.get("s", {}).get(id, 0))

func bot(i: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[i]; p.move = Vector2.ZERO
	if K.ph != "go" or pt < 1.6 or o.done: return
	if int(pt * 60 + i) % 4 == 0:
		var want := lane_x(lane_of(o.p.x)); o.dy = sin(i * 3.0 + time) * .6
		if o.p.y > END:
			for ob in K.ob:
				var d: float = o.p.y - ob[0]; if d < 0 or d > 6.5: continue
				if ob[1] == BANANA: want -= signf(ob[2]) * .5
				if ob[1] == DUCK: want += clampf(ob[2] * 1.4, -.7, .7)
				if ob[1] == HURDLE and d < 2.6 + rng.randf() * .8 and o.y <= 0 and rng.randf() < .4: p.tap(0)
				break
			if o.g and rng.randf() < .05: p.tap(0)
		else:
			var bs := -INF
			for r in racks.size():
				var n := pins.filter(func(q: Dictionary) -> bool: return q.rack == r and q.by == 0).size(); if racks[r][0].y - 2.5 > o.p.y: continue
				var s: float = n * (1.6 if racks[r][1] else 1.0) - absf(racks[r][0].x - o.p.x) * 1.7 + sin(r * 5.0 + i * 3 + K.f) * 3; if n and s > bs: bs = s; want = racks[r][0].x
			if rng.randf() < .012: p.tap(1)
		o.want = want + rng.randfn(0, .22)
	var e: float = o.get("want", o.p.x) - o.p.x - o.v.x * .42; p.move = Vector2(clampf(e * 1.6, -1, 1) if absf(e) > .08 else 0.0, -.5 + o.get("dy", 0.0))
	for x in ids: if x != i and not pl[x].done and pl[x].p.distance_to(o.p) < 2.4 and rng.randf() < .012: p.tap(1)

# ---------------------------------------------------------------- picture
const WOOD := "shader_type spatial; uniform float lw; uniform float off; uniform float w2; varying vec2 w; float h(vec2 p) { return fract(sin(dot(p, vec2(12.7, 78.2))) * 43758.5); } void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() { float x = w.x + off; float s = floor(x * 3.2); float c = floor((w.y + h(vec2(s, 1.0)) * 9.0) / 5.0); vec3 k = mix(vec3(.90, .66, .37), vec3(.80, .54, .28), h(vec2(s, c))); if (fract(x * 3.2) < .06) k *= .8; float g = .16; float l = abs(fract(x / lw) - .5) * lw;
 if (w.y > -58.0) { if (l > 1.18) { float d = (l - 1.18) / .37; k = mix(vec3(.24, .17, .20), vec3(.11, .08, .11), d); g = .5; } else if (l > 1.06) k = vec3(.45, .20, .14); if (w.y < 2.0 && w.y > 1.7) k = vec3(.75, .2, .15); float a = mod(w.y, 9.0) - 4.5 + l * 1.6; if (l < .5 && abs(a) < .22) k = mix(k, vec3(.5, .25, .14), .6); }
 else { if (w.y > -58.4) k = vec3(.75, .2, .15); if (w.y < -64.0) k = mix(k, vec3(.96, .82, .56), .35); }
 ALBEDO = pow(k, vec3(1.5)); ROUGHNESS = g; SPECULAR = .5; }"
func build() -> void:
	var dark := knob.has("dark"); var w := wide(); Make.world(self, Color("#4b3f7d"), Color("#e59a6a"), dark, Color("#fff1d6"), Vector3(-55, -30, 0)); var g := PlaneMesh.new(); g.size = Vector2(w * 2, 96); var m := ShaderMaterial.new(); m.shader = Brawl.shader("bowl_wood", WOOD); m.set_shader_parameter("lw", LW); m.set_shader_parameter("off", 0.0 if lanes() % 2 else LW / 2); m.set_shader_parameter("off", (.5 if lanes() % 2 else 0.0) * LW); Make.add(self, g, m, Vector3(0, 0, PIT + 48))
	var j := Junk.new(); j.box(Vector3(w * 2 + 1.4, 1.2, 97), Color("#6b3f28"), Vector3(0, -.75, PIT + 48), Vector3.ZERO, .1)
	for s: float in [-1.0, 1.0]:
		j.box(Vector3(.6, 1.0, 97), Color("#b5443a"), Vector3(s * (w + .3), .25, PIT + 48), Vector3.ZERO, .2)
		for k in 15: j.thing(["can", "books", "ball", "mug", "bulb", "spool", "jar", "die", "pot", "tape"][(k * 3 + int(s > 0) * 4) % 10], Vector3(s * (w + 3.4 + k % 2 * 1.4), -1.3, 4 - k * 6.4), k * 1.3, 1.35, k + int(s))
		j.box(Vector3(9, 1, 100), Color("#51456f"), Vector3(s * (w + 5.2), -1.85, PIT + 48), Vector3.ZERO, .1)
	j.box(Vector3(w * 2 + 1.6, 5, 1), Color("#2f8f88"), Vector3(0, 5.2, PIT - 3), Vector3.ZERO, .3); j.box(Vector3(w * 2 + 2.4, .7, 1.4), Color("#f2b134"), Vector3(0, 2.7, PIT - 3), Vector3.ZERO, .2); j.box(Vector3(w * 2 + 2, 8, .6), Color("#1d1626"), Vector3(0, -1, PIT - 4), Vector3.ZERO, .1)
	for k in 9: j.ball(.3, Color("#ffe9a8"), Vector3((k - 4) * w / 4.2, 7.4, PIT - 2.4))
	for x: float in [-w * .7, w * .7]: j.tube(.25, .8, 2.4, Junk.WHITE, Vector3(x, 4.9, PIT - 2.2), Vector3(0, 0, .2 * signf(x))); j.ball(.45, Junk.WHITE, Vector3(x - .25 * signf(x), 6.4, PIT - 2.2)); j.tube(.36, .42, .25, Color("#d9503a"), Vector3(x - .13 * signf(x), 5.7, PIT - 2.2), Vector3(0, 0, .2 * signf(x)))
	j.bake(self); sign_l = Make.label(self, "", Vector3(0, 5.2, PIT - 2.3), 190, UI.CREAM, false)
	var pj := Junk.new(); pj.tube(.17, .3, .62, Junk.WHITE, Vector3(0, .31, 0), Vector3.ZERO, 14); pj.ball(.3, Junk.WHITE, Vector3(0, .5, 0), Vector3(1, 1.1, 1)); pj.tube(.13, .22, .4, Junk.WHITE, Vector3(0, .9, 0), Vector3.ZERO, 12); pj.ball(.3, Junk.WHITE, Vector3(0, 1.2, 0), Vector3(.68, .74, .68)); pj.tube(.185, .2, .1, Color("#d9503a"), Vector3(0, .84, 0), Vector3.ZERO, 12); for s: float in [-.08, .08]: pj.ball(.045, Junk.DARK, Vector3(s, 1.24, .18))
	var proto := pj.bake(self, .25); proto.visible = false; var gold := Make.mat(Color("#f2b134"), .2, .25)
	for r in rack_list(lanes(), -1): for k in 10: var x := MeshInstance3D.new(); x.mesh = proto.mesh; x.material_override = proto.material_override; add_child(x); pn.append({"n": x, "v": Vector3.ZERO, "w": Vector3.ZERO, "d": false}); x.set_meta("m", proto.material_override); x.set_meta("g", gold)
	for i in ids:
		var c := Game.me.color(i); var b := Junk.new(); b.part(Make.ball(R), c); b.part(Make.ring(R * .93, R * 1.035), c.lightened(.45), Vector3.ZERO, Vector3(1, 1.4, 1), Vector3(0, 0, PI / 2)); for e: float in [-.28, .28]: b.ball(.2, Junk.WHITE, Vector3(e, .32, R * .78), Vector3(1, 1, .5)); b.ball(.1, Junk.DARK, Vector3(e, .32, R * .88), Vector3(1, 1, .6))
		b.ball(.17, Junk.DARK, Vector3(0, -.14, R * .92), Vector3(1.3, 1, .5)); var n := b.bake(self, .12); balls[i] = n; var f := Fig.of(i); f.scale = Vector3.ONE * 1.05; f.set_dark(dark); add_child(f); figs[i] = f
	camera(Vector3(0, 13, 18), Vector3(0, 0, -8), 44)
func dress() -> void:                            # a new throw: obstacles and pins
	shown = K.f; for x in things: things[x].queue_free()
	things.clear(); sign_l.pixel_size = .01 * clampf(wide() / 8.5, .5, 1); sign_l.text = L.t("THROW ", "WURF ") + "%d/%d" % [K.f, FRAMES]; var rl := rack_list(lanes(), K.gold)
	for k in pn.size(): var r: Array = rl[k / 10]; var p: Vector2 = r[0] + pin_at(k % 10); var n: Node3D = pn[k].n; pn[k].d = false; n.visible = true; n.rotation = Vector3.ZERO; n.scale = Vector3.ONE * 1.25; n.material_override = n.get_meta("g" if r[1] else "m"); n.position = Vector3(p.x, 7, p.y); n.create_tween().tween_property(n, "position:y", 0.0, .5 + k % 10 * .03).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var j := Junk.new()
	for r in K.ob.size(): for k in lanes():
		var ob: Array = K.ob[r]; var q := Vector3(lane_x(k), 0, ob[0])
		match int(ob[1]):
			BOOST: for a in 3: for s: float in [-1.0, 1.0]: j.box(Vector3(.95, .06, .24), Color("#36c1b0"), q + Vector3(s * .36, .04, .6 - a * .55), Vector3(0, s * -.62, 0), .03)
			BANANA: q.x += ob[2]; for a in 4: j.box(Vector3(.28, .12, .75), Color("#f7d02c"), q + Vector3(sin(a * PI / 2 + .4) * .34, .1, cos(a * PI / 2 + .4) * .34), Vector3(.15, a * PI / 2 + .4, 0), .05)
			HURDLE:
				j.box(Vector3(2.1, .22, .22), Color("#f8ebcf"), q + Vector3.UP * .5, Vector3.ZERO, .08); for a in 4: j.box(Vector3(.26, .24, .24), Color("#d9503a"), q + Vector3(-.78 + a * .52, .5, 0), Vector3.ZERO, .05)
				for s: float in [-.9, .9]: j.box(Vector3(.16, .55, .4), Color("#3a2a24"), q + Vector3(s, .27, 0), Vector3.ZERO, .05)
			DUCK: var u := Node3D.new(); add_child(u); u.position = q + Vector3(ob[2] * 1.5, 0, 0); things[r * 16 + k] = u; Make.add(u, Make.ball(.36), Make.mat(Color("#ffd02a")), Vector3(0, .32, 0), Vector3(1, .8, 1.25)); Make.add(u, Make.ball(.23), Make.mat(Color("#ffd02a")), Vector3(0, .74, .2)); Make.add(u, Make.ball(.1), Make.mat(Color("#ff7a1f")), Vector3(0, .72, .43), Vector3(1.2, .5, 1))
	var b := j.bake(self); if b: things["b"] = b
func view(dt: float) -> void:
	if not S.has("p"): return
	if shown != int(K.f): dress()
	var k := 1 - exp(-22 * dt); var now := Time.get_ticks_msec() / 1000.0; var lo := INF; var hi := -INF
	for i in S.p:
		var a: Array = S.p[i]; var fl: int = a[2]; var p: Vector3 = a[0]; var b: Node3D = balls[i]; var f: Fig = figs[i]; var fell := bool(fl & DONE); p.y += R - (.28 if fl & GUTTER else 0.0); if fell: p.y = -2.6
		var old := b.position; b.position = b.position.lerp(p, k) if old.distance_to(p) < 8 else p; var mv := b.position - old; if mv.length() < 2: b.rotate(Vector3.RIGHT, mv.z / R); b.rotate(Vector3.BACK, -mv.x / R)
		if fl & WAIT: b.rotation = Vector3(sin(now * 3 + i) * .15, 0, 0)
		if fl & SPIN: b.rotate(Vector3.UP, dt * 22)
		f.visible = not fell; f.position = b.position + Vector3(0, R - .04, 0); f.rotation.y = lerp_angle(f.rotation.y, PI - clampf(a[1].x * .12, -.8, .8) if not fl & WAIT else 0.0, k * .4); f.rotation.z = -a[1].x * .05; f.vel = Vector3(a[1].x, 0, a[1].y); f.air = bool(fl & AIR)
		if Game.me.flow.phase == "play": f.mood = "scared" if fl & GUTTER else "cheer" if fl & SPIN else ""
		if not fell: lo = minf(lo, p.z); hi = maxf(hi, p.z)
	if lo == INF: lo = -72; hi = -72
	var goal := clampf(lerpf(lo, hi, .35), -73, 0); cz = lerpf(cz, goal, 1 - exp(-3.2 * dt)) if absf(cz - goal) < 45 else goal; var w := wide(); var far := maxf(11.5, w * 1.25)
	camera(Vector3(0, far * .92, cz + far + 1.5), Vector3(0, 0, cz - 5.5), 46)
	var by: PackedByteArray = S.k; var c := 0
	for q in pn:
		if c >= by.size(): break
		var o: int = by[c]; c += 1; var n: Node3D = q.n
		if o:
			var v := Vector2(by[c] - 128, by[c + 1] - 128) / 6.0; c += 2
			if not q.d: q.d = true; q.v = Vector3(v.x, 3.5 + v.length() * .28, v.y); q.w = Vector3(v.y, randf_range(-4, 4), -v.x) * 1.1
			if n.visible: q.v.y -= 22 * dt; n.position += q.v * dt; n.rotation += q.w * dt; if n.position.y < .2 and q.v.y < 0 and n.position.z > PIT: q.v = Vector3(q.v.x * .55, -q.v.y * .35, q.v.z * .55); q.w *= .5; n.position.y = .2
			if K.ph == "sum" or n.position.y < -5: n.scale = n.scale.move_toward(Vector3.ONE * .01, dt * 2.5); n.visible = n.scale.x > .05
	for x: int in S.t: if things.has(x) and things[x].visible: things[x].visible = false; FX.burst(self, things[x].position + Vector3.UP * .5, Color("#ffd02a"), 10)
func on_fx(e: String, a: Array) -> void:
	match e:
		"act": figs[a[0]].act(a[1])
		"puff": FX.burst(self, a[0], Color("#e8c98f"), 5, 3)
		"tick": Sfx.play("wood", randf_range(1.3, 1.9), -4); _shake = maxf(_shake, .16)
		"bonk": FX.burst(self, a[0], Color("#ffe07a"), 8, 6); Sfx.play("hit", 1.2); _shake = maxf(_shake, .22)
		"gutter": FX.word(self, a[1], ["Gutter!", "Rinne!"], Color("#c9a9ff")); Sfx.play("toot", .8)
		"pit": FX.burst(self, a[1], Game.me.color(a[0]), 12, 7); Sfx.play("fall")
		"strike": FX.word(self, a[2], "STRIKE! +%d" % a[1], UI.GOLD); FX.burst(self, a[2], UI.GOLD, 34, 12); Sfx.play("cheer"); Game.me.hud.pop([Game.me.nm(a[0]) + ": STRIKE!"], Game.me.color(a[0]).lightened(.2)); _shake = maxf(_shake, .6)
		"top": Game.me.hud.pop(["%s takes %d points!" % [Game.me.nm(a[0]), a[1]], "%s holt %d Punkte!" % [Game.me.nm(a[0]), a[1]]], Game.me.color(a[0]).lightened(.2)); Sfx.play("yay1")
