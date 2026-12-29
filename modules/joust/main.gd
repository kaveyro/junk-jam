extends Arena
# Knights on office chairs, plungers for lances. A chair turns slowly and rolls on for long; what counts is how fast the lance closes in.
const PUSH := 12.5; const KICK := 7.5; const TURN := 3.9
const LANCE := 2.5; const LONG := 3.7
const PLOP := 3.0; const UNSEAT := 7.6; const SUPER := 13.5
const R := .72
const POSTS := [Vector2(-5.4, 0), Vector2(5.4, 0)]
enum {FLY = 64, BIG = 128}
var pts := {}
var big := {}                  # seat -> seconds with the giant plunger
var item: Array = []           # [position]
var item_in := 8.0
var sum_ := {"plop": 0, "off": 0, "super": 0, "clash": 0}
# picture
var rides := {}
var lost := {}                 # empty chairs that roll on
var gift: Node3D
var bend := {}

func setup() -> void:
	area = Rect2(-13, -7.6, 26, 15.2); circle_spawn(6.0)
	for i in ids: pts[i] = 0; pl[i].p.z *= 1.05; pl[i].p.x *= 1.5; ready_(pl[i]); pl[i].safe = 1.0
	put()
func ready_(o: Dictionary) -> void: o.merge({"on": true, "fly": 0.0, "hit": 0.0, "by": 0, "v": Vector3.ZERO, "safe": 1.5}, true); o.p.y = 0
static func dir(f: float) -> Vector3: return Vector3(sin(f), 0, cos(f))
func reach(i: int) -> float: return LONG if big.has(i) else LANCE
func twice() -> int: return 2 if left() < 20 else 1
func up() -> Array: return ids.filter(func(i: int) -> bool: return pl[i].fly <= 0)

func tick(dt: float) -> void:
	if left() < 20 and left() + dt >= 20: fx("say", [["Everything counts double!", "Alles zählt doppelt!"], UI.ORANGE]); snd("toot")
	for i in big.keys(): big[i] -= dt; if big[i] <= 0: big.erase(i)
	item_in -= dt
	if item.is_empty() and item_in <= 0: item = [Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-4.5, 4.5))]; snd("ding", .8)
	for i in ids:
		var o: Dictionary = pl[i]
		if o.fly > 0: fly(i, o, dt); continue
		drive(i, o, pad(i), dt)
		if item and (item[0] as Vector3).distance_to(o.p) < 1.6: item = []; item_in = 11; big[i] = 9.0; snd("right"); fx("at", [o.p, ["Giant plunger!", "Riesenpümpel!"], UI.GOLD])
	var a := up()
	for x in a.size(): for y in range(x + 1, a.size()): bodies(pl[a[x]], pl[a[y]])
	for i in a: if pl[i].fly <= 0: joust(i)
	put()

func drive(i: int, o: Dictionary, p: Pad, dt: float) -> void:
	var sp := sqrt(kn("speed")); o.safe = maxf(0, o.safe - dt); o.cd = maxf(0, o.cd - dt); o.hit = maxf(0, o.hit - dt); o.stun = maxf(0, o.stun - dt); o.dash = maxf(0, o.dash - dt); var brake := p.down(1); var m := p.move if o.stun <= 0 else Vector2.ZERO; var v: Vector3 = o.v
	if m.length() > .2: o.f = rotate_toward(o.f, atan2(m.x, m.y), TURN * (2.3 if brake else 1.0) / (1 + v.length() * .035) * dt)
	var d := dir(o.f); var ice := lerpf(kn("fric"), 1, .3); var al := v.dot(d); var side := v - d * al
	if m.length() > .2 and not brake: al += PUSH * m.length() * sp * dt * (.35 + .65 * maxf(0, d.dot(Vector3(m.x, 0, m.y).normalized())))
	al *= exp(-(3.4 if brake else 1.02 / sp) * ice * dt); side *= exp(-(2.8 if not brake else 3.6) * ice * dt); v = d * al + side
	if p.hit[0] and o.cd <= 0 and o.stun <= 0: o.cd = 1.7; o.dash = .3; v += d * KICK * sp; snd("squeak", .8); fx("kick", [i, o.p])
	o.p += v * dt; o.p.y = 0
	for q in 2:
		var e: float = (area.end.x if q == 0 else area.end.y) - .8; var ax := 0 if q == 0 else 2
		if absf(o.p[ax]) > e: o.p[ax] = signf(o.p[ax]) * e; if v[ax] * o.p[ax] > 0: if absf(v[ax]) > 4: snd("boing", 1.2); fx("bonk", [o.p])
		if absf(o.p[ax]) >= e and v[ax] * o.p[ax] > 0: v[ax] *= -.55
	for c: Vector2 in POSTS:
		var k: Vector3 = o.p - Vector3(c.x, 0, c.y); var l := k.length()
		if l < 1.15 + R and l > .01: k /= l; o.p = Vector3(c.x, 0, c.y) + k * (1.15 + R); var s := v.dot(k); if s < 0: v -= k * s * 1.6
	o.v = v
