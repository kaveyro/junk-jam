extends Arena
# Fishing in a flooded bathtub: float about, cast at a shadow, wait for the real bite, mash to reel in. The piranha sticks to whoever lands it.
enum {TIN, BOOT, SOCK, HERRING, TEETH, PIRANHA}
const WORTH := [1, 1, 2, 3, 6, 0]; const WEIGHT := [1.0, 1.35, 1.0, 1.3, 1.6, 1.2]; const DEPTH := [.75, 1.1, .8, 1.0, .8, 1.25]       # points, pull, size of the shadow
const NAMES := [["Tin", "Dose"], ["Old boot", "Alter Stiefel"], ["Sock", "Socke"], ["Wind-up herring", "Aufziehhering"], ["Gold teeth!", "Goldgebiss!"], ["Piranha!", "Piranha!"]]
const A := 12.0; const B := 6.9
enum {FREE, CHARGE, FLYING, WAIT, BITE, REEL}
var pts := {}
var line := {}                 # seat -> {st, p: Vector2, a: from, b: to, t, c: charge, f: fish}
var fish: Array = []           # {n, k, p, h: heading, st: 0 roams 1 comes 2 nibbles 3 hooked, who, t, left, shy}
var num := 0
var pest := 0                  # who has the piranha
var pest_t := 0.0
var pass_t := 0.0
var pest_all := 0.0            # it lets go after ten seconds, no matter who has it
var haul := {}                 # number of things landed, breaks ties
var calm := 6.0                # no new piranha before this time
var got := {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0, "miss": 0, "pass": 0}
# picture
var fn := {}
var tubes := {}
var rods := {}
var pn: Node3D
var water: ShaderMaterial
var drip := 0.0

func setup() -> void:
	fence = false; circle_spawn(5.0); for i in ids: pts[i] = 0; pl[i].p.x *= 1.6; line[i] = {"st": FREE, "p": Vector2.ZERO, "a": Vector2.ZERO, "b": Vector2.ZERO, "t": 0.0, "c": 0.0, "f": 0}
	for q in 5 + ids.size() / 2: hatch()
	put()
static func v2(v: Vector3) -> Vector2: return Vector2(v.x, v.z)
static func tub(p: Vector2, m := 1.0) -> Vector2: var q := Vector2(p.x / (A * m), p.y / (B * m)); return p if q.length() <= 1 else Vector2(q.normalized().x * A * m, q.normalized().y * B * m)
func twice() -> int: return 2 if left() < 20 else 1
func hatch() -> void:
	var r := rng.randf(); var k := TIN if r < .22 else BOOT if r < .42 else SOCK if r < .62 else HERRING if r < .9 else TEETH
	if pest == 0 and not fish.any(func(f: Dictionary) -> bool: return f.k == PIRANHA) and time > calm and rng.randf() < .5: k = PIRANHA
	if k == TEETH and fish.any(func(f: Dictionary) -> bool: return f.k == TEETH): k = HERRING
	num += 1; fish.append({"n": num, "k": k, "p": tub(Vector2(rng.randf_range(-11, 11), rng.randf_range(-6, 6)), .85), "h": rng.randf() * TAU, "st": 0, "who": 0, "t": 0.0, "left": 0, "shy": 1.0})

func tick(dt: float) -> void:
	if left() < 20 and left() + dt >= 20: fx("say", [["Everything counts double!", "Alles zählt doppelt!"], UI.ORANGE]); snd("bell")
	for i in ids:
		var o: Dictionary = pl[i]; var l: Dictionary = line[i]; var p := pad(i); var out: bool = l.st >= FLYING; var m: Vector2 = p.move
		if out or l.st == CHARGE:                                        # stands still, may still turn while aiming
			if l.st == CHARGE and m.length() > .3: o.f = rotate_toward(o.f, atan2(m.x, m.y), 7 * dt)
			p.move = Vector2.ZERO
		walk(i, p, dt, 5.6, 15); p.move = m; o.air = false; o.p.y = 0; var q := tub(v2(o.p), .97); if q != v2(o.p): o.v *= .9
		o.p = Vector3(q.x, 0, q.y); rod(i, o, l, p, dt)
		if p.hit[1]: toss(i)
	bump(); swim(dt); piranha(dt); put()

