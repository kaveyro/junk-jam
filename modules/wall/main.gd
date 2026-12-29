extends Module
# Cardboard walls with cut-out shapes rush at a row of players: stand at a hole of your own and take its pose. x along the stage, the wall comes from -z.
enum {STAND, TALL, DUCK, STAR}
enum {ON = 1, HIT = 2, OUT = 4, STUN = 8, PASS = 16}
const HALF := 10.6; const FAR := -46.0; const FIT := .62
const WIDE := [.62, .5, .85, 1.0]        # room a pose needs
var pl := {}
var life := {}
var z := FAR
var off := 0.0
var gone: Array = []
var score := {}
var pt := 0.0
var figs := {}
var log_: Array = []
# picture
const CODE := "shader_type spatial; render_mode cull_disabled; uniform vec2 h[8]; uniform int n = 0; uniform float off = 0.0; uniform float layer = 0.0; uniform vec3 base : source_color; uniform float dim = 1.0; varying vec2 w;
float cap(vec2 p, vec2 a, vec2 b, float r) { vec2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)) - r; }
float shape(vec2 p, int k) { p.x = abs(p.x);
 if (k == 0) return min(cap(p, vec2(0.0, .5), vec2(0.0, 1.75), .82), cap(p, vec2(.7, 1.0), vec2(1.0, 1.0), .34));
 if (k == 1) return min(cap(p, vec2(0.0, .4), vec2(0.0, 2.9), .66), cap(p, vec2(.35, 2.4), vec2(.5, 3.55), .34));
 if (k == 2) return cap(p, vec2(0.0, .42), vec2(1.0, .42), .82);
 return min(min(cap(p, vec2(0.0, 1.1), vec2(0.0, 2.1), .8), cap(p, vec2(.3, 1.7), vec2(1.65, 2.75), .36)), cap(p, vec2(.3, .9), vec2(1.15, .1), .42)); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.7, 78.2))) * 43758.5); }
void vertex() { w = VERTEX.xy; }
void fragment() { float d = 9.0; int kind = 0; for (int i = 0; i < n; i++) { float e = shape(w - vec2(h[i].x + off, 0.0), int(h[i].y + .5)); if (e < d) { d = e; kind = int(h[i].y + .5); } }
 if (d < 0.0) discard;
 vec3 c = base * (.94 + .06 * sin(w.x * 14.0)) * (.96 + .04 * hash(floor(w * 9.0))); if (abs(w.y - 4.35) < .28) c = mix(c, vec3(.93, .86, .66), .55); if (abs(abs(w.x) - 6.2) < .05) c *= .7;
 vec3 q = kind == 0 ? vec3(.10, .62, .56) : kind == 1 ? vec3(.16, .42, .92) : kind == 2 ? vec3(.98, .74, .10) : vec3(.95, .20, .36); c = mix(c, vec3(1.0, .95, .85), smoothstep(.40, .37, d)); c = mix(c, q, smoothstep(.29, .26, d)); if (layer > .5) c = base * .5;
 ALBEDO = c * dim; ROUGHNESS = .95; EMISSION = layer > .5 ? vec3(0.0) : q * smoothstep(.29, .26, d) * .25; }"
var wall: Node3D
var mats: Array = []
var stuck := {}
var word: Label3D
var passed := false

func setup() -> void:
	phased = true; for k in ids.size(): var i: int = ids[k]; pl[i] = {"x": (k - (ids.size() - 1) / 2.0) * 2.4, "v": 0.0, "st": ON, "pose": STAND, "stun": 0.0, "cd": 0.0, "f": 1.0}; life[i] = 5 if ids.size() == 2 else 4 if ids.size() == 3 else 3; score[i] = 0.0
	K = {"n": 0, "holes": [], "t": 5.0, "amp": 0.0, "ph": "come"}; next_wall()
