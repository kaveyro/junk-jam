extends RefCounted
# Everything that can be built into the course: size in cells, how often it can be turned, and its model. Shared by rules and picture.
enum {PLANK, BOOKS, SAW, SPRING, JAM, FAN, BOOT, TRAP, TOASTER, SOAP, LIFT, PINS, BISCUIT, CRACKER}
const T := {
	PLANK: {"n": ["Plank", "Brett"], "s": [3, 1], "r": 2, "q": 3},
	BOOKS: {"n": ["Books", "Bücher"], "s": [2, 2], "r": 1, "q": 2},
	SAW: {"n": ["Saw", "Säge"], "s": [2, 2], "r": 1, "q": 3},
	SPRING: {"n": ["Spring", "Sprungfeder"], "s": [1, 1], "r": 1, "q": 2},
	JAM: {"n": ["Jam toast", "Marmeladenbrot"], "s": [3, 1], "r": 1, "q": 2},
	FAN: {"n": ["Fan", "Ventilator"], "s": [1, 1], "r": 4, "q": 3},
	BOOT: {"n": ["Swinging boot", "Pendelstiefel"], "s": [1, 1], "r": 1, "q": 3},
	TRAP: {"n": ["Mousetrap", "Mausefalle"], "s": [1, 1], "r": 1, "q": 3},
	TOASTER: {"n": ["Toaster cannon", "Toastkanone"], "s": [1, 1], "r": 2, "q": 3},
	SOAP: {"n": ["Soap", "Seife"], "s": [3, 1], "r": 1, "q": 2},
	LIFT: {"n": ["Sardine lift", "Sardinenlift"], "s": [3, 1], "r": 1, "q": 2},
	PINS: {"n": ["Pincushion", "Nadelkissen"], "s": [1, 1], "r": 1, "q": 3},
	BISCUIT: {"n": ["Crumbly biscuit", "Krümelkeks"], "s": [2, 1], "r": 1, "q": 2},
	CRACKER: {"n": ["Firecracker: clears the spot", "Böller: räumt auf"], "s": [1, 1], "r": 1, "q": 1}}
const DIRS := [Vector2.RIGHT, Vector2.UP, Vector2.LEFT, Vector2.DOWN]      # y points up here
# --- timing of what moves; every computer works it out from the clock
const ROPE := 3.1; const SWING := 1.2; const BEAT := 2.7
const SHOT := 3.0; const TOAST := 9.0
const RISE := 4.0; const RIDE := 5.2
const CRUMB := .55; const BACK := 3.2
# --- base courses: [x0, x1, top] and the look of the pillar. The first one is the start, the last one the finish.
const MAPS := [
	[[-13, -9, 0, 0], [-5, -2, 0, 1], [2, 5, 1, 2], [9, 13, 1, 3]],
	[[-13, -9, -3, 0], [-6, -4, -1, 2], [-1, 2, 1, 1], [5, 6, 3, 2], [9, 13, 4, 3]],
	[[-13, -9, 4, 0], [-5, -3, 2, 1], [0, 1, 3, 2], [4, 6, -1, 1], [9, 13, -2, 3]],
	[[-13, -9, 1, 0], [-6, -5, 3, 2], [-2, 2, -2, 1], [4, 6, 0, 2], [9, 13, 2, 3]]]

static func size(k: int, r: int) -> Vector2i: var s: Array = T[k].s; return Vector2i(s[1], s[0]) if r % 2 and s[0] != s[1] else Vector2i(s[0], s[1])
static func mid(o: Array) -> Vector2: var s := size(o[1], o[4]); return Vector2(o[2] + s.x / 2.0, o[3] + s.y / 2.0)         # o = [number, kind, cell x, cell y, turn, owner]
static func swing(n: int, t: float) -> float: return SWING * sin(TAU * t / BEAT + n * 1.7)
static func boot(m: Vector2, n: int, t: float) -> Vector2: var a := swing(n, t); return m + Vector2(sin(a), -cos(a)) * ROPE
static func lift(n: int, t: float) -> float: return RISE * (.5 - .5 * cos(TAU * t / RIDE + n * .9))
static func toast(n: int, t: float) -> float: return fposmod(t + n * .61, SHOT) * TOAST - .4                             # way since the muzzle

