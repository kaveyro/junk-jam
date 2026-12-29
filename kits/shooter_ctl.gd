class_name SCtl
# One figure as its own computer sees it: walking, jumping, the gun in its hand. Runs where the player sits (bots: on the host) and
# puts everything the host needs into Pad.ext:  [life, position, (yaw, pitch), flags, picture time, gun slot, shots so far, last three shots (yaw, pitch, time), ability count]
enum {AIR = 1, DUCK = 2, SLOW = 4, AIM = 8, LOAD = 16, USE = 32, DASH = 64, SLIDE = 128}
const RUN := 5.7
const RAD := .36
var m: SMap
var p := Vector3.ZERO
var old := Vector3.ZERO          # one step ago, for smooth pictures between steps
var v := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var life := -1
var kit := {}
var kit_i := -1
var ground := true
var duck := 0.0
var step_off := 0.0              # the eye glides up stairs
var stopped := false             # before a round: look, do not walk
var surf := 0                    # splat games: 1 own colour, -1 theirs
var soak := 0
var bar := Vector4.ZERO          # the cart: x, z, radius, top
var grav := 1.0
var fric := 1.0
var speed := 1.0
# gun
var slot := 0
var ammo: Array = []
var cool := 0.0
var load_t := 0.0
var draw := 0.0
var rec := Vector2.ZERO
var spray := 0.0
var aim := 0.0
var since := 9.0                 # last shot
var n := 0
var last: Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var ab := 0
var ab_cd := 0.0
var used_sel := 0                # which one was used last, for the host
var bag: Array = []              # what can be used: [[name, how many are left (-1 = as many as you like)], …]
var sel := 0                     # which of them is in the hand
var ab_left: int:
	get: return bag[sel][1] if bag else 0
var wish := 0                    # a wish for the host, counted up so that the same one can come twice (see ask)
var dash := 0.0
var dash_v := Vector3.ZERO
var now := 0.0                   # picture time of what is on the screen
# what is pressed
var move := Vector2.ZERO
var jump := false
var low := false
var slow := false
var fire := false
var alt := false
var use := false
var want_load := false
var want_ab := false
var want_next := false
var _fired := false
var _jumped := false
var _buf := 0.0
var _coy := 0.0
var out: Array = []              # what happened in this step, for sound and picture: ["shot", gun, yaw, pitch, n], ["jump"], …

func gun() -> int: return kit.guns[slot] if kit else 0
func eye() -> float: return lerpf(1.45, .92, duck)
func tall() -> float: return lerpf(1.72, 1.15, duck)

func reset(to: Vector3, f: float, k: Dictionary) -> void:
	p = to; old = to; v = Vector3.ZERO; yaw = f; pitch = 0; duck = 0; rec = Vector2.ZERO; spray = 0; dash = 0; set_kit(k)
func set_kit(k: Dictionary) -> void:
	kit = k; slot = 0; ammo = k.guns.map(func(i: int) -> int: return SGuns.g(i).mag); load_t = 0; cool = .0; draw = .35; aim = 0; ab_cd = 0; bag = bag_of(k); sel = 0
static func bag_of(k: Dictionary) -> Array: return k.bag.duplicate(true) if k.has("bag") else [[k.ab, k.get("abn", 0)]] if k.get("ab", "") else []
func ask(n: int) -> void: wish = ((wish / 32 + 1) % 64) * 32 + n      # n: 1 to 31
func _next() -> void: for i in range(1, bag.size()): if bag[(sel + i) % bag.size()][1] != 0: sel = (sel + i) % bag.size(); return
func pick(i: int) -> void: if i != slot and i >= 0 and i < kit.guns.size(): slot = i; load_t = 0; draw = .32; cool = 0; aim = 0; spray = 0; out.append(["draw"])

