class_name SGuns
# The toy guns: numbers and looks. d damage, c seconds per shot, auto, mag, rel reload, sp spread, mv spread while running, up/si recoil, zoom, spd running speed,
# n + ps pellets, fall [from, to, least], head factor. shot "" = hits at once, "ball" = flies (vel, grav, boom radius, bounces), "melee" (reach), "roll" (paint roller).
const T := {
	"cork": {"name": ["Cork Popper", "Korkenknaller"], "d": 27, "c": .19, "mag": 9, "rel": 1.2, "sp": .005, "mv": .018, "up": .02, "si": .005, "zoom": 1.2, "col": "#d9a566", "snd": ["pop", .9]},
	"rifle": {"name": ["Foam Rifle", "Schaumgewehr"], "d": 23, "c": .108, "auto": true, "mag": 25, "rel": 1.9, "sp": .004, "mv": .05, "up": .0105, "si": .0055, "zoom": 1.35, "spd": .94, "col": "#ff8a2a", "snd": ["rifle", 1.15]},
	"smg": {"name": ["Pea Zip", "Erbsenflitzer"], "d": 14, "c": .07, "auto": true, "mag": 34, "rel": 1.6, "sp": .013, "mv": .012, "up": .006, "si": .005, "zoom": 1.15, "spd": 1.04, "fall": [10, 26, .5], "col": "#5fc24a", "snd": ["smg", 1.2]},
	"straw": {"name": ["Long Straw", "Langer Strohhalm"], "d": 85, "c": 1.15, "mag": 4, "rel": 2.4, "sp": .055, "mv": .06, "ads": .01, "up": .05, "si": .01, "zoom": 3.4, "spd": .88, "head": 2.0, "col": "#ff7fb6", "snd": ["sniper", 1.2]},
	"corn": {"name": ["Popcorn Pan", "Popcornpuste"], "d": 11, "c": .8, "mag": 5, "rel": 2.1, "sp": .012, "mv": .01, "up": .045, "si": .012, "zoom": 1.15, "n": 9, "ps": .062, "fall": [6, 17, .2], "head": 1.25, "col": "#ffe9a0", "snd": ["boom", 1.9]},
	"toast": {"name": ["Toaster", "Toaster"], "d": 42, "c": .75, "mag": 4, "rel": 1.9, "sp": .01, "mv": .015, "up": .04, "si": .005, "zoom": 1.15, "n": 2, "ps": .03, "shot": "ball", "vel": 27.0, "grav": 2.0, "col": "#c07a3a", "snd": ["ding", .8]},
	"staple": {"name": ["Stapler", "Tacker"], "d": 19, "c": .125, "auto": true, "mag": 16, "rel": 1.3, "sp": .009, "mv": .02, "up": .008, "si": .009, "zoom": 1.2, "col": "#c9ced8", "snd": ["tick", .7]},
	"balloon": {"name": ["Water Balloons", "Wasserbomben"], "d": 72, "c": .85, "mag": 3, "rel": 1.8, "sp": .008, "mv": .01, "up": .03, "si": .004, "zoom": 1.0, "shot": "ball", "vel": 17.0, "grav": 15.0, "boom": 2.7, "col": "#46b4ff", "snd": ["whoosh", 1.0]},
	"duck": {"name": ["Duck Launcher", "Entenwerfer"], "d": 90, "c": 1.0, "mag": 2, "rel": 2.0, "sp": .006, "mv": .01, "up": .05, "si": .008, "zoom": 1.15, "shot": "ball", "vel": 21.0, "grav": 13.0, "boom": 3.0, "hop": 2, "spd": .92, "col": "#f7c325", "snd": ["kick", 1.5]},
	"band": {"name": ["Rubber Band Six", "Gummiband-Colt"], "d": 46, "c": .4, "mag": 6, "rel": 1.7, "sp": .003, "mv": .028, "up": .036, "si": .008, "zoom": 1.4, "col": "#9a5be0", "snd": ["laser", .8]},
	"pan": {"name": ["Frying Pan", "Bratpfanne"], "d": 60, "c": .55, "mag": 0, "rel": .0, "sp": .0, "mv": .0, "up": .02, "si": .02, "zoom": 1.0, "shot": "melee", "reach": 2.3, "spd": 1.08, "col": "#4c4a52", "snd": ["whoosh", .9]},
	"plunger": {"name": ["The Plunger", "Der Pümpel"], "d": 150, "c": .7, "mag": 0, "rel": .0, "sp": .0, "mv": .0, "up": .02, "si": .02, "zoom": 1.0, "shot": "melee", "reach": 2.5, "spd": 1.14, "col": "#ee4b3a", "snd": ["whoosh", 1.1]},
	"spray": {"name": ["Squirt Gun", "Spritzpistole"], "d": 26, "c": .115, "auto": true, "mag": 36, "rel": 1.3, "sp": .03, "mv": .012, "up": .004, "si": .004, "zoom": 1.0, "shot": "ball", "vel": 20.0, "grav": 16.0, "paint": .95, "col": "#ffffff", "snd": ["splash", 2.0]},
	"roller": {"name": ["Paint Roller", "Farbrolle"], "d": 70, "c": .1, "auto": true, "mag": 0, "rel": .0, "sp": .0, "mv": .0, "up": .0, "si": .0, "zoom": 1.0, "shot": "roll", "reach": 1.7, "paint": 1.15, "spd": 1.02, "col": "#ffffff", "snd": ["step", .6]},
	"bucket": {"name": ["Bucket Tosser", "Eimerschleuder"], "d": 38, "c": .7, "mag": 8, "rel": 1.6, "sp": .01, "mv": .01, "up": .03, "si": .005, "zoom": 1.0, "n": 3, "ps": .1, "shot": "ball", "vel": 15.0, "grav": 15.0, "paint": 1.5, "col": "#ffffff", "snd": ["splash", .9]}}
