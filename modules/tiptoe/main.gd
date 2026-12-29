extends Arena
# Grid of tiles from left to right, W wide and L long. S.t: 0 unknown, 1 just seen to hold (fades again), 2 fallen
const W := 7; const L := 12; const T := 2.1; const X0 := -L * T / 2
var safe := {}
var st := PackedByteArray()
var back_ := []              # time when a fallen tile returns
var done := []
var best := {}
var tiles := []
var known_ := {}             # what everybody could have seen so far
var bad_ := {}
func setup() -> void:
	area = Rect2(X0 - 4, -W * T / 2 - .5, L * T + 8, W * T + 1); fence = true; st.resize(W * L); back_.resize(W * L); back_.fill(0.0)
	var x := rng.randi_range(1, W - 2); var y := 0; var dir := 0; safe[Vector2i(x, 0)] = 1
	while y < L - 1:
		var r := rng.randf()
		if r < .5 or dir != 0 and rng.randf() < .3: y += 1; dir = 0
		else:
			var d := dir if dir else (1 if rng.randf() < .5 else -1)
			if x + d < 0 or x + d >= W: y += 1; dir = 0
			else: x += d; dir = d
		safe[Vector2i(x, y)] = 1
	for k in ids.size(): add_pl(ids[k], Vector3(X0 - 2.2, 0, (k - (ids.size() - 1) / 2.0) * 1.6), PI / 2); best[ids[k]] = 0
	S = {"t": st, "d": done}; pack()
func cell(p: Vector3) -> Vector2i: return Vector2i(floori(p.z / T + W / 2.0), floori((p.x - X0) / T))
func spot(c: Vector2i) -> Vector3: return Vector3(X0 + (c.y + .5) * T, 0, (c.x + .5 - W / 2.0) * T)
func floor_at(p: Vector3) -> float:
	var c := cell(p)
	if p.x < X0 or c.y >= L: return 0.0
	if c.x < 0 or c.x >= W: return -INF
	return -INF if st[c.y * W + c.x] == 2 else 0.0
func tick(dt: float) -> void:
	for k in W * L: if st[k] and time > back_[k]: st[k] = 0
	for i in ids:
		if i in done: continue
		var o: Dictionary = pl[i]; walk(i, pad(i), dt, 5.6, 60, 9.5)
		if pad(i).hit[1]: shove(i, 1.8, 11, .9, .4)
		var c := cell(o.p)
		if not o.air and o.p.x >= X0 and c.y < L and c.x >= 0 and c.x < W:
			var k := c.y * W + c.x
			if safe.has(c): best[i] = maxi(best[i], c.y + 1); known_[c] = 1; back_[k] = time + 4.5; if st[k] == 0: st[k] = 1; snd("ding", 1.0 + c.y * .05)
			if not safe.has(c): bad_[c] = 1; st[k] = 2; back_[k] = time + 5; o.air = true; snd("pop", .6); fx("burst", [o.p, Color("#e98aa0"), 8])
		if o.p.y < -8: o.p = Vector3(X0 - 2, 3, rng.randf_range(-4, 4)); o.v = Vector3.ZERO; o.safe = .6; fx("at", [o.p, ["Oops!", "Hoppla!"]]); snd("splash")
		if o.p.x > -X0 + .7: done.append(i); snd("right"); fx("say", ["%d. %s" % [done.size(), Game.me.nm(i)], Game.me.color(i)]); o.p.x += 1.6; fx("burst", [o.p + Vector3.UP, Game.me.color(i), 26]); o.v = Vector3.ZERO
	bump(); S.t = st; S.g = best; S.d = done; pack()
	if done.size() >= maxi(1, ids.size() - 1): over = true
func rank() -> Array:
	var g := done.map(func(i: int) -> Array: return [i]); var a := ids.filter(func(i: int) -> bool: return not i in done); var h := {}
	for i in a: h.get_or_add(best[i], []).append(i)
	var k := h.keys(); k.sort(); k.reverse(); return g + k.map(func(x: int) -> Array: return h[x])