func bodies(u: Dictionary, w: Dictionary) -> void:
	var d: Vector3 = w.p - u.p; d.y = 0; var l := d.length(); if l >= R * 2 or l < .01: return
	d /= l; u.p -= d * (R * 2 - l) / 2; w.p += d * (R * 2 - l) / 2; var s: float = (u.v - w.v).dot(d); if s > 0: u.v -= d * s * .8; w.v += d * s * .8

func closing(i: int, e: int) -> float:                         # speed of the lance of i into e, 0 = no contact
	var o: Dictionary = pl[i]; var t: Dictionary = pl[e]; var d := dir(o.f); var q: Vector3 = t.p - o.p; var al := q.dot(d); var tip := reach(i)
	if al < .5 or al > tip + R * kn("size") or (q - d * minf(al, tip)).length() > R * kn("size") + .22: return 0.0
	return maxf(0, (o.v - t.v).dot(d))
func joust(i: int) -> void:
	var o: Dictionary = pl[i]; if o.hit > 0 or o.stun > 0: return
	for e in up():
		if e == i or pl[e].safe > 0: continue
		var c := closing(i, e); if c < PLOP: continue
		var t: Dictionary = pl[e]; var d := dir(o.f); var back := closing(e, i) if t.hit <= 0 and t.stun <= 0 and o.safe <= 0 else 0.0; o.hit = .5; var mine: float = o.v.dot(d); var his: float = t.v.dot(dir(t.f))
		if back >= PLOP and absf(mine - his) < 2.5 and big.has(i) == big.has(e):     # lance on lance, equally fast
			t.hit = .5; o.v = -d * 7; t.v = d * 7; o.stun = .35; t.stun = .35; sum_.clash += 1; snd("clang"); fx("clash", [(o.p + t.p) / 2]); fx("shake", [.35]); return
		if back >= PLOP and his > mine and not big.has(i): return                 # the other one is faster and gets the hit
		var hard := c + (2.0 if big.has(i) else 0.0)
		if hard >= UNSEAT:
			var n := (2 if hard >= SUPER else 1); pts[i] += n * twice(); sum_["super" if n == 2 else "off"] += 1; fx("off", [e, i, t.p, t.v, t.f, n]); fx("at", [t.p, ["Superb! +%d" % (n * twice()), "Prachtstoß! +%d" % (n * twice())] if n == 2 else "+%d" % twice(), Game.me.color(i).lightened(.25)]); fx("shake", [.3 + .15 * n]); snd("hit"); snd("pop", .5)
			t.fly = 1.7; t.v = d * (5 + hard * .45) + Vector3.UP * (6 + hard * .3); t.air = true; big.erase(e); o.v *= .75
		else: t.v += d * c * .95; o.v -= d * c * .45; t.f += rng.randf_range(-.7, .7); t.stun = maxf(t.stun, .18); sum_.plop += 1; snd("pop", .7); fx("act", [e, "hurt"]); fx("burst", [t.p + Vector3.UP, Color("#ff9a8a"), 6])
		return
