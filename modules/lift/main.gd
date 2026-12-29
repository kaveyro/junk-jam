extends Arena
# A goods lift that is much too small. On every floor a door opens and something wants in or out. Whoever is left behind takes the stairs and may squeeze in again two floors up.
const TOP := 6; const RIDES := 2; const MOVE := 1.9; const OPEN := 4.4; const GATE := 1.75; const LAND := 5.6; const H := 11.0
enum {WIND, SOFA, HENS, MELON, SOAP, TILT, COINS}
const NAMES := [["DRAUGHT", "DURCHZUG"], ["SOFA DELIVERY", "SOFALIEFERUNG"], ["HENS", "HÜHNER"], ["MELONS", "MELONEN"], ["SOAP SUDS", "SEIFENSCHAUM"], ["CROOKED", "SCHIEFLAGE"], ["LOST PURSE", "GELDBEUTEL"]]
const HOLD := 64
var pts := {}
var stuff: Array = []         # [n, kind, Vector2, v Vector2, turned]
var away := {}                # seat -> floor where it was left behind
var pt := 0.0
var y := 1.0                  # height of the lift in floors
var n := 0
var bag := []
var due := []
var nodes := {}; var lands := {}; var doors := []; var cab: Node3D; var sign_l: Label3D; var num: Label3D; var puffs: Array = []; var foam: Node3D; var shown := ""; var shaft: Node3D

func hw() -> float: return 3.3 + .25 * K.ids.size()
func hd() -> float: return 2.5 + .08 * K.ids.size()
func setup() -> void:
	phased = true; K = {"ids": ids.duplicate(), "ride": 0, "f": 1, "ph": "move", "ev": 0, "side": 0, "plan": []}
	for k in ids.size(): pts[ids[k]] = 0
	ride()
func ride() -> void:
	K.ride += 1; K.f = 1; y = 1.0; away.clear(); K.plan = []; var a := [WIND, SOFA, HENS, MELON, SOAP, TILT, COINS]
	for k in TOP: var x: int = a[rng.randi() % a.size()]; a.erase(x); K.plan.append([x, rng.randi() % 2])       # [what, door: 0 left 1 right]
	for k in ids.size(): var i: int = ids[k]; var c := ids.size(); add_pl(i, Vector3((k % 4 - minf(3, c - 1) / 2.0) * 1.9, 0, (-1.0 if k / 4 else 1.0) if c > 4 else 0.0)); pl[i].merge({"grip": 1.0, "hold": false})
	if is_inside_tree(): fx("say", [["Second ride!", "Zweite Fahrt!"] if K.ride == 2 else ["Going up!", "Aufwärts!"], UI.GOLD])
	go_("move")
func go_(ph: String) -> void:
	K.ph = ph; pt = 0; stuff.clear(); due.clear()
	if ph == "move": K.f += 1; if K.f - 2 < TOP: K.ev = K.plan[K.f - 2][0]; K.side = K.plan[K.f - 2][1]
	limit = time + {"move": MOVE, "open": OPEN, "top": 3.2}[ph]; if is_inside_tree(): touch()
	put()
func sd() -> float: return 1.0 if K.side else -1.0
func put() -> void:
	pack(); for i in ids: if pl[i].hold: S.p[i][2] |= HOLD
	var a := []; for x in stuff: a.append([x[0] << 3 | x[1], x[2]])
	var g := {}; for i in ids: g[i] = roundi(pl[i].grip * 20)
	S["m"] = a; S["s"] = pts; S["a"] = away; S["y"] = snappedf(y, .001); S["g"] = g
func open_() -> float: return clampf(pt * 3, 0, 1) * clampf((OPEN - pt) * 3, 0, 1) if K.ph == "open" else 0.0