func alive() -> Array: return ids.filter(func(i: int) -> bool: return life[i] > 0)
func next_wall() -> void:
	K.n += 1; var a := alive(); var h: int = a.size() - (0 if K.n <= 2 else 1 if K.n <= 6 or a.size() < 5 else 2); h = clampi(h, 1, 7); if a.size() == 2 and K.n % 2 == 0: h = 2
	var hs := []; var w := HALF * 2 / h; var last := -1
	for k in h:
		var pose := rng.randi() % 4; if pose == last or K.n == 1 and pose == STAND: pose = (pose + 1 + rng.randi() % 3) % 4
		last = pose; var room := maxf(0, w / 2 - 1.75); hs.append([-HALF + w * (k + .5) + rng.randf_range(-room, room), pose])
	K.holes = hs; K.t = maxf(2.1, 5.2 - .36 * (K.n - 1)) / sqrt(kn("speed")); K.amp = 0.0 if K.n < 5 or h > 5 else minf(1.6, .5 + .15 * K.n) if rng.randf() < .65 else 0.0; z = FAR; off = 0; pt = 0; K.ph = "come"; limit = time + K.t
	for i in a: pl[i].st = ON; pl[i].stun = minf(pl[i].stun, .3)
	put(); if is_inside_tree(): touch(); snd("whoosh", .6)

func tick(dt: float) -> void:
	pt += dt; var a := alive()
	for i in a:
		var o: Dictionary = pl[i]; var p := pad(i); o.stun = maxf(0, o.stun - dt); o.cd = maxf(0, o.cd - dt); if o.st & HIT: continue
		var free: bool = o.stun <= 0; var pose := STAND; if p.down(0): pose = STAR
		elif p.move.y < -.55: pose = TALL
		elif p.move.y > .55: pose = DUCK
		if free: if pose != o.pose: snd("pop", 1.0 + pose * .15)
		if free: o.pose = pose
		var want: float = p.move.x * 9.0 * sqrt(kn("speed")) * (.5 if o.pose != STAND else 1.0) if free and absf(p.move.x) > .2 else 0.0; o.v = move_toward(o.v, want, (70 * lerpf(kn("fric"), 1, .15) if free else 16.0) * dt); if absf(want) > .5: o.f = signf(want)
		o.x += o.v * dt; if absf(o.x) > HALF: o.x = signf(o.x) * HALF; o.v = 0.0
		if p.hit[1] and free and o.cd <= 0:
			o.cd = 1.1; var b := 0; var bd := 2.6; fx("act", [i, "punch"])
			for e in a: if e != i and not pl[e].st & HIT: var d: float = absf(pl[e].x - o.x) + (.8 if signf(pl[e].x - o.x) != o.f else 0.0); if d < bd: bd = d; b = e
			if b: pl[b].v = (signf(pl[b].x - o.x) if pl[b].x != o.x else o.f) * 11.0; pl[b].stun = .4; snd("hit"); fx("act", [b, "hurt"]); fx("burst", [Vector3(pl[b].x, 1.2, 0), Color.WHITE, 6])
			else: snd("whoosh", 1.3)
	for x in a.size(): for y in range(x + 1, a.size()):
		var u: Dictionary = pl[a[x]]; var w: Dictionary = pl[a[y]]; if u.st & HIT or w.st & HIT: continue
		var d: float = w.x - u.x; var need: float = (WIDE[u.pose] + WIDE[w.pose]) * .85; if absf(d) < need: var q := (need - absf(d)) / 2 * (1.0 if d >= 0 else -1.0) * minf(1, dt * 14); u.x -= q; w.x += q
	if K.ph == "come":
		var u := clampf(pt / K.t, 0, 1); z = FAR * (1 - u); off = K.amp * sin(pt * 2.6); if u >= 1: arrive(a)
	else:
		z += 24 * dt
		if time >= limit:
			if alive().size() <= 1 or K.n >= 16: over = true
			else: next_wall()
	put()

