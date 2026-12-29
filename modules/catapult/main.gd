extends Slap
# Volleys: everybody aims for a few seconds, then all spoons go off together and physics decides.
const AMMO := ["anvil", "duck", "melon", "tire", "piano", "cow"]
const TX := 11.0                              # middle of a table
const TW := 9.6
const SX := 19.6                              # shelves with the catapults
const AIM := 7.5
const FLY := 5.2
const V0 := 13.0
const V1 := 31.0
var pl := {}
var score := [0, 0]
var phase := "aim"
var t := AIM
var volley := 1
var wind := 0.0
var bit := {}                                 # slot -> {team, kind} of a castle, or {shot, team}
var bang := {}
# picture
var spoons := {}
var ammo_n := {}
var dots: MultiMesh
var fan: Node3D
var board_l: Array = []

func side(tm: int) -> float: return 1.0 if tm else -1.0
func seat_y(i: int) -> float: var a := ids.filter(func(x: int) -> bool: return team[x] == team[i]); return -1.2 + a.find(i) * 4.3 + (4.3 if a.size() == 1 else 0.0)
func mouth(i: int) -> Vector2: return Vector2(side(team[i]) * (SX - 1.0), seat_y(i) + 2.3)
func speed_(p: float) -> float: return lerpf(V0, V1, p)
func dir(i: int, a: float) -> Vector2: return Vector2(-side(team[i]) * cos(a), sin(a))
func big() -> int: return ids.size()

func setup() -> void:
	limit = 100; phased = true; start()
	for s: float in [-1.0, 1.0]: ph.body(Vector2(s * TX, -.4), [Phys.box(TW, .8)], {"type": 0, "fr": .9})
	for i in ids: pl[i] = {"a": .8, "p": .45, "k": rng.randi() % AMMO.size(), "ok": false, "goal": null, "err": rng.randf_range(.5, 1.4), "sh": 0.0}
	castle(0); castle(1)
	for k in 90: ph.step(1.0 / 60)
	K = {"score": score.duplicate(), "v": volley, "wind": 0.0}; pack()

func block(tm: int, kind: String, x: float, y: float, s := 1.0, o := {}) -> void: bit[put(ph.body(Vector2(side(tm) * TX + x * -side(tm), y), Prop.shapes(kind, s), Prop.opt(kind, {"dens": .8, "fr": .8, "re": 0.0}.merged(o, true))), kind)] = {"team": tm, "gnome": kind == "gnome"}
func castle(tm: int) -> void:                 # storeys of junk with planks between them, three gnomes live there
	var k0: String = ["crate", "washer"][rng.randi() % 2]; var h0 := 1.25 if k0 == "crate" else 1.45; var k1: String = ["crate", "tv", "toaster"][rng.randi() % 3]; var h1: float = {"crate": 1.25, "tv": 1.15, "toaster": .8}[k1]
	for x: float in [-3.0, 0.0, 3.0]: block(tm, k0, x, h0 / 2 + .01)
	for x: float in [-1.72, 1.72]: block(tm, "plank", x, h0 + .17)
	block(tm, "gnome", 1.5, .84); var y := h0 + .34
	for x: float in [-1.3, 1.3]: block(tm, k1, x, y + h1 / 2 + .01)
	block(tm, "plank", 0, y + h1 + .17); var g := h1 > .9 and rng.randf() < .5
	block(tm, "gnome", 0.0 if g else 2.7, y + .84) if h1 > 1.7 or not g else block(tm, "gnome", -2.7, y + .84)
	block(tm, "gnome", 0, y + h1 + .34 + .84)
	if big() > 3: block(tm, "suitcase", -.95, y + h1 + .34 + .62, .7); block(tm, "cake", .95, y + h1 + .34 + .5, .7)
	if big() > 5: block(tm, "book", -4.0, .22, .9); block(tm, "cactus", 4.2, .86, .9)