# ---------------------------------------------------------------- models, centred on the middle of their cells
const RED := Color("#d9503a"); const WOOD := Color("#c98d53"); const STEEL := Color("#b4bcc4"); const INK := Color("#3a2a24"); const WHITE := Color("#f6ead0")
static func model(k: int, r := 0) -> Node3D:
	var x := Node3D.new(); var flat := Vector3(PI / 2, 0, 0)
	match k:
		PLANK:
			var g := Node3D.new(); x.add_child(g); if r % 2: g.rotation.z = PI / 2
			var y := .25 if r % 2 == 0 else 0.0
			Make.box(g, Vector3(3, .5, 2.2), WOOD, Vector3(0, y, 0), .09, .7); for s: float in [-.3, .35]: Make.box(g, Vector3(2.96, .03, .06), WOOD.darkened(.25), Vector3(0, y + .01, 1.09 + s * .0), .01); Make.box(g, Vector3(2.7, .05, .04), WOOD.darkened(.22), Vector3(0, y + s * .35, 1.1), .01)
			for s: float in [-1.25, 1.25]: Make.add(g, Make.ball(.1), Make.mat(STEEL, .3, 0, .4), Vector3(s, y, 1.1), Vector3(1, 1, .5))
		BOOKS:
			for i in 4: var w := 1.98 - (i % 2) * .16; Make.box(x, Vector3(w, .5, 1.9), [RED, Color("#1f8a83"), Color("#e8ac34"), Color("#4a7fc0")][i], Vector3((i % 2) * .05, -.75 + i * .5, 0), .07); Make.box(x, Vector3(w - .3, .34, .1), WHITE, Vector3(.12 + (i % 2) * .05, -.75 + i * .5, .93), .02)
		SAW:
			var d := Node3D.new(); d.name = "spin"; x.add_child(d); Make.add(d, Make.tube(.84, .84, .12, 28), Make.mat(STEEL, .25, 0, .45), Vector3.ZERO, Vector3.ONE, flat)
			for i in 12: var a := TAU * i / 12; var t := Make.add(d, Make.tube(0, .17, .3, 3), Make.mat(STEEL.lightened(.25), .25, 0, .3), Vector3(cos(a) * .87, sin(a) * .87, 0), Vector3(1, 1, .4)); t.rotation.z = a - PI / 2 - .5
			Make.add(d, Make.tube(.42, .42, .2, 20), Make.mat(RED), Vector3.ZERO, Vector3.ONE, flat); Make.add(d, Make.tube(.13, .13, .3, 6), Make.mat(INK), Vector3.ZERO, Vector3.ONE, flat); for i in 3: Make.add(d, Make.ball(.08), Make.mat(WHITE), Vector3(cos(i * 2.1) * .28, sin(i * 2.1) * .28, .1))
		SPRING:
			Make.box(x, Vector3(.96, .16, 1.3), INK.lightened(.15), Vector3(0, -.42, 0), .06); var g := Node3D.new(); g.name = "pad"; x.add_child(g); g.position.y = -.35
			for i in 4: Make.add(g, Make.ring(.24, .34), Make.mat(STEEL, .25, 0, .4), Vector3(0, .1 + i * .13, 0), Vector3(1, .8, 1.3), Vector3(.12, 0, 0))
			Make.box(g, Vector3(.98, .18, 1.4), Color("#ee4b7a"), Vector3(0, .58, 0), .08); Make.box(g, Vector3(.5, .03, .7), WHITE, Vector3(0, .68, 0), .01)
		JAM:
			Make.box(x, Vector3(3, .42, 2.1), Color("#c98a45"), Vector3(0, .2, 0), .16, .9); Make.box(x, Vector3(2.8, .16, 1.9), Color("#b8213f"), Vector3(0, .44, 0), .08, .12)
			for i in 6: Make.add(x, Make.ball(.2), Make.mat(Color("#b8213f"), .12), Vector3(-1.2 + i * .48, .3 - (i * 7 % 4) * .06, 1.0), Vector3(.9, 1.0 + (i * 5 % 3) * .5, .5))
			for i in 5: Make.add(x, Make.ball(.1), Make.mat(Color("#e8506a"), .15), Vector3(-1.1 + i * .55, .52, -.4 + (i % 3) * .4), Vector3(1.4, .5, 1.2))
		FAN:
			var g := Node3D.new(); x.add_child(g); g.rotation.z = r * PI / 2; Make.box(g, Vector3(.55, .92, .92), Color("#5fb0a8"), Vector3(-.2, 0, 0), .16)
			Make.add(g, Make.ring(.4, .5), Make.mat(WHITE), Vector3(.3, 0, 0), Vector3.ONE, Vector3(0, 0, PI / 2)); var b := Node3D.new(); b.name = "blade"; b.position.x = .28; g.add_child(b)
			for i in 3: Make.add(b, Make.round_box(Vector3(.05, .42, .2), .02), Make.mat(Color("#f2b134")), Vector3(0, cos(i * 2.09) * .22, sin(i * 2.09) * .22), Vector3.ONE, Vector3(i * 2.09, .5, 0))
			Make.add(b, Make.ball(.1), Make.mat(RED))
		BOOT:
			Make.box(x, Vector3(.6, .28, .8), WOOD.darkened(.25), Vector3.ZERO, .1); Make.add(x, Make.tube(.16, .16, 1.0, 14), Make.mat(STEEL, .3, 0, .4), Vector3.ZERO, Vector3.ONE, flat)
			var g := Node3D.new(); g.name = "rope"; x.add_child(g); Make.add(g, Make.pill(.055, ROPE - .3), Make.mat(WHITE, .9), Vector3(0, -(ROPE - .3) / 2, 0)); var c := Color("#8a4a2c")
			Make.box(g, Vector3(.55, 1.0, .62), c, Vector3(-.1, -ROPE + .28, 0), .2); Make.box(g, Vector3(1.15, .5, .66), c, Vector3(.18, -ROPE - .22, 0), .22); Make.box(g, Vector3(1.25, .16, .72), INK, Vector3(.18, -ROPE - .5, 0), .07); Make.box(g, Vector3(.66, .18, .72), c.lightened(.25), Vector3(-.1, -ROPE + .75, 0), .08)
			for i in 3: Make.box(g, Vector3(.3, .05, .05), WHITE, Vector3(.08, -ROPE + .5 - i * .2, .32), .02)
		TRAP:
			Make.box(x, Vector3(.98, .2, 1.4), WOOD.lightened(.15), Vector3(0, -.4, 0), .06, .8); Make.box(x, Vector3(.26, .16, .3), Color("#ffcf3a"), Vector3(.1, -.24, .1), .05); var g := Node3D.new(); g.name = "bar"; g.position = Vector3(0, -.27, 0); x.add_child(g)
			for s: float in [-.5, .5]: Make.add(g, Make.pill(.045, .5), Make.mat(STEEL, .25, 0, .4), Vector3(-.23, 0, s), Vector3.ONE, Vector3(0, 0, PI / 2))
			Make.add(g, Make.pill(.06, 1.1), Make.mat(RED), Vector3(-.45, 0, 0), Vector3.ONE, flat); Make.add(x, Make.tube(.1, .1, 1.1, 10), Make.mat(STEEL, .3, 0, .4), Vector3(0, -.27, 0), Vector3.ONE, flat)
		TOASTER:
			var g := Node3D.new(); x.add_child(g); if r % 2: g.rotation.y = PI
			Make.box(g, Vector3(.92, .94, 1.2), Color("#d6dde0"), Vector3(-.03, 0, 0), .24, .18); Make.box(g, Vector3(.1, .66, .3), INK, Vector3(.42, 0, 0), .04); Make.box(g, Vector3(.7, .1, 1.24), RED, Vector3(-.03, -.28, 0), .04); Make.box(g, Vector3(.12, .12, .1), INK, Vector3(-.2, .2, .62), .03); Make.add(g, Make.ball(.09), Make.mat(Color("#ffb03a"), .4, 1.2), Vector3(.1, .2, .6))
		SOAP:
			Make.box(x, Vector3(3, .5, 2.0), Color("#8fd6d0"), Vector3(0, .25, 0), .24, .1); Make.box(x, Vector3(1.6, .06, .9), Color("#c6f0ea"), Vector3(0, .49, 0), .03, .1)
			for i in 7: Make.add(x, Make.ball(.1 + (i * 3 % 4) * .05), Make.mat(Color("#eefaff"), .1), Vector3(-1.4 + i * .46, .1 + (i * 5 % 3) * .14, 1.02))
		LIFT:
			Make.box(x, Vector3(3, .5, 2.0), Color("#d8a83a"), Vector3(0, .25, 0), .2, .25); Make.box(x, Vector3(2.7, .06, 1.7), Color("#8f9aa4"), Vector3(0, .49, 0), .03, .3); Make.box(x, Vector3(1.9, .26, .06), RED, Vector3(0, .24, 1.0), .03); Make.add(x, Make.ball(.13), Make.mat(WHITE), Vector3(-.2, .25, 1.03), Vector3(2.4, .8, .3)); Make.add(x, Make.tube(0, .15, .2, 3), Make.mat(WHITE), Vector3(.2, .25, 1.03), Vector3(1, 1, .3), Vector3(0, 0, PI / 2))
			for s: float in [-1.4, 1.4]: Make.add(x, Make.pill(.04, 9), Make.mat(WHITE, .9), Vector3(s, 4.9, -.7))
		PINS:
			Make.add(x, Make.ball(.36), Make.mat(Color("#c0304a"), .9), Vector3.ZERO, Vector3(1, .9, 1))
			for i in 14: var a := i * 2.4; var h := 1 - (i + .5) / 7.0; var d := Vector3(cos(a) * sqrt(1 - h * h), h, sin(a) * sqrt(1 - h * h)); var n := Make.add(x, Make.pill(.022, .3), Make.mat(STEEL.lightened(.2), .2, 0, .4), d * .42); n.quaternion = Quaternion(Vector3.UP, d) if d.y > -.99 else Quaternion(); Make.add(x, Make.ball(.065), Make.mat([Color("#ffd84a"), Color("#6fd0e0"), WHITE][i % 3]), d * .56)
		BISCUIT:
			var g := Node3D.new(); g.name = "cookie"; x.add_child(g)
			for s: float in [-.5, .5]: Make.box(g, Vector3(.99, .46, 1.9), Color("#d79a4e"), Vector3(s, .25, 0), .14, .95); for q in 4: Make.add(g, Make.ball(.1), Make.mat(Color("#5a3420")), Vector3(s + (q % 2) * .4 - .2, .5, (q / 2) * .8 - .4), Vector3(1.2, .5, 1.2)); Make.add(g, Make.ball(.09), Make.mat(Color("#5a3420")), Vector3(s + (q - 1.5) * .22, .2 + (q % 2) * .14, .94), Vector3(1, 1, .5))
		CRACKER:
			Make.add(x, Make.tube(.24, .24, .8, 18), Make.mat(RED), Vector3(0, -.08, 0), Vector3.ONE, Vector3(0, 0, -.25)); for y: float in [-.3, .15]: Make.add(x, Make.tube(.25, .25, .09, 18), Make.mat(Color("#f2b134")), Vector3(y * .25, y - .05, 0), Vector3.ONE, Vector3(0, 0, -.25))
			Make.add(x, Make.pill(.03, .34), Make.mat(WHITE, .9), Vector3(.17, .42, 0), Vector3.ONE, Vector3(0, 0, -.6)); Make.add(x, Make.ball(.09), Make.mat(Color("#ffd84a"), .3, 2.0), Vector3(.27, .55, 0))
	return x
