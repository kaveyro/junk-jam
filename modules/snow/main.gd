extends Arena
# goo: how sticky somebody is. Three = a marshmallow that slides about, frees itself after a while (faster with A) and can be kicked into the others.
const FULL := 3
var pts := {}
var goo := {}
var stuck := {}              # seat -> seconds left as a marshmallow
var roll := {}               # seat -> who kicked him
var ammo := {}
var charge := {}             # seat -> how far (0..1), missing = not aiming
var jumbo := {}              # seats with a giant one in hand
var ball: Array = []         # {n, a, to, t, len, by, big}
var ice: Array = []          # [n, pos, hp, fall height]
var gift: Array = []         # [pos] or empty
var gift_in := 9.0
var num := 0
# picture
var bn := {}
var icn := {}
var gn: Node3D
var mark := {}
var shell := {}
var dots := {}
var held := {}
var blob := {}

func setup() -> void:
	area = Rect2(-13, -7.5, 26, 15); circle_spawn(5.8)
	for i in ids: pts[i] = 0; goo[i] = 0; ammo[i] = 4.0
	for k in 9: cube(0)
	put()
func cube(h: float) -> void:
	for q in 40:
		var p := Vector3(rng.randf_range(-10.5, 10.5), 0, rng.randf_range(-5.2, 5.2))
		if ice.all(func(c: Array) -> bool: return c[1].distance_to(p) > 3.1) and pl.values().all(func(o: Dictionary) -> bool: return (o.p as Vector3).distance_to(p) > 2.0) and p.length() > 2.2: num += 1; ice.append([num, p, 3, h]); return
func put() -> void:
	S = {"b": ball.map(func(x: Dictionary) -> Array: return [x.n, spot(x), x.big]), "i": ice, "g": gift, "s": pts, "o": goo, "k": stuck.keys(), "a": ammo, "c": charge, "j": jumbo.keys()}; pack()
static func spot(x: Dictionary) -> Vector3: return (x.a as Vector3).lerp(x.to, x.t) + Vector3.UP * sin(minf(1, x.t) * PI) * (1.0 + (x.len as float) * 2.6)
func splat(i: int, by: int, much: int, v: Vector3) -> void:
	if stuck.has(i) or pl[i].safe > 0: return
	if by != i: pts[by] += 1 * twice(); fx("at", [pl[by].p, "+%d" % twice(), UI.GOLD])
	goo[i] += much; push(i, v * 6 + Vector3.UP * 3, .22); fx("goo", [i])
	if goo[i] >= FULL:
		goo[i] = 0; stuck[i] = 3.6; charge.erase(i); jumbo.erase(i); snd("pop", .5); fx("burst", [pl[i].p + Vector3.UP, Color("#ffeef2"), 26]); fx("shake", [.3]); fx("at", [pl[i].p, ["Mallowed!", "Eingemarshmallowt!"], Color("#ffd3e0")])
		if by != i: pts[by] += 2 * twice()
func twice() -> int: return 2 if left() < 20 else 1
func aim_dist(c: float, big: bool) -> float: return lerpf(3.0, 12.5 if not big else 10.0, c)
func toward(i: int, dist: float) -> Vector3:               # small help: if somebody stands about where the throw goes, aim at him
	var o: Dictionary = pl[i]; var d := Vector3(sin(o.f), 0, cos(o.f)); var q: Vector3 = o.p + d * dist; var bd := 1.9; var best := q
	for e in ids: if e != i and pl[e].on: var g: Vector3 = pl[e].p + pl[e].v * .25; g.y = 0; if g.distance_to(q) < bd: bd = g.distance_to(q); best = g
	return Vector3(clampf(best.x, -12.6, 12.6), 0, clampf(best.z, -7.2, 7.2))
