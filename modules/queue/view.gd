extends Node3D
# Booths next to each other, each with the same job in it. Reads only K and S. Inside a booth x runs from -1 to 1 and y from -.7 to .7 (times U).
const Junk := preload("res://kits/junk.gd")
const M := preload("res://modules/queue/main.gd")
const U := Vector2(1.75, 1.6)
const SOCKS := [Color("#d9503a"), Color("#4a7fc0"), Color("#e8ac34"), Color("#5da856"), Color("#8c5bb0")]
var m: Module
var booth := {}                # seat -> {o, g group of the job, n parts, lamp, back}
var title: Label3D; var bar: MeshInstance3D; var tag: Label3D
var shown := ""; var lt := 0.0; var last := -1.0

func start() -> void:
	var ids: Array = m.K.ids; var c := ids.size(); var rows := 1 if c <= 3 else 2; var cols := ceili(c / float(rows)); var W := 4.9; var H := 4.25
	Make.world(self, Color("#5d6f9a"), Color("#e8b98a"), m.knob.has("dark"), Color("#fff1d6"), Vector3(-38, -22, 0)); var hh := rows * H + (3.6 if c == 4 else 2.5); var ww := maxf(cols * W + 1.6, 10); var dist := maxf(hh / 2 / tan(deg_to_rad(16)), ww / 2 / tan(deg_to_rad(16)) / 1.7778) + 1.5
	var up := 1.35 if c == 4 else .9; m.camera(Vector3(0, up + dist * .05, dist), Vector3(0, up, 0), 32); var j := Junk.new(); var vw := dist * tan(deg_to_rad(16)) * 1.7778 + 4
	for k in 30: j.box(Vector3(1.96, 26, .3), Color("#6e8a86") if k % 2 else Color("#7d9a92"), Vector3((k - 14.5) * 2, 0, -3.6), Vector3.ZERO, .04)
	j.box(Vector3(60, .7, 3.5), Color("#8a5a38"), Vector3(0, -rows * H / 2 - .35, -.6), Vector3.ZERO, .1)
	for s: float in [-1.0, 1.0]: for k in 3: if cols * W / 2 + 1.8 + k * 2.6 < vw + 2: j.thing(["mug", "books", "bulb", "pot", "can", "ball"][k + (3 if s > 0 else 0)], Vector3(s * (cols * W / 2 + 1.8 + k * 2.6), -rows * H / 2, -.8), k, .95, k + 2)
	j.bake(self); var ty := rows * H / 2 + 1.0
	var sg := Junk.new(); sg.box(Vector3(12.6, 1.35, .3), Color("#2b1d18"), Vector3(0, ty, .2), Vector3.ZERO, .3); sg.box(Vector3(12.95, 1.7, .2), Color("#f2b134"), Vector3(0, ty, .08), Vector3.ZERO, .35); sg.bake(self)
	title = Make.label(self, "", Vector3(0, ty + .13, .45), 78, UI.CREAM, false); title.outline_size = 0; bar = Make.box(self, Vector3(11.8, .16, .1), Color("#f2b134"), Vector3(0, ty - .5, .4), .05); tag = Make.label(self, "", Vector3(-5.6, ty + .42, .45), 26, UI.GOLD, false); tag.outline_size = 0
	for k in c:
		var i: int = ids[k]; var row := k / cols; var inrow := mini(cols, c - row * cols); var o := Node3D.new(); add_child(o); o.position = Vector3((k % cols - (inrow - 1) / 2.0) * W, (rows - 1) / 2.0 * H - row * H, 0); var col := Game.me.color(i); var b := Junk.new()
		b.box(Vector3(4.5, 3.7, .2), Color("#f1e2c0"), Vector3(0, 0, -1.2), Vector3.ZERO, .05); for x in 8: b.box(Vector3(.26, 3.6, .04), Color("#e8d2a4"), Vector3((x - 3.5) * .56, 0, -1.09), Vector3.ZERO, .01)
		b.box(Vector3(4.6, .3, 2.0), col, Vector3(0, 1.85, -.3), Vector3.ZERO, .1); b.box(Vector3(4.6, .3, 2.0), col.darkened(.15), Vector3(0, -1.85, -.3), Vector3.ZERO, .1); for s: float in [-1.0, 1.0]: b.box(Vector3(.3, 3.9, 2.0), col, Vector3(s * 2.25, 0, -.3), Vector3.ZERO, .1)
		b.bake(self).reparent(o, false); var f := Fig.of(i); f.scale = Vector3.ONE * .8; f.position = Vector3(-1.72, -1.7, .35); f.rotation.y = .35; f.set_dark(m.knob.has("dark")); o.add_child(f); m.figs[i] = f; if f.tag: f.tag.position = Vector3(.35, -.12, 1.0); f.tag.pixel_size = .011
		var lamp := Make.add(o, Make.ball(.24), Make.mat(Color("#8a7d6a"), .3).duplicate(), Vector3(1.95, 1.86, .75)); booth[i] = {"o": o, "g": null, "n": {}, "lamp": lamp, "pos": o.position}
	key_()