func rod(i: int, o: Dictionary, l: Dictionary, p: Pad, dt: float) -> void:
	l.t += dt; var me := v2(o.p)
	match l.st:
		FREE: if p.hit[0] and o.stun <= 0 and l.t > .25: l.st = CHARGE; l.c = 0.0; l.t = 0
		CHARGE:
			l.c = minf(1, l.c + dt * 1.15); l.p = tub(me + Vector2(sin(o.f), cos(o.f)) * lerpf(2.2, 11, l.c), 1.0)
			if not p.down(0): l.st = FLYING; l.a = me; l.b = l.p; l.t = 0; fx("act", [i, "throw"]); snd("throw")
		FLYING:
			l.p = (l.a as Vector2).lerp(l.b, clampf(l.t / .45, 0, 1))
			if l.t >= .45: l.st = WAIT; l.t = 0; snd("bubble"); fx("plop", [l.b, .8])
		WAIT:
			if p.hit[0] and l.t > .2: drop(i, false); snd("slide_up", 1.4)
		BITE:
			if p.hit[0]:
				l.st = REEL; l.t = 0; for f in fish: if f.n == l.f: f.st = 3
				fx("at", [Vector3(l.p.x, .4, l.p.y), ["Hooked! Mash!", "Dran! Drücken!"], UI.GOLD]); snd("right", 1.2)
		REEL:
			var f: Dictionary = {}; for x in fish: if x.n == l.f: f = x
			if f.is_empty(): drop(i, false); return
			var d: Vector2 = me - l.p; var w: float = WEIGHT[f.k]; var step := -.9 * w * dt; if p.hit[0]: step += 1.05 / w; snd("tick", 1.3)
			l.p = tub(l.p + d.normalized() * step + d.orthogonal().normalized() * sin(l.t * 7 + i) * dt * 2.2); f.p = l.p; f.h = d.angle() + PI + sin(l.t * 16) * .5
			if d.length() < 1.5: land(i, f)
			elif l.t > 9: drop(i, true); fx("at", [o.p, ["Got away!", "Entwischt!"], UI.CREAM]); snd("aww")
func drop(i: int, missed: bool) -> void:
	var l: Dictionary = line[i]; l.st = FREE; l.t = 0
	for f in fish: if f.who == i: f.who = 0; f.st = 0; f.shy = 2.5; f.h = rng.randf() * TAU
	if missed: got.miss += 1
func land(i: int, f: Dictionary) -> void:
	fish.erase(f); var l: Dictionary = line[i]; l.st = FREE; l.t = 0; got[f.k] += 1; haul[i] = haul.get(i, 0) + 1; fx("land", [i, f.k])
	if f.k == PIRANHA: pest = i; pest_t = 0; pest_all = 0; pass_t = 1.0; snd("quack", .5); return
	pts[i] += WORTH[f.k] * twice(); fx("at", [pl[i].p, [NAMES[f.k][0] + " +%d" % (WORTH[f.k] * twice()), NAMES[f.k][1] + " +%d" % (WORTH[f.k] * twice())], Game.me.color(i).lightened(.25)]); snd("coin" if f.k != TEETH else "register")

