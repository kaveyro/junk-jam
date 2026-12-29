extends Slap
# From above. Rubber bands link neighbours in a ring; when somebody is gone the gap closes. The pizza loses its pieces from the outside.
const R0 := 3.0
const R1 := 6.2
const R2 := 9.4
const SEG := 8
const REST := 2.4
var pl := {}
var pts := {}
var wins := {}
var links: Array = []                         # [a, b, rod]
var tiles := PackedByteArray()                # 0 fine, 1 shaking, 2 gone; first the outer ring
var plan: Array = []
var next := 4.5
var mid := R0                                 # the middle melts at the very end
var warn: Array = []
var rt := -1.0
var rnd := 0
var done := 0.0
var order: Array = []
# picture
var slices: Array = []
var bands: Array = []
var drops: Array = []
var disc: Node3D

static func up3(p: Vector2, h := 0.0) -> Vector3: return Vector3(p.x, h, -p.y)
func rad() -> float: return .5 * clampf(kn("size"), .8, 1.35)
func tile_at(p: Vector2) -> int:              # -1 = middle, -2 = outside
	var r := p.length()
	if r < R0: return -1 if r < mid + .1 else -2
	if r > R2 + .25: return -2
	return int(fposmod(p.angle(), TAU) / TAU * SEG) % SEG + (0 if r > R1 else SEG)
func solid(p: Vector2) -> bool: var t := tile_at(p); return t == -1 or t >= 0 and tiles[t] < 2
func setup() -> void:
	limit = 110; phased = true
	for i in ids: pts[i] = 0; wins[i] = 0
	new_round()
func new_round() -> void:
	rnd += 1; rt = -1.0; done = 0.0; mid = R0; order = []; links.clear(); warn.clear(); next = 3.2; tiles.resize(SEG * 2); tiles.fill(0); start(0); ph.grav = Vector2.ZERO; ph.nap = false; plan = []
	for ring in 2:
		var a := range(ring * SEG, ring * SEG + SEG)
		while a: var k: int = a[rng.randi() % a.size()]; a.erase(k); plan.append(k)
	var s := ids.duplicate()
	for k in range(s.size() - 1, 0, -1): var r := rng.randi() % (k + 1); var x: int = s[k]; s[k] = s[r]; s[r] = x
	for k in s.size(): var a := TAU * k / s.size() + .3; pl[s[k]] = {"b": ph.body(Vector2.from_angle(a) * 5.0, [Phys.ball(rad())], {"dens": 1.0 / (rad() * rad() * PI), "fix": true, "re": .3, "ld": 0.0}), "on": true, "hang": 0.0, "f": 0.0, "grip": 1.0, "dig": false, "cd": 0.0, "stun": 0.0, "wait": 0.0, "mood": 0.0}
	for k in s.size(): if s.size() > 2 or k == 0: tie(s[k], s[(k + 1) % s.size()])
	K = {"round": rnd}; pack(); if rnd > 1: touch()
func tie(a: int, b: int) -> void: links.append([a, b, ph.rod(pl[a].b, pl[b].b, ph.pos[pl[a].b], ph.pos[pl[b].b], REST + .9 + maxf(0, 5 - ids.size()) * .4, true, .75, .25)])
func near(i: int) -> Array:
	var o := []
	for l in links:
		if l[0] == i: o.append(l[1])
		elif l[1] == i: o.append(l[0])
	return o

