extends Arena
# Ironing board. A living cushion wanders over it, whoever sits on it alone in the middle is king. A steam iron crosses now and then.
const X0 := -12.5; const NOSE := 6.0; const NX := 7.5; const HZ := 6.2      # the board: a box from X0 to NOSE, then half an ellipse
const HIGH := .55
var pts := {}
var back := {}                # seat -> seconds until he drops in again
var flat := {}                # seat -> seconds as thin as paper
var king := 0
var cu := {"p": Vector3.ZERO, "r": 3.0, "y": 0.0, "w": 0.0, "do": "rest", "t": 4.0, "to": Vector3.ZERO, "from": Vector3.ZERO}
var iron := {}                # {t (<0 warning), axis, at, dir}
var iron_in := 20.0
var reign := 0.0
var pillow: Node3D
var pad_n: Node3D
var crown: Node3D
var iron_n: Node3D
var lane: MeshInstance3D
var steam := 0.0
var drums: Array = []

static func on_board(p: Vector3, m := 0.0) -> bool:
	if p.x < NOSE: return p.x > X0 + m and absf(p.z) < HZ - m
	return Vector2((p.x - NOSE) / (NX - m), p.z / (HZ - m)).length() < 1.0
func size_now() -> float: return (2.45 + ids.size() * .1) * lerpf(1.12, .68, clampf(time / limit, 0, 1)) * lerpf(1.0, kn("size"), .5)
func setup() -> void:
	fence = false; circle_spawn(5.2); cu.r = size_now()
	for i in ids: pts[i] = 0.0
	put()
func put() -> void:
	S = {"c": [cu.p, cu.r, cu.y, cu.w], "k": king, "s": pts, "f": flat.keys(), "i": [iron.t, iron.axis, iron.at, iron.dir] if iron else []}; pack()
func on_cushion(p: Vector3) -> bool: return Vector2(p.x - cu.p.x, p.z - cu.p.z).length() < cu.r and cu.y < .1
func floor_at(p: Vector3) -> float: return (HIGH if on_cushion(p) else 0.0) if on_board(p) else -INF
func spot() -> Vector3:
	for k in 40:
		var q := Vector3(rng.randf_range(-9, 10), 0, rng.randf_range(-3.6, 3.6))
		if on_board(q, cu.r * .75) and q.distance_to(cu.p) > 5.5: return q
	return Vector3(-3, 0, 0)
func cushion(dt: float) -> void:
	cu.t -= dt; cu.r = move_toward(cu.r, size_now(), dt * .5); cu.w = 0.0
	match cu.do:
		"rest":
			if cu.t <= 0: cu.do = "stroll"; cu.t = rng.randf_range(4.5, 7); cu.to = spot()
		"stroll":
			var v := (1.1 + time * .028) * kn("speed"); var d: Vector3 = cu.to - cu.p; var s := d.limit_length(v * dt); cu.p += s
			for i in alive(): if not pl[i].air and on_cushion(pl[i].p): pl[i].p += s * .85       # passengers ride along
			if d.length() < .2: cu.to = spot()
			if cu.t <= 0: cu.do = "warn"; cu.t = 1.0; snd("buzz", 1.2)
		"warn":
			cu.w = 1.0 - cu.t
			if cu.t <= 0:
				for i in alive():
					if on_cushion(pl[i].p): var o: Vector3 = pl[i].p - cu.p; o.y = 0; push(i, o.normalized() * 9 + Vector3.UP * 9, .35)
				cu.do = "hop"; cu.t = .75; cu.from = cu.p; cu.to = spot(); snd("jump", .6); fx("burst", [cu.p + Vector3.UP * .4, Color("#fff4dc"), 16])
		"hop":
			var u: float = 1 - maxf(0, cu.t) / .75; cu.p = cu.from.lerp(cu.to, u); cu.y = sin(u * PI) * 4.5
			if cu.t <= 0:
				cu.y = 0.0; cu.p = cu.to; cu.do = "rest"; cu.t = rng.randf_range(2.5, 4.5); fx("shake", [.45]); snd("kick", .7); fx("burst", [cu.p + Vector3.UP * .3, Color("#fff4dc"), 20])
				for i in alive(): var o: Vector3 = pl[i].p - cu.p; o.y = 0; if o.length() < cu.r + .3: push(i, (o.normalized() if o.length() > .1 else Vector3.RIGHT) * 9 + Vector3.UP * 6, .4)
