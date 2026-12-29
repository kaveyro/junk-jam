extends Arena
# Crackers over cocoa. Several short rounds: whoever outlasts somebody gets a point for it. The fallen keep a tapping finger and crack tiles for the others.
const HOLD := 46                    # ticks from the first step until a tile drops
var n := 9
var st := PackedByteArray()        # 0 whole, 1..HOLD cracking, 200 gone
var cur := {}
var pts := {}
var last := {}                      # total time survived, breaks ties
var pause := 1.2
var rnd := 1
var tiles: Array = []
var marks := {}
const TINT := [Color("#e2c188"), Color("#d8ae6c"), Color("#cd9a58")]
func setup() -> void:
	n = 7 + ids.size() / 2; K = {"n": n}; fence = false; st.resize(n * n)
	for i in ids: pts[i] = 0; last[i] = 0.0
	fresh()
func fresh() -> void: st.fill(0); cur.clear(); circle_spawn(n * .66); pause = 1.2; put()
func put() -> void: S = {"t": st, "c": cur, "s": pts}; pack()
func at(p: Vector3) -> int: var x := floori(p.x / 2 + n / 2.0); var y := floori(p.z / 2 + n / 2.0); return y * n + x if x >= 0 and y >= 0 and x < n and y < n else -1
func floor_at(p: Vector3) -> float: var c := at(p); return 0.0 if c >= 0 and st[c] < 200 else -INF
func tick(dt: float) -> void:
	pause -= dt
	if pause > 0:
		if over_round() and pause < .1: rnd += 1; fresh(); fx("say", [["Round %d" % rnd, "Runde %d" % rnd]]); snd("whistle")
		put(); return
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i)
		if o.on:
			walk(i, p, dt, 7, 60, 11); last[i] += dt
			if p.hit[1]: shove(i, 2.0, 13)
			var c := at(o.p)
			if not o.air and c >= 0 and st[c] == 0: st[c] = 1; snd("tick", rng.randf_range(.6, .9))
			if o.p.y < -8: fall(i)
		else:
			cur[i] = (cur[i] + Vector3(p.move.x, 0, p.move.y) * 12 * dt).clamp(Vector3(-n, 0, -n), Vector3(n, 0, n)); o.cd -= dt; var c := at(cur[i])
			if p.hit[0] and o.cd <= 0 and c >= 0 and st[c] == 0: st[c] = HOLD / 2; o.cd = 2.5; snd("crack"); fx("wave", [cur[i], 1.6, Game.me.color(i)])
	bump()
	for c in st.size(): if st[c] > 0 and st[c] < 200: st[c] = st[c] + 1 if st[c] < HOLD else 200
	round_t += dt
	if round_t > 14 and int(round_t * 60) % maxi(8, 44 - int(round_t)) == 0: var c := rng.randi() % st.size(); if st[c] == 0: st[c] = 1
	if over_round():
		var a := alive(); pause = 2.0; round_t = 0
		if a: fx("say", [Game.me.nm(a[0]) + "!", Game.me.color(a[0])]); snd("win"); fx("burst", [pl[a[0]].p + Vector3.UP * 2, UI.GOLD, 24])
		if time > limit - 14: over = true
	put()
var round_t := 0.0
func over_round() -> bool: return alive().size() <= 1
func fall(i: int) -> void:
	pl[i].on = false; pl[i].cd = 1.5; cur[i] = Vector3(clampf(pl[i].p.x, -n, n), 0, clampf(pl[i].p.z, -n, n)); snd("splash"); fx("shake", [.3]); fx("burst", [Vector3(pl[i].p.x, -6, pl[i].p.z), Color("#6a3b26"), 26])
	for e in alive(): pts[e] += 1; fx("at", [pl[e].p, "+1", Game.me.color(e).lightened(.4)])
