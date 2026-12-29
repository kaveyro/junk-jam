extends Module
# The players are the balls of a pinball table that leans towards the camera (+z). Everybody can lean a little and owns a flipper. Own ball physics in the plane, four small steps per tick.
const SLOPE := 16.0; const LEAN := 10.5; const TOP_ := 23.0; const STEPS := 4
const X := 13.0; const Z0 := -8.6; const DRAIN := 10.6
const FL := 2.55; const FR := .32; const REST := .42; const UP := -.52; const TURN := 17.0       # flipper: length, half thickness, angles, speed
const FLIPS := [[Vector2(-9.7, 7.0), 1.0], [Vector2(-2.3, 7.0), -1.0], [Vector2(2.3, 7.0), 1.0], [Vector2(9.7, 7.0), -1.0]]
const BUMPS := [[Vector2(0, -4.4), 1.15], [Vector2(-5.2, -3.0), 1.15], [Vector2(5.2, -3.0), 1.15], [Vector2(-8.9, 1.0), .95], [Vector2(8.9, 1.0), .95], [Vector2(-2.9, .6), .95], [Vector2(2.9, .6), .95]]
const WALLS := [[Vector2(-13, 5.0), Vector2(-13, -5.0), 0], [Vector2(-13, -5.0), Vector2(-9.6, -8.6), 0], [Vector2(-9.6, -8.6), Vector2(9.6, -8.6), 0], [Vector2(9.6, -8.6), Vector2(13, -5.0), 0], [Vector2(13, -5.0), Vector2(13, 5.0), 0],
	[Vector2(-13, 5.0), Vector2(-9.9, 6.8), 0], [Vector2(13, 5.0), Vector2(9.9, 6.8), 0], [Vector2(-2.2, 6.8), Vector2(0, 4.3), 1], [Vector2(0, 4.3), Vector2(2.2, 6.8), 1], [Vector2(-2.3, 7.2), Vector2(-2.3, 11.5), 0], [Vector2(2.3, 7.2), Vector2(2.3, 11.5), 0], [Vector2(-9.9, 7.2), Vector2(-9.9, 11.5), 0], [Vector2(9.9, 7.2), Vector2(9.9, 11.5), 0]]     # from, to, 1 = rubber that kicks
const AIMS := [Vector2(-7.5, -8.1), Vector2(-4.5, -8.1), Vector2(-1.5, -8.1), Vector2(1.5, -8.1), Vector2(4.5, -8.1), Vector2(7.5, -8.1)]          # cans to knock over
const POT := Vector2(0, 2.4)
enum {IN = 1, SAFE = 2}
var pl := {}
var pts := {}
var ang := [REST, REST, REST, REST]
var spin := [0.0, 0.0, 0.0, 0.0]
var bump: Array = []           # [owner, how often hit]
var down := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var pot := 0.0                 # > 0: open for so many seconds, < 0: closed
var tally := {"own": 0, "drain": 0, "pot": 0, "aim": 0, "ko": 0}
var figs := {}
var pic: Node3D
func rad() -> float: return .8 * lerpf(1, kn("size"), .8)
func owners(f: int) -> Array: return [ids[f % ids.size()]] if ids.size() <= 4 else [ids[f]] + ([ids[f + 4]] if f + 4 < ids.size() else [])

func setup() -> void:
	for k in ids.size(): var i: int = ids[k]; pts[i] = 0; pl[i] = {"p": Vector2(lerpf(-9, 9, (k + .5) / ids.size()), -6.6), "v": Vector2(rng.randf_range(-4, 4), 2), "on": true, "t": 0.0, "safe": 0.0, "cd": 0.0, "by": 0, "byt": -9.0}
	for k in BUMPS.size(): bump.append([0, 0])
	for k in lit(): var b := (k * 3) % 7; bump[b][0] = next_owner(b)
	pot = -11.0; put()
func lit() -> int: return mini(7, ids.size() + 1)              # the other lids stay grey
func next_owner(k: int) -> int:                                  # whoever has the fewest lamps is next
	var c := {}; for i in ids: c[i] = rng.randf() * .5 + (.6 if i == bump[k][0] else 0.0)
	for q in bump.size(): if q != k and c.has(bump[q][0]): c[bump[q][0]] += 1
	var b: int = ids[0]; for i in ids: if c[i] < c[b]: b = i
	return b
func twice() -> int: return 2 if left() < 20 else 1