func ironing(dt: float) -> void:
	if iron.is_empty():
		iron_in -= dt
		if iron_in <= 0:
			var ax := rng.randi() % 3 == 0; iron = {"t": -1.5, "axis": 1 if ax else 0, "at": clampf(cu.p.x if ax else cu.p.z, -4.0 if not ax else -10.0, 4.0 if not ax else 9.0), "dir": 1 if rng.randf() < .5 else -1}; snd("whistle", .7)
		return
	var was: float = iron.t; iron.t += dt
	if was < 0 and iron.t >= 0: snd("whoosh", .6); fx("shake", [.3])
	if iron.t < 0: return
	var q := iron_pos(iron.t, iron.axis, iron.at, iron.dir)
	for i in alive():
		var o: Vector3 = pl[i].p - q; var along: float = o.z if iron.axis else o.x; var side: float = o.x if iron.axis else o.z
		if absf(along) < 2.3 and absf(side) < 1.75 and o.y < 1.8 and not flat.has(i) and pl[i].on:
			flat[i] = 1.5; pl[i].stun = 1.5; pl[i].v = Vector3.ZERO; pl[i].safe = 1.5; fx("act", [i, "hurt"]); fx("at", [pl[i].p, ["Pressed!", "Gebügelt!"], Color("#ff9fc6")]); snd("splash", .7); fx("shake", [.4])
	if iron.t > 1.9: iron = {}; iron_in = maxf(7.0, 14.0 - time * .08)
static func iron_pos(t: float, axis: int, at: float, dir: int) -> Vector3: var a := (-22.0 + t * 24.0) * dir; return Vector3(at, 0, a) if axis else Vector3(a, 0, at)
func tick(dt: float) -> void:
	cushion(dt); ironing(dt)
	for i in ids:
		var o: Dictionary = pl[i]
		if not o.on:
			back[i] -= dt
			if back[i] <= 0: o.on = true; o.p = Vector3(rng.randf_range(-8, 6), 9, rng.randf_range(-3, 3)); o.v = Vector3.ZERO; o.safe = 1.3; o.stun = 0.0
			continue
		if flat.has(i): flat[i] -= dt; if flat[i] <= 0: flat.erase(i); snd("pop", .8); o.v.y = 7; o.air = true
		walk(i, pad(i), dt, 7.2 if i != king else 6.4)
		if pad(i).hit[0]: for h: int in shove(i, 2.0, 13.5, .9, .3): pl[h].safe = .55
		if pad(i).hit[1]: dash(i, 15, 1.8)
		if o.p.y < -7: o.on = false; back[i] = 1.4; flat.erase(i); fx("burst", [Vector3(o.p.x, -3, o.p.z), Game.me.color(i), 18]); snd("splash", 1.2)
	bump()
	var best := 0; var bd := INF
	for i in alive():
		if (pl[i].stun > 0 or pl[i].air) and i != king or flat.has(i) or not on_cushion(pl[i].p): continue      # whoever wears it keeps it until he is off
		var d := Vector2(pl[i].p.x - cu.p.x, pl[i].p.z - cu.p.z).length() - (.8 if i == king else 0.0)
		if d < bd: bd = d; best = i
	if best != king:
		king = best; reign = 0.0
		if best: snd("ding", 1.1); fx("burst", [pl[best].p + Vector3.UP * 2.2, UI.GOLD, 8])
	if king:
		var twice := 2.0 if left() < 15 else 1.0; pts[king] += dt * twice; reign += dt * twice
		if reign >= 5: reign -= 5; fx("at", [pl[king].p, "+5", UI.GOLD]); snd("coin")
	if left() < 15 and left() + dt >= 15: fx("say", [["Double points!", "Doppelte Punkte!"], UI.GOLD]); snd("gong")
	put()
