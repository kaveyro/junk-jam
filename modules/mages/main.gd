extends Arena
# Junk wizards on a hotplate. Fireballs hurt little but push; every ring that starts to glow makes the safe part smaller.
# Phases (K.ph): ready -> fight -> won -> shop -> ready ...    The picture lives in view.gd.
const S_ := preload("res://modules/mages/spells.gd")
const T := S_.T
# A step takes 0.12 s to full speed, a push of 9 slides 3.5 m on healthy legs and 8 m on weak ones: enough to cross half the plate.
const WALK := 5.6; const ACC := 46.0
const SLIDE := 2.5            # how fast a push dies on the ground (1/s); in the air almost nothing brakes
const GRAV := 26.0
const BURN := 24.0            # health per second on a glowing ring: about four seconds to live, long enough to crawl back
const HEALTH := 100.0
const PLACE := {true: [4, 2, 1, 0], false: [6, 5, 4, 3, 2, 1, 0, 0]}      # points for outliving others, small and big groups
var hp := {}
var own := {}                 # seat -> [level of A, spell B, level, spell C, level, thermos, soles, mitts]
var pts := {}
var coin := {}
var offer := {}               # seat -> [[spell, level, price, bought], ...]
var cur := {}                 # cursor in the shop
var shots: Array = []         # flying things {n, k, p, v, own, lv, t, hit}
var wells: Array = []         # [n, pos, time, owner, level]
var irons: Array = []         # [n, pos, time, owner, level]
var fallen: Array = []        # seats in the order they went out
var kills := {}
var dealt := {}
var n := 0
var pt := 0.0                 # time in this phase
var safe := 8.0
var next := 0.0               # when the next ring heats up
var step_i := 0
var warn := 0.0
var pic: Node3D

func rounds() -> int: return 5 if ids.size() <= 4 else 4
func r0() -> float: return (6.2 + .42 * ids.size()) * lerpf(1, kn("size"), .4)
func rim() -> float: return K.R + 3.4
static func v3(v: Vector2, y := 0.0) -> Vector3: return Vector3(v.x, y, v.y)
static func v2(v: Vector3) -> Vector2: return Vector2(v.x, v.z)
func face(i: int) -> Vector2: return Vector2(sin(pl[i].f), cos(pl[i].f))

# ---------------------------------------------------------------- run
func setup() -> void:
	phased = true; fence = false; K = {"R": r0(), "ph": "ready", "r": 1, "of": rounds(), "own": own, "pts": pts, "coin": coin, "offer": offer, "pil": [], "last": false}
	for i in ids: own[i] = [1, S_.POOF, 1, -1, 0, 0, 0, 0]; pts[i] = 0; coin[i] = 0; dealt[i] = 0.0; cur[i] = 0; offer[i] = []
	new_round()

func new_round() -> void:
	var spot := ids.duplicate(); var a0 := rng.randf() * TAU; shots.clear(); wells.clear(); irons.clear(); fallen.clear(); kills.clear(); safe = K.R; next = 6.5; step_i = 0; warn = 0
	K.pil = []                                                  # salt shakers from round two on: cover, and something to bank a ball off
	if K.r % 2 == 0: for k in 2 + int(ids.size() > 4): K.pil.append(Vector2.from_angle(a0 + TAU * k / (2 + int(ids.size() > 4))) * K.R * .42)
	for k in ids.size():
		var j := rng.randi_range(k, ids.size() - 1); var x: int = spot[k]; spot[k] = spot[j]; spot[j] = x
		var i: int = spot[k]; var p: Vector2 = Vector2.from_angle(a0 + .5 + TAU * k / ids.size()) * K.R * .72; var o := add_pl(i, v3(p), atan2(-p.x, -p.y))
		o.merge({"m": Vector2.ZERO, "w": Vector2.ZERO, "vy": 0.0, "c": [0.0, 0.0, 0.0], "lid": 0.0, "skate": 0.0, "by": 0, "byt": -9.0, "ang": 0.0, "burn": false}); hp[i] = top(i); kills[i] = 0
	phase("ready", 1.7)
	if K.r > 1: fx("say", [["Last round: double points!", "Letzte Runde: doppelte Punkte!"] if K.last else ["Round %d" % K.r, "Runde %d" % K.r], UI.GOLD])
	put()

func phase(s: String, secs: float) -> void: K.ph = s; pt = 0; limit = time + secs; if is_inside_tree(): touch()
func top(i: int) -> float: return HEALTH + 25 * own[i][5]