func tick(dt: float) -> void:
	pt += dt; var w := hw(); var d := hd()
	match K.ph:
		"move":
			y = K.f - 1 + smoothstep(0.0, 1.0, minf(1, pt / (MOVE - .2)))
			if pt >= MOVE: y = K.f; go_("open"); begin()
		"open": if pt >= OPEN: shut()
		"top": if pt >= 3.2:
			if K.ride >= RIDES: over = true
			else: ride()
	var gate: bool = K.ph == "open"; var s := sd(); var both: bool = K.ev in [SOFA, HENS, MELON]
	walls = [Rect2(-w - 1, -d - 1, w * 2 + 2, 1), Rect2(-w - 1, d, w * 2 + 2, 1)]
	for q: float in [-1.0, 1.0]:
		var x := w if q > 0 else -w - .5; walls.append(Rect2(x, -d - 1, .5, d + 1 - GATE)); walls.append(Rect2(x, GATE, .5, d + 1 - GATE)); if not gate or not both and q != s: walls.append(Rect2(x, -GATE, .5, GATE * 2))
	area = Rect2(-w - LAND, -d, (w + LAND) * 2, d * 2)
	for x in stuff: if x[1] == SOFA: walls.append(Rect2(x[2] - Vector2(1.5, 1.35), Vector2(3.0, 2.7)))
	for i in alive():
		var o: Dictionary = pl[i]; var p := pad(i); var inside := absf(o.p.x) < w; var rail: bool = inside and (absf(o.p.z) > d - 1.25 or absf(o.p.x) > w - 1.15)
		o.hold = p.down(1) and o.grip > 0 and rail and o.stun <= 0; o.grip = clampf(o.grip + dt * (-.3 if o.hold else .22), 0, 1); if o.hold and o.grip <= .02: o.stun = .3; o.grip = 0.0; o.hold = false; fx("at", [o.p, ["Slipped!", "Abgerutscht!"], Color("#ff8a6a")]); snd("slip")
		var slow := .12 if o.hold else 1.0; walk(i, p, dt, 5.6 * slow, 9.0 if gate and K.ev == SOAP and inside and not o.hold else 55.0)
		if p.hit[0] and not o.hold: for e in shove(i, 1.8, 11.0 if K.ev != SOAP else 14.0, .75, .4): if pl[e].hold: pl[e].v *= .15; pl[e].stun = .1; pl[e].grip = maxf(0, pl[e].grip - .35)
		if gate and pt > .4 and pt < OPEN - .3: o.p.x += drift(i) * dt * (.08 if o.hold else 1.0)
	bump(.7)
	if gate: things(dt)
	put()
func drift(i: int) -> float:
	var o: Dictionary = pl[i]; var s := sd(); if absf(o.p.x) > hw() + 2.5: return 0.0
	match int(K.ev):
		WIND: return s * 4.9 * (.65 + .35 * sin(pt * 5)) * (1.0 if absf(o.p.z) < GATE + .4 else .8)
		TILT: return s * 4.3
	return 0.0

func begin() -> void:                            # what waits behind the door
	var s := sd(); var w := hw(); snd("ding"); snd("clang", 1.4)
	for i in away.keys():
		if K.f < away[i] + 2: continue
		away.erase(i); var o: Dictionary = pl[i]; o.on = true; o.p = Vector3(s * (w + 3.4), 0, rng.randf_range(-1.5, 1.5)); o.v = Vector3.ZERO; o.stun = 0.0; o.grip = 1.0; o.safe = .8; fx("at", [o.p, ["Took the stairs!", "Treppe genommen!"], Game.me.color(i).lightened(.3)])
	match int(K.ev):
		SOFA: due = [[.55, SOFA, Vector2(s * (w + LAND + 2), 0), Vector2(-s * 5.4, 0)]]; snd("honk", .7)
		HENS: for k in 9: due.append([.4 + k * .3, HENS, Vector2(s * (w + LAND + 1), rng.randf_range(-1.2, 1.2)), Vector2(-s * rng.randf_range(5.2, 7), rng.randf_range(-1, 1))])
		MELON: for k in 4: due.append([.45 + k * .75, MELON, Vector2(s * (w + LAND + 1), rng.randf_range(-1.0, 1.0)), Vector2(-s * 8.5, rng.randf_range(-2.5, 2.5))])
		COINS: for k in 3 + ids.size() / 2: n += 1; stuff.append([n, COINS, Vector2(s * (w + rng.randf_range(1.8, LAND - .6)), rng.randf_range(-hd() + .7, hd() - .7)), Vector2.ZERO, 0])