func fly(i: int, o: Dictionary, dt: float) -> void:              # off the chair, over the floor, up again
	o.fly -= dt; o.v.y -= 24 * lerpf(kn("grav"), 1, .4) * dt; o.p += o.v * dt
	if o.p.y < 0: o.p.y = 0; o.v = Vector3(o.v.x * .5, maxf(0, -o.v.y * .3 - 1), o.v.z * .5); if absf(o.v.x) + absf(o.v.z) > 1.5: snd("wood", .8)
	o.p.x = clampf(o.p.x, -12.2, 12.2); o.p.z = clampf(o.p.z, -6.8, 6.8)
	if o.fly > 0: return
	var best := Vector3.ZERO; var bd := -1.0                        # a new chair where it is quiet
	for q in 12:
		var c := Vector3(rng.randf_range(-11, 11), 0, rng.randf_range(-6, 6)); var l := 99.0; for e in ids: if e != i: l = minf(l, c.distance_to(pl[e].p))
		if l > bd and POSTS.all(func(z: Vector2) -> bool: return z.distance_to(Vector2(c.x, c.z)) > 2.2): bd = l; best = c
	o.p = best; o.f = atan2(-best.x, -best.z); o.air = false; o.stun = 0.0; o.cd = 0.0; ready_(o); fx("back", [i, best]); snd("pop", 1.2)

func put() -> void:
	pack(); for i in ids: S.p[i][2] = int(S.p[i][2]) | (FLY if pl[i].fly > 0 else 0) | (BIG if big.has(i) else 0)
	S["s"] = pts; S["i"] = item
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return str(S.s[id]) if S.has("s") else ""

var mind := {}
func bot(id: int, p: Pad, dt: float) -> void:
	if not mind.has(id): mind[id] = {"t": 0, "w": 0.0, "off": 0.0, "go": Vector3.ZERO, "e": 0.0}
	var m: Dictionary = mind[id]; var o: Dictionary = pl[id]; p.press(1, false); p.move = Vector2.ZERO; if o.fly > 0: return
	m.w -= dt; m.off -= dt; var a := up().filter(func(i: int) -> bool: return i != id)
	if m.w <= 0 or not m.t in a:
		m.w = rng.randf_range(1.5, 3.5); m.e = rng.randf_range(-.22, .22); if a.is_empty(): return
		var bd := INF; for e in a: var q: Vector3 = pl[e].p - o.p; var l := q.length() + absf(angle_difference(o.f, atan2(q.x, q.z))) * 3 + rng.randf() * 4 + (6.0 if pl[e].safe > 0 else 0.0); if l < bd: bd = l; m.t = e
	var t: Dictionary = pl[m.t]; var q: Vector3 = t.p + t.v * clampf(o.p.distance_to(t.p) / 11, 0, .8) - o.p; q.y = 0; var l := q.length()
	if m.off > 0:
		q = m.go - o.p; if q.length() < 2: m.off = 0.0
	elif item and (item[0] as Vector3).distance_to(o.p) < 5: q = item[0] - o.p
	elif l < 3.0 and absf(angle_difference(o.f, atan2(q.x, q.z))) > .8 or l < 2.2 and o.v.length() < 3:      # past each other or stuck: get some room for a run
		m.off = 1.1; var c: Vector3 = o.p - q.normalized() * 8 if l < 2.2 else o.p + dir(o.f) * 6; m.go = Vector3(clampf(c.x, -11, 11), 0, clampf(c.z, -6, 6))
	for c: Vector2 in POSTS: var z: Vector3 = Vector3(c.x, 0, c.y) - o.p; if z.length() < 3.4 and z.normalized().dot(q.normalized()) > .75 and l > z.length(): q = q.normalized() + z.cross(Vector3.UP).normalized() * (1.0 if z.cross(Vector3.UP).dot(q) > 0 else -1.0)
	var f: float = atan2(q.x, q.z) + m.e; p.move = Vector2(sin(f), cos(f)); var err := absf(angle_difference(o.f, f))
	if err > 1.5 and rng.randf() < .8: p.press(1)
	if err < .25 and m.off <= 0 and l < 8 and l > 2.5 and o.cd <= 0 and rng.randf() < .12: p.tap(0)