func tick(dt: float) -> void:
	dt *= sqrt(kn("speed")); rt += dt
	if rt > next and plan and done <= 0: next = rt + maxf(.5, 1.25 - rt * .05); var k: int = plan.pop_front(); tiles[k] = 1; warn.append([k, 1.3]); snd("tick", .6)
	if plan.is_empty() and warn.is_empty() and done <= 0: mid = maxf(.35, mid - .32 * dt)
	for w in warn.duplicate():
		w[1] -= dt
		if w[1] <= 0: tiles[w[0]] = 2; warn.erase(w); var a: float = (w[0] % SEG + .5) * TAU / SEG; fx("tile", [w[0]]); snd("crack", .8); fx("burst", [up3(Vector2.from_angle(a) * (7.8 if w[0] < SEG else 4.6), .3), Color("#e9b44c"), 14]); fx("shake", [.25])
	for i in ids:
		var o: Dictionary = pl[i]; if not o.on: continue
		var p := pad(i); var b: int = o.b; o.cd = maxf(0, o.cd - dt); o.stun = maxf(0, o.stun - dt); var able: bool = rt > 0 and o.stun <= 0 and o.hang <= 0
		var dig: bool = able and p.down(0) and o.grip > .02 and (o.dig or o.grip > .25)
		if dig and not o.dig: snd("squeak", .7); fx("burst", [up3(ph.pos[b], .2), Color("#e9b44c"), 6])
		o.dig = dig; o.grip = clampf(o.grip + (-.42 if dig else .3) * dt, 0, 1); ph.im[b] = .1 if dig else 1.0
		var want := Vector2(p.move.x, -p.move.y) * 6.6 * kn("speed") if able and not dig else Vector2.ZERO; var f := (46.0 if able else 6.0) * (4.0 if dig else 1.0) * (.35 if kn("fric") < 1 else 1.0)
		ph.vel[b] = ph.vel[b].move_toward(want, f * dt)
		if able and p.move.length() > .2: o.f = rotate_toward(o.f, atan2(p.move.x, p.move.y), 14 * dt)
		if able and p.hit[1] and o.cd <= 0:
			o.cd = 1.8; snd("boing", .8); fx("act", [i, "throw"])
			for q in near(i): var d := ph.pos[b] - ph.pos[pl[q].b]; var s := clampf(d.length() / 5, .5, 1.4); ph.vel[pl[q].b] += d.normalized() * 13.5 * s * (.3 if pl[q].dig else 1.0); pl[q].stun = maxf(pl[q].stun, .4); fx("act", [q, "hurt"]); fx("burst", [up3(ph.pos[pl[q].b], 1), Color.WHITE, 5])
		if not solid(ph.pos[b]):                              # dangles on the band and pulls
			if o.hang <= 0: snd("whistle", 1.4); fx("at", [up3(ph.pos[b], .8), ["Help!", "Hilfe!"], Game.me.color(i)])
			o.hang += dt; var hold := 0
			for q in near(i): if pl[q].hang <= 0: hold += 1; var d := ph.pos[b] - ph.pos[pl[q].b]; ph.vel[pl[q].b] += d.normalized() * 17 * dt * (.15 if pl[q].dig else 1.0)
			var out_ := ph.pos[b].normalized() if tile_at(ph.pos[b]) == -2 else Vector2.ZERO; ph.vel[b] += out_ * 9 * dt + Vector2(p.move.x, -p.move.y) * 7 * dt
			if o.hang > 2.4 or hold == 0 and o.hang > .35: out(i)
		elif o.hang > 0: o.hang = 0.0; o.stun = .25; snd("pop"); fx("at", [up3(ph.pos[b], .8), ["Phew!", "Puh!"], Game.me.color(i)])
	ph.step(dt)
	var a := ids.filter(func(i: int) -> bool: return pl[i].on)
	if (a.size() <= 1 or rt > 45) and done <= 0:
		done = 2.0
		if a.size() == 1: pts[a[0]] += ids.size(); wins[a[0]] += 1; order.append(a[0]); fx("say", [["%s holds on!" % Game.me.nm(a[0]), "%s hält sich!" % Game.me.nm(a[0])], Game.me.color(a[0])]); snd("right")
	if done > 0:
		done -= dt
		if done <= 0:
			if left() < 20 or rnd >= 6: over = true
			else: new_round(); snd("gong")
	pack()

func out(i: int) -> void:
	var o: Dictionary = pl[i]; o.on = false; pts[i] += order.size(); order.append(i); snd("splat", .8); fx("drop", [i, up3(ph.pos[o.b]), up3(ph.vel[o.b])]); var n := near(i)
	links = links.filter(func(l: Array) -> bool: return l[0] != i and l[1] != i); ph.drop(o.b)
	if n.size() == 2 and n[0] != n[1] and not n[1] in near(n[0]): tie(n[0], n[1])

func pack() -> void:
	S = {"d": pack_b(ids.map(func(i: int) -> int: return pl[i].b if pl[i].on else -1)), "v": ids.map(func(i: int) -> Array: var o: Dictionary = pl[i]; return [int(o.on) | int(o.dig) << 1 | int(o.stun > 0) << 2 | int(o.hang > 0) << 3, snappedf(o.f, .01), snappedf(o.grip, .01), ph.vel[o.b].snapped(Vector2.ONE * .1) if o.on else Vector2.ZERO]), "l": links.map(func(l: Array) -> Vector2i: return Vector2i(ids.find(l[0]), ids.find(l[1]))), "m": snappedf(mid, .01), "t": tiles.duplicate(), "pt": ids.map(func(i: int) -> int: return pts[i])}
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i] * 100 + wins[i])
func chip(id: int) -> String: return "%d" % S.pt[ids.find(id)] if S.has("pt") else ""

