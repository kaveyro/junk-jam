extends Node3D
# Kitchen floor, the giant cat and its paws. Reads only K and S.
const M := preload("res://modules/cat/main.gd")
const Junk := preload("res://kits/junk.gd")
const FUR := [Color("#f0963a"), Color("#8d8794"), Color("#cdb590"), Color("#4a4350"), Color("#c98a5a"), Color("#e8b8a0"), Color("#a8b0b8"), Color("#7a5a48")]
var m: M
var paws: Array = []
var head: Node3D
var pup: Array = []
var ears: Array = []
var lids: Array = []
var tail: Node3D
var fur: StandardMaterial3D
var light: StandardMaterial3D
var stripe: StandardMaterial3D
var band: StandardMaterial3D
var goods := {}
var held := {}
var cups := {}
var blot: Array = []           # shadows on the floor
var line: Node3D
var who: Label3D
var cat := -1
var look := Vector3.ZERO
var blink := 2.0
var hit := 9.0
var ph := ""
var purr := 0.0

func start() -> void:
	var dark: bool = m.knob.has("dark"); Make.world(m, Color("#e8b06a"), Color("#f6dcb0"), dark, Color("#fff1d6"), Vector3(-60, -30, 0)); m.camera(Vector3(0, 21.4, 17.0), Vector3(0, .3, -2.7), 42)
	m.area = Rect2(-13, -7.2, 26, 15); m.checker(15, 9, 2.0, Color("#f3e3c4"), Color("#c96f4a")); var j := Junk.new(); var W := Color("#8fb0a0"); var W2 := Color("#74988a")
	j.box(Vector3(46, 1.0, 40), Color("#8a5a3a"), Vector3(0, -.85, 2), Vector3.ZERO, .1)
	# cupboards with the three holes: left, right and in front
	for s: float in [-1.0, 1.0]:
		j.box(Vector3(5, 3.4, 8.6), W, Vector3(s * 17.2, 1.4, -5.6), Vector3.ZERO, .2); j.box(Vector3(5, 3.4, 8.6), W, Vector3(s * 17.2, 1.4, 7.6), Vector3.ZERO, .2); j.box(Vector3(5.4, .5, 24), Color("#b9764a"), Vector3(s * 17.2, 3.3, 1), Vector3.ZERO, .15)
		j.box(Vector3(4, 2.6, 5), W2.darkened(.55), Vector3(s * 17.4, 1.0, 1.2), Vector3.ZERO, .1); for z: float in [-8.0, -3.6, 5.6, 9.6]: j.box(Vector3(.2, 2.3, 3.2), W2, Vector3(s * 14.65, 1.5, z), Vector3.ZERO, .08); j.ball(.22, Color("#f2b134"), Vector3(s * 14.45, 1.9, z + 1.1))
		j.thing(["mug", "can"][int(s > 0)], Vector3(s * 16.8, 3.55, -6), .5, 1.1, 2); j.thing(["jar", "lemon"][int(s > 0)], Vector3(s * 17.6, 3.55, -2), 1.5, 1.1, 5); j.thing(["egg", "pot"][int(s > 0)], Vector3(s * 17.2, 3.55, 6), .5, 1.0, 3)
	for s: float in [-1.0, 1.0]: j.box(Vector3(10.6, 1.0, 1.4), W, Vector3(s * 7.4, .3, 9.1), Vector3.ZERO, .15)
	j.box(Vector3(4.6, .28, 1.6), Color("#b9764a"), Vector3(0, .95, 9.2), Vector3.ZERO, .1); j.box(Vector3(4.2, .9, .8), W2.darkened(.55), Vector3(0, .3, 9.7), Vector3.ZERO, .1)
	# in the way: a salt shaker and a tin
	j.tube(1.0, 1.25, 2.2, Color("#f3efe6"), Vector3(-5.8, 1.1, -1.5)); j.ball(1.02, Color("#aab2b8"), Vector3(-5.8, 2.2, -1.5), Vector3(1, .6, 1)); for k in 5: j.ball(.1, Color("#3a2a24"), Vector3(-5.8 + cos(k * 1.26) * .45, 2.75, -1.5 + sin(k * 1.26) * .45))
	j.thing("can", Vector3(6.0, 0, 2.7), .4, 1.15, 1); j.thing("spoon", Vector3(-10.6, 0, -5.6), 1.9, .8, 0)
	j.bake(m)
	for h: Vector3 in M.HOLES:                                      # glow and an arch
		var s := signf(h.x); Make.add(m, Make.tube(1.75, 1.75, .03, 32), Brawl.soft(Color(1, .86, .4, .5)), Vector3(h.x * .97, .02, h.z * (.98 if s == 0 else 1.0)))
		var a := Make.add(m, Make.ring(1.35, 1.75), Make.mat(Color("#f2b134"), .4, .25), Vector3(s * 14.6, .1, h.z) if s else Vector3(0, .15, 9.0), Vector3(1, 1, 1), Vector3(0, 0, PI / 2) if s else Vector3(PI / 2, 0, 0)); a.scale = Vector3(1, .7, 1)
	fur = StandardMaterial3D.new(); fur.roughness = .95; light = fur.duplicate(); stripe = fur.duplicate(); band = StandardMaterial3D.new(); band.roughness = .35; fur.rim_enabled = true; fur.rim = .5
	make_head(); for k in 2: make_paw(k)
	for k in 2: var b := Make.add(m, Make.tube(1, 1, .02, 36), Brawl.soft(Color(.1, .05, .1, .3)), Vector3(0, .03 + k * .01, 0)); b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; blot.append(b)
	line = Node3D.new(); m.add_child(line); for k in 4: var a := Make.add(line, Make.tube(0, .75, .9, 3), Brawl.soft(Color(1, .3, .15, .75)), Vector3(0, .1, 1.6 + k * 2.0), Vector3(1, 1, .12), Vector3(PI / 2, 0, 0)); a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	who = Make.label(m, "", Vector3(0, 3, -1), 130, UI.CREAM); who.pixel_size = .013
	m.make_figs(); for i in m.ids: cups[i] = make_cup(Game.me.color(i)); held[i] = [-1, null]
	if dark: var l := OmniLight3D.new(); l.position = Vector3(0, 7, -9); l.omni_range = 15; l.light_energy = 1.2; l.light_color = Color("#ffe08a"); m.add_child(l)

