extends Slap
# Everyone has an own wobbly table and gets the same junk in the same order. All tables hang on one house, and the house shakes at the end.
const SHAKE := 12.0                           # seconds at the end
const FLAT := ["crate", "book", "sofa", "plank", "suitcase", "washer", "tv", "cake", "anvil", "toaster"]
const WILD := ["fridge", "piano", "cow", "duck", "toilet", "tub", "tire", "banana", "gnome", "cheese", "fish", "teapot", "cactus", "dumbbell", "melon", "bowling"]
var pl := {}
var house := 0
var own := {}                                 # slot -> player, -1 = pigeon
var bird := -1
var birds := [22.0, 42.0]
var bird_t := 0.0
var bird_on := 0
var alarm := false
var quake := 0.0
# picture
var riders := {}
var held := {}
var signs := {}
var tables := {}

func cap() -> int: return 15 if ids.size() <= 4 else 11
static func gap(n: int) -> float: return [0, 0, 8.5, 7.5, 6.6, 6.0, 5.5, 5.2, 5.0][n]
func tx(k: int) -> float: return (k - (ids.size() - 1) / 2.0) * gap(ids.size())
func wide() -> float: return 3.7

func setup() -> void:
	start(); ph.sub = 5; var q := []; var last := ""
	for i in 40:
		var k := last
		while k == last: k = FLAT[rng.randi() % FLAT.size()] if i % 3 != 2 else WILD[rng.randi() % WILD.size()]
		q.append(k); last = k
	K = {"q": q}
	house = ph.body(Vector2.ZERO, [Phys.box(.1, .1)], {"type": 1, "layer": 0, "mask": 0})
	for n in ids.size():
		var x := tx(n); var t := ph.body(Vector2(x, -.2), [Phys.box(wide(), .4)], {"dens": 4.0, "fr": .95, "layer": 1 << n, "mask": 1 << n, "bin": n})
		ph.pin(house, t, Vector2(x, -.2)); ph.twist(house, t, Phys.SPRING, 0, INF, 2.7, .6); ph.twist(house, t, Phys.LOW, -.3); ph.twist(house, t, Phys.HIGH, .3)
		pl[ids[n]] = {"n": n, "x": 0.0, "v": 0.0, "y": 4.0, "r": 0, "i": 0, "cd": .5 + n * .02, "t": t, "h": 0.0, "best": 0.0, "goal": null, "wait": rng.randf_range(.3, 1.0), "greed": rng.randf_range(4.5, 9.0), "err": rng.randf_range(.1, .42)}
	pack()

func size_() -> float: return 1.0 if kn("size") == 1 else 1.2 if kn("size") > 1 else .78
func tick(dt: float) -> void:
	var rest := left(); var shaking := rest < SHAKE
	if shaking and not alarm: alarm = true; fx("say", [["HANDS OFF! It's shaking!", "FINGER WEG! Es bebt!"], UI.ORANGE]); snd("drumroll")
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i); var h := 0.0; var cnt := 0
		for s in slots.size():
			if slots[s] < 0 or own.get(s) != i: continue
			var b: int = slots[s]; cnt += 1
			if ph.pos[b].y > -.2 and ph.vel[b].length() < 2.5 + 3.0 * float(shaking): h = maxf(h, ph.top(b))
		o.h = h; o.y = lerpf(o.y, maxf(4.0, h + 3.0) + (30.0 if shaking else 0.0), 1 - exp(-(1.2 if shaking else 3.0) * dt)); o.cd = maxf(0, o.cd - dt)
		o.v = move_toward(o.v, p.move.x * 5.5 * kn("speed"), dt * 40 * (.25 if kn("fric") < 1 else 1.0)); o.x = clampf(o.x + o.v * dt, -wide() * .5 - .5, wide() * .5 + .5)
		if absf(o.x) >= wide() * .5 + .5: o.v = 0.0
		if shaking: continue
		if p.hit[1]: o.r = (o.r + 1) % 8; snd("tick", 1.0 + o.r * .05)
		if p.hit[0] and o.cd <= 0 and cnt < cap():
			var k: String = K.q[o.i % 40]; var b := ph.body(Vector2(tx(o.n) + o.x, o.y - 1.3), Prop.shapes(k, size_()), Prop.opt(k, {"ang": o.r * PI / 4, "vel": Vector2(o.v * .35, -3), "ad": .6, "layer": 1 << o.n, "mask": 1 << o.n, "bin": o.n}))
			own[put(b, k)] = i; o.i += 1; o.cd = .8; o.r = 0; o.goal = null; snd("whoosh", 1.1); fx("act", [i, "throw"])
	pigeon(dt, shaking)
	if shaking:
		var u := 1 - rest / SHAKE; var w := 6 + u * 2.5; var a := (2.0 + 7.5 * u) / w if rest > .8 else 0.0; quake += w * dt; ph.vel[house] = Vector2(cos(quake) * a, 0); if fmod(time, .5) < dt: fx("shake", [.12 + .22 * u])
	var new := phys(dt); thuds(dt)
	for s in slots.size():
		if slots[s] >= 0 and ph.pos[slots[s]].y < -6.5:
			var q := ph.pos[slots[s]]; fx("burst", [v3(q + Vector2.UP * 3), Color("#e8d9bd"), 10]); snd("wood", rng.randf_range(.8, 1.2)); toss(s)
			if own.get(s) == -1: bird = -1
			own.erase(s)
	if new: pack()