# ---------------------------------------------------------------- picture
func build() -> void:
	var dark: bool = knob.has("dark"); Make.world(self, Color("#c06a48"), Color("#f4d3a0"), dark); camera(Vector3(0, 20.4, 17.0), Vector3(0, 0, .35), 41)
	var W := Color("#8a4f30"); decor(Junk.DESK, W, Rect2(-14.5, -9, 29, 18), -1.4, 6); board(Vector3(27.4, 1, 16.6), Color("#5f9a86"), Color("#e2ae5c")); var j := Junk.new()
	j.box(Vector3(26, .03, 2.6), Color("#c8503c"), Vector3(0, .01, 0), Vector3.ZERO, .01); for s: float in [-1.0, 1.0]: j.box(Vector3(26, .03, .16), Color("#f2d08a"), Vector3(0, .02, s * 1.1), Vector3.ZERO, .01); j.part(Make.ring(3.2, 3.4), Color("#86bda6"), Vector3(s * 0.0, .01, 0), Vector3(1, .1, 1))
	for c: Vector2 in POSTS: j.tube(1.15, 1.2, .45, Color("#c98d53"), Vector3(c.x, .22, c.y)); j.tube(.85, .85, 1.5, Color("#d9503a") if c.x < 0 else Color("#4a7fc0"), Vector3(c.x, 1.1, c.y)); j.tube(1.15, 1.15, .4, Color("#c98d53"), Vector3(c.x, 2.0, c.y)); j.tube(.08, .08, 2.6, Color("#f6ead0"), Vector3(c.x, 3.3, c.y)); j.box(Vector3(1.4, .8, .08), Color("#f2b134"), Vector3(c.x + .75, 4.1, c.y), Vector3.ZERO, .03)
	for k in 14: var x := -13.0 + k * 2.0; for z: float in [-8.7, 8.7]: j.part(Make.ring(.42, .95), [Color("#3a2a24"), Color("#f6ead0")][k % 2], Vector3(x, .25, z), Vector3(1, 1.3, 1))                     # soft tyres all around
	for k in 8: for s: float in [-1.0, 1.0]: j.part(Make.ring(.42, .95), [Color("#f6ead0"), Color("#3a2a24")][k % 2], Vector3(s * 14.1, .25, -7.0 + k * 2.0), Vector3(1, 1.3, 1))
	for k in 9: var x := -12.0 + k * 3.0; j.box(Vector3(.9, 1.0, .06), Junk.COL[k % 7], Vector3(x, 4.2 + absf(k - 4) * .22, -11.8), Vector3(0, 0, PI / 4), .03)                                         # pennants
	j.box(Vector3(26, .06, .06), Color("#f6ead0"), Vector3(0, 5.0, -11.9), Vector3.ZERO, .02); j.bake(self)
	for k in 8: var f := Fig.make(0, k * 7 + 2, Junk.COL[(k * 2) % 7]); f.position = Vector3(-11.2 + k * 3.2, .5, -10.7); f.mood = "cheer" if k % 2 else "dance"; add_child(f)
	gift = lance(1.5, UI.GOLD); gift.visible = false; add_child(gift)
	make_figs(); for i in ids: var n := Node3D.new(); add_child(n); var s := seat_(Game.me.color(i)); n.add_child(s); var l := lance(LANCE, Game.me.color(i)); n.add_child(l); l.position = Vector3(.42, 1.35, .2); rides[i] = [n, s, l]; bend[i] = 0.0; figs[i].process_priority = -1
func seat_(c: Color) -> Node3D:
	var n := Node3D.new(); var g := Make.mat(Color("#8f98a2"), .25, 0, .4)
	for q in 5: var a := TAU * q / 5; Make.add(n, Make.pill(.09, .85), g, Vector3(sin(a) * .36, .22, cos(a) * .36), Vector3.ONE, Vector3(PI / 2, a, 0)); Make.add(n, Make.ball(.14), Make.mat(Color("#2b1d18")), Vector3(sin(a) * .76, .14, cos(a) * .76))
	Make.add(n, Make.tube(.12, .12, .4), g, Vector3(0, .42, 0)); Make.box(n, Vector3(1.35, .3, 1.3), c.darkened(.2), Vector3(0, .7, 0), .14); Make.box(n, Vector3(1.25, 1.1, .26), c.darkened(.2), Vector3(0, 1.55, -.72), .13); return n