func things(dt: float) -> void:
	for q in due.duplicate(): if pt > q[0]: due.erase(q); n += 1; stuff.append([n, q[1], q[2], q[3], 0]); if q[1] == HENS: snd("quack", 1.4)
	for x in stuff.duplicate():
		x[2] += x[3] * dt; var p: Vector2 = x[2]
		if x[1] in [HENS, MELON]: var lim := (hd() if absf(p.x) < hw() - .5 else GATE) - .6; if absf(p.y) > lim: x[2].y = clampf(p.y, -lim, lim); x[3].y *= -1
		if absf(p.x) > hw() + LAND + 3: stuff.erase(x); continue
		for i in alive():
			var o: Dictionary = pl[i]; var q := Vector2(o.p.x, o.p.z) - p
			match int(x[1]):
				COINS: if q.length() < 1.0: stuff.erase(x); pts[i] += 1; snd("coin"); fx("at", [o.p, "+1", UI.GOLD]); break
				SOFA: if absf(q.y) < 1.8 and absf(q.x) < 2.1 and signf(q.x) == signf(x[3].x): o.p.x += x[3].x * dt * 1.02; o.hold = false; if o.stun <= 0 and rng.randf() < .04: fx("act", [i, "hurt"])
				HENS, MELON: if q.length() < (.95 if x[1] == HENS else 1.4) and o.get("hitby", -1) != x[0]: o.hitby = x[0]; push(i, Vector3(x[3].x, 0, x[3].y + q.y * 2) * ((.75 if x[1] == HENS else 1.35) * (.3 if o.hold else 1.0)) + Vector3.UP * 3, .22 if x[1] == HENS else .5); snd("quack" if x[1] == HENS else "boing", 1.3)
func shut() -> void:
	var w := hw(); snd("clang", .8); fx("shake", [.25])
	for i in alive():
		var o: Dictionary = pl[i]
		if absf(o.p.x) > w + .1: o.on = false; away[i] = K.f; o.v = Vector3.ZERO; fx("left", [i, o.p]); snd("aww" if rng.randf() < .5 else "ouch1")
		else: pts[i] += 1; o.p.x = clampf(o.p.x, -w + .55, w - .55)
	if K.f > TOP: arrive()
	else: go_("move")
func arrive() -> void:
	var a := alive(); for i in a: pts[i] += 5; fx("top", [i])
	fx("say", [["Top floor: +5!", "Ganz oben: +5!"] if a else ["The lift is empty!", "Der Lift ist leer!"], UI.GOLD]); snd("cheer" if a else "aww"); K.f = mini(K.f, TOP + 1); go_("top")
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return str(S.get("s", {}).get(id, 0)) + (" ↑" if S.get("a", {}).has(id) else "")