func swim(dt: float) -> void:
	if fish.size() < 5 + ids.size() / 2 + 1 and rng.randf() < dt * .9: hatch()
	for f: Dictionary in fish:
		f.t += dt; f.shy = maxf(0, f.shy - dt)
		match f.st:
			0:
				f.h += rng.randf_range(-1, 1) * dt * 3; var v := Vector2.from_angle(f.h) * (1.5 if f.shy <= 0 else 4.0) * sqrt(kn("speed")); f.p += v * dt; var q := tub(f.p, .9); if q != f.p: f.h = rotate_toward(f.h, (-(f.p as Vector2)).angle(), 4 * dt); f.p = tub(f.p, .95)
				if f.shy <= 0:
					for i in ids: if line[i].st == WAIT and line[i].f == 0 and line[i].p.distance_to(f.p) < 3.4 and not fish.any(func(g: Dictionary) -> bool: return g.who == i): f.st = 1; f.who = i; f.t = 0; break
			1:
				var l: Dictionary = line[f.who]; var d: Vector2 = l.p - f.p; f.h = rotate_toward(f.h, d.angle(), 5 * dt); f.p += d.limit_length(1) * minf(1, d.length()) * 2.6 * dt
				if d.length() < .75: f.st = 2; f.t = 0; f.left = rng.randi() % 3; f.nx = rng.randf_range(.5, 1.1)
			2:
				var i: int = f.who; var l: Dictionary = line[i]
				if l.st == BITE:
					if l.t > .85: l.st = WAIT; l.t = 0; l.f = 0; f.st = 0; f.who = 0; f.shy = 3.0; got.miss += 1; fx("plop", [l.p, .6]); snd("bubble", .7)
				elif f.t > f.nx:
					f.t = 0; f.nx = rng.randf_range(.5, 1.2)
					if f.left > 0: f.left -= 1; fx("nib", [i]); snd("bubble", 1.6)          # only a nibble
					else: l.st = BITE; l.t = 0; l.f = f.n; fx("bite", [i, l.p]); snd("splash", 1.2)
	for i in ids: if line[i].st < BITE: line[i].f = 0

func piranha(dt: float) -> void:
	if pest == 0: return
	var was := pest_t; pest_t += dt; pest_all += dt; pass_t -= dt
	if int(pest_t / 1.25) != int(was / 1.25): pts[pest] = maxi(0, pts[pest] - twice()); fx("at", [pl[pest].p, "-%d" % twice(), Color("#ff6a5a")]); fx("act", [pest, "hurt"]); snd("crack", 1.4)
	if pass_t <= 0: for i in ids: if i != pest and pl[i].p.distance_to(pl[pest].p) < rad() * 2 + .35: give(i); return
	if pest_all > 10: fx("plop", [v2(pl[pest].p), 1.6]); pest = 0; calm = time + 12; snd("splash")
func toss(i: int) -> void:
	if pest == i and pass_t <= 0:
		var e := near(i); if e and pl[e].p.distance_to(pl[i].p) < 7.5: give(e); fx("act", [i, "throw"])
		else: snd("empty", 1.4)
	elif pest != i and pl[i].cd <= 0:                                  # a splash with the paddle: pushes and scares the fish away
		pl[i].cd = 2.0; var d := Vector2(sin(pl[i].f), cos(pl[i].f)); var c := v2(pl[i].p) + d * 1.6; fx("plop", [c, 2.4]); snd("splash", .9)
		for e in ids: if e != i and v2(pl[e].p).distance_to(c) < 2.0: pl[e].v = Vector3(d.x, 0, d.y) * 9; fx("act", [e, "hurt"]); if line[e].st in [CHARGE, WAIT]: drop(e, false)
		for f in fish: if f.st < 2 and f.p.distance_to(c) < 3.0: f.st = 0; f.who = 0; f.shy = 2.0; f.h = (f.p - c).angle()
func give(e: int) -> void: fx("fly", [pest, e]); pest = e; pass_t = 1.5; got.pass += 1; pest_t = 0.0; snd("quack", .6); if line[e].st in [CHARGE, WAIT]: drop(e, false)

func put() -> void:
	S = {"f": fish.map(func(f: Dictionary) -> Array: return [f.n, f.p, f.k, snappedf(f.h, .01), f.st]), "l": {}, "s": pts, "h": pest}; for i in ids: var l: Dictionary = line[i]; S.l[i] = [l.st, l.p, snappedf(l.t, .01)]
	pack()