func tick(dt: float) -> void:
	dt *= kn("speed"); t -= dt
	for i in ids: pl[i].sh = maxf(0, pl[i].sh - dt * 2.2)
	if phase == "aim":
		for i in ids:
			var o: Dictionary = pl[i]; var p := pad(i)
			if not o.ok:
				o.a = clampf(o.a - p.move.y * dt * .95, -.15, 1.4); o.p = clampf(o.p + p.move.x * -side(team[i]) * dt * .55, 0, 1)
				if p.hit[1]: o.k = (o.k + 1) % AMMO.size(); snd("tick")
			if p.hit[0] and t < AIM - .5: o.ok = not o.ok; snd("ding" if o.ok else "tick", 1.2)
		if t > .8 and ids.all(func(i: int) -> bool: return pl[i].ok): t = .8
		if t <= 0: fire()
	elif t <= 0:
		if left() < 6: over = true; return
		phase = "aim"; t = AIM; volley += 1
		for i in ids: pl[i].ok = false; pl[i].goal = null; pl[i].k = rng.randi() % AMMO.size()
		if volley > 2: wind = rng.randf_range(-1, 1) * minf(6, volley * 1.2)
		ph.grav.x = wind; K.wind = wind; K.v = volley
		for s in slots.size(): if slots[s] >= 0 and bit[s].has("shot"): fx("burst", [v3(ph.pos[slots[s]], .5), Color("#e8d9bd"), 5]); toss(s); bit.erase(s)
		for tm in 2:
			if not bit.values().any(func(b: Dictionary) -> bool: return b.team == tm and b.get("gnome", false)):
				score[1 - tm] += 5; fx("say", [["Castle down! +5", "Burg gefallen! +5"], Game.TEAMS[1 - tm]]); snd("win")
				for s in slots.size(): if slots[s] >= 0 and bit[s].team == tm: toss(s); bit.erase(s)
				castle(tm)
		K.score = score.duplicate(); touch()
	ph.step(dt); thuds(dt, 3.5)
	for h: Array in ph.hits:                              # melons burst
		for b: int in [h[0], h[1]]: if bang.has(b): bang.erase(b); ph.blast(h[2], 4.2, 11); fx("boom", [v3(h[2], .5), 2.6]); fx("burst", [v3(h[2], .8), Color("#e8394a"), 22]); var s := slots.find(b); toss(s); bit.erase(s)
	for s in slots.size():
		if slots[s] < 0 or ph.pos[slots[s]].y > -6.4 and absf(ph.pos[slots[s]].x) < 30: continue
		var b: Dictionary = bit[s]; var q := ph.pos[slots[s]]; bang.erase(slots[s]); toss(s); bit.erase(s)
		if b.has("shot"): continue
		var n := 3 if b.gnome else 1; score[1 - b.team] += n; K.score = score.duplicate(); touch(); snd("coin" if n == 1 else "right"); snd("clang"); fx("at", [v3(Vector2(q.x, -5.4), 1), "+%d" % n, Game.TEAMS[1 - b.team]]); fx("burst", [v3(Vector2(q.x, -5.4), .6), Color("#e8d9bd"), 8])
	pack()

func fire() -> void:
	phase = "fly"; t = FLY; snd("boing", .8); fx("shake", [.3]); var cnt := [0, 0]
	for i in ids: cnt[team[i]] += 1
	for i in ids:
		var o: Dictionary = pl[i]; var k: String = AMMO[o.k]; o.sh = 1.0; fx("act", [i, "throw"]); var twice: bool = cnt[team[i]] < cnt[1 - team[i]] and i == ids.filter(func(x: int) -> bool: return team[x] == team[i])[0]
		for n in (3 if k == "duck" else 1) * (2 if twice else 1):
			var a: float = o.a + ([0.0, .07, -.07, .13, -.13, .2][n] as float); var m := {"anvil": 1.6, "duck": .9, "melon": .7, "tire": 1.4, "piano": .75, "cow": 1.0}[k] as float
			var b := ph.body(mouth(i) + dir(i, a) * .8, Prop.shapes(k), Prop.opt(k, {"dens": m, "vel": dir(i, a) * speed_(o.p) * (1 - n * .02), "om": rng.randf_range(-4, 4), "ld": 0.0, "layer": 2 << team[i], "mask": 1 | (4 >> team[i])})); bit[put(b, k)] = {"shot": i, "team": team[i], "gnome": false}
			if k == "melon": bang[b] = i

func pack() -> void:
	S = {"p": ids.map(func(i: int) -> Array: return [snappedf(pl[i].a, .001), snappedf(pl[i].p, .001), pl[i].k, int(pl[i].ok), snappedf(pl[i].sh, .01)]), "t": snappedf(t, .01), "ph": int(phase == "fly")}; send_slots()
