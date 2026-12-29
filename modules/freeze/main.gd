extends Arena
var look := 0.0            # 0 away .. 1 watching
var ph := 0                # 0 away, 1 turning, 2 watching
var pt := 3.0
var pts := {}
var got := {}              # who carries what: 1 loaf, 3 golden loaf
var gold := 9.0            # seconds until the next golden loaf, below 0 it lies there
var loaf := {}
var glo: Node3D
var duck: Node3D
var beam: SpotLight3D
const X := 11.0            # bread
const HOME := -12.5
func setup() -> void:
	area = Rect2(-16, -8, 28.5, 16)
	for k in ids.size(): add_pl(ids[k], Vector3(-14.5, 0, (k - (ids.size() - 1) / 2.0) * 1.8), PI / 2); pts[ids[k]] = 0
	put()
func put() -> void: S = {"l": look, "s": pts, "c": got, "g": gold < 0}; pack()
func tick(dt: float) -> void:
	pt -= dt; gold -= dt; var u := clampf(time / limit, 0, 1)
	if pt <= 0:
		ph = (ph + 1) % 3
		match ph:
			0: pt = rng.randf_range(1.5, lerpf(3.8, 2.6, u))
			1: pt = rng.randf_range(lerpf(.6, .42, u), .75); snd("buzz", 1.6)
			2: pt = rng.randf_range(1.0, 2.1)
	look = move_toward(look, 1.0 if ph > 0 else 0.0, dt * (2.4 if ph else 4.0))
	for i in ids:
		var o: Dictionary = pl[i]; walk(i, pad(i), dt, 5.2 if got.has(i) else 6.2, 36)
		if pad(i).hit[0]: shove(i, 2.0, 11, 1.0)
		if ph == 2 and look >= 1 and Vector2(o.v.x, o.v.z).length() > .75 and o.safe <= 0 and o.p.x > HOME:
			fx("beam", [o.p]); snd("laser"); o.safe = 1.6; push(i, Vector3(-15, 9, 0), .9); fx("at", [o.p, ["Quack!", "Quak!"], UI.GOLD])
			if got.has(i): got.erase(i); o.carry = false; fx("burst", [o.p + Vector3.UP * 2, Color("#d99a4e"), 14])
		if o.p.x > X and not got.has(i): got[i] = 3 if gold < 0 else 1; o.carry = true; snd("pop"); if gold < 0: gold = rng.randf_range(7, 12); fx("at", [o.p, ["Golden loaf!", "Goldbrot!"], UI.GOLD]); snd("coin")
		if o.p.x < HOME and got.has(i): pts[i] += got[i]; fx("at", [o.p, "+%d" % got[i], Game.me.color(i).lightened(.35)]); fx("burst", [o.p + Vector3.UP, Game.me.color(i), 14]); snd("right"); got.erase(i); o.carry = false
	bump(); put()
func rank() -> Array: return rank_by(func(i: int) -> float: return pts[i] + (.5 if got.has(i) else 0.0))
func chip(id: int) -> String: return str(S.get("s", {}).get(id, 0))
func bot(id: int, p: Pad, _dt: float) -> void:
	var nerve: float = mem(id, "n", -1.0); var to := Vector3(HOME - 1.5 if got.has(id) else X + 1.0, 0, clampf(pl[id].p.z + sin(time * .7 + id) * 2, -7, 7))
	if ph == 0:
		if nerve < 0 or mem(id, "w", false): remember(id, "n", rng.randf_range(.1, .95)); remember(id, "w", false)
		go(id, p, to, .2); remember(id, "s", time)
	elif time - mem(id, "s", 0.0) > nerve * .8: p.move = Vector2.ZERO; remember(id, "w", true)
	var e := near(id); if ph > 0 and e and pl[e].p.distance_to(pl[id].p) < 1.8 and rng.randf() < .012: var d: Vector3 = pl[e].p - pl[id].p; p.aim = Vector2(d.x, d.z).normalized(); p.tap(0)
	else: p.aim = Vector2.ZERO