func top_speed() -> float:
	var s: float = RUN * speed * SGuns.g(gun()).get("spd", 1.0) * kit.get("spd", 1.0) * (1 - .45 * aim)
	if surf: s *= (1.65 if low and surf > 0 else 1.1 if surf > 0 else .62)
	if low and not (surf > 0): s *= .45
	elif slow: s *= .5
	return s

func spread(g: Dictionary) -> float:
	var sp := Vector2(v.x, v.z).length() / RUN; var s: float = g.sp + g.mv * clampf((sp - .3) * 1.5, 0, 1.4) + (.05 + g.mv if not ground else 0.0) + spray * .0011
	if g.has("ads"): s = lerpf(s, g.ads * clampf(sp * 3, 0, 2) + (.05 if not ground else .0004), smoothstep(.85, 1.0, aim))
	return s * lerpf(1.0, .65, duck) * lerpf(1.0, .6, aim)

func step(dt: float) -> void:
	out.clear(); old = p
	if kit.is_empty(): return
	_walk(dt)
	_gun(dt)

func _walk(dt: float) -> void:
	var tgt := 1.0 if low and not stopped else 0.0
	if tgt < duck and m.roof_at(p) < p.y + 1.72: tgt = duck
	duck = move_toward(duck, tgt, dt * 7)
	var sy := sin(yaw); var cy := cos(yaw); var mv := move if not stopped else Vector2.ZERO
	var wish := Vector2(-cy * mv.x - sy * mv.y, sy * mv.x - cy * mv.y) * top_speed(); var h := Vector2(v.x, v.z)
	if dash > 0:
		dash -= dt; h = Vector2(dash_v.x, dash_v.z); if dash <= 0: h *= .45
	elif ground:
		var a := 62.0 if mv != Vector2.ZERO else 50.0          # crisp: full speed in a tenth of a second, pressing the other way stops at once
		if h.dot(wish) < 0: a = 115.0
		if h.length() > RUN * speed * 1.35 and mv != Vector2.ZERO: a = 22.0
		h = h.move_toward(wish, a * fric * dt)
	elif mv != Vector2.ZERO: h = h.move_toward(wish.normalized() * maxf(wish.length(), minf(h.length(), 9.0)), 17.0 * dt)
	_coy = .09 if ground else _coy - dt; _buf = .11 if jump and not _jumped else _buf - dt; _jumped = jump
	v.y -= 20.0 * grav * dt if dash <= 0 else 0.0
	if _buf > 0 and _coy > 0 and not stopped: v.y = 6.9 * sqrt(lerpf(grav, 1.0, .35)); _buf = 0; _coy = 0; ground = false; out.append(["jump"])
	v.x = h.x; v.z = h.y
	var up := SMap.STEP if ground else .16
	var q := p + Vector3(v.x * dt, 0, v.z * dt); var r := m.push(q, RAD, tall(), up)
	if bar.z > 0 and p.y < bar.w - .2:
		var d := Vector2(r.x - bar.x, r.z - bar.y); var l := d.length()
		if l < bar.z + RAD and l > .01: d *= (bar.z + RAD) / l; r.x = bar.x + d.x; r.z = bar.y + d.y; r = m.push(r, RAD, tall(), up)
	if (r - q).length_squared() > .0000001: v.x = (r.x - p.x) / dt; v.z = (r.z - p.z) / dt; var l := Vector2(v.x, v.z).length(); if l > h.length() and l > .1: v.x *= h.length() / l; v.z *= h.length() / l
	p.x = r.x; p.z = r.z
	var y := p.y + v.y * dt; var f := m.floor_at(Vector3(p.x, p.y if ground else p.y - SMap.STEP + .16, p.z))
	if bar.z > 0 and Vector2(p.x - bar.x, p.z - bar.y).length() < bar.z + .2 and p.y > bar.w - .3: f = maxf(f, bar.w)
	if v.y > 0:
		var roof := m.roof_at(p)
		if y + tall() > roof and p.y + tall() <= roof + .1: y = roof - tall(); v.y = 0
	if v.y <= 0 and (y <= f or ground and p.y - f <= SMap.STEP + .02):
		if not ground and v.y < -5: out.append(["land", v.y])
		if ground: step_off += p.y - f
		y = f; v.y = 0; ground = true
		var c := m.cell(p)
		if c >= 0 and m.spring[c] and f < .1: v.y = 11.5 * sqrt(lerpf(grav, 1.0, .5)); ground = false; out.append(["spring"])
	else: ground = false
	p.y = y; step_off = clampf(step_off * exp(-13 * dt), -.8, .8)