func rank() -> Array: return rank_teams(score[0], score[1])
func chip(id: int) -> String: return "%d" % K.score[team[id]] if K.has("score") else ""

func bot(id: int, p: Pad, dt: float) -> void:
	var o: Dictionary = pl[id]; p.move = Vector2.ZERO
	if phase != "aim" or o.ok: return
	if o.goal == null:
		var foe := bit.keys().filter(func(s: int) -> bool: return bit[s].team != team[id] and not bit[s].has("shot")); if foe.is_empty(): return
		var gn := foe.filter(func(s: int) -> bool: return bit[s].gnome); var s: int = gn[rng.randi() % gn.size()] if gn and rng.randf() < .65 else foe[rng.randi() % foe.size()]
		var m := mouth(id); var q := ph.pos[slots[s]]; var g := -ph.grav.y; var a := rng.randf_range(.3, .95); var x := absf(q.x - m.x); var v := 20.0
		for n in 4: var c := cos(a); v = sqrt(g * x * x / maxf(1, 2 * c * c * (x * tan(a) - (q.y - m.y)))); var tm := x / maxf(4, v * c); x = absf(q.x - m.x) - .5 * wind * tm * tm * -side(team[id])
		o.goal = [a + rng.randfn(0, .02) * o.err, clampf((v - V0) / (V1 - V0) + rng.randfn(0, .035) * o.err, 0, 1)]; o["wait"] = rng.randf_range(.3, 1.6)
		if rng.randf() < .6: p.tap(1)
	var da: float = o.goal[0] - o.a; var dp: float = o.goal[1] - o.p
	p.move = Vector2(clampf(dp * 12, -1, 1) * -side(team[id]) if absf(dp) > .006 else 0.0, clampf(-da * 9, -1, 1) if absf(da) > .008 else 0.0)
	if p.move == Vector2.ZERO: o.wait -= dt; if o.wait < 0: p.tap(0)

# ---------------------------------------------------------------- picture
func build() -> void:
	Make.world(self, Color("#6a4fa8"), Color("#e8c8c0"), dark(), Color("#fff1d6"), Vector3(-44, -24, 0), -18); room(Color("#8f79c9"), Color("#7a63b8"), -7.2, -6.5, 21, ["die", "ball", "brick", "crayon", "books", "ring"], 40.0); camera(Vector3(0, 7.0, 40), Vector3(0, 5.2, 0), 35)
	for tm in 2:
		var s := side(tm); var c: Color = Game.TEAMS[tm]; slab(TW, .8, 4.0, Vector3(s * TX, 0, 0), Color("#b87a48"), c, 7.0)
		var j := Junk.new(); var w := Color("#9a6038"); var a := ids.filter(func(i: int) -> bool: return team[i] == tm); var top := 0.0
		for i: int in a: var y := seat_y(i); top = maxf(top, y); j.box(Vector3(5.0, .4, 3.4), w, Vector3(s * (SX + .6), y - .2, 0), Vector3.ZERO, .08); j.box(Vector3(5.1, .14, 3.5), c, Vector3(s * (SX + .6), y, 0), Vector3.ZERO, .05)
		for z: float in [-1.4, 1.4]: j.box(Vector3(.4, top + 7.5, .4), w.darkened(.25), Vector3(s * (SX + 2.8), (top - 7.5) / 2, z), Vector3.ZERO, .08); j.box(Vector3(.35, 6.4 + seat_y(a[0]) if a else 1.0, .35), w.darkened(.25), Vector3(s * (SX - 1.5), -6.9 + (6.4 + (seat_y(a[0]) if a else 0.0)) / 2, z), Vector3.ZERO, .06)
		j.bake(self, .7); board_l.append(Make.label(self, "0", Vector3(s * TX, -2.6, 2.4), 260, c, false))
	for i in ids:
		var s := side(team[i]); var y := seat_y(i); var f := Fig.of(i, team[i]); f.position = Vector3(s * (SX + 1.3), y, .5); f.rotation.y = -s * .9; f.scale = Vector3.ONE * 1.35; f.set_dark(dark()); add_child(f); figs[i] = f
		var foot := Junk.new(); foot.thing("spool", Vector3(0, 0, 0), 0.0, .72, i); foot.bake(self).position = Vector3(s * (SX - .9), y, 0)
		var n := Node3D.new(); n.position = Vector3(s * (SX - .9), y + 1.75, 0); n.scale.x = -s; add_child(n); var q := Junk.new(); q.box(Vector3(2.6, .18, .4), Color("#d8a05e"), Vector3(-.5, 0, 0), Vector3.ZERO, .07); q.ball(.75, Color("#d8a05e"), Vector3(1.1, .05, 0), Vector3(1.15, .3, 1)); q.ball(.6, Color("#b87f43"), Vector3(1.1, .16, 0), Vector3(1.15, .2, 1)); q.bake(n); spoons[i] = n
	dots = MultiMesh.new(); dots.transform_format = MultiMesh.TRANSFORM_3D; dots.use_colors = true; dots.mesh = Make.ball(.16); dots.instance_count = ids.size() * 12; var mi := MultiMeshInstance3D.new(); mi.multimesh = dots; var mt := StandardMaterial3D.new(); mt.vertex_color_use_as_albedo = true; mt.vertex_color_is_srgb = true; mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mi.material_override = mt; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	fan = Node3D.new(); fan.position = Vector3(0, -3.2, -1); add_child(fan); var st := Junk.new(); st.tube(.2, 1.3, .5, Color("#2a9d90"), Vector3(0, -3.6, 0)); st.tube(.16, .16, 3.2, Color("#a9b3ba"), Vector3(0, -2, 0)); st.ball(.45, Color("#2a9d90"), Vector3.ZERO); st.part(Make.ring(1.35, 1.5), Color("#a9b3ba"), Vector3(.35, 0, 0), Vector3.ONE, Vector3(0, 0, PI / 2)); st.bake(fan)
	var bl := Node3D.new(); bl.name = "blades"; bl.position.x = .4; fan.add_child(bl); var b := Junk.new(); for k in 4: b.box(Vector3(.08, 1.2, .5), Color("#f2b134"), Vector3(0, cos(k * PI / 2) * .65, sin(k * PI / 2) * .65), Vector3(k * PI / 2, .4, 0), .03)
	b.bake(bl)