func arrive(a: Array) -> void:
	var fits := {}; var lost := []
	for k in K.holes.size():
		var h: Array = K.holes[k]; var b := 0; var bd := FIT * lerpf(1, 1 / kn("size"), .5)
		for i in a: if pl[i].pose == h[1] and absf(pl[i].x - h[0] - off) < bd: bd = absf(pl[i].x - h[0] - off); b = i
		if b: fits[b] = bd
	for i in a:
		if fits.has(i): pl[i].st = ON | PASS; score[i] += 10 - fits[i]; fx("pass", [i, pl[i].x, fits[i] < .16])
		else: pl[i].st = ON | HIT; life[i] -= 1; lost.append(i); fx("splat", [i, pl[i].x])
	log_.append([K.n, K.holes.size(), a.size(), lost.size()]); var dead := lost.filter(func(i: int) -> bool: return life[i] <= 0)
	if dead.size() == a.size() and dead.size() > 1:                     # all at once: whoever was better so far gets another go
		dead.sort_custom(func(x: int, y: int) -> bool: return score[x] > score[y]); var top: Array = dead.filter(func(i: int) -> bool: return score[i] > score[dead[0]] - .01); if top.size() < dead.size() or K.n < 12: for i in top.slice(0, 2): life[i] = 1; dead.erase(i)
	if dead: gone.append(dead)
	for i in dead: pl[i].st |= OUT
	snd("splat" if lost else "yay"); if lost: fx("shake", [.5])
	K.ph = "gone"; limit = time + 1.5; touch()

func put() -> void:
	S = {"p": {}, "z": z, "o": off, "l": life}
	for i in ids: var o: Dictionary = pl[i]; S.p[i] = [o.x, o.v, o.pose, (o.st | (STUN if o.stun > 0 else 0)) if life[i] > 0 or o.st & HIT and K.ph == "gone" else OUT]
func rank() -> Array:
	var g := []; var a := alive(); a.sort_custom(func(x: int, y: int) -> bool: return life[x] > life[y] or life[x] == life[y] and score[x] > score[y])
	for i in a: g.append([i])
	var b := gone.duplicate(); b.reverse(); return g + b
func chip(id: int) -> String: return ("♥".repeat(S.l[id]) if S.l[id] > 0 else "✕") if S.has("l") else ""

var mind := {}
func bot(id: int, p: Pad, dt: float) -> void:
	p.press(0, false); p.move = Vector2.ZERO; if life[id] <= 0: return
	if not mind.has(id) or mind[id].n != K.n: mind[id] = {"n": K.n, "w": rng.randf_range(.2, .8), "h": -1, "re": rng.randf_range(.45, 1.2), "bad": rng.randf() < .05 + .012 * K.n, "e": rng.randf_range(-.3, .3), "late": rng.randf() < .06 + .01 * K.n}
	var m: Dictionary = mind[id]; m.w -= dt; if m.w > 0 or K.ph != "come": return
	var o: Dictionary = pl[id]
	if m.h < 0 or rng.randf() < dt * 1.2:
		var bd := INF
		for k in K.holes.size():
			var hx: float = K.holes[k][0]; var l := absf(hx - o.x); for e in alive(): if e != id and absf(pl[e].x - hx) < minf(l, 1.2): l += 5
			if l < bd: bd = l; m.h = k
	var h: Array = K.holes[m.h]; var d: float = h[0] + off + m.e - o.x; var rest: float = K.t - pt
	p.move.x = clampf(d * .8, -1, 1) if absf(d) > .16 else 0.0
	if rest < m.re * (.35 if m.late else 1.0) and absf(d) < 1.6:
		var pose: int = (h[1] + 1) % 4 if m.bad else h[1]
		if pose == STAR: p.press(0)
		elif pose == TALL: p.move.y = -1
		elif pose == DUCK: p.move.y = 1
		if absf(p.move.x) < .5: p.move.x *= 1.6
	for e in alive(): if e != id and absf(pl[e].x - o.x) < 1.6 and rest < 1.6 and rng.randf() < .02: p.tap(1)