func tick(dt: float) -> void:
	gift_in -= dt
	if gift.is_empty() and gift_in <= 0: gift = [Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-3.5, 3.5))]; snd("ding", .8); fx("burst", [gift[0] + Vector3.UP, Color("#ffd3e0"), 14])
	for c in ice: c[3] = maxf(0, c[3] - dt * 16)
	walls = ice.filter(func(c: Array) -> bool: return c[3] < 1).map(func(c: Array) -> Rect2: return Rect2(c[1].x - .95, c[1].z - .95, 1.9, 1.9))
	if ice.size() < 7 and rng.randf() < dt * .25: cube(12); if ice[-1][3] > 5: snd("whistle", 1.6)
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i)
		if stuck.has(i):
			stuck[i] -= dt; if p.hit[0]: stuck[i] -= .12; fx("wig", [i])
			var v: Vector3 = o.v; o.stun = .1; walk(i, p, dt); o.v.x = move_toward(v.x, 0, dt * 5 * kn("fric")); o.v.z = move_toward(v.z, 0, dt * 5 * kn("fric"))       # slides nicely
			if absf(o.p.x) > 12.3: o.v.x *= -.8
			if absf(o.p.z) > 6.8: o.v.z *= -.8
			if roll.has(i) and Vector2(v.x, v.z).length() > 5:
				for e in ids:
					if e == i or e == roll[i] or pl[e].safe > 0 or pl[e].p.distance_to(o.p) > 1.7: continue
					if not stuck.has(e): goo[e] = mini(goo[e] + 1, 2); pts[roll[i]] += 2 * twice(); fx("at", [pl[e].p, ["Strike!", "Alle neune!"], UI.GOLD]); snd("coin")
					push(e, v * .9 + Vector3.UP * 6, .8); pl[e].safe = 1.0 if not stuck.has(e) else .3; snd("hit"); fx("shake", [.35]); if stuck.has(e): roll[e] = roll[i]
			else: roll.erase(i)
			if stuck[i] <= 0: stuck.erase(i); roll.erase(i); o.safe = 1.4; o.v.y = 8; o.air = true; ammo[i] = 4.0; snd("pop"); fx("burst", [o.p + Vector3.UP, Color("#ffeef2"), 20])
			continue
		walk(i, p, dt, 6.9 - goo[i] * .7 - (1.6 if charge.has(i) else 0.0), 38); ammo[i] = minf(4, ammo[i] + dt * (1.1 if left() > 20 else 3.0))
		if o.stun > 0: charge.erase(i)
		elif p.down(0) and (ammo[i] >= 1 or i in jumbo): charge[i] = minf(1, charge.get(i, 0.0) + dt * 1.35 * kn("speed"))
		elif charge.has(i):
			var big: bool = jumbo.has(i); var to := toward(i, aim_dist(charge[i], big)); var l: float = .3 + to.distance_to(o.p) * .047; num += 1; ball.append({"n": num, "a": o.p + Vector3.UP * 1.2, "to": to, "t": 0.0, "len": l, "by": i, "big": big}); charge.erase(i); snd("whoosh", .7 if big else 1.2); fx("act", [i, "throw"])
			if big: jumbo.erase(i)
			else: ammo[i] -= 1
		if p.hit[1]:
			for e in shove(i, 2.0, 11, .7, .3):
				if stuck.has(e): pl[e].v = Vector3(sin(o.f), .15, cos(o.f)) * 19; roll[e] = i; stuck[e] = maxf(stuck[e], 1.5); snd("kick"); fx("shake", [.25])
		if p.hit[2] and mem(i, "d", 0.0) <= time: var c: float = o.cd; o.cd = 0; dash(i, 14, c); remember(i, "d", time + 1.5)
		if gift and gift[0].distance_to(o.p) < 1.5: gift = []; gift_in = 11; jumbo[i] = 1; snd("right"); fx("at", [o.p, ["Jumbo!", "Riesending!"], Color("#ffd3e0")])
	bump()
	for x in ball.duplicate():
		x.t += dt / x.len; var q := spot(x); var hit := false
		for c in ice.duplicate():
			if c[3] < 1 and q.y < 1.7 and absf(q.x - c[1].x) < 1.2 and absf(q.z - c[1].z) < 1.2 and x.t > .15:
				hit = true; c[2] -= 3 if x.big else 1; snd("crack", 1.2); fx("burst", [c[1] + Vector3.UP, Color("#bfe6f7"), 8])
				if c[2] <= 0: ice.erase(c); fx("burst", [c[1] + Vector3.UP * .6, Color("#8fd0ee"), 26]); snd("crack", .7)
				break
		if not hit: for e in ids: if e != x.by and pl[e].on and Vector2(pl[e].p.x - q.x, pl[e].p.z - q.z).length() < rad() + .35 and q.y < pl[e].p.y + 1.9 * kn("size"): hit = true; break
		if not hit and x.t < 1: continue
		ball.erase(x); var r := 2.9 if x.big else 1.25; fx("splat", [Vector3(q.x, maxf(.1, q.y), q.z), x.big]); snd("splash", .7 if x.big else 1.5)
		for e in ids: var d: Vector3 = pl[e].p - q; d.y = 0; if d.length() < r and (e != x.by or x.big): splat(e, x.by, 2 if x.big else 1, d.normalized() if d.length() > .3 else (x.to - x.a).normalized())
	if left() < 20 and left() + dt >= 20: fx("say", [["Blizzard! Double points!", "Schneesturm! Doppelte Punkte!"], Color("#ffd3e0")]); snd("whistle")
	put()
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return "%d" % S.s[id] if S.has("s") else ""
func bot(id: int, p: Pad, dt: float) -> void:
	var o: Dictionary = pl[id]; p.aim = Vector2.ZERO
	if stuck.has(id): p.press(0, false); if rng.randf() < .06: p.tap(0)
	if stuck.has(id): return
	var free_ := ids.filter(func(i: int) -> bool: return i != id and not stuck.has(i) and pl[i].safe <= 0); var rolls := ids.filter(func(i: int) -> bool: return i != id and stuck.has(i) and pl[i].v.length() < 6)
	var side := Vector3(sin(time * .8 + id * 2), 0, cos(time * .65 + id * 1.3))
	if gift and gift[0].distance_to(o.p) < 7: go(id, p, gift[0], .2)
	elif rolls and pl[near(id, rolls)].p.distance_to(o.p) < 5:              # line up behind the marshmallow and kick it into somebody
		var r: Vector3 = pl[near(id, rolls)].p; var e: int = near(id, free_) if free_ else 0; var way: Vector3 = (pl[e].p - r).normalized() if e else Vector3.RIGHT
		var behind := r - way * 1.5; var d := go(id, p, behind, .3)
		if d < .7: p.move = Vector2(way.x, way.z)
		if d < 1.0 and Vector3(sin(o.f), 0, cos(o.f)).dot((r - o.p).normalized()) > .7 and rng.randf() < .2: p.tap(1)
	else: go(id, p, side * Vector3(9, 0, 5), 1)
	if free_.is_empty(): p.press(0, false); return
	var t := near(id, free_); var q: Vector3 = pl[t].p + pl[t].v * .55 - o.p; q.y = 0; var w: float = mem(id, "w", 1.0) - dt; remember(id, "w", w)
	if charge.has(id):
		var a := q.normalized().rotated(Vector3.UP, mem(id, "err", 0.0)); p.aim = Vector2(a.x, a.z); if aim_dist(charge[id], jumbo.has(id)) > q.length() + mem(id, "off", 0.0) or charge[id] >= 1: p.press(0, false); remember(id, "w", rng.randf_range(.35, 1.3))
	elif w <= 0 and q.length() < 12: p.press(0); remember(id, "err", rng.randf_range(-.16, .16)); remember(id, "off", rng.randf_range(-1.6, 1.2))
	else: p.press(0, false)
	for x in ball: if x.by != id and (x.to as Vector3).distance_to(o.p) < 1.6 and x.t > .4 and rng.randf() < .03: p.tap(2)