func bot(i: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[i]; p.move = Vector2.ZERO; p.press(1, false)
	if not o.on: return
	var s := sd(); var w := hw(); var d := hd(); var out_ := absf(o.p.x) > w - .2; var gate: bool = K.ph == "open"; var me_ := fmod(i * .37 + K.f * .21, 1.0)
	if not o.has("bz") or rng.randf() < .008: o.bz = rng.randf_range(-1, 1); o.bx = rng.randf_range(-.6, .6)
	if gate and out_ and not (K.ev == COINS and pt < OPEN - 1.9 - me_ and stuff.size() > 0): go(i, p, Vector3(signf(o.p.x) * (w - 1.6), 0, o.p.z * .3 if absf(o.p.x) < w + 1.4 else clampf(o.p.z, -.9, .9)), .2); return
	var to := Vector3(-s * w * (.35 + .4 * absf(o.bx)), 0, o.bz * (d - .8)); var ev: int = K.ev
	if ev in [SOFA, HENS, MELON]: to = Vector3(o.bx * w * .8, 0, (d - .65) * (1 if o.bz > 0 else -1))
	if ev in [WIND, TILT]: to = Vector3(-s * (w - .8 - me_), 0, (d - .7) * (1 if o.bz > 0 else -1))
	if gate and ev == COINS and me_ < .6 and pt < OPEN - 1.7 and stuff: to = Vector3(stuff[i % stuff.size()][2].x, 0, stuff[i % stuff.size()][2].y); if absf(o.p.x) < w and absf(o.p.z) > 1.0: to = Vector3(s * (w - .9), 0, 0)
	if go(i, p, to, .35) < 1.3 and gate and ev != COINS and pt > .3 + me_ * .6: p.press(1, true)
	var e := near(i)
	if e and pl[e].p.distance_to(o.p) < 1.7 and rng.randf() < (.09 if gate else .02):
		var q: Vector3 = pl[e].p - o.p; if gate and signf(q.x) == s and absf(pl[e].p.z) < GATE + .5 or rng.randf() < .3: o.f = atan2(q.x, q.z); p.press(1, false); p.tap(0)

# ---------------------------------------------------------------- picture
const COLS := [Color("#d9705a"), Color("#4f9a94"), Color("#e2a83e"), Color("#7f6bb5"), Color("#6aa15c"), Color("#cf7d9c"), Color("#5a86bd"), Color("#b98552")]
func build() -> void:
	var w := hw(); var d := hd(); Make.world(self, Color("#4a4468"), Color("#c99a74"), knob.has("dark"), Color("#fff1d6"), Vector3(-60, -20, 0), 0.0); camera(Vector3(0, 11.6 + w * .55, 12.6 + w * .55), Vector3(0, .3, -.1), 40); make_figs()
	cab = Node3D.new(); add_child(cab); var j := Junk.new(); var br := Color("#c08a4e")
	j.box(Vector3(w * 2 + .6, .5, d * 2 + .6), Color("#6f757e"), Vector3(0, -.26, 0), Vector3.ZERO, .08); for x in 9: for z in 5: j.box(Vector3(.5, .04, .13), Color("#8b929b"), Vector3((x - 4) * w / 4.6, .0, (z - 2) * d / 2.5), Vector3(0, .78 if (x + z) % 2 else -.78, 0), .02)
	j.box(Vector3(w * 2 + 1, 4.2, .4), br, Vector3(0, 2.0, -d - .3), Vector3.ZERO, .1); for k in 7: j.box(Vector3(.12, 4.0, .1), br.darkened(.25), Vector3((k - 3) * w / 3.2, 2.0, -d - .07), Vector3.ZERO, .03)
	j.box(Vector3(w * 2 + 1, .55, .4), br, Vector3(0, .1, d + .3), Vector3.ZERO, .1); j.part(Make.pill(.09, w * 2 - .4), Color("#f2c75a"), Vector3(0, 1.0, -d + .02), Vector3.ONE, Vector3(0, 0, PI / 2)); j.part(Make.pill(.09, w * 2 - .4), Color("#f2c75a"), Vector3(0, .75, d + .1), Vector3.ONE, Vector3(0, 0, PI / 2))
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]: j.box(Vector3(.45, 1.9 if z < 0 else 1.1, d + .3 - GATE), br.darkened(.1), Vector3(s * (w + .25), .9 if z < 0 else .5, z * (GATE + (d + .3 - GATE) / 2)), Vector3.ZERO, .08); j.box(Vector3(.6, 2.3 if z < 0 else 1.4, .3), Color("#f2c75a"), Vector3(s * (w + .25), 1.1 if z < 0 else .65, z * GATE), Vector3.ZERO, .06)
		j.tube(.07, .07, 26, Color("#3a3440"), Vector3(s * w * .7, 16, -d - .3))
	j.box(Vector3(5.6, 1.35, .2), Color("#2b1d18"), Vector3(0, 3.15, -d - .02), Vector3.ZERO, .2); j.bake(self).reparent(cab, false)
	for s: float in [-1.0, 1.0]: var g := Node3D.new(); cab.add_child(g); g.position = Vector3(s * (w + .25), 0, 0); doors.append(g); for k in 5: Make.box(g, Vector3(.2, 1.35, .5), Color("#cfd4da") if k % 2 else Color("#a9b0b8"), Vector3(0, .68, (k - 2) * .68), .08)
	sign_l = Make.label(cab, "", Vector3(0, 3.0, -d + .12), 62, UI.CREAM, false); num = Make.label(cab, "", Vector3(0, 3.5, -d + .12), 44, UI.GOLD, false)
	shaft = Node3D.new(); add_child(shaft); var q := Junk.new()                                         # brick wall behind, repeats itself every floor
	for f in 4: for r in 8: for x in 22: q.box(Vector3(2.0, 1.2, .3), Color("#7a4d48").lightened(((x * 7 + r * 5) % 5) * .025), Vector3(-23 + x * 2.15 + r % 2 * 1.07, (f - 2) * H + r * H / 8, -d - 3.5), Vector3.ZERO, .06)
	q.bake(shaft, .9)
	for f in range(2, TOP + 2): land_(f)
	foam = Node3D.new(); cab.add_child(foam); var fo := Junk.new(); var gr := RandomNumberGenerator.new(); gr.seed = 4; for k in 60: fo.ball(gr.randf_range(.15, .42), Color("#eef7fb").darkened(gr.randf() * .06), Vector3(gr.randf_range(-w + .4, w - .4), .02, gr.randf_range(-d + .3, d - .3)), Vector3(1, .55, 1))
	fo.bake(foam, .2)
	for k in 18: var u := Make.box(self, Vector3(1.5, .06, .06), Color.WHITE, Vector3(0, -50, 0), .03); u.material_override = Make.mat(Color(1, 1, 1, .5), .9); u.cast_shadow = 0; u.set_meta("p", Vector3(randf() * 2 - 1, .4 + randf() * 1.8, randf_range(-1, 1))); puffs.append(u)
	for i in ids: var b := Make.box(self, Vector3(1.3, .16, .1), UI.GOLD, Vector3.ZERO, .05); b.cast_shadow = 0; b.visible = false; nodes["g%d" % i] = b