func make_head() -> void:
	head = Node3D.new(); head.scale = Vector3.ONE * .74; head.position = Vector3(0, 2.6, -11.6); m.add_child(head)
	Make.add(head, Make.ball(4.0), fur, Vector3.ZERO, Vector3(1.22, 1, .95)); Make.add(head, Make.ball(4.6), fur, Vector3(0, -5.2, -2.5), Vector3(1.5, 1, 1))
	for s: float in [-1.0, 1.0]:
		var e := Node3D.new(); e.position = Vector3(s * 3.1, 3.0, -.3); e.rotation.z = -s * .35; head.add_child(e); ears.append(e); Make.add(e, Make.tube(.08, 1.5, 2.7, 20), fur, Vector3(0, .7, 0), Vector3(1, 1, .5)); Make.add(e, Make.tube(.04, 1.0, 1.9, 20), Make.mat(Color("#f0a0a0"), .8), Vector3(0, .5, .42), Vector3(1, 1, .3))
		var y := Node3D.new(); y.position = Vector3(s * 1.7, .75, 3.15); head.add_child(y); Make.add(y, Make.ball(1.05), Make.mat(Color("#c8e85a"), .15, .55), Vector3.ZERO, Vector3(1, 1, .55)); var q := Make.add(y, Make.ball(.8), Make.mat(Color("#1a1218"), .1), Vector3(0, 0, .3), Vector3(.45, 1, .5)); Make.add(q, Make.ball(.2), Make.mat(Color.WHITE, .1, .8), Vector3(.3, .35, .7)); pup.append(q)
		var l := Make.add(y, Make.ball(1.15), fur, Vector3(0, .1, 0), Vector3(1.02, 1, .62)); lids.append(l)
		Make.add(head, Make.ball(1.15), light, Vector3(s * .85, -1.35, 3.3), Vector3(1, .8, .7)); for w in 3: Make.add(head, Make.pill(.05, 4.2), Make.mat(Color("#fff6e8"), .6), Vector3(s * 3.3, -1.0 - w * .35, 3.6), Vector3.ONE, Vector3(.2, 0, s * (1.45 + w * .16)))
	Make.add(head, Make.ball(.55), Make.mat(Color("#e8707a"), .3), Vector3(0, -.62, 4.0), Vector3(1.1, .75, .6)); for k in 3: Make.add(head, Make.ball(1.0), stripe, Vector3((k - 1) * 1.15, 3.25 - absf(k - 1) * .25, 1.7), Vector3(.32, .9, .9), Vector3(-.7, 0, (1 - k) * .25))
	Make.add(head, Make.ring(3.3, 4.0), band, Vector3(0, -3.3, -.6), Vector3(1.15, 1.6, 1.05)); Make.add(head, Make.ball(.8), Make.mat(Color("#ffd23a"), .2, .3), Vector3(0, -3.6, 3.7))
	tail = Node3D.new(); tail.position = Vector3(8.5, 0, -12.5); m.add_child(tail); for k in 9: Make.add(tail, Make.ball(.85 - k * .035), fur if k % 3 else stripe, Vector3(k * .25, k * .95, 0))