func rank() -> Array: return rank_by(func(i: int) -> int: return int(pts[i] * 10))
func chip(id: int) -> String: return "%d" % int(S.s[id]) if S.has("s") else ""
func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; p.move = Vector2.ZERO
	if not o.on or o.air and o.p.y > 2: return
	var skill_ := .6 + .3 * sin(id * 5.3)
	if iron and iron.t < .9:                                      # get out of the lane, most of the time
		var side: float = (o.p.x if iron.axis else o.p.z) - iron.at
		if absf(side) < 2.4 and fmod(id * .37 + floorf(iron_in * 7 + iron.at * 3), 1.0) < skill_:
			var s := signf(side + .01); var lim := 9.0 if iron.axis else 4.5; if absf((o.p.x if iron.axis else o.p.z) + s * 2) > lim: s = -s
			p.move = Vector2(s, 0) if iron.axis else Vector2(0, s); return
	var goal: Vector3 = cu.p
	if cu.do == "warn" and skill_ > .6 and king != id: goal = cu.p + (o.p - cu.p).normalized() * (cu.r + 1)
	if cu.do == "hop": goal = cu.to + (o.p - cu.to).normalized() * (cu.r + 1.2)
	if king != id: goal += Vector3(sin(time * 1.1 + id * 2), 0, cos(time * .9 + id)) * .7
	var d := go(id, p, goal, .35)
	var e := near(id)
	if e:
		var q: Vector3 = pl[e].p - o.p; q.y = 0
		if q.length() < 1.9 and (king == id or king == e or d < cu.r + 1):
			if rng.randf() < .25: p.move = Vector2(q.x, q.z).normalized()
			if rng.randf() < .05 + .05 * skill_: p.tap(0)
	if d > 3.5 and rng.randf() < .012 and on_board(o.p + Vector3(sin(o.f), 0, cos(o.f)) * 4): p.tap(1)
	if not on_board(o.p, 1.0): var c: Vector3 = Vector3(clampf(o.p.x, -9, 7), 0, 0) - o.p; p.move = Vector2(c.x, c.z).normalized()

# --- picture ---
func build() -> void:
	Make.world(self, Color("#5a86b8"), Color("#e8cfc4"), knob.has("dark")); camera(Vector3(.6, 21.5, 15.5), Vector3(.6, 0, .3), 41)
	var cloth := [Color("#8fb4c9"), Color("#c9d2cf")]; var rim := Color("#8d99a6")
	Make.box(self, Vector3(NOSE - X0 + .5, .7, HZ * 2 + .5), rim, Vector3((NOSE + X0) / 2 - .1, -.5, 0), .2); Make.add(self, Make.tube(1, 1, .7, 64), Make.mat(rim), Vector3(NOSE, -.5, 0), Vector3(NX + .25, 1, HZ + .25))
	for k in 6:                                                    # striped cover, cut to the shape of the board
		var w := (NOSE - X0) / 6; Make.box(self, Vector3(w + .01, .3, HZ * 2), cloth[k % 2], Vector3(X0 + w * (k + .5), -.15, 0), .02, .95)
	for k in 4: Make.add(self, Make.tube(1, 1, .3, 64), Make.mat(cloth[k % 2], .95), Vector3(NOSE, -.138 + k * .012, 0), Vector3(NX * (1 - k * .24), 1, HZ * (1 - k * .24)))
	for s: float in [-1, 1]: Make.add(self, Make.pill(.22, 17), Make.mat(Color("#d7dde2"), .3, 0, .5), Vector3(-3, -7, s * 2.5), Vector3.ONE, Vector3(0, 0, s * .9))
	laundry()
	pillow = Node3D.new(); add_child(pillow); pad_n = Node3D.new(); pillow.add_child(pad_n)
	var red := Color("#c22f52"); Make.add(pad_n, Make.round_box(Vector3(1.86, .62, 1.86), .3), Make.mat(red, .8), Vector3(0, .24, 0), Vector3.ONE); Make.add(pad_n, Make.ring(.62, .7), Make.mat(UI.GOLD), Vector3(0, .5, 0), Vector3(1, .5, 1))
	Make.add(pad_n, Make.ball(.1), Make.mat(UI.GOLD), Vector3(0, .54, 0), Vector3(1, .5, 1))
	for x: float in [-1, 1]:
		for z: float in [-1, 1]: Make.add(pad_n, Make.ball(.13), Make.mat(UI.GOLD), Vector3(x * .92, .24, z * .92)); Make.add(pad_n, Make.tube(.04, .13, .3), Make.mat(UI.GOLD), Vector3(x * 1.02, .14, z * 1.02), Vector3.ONE, Vector3(z * -1.1, 0, x * 1.1))
	for x: float in [-1, 1]: Make.add(pad_n, Make.ball(.12), Make.mat(Color.WHITE, .2), Vector3(x * .26, .32, .93), Vector3(1, 1.2, .5)); Make.add(pad_n, Make.ball(.06), Make.mat(Color("#1b1210"), .15), Vector3(x * .25, .31, .99), Vector3(1, 1.2, .5))
	crown = Node3D.new(); add_child(crown); Make.add(crown, Make.tube(.36, .32, .26), Make.mat(UI.GOLD, .25, .5), Vector3.ZERO)
	for k in 6: var a := k * TAU / 6; Make.add(crown, Make.tube(.0, .11, .3, 8), Make.mat(UI.GOLD, .25, .5), Vector3(cos(a) * .32, .26, sin(a) * .32)); Make.add(crown, Make.ball(.06), Make.mat(Color("#ee4b3a"), .2, .5), Vector3(cos(a) * .32, .43, sin(a) * .32))
	iron_n = Node3D.new(); add_child(iron_n); var body_ := Color("#e8e4da")
	Make.add(iron_n, Make.tube(1, 1, .3, 3), Make.mat(Color("#b9c4cc"), .2, 0, .7), Vector3(.5, .3, 0), Vector3(1.7, 1, 2.6), Vector3(0, PI / 2, 0)); Make.box(iron_n, Vector3(2.6, .3, 2.9), Color("#b9c4cc"), Vector3(-1.1, .3, 0), .12)
	Make.box(iron_n, Vector3(3.0, .9, 2.2), Color("#1f8a83"), Vector3(-.7, .9, 0), .4); Make.add(iron_n, Make.pill(.3, 2.8), Make.mat(body_), Vector3(-.8, 2.1, 0), Vector3.ONE, Vector3(0, 0, PI / 2 + .1)); Make.add(iron_n, Make.pill(.25, 1.2), Make.mat(body_), Vector3(.4, 1.6, 0)); Make.add(iron_n, Make.pill(.25, 1.2), Make.mat(body_), Vector3(-1.9, 1.6, 0)); Make.add(iron_n, Make.ball(.18), Make.mat(Color("#ff4a2a"), .3, 2.5), Vector3(.7, 1.4, 0))
	lane = Make.add(self, Make.round_box(Vector3(1, .04, 1), .01), Make.mat(Color(1, .32, .2, .5), .6, .4), Vector3.ZERO)
	make_figs()