func land_(f: int) -> void:                      # landings left and right of a floor
	var o := Node3D.new(); add_child(o); lands[f] = o; var j := Junk.new(); var c: Color = COLS[(f * 3) % 8]; var d := hd()
	for s: float in [-1.0, 1.0]:
		var x := s * (hw() + .5 + LAND / 2 + 2); j.box(Vector3(LAND + 4, .5, d * 2 + 1.4), c, Vector3(x, -.26, 0), Vector3.ZERO, .1); j.box(Vector3(LAND + 3.6, .06, 2.6), c.lightened(.35), Vector3(x, .01, 0), Vector3.ZERO, .02); j.box(Vector3(LAND + 4, 3.6, .4), c.lightened(.25), Vector3(x, 1.7, -d - .6), Vector3.ZERO, .08); j.box(Vector3(LAND + 4, .4, .5), c.darkened(.3), Vector3(x, .2, -d - .55), Vector3.ZERO, .06)
		j.thing(["pot", "books", "mug", "can", "ball", "tree", "jar", "bulb"][(f + int(s > 0) * 3) % 8], Vector3(s * (hw() + 4.8), 0, -d + .3), f, .75, f); j.box(Vector3(1.5, 1.2, .1), COLS[(f * 3 + 4) % 8], Vector3(s * (hw() + 2.3), 2.3, -d - .36), Vector3(0, 0, .05 * s), .05); j.ball(.35, Junk.WHITE, Vector3(s * (hw() + 2.3), 2.3, -d - .28), Vector3(1, 1, .2))
	j.bake(self).reparent(o, false); var t := Make.label(o, str(f), Vector3(-hw() - 6.2, 2.2, -d - .3), 130, Color("#f8ebcf"), false); var t2 := Make.label(o, str(f), Vector3(hw() + 6.2, 2.2, -d - .3), 130, Color("#f8ebcf"), false); t.outline_size = 0; t2.outline_size = 0