# --- picture ---
func build() -> void:
	area = Rect2(-13, -7.5, 26, 15); Make.world(self, Color("#6fa8d0"), Color("#d8ecf5"), knob.has("dark"), Color("#eef6ff")); camera(Vector3(0, 21.5, 15), Vector3(0, 0, .5), 41)
	var j := Junk.new(); j.box(Vector3(28.6, 1.4, 17.6), Color("#5a87a8"), Vector3(0, -.9, 0), Vector3.ZERO, .4); j.box(Vector3(26.8, .4, 15.8), Color("#6c9fc2"), Vector3(0, -.2, 0), Vector3.ZERO, .15)
	var g := RandomNumberGenerator.new(); g.seed = 4
	for k in 26: j.tube(1, 1, .02, Color("#7fb2d0") if k % 2 else Color("#5f92b8"), Vector3(g.randf_range(-11.5, 11.5), .004 + k * .0006, g.randf_range(-6.4, 6.4)), Vector3.ZERO, 22)
	for k in 60: var a := g.randf() * TAU; var e := Vector2(cos(a) * 19, sin(a) * 12).clamp(Vector2(-13.7, -8.2), Vector2(13.7, 8.2)); j.ball(g.randf_range(.3, .75), Color("#eef6fa"), Vector3(e.x, -.1, e.y), Vector3(1.2, .6, 1.1))     # frost on the rim
	for s: float in [-1, 1]:
		for k in 12: j.box(Vector3(.35, .35, 24), Color("#dfe7ea"), Vector3(s * (16.0 + k * 1.1), -2.6, 0), Vector3.ZERO, .15)      # grid of the freezer
	pack_(j, Vector3(-17.6, -.6, -4.6), Vector3(4.4, 3.2, 5.4), Color("#4f9a5a"), Color("#e9e3c8"), .12); pack_(j, Vector3(17.8, -.9, -3.6), Vector3(4.6, 2.4, 6.4), Color("#d9603a"), Color("#f2cf7a"), -.1); pack_(j, Vector3(-5.2, -.6, -11.6), Vector3(7.4, 3.0, 2.6), Color("#3f6fb5"), Color("#e9eef2"), .03)
	j.tube(2.5, 2.1, 3.0, Color("#e58aa8"), Vector3(5.6, -.7, -11.6), Vector3.ZERO, 32); j.tube(2.65, 2.65, .5, Color("#f4e4d0"), Vector3(5.6, 1.0, -11.6), Vector3.ZERO, 32); j.ball(1.3, Color("#8a5236"), Vector3(5.6, 1.2, -11.4), Vector3(1.3, .5, 1.2))      # ice cream
	for k in 3: j.box(Vector3(1.5, .7, 3.4), [Color("#e8604a"), Color("#f2b134"), Color("#7ac05a")][k], Vector3(17.2 + k * .3, -1.4, 3.0 + k * 1.9), Vector3(0, 1.2 + k * .2, 0), .34); j.box(Vector3(.4, .2, 1.6), Color("#d9b27c"), Vector3(17.2 + k * .3, -1.4, 3.0 + k * 1.9) + Vector3(sin(1.2 + k * .2), 0, cos(1.2 + k * .2)) * -2.4, Vector3(0, 1.2 + k * .2, 0), .08)
	for k in 16: j.ball(.4, Color("#6fb04f"), Vector3(-17.6 + g.randf_range(-1.8, 1.8), -1.5, 2.4 + g.randf_range(-1.5, 3.4)))        # lost peas
	j.bake(self); make_figs()
	for i in ids:
		var c := Game.me.color(i); mark[i] = Make.add(self, Make.ring(.8, 1.0), Make.mat(c.lightened(.1), .4, .8), Vector3.ZERO, Vector3(1, .3, 1))
		var s := Node3D.new(); add_child(s); shell[i] = s; Make.add(s, Make.tube(1.0, 1.0, 1.5, 32), Make.mat(Color("#fbe8ec"), .95), Vector3(0, .85, 0)); Make.add(s, Make.ring(.55, 1.02), Make.mat(Color("#fbe8ec"), .95), Vector3(0, 1.55, 0), Vector3(1, .8, 1)); Make.add(s, Make.ring(.55, 1.02), Make.mat(Color("#fbe8ec"), .95), Vector3(0, .15, 0), Vector3(1, .8, 1)); Make.add(s, Make.ring(.96, 1.1), Make.mat(c), Vector3(0, .85, 0), Vector3(1, 1.6, 1))
		for x: float in [-.3, .3]: Make.add(s, Make.ball(.18), Make.mat(Color.WHITE, .2), Vector3(x, 1.15, .95), Vector3(1, 1.2, .5)); Make.add(s, Make.ball(.09), Make.mat(Color("#1b1210"), .2), Vector3(x * .9, 1.13, 1.04), Vector3(1, 1.2, .5))
		var n := Node3D.new(); n.position.y = 2.12; figs[i].add_child(n); var a := []; for k in 4: a.append(Make.add(n, Make.round_box(Vector3(.2, .2, .2), .08), Make.mat(Color("#fff3f5"), .8, .25), Vector3((k - 1.5) * .28, 0, 0)))
		dots[i] = [n, a]; held[i] = Make.add(figs[i], Make.round_box(Vector3(.5, .5, .5), .2), Make.mat(Color("#fff0f3"), .9), Vector3(.62, 1.5, -.1)); if figs[i].tag: figs[i].tag.position.y = 2.55
		var gl := []; for k in 5: gl.append(Make.add(figs[i], Make.ball(.24), Make.mat(Color("#fbe8ec"), .9), Vector3(cos(k * 1.9) * .38, .5 + k * .24, sin(k * 1.9) * .38), Vector3(1.2, .8, 1.2)))
		blob[i] = gl
	gn = Node3D.new(); add_child(gn); Make.add(gn, Make.round_box(Vector3(1.5, 1.3, 1.5), .5), Make.mat(Color("#ffc9d8"), .9, .1), Vector3(0, 1.1, 0)); Make.add(gn, Make.tube(1.3, 1.3, .05, 32), Make.mat(Color("#ff9fbb"), .5, .5), Vector3(0, .05, 0))