func tick(dt: float) -> void:
	pt += dt
	match K.ph:
		"ready":
			for i in ids: move(i, pad(i), dt, .5)
			bodies(); put()
			if time >= limit: phase("fight", 34.0); snd("go", 1.3)
		"fight": fight(dt); put()
		"won":
			for i in alive(): move(i, pad(i), dt, .6); hp[i] = maxf(hp[i], 1)
			things(dt); bodies(); put()
			if time >= limit:
				if K.r >= rounds(): over = true
				else: open_shop()
		"shop":
			shop_tick(); put()
			if time >= limit: K.r += 1; K.last = K.r == rounds(); new_round()

func fight(dt: float) -> void:
	heat(dt)
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i)
		for k in 3: o.c[k] = maxf(0, o.c[k] - dt)
		if not o.on: ghost(i, p, dt); continue
		o.lid = maxf(0, o.lid - dt); o.skate = maxf(0, o.skate - dt); move(i, p, dt)
		if o.stun <= 0 and o.on:
			if p.down(0) or p.hit[0]: cast(i, 0, p)
			if p.hit[1]: cast(i, 1, p)
			if p.hit[2]: cast(i, 2, p)
		o.burn = o.p.y < .05 and v2(o.p).length() > safe + .1
		if o.burn: hp[i] -= BURN * dt * (1 - .28 * own[i][7])
	bodies(); things(dt)
	for i in alive(): if hp[i] <= 0: out(i)
	if alive().size() <= 1: finish()

func heat(dt: float) -> void:                 # rings light up from the outside, each one flickers first
	var few: float = 5.0 if ids.size() < 4 else 6.0; next -= dt; warn = clampf(1 - next / 1.5, 0, 1) if next < 1.5 else 0.0
	if warn > 0 and next + dt >= 1.5: snd("tick", .6)
	if next <= 0: step_i += 1; next = 4.3; warn = 0; snd("boost", .6); fx("shake", [.35])
	var want: float = K.R * maxf(0, 1 - step_i / few); safe = move_toward(safe, want, dt * 2.6)
func ring_next() -> float: return K.R * maxf(0, 1 - (step_i + 1) / (5.0 if ids.size() < 4 else 6.0))

func out(i: int) -> void:
	var o: Dictionary = pl[i]; o.on = false; fallen.append(i); o.ang = v2(o.p).angle(); o.c[0] = 1.0
	fx("boom", [o.p + Vector3.UP * .7, 1.9]); fx("ko", [i, o.p]); fx("shake", [.6])
	if o.by and o.by != i and time - o.byt < 6: var g := 2 * (2 if K.last else 1); kills[o.by] += 1; pts[o.by] += g; coin[o.by] += 1; fx("at", [o.p, "%s  +%d" % [Game.me.nm(o.by), g], Game.me.color(o.by).lightened(.25)])
	touch()

func finish() -> void:
	var a := alive(); var order := a + []; fallen.reverse(); order.append_array(fallen); fallen.reverse(); var tab: Array = PLACE[ids.size() <= 4]
	var low: int = pts.values().min()
	for k in order.size():
		var g: int = tab[k] if ids.size() > 2 else 3 - 3 * k
		if a.is_empty() and k == 0: g = tab[1]
		pts[order[k]] += g * (2 if K.last else 1); coin[order[k]] += 4 + int(k == 0) + (2 if pts[order[k]] <= low + 1 else 0)          # whoever is behind gets pocket money
	if a: fx("say", [["%s wins the round!" % Game.me.nm(a[0]), "%s gewinnt die Runde!" % Game.me.nm(a[0])], Game.me.color(a[0]).lightened(.15)]); fx("cheer", [a[0]])
	else: fx("say", [["Nobody is left!", "Keiner übrig!"]])
	snd("win"); phase("won", 2.2)