func rank() -> Array: return rank_by(func(i: int) -> float: return pts[i] + haul.get(i, 0) * .01)
func chip(id: int) -> String: return str(S.s[id]) if S.has("s") else ""

var mind := {}
func bot(id: int, p: Pad, dt: float) -> void:
	if not mind.has(id): mind[id] = {"w": rng.randf(), "t": 0, "c": 0.0, "re": 0.0, "to": Vector2.ZERO, "mv": 0.0}
	var m: Dictionary = mind[id]; m.w -= dt; var o: Dictionary = pl[id]; var l: Dictionary = line[id]; var me := v2(o.p); p.press(0, false); p.move = Vector2.ZERO
	if pest == id:
		if l.st == REEL and m.w <= 0: m.w = .16; p.tap(0)
		var e := near(id); if e: go(id, p, pl[e].p, .1); if pest_t > .5 and rng.randf() < .02: p.tap(1)
		return
	match l.st:
		FREE:
			var b: Dictionary = {}; var bd := INF
			for f in fish: if f.st == 0 and f.k != PIRANHA or f.st == 0 and rng.randf() < .02: var d: float = f.p.distance_to(me) - WORTH[f.k] * 1.2; if d < bd: bd = d; b = f
			if pest and pl[pest].p.distance_to(o.p) < 4: var d: Vector3 = o.p - pl[pest].p; p.move = Vector2(d.x, d.z).normalized(); return
			if b.is_empty(): return
			var q: Vector2 = b.p - me; m.c = q.length(); if q.length() > 6.5 or m.w > 0: p.move = q.normalized() if q.length() > 3 else -q.normalized() * .5; return
			o.f = rotate_toward(o.f, atan2(q.x, q.y), 9 * dt); if absf(angle_difference(o.f, atan2(q.x, q.y))) < .25: p.press(0); m.to = b.p
		CHARGE: p.press(0, lerpf(2.2, 11, l.c) < clampf(m.c + sin(id * 9.0 + time) * .8, 2.6, 10.5)); m.re = rng.randf_range(.14, .7) if rng.randf() < .8 else rng.randf_range(.6, 1.2)
		WAIT:
			if l.t > 7 or rng.randf() < dt * .05: p.tap(0); m.w = .5
		BITE: if l.t > m.re: p.tap(0); m.w = .2
		REEL: if m.w <= 0: m.w = rng.randf_range(.1, .2); p.tap(0)