const ID := ["cork", "rifle", "smg", "straw", "corn", "toast", "staple", "balloon", "duck", "band", "pan", "plunger", "spray", "roller", "bucket"]
const THROW := {"smoke": [15.0, 14.0], "flash": [17.0, 14.0], "blob": [15.0, 14.0]}      # abilities that are thrown: speed, gravity
const AB := {"smoke": ["Flour bomb", "Mehlbombe"], "flash": ["Flashbulb", "Blitzbirne"], "dash": ["Dash", "Sprint"], "heal": ["Hot soup", "Heiße Suppe"], "shield": ["Pot lid", "Topfdeckel"], "blob": ["Paint bomb", "Farbbombe"]}
static var _nodes := {}
static func g(i: int) -> Dictionary: return T[ID[i]]
static func no(n: String) -> int: return ID.find(n)

static func pellet(seat: int, n: int, i: int, ps: float) -> Vector2:       # same on every computer
	var h := hash(seat * 7919 + n * 131 + i * 17); var r := sqrt(float(h % 1000) / 1000.0) * ps; var a := float(h / 1000 % 1000) / 1000.0 * TAU
	return Vector2(cos(a), sin(a)) * r

static func dir(yaw: float, pitch: float) -> Vector3: return Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))

# Every gun is one mesh. The muzzle looks along +z, the hand is at the origin. "muz" of the table below: where the shot leaves.
const MUZ := {"cork": .5, "rifle": .95, "smg": .62, "straw": 1.35, "corn": .8, "toast": .42, "staple": .52, "balloon": .4, "duck": .85, "band": .6, "pan": .9, "plunger": 1.0, "spray": .62, "roller": .9, "bucket": .6}
static func model(i: int, tint := Color.WHITE) -> ArrayMesh:
	var k: String = ID[i] + tint.to_html()
	if _nodes.has(k): return _nodes[k]
	var b := SBake.new(); var c := Color(T[ID[i]].col); var dk := Color("#3b3540"); var or_ := Color("#ff7a1f"); var cr := Color("#f4e6c4")
	if T[ID[i]].has("paint"): c = tint
	var fwd := Basis(Vector3.RIGHT, PI / 2)
	match ID[i]:
		"cork":
			b.box(Vector3(.09, .24, .12), Vector3(0, -.08, .02), Color("#8c4a2a"), 0, .03, Vector3(.25, 0, 0)); b.cyl(.06, .075, .42, Vector3(0, .08, .22), c, 0, 14, fwd); b.cyl(.055, .035, .12, Vector3(0, .08, .47), cr, 0, 12, fwd); b.box(Vector3(.05, .05, .1), Vector3(0, .17, .05), dk, 0, .015)
		"rifle":
			b.box(Vector3(.13, .17, .62), Vector3(0, .07, .22), c, 0, .035); b.box(Vector3(.1, .2, .26), Vector3(0, .03, -.24), Color("#2f7fe0"), 0, .04); b.box(Vector3(.09, .22, .1), Vector3(0, -.1, .0), dk, 0, .03, Vector3(.3, 0, 0))
			b.box(Vector3(.08, .28, .13), Vector3(0, -.12, .27), Color("#2f7fe0"), 0, .03, Vector3(-.2, 0, 0)); b.cyl(.05, .05, .36, Vector3(0, .09, .68), cr, 0, 14, fwd); b.cyl(.065, .065, .1, Vector3(0, .09, .88), or_, 0, 14, fwd); b.box(Vector3(.05, .07, .22), Vector3(0, .19, .14), dk, 0, .02)
		"smg":
			b.box(Vector3(.13, .19, .42), Vector3(0, .07, .14), c, 0, .05); b.box(Vector3(.09, .2, .1), Vector3(0, -.1, .02), dk, 0, .03, Vector3(.2, 0, 0)); b.ball(.07, Vector3(0, .19, .06), Color(.75, .95, .6), 0); for q in 5: b.ball(.027, Vector3(sin(q * 2.0) * .04, .21 + cos(q * 3.0) * .03, .06 + sin(q * 1.3) * .04), Color("#3f8f2f"), 0)
			b.cyl(.04, .05, .26, Vector3(0, .08, .46), Color("#f7c325"), 0, 12, fwd); b.cyl(.06, .05, .05, Vector3(0, .08, .6), or_, 0, 12, fwd)
		"straw":
			b.cyl(.045, .045, 1.5, Vector3(0, .08, .62), cr, 0, 12, fwd); for q in 7: b.cyl(.048, .048, .09, Vector3(0, .08, .02 + q * .2), c, 0, 12, fwd)
			b.cyl(.06, .06, .3, Vector3(0, .2, .12), dk, 0, 12, fwd); b.cyl(.075, .06, .06, Vector3(0, .2, .28), Color("#35c8d8"), 0, 12, fwd); b.box(Vector3(.08, .2, .09), Vector3(0, -.06, .0), Color("#35c8d8"), 0, .03, Vector3(.25, 0, 0)); b.box(Vector3(.09, .16, .3), Vector3(0, .02, -.25), Color("#35c8d8"), 0, .04)
		"corn":
			b.box(Vector3(.1, .15, .4), Vector3(0, .03, -.12), Color("#8c4a2a"), 0, .04); b.cyl(.17, .1, .5, Vector3(0, .08, .42), Color("#ee4b3a"), 0, 16, fwd); for q in 4: b.cyl(.128 + q * .018, .12 + q * .018, .05, Vector3(0, .08, .28 + q * .12), cr, 0, 16, fwd)
			for q in 9: b.ball(.055, Vector3(sin(q * 2.4) * .1, .08 + cos(q * 2.4) * .1, .66), Color("#fff3c4"), 0)
		"toast":
			b.box(Vector3(.34, .3, .4), Vector3(0, .06, .16), Color("#d9dde4"), 7, .08); b.box(Vector3(.36, .06, .42), Vector3(0, -.1, .16), dk, 0, .03); for q: float in [-.07, .07]: b.box(Vector3(.05, .22, .12), Vector3(q, .08, .38), Color("#c98a45"), 0, .02); b.box(Vector3(.05, .05, .08), Vector3(.2, .1, .1), or_, 0, .02)
		"staple":
			b.box(Vector3(.1, .09, .56), Vector3(0, .13, .2), Color("#ee4b3a"), 0, .035, Vector3(-.1, 0, 0)); b.box(Vector3(.09, .06, .54), Vector3(0, .04, .2), c, 7, .02); b.box(Vector3(.11, .05, .6), Vector3(0, -.06, .18), dk, 0, .02)
		"balloon":
			b.ball(.17, Vector3(0, .1, .2), c, 0); b.cyl(.0, .04, .07, Vector3(0, .27, .2), c, 0, 8)
		"duck":
			b.cyl(.13, .13, .8, Vector3(0, .12, .35), Color("#3fae55"), 0, 16, fwd); b.cyl(.16, .14, .1, Vector3(0, .12, .76), or_, 0, 16, fwd); b.ball(.12, Vector3(0, .13, .72), c, 0); b.ball(.05, Vector3(0, .11, .86), or_, 0); b.box(Vector3(.08, .2, .1), Vector3(0, -.08, .1), dk, 0, .03); b.box(Vector3(.05, .1, .14), Vector3(0, .3, .2), dk, 0, .02)
		"band":
			b.box(Vector3(.07, .1, .5), Vector3(0, .1, .22), Color("#d9a566"), 1, .02); b.box(Vector3(.08, .24, .11), Vector3(0, -.06, .0), Color("#8c4a2a"), 1, .03, Vector3(.3, 0, 0)); b.box(Vector3(.09, .02, .5), Vector3(0, .165, .24), c, 0, .01); b.cyl(.075, .075, .12, Vector3(0, .09, .12), c, 0, 6, fwd)
		"pan":
			b.cyl(.035, .03, .45, Vector3(0, .02, .2), Color("#8c4a2a"), 0, 10, fwd); b.cyl(.27, .22, .07, Vector3(0, .02, .66), c, 7, 24, Basis(Vector3.BACK, PI / 2)); b.cyl(.235, .235, .072, Vector3(-.004, .02, .66), Color("#2b2830"), 0, 24, Basis(Vector3.BACK, PI / 2))
		"plunger":
			b.cyl(.03, .03, .8, Vector3(0, .04, .3), Color("#d9a566"), 1, 10, fwd); b.cyl(.06, .13, .1, Vector3(0, .04, .74), c, 0, 18, fwd); b.cyl(.19, .11, .14, Vector3(0, .04, .85), c, 0, 18, fwd)
		"spray":
			b.box(Vector3(.12, .16, .4), Vector3(0, .07, .15), cr, 0, .05); b.box(Vector3(.09, .22, .1), Vector3(0, -.1, .02), dk, 0, .03, Vector3(.25, 0, 0)); b.cyl(.09, .09, .26, Vector3(0, .22, .02), c, 0, 14, fwd); b.cyl(.03, .05, .26, Vector3(0, .09, .46), dk, 0, 12, fwd); b.cyl(.05, .05, .06, Vector3(0, .09, .6), c, 0, 12, fwd)
		"roller":
			b.cyl(.035, .035, .6, Vector3(0, .0, .2), Color("#d9a566"), 1, 10, fwd); b.box(Vector3(.4, .04, .04), Vector3(.0, .02, .56), dk, 0, .01); b.cyl(.13, .13, .72, Vector3(0, -.02, .72), c, 8, 18, Basis(Vector3.BACK, PI / 2))
		"bucket":
			b.cyl(.21, .15, .36, Vector3(0, .1, .25), Color("#d9dde4"), 7, 18, Basis(Vector3.RIGHT, .9)); b.cyl(.19, .19, .02, Vector3(0, .2, .39), c, 0, 18, Basis(Vector3.RIGHT, .9))
	_nodes[k] = b.done()
	return _nodes[k]