# ---------------------------------------------------------------- walking, sliding, bumping
func move(i: int, p: Pad, dt: float, mul := 1.0) -> void:
	var o: Dictionary = pl[i]; var ice := pow(kn("fric"), .5); o.stun = maxf(0, o.stun - dt); var free: bool = o.stun <= 0 and o.skate <= 0; var air: bool = o.p.y > .02
	var want: Vector2 = p.move * WALK * mul * sqrt(kn("speed")) if free else Vector2.ZERO
	o.m = o.m.move_toward(want, ACC * ice * (.3 if air else 1.0) * dt)
	if o.skate <= 0:
		o.w *= exp(-(.45 if air else SLIDE * ice) * dt)
		if not air: o.w = o.w.move_toward(Vector2.ZERO, 2.5 * ice * dt)
	o.vy -= GRAV * kn("grav") * dt; o.p.y += o.vy * dt
	if o.p.y <= 0:
		if o.vy < -5: fx("act", [i, "land"])
		o.p.y = 0; o.vy = 0
	o.p += v3(o.m + o.w) * dt
	if free or o.lid > 0:
		if p.aim.length() > .3: o.f = atan2(p.aim.x, p.aim.y)
		elif p.move.length() > .25: o.f = rotate_toward(o.f, atan2(p.move.x, p.move.y), 18 * dt)
	var q := v2(o.p); var far := rim() - rad()
	if q.length() > far:                           # the chrome rim throws you back a little
		var u := q.normalized(); o.p = v3(u * far, o.p.y); var s: float = o.w.dot(u); if s > 0: o.w -= u * s * 1.55
		if s > 5: snd("ding", .8); fx("act", [i, "hurt"]); o.stun = maxf(o.stun, .15)
	for c: Vector2 in K.pil:
		var d := v2(o.p) - c; var r := rad() + .75
		if d.length() < r and d.length() > .01: var u := d.normalized(); o.p = v3(c + u * r, o.p.y); var s: float = o.w.dot(u); if s < 0: o.w -= u * s * 1.7
	o.v = v3(o.m + o.w * .5); o.air = o.p.y > .05

func bodies() -> void:                         # like billiard balls: a flying player takes others along
	var a := alive()
	for x in a.size(): for y in range(x + 1, a.size()):
		var i: int = a[x]; var j: int = a[y]; var u: Dictionary = pl[i]; var w: Dictionary = pl[j]; var d := v2(w.p - u.p); var l := d.length()
		if l > rad() * 2 or l < .001 or absf(u.p.y - w.p.y) > 1.5: continue
		d /= l; var push_ := (rad() * 2 - l) / 2; u.p -= v3(d * push_); w.p += v3(d * push_)
		if u.skate > 0 or w.skate > 0:
			for z: Array in [[i, j, d], [j, i, -d]]: if pl[z[0]].skate > 0: pl[z[0]].skate = 0; pl[z[0]].w = -z[2] * 3.0; hit(z[1], z[0], 9, z[2], 10.5 * power(own[z[0]][2]), 4.5)
			continue
		var s: float = (u.w + u.m * .3 - w.w - w.m * .3).dot(d)
		if s > 4:
			u.w -= d * s * .78; w.w += d * s * .82
			if u.by != j and time - u.byt < 2 and u.by: w.by = u.by; w.byt = time
			elif w.by != i and time - w.byt < 2 and w.by: u.by = w.by; u.byt = time
			snd("kick", 1.2); fx("burst", [(u.p + w.p) / 2 + Vector3.UP * .8, UI.CREAM, 5])

func power(lv: int) -> float: return 1 + .16 * (lv - 1)
func hit(e: int, by: int, dmg: float, dir: Vector2, kb: float, lift := 3.0, stun := .16) -> void:
	var o: Dictionary = pl[e]
	if not o.on or K.ph != "fight": return
	if o.lid > 0: dmg *= .3; kb *= .35; lift = 0; stun = 0; snd("ding", 1.3)
	hp[e] -= dmg; dealt[by] = dealt.get(by, 0.0) + dmg
	var weak := 1 + 1.35 * (1 - clampf(hp[e] / HEALTH, 0, 1)); var f: float = kb * weak * (1 - .16 * own[e][6])      # 1x healthy ... 2.35x nearly gone
	o.w = o.w * .35 + dir * f; o.vy = maxf(o.vy, lift * sqrt(weak)); o.stun = maxf(o.stun, stun * weak); o.skate = 0.0
	if by != e and dmg != 1.0: o.by = by; o.byt = time              # a pea never earns a knock-out
	fx("hit", [e, dir, f]); fx("act", [e, "hurt"]); snd("hit", 1.25 - weak * .2)

func blast(at: Vector2, r: float, by: int, dmg: float, kb: float, lift := 4.0, me_too := false) -> void:
	for e in alive():
		if e == by and not me_too: continue
		var d := v2(pl[e].p) - at; var l := d.length()
		if l < r + rad(): hit(e, by, dmg, d.normalized() if l > .05 else face(e) * -1, kb * lerpf(1.1, .75, clampf(l / r, 0, 1)), lift)