# ---------------------------------------------------------------- picture
func build() -> void:
	var dark: bool = knob.has("dark"); Make.world(self, Color("#7a2f3a"), Color("#f0b878"), dark, Color("#fff1d6"), Vector3(-50, -24, 0), -18.0); camera(Vector3(0, 5.9, 17.2), Vector3(0, 2.5, -3), 42)
	const Jk := preload("res://kits/junk.gd"); var j := Jk.new(); var W := Color("#b9764a")
	for k in 30: j.box(Vector3(25, .5, 1.62), W.darkened(.06 * (k % 3)), Vector3(0, -.27, 2.2 - k * 1.7), Vector3.ZERO, .06)
	j.box(Vector3(26, 2.2, .5), Color("#8a3040"), Vector3(0, -1.2, 3.3), Vector3.ZERO, .15); for k in 17: j.ball(.2, Color("#ffe08a"), Vector3(-12 + k * 1.5, -.5, 3.6))
	for s: float in [-1.0, 1.0]: for k in 12: j.box(Vector3(.3, .7, 2.6), Color("#e8ac34") if k % 2 else Color("#d9503a"), Vector3(s * 12.6, .1, 1 - k * 4.0), Vector3.ZERO, .12)
	for s: float in [-1.0, 1.0]:
		for k in 6: j.part(Make.pill(.85, 15), Color("#a8303e").darkened(.1 * (k % 2)), Vector3(s * (13.6 + k * 1.25), 4.5, -4.5 - k % 2 * .5))                       # curtains
		for k in 5: j.thing(["books", "ball", "mug", "die", "pot"][k], Vector3(s * (16.5 + k % 2 * 2.5), -3.4, 5.5 - k * 6.5), k + s, 1.6, k)
	j.box(Vector3(44, 2.6, 1.0), Color("#8a2433"), Vector3(0, 11.6, -4.0), Vector3.ZERO, .4); for k in 15: j.ball(.45, Color("#f2b134"), Vector3(-14 + k * 2, 10.2, -3.6))
	j.bake(self)
	for k in 10: var f := Fig.make(0, k * 5 + 3, Jk.COL[k % 7]); f.position = Vector3(-10.8 + k * 2.4, -1.55, 6.6 + k % 2 * .5); f.rotation.y = PI; f.mood = "dance" if k % 3 == 0 else "cheer"; add_child(f)          # the first row
	wall = Node3D.new(); add_child(wall)
	for k in 5:
		var q := QuadMesh.new(); q.size = Vector2(24.4, 5.4); q.center_offset = Vector3(0, 2.7, 0); var m := ShaderMaterial.new(); m.shader = Brawl.shader("wall_holes", CODE); m.set_shader_parameter("layer", 0.0 if k == 0 else 1.0); m.set_shader_parameter("base", Color("#c99a62")); m.set_shader_parameter("dim", .75 if dark else .86); Make.add(wall, q, m, Vector3(0, 0, -.12 * k)); mats.append(m)
	if dark: var l := OmniLight3D.new(); l.position = Vector3(0, 4.5, 4); l.omni_range = 14; l.light_energy = 1.6; l.light_color = Color("#ffd9a0"); wall.add_child(l)
	word = Make.label(self, "", Vector3(0, 7.7, 0), 90, UI.GOLD); word.pixel_size = .012
	for i in ids: var f := Fig.of(i); f.process_priority = -1; f.set_dark(dark); add_child(f); figs[i] = f; f.position = Vector3(S.p[i][0], 0, 0); f.scale = Vector3.ONE * 1.15 * kn("size"); if f.tag: f.tag.visible = ids.size() < 7