func thing_(k: int) -> Node3D:
	var o := Node3D.new(); add_child(o); var j := Junk.new()
	match k:
		SOFA: var c := Color("#b8503f"); j.box(Vector3(3.0, .8, 2.7), c, Vector3(0, .5, 0), Vector3.ZERO, .25); j.box(Vector3(.7, 1.9, 2.7), c.darkened(.12), Vector3(-1.2, 1.0, 0), Vector3.ZERO, .28); for s: float in [-1.0, 1.0]: j.box(Vector3(2.8, 1.25, .55), c.lightened(.08), Vector3(.1, .7, s * 1.15), Vector3.ZERO, .24); j.box(Vector3(1.7, .4, .95), c.lightened(.2), Vector3(.4, 1.0, s * .45), Vector3.ZERO, .16)
		HENS: j.ball(.5, Junk.WHITE, Vector3(0, .6, 0), Vector3(1.2, 1, .9)); j.ball(.3, Junk.WHITE, Vector3(.45, 1.15, 0)); j.ball(.14, Color("#d9503a"), Vector3(.42, 1.5, 0), Vector3(1.4, 1, .5)); j.tube(0, .12, .28, Color("#f2a03a"), Vector3(.8, 1.14, 0), Vector3(0, 0, -PI / 2), 8); j.box(Vector3(.4, .5, .1), Junk.WHITE, Vector3(-.65, .9, 0), Vector3(0, 0, .5), .04); j.box(Vector3(.1, .35, .5), Color("#f2b134"), Vector3(-.2, .75, .6), Vector3.ZERO, .04); for z: float in [-.2, .2]: j.box(Vector3(.1, .3, .1), Color("#f2a03a"), Vector3(0, .13, z), Vector3.ZERO, .03); j.ball(.06, Junk.DARK, Vector3(.6, 1.22, z * .9))
		MELON: j.ball(.95, Color("#3f8f4a")); for k2 in 6: j.part(Make.ring(.9, .985), Color("#2c6a38"), Vector3.ZERO, Vector3(1, .6, 1), Vector3(0, k2 * PI / 6, PI / 2))
		COINS: j.ball(.38, Color("#8a5230"), Vector3(0, .36, 0), Vector3(1, .9, 1)); j.tube(.16, .2, .2, Color("#8a5230"), Vector3(0, .74, 0)); j.part(Make.ring(.12, .22), UI.GOLD, Vector3(0, .68, 0)); j.tube(.26, .26, .06, UI.GOLD, Vector3(0, .4, .36), Vector3(PI / 2, 0, 0))
	j.bake(self).reparent(o, false); return o