# ---------------------------------------------------------------- casting
func aim_dir(i: int, p: Pad, speed: float, reach: float) -> Vector2:       # with stick or mouse nearly free, otherwise help within 26 degrees
	var o: Dictionary = pl[i]; var free := p.aim.length() > .3; var base := p.aim.normalized() if free else face(i); var cone := .11 if free else .45; var best := base; var bs := cone
	for e in alive():
		if e == i: continue
		var q := v2(pl[e].p + v3(pl[e].m + pl[e].w * .6) * minf(.9, o.p.distance_to(pl[e].p) / speed) * .75 - o.p)
		if q.length() > reach or q.length() < .1: continue
		var a := absf(base.angle_to(q)); if a < bs: bs = a; best = q.normalized()
	return best

func shoot(i: int, k: int, d: Vector2, v: float, lv: int, life: float) -> Dictionary:
	n += 1; var s := {"n": n, "k": k, "p": v2(pl[i].p) + d * rad() * 1.5, "v": d * v * sqrt(kn("speed")), "own": i, "lv": lv, "t": life, "hit": [], "b": 0, "age": 0.0}; shots.append(s); return s

func cast(i: int, slot: int, p: Pad) -> void:
	var o: Dictionary = pl[i]; var w: Array = own[i]; var k: int = [S_.FIRE, w[1], w[3]][slot]; var lv: int = [w[0], w[2], w[4]][slot]
	if k < 0 or o.c[slot] > 0:
		if p.hit[slot] and k < 0: snd("empty", 1.6)
		return
	o.c[slot] = T[k].cd * (1 - .16 * (lv - 1)); var me := v2(o.p); var go_ := p.move.normalized() if p.move.length() > .3 else face(i)
	match k:
		S_.FIRE: var d := aim_dir(i, p, 13, 13); o.f = atan2(d.x, d.y); shoot(i, k, d, 13, lv, 1.0); o.w -= d * 1.0; fx("act", [i, "throw"]); snd("laser", .7)
		S_.POOF:
			var to := me + go_ * (4.4 + .5 * lv); to = to.limit_length(rim() - rad()); o.p = v3(to, o.p.y); o.w *= .2; fx("poof", [v3(me), v3(to), i]); snd("whoosh", 1.5); blast(to, 1.5, i, 3, 5.0, 2.0)
		S_.LID: o.lid = .95 + .2 * lv; snd("ding", .7)
		S_.SWAP: shoot(i, k, aim_dir(i, p, 19, 12), 19, lv, .62 + .06 * lv); fx("act", [i, "throw"]); snd("pop", 1.4)
		S_.SKATE: o.skate = .42 + .05 * lv; o.w = go_ * 15.5 * sqrt(kn("speed")); o.m = Vector2.ZERO; o.f = atan2(go_.x, go_.y); snd("boost", 1.2)
		S_.SOCK: shoot(i, k, aim_dir(i, p, 7, 14), 7.4, lv, 3.6); fx("act", [i, "throw"]); snd("whoosh", .7)
		S_.HANGER: shoot(i, k, aim_dir(i, p, 14, 10), 15, lv, 2.4); fx("act", [i, "throw"]); snd("whoosh", 1.2)
		S_.IRON:
			var d := aim_dir(i, p, 9, 10); var at := me + d * 5.5; var b := .5
			for e in alive(): if e != i: var q := v2(pl[e].p + v3(pl[e].m) * .55) - me; if q.length() < 10 and absf(d.angle_to(q)) < b: b = absf(d.angle_to(q)); at = me + q
			n += 1; irons.append([n, at.limit_length(rim()), .95, i, lv]); fx("act", [i, "throw"]); snd("whistle", .7)
		S_.DRAIN: shoot(i, k, aim_dir(i, p, 9, 9), 9.5, lv, .62); fx("act", [i, "throw"]); snd("whoosh", .6)
		S_.SPARK:
			var d := aim_dir(i, p, 60, 7); var line := [o.p + Vector3.UP]; var from := me; var used := [i]; var reach := 6.8
			for jump in 2 + lv:
				var e := 0; var bd := reach
				for x in alive(): var q := v2(pl[x].p) - from; if not x in used and q.length() < bd and (jump > 0 or absf(d.angle_to(q)) < .6): bd = q.length(); e = x
				if e == 0: break
				used.append(e); line.append(pl[e].p + Vector3.UP * .9); var q := v2(pl[e].p) - from; from = v2(pl[e].p); hit(e, i, 9, q.normalized(), 7.4 * power(lv), 3); reach = 4.6
			if line.size() == 1: line.append(o.p + v3(d * 3, 1)); o.c[slot] *= .4
			fx("zap", [line]); snd("glitch", 1.4); fx("act", [i, "punch"])
		S_.BALL: shoot(i, k, aim_dir(i, p, 12, 14), 12.5, lv, 4.0 + lv * .5); fx("act", [i, "throw"]); snd("pop", .8)
		S_.PLUNGER: shoot(i, k, aim_dir(i, p, 18, 10), 18.5, lv, .55 + .05 * lv); fx("act", [i, "throw"]); snd("pop", .6)