func pigeon(dt: float, shaking: bool) -> void:        # sits down on the highest tower and hops
	if birds and time > birds[0] and not shaking:
		birds.pop_front(); var b := ids[0] as int
		for i in ids: if pl[i].h > pl[b].h: b = i
		if pl[b].h > 1.5: bird_on = b; bird_t = 9.0; var x: float = tx(pl[b].n) + rng.randf_range(-.6, .6); bird = put(ph.body(Vector2(x, pl[b].h + 6), Prop.shapes("pigeon"), Prop.opt("pigeon", {"dens": 1.1, "gs": .5, "ad": 4.0, "layer": 1 << pl[b].n, "mask": 1 << pl[b].n, "bin": pl[b].n})), "pigeon"); own[bird] = -1; fx("at", [Vector3(x, pl[b].h + 1.5, 1), ["A pigeon likes it here!", "Der Taube gefällt es hier!"], Game.me.color(b)]); snd("slide_down", 1.4)
	if bird < 0: return
	var b: int = slots[bird]; bird_t -= dt; ph.om[b] -= wrapf(ph.ang[b], -PI, PI) * 60 * dt
	if ph.gnd[b] >= 0 and fmod(bird_t, 1.4) < dt and bird_t > .5: ph.push(b, Vector2(rng.randf_range(-1.6, 1.6) + (tx(pl[bird_on].n) - ph.pos[b].x) * .9, 6.5) * ph.mass(b)); snd("squeak", 1.3)
	if bird_t < 0 or shaking: ph.gs[b] = -.8; ph.vel[b].x += 6 * dt; ph.wake(b)
	if ph.pos[b].y > 26: own.erase(bird); toss(bird); bird = -1

func pack() -> void:
	var d := {}
	for i in ids: var o: Dictionary = pl[i]; d[i] = [snappedf(o.x, .01), snappedf(o.y, .01), o.r, o.i % 40, snappedf(o.h, .01), snappedf(ph.ang[o.t], .001), o.cd <= .35]
	S["p"] = d; S["h"] = snappedf(ph.pos[house].x, .001); send_slots()

func rank() -> Array: return rank_by(func(i: int) -> float: return snappedf(pl[i].h, .05))
func chip(id: int) -> String: return "%.1f m" % (S.p[id][4] * .5) if S.has("p") else ""

func bot(id: int, p: Pad, dt: float) -> void:
	var o: Dictionary = pl[id]; p.move = Vector2.ZERO
	if left() < SHAKE or o.cd > 0: return
	if o.goal == null:
		var k: String = K.q[o.i % 40]; var tilt := ph.ang[o.t]; var r := 0
		if k in ["fridge", "gnome", "cactus", "toilet"] and rng.randf() < .3: r = 2
		if k == "melon" and rng.randf() < .3: r = 1
		o.goal = [clampf(tilt * 5 + rng.randfn(0, o.err), -1.3, 1.3), r]; o.wait = rng.randf_range(.4, 1.5)
		if o.h > o.greed and left() < 30: o.wait += rng.randf_range(1, 6)
	o.wait -= dt
	if o.r != o.goal[1] and rng.randf() < .1: p.tap(1)
	var d: float = o.goal[0] - o.x; p.move.x = clampf(d * 2.5, -1, 1) if absf(d) > .06 else 0.0
	if o.wait < 0 and absf(d) < .1 and absf(o.v) < 1 and o.r == o.goal[1]: p.tap(0)