func pack_(j: Junk, p: Vector3, s: Vector3, c: Color, c2: Color, yaw: float) -> void: j.box(s, c, p, Vector3(0, yaw, 0), .2); j.box(Vector3(s.x * .8, .06, s.z * .5), c2, p + Vector3.UP * s.y * .5, Vector3(0, yaw, 0), .02); j.box(Vector3(s.x * .8, s.y * .5, .06), c2, p + Vector3(sin(yaw), 0, cos(yaw)) * s.z * .5, Vector3(0, yaw, 0), .02)
func cube_n(c: Array) -> Node3D:
	var n := Node3D.new(); n.position = c[1]; n.rotation.y = c[0] * 1.3; add_child(n); var m := Make.add(n, Make.round_box(Vector3(1.9, 1.6, 1.9), .22), Make.mat(Color(.3, .66, .88, .85), .05), Vector3(0, .8, 0)); m.name = "m"; Make.add(n, Make.round_box(Vector3(1.2, .9, 1.2), .3), Make.mat(Color("#8fcbe8"), .2), Vector3(0, .8, 0)); Make.add(n, Make.round_box(Vector3(1.7, .12, 1.7), .05), Make.mat(Color("#cfe9f4"), .8), Vector3(0, 1.62, 0))
	for k in 2: var q := Make.box(n, Vector3(.08, 1.3, .06), Color("#f8ffff"), Vector3([-.3, .4][k], .85, .95), .02); q.rotation.z = [.5, -.7][k]; q.name = "c%d" % k; Make.box(q, Vector3(.07, .6, .06), Color("#f8ffff"), Vector3(.2, .1, 0), .02).rotation.z = -1.1
	return n