func edge_() -> float: return 8.5 if tiles.slice(0, SEG).has(0) else 5.4 if tiles.has(0) else mid
func bot(id: int, p: Pad, dt: float) -> void:
	var o: Dictionary = pl[id]; p.move = Vector2.ZERO
	if not o.on or rt < 0: p.press(0, false); return
	var q := ph.pos[o.b]; o.wait -= dt
	if o.wait < 0: o.wait = rng.randf_range(.25, .9); o["to"] = Vector2.from_angle(TAU * (ids.find(id) + rng.randf_range(-.6, .6)) / ids.size() + rt * .25) * rng.randf_range(.45, .95) * edge_() ; o.mood = rng.randf()
	var to: Vector2 = o.get("to", Vector2.ZERO); var n := near(id); var t := tile_at(q); var danger := q.length() > edge_() - .3 or t >= 0 and tiles[t] == 1
	if o.mood > .62 and n and not danger:                    # lean away from a neighbour who is near an edge
		var e: int = n[0]; if n.size() > 1 and ph.pos[pl[n[1]].b].length() > ph.pos[pl[e].b].length(): e = n[1]
		var r := ph.pos[pl[e].b]; to = q + (r.normalized() if r.length() > 2 else Vector2.from_angle(o.mood * 9)) * 3 if o.mood > .8 else q - (r - q).normalized() * 3
		to = to.limit_length(edge_() - .4)
	if danger or o.hang > 0: to = Vector2.ZERO
	var ahead := q + (to - q).limit_length(1.5)
	if not solid(ahead) and o.hang <= 0: to = Vector2.ZERO
	var d := to - q; p.move = Vector2(d.x, -d.y).normalized() if d.length() > .4 else Vector2.ZERO
	var drag := ph.vel[o.b].dot(q.normalized()); p.press(0, o.hang <= 0 and (drag > 2.5 and q.length() > 3.5 or n.any(func(i: int) -> bool: return pl[i].hang > 0 and q.length() > 4.0) and not danger))
	if o.cd <= 0 and n and rng.randf() < .03: for e: int in n: if ph.pos[pl[e].b].distance_to(q) > 1.6 and ph.pos[pl[e].b].length() > edge_() * .55: p.tap(1); break

# ---------------------------------------------------------------- picture
func slice_(k: int) -> Node3D:
	var j := Junk.new(); var g := RandomNumberGenerator.new(); g.seed = k + 5; var CH := Color("#f3c04f"); var DO := Color("#d8964a"); var a := (k % SEG) * TAU / SEG; var b := a + TAU / SEG; var r0 := R1 if k < SEG else R0; var r1 := R2 if k < SEG else R1
	if k < 0: a = 0; b = TAU; r0 = .05; r1 = R0
	var pad_ := .012 if k >= 0 else 0.0; j.part(wedge(r0, r1 - (.75 if k >= 0 and k < SEG else 0.0), a + pad_, b - pad_, .5, 24 if k < 0 else 7), CH, Vector3.ZERO); j.part(wedge(r0 + .02, r1 - .04, a + pad_, b - pad_, .5, 24 if k < 0 else 7), DO, Vector3(0, -.32, 0))
	if k >= 0 and k < SEG: for q in 7: var c := lerpf(a, b, (q + .5) / 7); j.ball(.62, DO.lightened(.08 * (q % 2)), Vector3(cos(c) * (R2 - .4), -.05, -sin(c) * (R2 - .4)), Vector3(1.05, .8, 1.05))
	for q in (5 if k < 0 else 3):
		var c := g.randf_range(a + .12, b - .12); var r := g.randf_range(r0 + .6, r1 - 1.2) if k >= 0 else [0.0, 2.1, 2.0, 2.2, 1.9][q] as float; if k < 0: c = q * 1.57
		var o := Vector3(cos(c) * r, .02, -sin(c) * r)
		match (q + absi(k)) % 3:
			0: j.tube(.62, .62, .1, Color("#c8392e"), o, Vector3.ZERO, 18); j.tube(.5, .5, .11, Color("#d9564a"), o, Vector3.ZERO, 18)
			1: j.box(Vector3(.5, .08, .26), Color("#4f9a4d"), o, Vector3(0, c * 3, 0), .04); j.box(Vector3(.4, .08, .22), Color("#5fae5a"), o + Vector3(.3, .03, .2), Vector3(0, c, 0), .04)
			2: j.part(Make.ring(.14, .32), Color("#3a3f35"), o, Vector3(1, .7, 1))
	return j.bake(self, .6)