func on_key(_n: String) -> void: for k in board_l.size(): board_l[k].text = str(K.score[k])
func view(dt: float) -> void:
	show_slots(dt); var w: float = K.wind; fan.scale = fan.scale.lerp(Vector3.ONE * (1.0 if w else .01), 1 - exp(-5 * dt)); fan.rotation.y = lerpf(fan.rotation.y, .5 if w > 0 else PI - .5, 1 - exp(-4 * dt)); fan.get_node("blades").rotation.x += dt * (4 + absf(w) * 5)
	for n in ids.size():
		var i: int = ids[n]; var a: Array = S.p[n]; var sp: Node3D = spoons[i]; var up := lerpf(-.35, 1.25, a[4]) if S.ph else -.35; sp.rotation.z = -side(team[i]) * lerp_angle(sp.rotation.z * -side(team[i]), up, 1 - exp(-30 * dt)); var f: Fig = figs[i]
		if Game.me.flow.phase == "play": f.mood = "cheer" if a[3] and not S.ph else "aim" if not S.ph else ""
		if not ammo_n.has(i) or ammo_n[i][0] != a[2]:
			if ammo_n.has(i): ammo_n[i][1].queue_free()
			var m := Prop.node(AMMO[a[2]]); add_child(m); ammo_n[i] = [a[2], m]; m.scale = Vector3.ONE * .2
		var an: Node3D = ammo_n[i][1]; an.visible = not S.ph; an.scale = an.scale.lerp(Vector3.ONE * .85, 1 - exp(-12 * dt)); an.position = v3(mouth(i) + Vector2(side(team[i]) * -.9, .1 + sin(time * 4 + i) * .06), 0)
		var v := dir(i, a[0]) * speed_(a[1]); var g := Vector2(w, -20 * kn("grav")); var c := Game.me.color(i)
		for k in 12: var q := .07 + k * .075; var p := mouth(i) + dir(i, a[0]) * .8 + v * q + g * q * q / 2; dots.set_instance_transform(n * 12 + k, Transform3D(Basis.from_scale(Vector3.ONE * ((1.5 - k * .08) if not S.ph else 0.0)), v3(p, .4))); dots.set_instance_color(n * 12 + k, c.lightened(.15 if k % 2 else .45))
	if Game.me.hud and Game.me.flow.phase == "play" and not S.ph and S.t < 3 and ceilf(S.t) != ceilf(S.t + dt): Sfx.play("tick")