func view(dt: float) -> void:
	show_figs(dt); if not S.has("o"): return
	var k := 1 - exp(-26 * dt)
	sync(bn, S.b, func(b: Array) -> Node3D: return Make.add(self, Make.round_box(Vector3.ONE * (.52 if not b[2] else 1.5), .2 if not b[2] else .5), Make.mat(Color("#fff0f3") if not b[2] else Color("#ffc9d8"), .9), b[1]))
	for b in S.b: bn[b[0]].position = bn[b[0]].position.lerp(b[1], .7); bn[b[0]].rotation += Vector3(9, 4, 0) * dt
	sync(icn, S.i, cube_n)
	for c in S.i: var n: Node3D = icn[c[0]]; n.position.y = c[3]; n.get_node("c0").visible = c[2] < 3; n.get_node("c1").visible = c[2] < 2; n.scale = n.scale.lerp(Vector3.ONE * [.6, .8, .9, 1.0][c[2]], k)
	gn.visible = not S.g.is_empty(); if S.g: gn.position = S.g[0]; gn.rotation.y += dt; gn.get_child(0).position.y = 1.2 + sin(time * 4) * .15
	for i in ids:
		var f: Fig = figs[i]; var st: bool = i in S.k; var s: Node3D = shell[i]; s.visible = st; var a: Array = S.p[i]
		if st: f.visible = false; s.position = s.position.lerp(a[0] + a[3] * .03, k) if s.position.distance_to(a[0]) < 3 else a[0]; var v: Vector3 = a[3]; s.rotation.y += dt * v.length() * .8; s.scale = s.scale.lerp(Vector3.ONE * kn("size"), 1 - exp(-9 * dt)); s.rotation.z = sin(time * 9 + i) * .06
		else: s.scale = Vector3(.5, .3, .5); s.rotation.y = 0
		for q in 4: dots[i][1][q].visible = S.a[i] >= q + 1; dots[i][0].global_rotation = Vector3.ZERO
		for q in 5: blob[i][q].visible = q < S.o[i] * 2.5
		var ch: float = S.c.get(i, -1.0); var bg: bool = i in S.j; mark[i].visible = ch >= 0; held[i].visible = ch >= 0 or bg; held[i].scale = Vector3.ONE * ((2.6 if bg else .8 + ch * .5) if ch >= 0 or bg else 1.0); held[i].position.y = 1.5 if not bg else 2.9; held[i].position.x = .62 if not bg else 0.0; dots[i][0].visible = not bg
		if ch >= 0: var d := Vector3(sin(a[1]), 0, cos(a[1])) * aim_dist(ch, bg); var q: Vector3 = a[0] + d; mark[i].position = Vector3(clampf(q.x, -12.6, 12.6), .05, clampf(q.z, -7.2, 7.2)); mark[i].scale = Vector3(1, .3, 1) * (2.8 if bg else 1.2)
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	match n:
		"splat":
			FX.burst(self, a[0], Color("#fff0f3") if not a[1] else Color("#ffc9d8"), 34 if a[1] else 12, 9 if a[1] else 5)
			if DisplayServer.get_name() != "headless": var q := Make.add(self, Make.tube(1, 1, .03, 20), Make.mat(Color("#f0cbd8") if a[1] else Color("#e6dfe8"), .95), Vector3(a[0].x, .03, a[0].z), Vector3.ONE * (2.2 if a[1] else .62)); var t := q.create_tween(); t.tween_interval(1.4); t.tween_property(q, "scale", Vector3(.01, 1, .01), .6); t.tween_callback(q.queue_free)
		"wig": shell[a[0]].scale = Vector3(1.2, .8, 1.2) * kn("size")