func on_key(_n: String) -> void:
	if mats.is_empty() or not K.has("holes"): return
	var a := PackedVector2Array(); for h: Array in K.holes: a.append(Vector2(h[0], h[1]))
	while a.size() < 8: a.append(Vector2.ZERO)
	for m: ShaderMaterial in mats: m.set_shader_parameter("h", a); m.set_shader_parameter("n", K.holes.size())
	if K.ph == "come": stuck.clear(); passed = false
	word.text = L.t("Wall %d", "Wand %d") % K.n + ("" if K.amp == 0 else L.t("  - it wobbles!", "  - sie wackelt!"))
const SHAPE := [Vector3(1.05, 1.05, 1.05), Vector3(.82, 1.62, .82), Vector3(1.45, .52, 1.2), Vector3(1.12, 1.12, 1.0)]
func view(dt: float) -> void:
	if not S.has("p"): return
	var t := Time.get_ticks_msec() / 1000.0; var zz: float = S.z; wall.position.z = lerpf(wall.position.z, zz, 1 - exp(-40 * dt)) if absf(wall.position.z - zz) < 12 else zz; wall.position.y = 0.0 if wall.position.z < 2.6 else -pow(wall.position.z - 2.6, 1.7) * .5; wall.rotation.x = 0.0 if wall.position.z < 2.6 else (wall.position.z - 2.6) * .05; wall.rotation.z = sin(t * 9) * .006
	for m: ShaderMaterial in mats: m.set_shader_parameter("off", S.o)
	for i in ids:
		var a: Array = S.p[i]; var f: Fig = figs[i]; var fl: int = a[3]; f.visible = fl != OUT; if not f.visible: continue
		var pose: int = a[2]; var sz: float = 1.15 * kn("size"); f.air = false; f.vel = Vector3(a[1], 0, 0) if pose == STAND else Vector3.ZERO
		if fl & HIT:                                                   # flat on the cardboard and away
			if not stuck.has(i): stuck[i] = Vector3(f.position.x, .2, 0)
			f.position = wall.position + Vector3(stuck[i].x, .3 - minf(.6, wall.position.z * .05), .35); f.scale = f.scale.lerp(Vector3(1.5, 1.35, .22) * sz, 1 - exp(-40 * dt)); f.rotation = Vector3(0, 0, sin(i * 5.0) * .5); f.mood = "stun"; continue
		var to := Vector3(a[0], sin(t * 3 + i) * .02 + (.32 if pose == STAR else 0.0), 0); f.position = to if f.position.distance_to(to) > 5 or f.position.z > .6 or f.position.y > 6 else f.position.lerp(to, 1 - exp(-26 * dt)); f.scale = f.scale.lerp((SHAPE[pose] as Vector3) * sz, 1 - exp(-22 * dt))
		f.rotation = Vector3(0, lerp_angle(f.rotation.y, clampf(a[1] * .16, -1.1, 1.1) if pose == STAND else 0.0, 1 - exp(-14 * dt)), 0); f.mood = "stun" if fl & STUN else "cheer" if fl & PASS else "carry" if pose == TALL else ""
		if pose == STAR: for k in 2: var s := k * 2 - 1.0; f.hands[k].position = Vector3(s * 1.2, 1.75, .1); f.feet[k].position = Vector3(s * .72, -.12, .05)
	word.visible = K.ph == "come" and S.z < -16; if S.z > -14 and not passed and K.ph == "come": passed = true; Sfx.play("drumroll", 1.3, -8)
func on_fx(n: String, a: Array) -> void:
	match n:
		"act": if figs.has(a[0]): figs[a[0]].act(a[1])
		"pass": FX.burst(self, Vector3(a[1], 1.5, .5), Game.me.color(a[0]).lightened(.2), 10, 6); if a[2]: FX.word(self, Vector3(a[1], 2.6, .5), ["Perfect!", "Perfekt!"], UI.GOLD)
		"splat": FX.burst(self, Vector3(a[1], 1.5, .6), Color("#c99a62"), 18, 9); FX.word(self, Vector3(a[1], 2.2, .8), ["Splat!", "Klatsch!"], Game.me.color(a[0]).lightened(.3)); Sfx.play("ouch")