# ---------------------------------------------------------------- picture
const WATER := "shader_type spatial; render_mode shadows_disabled; uniform float dim = 1.0; varying vec2 w; void vertex() { w = VERTEX.xz; }
float ca(vec2 p, float t) { float s = 0.0; for (int i = 0; i < 3; i++) { float f = float(i); p += vec2(sin(p.y * 1.3 + t + f), cos(p.x * 1.1 - t * .8 + f * 2.0)) * .55; s += abs(sin(p.x * 1.2 + f) * cos(p.y * 1.2)); } return pow(1.0 - s / 3.0, 5.0); }
void fragment() { float r = length(w / vec2(13.0, 7.9)); vec3 c = mix(vec3(.10, .50, .60), vec3(.24, .70, .74), smoothstep(.2, 1.0, r)); c += vec3(.55, .75, .7) * ca(w * .75, TIME * .7) * .55; float e = r + .012 * sin(atan(w.y, w.x) * 24.0 + TIME * 1.5); c = mix(c, vec3(.93, .98, .97), smoothstep(.955, .975, e) * .85); ALBEDO = c * dim; ROUGHNESS = .12; SPECULAR = .6; }"
func build() -> void:
	var dark: bool = knob.has("dark"); Make.world(self, Color("#d8896a"), Color("#f3d2b0"), dark); camera(Vector3(0, 19.2, 14.6), Vector3(0, 0, -.2), 41); var j := Junk.new(); var W := Color("#d2c7b2")
	for x in 13: for z in 9: j.box(Vector3(3.3, .3, 3.3), [Color("#c98570"), Color("#d9c2a4")][(x + z) % 2], Vector3((x - 6) * 3.4, -2.0, (z - 4) * 3.4), Vector3.ZERO, .06)
	for k in 48: var a := TAU * k / 48.0; var p := Vector3(cos(a) * 13.9, .1, sin(a) * 8.7); var t := Vector2(-sin(a) * 13.9, cos(a) * 8.7); j.box(Vector3(t.length() * TAU / 48 + .35, 1.5, 1.7), W, p, Vector3(0, -t.angle(), 0), .5); j.box(Vector3(t.length() * TAU / 48 + .4, 2.4, 1.2), W.darkened(.12), p * Vector3(1.02, 0, 1.02) - Vector3.UP * 1.0, Vector3(0, -t.angle(), 0), .2)
	j.tube(.55, .6, 3.4, Color("#b9c0c6"), Vector3(0, 1.8, -10.4)); j.part(Make.pill(.5, 3.6), Color("#b9c0c6"), Vector3(0, 3.4, -9.0), Vector3.ONE, Vector3(PI / 2 + .1, 0, 0)); j.tube(.5, .5, .8, Color("#b9c0c6"), Vector3(0, 2.9, -7.6))
	for s: float in [-1.0, 1.0]: j.tube(.4, .5, 1.6, Color("#b9c0c6"), Vector3(s * 2.4, 1.0, -10.4)); j.box(Vector3(1.8, .4, .5), Color("#d9503a") if s < 0 else Color("#4a7fc0"), Vector3(s * 2.4, 2.0, -10.4), Vector3(0, .5 * s, 0), .18); j.box(Vector3(.5, .4, 1.8), Color("#d9503a") if s < 0 else Color("#4a7fc0"), Vector3(s * 2.4, 2.0, -10.4), Vector3(0, .5 * s, 0), .18)
	for k in 9: j.ball(.5 + k % 3 * .22, Color("#cfdade"), Vector3(-11.6 + k % 3 * .8, .5 + k % 2 * .3, -5.6 - k / 3 * .7)); j.ball(.45 + k % 3 * .2, Color("#cfdade"), Vector3(11.4 - k % 3 * .8, .5 + k % 2 * .3, 5.3 + k / 3 * .7))
	for q: Array in [["soap", -9.5, -10.6, 1.2], ["can", 8.2, -10.8, 1.0], ["jar", 11.6, -9.4, 1.0], ["mug", -15.8, -7.8, 1.1], ["sock", 17.2, 2.0, 1.4], ["spool", -17.6, 4.5, 1.1], ["ball", 17.4, -5.0, 1.2], ["peg", -14.5, 10.2, 1.0], ["button", 14.4, 10.2, 1.0]]: j.thing(q[0], Vector3(q[1], -1.85, q[2]), q[1], q[3] * 1.2, int(absf(q[1])))
	j.bake(self, .35)
	water = ShaderMaterial.new(); water.shader = Brawl.shader("fish_water", WATER); water.set_shader_parameter("dim", .8); var pm := PlaneMesh.new(); pm.size = Vector2(27, 16.6); Make.add(self, pm, water, Vector3(0, -.12, 0))
	pn = model(PIRANHA); pn.visible = false; add_child(pn); make_figs()
	for i in ids:
		var n := Node3D.new(); add_child(n); var c := Game.me.color(i); Make.add(n, Make.ring(.55, 1.2), Make.mat(c, .25), Vector3(0, .1, 0), Vector3(1, 1.2, 1)); for k in 4: var a := k * PI / 2 + .4; Make.add(n, Make.ring(.2, .36), Make.mat(Color("#fff6e4"), .3), Vector3(cos(a) * .88, .1, sin(a) * .88), Vector3(1, 1.5, 1.05), Vector3(PI / 2, -a + PI / 2, 0))
		tubes[i] = n; figs[i].process_priority = -1; var r := Node3D.new(); add_child(r); var wood := Make.mat(Color("#c98d53"), .6); Make.add(r, Make.pill(.07, 2.6), wood, Vector3(0, .0, 1.0), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(r, Make.tube(.2, .2, .2), Make.mat(c), Vector3(0, .1, .1), Vector3.ONE, Vector3(0, 0, PI / 2))
		var b := Node3D.new(); add_child(b); Make.add(b, Make.ball(.32), Make.mat(Color("#fff6e4"), .3)); Make.add(b, Make.ball(.325), Make.mat(c, .3, .3), Vector3(0, .05, 0), Vector3(1.03, .8, 1.03)); Make.add(b, Make.pill(.05, .7), Make.mat(Color("#2b1d18")), Vector3(0, .4, 0)); var s := Make.add(self, Make.tube(.025, .025, 1.0, 6), Brawl.soft(Color(1, 1, 1, .85))); s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mk := Make.label(b, "!", Vector3(0, 1.7, 0), 170, Color("#ff4a2e")); mk.pixel_size = .012; var ai := Make.add(self, Make.ring(.5, .68), Brawl.soft(Color(c, .8)), Vector3.ZERO, Vector3(1, .2, 1)); ai.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; rods[i] = [r, b, s, mk, ai]
static func model(k: int) -> Node3D:
	var x := Node3D.new()
	match k:
		TIN: Make.add(x, Make.tube(.5, .5, 1.0), Make.mat(Color("#b4bcc4"), .25, 0, .4)); Make.add(x, Make.tube(.52, .52, .6), Make.mat(Color("#d9503a")))
		BOOT: Make.box(x, Vector3(.6, 1.1, .6), Color("#7a4a2c"), Vector3(0, .3, -.2), .2); Make.box(x, Vector3(.62, .5, 1.3), Color("#7a4a2c"), Vector3(0, -.3, .15), .2); Make.box(x, Vector3(.68, .14, 1.4), Color("#2b1d18"), Vector3(0, -.55, .15), .06)
		SOCK: for q in 4: Make.box(x, Vector3(.55, .4, .5), Color("#e07a9a") if q % 2 else Color("#fff4dc"), Vector3(0, .55 - q * .33, 0), .18)
		HERRING: Make.add(x, Make.ball(.5), Make.mat(Color("#4aa0c8"), .2, 0, .2), Vector3.ZERO, Vector3(.6, .8, 1.5)); Make.box(x, Vector3(.1, .8, .45), Color("#f2b134"), Vector3(0, 0, -.9), .05); Make.add(x, Make.ring(.12, .24), Make.mat(Color("#f2b134")), Vector3(.45, .1, 0), Vector3.ONE, Vector3(0, 0, 0)); for s: float in [-.26, .26]: Make.add(x, Make.ball(.12), Make.mat(Color.WHITE), Vector3(s, .14, .5))
		TEETH: for s: float in [-1.0, 1.0]: Make.box(x, Vector3(1.1, .28, .8), Color("#e8607a"), Vector3(0, s * .34, 0), .12); for q in 5: Make.box(x, Vector3(.19, .26, .16), Color("#ffcf2a"), Vector3((q - 2) * .21, s * .14, .4 - absf(q - 2) * .07), .04).material_override = Make.mat(Color("#ffcf2a"), .12, .6, .4)
		PIRANHA:
			Make.add(x, Make.ball(.7), Make.mat(Color("#c8322e"), .3), Vector3.ZERO, Vector3(.75, .95, 1.15)); Make.add(x, Make.ball(.6), Make.mat(Color("#f0a030"), .3), Vector3(0, -.2, .1), Vector3(.78, .8, 1.1)); Make.box(x, Vector3(.1, .9, .5), Color("#8a1f24"), Vector3(0, .05, -.95), .05); Make.box(x, Vector3(.1, .5, .7), Color("#8a1f24"), Vector3(0, .7, -.1), .05); Make.add(x, Make.ball(.42), Make.mat(Color("#2b1018")), Vector3(0, -.12, .62), Vector3(.9, .5, .6))
			for q in 6: Make.add(x, Make.tube(0, .08, .2, 6), Make.mat(Color.WHITE, .3, .2), Vector3((q % 3 - 1) * .2, -.02 - q / 3 * .2, .86), Vector3.ONE, Vector3(0 if q > 2 else PI, 0, 0))
			for s: float in [-.34, .34]: Make.add(x, Make.ball(.2), Make.mat(Color("#fff2a0"), .2, .3), Vector3(s, .32, .5)); Make.add(x, Make.ball(.09), Make.mat(Color("#1a1010")), Vector3(s * 1.05, .32, .68)); Make.box(x, Vector3(.34, .1, .16), Color("#8a1f24"), Vector3(s, .5, .6), .04).rotation.z = signf(s) * .5
	return x
func shade(k: int) -> Node3D:                                    # what one sees from above: a dark body, a tail, sometimes a glint
	var n := Node3D.new(); add_child(n); var s: float = DEPTH[k]; var m := Brawl.soft(Color(.02, .14, .22, .62)); var a := Make.add(n, Make.ball(.62), m, Vector3.ZERO, Vector3(s * 1.5, .05, s * .8)); a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var t := Make.add(n, Make.tube(0, .5, .8, 3), m, Vector3(-s * 1.15, 0, 0), Vector3(1, 1, .1), Vector3(PI / 2, 0, -PI / 2)); t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if k == TEETH: for q in 3: Make.add(n, Make.ball(.13), Make.mat(Color("#ffe04a"), .2, 1.6), Vector3(-.3 + q * .35, .06, .1 - q % 2 * .25), Vector3(1, .4, 1))
	if k == PIRANHA: for z: float in [-.28, .28]: Make.add(n, Make.ball(.15), Make.mat(Color("#ff3a20"), .2, 1.6), Vector3(.55, .06, z), Vector3(1, .4, 1))
	if k == HERRING: Make.add(n, Make.ball(.3), Brawl.soft(Color(.5, .85, .95, .5)), Vector3(.1, .04, 0), Vector3(1.6, .1, .5))
	return n

func view(dt: float) -> void:
	if not S.has("f"): return
	show_figs(dt); var t := Time.get_ticks_msec() / 1000.0; sync(fn, S.f, func(f: Array) -> Node3D: var n := shade(f[2]); n.position = Vector3(f[1].x, -.04, f[1].y); n.scale = Vector3.ONE * .1; return n)
	for f: Array in S.f: var n: Node3D = fn[f[0]]; n.position = n.position.lerp(Vector3(f[1].x, -.04, f[1].y), 1 - exp(-14 * dt)); n.rotation.y = lerp_angle(n.rotation.y, -f[3] + sin(t * 6 + f[0]) * .12, 1 - exp(-10 * dt)); n.scale = n.scale.lerp(Vector3.ONE, 1 - exp(-3 * dt))
	for i in ids:
		var f: Fig = figs[i]; var l: Array = S.l[i]; var u: Node3D = tubes[i]; var r: Array = rods[i]; var st: int = l[0]; var z: float = kn("size"); var bob := sin(t * 2.2 + i) * .06; u.position = f.position * Vector3(1, 0, 1) + Vector3.UP * bob; u.rotation = Vector3(sin(t * 1.7 + i) * .05, f.rotation.y, cos(t * 1.9 + i) * .05); u.scale = Vector3.ONE * z * 1.1
		f.position.y = bob - .12; var out := st >= FLYING; var p := Vector3(l[1].x, 0, l[1].y); f.vel *= .2; f.air = false; f.mood = "scared" if S.h == i else "aim" if out or st == CHARGE else ""
		if out: var q := p - f.position; f.rotation.y = lerp_angle(f.rotation.y, atan2(q.x, q.z), 1 - exp(-10 * dt))
		var rn: Node3D = r[0]; rn.visible = f.visible; rn.position = f.position + Vector3(.25, .95, .4).rotated(Vector3.UP, f.rotation.y) * z; rn.rotation = Vector3(-1.5 if st == CHARGE else -.55 - (.25 + .15 * sin(t * 30) if st == REEL else 0.0) + (.3 if st == BITE else 0.0), f.rotation.y, 0)
		var b: Node3D = r[1]; b.visible = out; var y := .1 + sin(t * 3 + i) * .05; if st == FLYING: y = .3 + sin(clampf(l[2] / .45, 0, 1) * PI) * 3.0
		elif st == BITE: y = -.25 + sin(t * 40) * .08
		elif st == REEL: y = .0 + absf(sin(t * 18)) * .25
		b.position = Vector3(p.x, y - dips.get(i, 0.0), p.z) if b.position.distance_to(p) > 6 else b.position.lerp(Vector3(p.x, y - dips.get(i, 0.0), p.z), 1 - exp(-24 * dt)); dips[i] = maxf(0, dips.get(i, 0.0) - dt * 1.6); r[3].visible = st == BITE; r[3].scale = Vector3.ONE * (1 + .2 * sin(t * 25))
		var tip := rn.position + rn.basis * Vector3(0, 0, 2.2); var s: MeshInstance3D = r[2]; s.visible = out; var d := b.position + Vector3.UP * .5 - tip; if d.length() > .05: s.position = tip + d / 2; s.quaternion = Quaternion(Vector3.UP, d.normalized()); s.scale = Vector3(1, d.length(), 1)
		r[4].visible = st == CHARGE; r[4].position = p + Vector3.UP * .1; r[4].scale = Vector3(1.4, .2, 1.4) * (1 + .1 * sin(t * 12))
	pn.visible = S.h != 0
	if S.h: var f: Fig = figs[S.h]; var to := f.position + Vector3(0, 2.3, .1); pn.position = pn.position.lerp(to, 1 - exp(-11 * dt)); pn.rotation = Vector3(.5 + sin(t * 14) * .2, sin(t * 3) * .5, sin(t * 17) * .15); pn.scale = Vector3.ONE * (1.05 + .1 * sin(t * 14))
var dips := {}
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	match n:
		"plop": FX.ring(self, Vector3(a[0].x, -.1, a[0].y), a[1] * 1.6, Color("#eafcff"), .45); FX.burst(self, Vector3(a[0].x, .1, a[0].y), Color("#c8f2f8"), int(6 + a[1] * 6), 4 + a[1] * 1.5)
		"nib": dips[a[0]] = .28; if rods.has(a[0]): FX.ring(self, rods[a[0]][1].position * Vector3(1, 0, 1), .9, Color("#eafcff"), .3)
		"bite": FX.burst(self, Vector3(a[1].x, .1, a[1].y), Color("#c8f2f8"), 14, 7); FX.ring(self, Vector3(a[1].x, 0, a[1].y), 1.8, Color("#ff7a5a"), .35)
		"land":
			var m := model(a[1]); add_child(m); var f: Fig = figs[a[0]]; m.position = f.position + Vector3(0, .5, .8); m.scale = Vector3.ONE * 1.2; var w := m.create_tween(); w.tween_property(m, "position", f.position + Vector3.UP * 3.4, .35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK); w.parallel().tween_property(m, "rotation:y", TAU, .8); w.tween_interval(.45); w.tween_property(m, "scale", Vector3.ONE * .02, .2); w.tween_callback(m.queue_free)
			FX.burst(self, f.position + Vector3.UP, Color("#ffd23a") if a[1] == TEETH else Color("#c8f2f8"), 26 if a[1] == TEETH else 12, 7); if a[1] == PIRANHA: pn.position = f.position; FX.word(self, f.position, ["Piranha! B = throw it!", "Piranha! B = weg damit!"], Color("#ff6a4a"))
		"fly": FX.word(self, figs[a[1]].position, ["Yours!", "Für dich!"], Color("#ff8a5a"))