func make_paw(k: int) -> void:
	var n := Node3D.new(); m.add_child(n); var a := Make.add(m, Make.pill(1.0, 1.0 * 3), fur); var c := Node3D.new(); m.add_child(c)
	Make.add(n, Make.ball(1.55), fur, Vector3(0, .85, 0), Vector3(1, .62, 1.12)); for q in 4: var x := (q - 1.5) * .72; Make.add(n, Make.ball(.6), light, Vector3(x, .5, 1.35 - absf(q - 1.5) * .22), Vector3(.85, .85, 1)); Make.add(n, Make.tube(.0, .11, .5, 8), Make.mat(Color("#fff6e8"), .3), Vector3(x, .3, 2.0 - absf(q - 1.5) * .22), Vector3.ONE, Vector3(PI / 2 + .5, 0, 0))
	for q in 2: Make.add(n, Make.ball(1.0), stripe, Vector3(0, 1.35 - q * .1, -.2 - q * .75), Vector3(1.15, .55, .18))
	Make.add(c, Make.ring(.95, 1.3), band, Vector3.ZERO, Vector3(1, 1.6, 1))
	paws.append({"n": n, "arm": a, "c": c, "y": 4.0, "s": 1.0, "k": k})
func make_cup(c: Color) -> Node3D:
	var n := Node3D.new(); m.add_child(n); Make.add(n, Make.tube(.75, 1.0, 1.9, 24), Make.mat(c.lightened(.1), .25), Vector3(0, .98, 0)); Make.add(n, Make.ring(.92, 1.08), Make.mat(Color("#fff4dc")), Vector3(0, .1, 0)); Make.add(n, Make.ring(.3, .48), Make.mat(c), Vector3(1.05, 1.0, 0), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(n, Make.tube(.95, .97, .3, 24), Make.mat(Color("#fff4dc"), .3), Vector3(0, .55, 0))
	for s: float in [-.25, .25]: Make.add(n, Make.ball(.14), Make.mat(Color("#2b1d18"), .2), Vector3(s, 1.15, .84)); Make.add(n, Make.ball(.05), Make.mat(Color.WHITE, .2, .6), Vector3(s + .04, 1.2, .97))
	n.visible = false; return n
static func good(k: int) -> Node3D:
	var x := Node3D.new()
	match k:
		0: Make.add(x, Make.tube(.62, .66, .2, 24), Make.mat(Color("#2fa39a")), Vector3(0, .25, 0)); Make.add(x, Make.ring(.48, .66), Make.mat(Color("#5cc9bf")), Vector3(0, .34, 0), Vector3(1, .8, 1)); for q in 4: Make.add(x, Make.ball(.09), Make.mat(Color("#2b1d18")), Vector3([-.17, .17][q % 2], .36, [-.17, .17][q / 2]), Vector3(1, .4, 1))
		1: Make.add(x, Make.tube(.72, .76, .28, 24), Make.mat(Color("#d79a4e"), .9), Vector3(0, .25, 0)); for q in 7: Make.add(x, Make.ball(.11), Make.mat(Color("#5a3420")), Vector3(cos(q * 2.4) * .16 * sqrt(q * 2.0), .4, sin(q * 2.4) * .16 * sqrt(q * 2.0)), Vector3(1, .6, 1))
		_:
			var c := Make.mat(Color("#ffd040"), .5) if k == 2 else Make.mat(Color("#ffc21a"), .15, .5, .3); var p := PrismMesh.new(); p.size = Vector3(1.7, 1.3, .85); p.left_to_right = .5; Make.add(x, p, c, Vector3(0, .5, 0), Vector3.ONE, Vector3(-PI / 2, 0, 0))
			for q in 3: Make.add(x, Make.ball(.17), Make.mat(Color("#c98a1a"), .7), Vector3(-.3 + q * .3, .9, .2 - q % 2 * .35), Vector3(1, .3, 1)); Make.add(x, Make.ball(.14), Make.mat(Color("#c98a1a"), .7), Vector3(-.4 + q * .4, .45 + q % 2 * .15, .64), Vector3(1, 1, .3))
			if k == 3: x.scale = Vector3.ONE * 1.25
	return x

func keyed() -> void:
	if cat != m.K.cat:
		cat = m.K.cat; var k: int = m.ids.find(cat); var c: Color = FUR[k % FUR.size()]; fur.albedo_color = c; light.albedo_color = c.lightened(.45); stripe.albedo_color = c.darkened(.38); band.albedo_color = Game.me.color(cat); band.emission_enabled = true; band.emission = Game.me.color(cat); band.emission_energy_multiplier = .25
	if ph != m.K.ph: ph = m.K.ph
	who.text = L.t("%s is the cat!", "%s ist die Katze!") % Game.me.nm(cat); who.modulate = Game.me.color(cat).lightened(.25); who.visible = ph == "ready"

func show_all(dt: float) -> void:
	var S := m.S; if not S.has("w") or cat < 0: return
	var t := Time.get_ticks_msec() / 1000.0; hit += dt
	# --- goods and what is carried
	m.sync(goods, S.g, func(g: Array) -> Node3D: var n := good(g[1]); m.add_child(n); n.position = g[2] + Vector3.UP * 3; return n)
	for g: Array in S.g: var n: Node3D = goods[g[0]]; n.position = n.position.lerp(g[2] + Vector3.UP * (.12 + .1 * sin(t * 3 + g[0])), 1 - exp(-12 * dt)); n.rotation.y = t * .8 + g[0]
	for i in m.ids:
		var k: int = S.l.get(i, -1); var h: Array = held[i]; var f: Fig = m.figs[i]
		if h[0] != k: if h[1]: h[1].queue_free()
		if h[0] != k: h[0] = k; h[1] = null if k < 0 else good(k); if h[1]: f.add_child(h[1]); h[1].position.y = 1.95
		var flat: bool = i in S.f; var hid: bool = i in S.u; var c: Node3D = cups[i]
		if i == cat:                                                # rides on the head of the beast
			f.visible = true; f.position = head.position + Vector3(0, 2.75, .3); f.rotation.y = 0; f.vel = Vector3.ZERO; f.air = false; f.scale = Vector3.ONE * 1.2; f.mood = "cheer" if ph == "end" or hit < 1.0 else "aim"; c.visible = false; continue
		var z: float = m.kn("size"); f.scale = f.scale.lerp(Vector3(1.7, .12, 1.7) * z if flat else Vector3.ONE * z, 1 - exp(-(40.0 if flat else 14.0) * dt)); if flat: f.mood = "stun"; f.vel = Vector3.ZERO
		if hid != c.visible: c.visible = hid; c.scale = Vector3.ONE * 1.3; c.position = f.position + Vector3.UP * 1.2
		if hid: c.position = c.position.lerp(f.position, 1 - exp(-25 * dt)); c.scale = c.scale.lerp(Vector3.ONE * z * 1.12, 1 - exp(-12 * dt)); c.rotation.z = sin(t * 14 + i) * .04; f.visible = false
	# --- cat
	var act: int = S.a; var aim := Vector3(S.q.x, 0, S.q.y); line.visible = false
	for k in 2:
		var w: Array = S.w[k]; var P: Dictionary = paws[k]; var n: Node3D = P.n; var st: int = w[1]; var tt: float = w[2]; var at := Vector3(w[0].x, 0, w[0].y); var y := 4.4; var fast := 14.0; var b: MeshInstance3D = blot[k]; var r := 1.2; var al := 0.0
		match st:
			M.REST: y = 1.3; at.z = -8.4; fast = 8
			M.HOVER: y = 4.4 + sin(t * 4) * .15; al = .3; r = M.BIG
			M.RAISE: y = 4.4 + 1.5 * clampf(tt / M.WARN, 0, 1); al = .75; r = M.BIG; fast = 20
			M.DOWN: y = 0.0; fast = 60; al = .3; r = M.BIG
			M.LIFTS: y = 3.5; fast = 9
			M.AIMS: y = 2.6; al = .6; r = M.SWEEPR; line.visible = true; line.position = at; line.rotation.y = atan2(w[3].x, w[3].y); at -= Vector3(w[3].x, 0, w[3].y) * 1.2 * minf(1, tt * 3)
			M.WIPE: y = 0.0; fast = 60; al = .3; r = M.SWEEPR
		P.y = lerpf(P.y, y, 1 - exp(-fast * dt)); var q := Vector3(at.x, 0, at.z); var o := Vector3(n.position.x, 0, n.position.z).lerp(q, 1 - exp(-26 * dt)); n.position = o + Vector3.UP * P.y; P.s = lerpf(P.s, .72 if st == M.DOWN and tt < .1 else 1.0, 1 - exp(-30 * dt)); n.scale = Vector3(2 - P.s, P.s, 2 - P.s) * 1.12; n.rotation.x = -.35 if st == M.RAISE else .12 if st == M.HOVER else 0.0
		var sh := head.position + Vector3(-4.4 if k == 0 else 4.4, -.6, .4); var wr := n.position + Vector3(0, .95, -.9); var d := wr - sh; var arm: MeshInstance3D = P.arm; arm.position = sh + d / 2; arm.quaternion = Quaternion(Vector3.UP, d.normalized()); arm.scale = Vector3(1, d.length() / 3.0 + .2, 1); P.c.position = wr - d.normalized() * .9; P.c.quaternion = arm.quaternion
		b.visible = al > 0; b.position = Vector3(w[0].x, .03 + k * .01, w[0].y); b.scale = Vector3(r, 1, r) * (1.0 if st != M.RAISE else 1 + .05 * sin(t * 50)); (b.material_override as StandardMaterial3D).albedo_color = Color(.55, .06, .05, al) if st in [M.RAISE, M.AIMS] else Color(.1, .05, .1, al)
	look = look.lerp(aim, 1 - exp(-8 * dt)); var g := (look - head.position).normalized(); head.rotation = Vector3(.18 + (.12 * sin(hit * 20) * exp(-hit * 4)), g.x * .5, -g.x * .12); head.position.x = lerpf(head.position.x, look.x * .28, 1 - exp(-3 * dt)); head.position.y = 1.5 + sin(t * 1.5) * .12
	blink -= dt; if blink < -.14: blink = randf_range(1.5, 4.5)
	var sleepy := ph == "end"; for k in 2:
		pup[k].position = Vector3(g.x * .42, g.y * .35 + .1, .34); pup[k].scale = pup[k].scale.lerp(Vector3(.8 if S.w[act][1] in [M.RAISE, M.AIMS] else .42, 1, .5), 1 - exp(-10 * dt)); lids[k].position.y = lerpf(lids[k].position.y, .0 if blink < 0 or sleepy else 1.25, 1 - exp(-30 * dt)); lids[k].position.z = lerpf(lids[k].position.z, .12 if blink < 0 or sleepy else -.35, 1 - exp(-30 * dt)); ears[k].rotation.x = sin(t * 2 + k) * .06 - (.3 if S.w[act][1] == M.RAISE else 0.0)
	for k in tail.get_child_count(): tail.get_child(k).position.x = sin(t * 2.2 - k * .45) * k * .28

func effect(n: String, a: Array) -> void:
	match n:
		"slam": FX.ring(m, a[0], 3.4, Color("#fff0d0"), .3); FX.burst(m, a[0] + Vector3.UP * .3, Color("#d8c0a0"), 12, 7)
		"splat": hit = 0; Sfx.play("splat"); Sfx.play("ouch"); FX.burst(m, a[1] + Vector3.UP * .4, Game.me.color(a[0]), 14, 7)
		"clonk": FX.burst(m, a[0] + Vector3.UP, Color("#fff4dc"), 12, 6); FX.word(m, a[0], ["Clonk!", "Klonk!"], UI.CREAM)
		"in": FX.burst(m, a[1] + Vector3.UP * .5, Color("#ffd23a"), 10 + a[2] * 4, 6); if m.figs.has(a[0]): m.figs[a[0]].act("hop")
		"nap": Sfx.play("snore")
		"newcat": Sfx.play("ooh"); hit = 9