# ---------------------------------------------------------------- picture
func build() -> void:
	Make.world(self, Color("#d98a3a"), Color("#f4d9a4"), dark(), Color("#fff1d6"), Vector3(-42, -28, 0), -18); room(Color("#e9b56a"), Color("#dc9a4c"), -7.0, -6.0, 3); cam_fit(4.0, 1.0)
	for n in ids.size():
		var i: int = ids[n]; var c := Game.me.color(i); var x := tx(n); tables[i] = slab(wide(), .4, 2.4, Vector3(x, 0, 0), Color("#b87a48"), c)
		var j := Junk.new(); j.tube(.1, .34, 5.6, Color("#7a4a2c"), Vector3(0, -3.2, 0)); j.ball(.34, c, Vector3(0, -.45, 0)); j.tube(1.1, 1.3, .4, Color("#7a4a2c"), Vector3(0, -6.0, 0)); j.box(Vector3(1.9, .85, .16), Color("#f4ead2"), Vector3(0, -1.35, .9), Vector3.ZERO, .06); j.box(Vector3(2.1, 1.05, .1), c, Vector3(0, -1.35, .84), Vector3.ZERO, .08)
		j.bake(self).position.x = x; signs[i] = Make.label(self, "0.0 m", Vector3(x, -1.38, 1.05), 62, UI.DARK, false); signs[i].outline_size = 0
		var r := Node3D.new(); add_child(r); riders[i] = r; var u := Junk.new(); u.tube(.75, .55, .22, c, Vector3(0, .1, 0)); u.tube(.05, .05, 1.0, Color("#a9b3ba"), Vector3(0, -.4, 0)); for s: float in [-1.0, 1.0]: u.tube(.05, .05, .9, Color("#a9b3ba"), Vector3(s * .8, .55, 0)); u.ball(.13, Color("#f2bd2c"), Vector3(s * .8, 1.05, 0)); u.box(Vector3(.3, .08, .1), Color("#a9b3ba"), Vector3(s * .72, .12, 0))
		u.bake(r); var f := Fig.of(i); f.position.y = .2; f.set_dark(dark()); r.add_child(f); figs[i] = f
		for s: float in [-1.0, 1.0]: var w := Make.box(r, Vector3(1.0, .05, .16), Color("#f4ead2"), Vector3(s * .8, 1.15, 0), .02); w.set_meta("w", true)
	var fl := Junk.new(); fl.box(Vector3(90, 1, 14), Color("#a5653a"), Vector3(0, -6.9, -1), Vector3.ZERO, .05); for q in 22: fl.box(Vector3(.06, .04, 14), Color("#84492a"), Vector3(-42 + q * 4, -6.39, -1), Vector3.ZERO, .01)
	fl.bake(self, .8)

var _top := 4.0
func cam_fit(t: float, k: float) -> void:
	_top = lerpf(_top, t, k); var w := (gap(ids.size()) * ids.size() + 1.5) / 2; var hi := _top + 1.6; var lo := -3.4; var tn := tan(deg_to_rad(17)); var h := maxf((hi - lo) / 2 / .93, w / 1.72)
	var c := Vector3(0, lo + h * .93, 0); var at := c + Vector3(0, 1.2, h / tn + 1.0)
	if not cam: camera(at, c, 34)
	_home = Transform3D(Basis(), at).looking_at(c)

func view(dt: float) -> void:
	var t := 4.0; show_slots(dt)
	for n in ids.size():
		var i: int = ids[n]; var a: Array = S.p[i]; var r: Node3D = riders[i]; var x := tx(n)
		r.position = r.position.lerp(Vector3(x + a[0], a[1], 0), 1 - exp(-30 * dt)); t = maxf(t, minf(a[1], a[4] + 3.2) + 2.7); r.rotation.z = lerp_angle(r.rotation.z, (r.position.x - x - a[0]) * .6, .2)
		for w in r.get_children(): if w.has_meta("w"): w.rotation.y = time * 22
		var f: Fig = figs[i]; f.rotation.y = 0; f.mood = "cheer" if Game.me.flow.phase == "play" and left() < SHAKE else ""
		var k: int = a[3]
		if not held.has(i) or held[i][0] != k:
			if held.has(i): held[i][1].queue_free()
			var m := Prop.node(K.q[k]); r.add_child(m); held[i] = [k, m]; m.scale = Vector3.ONE * .1; m.rotation.z = a[2] * PI / 4
		var m: Node3D = held[i][1]; m.visible = a[6]; m.position = Vector3(0, -1.5, 0); m.scale = m.scale.lerp(Vector3.ONE * size_(), 1 - exp(-14 * dt)); m.rotation.z = lerp_angle(m.rotation.z, a[2] * PI / 4 - r.rotation.z, 1 - exp(-22 * dt))
		var tb: Node3D = tables[i]; tb.rotation.z = lerp_angle(tb.rotation.z, a[5], 1 - exp(-30 * dt)); tb.position = Vector3(x + S.h, -.2, 0) + Vector3(0, .2, 0).rotated(Vector3.BACK, tb.rotation.z)
		signs[i].text = "%.1f m" % (a[4] * .5)
	cam_fit(t, 1 - exp(-1.5 * dt))
func picture(kind: String, _s: int) -> Node3D: var n := Prop.node(kind); n.scale = Vector3.ONE * (1.0 if kind == "pigeon" else size_()); return n