func rank() -> Array: return rank_by(func(i: int) -> float: return pts[i] * 1000 + snappedf(last[i], .5))
func chip(id: int) -> String: return str(S.get("s", {}).get(id, 0))
func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; if pause > 0: p.move = Vector2.ZERO; return
	if not o.on: go_cur(id, p); return
	if o.air and time < mem(id, "leap", 0.0): return
	var to: Vector3 = mem(id, "to", o.p); var tc := at(to)
	if time >= mem(id, "t", 0.0) or tc < 0 or st[tc] > 12:                      # look for a whole tile with whole neighbours that can be reached
		var best := -1e9; var me_ := at(o.p)
		for c in st.size():
			if st[c] > 0 or c == me_: continue
			var q := Vector3((c % n - (n - 1) / 2.0) * 2, 0, (c / n - (n - 1) / 2.0) * 2); var l: float = q.distance_to(o.p); if l > 6.5: continue
			var s := -l * .55 + rng.randf() * 1.6 - (2.5 if at(o.p.lerp(q, .5)) < 0 or st[at(o.p.lerp(q, .5))] > 30 else 0.0)
			for d: Vector3 in [Vector3(2, 0, 0), Vector3(-2, 0, 0), Vector3(0, 0, 2), Vector3(0, 0, -2)]: var e := at(q + d); if e >= 0 and st[e] == 0: s += .8
			if s > best: best = s; to = q
		remember(id, "to", to); remember(id, "t", time + rng.randf_range(.25, .8))
	go(id, p, to, .3); var c := at(o.p + Vector3(p.move.x, 0, p.move.y) * 1.0); var here := at(o.p)
	if not o.air and p.move and (c < 0 or st[c] > HOLD - 8) and (rng.randf() < .3 or here >= 0 and st[here] > HOLD - 8): p.tap(0); remember(id, "leap", time + .5)
	var e := near(id); p.aim = Vector2.ZERO
	if e and pl[e].p.distance_to(o.p) < 1.8 and rng.randf() < .03: p.aim = Vector2(pl[e].p.x - o.p.x, pl[e].p.z - o.p.z).normalized(); p.tap(1)
func go_cur(id: int, p: Pad) -> void: var e := near(id); p.move = Vector2.ZERO; if e: var d: Vector3 = pl[e].p + pl[e].v * .3 - cur[id]; p.move = Vector2(d.x, d.z).limit_length(1); if d.length() < 1.6 and rng.randf() < .04: p.tap(0)

func build() -> void:
	n = K.n; Make.world(self, Color("#c97840"), Color("#f0cf9a"), knob.has("dark")); camera(Vector3(0, n * 2.45, n * 1.72), Vector3(0, -1, .75), 40)
	for i in n * n: var t := Make.add(self, Make.round_box(Vector3(1.9, .5, 1.9), .14), Make.mat(TINT[(i % n + i / n) % 3], .7).duplicate(), home(i)); tiles.append(t)
	var cup := Junk.new(); cup.tube(n * 1.75, n * 1.6, 5.0, Color("#3d8f8a"), Vector3(0, -9.2, 0), Vector3.ZERO, 40); cup.tube(n * 1.68, n * 1.68, .1, Color("#6a3b26"), Vector3(0, -6.68, 0), Vector3.ZERO, 40); cup.part(Make.ring(n * 1.62, n * 1.78), Color("#efe6d2"), Vector3(0, -6.6, 0))
	var g := RandomNumberGenerator.new(); g.seed = 2
	for k in 15: var a := g.randf() * TAU; var r := g.randf_range(.5, 1.45) * n; cup.box(Vector3(2.2, 1.6, 2.2) * g.randf_range(.6, 1), [Color("#f0e8dc"), Color("#eab8c4")][k % 2], Vector3(cos(a) * r, -6.5, sin(a) * r), Vector3(g.randf() * .4, g.randf() * 3, 0), .5)
	cup.bake(self); decor(Junk.KITCHEN, Color("#a8653c"), Rect2(-n * 1.55, -n * 1.35, n * 3.1, n * 2.7), -11.5, 6, 1.7); make_figs()
	for i in ids: marks[i] = Make.add(self, Make.ring(.7, .95), Make.mat(Game.me.color(i), .3, .8), Vector3(0, .1, 0)); marks[i].visible = false
func home(i: int) -> Vector3: return Vector3((i % n - (n - 1) / 2.0) * 2, -.25, (i / n - (n - 1) / 2.0) * 2)
func view(dt: float) -> void:
	show_figs(dt)
	for i in tiles.size():
		var s: int = S.t[i]; var t: MeshInstance3D = tiles[i]; var h := home(i); var m: StandardMaterial3D = t.material_override; var base: Color = TINT[(i % n + i / n) % 3]
		if s == 0:
			if not t.visible: t.visible = true; t.position = h + Vector3.UP * 7; t.rotation = Vector3.ZERO
			if t.position != h: t.position = t.position.move_toward(h, dt * 26); t.rotation = Vector3.ZERO; m.albedo_color = base
		elif s < 200: var u := float(s) / HOLD; t.position = h + Vector3(randf_range(-.06, .06) * u, -.14 * u, randf_range(-.06, .06) * u); t.rotation = Vector3(randf_range(-.05, .05), 0, randf_range(-.05, .05)) * u; m.albedo_color = base.lerp(Color("#c4452a"), u * .85)
		elif t.visible: t.position.y -= (6 - t.position.y) * dt * 1.6; t.rotation.x += dt * 2; t.visible = t.position.y > -7.5
	for i in ids: marks[i].visible = S.c.has(i); if S.c.has(i): marks[i].position = marks[i].position.lerp(S.c[i] + Vector3.UP * .1, .3)