func laundry() -> void:                                                # clothes line behind, piles and bottles around
	Make.add(self, Make.pill(.06, 44), Make.mat(Color("#efe6d2")), Vector3(0, 3.6, -11.5), Vector3.ONE, Vector3(0, 0, PI / 2)); var col := [Color("#c9563c"), Color("#d9a032"), Color("#3f8f86"), Color("#8a62b5"), Color("#4a7fc0"), Color("#c97a9a")]
	for k in 9:
		var x := -16.0 + k * 4.0; var c: Color = col[k % 6]; var h := Node3D.new(); h.position = Vector3(x, 3.5, -11.5); h.rotation.x = -.35; add_child(h); drums.append(h)
		match k % 3:
			0: Make.box(h, Vector3(1.9, 2.2, .2), c, Vector3(0, -1.2, 0), .1, .95); for s: float in [-1, 1]: Make.box(h, Vector3(.8, .9, .2), c, Vector3(s * 1.2, -.6, 0), .1, .95)
			1: for s: float in [-.5, .5]: Make.add(h, Make.pill(.28, 1.7), Make.mat(c, .95), Vector3(s, -.9, 0)); Make.add(h, Make.pill(.27, .9), Make.mat(c, .95), Vector3(s, -1.6, .25), Vector3.ONE, Vector3(1.2, 0, 0)); Make.box(h, Vector3(.6, .2, .6), Color("#efe6d2"), Vector3(s, -.15, 0), .05)
			2: Make.box(h, Vector3(2.4, 2.6, .12), c, Vector3(0, -1.3, 0), .05, .95); Make.box(h, Vector3(2.42, .3, .14), c.lightened(.35), Vector3(0, -2.1, 0), .04, .95)
		for s: float in [-.6, .6]: Make.box(h, Vector3(.14, .5, .22), Color("#d9a566"), Vector3(s, .1, 0), .04)
	var pile := Node3D.new(); pile.position = Vector3(-16.6, -1.5, -5); add_child(pile)
	for k in 5: Make.box(pile, Vector3(4 - k * .12, .7, 3.4), col[(k * 2) % 6], Vector3(sin(k * 2.0) * .15, k * .68, 0), .3, .95)
	var bk := Node3D.new(); bk.position = Vector3(17, -2.5, 5.2); add_child(bk); Make.add(bk, Make.tube(2.6, 2.1, 3.2, 32), Make.mat(Color("#e0b05a"), .7)); Make.add(bk, Make.ring(2.45, 2.8), Make.mat(Color("#c98d3a")), Vector3(0, 1.6, 0))
	for k in 6: Make.add(bk, Make.ball(1.0), Make.mat(col[k], .95), Vector3(cos(k * 1.1) * 1.2, 1.7 + (k % 2) * .3, sin(k * 1.1) * 1.2), Vector3(1.1, .7, 1))
	var bo := Node3D.new(); bo.position = Vector3(17.4, -1, -5.2); add_child(bo); Make.box(bo, Vector3(2, 3.6, 1.3), Color("#3a78c9"), Vector3.ZERO, .4); Make.add(bo, Make.tube(.45, .5, .8), Make.mat(Color("#ee6b4b")), Vector3(0, 2.1, 0)); Make.box(bo, Vector3(1.5, 1.6, .1), Color("#efe6d2"), Vector3(0, -.1, .65), .1); Make.add(bo, Make.ball(.42), Make.mat(Color("#7fd0ea")), Vector3(-.2, 0, .7), Vector3(1, 1, .3)); Make.add(bo, Make.ball(.25), Make.mat(Color("#7fd0ea")), Vector3(.35, .35, .7), Vector3(1, 1, .3))