func chip(id: int) -> String: return "%d." % (S.d.find(id) + 1) if S.has("d") and id in S.d else "%d/%d" % [S.g.get(id, 0), L] if S.has("g") else ""
func bot(id: int, p: Pad, _dt: float) -> void:             # knows only what everybody has seen, guesses the rest
	var o: Dictionary = pl[id]; var c := cell(o.p); p.move = Vector2.ZERO
	if o.air: p.move = mem(id, "mv", Vector2.ZERO); return
	if time < mem(id, "t", 0.0): return
	if o.p.x < X0 + .1:
		var s := range(W).filter(func(x: int) -> bool: return known_.has(Vector2i(x, 0))); var x: int = mem(id, "x", -1)
		if x < 0: x = s[0] if s and rng.randf() < .85 else rng.randi() % W; remember(id, "x", x); remember(id, "t", time + rng.randf_range(0, 1.2)); return
		if st[x] == 2 or bad_.has(Vector2i(x, 0)) and rng.randf() < .1: remember(id, "x", -1); return
		var tz := (x + .5 - W / 2.0) * T; p.move = Vector2(1 if absf(tz - o.p.z) < .35 else 0, clampf((tz - o.p.z) * 2, -1, 1)); remember(id, "to", null); return
	remember(id, "x", -1)
	if c.y >= L - 1 or c.y < 0: p.move = Vector2(1, 0); return
	var to: Variant = mem(id, "to")
	if to == null or to == c:
		var opt := []; var known := []
		for d: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var n := c + d
			if n.x < 0 or n.x >= W or n == mem(id, "from") or st[n.y * W + n.x] == 2: continue
			if st[n.y * W + n.x] == 1 or known_.has(n) and rng.randf() < .9: known.append(n)
			elif not bad_.has(n) or rng.randf() < .12: opt.append(n)
		var pool := known if known else opt
		if pool.is_empty(): remember(id, "from", null); return
		to = pool[0] if rng.randf() < .7 else pool[rng.randi() % pool.size()]; remember(id, "to", to); remember(id, "from", c); remember(id, "t", time + (.08 if known else rng.randf_range(.3, 1.3))); return
	if go(id, p, spot(to), .15) > T * 2.2: remember(id, "to", null)
	remember(id, "mv", p.move); var e := near(id); if e and pl[e].p.distance_to(o.p) < 1.6 and rng.randf() < .004: p.tap(1)
func build() -> void:
	area = Rect2(X0 - 4, -W * T / 2 - .5, L * T + 8, W * T + 1); Make.world(self, Color("#5a9f8a"), Color("#f7e9c8"), knob.has("dark")); camera(Vector3(0, 25.5, 17.5), Vector3(0, 0, -.6), 41); decor(Junk.DESK, Color("#8a5f78"), Rect2(X0 - 4.5, -W * T / 2 - 1, L * T + 9, W * T + 2), -5.5, 7, 1.2)
	for s: float in [-1.0, 1.0]: Make.box(self, Vector3(4, 5.4, W * T + 1), Color("#d9b27a") if s < 0 else Color("#7cc48f"), Vector3(s * (-X0 + 2.0), -2.7, 0), .2)
	var j := Junk.new(); for x in 28: j.box(Vector3(.55, .04, .55), Color.WHITE if (x + x / 14) % 2 else UI.DARK, Vector3(-X0 + .35 + x / 14 * .55, .02, -W * T / 2 + .55 + x % 14 * 1.06), Vector3.ZERO, .01)
	j.bake(self)
	for k in W * L: var b := Make.box(self, Vector3(T - .12, .4, T - .12), Color("#e4d2a8"), spot(Vector2i(k % W, k / W)) + Vector3.DOWN * .2, .1); b.material_override = b.material_override.duplicate(); tiles.append(b)
	make_figs()
func view(dt: float) -> void:
	show_figs(dt); var k := 1 - exp(-14 * dt)
	for i in W * L: var b: MeshInstance3D = tiles[i]; var s: int = S.t[i]; b.position.y = lerpf(b.position.y, -5.2 if s == 2 else -.2, k * (.3 if s == 2 else 1.0)); b.material_override.albedo_color = b.material_override.albedo_color.lerp(Color("#7fd6a0") if s == 1 else Color("#e98aa0") if s == 2 else Color("#e4d2a8"), k)