func tick(dt: float) -> void:
	for f in 4:
		var on := false; for i: int in owners(f): if pad(i).down(0): on = true
		var old: float = ang[f]; ang[f] = move_toward(old, UP if on else REST, TURN * dt); spin[f] = (ang[f] - old) / dt
		if on and spin[f] != 0 and old == REST: snd("wood", 1.2)
	for k in 6: if down[k] > 0: down[k] -= dt
	var was := pot; pot += dt if pot < 0 else -dt
	if was < 0 and pot >= 0: pot = 9.0; snd("bell"); fx("say", [["Jackpot in the soup pot!", "Jackpot im Suppentopf!"], UI.GOLD])
	elif was > 0 and pot <= 0: pot = -12.0
	if left() < 20 and left() + dt >= 20: fx("say", [["Everything counts double!", "Alles zählt doppelt!"], UI.ORANGE]); snd("whistle")
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i); o.cd = maxf(0, o.cd - dt); o.safe = maxf(0, o.safe - dt)
		if not o.on:
			o.t -= dt
			if o.t <= 0: var s := 1.0 if rng.randf() < .5 else -1.0; o.on = true; o.safe = 1.0; o.p = Vector2(s * 11.2, -5.2); o.v = Vector2(-s * rng.randf_range(6, 13), rng.randf_range(-4, 2)); o.by = 0; snd("pop", .8); fx("out", [i, o.p])
			continue
		if p.hit[1] and o.cd <= 0: o.cd = 1.6; o.v += (p.move.normalized() if p.move.length() > .25 else Vector2.UP) * 8.5; snd("boing", 1.3); fx("nudge", [i])
	for q in STEPS: step(dt / STEPS)
	put()

func step(dt: float) -> void:
	var r := rad(); var a := ids.filter(func(i: int) -> bool: return pl[i].on); var sp := sqrt(kn("speed"))
	for i: int in a:
		var o: Dictionary = pl[i]; var m := pad(i).move; var v: Vector2 = o.v; var p: Vector2 = o.p
		v += (Vector2(0, SLOPE * lerpf(1, kn("grav"), .75)) + m * LEAN) * sp * sp * dt; v *= exp(-.22 * dt); v = v.limit_length(TOP_ * sp); p += v * dt
		for w: Array in WALLS:
			var c := Geometry2D.get_closest_point_to_segment(p, w[0], w[1]); var d := p - c; var l := d.length(); if l >= r + .15 or l < .001: continue
			var n := d / l; p = c + n * (r + .15); var s := v.dot(n); if s >= 0: continue
			v -= n * s * 1.5
			if w[2] and s < -1.5: v += n * 8.5; snd("boing", 1.6); fx("kick", [c])
			elif s < -7: snd("wood", 1.0 + absf(s) * .02)
		for k in 7:
			var b: Vector2 = BUMPS[k][0]; var d := p - b; var l := d.length(); var rr: float = BUMPS[k][1] + r; if l >= rr or l < .001: continue
			var n := d / l; p = b + n * rr; if v.dot(n) < 0: v -= n * v.dot(n) * 1.6
			v += n * 9.5; bumped(i, k)
		for k in 6:
			if down[k] > 0: continue
			var d := p - (AIMS[k] as Vector2); if d.length() >= r + .5: continue
			down[k] = 7.0; tally.aim += 1; gain(i, 1, AIMS[k]); snd("clang", 1.4); fx("can", [k]); v += d.normalized() * 4; v.y = absf(v.y) * .7
		for f in 4:
			var piv: Vector2 = FLIPS[f][0]; var sd: float = FLIPS[f][1]; var tip := piv + Vector2(cos(ang[f]) * sd, sin(ang[f])) * FL; var c := Geometry2D.get_closest_point_to_segment(p, piv, tip); var d := p - c; var l := d.length(); if l >= r + FR or l < .001: continue
			var n := d / l; p = c + n * (r + FR); var arm := c - piv; var surf: Vector2 = Vector2(-arm.y, arm.x) * spin[f] * sd; var s: float = (v - surf).dot(n); if s < 0: v -= n * s * 1.35
			if spin[f] < 0 and s < -5: snd("kick", 1.3); fx("kick", [c])
		if pot > 0 and p.distance_to(POT) < 1.0: pot = -13.0; tally.pot += 1; gain(i, 5, POT); snd("register"); fx("jack", [i]); fx("shake", [.5]); v = Vector2(rng.randf_range(-8, 8), -17)
		o.p = p; o.v = v
		if p.y > DRAIN: drain(i)
	for x in a.size(): for y in range(x + 1, a.size()):
		var u: Dictionary = pl[a[x]]; var w: Dictionary = pl[a[y]]; if not u.on or not w.on: continue
		var d: Vector2 = w.p - u.p; var l := d.length(); if l >= r * 2 or l < .001: continue
		var n := d / l; var s: float = (u.v - w.v).dot(n); u.p -= n * (r * 2 - l) / 2; w.p += n * (r * 2 - l) / 2; if s <= 0: continue
		u.v -= n * s * .93; w.v += n * s * .93
		if s > 4: u.by = a[y]; u.byt = time; w.by = a[x]; w.byt = time; snd("kick", 1.5); fx("clack", [(u.p + w.p) / 2])