const DMG := {0: [8.0, 8.8], 3: [3.0, 0.0], 5: [9.0, 9.0], 6: [6.0, 8.4], 8: [3.0, 2.0], 10: [6.0, 8.6], 11: [7.0, 0.0], 15: [1.0, 3.4]}       # damage, push
const SIZE := {0: .42, 3: .35, 5: .45, 6: .6, 8: .4, 10: .45, 11: .45, 15: .25}
func things(dt: float) -> void:
	for w: Array in wells.duplicate():
		w[2] -= dt; if w[2] <= 0: wells.erase(w); continue
		var r: float = 4.4 + .3 * w[4]
		for e in alive():
			if e == w[3]: continue
			var d: Vector2 = w[1] - v2(pl[e].p); var l := d.length()
			if l < r and l > .3: pl[e].w += d / l * 25.0 * power(w[4]) * (1.1 - l / r) * dt; pl[e].w = pl[e].w.limit_length(9); hp[e] -= 4.0 * dt; pl[e].by = w[3]; pl[e].byt = time
		for s in shots: if s.own != w[3]: var d: Vector2 = w[1] - s.p; if d.length() < r: s.v += d.normalized() * 26 * dt
	for w: Array in irons.duplicate():
		w[2] -= dt; if w[2] > 0: continue
		irons.erase(w); fx("iron", [v3(w[1])]); fx("shake", [.7]); snd("boom", 1.2); blast(w[1], 2.35 * lerpf(1, kn("size"), .5), w[3], 14, 12.0 * power(w[4]), 6.5)
	for s: Dictionary in shots.duplicate():
		s.t -= dt; s.age += dt; var k: int = s.k; var sp: float = s.v.length()
		if k == S_.SOCK:                                   # turns slowly, so running a tight circle helps
			var e := 0; var bd := 99.0
			for x in alive(): if x != s.own: var l: float = v2(pl[x].p).distance_to(s.p); if l < bd: bd = l; e = x
			if e: s.v = Vector2.from_angle(rotate_toward(s.v.angle(), (v2(pl[e].p) - s.p).angle(), (2.4 + .3 * s.lv) * dt)) * sp
		elif k == S_.HANGER and s.age > .55:
			if s.b == 0: s.b = 1; s.hit.clear()
			var d: Vector2 = v2(pl[s.own].p) - s.p; s.v = s.v.move_toward(d.normalized() * 17, 60 * dt)
			if d.length() < .9 or not pl[s.own].on and s.age > 1.2: shots.erase(s); continue
		s.p += s.v * dt; var gone: bool = s.t <= 0; var wall := rim() - .2
		if s.p.length() > wall:
			if k == S_.BALL and s.b < 9: s.p = s.p.limit_length(wall); s.v = s.v.bounce(s.p.normalized()); s.b += 1; s.hit.clear(); snd("pop", 1.3)
			elif k != S_.HANGER: gone = true
		for c: Vector2 in K.pil:
			var d: Vector2 = s.p - c; if d.length() > .75 + SIZE[k] * .7: continue
			if k == S_.BALL and s.b < 9: s.v = s.v.bounce(d.normalized()); s.p = c + d.normalized() * (.76 + SIZE[k]); s.b += 1; s.hit.clear(); snd("pop", 1.3)
			elif k == S_.HANGER: s.age = maxf(s.age, .56)
			elif k != S_.DRAIN: gone = true; fx("burst", [v3(s.p, .8), UI.CREAM, 6])
		for e in alive():
			if gone or e == s.own and not (k == S_.BALL and s.b > 0) or e in s.hit or pl[e].p.y > 1.7: continue
			var d: Vector2 = v2(pl[e].p) - s.p; if d.length() > rad() + SIZE[k] * lerpf(1, kn("size"), .5): continue
			if pl[e].lid > 0 and k != S_.DRAIN:              # caught by the lid: back to the sender
				var back: Vector2 = v2(pl[s.own].p) - s.p; s.own = e; s.v = back.normalized() * maxf(sp, 12) * 1.15; s.t = maxf(s.t, .9); s.hit = [e]; s.b = 0; s.age = 0; snd("ding", 1.2); fx("ring", [pl[e].p + Vector3.UP * .8, 1.6, UI.CREAM]); break
			strike(s, e, d); s.hit.append(e)
			if k != S_.HANGER and k != S_.BALL: gone = true
			elif k == S_.BALL:
				s.b += 1; var o := 0; var bd := 9.0
				for x in alive(): if x != e and x != s.own: var l: float = v2(pl[x].p).distance_to(s.p); if l < bd: bd = l; o = x
				s.v = ((v2(pl[o].p) - s.p).normalized() if o else -d.normalized()) * sp; s.hit = [e]; if s.b > 5: gone = true
			break
		if not gone: continue
		shots.erase(s)
		if k == S_.DRAIN: n += 1; wells.append([n, s.p.limit_length(rim() - 1), 2.1 + .3 * s.lv, s.own, s.lv]); snd("empty", .6); fx("shake", [.25])
		elif k == S_.SWAP and s.hit.is_empty() and pl[s.own].on:       # nobody there: you go yourself
			var o: Dictionary = pl[s.own]; var to: Vector2 = s.p.limit_length(rim() - 1); fx("poof", [o.p, v3(to), s.own]); o.p = v3(to, o.p.y); o.w *= .3
		elif k in [S_.FIRE, S_.SOCK] : fx("splat", [v3(s.p, .8), k])

