extends Arena
var pts := {}
var c := Vector3.ZERO
var to := Vector3.ZERO
var left_ := 5.0
var half := 3.0
var frame: Node3D
var flash: OmniLight3D
var shots := 0
var album := 0
var twice := false
func setup() -> void:
	for i in ids: pts[i] = 0
	area = Rect2(-12, -8, 24, 16); circle_spawn(6); S = {"c": c, "h": half, "l": left_, "s": pts}; pack()
func tick(dt: float) -> void:
	for i in ids:
		walk(i, pad(i), dt, 7)
		if pad(i).hit[0]: shove(i, 2.0, 16)
		if pad(i).hit[1]: dash(i)
	bump(); left_ -= dt; c = c.move_toward(to, dt * (3.2 + time * .07) * kn("speed")); half = lerpf(2.2, 3.4, clampf(left_ / 4, 0, 1))
	if c.distance_to(to) < .1 and left_ > .8: to = Vector3(rng.randf_range(-8.5, 8.5), 0, rng.randf_range(-4.8, 4.8))
	var k := ceili(left_); if k < shots and k in [1, 2, 3]: snd("beep", 1.6 - k * .2); fx("at", [c, str(k), UI.GOLD])
	shots = k
	if not twice and time > limit - 17: twice = true; fx("say", [["Double points!", "Doppelte Punkte!"], UI.GOLD]); snd("gong")
	if left_ <= 0:
		var best := 0; var bd := INF; var v := 2 if twice else 1; var inp := []
		for i in ids:
			var d: Vector3 = (pl[i].p - c).abs()
			if maxf(d.x, d.z) < half + .2: pts[i] += v; inp.append([i, (pl[i].p.x - c.x) / half, (pl[i].p.z - c.z) / half]); fx("at", [pl[i].p, "+%d" % v, Game.me.color(i).lightened(.4)]); if d.length() < bd: bd = d.length(); best = i
		if best: pts[best] += v; fx("at", [pl[best].p + Vector3.UP, "★ +%d" % v, UI.GOLD]); snd("coin")
		fx("flash", [c, inp]); snd("ding"); snd("kick", 2.0); left_ = rng.randf_range(3.6, 5.2)
	S = {"c": c, "h": half, "l": left_, "s": pts}; pack()
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return str(S.get("s", {}).get(id, 0))
func bot(id: int, p: Pad, _dt: float) -> void:
	go(id, p, c + Vector3(sin(id * 7.0), 0, cos(id * 5.0)) * .9 + (to - c).limit_length(1.5), .4); var e := near(id)
	if e and pl[e].p.distance_to(pl[id].p) < 1.9 and left_ < 3.5 and rng.randf() < .035: var d: Vector3 = pl[e].p - pl[id].p; p.aim = Vector2(d.x, d.z).normalized(); p.tap(0)
	else: p.aim = Vector2.ZERO
	if pl[id].p.distance_to(c) > 6 and rng.randf() < .03: p.tap(1)
func build() -> void:
	Make.world(self, Color("#d95f8d"), Color("#ffd9c9"), false); camera(Vector3(0, 21, 14.5), Vector3(0, 0, .8), 39); checker(12, 8, 2, Color("#fbeed3"), Color("#f4cfc3")); board(Vector3(24, .6, 16), Color("#8c3f22"), Color("#5c2a3c"), -.32); decor(Junk.DESK, Color("#9a5a4a"), area, -1.3, 8); make_figs()
	frame = Node3D.new(); add_child(frame)
	var dk := Make.mat(Color("#7a2350"), .4, .25)
	for i in 4: var b := Node3D.new(); b.rotation.y = i * PI / 2; frame.add_child(b); Make.add(b, Make.round_box(Vector3(2.04, .1, .07), .02), dk, Vector3(0, .06, -1)); Make.add(b, Make.round_box(Vector3(.6, .2, .16), .04), Make.mat(UI.GOLD, .3, .6), Vector3(-.74, .1, -1)); Make.add(b, Make.round_box(Vector3(.16, .2, .6), .04), Make.mat(UI.GOLD, .3, .6), Vector3(-1, .1, -.74))
	var m := Make.mat(Color(1, .55, .75, .3)); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; Make.add(frame, Make.round_box(Vector3(2, .02, 2), .01), m, Vector3(0, .03, 0))
	Make.add(frame, Make.ring(.17, .23), dk, Vector3(0, .05, 0)); for a in 2: Make.add(frame, Make.round_box(Vector3(.3, .04, .05), .01), dk, Vector3(0, .05, 0), Vector3.ONE, Vector3(0, a * PI / 2, 0))
	flash = OmniLight3D.new(); flash.omni_range = 16; flash.light_energy = 0; add_child(flash)
func view(dt: float) -> void: show_figs(dt); frame.position = frame.position.lerp(S.c, 1 - exp(-14 * dt)); frame.scale = Vector3(S.h, 1, S.h) * (1 + maxf(0, 1 - S.l) * .06 * sin(time * 40)); flash.light_energy = maxf(0, flash.light_energy - dt * 60)
func on_fx(n_: String, a: Array) -> void:
	super(n_, a)
	if n_ != "flash": return
	flash.position = a[0] + Vector3.UP * 5; flash.light_energy = 14; FX.ring(self, a[0], 4.0, Color.WHITE, .3)
	var o := Node3D.new(); add_child(o); o.position = a[0] + Vector3.UP * 3; Make.box(o, Vector3(1.9, 2.2, .08), Color("#fbf6ea"), Vector3.ZERO, .03); Make.box(o, Vector3(1.6, 1.5, .02), Color("#e79ab8"), Vector3(0, .2, .05), .01)
	for q in a[1]: var c_: Color = Game.me.color(q[0]); Make.box(o, Vector3(.24, .3, .04), c_, Vector3(clampf(q[1], -.95, .95) * .66, .12 - q[2] * .5, .08), .06); Make.add(o, Make.ball(.13), Make.mat(c_.lightened(.3)), Vector3(clampf(q[1], -.95, .95) * .66, .38 - q[2] * .5, .09))
	var t := o.create_tween().set_parallel(); var k := album % 9; album += 1; t.tween_property(o, "position", Vector3(-10.4 + k * 2.6, .9, -9.0), .7).set_delay(.25).set_trans(Tween.TRANS_CUBIC); t.tween_property(o, "rotation", Vector3(-.45, 0, sin(k * 2.4) * .12), .7).set_delay(.25)      # the album stands at the back