func bumped(i: int, k: int) -> void:
	bump[k][1] += 1; var o: int = bump[k][0]; fx("bump", [k]); fx("act", [i, "hurt"])
	if o == i: tally.own += 1; gain(i, 3, BUMPS[k][0]); snd("ding", 1.3); bump[k][0] = 0; var grey := range(7).filter(func(q: int) -> bool: return bump[q][0] == 0 and q != k); var b: int = grey[rng.randi() % grey.size()] if grey else k; bump[b][0] = next_owner(b)
	else: snd("boing", .9 + k * .06)
func gain(i: int, n: int, at: Vector2) -> void: pts[i] += n * twice(); fx("at", [Vector3(at.x, 1.2, at.y), "+%d" % (n * twice()), Game.me.color(i).lightened(.25)])
func drain(i: int) -> void:
	var o: Dictionary = pl[i]; o.on = false; o.t = 1.3; tally.drain += 1; var x: float = clampf(o.p.x, -8, 8)
	var lose := mini(pts[i], 2); pts[i] -= lose; fx("gone", [i, o.p]); snd("fall"); if lose: fx("at", [Vector3(x, .5, 8.6), "-%d" % lose, Color("#ff6a5a")])
	if o.by and time - o.byt < 3 and o.by != i: tally.ko += 1; gain(o.by, 1, Vector2(x, 6.4))

func put() -> void:
	S = {"b": {}, "f": ang.duplicate(), "u": bump, "d": down.map(func(x: float) -> bool: return x > 0), "j": pot, "s": pts}
	for i in ids: var o: Dictionary = pl[i]; S.b[i] = [o.p, o.v, int(o.on) * IN | int(o.safe > 0) * SAFE]
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return str(S.s[id]) if S.has("s") else ""

var mind := {}
func bot(id: int, p: Pad, dt: float) -> void:
	if not mind.has(id): mind[id] = {"w": 0.0, "h": 0.0}
	var m: Dictionary = mind[id]; m.w -= dt; m.h -= dt; var o: Dictionary = pl[id]; p.press(0, m.h > 0); p.press(1, false)
	if m.w <= 0:                                                   # is a ball on my flipper?
		for f in 4:
			if not id in owners(f): continue
			var piv: Vector2 = FLIPS[f][0]; var sd: float = FLIPS[f][1]
			for i in ids:
				var q: Vector2 = pl[i].p + pl[i].v * .06; var x := (q.x - piv.x) * sd
				if pl[i].on and x > .7 and x < 3.3 and q.y > piv.y - 1.3 and q.y < piv.y + 1.5 and pl[i].v.y > -2 and rng.randf() < (.4 if i == id else .12): m.h = .16; m.w = rng.randf_range(.35, .7)
	if not o.on: return
	var to := Vector2(o.p.x, -9); var bd := INF
	for k in 7: if bump[k][0] == id: var l: float = o.p.distance_to(BUMPS[k][0]); if l < bd: bd = l; to = BUMPS[k][0]
	if pot > 1 and o.p.distance_to(POT) < 7: to = POT
	var d: Vector2 = to - o.p; if o.p.y > 4.5 and o.v.y > 0: d = Vector2(signf(o.p.x) * (3.2 if absf(o.p.x) < 6 else 8.8) - o.p.x, -1)      # rather over a flipper than between them
	p.move = Vector2(clampf(d.x * .5 - o.v.x * .08, -1, 1), clampf(d.y * .3, -1, 1)).limit_length(1)
	if o.cd <= 0 and (d.length() < 5 and rng.randf() < .02 or o.p.y > 7.6 and rng.randf() < .1): p.tap(1)

func build() -> void: pic = load("res://modules/pinball/view.gd").new(); pic.m = self; add_child(pic); pic.start()
func view(dt: float) -> void: pic.show_all(dt)
func on_fx(n: String, a: Array) -> void: if pic: pic.effect(n, a)