func lance(l: float, c: Color) -> Node3D:                        # a plunger that points along +z
	var n := Node3D.new(); Make.add(n, Make.pill(.09, l), Make.mat(Color("#e2b878"), .6), Vector3(0, 0, l / 2 - .3), Vector3.ONE, Vector3(PI / 2, 0, 0)); for k in 3: Make.add(n, Make.tube(.1, .1, .22, 14), Make.mat(c, .4, .2), Vector3(0, 0, .3 + k * .5), Vector3.ONE, Vector3(PI / 2, 0, 0))
	Make.add(n, Make.tube(.18, .5, .5), Make.mat(Color("#e8432f"), .35), Vector3(0, 0, l - .35), Vector3.ONE, Vector3(-PI / 2, 0, 0)); Make.add(n, Make.ring(.36, .54), Make.mat(Color("#b8301f"), .35), Vector3(0, 0, l - .1), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(n, Make.tube(.12, .42, .3), Make.mat(Color("#d8dde2"), .25, 0, .4), Vector3(0, 0, .1), Vector3.ONE, Vector3(-PI / 2, 0, 0)); return n

func view(dt: float) -> void:
	if not S.has("p"): return
	show_figs(dt); var t := Time.get_ticks_msec() / 1000.0; gift.visible = not S.i.is_empty(); if gift.visible: gift.position = S.i[0] + Vector3.UP * (1.2 + .15 * sin(t * 3)); gift.rotation = Vector3(-.6, t * 1.6, 0); gift.scale = Vector3.ONE * 1.5
	for i in ids:
		var a: Array = S.p[i]; var f: Fig = figs[i]; var fl: int = a[2]; var r: Array = rides[i]; var n: Node3D = r[0]; var z: float = kn("size"); bend[i] = maxf(0, bend[i] - dt * 3)
		if fl & FLY:
			n.visible = false; f.rotation.x += dt * 9 * minf(1, f.position.y); if a[0].y < .1: f.rotation.x = lerp_angle(f.rotation.x, 0, 1 - exp(-12 * dt)); f.mood = "stun"
			f.air = a[0].y > .1; continue
		var v: Vector3 = a[3]; var acc := dir(f.rotation.y).cross(Vector3.UP).dot(v); n.visible = f.visible; n.position = Vector3(f.position.x, 0, f.position.z); n.rotation = Vector3(0, f.rotation.y, clampf(acc * .02, -.2, .2)); n.scale = Vector3.ONE * z
		f.rotation.x = 0; f.rotation.z = n.rotation.z; f.position.y = .78 * z; f.air = false; f.vel = Vector3.ZERO; f.mood = "stun" if fl & STUN else "sit"; f.hands[1].position = Vector3(.42, .55, .45); f.hands[0].position = Vector3(-.1, .6, .7)
		if v.length() < 4 and not fl & DASH: f.feet[0].position.y = .1
		var l: Node3D = r[2]; var g := 1.5 if fl & BIG else 1.0; l.scale = l.scale.lerp(Vector3(g * 1.15, g * 1.15, g), 1 - exp(-10 * dt)); l.rotation = Vector3(sin(t * 7 + i) * .02 - bend[i] * .7, 0, 0); l.position.z = .2 + (.5 if fl & DASH else 0.0)
	for q in lost.keys(): var c: Array = lost[q]; c[2] += dt; c[0].position += c[1] * dt; c[1] *= exp(-1.2 * dt); c[0].rotation.y += dt * 9 * (1 - c[2] / 1.7); c[0].scale = Vector3.ONE * clampf((1.7 - c[2]) * 4, .01, 1); if c[2] > 1.65: c[0].queue_free(); lost.erase(q)
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	match n:
		"kick": FX.burst(self, a[1] + Vector3.UP * .2, Color("#e8d8b8"), 8, 5)
		"bonk": FX.burst(self, a[0] + Vector3.UP * .5, Color("#f6ead0"), 6, 5)
		"clash": FX.ring(self, a[0] + Vector3.UP * 1.2, 3.0, Color("#fff0b0"), .3); FX.burst(self, a[0] + Vector3.UP * 1.3, Color("#ffd84a"), 18, 9); FX.word(self, a[0], ["Clang!", "Klong!"], UI.CREAM)
		"off":
			bend[a[1]] = 1.0; var c := seat_(Game.me.color(a[0])); add_child(c); c.position = a[2] * Vector3(1, 0, 1); c.rotation.y = a[4]; lost[str(a[0], Time.get_ticks_msec())] = [c, a[3] * .4 + dir(figs[a[1]].rotation.y) * 4, 0.0]; Sfx.play("ouch"); FX.burst(self, a[2] + Vector3.UP, Game.me.color(a[0]), 10 + 8 * a[5], 8); FX.ring(self, a[2] + Vector3.UP * .6, 2.0 + a[5], Color("#fff4dc"), .3)
		"back": figs[a[0]].rotation = Vector3.ZERO; FX.burst(self, a[1] + Vector3.UP * .4, Game.me.color(a[0]).lightened(.3), 10, 6)