func build() -> void:
	Make.world(self, Color("#c9513f"), Color("#f2d9a8"), dark(), Color("#fff1d6"), Vector3(-58, -32, 0), -9); camera(Vector3(0, 21.5, 15.2), Vector3(0, 0, .9), 40); disc = slice_(-1)
	for k in SEG * 2: slices.append(slice_(k))
	var j := Junk.new(); j.tube(.32, 2.4, 9, Color("#8a5535"), Vector3(0, -5.2, 0)); var g := RandomNumberGenerator.new(); g.seed = 4
	for q in 18: var a := q * TAU / 18; j.thing(["can", "jar", "mug", "plate", "egg", "pot"][q % 6], Vector3(cos(a) * (15.5 + q % 3 * 1.6), -8.9, sin(a) * (11.5 + q % 2 * 2)), a * 3, 1.0, q)
	j.bake(self, .7)
	for i in ids: var f := Fig.of(i); f.scale = Vector3.ONE * 1.25 * clampf(kn("size"), .8, 1.35); f.set_dark(dark()); add_child(f); figs[i] = f
	for k in ids.size(): bands.append(Make.add(self, Make.tube(.11, .11, 1, 8), Make.mat([Color("#35c8d8"), Color("#ff7fb6"), Color("#8fd14f"), Color("#ffe27a")][k % 4], .4)))
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	if n == "tile": var s: Node3D = slices[a[0]].duplicate(); slices[a[0]].visible = false; add_child(s); s.visible = true; drops.append([s, Vector3(0, -2, 0), Vector3(randf_range(-.4, .4), 0, randf_range(-.4, .4)), 1.6])
	if n == "drop": var f := Fig.of(a[0]); f.mood = "scared"; f.scale = Vector3.ONE * 1.15; add_child(f); f.position = a[1] + Vector3.DOWN * 1.2; drops.append([f, a[2] * .4, Vector3(3, 2, 5), 1.4])
func view(dt: float) -> void:
	for d in drops.duplicate():
		d[1].y -= 24 * dt; d[0].position += d[1] * dt; d[0].rotation += d[2] * dt; d[3] -= dt
		if d[3] <= 0: d[0].queue_free(); drops.erase(d)
	disc.scale = Vector3(S.m / R0, 1, S.m / R0)
	for k in SEG * 2: slices[k].visible = S.t[k] < 2; slices[k].position = Vector3(sin(time * 60 + k) * .06, sin(time * 47) * .05 - .08, 0) if S.t[k] == 1 else Vector3.ZERO
	for n in ids.size():
		var i: int = ids[n]; var f: Fig = figs[i]; var v: Array = S.v[n]; var on: bool = v[0] & 1; var q := up3(p_of(S.d, n), -1.35 if v[0] & 8 else 0.0); f.visible = on
		if not on: continue
		f.position = q if f.position.distance_to(q) > 5 else f.position.lerp(q, 1 - exp(-26 * dt)); f.vel = up3(v[3]) if not v[0] & 2 else Vector3.ZERO; f.air = v[0] & 8; f.rotation.y = lerp_angle(f.rotation.y, v[1], 1 - exp(-16 * dt))
		if Game.me.flow.phase == "play": f.mood = "scared" if v[0] & 8 else "stun" if v[0] & 4 else "aim" if v[0] & 2 else ""
		f.body.scale *= Vector3(1.12, .86, 1.12) if v[0] & 2 else Vector3.ONE
	for k in bands.size():
		var b: MeshInstance3D = bands[k]; b.visible = k < S.l.size()
		if not b.visible: continue
		var l: Vector2i = S.l[k]; var h := Vector3.UP * .75; var p: Vector3 = figs[ids[l.x]].position + h; var q: Vector3 = figs[ids[l.y]].position + h; var d := q - p; var n := d.length(); if n < .05: continue
		var y := d / n; var x := y.cross(Vector3.UP).normalized() if absf(y.y) < .99 else Vector3.RIGHT; var w := clampf(1.9 - n * .13, .45, 1.6); var wob := x * sin(time * 40 + k) * .02 * n; b.transform = Transform3D(Basis(x * w, y * n, x.cross(y) * w), (p + q) / 2 + wob)