func view(dt: float) -> void:
	if not S.has("m"): return
	show_figs(dt); var now := Time.get_ticks_msec() / 1000.0; var k := 1 - exp(-14 * dt); var s := sd(); var gate: bool = K.ph == "open"; var left_ := left(); var on_ := gate and left_ > .25; var both: bool = K.ev in [SOFA, HENS, MELON]
	for q in 2: var g: Node3D = doors[q]; var up := on_ and (both or q == int(K.side)); g.position.y = lerpf(g.position.y, -1.5 if up else 0.0, k)
	for f in lands: lands[f].position.y = (f - S.y) * H; lands[f].visible = absf(f - S.y) < 1.6
	shaft.position.y = -fposmod(S.y * H, H); var shake_: float = .025 * sin(now * 50) if K.ph == "move" else 0.0; cab.position.y = shake_
	var tilt: float = -s * .085 if gate and K.ev == TILT and on_ else 0.0; cab.rotation.z = lerp_angle(cab.rotation.z, tilt, k * .5); foam.visible = K.ev == SOAP and gate; foam.position.y = .05 * sin(now * 3)
	var key := "%s%d%d%s" % [K.ph, K.f, K.ride, L.de]
	if shown != key:
		shown = key; var t := L.p(NAMES[K.ev]); sign_l.text = L.t("ROOFTOP", "GANZ OBEN") if K.ph == "top" or K.f > TOP + 1 else ("◀◀ " + t if both and s < 0 else t + " ▶▶" if both else "◀ " + t if s < 0 else t + " ▶"); sign_l.modulate = UI.CREAM if K.ph != "move" else UI.ORANGE.lightened(.2); num.text = L.t("FLOOR ", "STOCK ") + "%d/%d" % [mini(K.f, TOP + 1), TOP + 1]
	sync(nodes_, S.m.map(func(a: Array) -> Array: return [a[0]]), func(a: Array) -> Node3D: var u := thing_(a[0] & 7); u.position = Vector3(99, 0, 0); return u)
	for a: Array in S.m:
		var u: Node3D = nodes_[a[0]]; var kind: int = a[0] & 7; var to := Vector3(a[1].x, .95 if kind == MELON else 0.0, a[1].y); if u.position.x > 90: u.position = to
		var mv := to - u.position; u.position = u.position.lerp(to, 1 - exp(-22 * dt))
		match kind:
			HENS: u.position.y = absf(sin(now * 13 + a[0])) * .3; if mv.length() > .01: u.rotation.y = lerp_angle(u.rotation.y, atan2(-mv.z, mv.x), k)
			MELON: u.rotation.z -= mv.x * .3; u.position.y = .95 + absf(sin(now * 7 + a[0])) * .5
			SOFA: u.rotation.y = 0.0 if -s > 0 else PI; u.rotation.z = sin(now * 20) * .02
			COINS: u.rotation.y = now * 2; u.scale = Vector3.ONE * 1.3
	for u in puffs:
		var v: Vector3 = u.get_meta("p"); u.visible = gate and K.ev == WIND and on_; v.x += dt * s * 1.5; if absf(v.x) > 1: v.x = -s
		u.set_meta("p", v); u.position = Vector3(v.x * (hw() + LAND), v.y, v.z * lerpf(GATE, hd(), .4 if absf(v.x) > .5 else 1.0))
	for i in ids:
		var f: Fig = figs[i]; var fl: int = S.p[i][2]; var b: Node3D = nodes["g%d" % i]; var gr: float = S.g[i] / 20.0; b.visible = f.visible and (fl & HOLD or gr < .98); b.position = f.position + Vector3(0, .15, .9); b.scale.x = maxf(.03, gr)
		if S.a.has(i): var dy: float = (S.a[i] - S.y) * H; f.visible = dy > -9; f.position = Vector3(S.p[i][0].x, dy, S.p[i][0].z); f.mood = "sad"
		elif Game.me.flow.phase == "play" and f.visible: if fl & HOLD: f.mood = "scared"; f.position.x += sin(now * 30 + i) * .02
var nodes_ := {}
func on_fx(e: String, a: Array) -> void:
	super(e, a)
	match e:
		"left": FX.word(self, a[1], ["Left behind!", "Vergessen!"], Game.me.color(a[0]).lightened(.25))
		"top": FX.burst(self, figs[a[0]].position + Vector3.UP * 1.5, UI.GOLD, 18, 8); figs[a[0]].act("jump")