func _gun(dt: float) -> void:
	var gi := gun(); var g := SGuns.g(gi); cool -= dt; since += dt; draw -= dt; ab_cd -= dt
	var shot: String = g.get("shot", "")
	if since > .1: rec = rec.lerp(Vector2.ZERO, 1 - exp(-9 * dt)); spray = maxf(0, spray - dt * 28)
	aim = move_toward(aim, 1.0 if alt and load_t <= 0 and g.zoom > 1 and ground else 0.0, dt * (4.5 if g.has("ads") else 8.0))
	if load_t > 0:
		load_t -= dt
		if load_t <= 0: ammo[slot] = g.mag; out.append(["loaded"])
	if want_load and load_t <= 0 and ammo[slot] < g.mag: load_t = g.rel; out.append(["load"])
	want_load = false
	var press := fire and not _fired; _fired = fire
	if stopped: want_ab = false; want_next = false; return
	if want_next: _next(); want_next = false; out.append(["draw"])
	if want_ab and bag and ab_cd <= 0 and ab_left != 0:
		var what: String = bag[sel][0]; used_sel = sel; ab += 1; bag[sel][1] -= 1; ab_cd = kit.get("abcd", .5); out.append(["ab", what])
		if what == "dash":
			var d := Vector3(sin(yaw), 0, cos(yaw)); if move != Vector2.ZERO: d = Vector3(-cos(yaw) * move.x - sin(yaw) * move.y, 0, sin(yaw) * move.x - cos(yaw) * move.y).normalized()
			dash = .2; dash_v = d * 21; v.y = maxf(v.y, .5)
		if ab_left == 0: _next()
	want_ab = false
	if not fire or cool > 0 or draw > 0 or load_t > 0 or not (press or g.has("auto") or since > g.c * 1.7): return
	if g.mag > 0 and ammo[slot] <= 0: load_t = g.rel; out.append(["empty"]); out.append(["load"]); return
	if shot == "roll" and not ground: return
	cool = maxf(cool, -dt) + g.c
	if g.mag > 0: ammo[slot] -= 1
	n += 1; var o := SGuns.pellet(n, 77, 3, spread(g)) if shot in ["", "ball"] else Vector2.ZERO
	var y := wrapf(yaw + rec.x + o.x, -PI, PI); var q := clampf(pitch + rec.y + o.y, -1.55, 1.55)
	last = [last[1], last[2], Vector3(y, q, now)]; out.append(["shot", gi, y, q, n]); since = 0
	if shot != "roll": spray += 1; var k := minf(spray, 12); rec += Vector2(sin(spray * .75) * g.si * (0.4 + k * .1), g.up * (1.15 - k * .06)) * lerpf(1, .7, duck)
	if g.mag > 0 and ammo[slot] == 0: load_t = 0
	if g.has("ads"): aim = minf(aim, .4)

func ext(seat_now: float) -> Array:
	now = seat_now
	var f := (0 if ground else AIR) | (DUCK if duck > .5 else 0) | (SLOW if slow else 0) | (AIM if aim > .5 else 0) | (LOAD if load_t > 0 else 0) | (USE if use else 0) | (DASH if dash > 0 else 0) | (SLIDE if low and surf > 0 else 0) | used_sel << 8 | wish << 12
	return [life, p, Vector2(yaw + rec.x, pitch + rec.y), f, now, slot, n, last[0], last[1], last[2], ab]