func strike(s: Dictionary, e: int, d: Vector2) -> void:
	var by: int = s.own; var x: Array = DMG[s.k]; var dir: Vector2 = (s.v.normalized() * .8 + d.normalized() * .35).normalized()
	match s.k:
		S_.SWAP:
			var a: Vector3 = pl[by].p; var b: Vector3 = pl[e].p; if not pl[by].on: return
			pl[by].p = b; pl[e].p = a; pl[by].w = Vector2.ZERO; pl[by].m = Vector2.ZERO; pl[e].w *= .2; hit(e, by, x[0], dir, 2, 2, .3); fx("poof", [a, b, by]); snd("glitch", 1.8)
		S_.PLUNGER:
			var back: Vector2 = v2(pl[by].p) - v2(pl[e].p); hit(e, by, x[0], back.normalized(), (3.5 + back.length() * 1.9) * power(s.lv) / (1 + 1.0 * (1 - clampf(hp[e] / HEALTH, 0, 1))), 4, .22); snd("pop", .5)
		S_.PEA: hit(e, by, x[0], dir, x[1], 1.0, .05)
		_: hit(e, by, x[0] + s.lv, dir, x[1] * power(s.lv), 3.2)

func ghost(i: int, p: Pad, dt: float) -> void:       # who is out sits on the rim and flicks peas
	var o: Dictionary = pl[i]; var t := Vector2.from_angle(o.ang + PI / 2); o.ang += p.move.dot(t) * dt * 1.3; var q: Vector2 = Vector2.from_angle(o.ang) * (rim() + .55); o.p = o.p.lerp(v3(q, .35), 1 - exp(-6 * dt)); o.v = Vector3.ZERO
	var d := p.aim if p.aim.length() > .3 else -q.normalized(); o.f = atan2(d.x, d.y)
	if p.hit[0] and o.c[0] <= 0: o.c[0] = T[S_.PEA].cd; shoot(i, S_.PEA, aim_dir(i, p, 11, 18), 11, 1, 2.0); fx("act", [i, "throw"]); snd("pop", 1.8)

# ---------------------------------------------------------------- shop
func open_shop() -> void:
	for i in ids:
		var w: Array = own[i]; var a := []; cur[i] = 0; pad(i).clear()
		if w[0] < S_.MAX and (rng.randf() < .6 or w[4] > 0): a.append([S_.FIRE, w[0] + 1])
		if w[4] and w[4] < S_.MAX: a.append([w[3], w[4] + 1])
		var cs := pick([S_.SOCK, S_.HANGER, S_.IRON, S_.DRAIN, S_.SPARK, S_.BALL, S_.PLUNGER], w[3]); for k in (1 if w[4] else 2): a.append([cs[k], maxi(1, w[4])])
		if rng.randf() < .4 and w[2] < S_.MAX: a.append([w[1], w[2] + 1])
		else: a.append([pick([S_.POOF, S_.LID, S_.SWAP, S_.SKATE], w[1])[0], w[2]])
		var g := pick([S_.FLASK, S_.SOLES, S_.MITTS], -1); for k in g: if a.size() < 4 and w[5 + k - S_.FLASK] < 2: a.append([k, w[5 + k - S_.FLASK] + 1])
		offer[i] = a.slice(0, 4).map(func(x: Array) -> Array: return [x[0], x[1], T[x[0]].cost + (x[1] - 1 if x[0] in [w[1], w[3], 0] else 0), 0])
		for k in offer[i].size(): if offer[i][k][2] <= coin[i]: cur[i] = k; break
		pl[i]["done"] = false; pl[i]["nav"] = 0; pl[i]["think"] = rng.randf_range(1.2, 4.0)
	phase("shop", 10.0)