func part(j: Junk, g: Node3D, pos := Vector3.ZERO) -> Node3D: var o := Node3D.new(); g.add_child(o); o.position = pos; var b := j.bake(self, .4); b.reparent(o, false); return o
func key_() -> void:                             # new job: build it once per booth
	shown = "%d" % m.K.n; var r: int = m.K.r
	for i in booth:
		var q: Dictionary = booth[i]; if q.g: q.g.queue_free()
		var g := Node3D.new(); q.o.add_child(g); q.g = g; var n := {}; q.n = n; var c := Game.me.color(i); var j: Junk
		match m.K.j:
			"fly":
				j = Junk.new()
				j.ball(.17, Color("#33303c"), Vector3.ZERO, Vector3(1.3, 1, 1)); j.ball(.13, Color("#33303c"), Vector3(.2, .04, 0)); for s: float in [-1.0, 1.0]: j.ball(.07, Color("#d9503a"), Vector3(.26, .09, s * .08))
				n.fly = part(j, g)
				j = Junk.new()
				for s: float in [-1.0, 1.0]: j.ball(.17, Color("#dfeef4"), Vector3(-.06, .18, s * .1), Vector3(.6, 1.1, .25))
				n.wing = part(j, n.fly)
				j = Junk.new()
				j.box(Vector3(.8, .8, .07), c, Vector3.ZERO, Vector3.ZERO, .1); for k in 3: j.box(Vector3(.62, .06, .09), c.lightened(.45), Vector3(0, (k - 1) * .22, 0), Vector3.ZERO, .02); j.box(Vector3(.06, .62, .09), c.lightened(.45), Vector3((k - 1) * .22, 0, 0), Vector3.ZERO, .02)
				j.box(Vector3(.09, 1.3, .07), Color("#3a2a24"), Vector3(0, -1.0, 0), Vector3.ZERO, .03)
				n.bat = part(j, g)
			"plug":
				j = Junk.new()
				j.box(Vector3(.35, 1.0, .9), Junk.WHITE, Vector3(.28, 0, 0), Vector3.ZERO, .12); j.box(Vector3(.1, .62, .62), Color("#d8ccb4"), Vector3(.1, 0, 0), Vector3.ZERO, .05); for s: float in [-.13, .13]: j.box(Vector3(.06, .1, .12), Junk.DARK, Vector3(.05, s, .28), Vector3.ZERO, .02)
				n.sock = part(j, g)
				j = Junk.new()
				j.box(Vector3(.6, .55, .5), c, Vector3(-.5, 0, 0), Vector3.ZERO, .15); for s: float in [-.13, .13]: j.box(Vector3(.36, .09, .1), Color("#c3c8d2"), Vector3(-.05, s, .1), Vector3.ZERO, .03)
				j.tube(.09, .09, .8, Color("#3a2a24"), Vector3(-1.1, -.04, 0), Vector3(0, 0, PI / 2 - .1))
				n.plug = part(j, g)
			"toast":
				j = Junk.new()
				j.box(Vector3(.75, .75, .2), Color("#c98a45"), Vector3.ZERO, Vector3.ZERO, .1); j.box(Vector3(.58, .58, .23), Color("#f0cf94"), Vector3.ZERO, Vector3.ZERO, .08); for s: float in [-.13, .13]: j.ball(.05, Junk.DARK, Vector3(s, .06, .13))
				n.toast = part(j, g)
				j = Junk.new()
				j.tube(.62, .4, .16, Junk.WHITE); j.part(Make.ring(.5, .62), c, Vector3(0, .07, 0), Vector3(1, .6, 1))
				n.plate = part(j, g)
			"dont":
				j = Junk.new()
				j.tube(.62, .66, .4, Color("#d92b20"), Vector3(0, .3, 0)); j.ball(.6, Color("#e84436"), Vector3(0, .48, 0), Vector3(1, .35, 1))
				n.b = part(j, g, Vector3(.2, -.75, .1))
				n.b.rotation.x = .35
				j = Junk.new()
				j.box(Vector3(2.0, .5, 1.4), Color("#3b3a4c"), Vector3.ZERO, Vector3.ZERO, .12); for k in 6: j.box(Vector3(.18, .52, .1), Color("#f2b134"), Vector3((k - 2.5) * .34, 0, .68), Vector3(0, 0, .5), .02)
				part(j, g, Vector3(.2, -.95, 0))
				var l := Make.label(g, L.t("Go on…", "Na los …"), Vector3(.2, .75, .2), 54, Color("#d92b20"), false)
				l.outline_modulate = Junk.WHITE
				n.l = l
			"vase":
				j = Junk.new()
				j.tube(.24, .3, .3, Color("#4a7fc0"), Vector3(0, .15, 0)); j.ball(.5, Color("#4a7fc0"), Vector3(0, .65, 0), Vector3(1, .95, 1)); j.tube(.3, .2, .4, Color("#4a7fc0"), Vector3(0, 1.2, 0)); j.tube(.505, .505, .12, Junk.WHITE, Vector3(0, .65, 0)); for k in 3: j.tube(.03, .03, .8, Color("#5da856"), Vector3((k - 1) * .15, 1.65, 0), Vector3(0, 0, (1 - k) * .3)); j.ball(.2, [Color("#e07a9a"), Color("#e8ac34"), Color("#d9503a")][k], Vector3((k - 1) * .32, 2.05, 0))
				n.v = part(j, g, Vector3(.3, -1.2, 0))
				j = Junk.new()
				j.tube(.75, .6, .16, c, Vector3(0, -.08, 0)); j.tube(.1, .1, .5, Color("#3a2a24"), Vector3(0, -.35, 0))
				part(j, g, Vector3(.3, -1.2, 0))
			"pump":
				j = Junk.new()
				j.ball(.6, Color("#e07a9a")); for s: float in [-.2, .2]: j.ball(.12, Junk.WHITE, Vector3(s, .12, .55)); j.ball(.06, Junk.DARK, Vector3(s, .12, .66))
				j.ball(.2, Color("#ef9ab4"), Vector3(0, -.12, .56), Vector3(1.2, .8, .6)); for s: float in [-.35, .35]: j.ball(.17, Color("#d0688a"), Vector3(s, .5, 0))
				n.t = part(j, g, Vector3(.75, -.2, 0))
				j = Junk.new()
				j.box(Vector3(.8, .14, .2), c, Vector3(0, .6, 0), Vector3.ZERO, .05); j.tube(.06, .06, .9, Color("#c3c8d2"), Vector3(0, .1, 0))
				n.h = part(j, g, Vector3(-.75, -.4, .2))
				j = Junk.new()
				j.tube(.2, .24, .9, Color("#3a2a24"), Vector3.ZERO)
				part(j, g, Vector3(-.75, -1.15, .2))
			"tape":
				j = Junk.new()
				j.part(Make.ring(.42, .85), c, Vector3.ZERO, Vector3(1, 1.7, 1), Vector3(PI / 2, 0, 0)); j.part(Make.ring(.3, .46), Color("#e0c290"), Vector3.ZERO, Vector3(1, 2.0, 1), Vector3(PI / 2, 0, 0))
				n.roll = part(j, g, Vector3(.2, .55, 0))
				j = Junk.new()
				j.box(Vector3(.6, 1.0, .05), c.lightened(.3), Vector3(0, -.5, 0), Vector3.ZERO, .01); for k in 5: j.box(Vector3(.1, .1, .05), c.lightened(.3), Vector3((k - 2) * .125, -1.02, 0), Vector3(0, 0, PI / 4), .01)
				n.strip = part(j, g, Vector3(.2, .05, .3))
			"tea":
				j = Junk.new()
				j.tube(.56, .5, 1.0, Color("#b5622a"), Vector3(0, .5, 0))
				n.fill = part(j, g, Vector3(.45, -1.4, 0))
				j = Junk.new()
				j.box(Vector3(.09, 1.35, .9), Color("#cfe4ea"), Vector3(-.62, .65, 0), Vector3.ZERO, .03); j.box(Vector3(.09, 1.35, .9), Color("#cfe4ea"), Vector3(.62, .65, 0), Vector3.ZERO, .03); j.box(Vector3(1.3, .1, .9), Color("#cfe4ea"), Vector3(0, -.03, 0), Vector3.ZERO, .03); j.box(Vector3(1.6, .27, .06), Color("#5dc46a"), Vector3(0, .78 * 1.3, -.5), Vector3.ZERO, .02); for s: float in [-1.0, 1.0]: j.box(Vector3(.3, .27, .1), Color("#3fae50"), Vector3(s * .82, .78 * 1.3, .4), Vector3.ZERO, .03)
				part(j, g, Vector3(.45, -1.4, 0))
				j = Junk.new()
				j.ball(.55, c, Vector3.ZERO, Vector3(1.1, .9, 1)); j.tube(.08, .16, .7, c, Vector3(.7, .1, 0), Vector3(0, 0, -.9)); j.tube(.25, .32, .15, c.lightened(.3), Vector3(0, .5, 0)); j.ball(.11, c.lightened(.4), Vector3(0, .65, 0)); j.part(Make.ring(.22, .34), c.darkened(.2), Vector3(-.65, .05, 0), Vector3.ONE, Vector3(PI / 2, 0, 0))
				n.pot = part(j, g, Vector3(-.55, .75, 0))
				j = Junk.new()
				j.tube(.08, .08, 1.0, Color("#b5622a"), Vector3(0, -.5, 0))
				n.jet = part(j, g, Vector3(.3, .75, 0))
			"sock":
				var good := int(M.val(r, 1) * 3)
				var base := int(M.val(r, 2) * 5)
				n.want = sock(g, SOCKS[base], Vector3(.1, -.55, .3), 1.15, base)
				n.q = Make.label(g, "?", Vector3(.95, -.6, .4), 110, UI.DARK, false)
				n.q.outline_size = 0
				for k in 3: n["s%d" % k] = sock(g, SOCKS[(base + (0 if k == good else 1 + (k + base) % 2 + (2 if k > good else 0))) % 5], Vector3([-1.3, .1, 1.5][k], [.62, 1.05, .62][k], 0), .8, base if k == good else base + k + 1)
			"jack":
				j = Junk.new()
				for k in 6: j.part(Make.ring(.2, .3), Color("#c3c8d2"), Vector3(0, k * .16, 0))
				j.ball(.42, Color("#ffd9b0"), Vector3(0, 1.25, 0)); j.tube(0, .4, .6, Color("#d9503a"), Vector3(0, 1.8, 0)); j.ball(.12, Color("#f2b134"), Vector3(0, 2.12, 0)); j.ball(.13, Color("#d9503a"), Vector3(0, 1.22, .42)); for s: float in [-.16, .16]: j.ball(.07, Junk.DARK, Vector3(s, 1.38, .36))
				n.j = part(j, g, Vector3(.2, -1.0, 0))
				j = Junk.new()
				j.box(Vector3(1.3, 1.1, 1.2), c, Vector3.ZERO, Vector3.ZERO, .08); j.box(Vector3(.9, .7, 1.24), c.lightened(.4), Vector3.ZERO, Vector3.ZERO, .05); j.ball(.17, c, Vector3(0, 0, .6))
				n.box = part(j, g, Vector3(.2, -1.05, .05))
				j = Junk.new()
				j.box(Vector3(1.4, .16, 1.3), c.darkened(.2), Vector3(0, 0, .62), Vector3.ZERO, .05)
				n.lid = part(j, g, Vector3(.2, -.42, -.6))
			"crank":
				j = Junk.new()
				j.box(Vector3(1.7, .7, 1.2), Color("#8a5230"), Vector3.ZERO, Vector3.ZERO, .1)
				part(j, g, Vector3(.1, -1.15, -.2))
				j = Junk.new()
				j.tube(.75, .75, .07, Junk.DARK, Vector3.ZERO); j.tube(.25, .25, .09, c); j.box(Vector3(.5, .08, .04), Color("#5a4a44"), Vector3(.45, .0, 0), Vector3.ZERO, .01)
				n.disc = part(j, g, Vector3(.1, -.74, -.2))
				j = Junk.new()
				j.tube(.75, .1, 1.1, Color("#f2b134"), Vector3(0, .55, 0), Vector3.ZERO, 20); j.tube(.66, .66, .02, Color("#8a5a20"), Vector3(0, 1.11, 0), Vector3.ZERO, 20)
				n.horn = part(j, g, Vector3(-.45, -.55, -.3))
				n.horn.rotation = Vector3(.75, 0, .35)
				j = Junk.new()
				j.box(Vector3(.14, .75, .12), Color("#c3c8d2"), Vector3(0, .32, 0), Vector3.ZERO, .04); j.tube(.13, .13, .45, Color("#d9503a"), Vector3(0, .66, .2), Vector3(PI / 2, 0, 0))
				n.c = part(j, g, Vector3(1.25, -.75, .55))