func bread(j: Junk, p: Vector3, c: Color, y := 0.0, s := 1.0) -> void: j.box(Vector3(1.5, .7, .85) * s, c, p, Vector3(0, y, 0), .3 * s); for k in 3: j.box(Vector3(.1, .08, .6) * s, c.lightened(.35), p + Vector3((k - 1) * .4, .34, 0).rotated(Vector3.UP, y) * s, Vector3(0, y + .4, 0), .03)
func build() -> void:
	Make.world(self, Color("#5fb6c9"), Color("#fff0c4"), false); camera(Vector3(2.6, 21.5, 19.4), Vector3(2.6, 0, -.6), 42); board(Vector3(30, 1, 17), Color("#86c46a"), Color("#8a5a35")); decor(Junk.PICNIC, Color("#b98a5a"), Rect2(-16, -9, 38, 18), -1.3, 6)
	var j := Junk.new(); for i in 7: j.box(Vector3(2, .02, 17), Color("#7bb95f"), Vector3(-11 + i * 4, .005, 0), Vector3.ZERO, .005)
	j.box(Vector3(2.6, .05, 17), Color("#d9b48a"), Vector3(-13.8, .02, 0), Vector3.ZERO, .01); j.box(Vector3(.3, .06, 17), Color.WHITE, Vector3(HOME, .03, 0), Vector3.ZERO, .01); j.box(Vector3(3.6, .06, 17), Color("#d9503a"), Vector3(12.9, .02, 0), Vector3.ZERO, .01); for k in 9: j.box(Vector3(3.6, .07, .7), Color("#f3e6d2"), Vector3(12.9, .02, -7.6 + k * 1.9), Vector3.ZERO, .01)
	for k in 9: bread(j, Vector3(13.4 + k % 2 * .5, .42, -7 + k * 1.75), Color("#cf8f45"), k * 1.3)
	j.bake(self, .8); var g := Junk.new(); bread(g, Vector3.ZERO, UI.GOLD, 0, 1.25); glo = g.bake(self, .25); glo.position = Vector3(12.2, .8, 0)
	duck = Node3D.new(); duck.position = Vector3(18.6, -1.2, 0); add_child(duck); var y := Make.mat(Color("#f7c325")); Make.add(duck, Make.ball(2.6), y, Vector3(0, 2.2, 0), Vector3(1, .85, 1.15)); Make.add(duck, Make.ball(1.75), y, Vector3(0, 5.4, .3)); Make.add(duck, Make.ball(.8), Make.mat(Color("#ff7a1f")), Vector3(0, 5.0, 2.0), Vector3(1.4, .45, 1.2))
	for x: float in [-.75, .75]: Make.add(duck, Make.ball(.5), Make.mat(Color.WHITE, .2), Vector3(x, 5.9, 1.6)); Make.add(duck, Make.ball(.27), Make.mat(Color("#1b1210"), .1), Vector3(x * .95, 5.9, 2.0))
	beam = SpotLight3D.new(); beam.position = Vector3(0, 6, 1.5); beam.rotation_degrees = Vector3(-14, 180, 0); beam.spot_range = 44; beam.spot_angle = 34; beam.light_color = Color("#ff5a3a"); beam.light_energy = 0; duck.add_child(beam); make_figs()
	for i in ids:
		var a := []
		for c: Color in [Color("#cf8f45"), UI.GOLD]: var q := Junk.new(); bread(q, Vector3(0, 2.4, 0), c); a.append(q.bake(figs[i], .5))
		loaf[i] = a
func view(dt: float) -> void:
	show_figs(dt); duck.rotation.y = PI / 2 - S.l * PI; duck.scale.y = 1 + sin(time * 5) * .02 * (1 - S.l); beam.light_energy = 22 if S.l >= .98 else 0.0
	glo.visible = S.g; glo.rotation.y += dt * 2; for i in ids: var c: int = S.c.get(i, 0); loaf[i][0].visible = c == 1; loaf[i][1].visible = c == 3
func on_fx(n: String, a: Array) -> void: super(n, a); if n == "beam": FX.boom(self, a[0] + Vector3.UP, 1.2)