func pick(a: Array, no: int) -> Array:
	a = a.filter(func(x: int) -> bool: return x != no)
	for k in range(a.size() - 1, 0, -1): var j := rng.randi() % (k + 1); var x: Variant = a[k]; a[k] = a[j]; a[j] = x
	return a
func shop_tick() -> void:
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i); var m := int(p.move.y > .5) - int(p.move.y < -.5)
		if m and m != o.nav: cur[i] = posmod(cur[i] + m, offer[i].size()); snd("tick", 1.0)
		o.nav = m
		if p.hit[0] and pt > .35: buy(i, cur[i])
		if p.hit[1]: o.done = not o.done
		if not offer[i].any(func(x: Array) -> bool: return not x[3] and x[2] <= coin[i]): o.done = true
	if ids.all(func(i: int) -> bool: return pl[i].done) and pt > 1.5: limit = minf(limit, time + .9)
func buy(i: int, c: int) -> void:
	var x: Array = offer[i][c]; var w: Array = own[i]
	if x[3] or x[2] > coin[i]: snd("wrong", 1.2); return
	coin[i] -= x[2]; x[3] = 1
	match T[x[0]].slot:
		0: w[0] = x[1]
		1: w[1] = x[0]; w[2] = x[1]
		2: w[3] = x[0]; w[4] = x[1]
		3: w[5 + x[0] - S_.FLASK] = x[1]
	for y: Array in offer[i]: if not y[3] and T[y[0]].slot == T[x[0]].slot: y[3] = 2                 # one choice per slot and visit
	snd("coin", 1.0 + .1 * c); touch()

# ---------------------------------------------------------------- what everybody gets to see
func put() -> void:
	var d := {}
	for i in ids:
		var o: Dictionary = pl[i]; var w: Array = own[i]; var r := [0, 0, 0]
		for k in 3: var s: int = [0, w[1], w[3]][k]; if s >= 0: r[k] = roundi(100 * (1 - o.c[k] / (T[s].cd if o.on else T[S_.PEA].cd)))
		d[i] = PackedInt32Array([ceili(hp[i]) if o.on else 0, r[0], r[1], r[2], int(o.burn and o.on) | int(o.lid > 0) << 1 | int(o.skate > 0) << 2 | int(o.get("done", false)) << 3, cur[i]])
	S = {"q": d, "R": safe, "W": warn, "N": ring_next(), "s": shots.map(func(s: Dictionary) -> Array: return [s.n, s.k, s.p, s.v, s.own if s.k == S_.PLUNGER else 0]), "w": wells.map(func(w: Array) -> Array: return [w[0], w[1], w[2]]), "i": irons.map(func(w: Array) -> Array: return [w[0], w[1], w[2]])}; pack()
func rank() -> Array: return rank_by(func(i: int) -> float: return pts[i] * 1000.0 + roundf(dealt[i]))
func chip(id: int) -> String: return "" if not K.has("pts") else ("✕ " if K.ph in ["fight", "won"] and S.has("p") and S.p[id][2] & ALIVE == 0 else "") + "%d ★" % K.pts[id]