func view(dt: float) -> void:
	show_figs(dt)
	if not S.has("c"): return
	var k := 1 - exp(-20 * dt); var c: Array = S.c; var v: Vector3 = c[0] - pillow.position; pillow.position = pillow.position.lerp(c[0] + Vector3.UP * c[2], k); var r: float = c[1]
	var wob: float = c[3]; pad_n.scale = pad_n.scale.lerp(Vector3(r * (1 + wob * .08), (1.0 - wob * .35 + sin(time * 34) * wob * .1) * (1.25 if c[2] > .3 else 1.0), r * (1 + wob * .08)), k)
	pad_n.rotation = Vector3(0, sin(time * 40) * .05 * wob, sin(time * 6) * .02 * clampf(v.length() * 20, 0, 1))
	var on: bool = S.k != 0 and figs.has(S.k); crown.visible = on
	if on: var f: Fig = figs[S.k]; crown.position = f.position + Vector3(0, (2.45 + sin(time * 5) * .08) * kn("size"), 0); crown.rotation.y += dt * 1.5; crown.scale = Vector3.ONE * kn("size") * 1.75
	for i in ids:
		var f: Fig = figs[i]; var fl: bool = i in S.f; f.scale = f.scale.lerp(Vector3(1.45, .1, 1.45) * kn("size") if fl else Vector3.ONE * kn("size"), 1 - exp(-(30 if fl else 12) * dt)); if f.tag: f.tag.position.y = 3.35 if i == S.k else 2.35
		if fl: f.visible = true
	iron_n.visible = false; lane.visible = false
	if S.i:
		var a: Array = S.i
		if a[0] < 0: lane.visible = fmod(-a[0], .3) < .2; lane.scale = Vector3(3.4, 1, 13) if a[1] else Vector3(27, 1, 3.4); lane.position = Vector3(a[2], .03, 0) if a[1] else Vector3(.5, .03, a[2])
		else:
			iron_n.visible = true; iron_n.position = iron_n.position.lerp(iron_pos(a[0], a[1], a[2], a[3]), 1 - exp(-40 * dt)) if a[0] > .1 else iron_pos(a[0], a[1], a[2], a[3]); iron_n.rotation.y = (-PI / 2 if a[1] else 0.0) + (PI if a[3] < 0 else 0.0); steam -= dt
			if steam <= 0: steam = .09; FX.burst(self, iron_n.position + Vector3.UP * .4, Color("#eef4f6"), 5, 4)
	for h in drums: h.rotation.z = sin(time * 1.4 + h.position.x) * .05