func sock(g: Node3D, c: Color, p: Vector3, s: float, k: int) -> Node3D:
	var j := Junk.new(); j.box(Vector3(.5, .95, .3), c, Vector3(0, .1, 0), Vector3.ZERO, .14); j.box(Vector3(.85, .45, .3), c, Vector3(.18, -.38, 0), Vector3.ZERO, .14); j.box(Vector3(.56, .2, .34), Junk.WHITE, Vector3(0, .52, 0), Vector3.ZERO, .06)
	for q in 2: j.box(Vector3(.52, .1, .32), Junk.WHITE if k % 2 else Junk.DARK, Vector3(0, .22 - q * .22, 0), Vector3.ZERO, .03)
	var o := part(j, g, p); o.scale = Vector3.ONE * s; return o

func show_(dt: float) -> void:
	var S: Dictionary = m.S; if not S.has("x"): return
	if shown != "%d" % m.K.n: key_()
	if S.t != last: last = S.t; lt = S.t
	else: lt += dt
	var ph: String = m.K.ph; var j: String = m.K.j; var r: int = m.K.r; var d: float = m.K.d; var now := Time.get_ticks_msec() / 1000.0; var k := 1 - exp(-22 * dt); var tt := lt if ph == "job" else 0.0 if ph == "gap" else d
	title.text = L.p(M.JOBS[j][0]); title.pixel_size = .01 * minf(1, 21.0 / title.text.length()); title.scale = title.scale.lerp(Vector3.ONE * (1.0 if ph != "gap" else 1.06 + .05 * sin(now * 12)), k); title.modulate = UI.GOLD if ph == "gap" else UI.CREAM; tag.text = "%d/%d" % [m.K.n, M.COUNT]; var u := clampf(1 - tt / d, 0, 1); bar.scale.x = maxf(.003, u); bar.position.x = (u - 1) * 5.9; bar.material_override = Make.mat(Color("#f2b134") if u > .3 else Color("#ef5a2f"), .4, .5)
	for i in booth:
		var q: Dictionary = booth[i]; var n: Dictionary = q.n; var s: Vector3 = S.x[i]; var o: int = S.o[i]; var g: Node3D = q.g; var p := Vector3(s.x * U.x, s.y * U.y, .35); q.o.position = q.o.position.lerp(q.pos, k)
		var c: Color = [Color("#8a7d6a"), Color("#3fdc6a"), Color("#ee4b3a")][o]; var lm: StandardMaterial3D = q.lamp.material_override; lm.albedo_color = c; lm.emission_enabled = o > 0; lm.emission = c; lm.emission_energy_multiplier = 1.5; q.lamp.scale = q.lamp.scale.lerp(Vector3.ONE * (1.7 if o else 1.0), k)
		if Game.me.flow.phase == "play": m.figs[i].mood = "cheer" if o == 1 else "sad" if o == 2 else ""
		g.scale = Vector3.ONE * lerpf(g.scale.x, 1.0, k) if ph != "gap" or lt > .15 else Vector3.ONE * .3
		match j:
			"fly":
				var a := M.fly_at(r, tt * M.JOBS.fly[1] / d); if o != 1: var to := Vector3(a.x * U.x, a.y * U.y, .1); n.fly.rotation.y = 0.0 if to.x > n.fly.position.x else PI; n.fly.position = to
				else: n.fly.scale = Vector3(1.5, 1.5, .2); n.fly.position.z = .2
				n.wing.scale.y = .6 + .6 * absf(sin(now * 50)); n.bat.position = n.bat.position.lerp(p + Vector3(0, 0, .5 - s.z * 1.4), k); n.bat.rotation.x = -.5 + minf(1, s.z * 3) * .5
			"plug": n.sock.position = Vector3(.62 * U.x, M.socket(r, tt) * U.y if o != 1 else s.y * U.y, 0); n.plug.position = n.plug.position.lerp(Vector3(p.x + .05, p.y, .05), k); n.plug.rotation.z = sin(now * 60) * s.z * .5
			"toast": var f := clampf((tt - d * .8 + .85 * minf(1, d / 2.4)) / (.85 * minf(1, d / 2.4)), 0, 1); n.plate.position = n.plate.position.lerp(Vector3(p.x, -1.2, .1), k); n.toast.position = Vector3(M.toast_x(r) * U.x, lerpf(1.35, -1.0, f * f), .1) if o != 1 else n.plate.position + Vector3.UP * .2; n.toast.rotation.z = sin(now * 25) * .08 if f <= 0 else f * TAU if o != 1 else PI / 2; if o == 2: n.toast.position.y = -1.45
			"dont": n.b.position.y = -.95 if o == 2 else -.75; n.b.scale = Vector3.ONE * (1 + .05 * sin(now * 7)); n.l.rotation.z = sin(now * 5) * .08; n.l.visible = o == 0
			"vase": n.v.rotation.z = lerp_angle(n.v.rotation.z, -s.x if o != 2 else -signf(s.x) * 1.6, k)
			"pump": n.t.scale = n.t.scale.lerp(Vector3.ONE * (.45 + .95 * s.x + .06 * s.z), k); n.h.position.y = lerpf(n.h.position.y, -.4 - .4 * s.z, k)
			"tape": n.roll.rotation.z -= dt * s.z * 6; n.roll.position.x = .2 + s.z * .15; n.strip.scale.y = lerpf(n.strip.scale.y, .25 + s.x * 1.35, k); n.strip.rotation.z = s.z * .35; if o == 1: n.strip.position += Vector3(dt * 1.5, -dt * 3, 0)
			"tea": n.fill.scale.y = maxf(.02, minf(1.08, s.x) * 1.3); n.pot.rotation.z = lerpf(n.pot.rotation.z, -.55 if s.z > 0 and o == 0 else 0.0, k); n.jet.visible = s.z > 0 and o == 0; n.jet.position = Vector3(.28, .55, 0); n.jet.scale.y = 1.95 - s.x * 1.3
			"sock": for x in 3: var y0: Node3D = n["s%d" % x]; y0.rotation.z = sin(now * 3 + x) * .1; y0.scale = y0.scale.lerp(Vector3.ONE * (1.05 if o and x == int(M.val(r, 1) * 3) else .5 if o else .8), k)
			"jack": var up := tt >= M.jump_t(r, d) and ph != "gap"; n.j.scale.y = lerpf(n.j.scale.y, 1.0 + .08 * sin(now * 18) if up else .12, k); n.j.visible = n.j.scale.y > .16; n.lid.rotation.x = lerpf(n.lid.rotation.x, -1.9 if up else (.05 * sin(now * 30) if fmod(tt, 1.1) > .8 else 0.0), k); n.box.rotation.z = sin(now * 35) * .03 if not up and fmod(tt, 1.1) > .8 else 0.0
			"crank": n.c.rotation.z = -s.y; n.disc.rotation.y -= dt * s.x * 9; n.horn.scale = Vector3.ONE * (1 + .1 * s.x * sin(now * 16))
func effect(n: String, a: Array) -> void:
	if n in ["res", "first"]:
		var q: Dictionary = booth[a[0]]; var p: Vector3 = q.pos + Vector3(.3, .2, 1.2)
		if n == "first": FX.word(self, p + Vector3(0, -1.9, 0), ["First! +1", "Erster! +1"], UI.GOLD)
		elif a[1]: FX.burst(self, p, UI.GOLD, 14, 6); Sfx.play("ding", 1.2); m.figs[a[0]].act("jump")
		else: q.o.position += Vector3(.25, -.12, 0); Sfx.play("wrong"); m.figs[a[0]].act("hurt")