# ---------------------------------------------------------------- bots
func bot(id: int, p: Pad, dt: float) -> void:
	p.move = Vector2.ZERO; p.aim = Vector2.ZERO; p.press(0, false); var o: Dictionary = pl[id]
	if K.ph == "shop": bot_shop(id, p, dt); return
	if K.ph != "fight": return
	if not o.on: if o.c[0] <= 0 and rng.randf() < .03: p.tap(0); return
	var me := v2(o.p); var skill := .55 + .4 * absf(sin(id * 3.7)); var room := maxf(.6, (S.N if warn > 0 else safe) - 1.3); var hot := me.length() > safe - .1
	var e := prey(id); var t := v2(pl[e].p) - me if e else Vector2.ONE; var far := t.length(); var w: Array = own[id]
	# feet: circle around the victim at fireball distance, come in when the plate says so
	var turn: float = mem(id, "turn", 1.0); if rng.randf() < .012: remember(id, "turn", -turn)
	p.move = (t.normalized() * clampf((far - 5.0) * .4, -1, 1) + t.normalized().orthogonal() * turn * .8 - me / maxf(1, safe) * .7).limit_length(1)
	if me.length() > room or hot: p.move = -me.normalized() if me.length() > .4 else Vector2.ZERO
	for c: Vector2 in K.pil: var d := me - c; if d.length() < 1.7: p.move = (p.move + d.normalized().rotated(turn * .9)).normalized()
	var danger := 9.0                                        # what is about to hit me
	for s in shots:
		if s.own == id or s.k == S_.DRAIN: continue
		var d: Vector2 = me - s.p; var u: Vector2 = s.v.normalized(); var al := d.dot(u); var off := d.dot(u.orthogonal()); var tt: float = al / maxf(1, s.v.length())
		if al > 0 and tt < .75 and absf(off) < 1.15:
			danger = minf(danger, tt); if hash(s.n * 31 + id) % 100 < skill * 85: p.move = u.orthogonal() * (signf(off) if absf(off) > .05 else turn); if (me + p.move * 1.2).length() > room + .4: p.move = -p.move
	for x: Array in irons: var d: Vector2 = me - x[1]; if d.length() < 3.0 and x[3] != id and rng.randf() < skill: p.move = d.normalized() if d.length() > .1 else Vector2.RIGHT; danger = minf(danger, x[2])
	# escape button
	var flying: bool = o.w.length() > 5.5 and o.w.normalized().dot(me.normalized()) > .3 and me.length() > safe - 1.5
	if o.c[1] <= 0 and o.stun <= 0:
		match w[1]:
			S_.POOF, S_.SKATE:
				if (hot or flying) and rng.randf() < .12 * skill: p.move = -me.normalized(); p.tap(1)
				elif w[1] == S_.SKATE and far < 4.5 and v2(pl[e].p).length() > safe * .55 and me.length() < v2(pl[e].p).length() and rng.randf() < .05: p.move = t.normalized(); p.tap(1)
			S_.LID: if danger < .28 and rng.randf() < .25 * skill: p.tap(1)
			S_.SWAP: if hot and rng.randf() < .1 * skill: p.aim = (t.normalized() if far < 11 else -me.normalized()); p.tap(1)
	if e == 0 or o.stun > 0: return
	var err := (1 - skill) * .28 * sin(time * 2.3 + id * 5); var lead: Vector2 = t + (pl[e].m + pl[e].w * .5) * far / 13.0 * (.35 + .6 * skill); p.aim = lead.normalized().rotated(err)
	if far < 12 and o.c[0] <= 0 and pt > .4 + id * .13 and rng.randf() < .07 + .1 * skill: p.tap(0)
	if w[3] >= 0 and o.c[2] <= 0 and pt > 1.5 and rng.randf() < .035:
		var reach: float = {S_.SPARK: 6.2, S_.DRAIN: 7.5, S_.PLUNGER: 8.5, S_.HANGER: 8.0, S_.IRON: 9.0}.get(w[3], 13.0)
		if far < reach and (w[3] != S_.PLUNGER or me.length() > v2(pl[e].p).length() - .5 or safe < 4): p.tap(2)

func prey(id: int) -> int:                      # near, weak or close to the edge
	var b := 0; var bs := INF
	for i in alive(): if i != id: var s: float = pl[i].p.distance_to(pl[id].p) + hp[i] * .03 - v2(pl[i].p).length() / maxf(2, safe) * 1.5 + (2.0 if pl[i].lid > 0 else 0.0); if s < bs: bs = s; b = i
	return b

func bot_shop(id: int, p: Pad, dt: float) -> void:
	var o: Dictionary = pl[id]; o.think -= dt
	if o.think > 0 or o.done: return
	o.think = rng.randf_range(.25, .7); var best := -1; var bs := 0.0
	for k in offer[id].size():
		var x: Array = offer[id][k]; if x[3] or x[2] > coin[id]: continue
		var s := 1.0 + .5 * sin(id * 7.0 + x[0] * 3 + K.r); if own[id][3] < 0 and T[x[0]].slot == 2: s += 3
		if x[0] == S_.FIRE or x[1] > 1: s += 1.2
		if s > bs: bs = s; best = k
	if best < 0: p.tap(1)
	elif best == cur[id]: p.tap(0)
	else: p.move.y = 1.0

# ---------------------------------------------------------------- picture
func build() -> void: pic = preload("res://modules/mages/view.gd").new(); pic.m = self; add_child(pic); pic.start()
func view(dt: float) -> void: pic.show_all(dt)
func on_key(_x: String) -> void: if pic: pic.keep()
func on_fx(f: String, a: Array) -> void: super(f, a); if pic: pic.effect(f, a)
