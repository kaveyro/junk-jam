class_name Phys extends RefCounted
# Small 2D rigid body physics for rules: x to the right, y up, angles counter-clockwise. Same result on every run, no engine physics.
# Soft-step solver: contacts and joints are solved in substeps with warm starting, so stacks and ragdolls stay calm.
# Everything is indexed by a body number. Body 0 is the world (static). Read and write pos, ang, vel, om directly; call wake() after that.
#   var ph := Phys.new(); var b := ph.body(Vector2(0, 5), [Phys.box(2, 1)], {"dens": 1.0, "fr": .6}); ph.step(dt); ph.pos[b]
# Shapes are convex and may be combined in one body. Options of body(): type (0 static, 1 moved by its velocity only, 2 normal), dens, fr, re, ang, vel,
# grp (same group > 0 never touches), layer, mask, ld, ad (damping), gs (gravity factor), fix (never turns), tag (anything).
const HZ := 90.0                              # stiffness of contacts, limited by the substeps
const FREE := 255

var grav := Vector2(0, -20)
var sub := 4                                  # substeps, more = stiffer
var nap := true                               # calm bodies fall asleep
var tall := true                              # look for pairs from the bottom up (piles); false = from left to right (long tracks)
var fric := 1.0                               # factor on all friction (crossing Black Ice)
var quiet := true                             # brake what is nearly at rest
var ticks := 0
var hits: Array = []                          # last step: [body, body, place, speed] of new, noticeable impacts

# --- bodies ---
var type := PackedByteArray()
var pos := PackedVector2Array()
var vel := PackedVector2Array()
var ang := PackedFloat64Array()
var om := PackedFloat64Array()
var im := PackedFloat64Array()                # 1 / mass
var ii := PackedFloat64Array()                # 1 / moment of inertia
var fr := PackedFloat64Array()
var re := PackedFloat64Array()
var gs := PackedFloat64Array()
var ld := PackedFloat64Array()
var ad := PackedFloat64Array()
var grp := PackedInt32Array()
var layer := PackedInt32Array()
var mask := PackedInt32Array()
var com := PackedVector2Array()               # centre of mass inside the drawing; origin(b) gives the place of the drawing
var calm := PackedFloat64Array()              # seconds without movement
var up := PackedByteArray()                   # awake
var gnd := PackedInt32Array()                 # body it stands on, -1 = in the air
var bin := PackedFloat64Array()                # shifts a body in the pair search: groups that never meet (own layers) do not even get compared
var hx0 := 0.0                                 # one long bumpy ground: heights every hstep from hx0 on, see ground()
var hstep := 1.0
var hy := PackedFloat32Array()
var hbody := 0
var gn := PackedVector2Array()                # normal of that ground
var tag: Array = []
var _own: Array = []                          # shapes of a body
var _dp := PackedVector2Array()
var _da := PackedFloat64Array()
var _act := PackedInt32Array()

# --- shapes ---
var _sb := PackedInt32Array()                 # body, -1 = unused
var _sr := PackedFloat64Array()
var _sv: Array = []
var _sn: Array = []
var _wv: Array = []
var _wn: Array = []
var _x0 := PackedFloat64Array()
var _x1 := PackedFloat64Array()
var _y0 := PackedFloat64Array()
var _y1 := PackedFloat64Array()
var _ord := PackedInt32Array()

# --- contacts of the last step ---
var ca := PackedInt32Array()
var cb := PackedInt32Array()
var cn := PackedVector2Array()                # from a to b
var cp := PackedVector2Array()
var cs := PackedFloat64Array()
var ci := PackedFloat64Array()                # normal impulse of the last substep
var _ct := PackedVector2Array()
var _ra := PackedFloat64Array()
var _rb := PackedFloat64Array()
var _ta := PackedFloat64Array()
var _tb := PackedFloat64Array()
var _mn := PackedFloat64Array()
var _mt := PackedFloat64Array()
var _cf := PackedFloat64Array()
var _it := PackedFloat64Array()
var _rv := PackedFloat64Array()
var _mx := PackedFloat64Array()
var _hard := PackedByteArray()
var _ck := PackedInt64Array()
var _imp := {}
var _ice := {}                                # impulses of sleeping stacks
var _old := {}                                # pairs that touched in the last step
var _dt := 1.0 / 60

# --- joints ---
var pin_a := PackedInt32Array()               # -1 = unused
var pin_b := PackedInt32Array()
var pin_la := PackedVector2Array()
var pin_lb := PackedVector2Array()
var pin_hz := PackedFloat64Array()
var pin_max := PackedFloat64Array()
var pin_i := PackedVector2Array()
var _pra := PackedVector2Array()
var _prb := PackedVector2Array()
var _pc := PackedVector2Array()
var _k1 := PackedVector2Array()
var _k2 := PackedVector2Array()
var _pbr := PackedFloat64Array()
var _pms := PackedFloat64Array()
var _pis := PackedFloat64Array()
var _pl := PackedInt32Array()

enum {SPRING, MOTOR, LOW, HIGH}
var tw_a := PackedInt32Array()                # turning: springs, motors, limits
var tw_b := PackedInt32Array()
var tw_k := PackedByteArray()
var tw_x := PackedFloat64Array()              # target angle, speed or limit
var tw_hz := PackedFloat64Array()
var tw_z := PackedFloat64Array()
var tw_max := PackedFloat64Array()
var tw_i := PackedFloat64Array()
var _tm := PackedFloat64Array()
var _tc := PackedFloat64Array()
var _tbr := PackedFloat64Array()
var _tms := PackedFloat64Array()
var _tis := PackedFloat64Array()
var _tl := PackedInt32Array()

var rod_a := PackedInt32Array()               # ropes, rubber bands, rods
var rod_b := PackedInt32Array()
var rod_la := PackedVector2Array()
var rod_lb := PackedVector2Array()
var rod_len := PackedFloat64Array()
var rod_pull := PackedByteArray()             # 1 = rope: only pulls
var rod_hz := PackedFloat64Array()
var rod_z := PackedFloat64Array()
var rod_i := PackedFloat64Array()
var _rn := PackedVector2Array()
var _rra := PackedFloat64Array()
var _rrb := PackedFloat64Array()
var _rm := PackedFloat64Array()
var _rc := PackedFloat64Array()
var _rbr := PackedFloat64Array()
var _rms := PackedFloat64Array()
var _ris := PackedFloat64Array()
var _rl := PackedInt32Array()

func _init(g := Vector2(0, -20)) -> void: grav = g; body(Vector2.ZERO, [], {"type": 0})

# ================================================================ shapes: [corners, radius, area, inertia, centre]
static func box(w: float, h: float, off := Vector2.ZERO, rot := 0.0, r := -1.0) -> Array:
	if r < 0: r = minf(.04, minf(w, h) * .2)
	var x := w / 2 - r; var y := h / 2 - r; var t := Transform2D(rot, off)
	return [t * PackedVector2Array([Vector2(-x, -y), Vector2(x, -y), Vector2(x, y), Vector2(-x, y)]), r, w * h, w * h * (w * w + h * h) / 12, off]
static func ball(r: float, off := Vector2.ZERO) -> Array: return [PackedVector2Array([off]), r, PI * r * r, PI * r * r * r * r / 2, off]
static func pill(a: Vector2, b: Vector2, r: float) -> Array:
	var l := a.distance_to(b); var q := l * 2 * r; var c := PI * r * r
	return [PackedVector2Array([a, b]), r, q + c, q * (l * l + 4 * r * r) / 12 + c * (r * r / 2 + l * l / 4), (a + b) / 2]
static func poly(p: PackedVector2Array, r := .0) -> Array:       # convex, any winding
	var s := 0.0; var c := Vector2.ZERO; var j := 0.0; var o := p[0]
	for i in range(1, p.size() - 1): var a := p[i] - o; var b := p[i + 1] - o; var x := a.cross(b); s += x; c += (a + b) * x / 3; j += x * (a.dot(a) + a.dot(b) + b.dot(b)) / 12
	if s < 0: p = p.duplicate(); p.reverse(); return poly(p, r)
	c /= s; return [p, r, s / 2, maxf(j - s / 2 * c.dot(c), .0001), o + c]

# ================================================================ bodies
func body(p: Vector2, shapes: Array, o := {}) -> int:
	var b := type.find(FREE)
	if b < 0:
		b = type.size()
		type.append(0); pos.append(p); vel.append(p); ang.append(0); om.append(0); im.append(0); ii.append(0); fr.append(0); re.append(0); gs.append(1); bin.append(0); ld.append(0); ad.append(0)
		grp.append(0); layer.append(1); mask.append(-1); com.append(p); calm.append(0); up.append(1); gnd.append(-1); gn.append(Vector2.UP); tag.append(null); _own.append(PackedInt32Array()); _dp.append(Vector2.ZERO); _da.append(0)
	var ty: int = o.get("type", 2); var a: float = o.get("ang", 0.0)
	type[b] = ty; vel[b] = o.get("vel", Vector2.ZERO); ang[b] = a; om[b] = o.get("om", 0.0); fr[b] = o.get("fr", .6); re[b] = o.get("re", .05); gs[b] = o.get("gs", 1.0); ld[b] = o.get("ld", .02); ad[b] = o.get("ad", .15)
	grp[b] = o.get("grp", 0); layer[b] = o.get("layer", 1); mask[b] = o.get("mask", -1); calm[b] = 0; up[b] = 1 if ty else 0; gnd[b] = -1; tag[b] = o.get("tag"); bin[b] = o.get("bin", 0) * 1000.0; _dp[b] = Vector2.ZERO; _da[b] = 0
	var m := 0.0; var c := Vector2.ZERO; var j := 0.0; var d: float = o.get("dens", 1.0)
	for s: Array in shapes: m += s[2]; c += s[4] * s[2]
	if m > 0: c /= m
	if ty != 2: c = Vector2.ZERO                      # moved by hand: turns around its origin
	for s: Array in shapes: j += s[3] + s[2] * c.distance_squared_to(s[4])
	im[b] = 1.0 / (m * d) if ty == 2 and m > 0 else 0.0; ii[b] = 1.0 / (j * d) if ty == 2 and j > 0 and not o.get("fix", false) else 0.0
	com[b] = c; pos[b] = p + c.rotated(a)
	var own := PackedInt32Array()
	for s: Array in shapes: own.append(_shape(b, s, c))
	_own[b] = own
	return b

func _shape(b: int, s: Array, c: Vector2) -> int:
	var i := _sb.find(-1)
	if i < 0: i = _sb.size(); _sb.append(b); _sr.append(0); _sv.append(null); _sn.append(null); _wv.append(null); _wn.append(null); _x0.append(0); _x1.append(0); _y0.append(0); _y1.append(0)
	var v := Transform2D(0, -c) * (s[0] as PackedVector2Array); var n := PackedVector2Array()
	for k in v.size(): var e := v[(k + 1) % v.size()] - v[k]; n.append(Vector2(e.y, -e.x).normalized())
	_sb[i] = b; _sr[i] = s[1]; _sv[i] = v; _sn[i] = n; _ord.append(i); _place(i)
	return i

func _place(i: int) -> void:
	var b := _sb[i]; var a := ang[b]; var v: PackedVector2Array = Transform2D(a, pos[b]) * (_sv[i] as PackedVector2Array); _wv[i] = v
	if v.size() > 1: _wn[i] = Transform2D(a, Vector2.ZERO) * (_sn[i] as PackedVector2Array)
	var lo := v[0]; var hi := lo; var r := _sr[i] + .03
	for k in range(1, v.size()): lo = lo.min(v[k]); hi = hi.max(v[k])
	var d := vel[b] * _dt
	_x0[i] = lo.x - r + minf(d.x, 0); _x1[i] = hi.x + r + maxf(d.x, 0); _y0[i] = lo.y - r + minf(d.y, 0); _y1[i] = hi.y + r + maxf(d.y, 0)
	var z := bin[b]
	if z != 0:
		if tall: _y0[i] += z; _y1[i] += z
		else: _x0[i] += z; _x1[i] += z

func drop(b: int) -> void:                    # take a body out, with everything tied to it
	if b <= 0 or type[b] == FREE: return
	for i in ca.size():
		if ca[i] == b: wake(cb[i])
		elif cb[i] == b: wake(ca[i])
	for i in type.size(): if up[i] == 0 and type[i] == 2 and near_box(i, b): wake(i)
	for i in pin_a.size(): if pin_a[i] >= 0 and (pin_a[i] == b or pin_b[i] == b): unpin(i)
	for i in tw_a.size(): if tw_a[i] >= 0 and (tw_a[i] == b or tw_b[i] == b): untwist(i)
	for i in rod_a.size(): if rod_a[i] >= 0 and (rod_a[i] == b or rod_b[i] == b): unrod(i)
	for s in _own[b]: _sb[s] = -1; _ord.remove_at(_ord.find(s))
	_own[b] = PackedInt32Array(); type[b] = FREE; up[b] = 0; im[b] = 0; ii[b] = 0
	for i in range(ca.size() - 1, -1, -1): if ca[i] == b or cb[i] == b: ca[i] = 0; cb[i] = 0; ci[i] = 0

func has(b: int) -> bool: return b >= 0 and b < type.size() and type[b] != FREE
func wake(b: int) -> void: if type[b] == 2: up[b] = 1; calm[b] = 0
func near_box(a: int, b: int, m := .06) -> bool:
	for i in _own[a]: for j in _own[b]: if _x0[i] < _x1[j] + m and _x0[j] < _x1[i] + m and _y0[i] < _y1[j] + m and _y0[j] < _y1[i] + m: return true
	return false
func mass(b: int) -> float: return 1.0 / im[b] if im[b] > 0 else INF
func origin(b: int) -> Vector2: return pos[b] - com[b].rotated(ang[b])
func at(b: int, local: Vector2) -> Vector2: return pos[b] + (local - com[b]).rotated(ang[b])       # drawing point -> world
func to_local(b: int, p: Vector2) -> Vector2: return (p - pos[b]).rotated(-ang[b]) + com[b]
func speed_at(b: int, p: Vector2) -> Vector2: var r := p - pos[b]; return vel[b] + Vector2(-r.y, r.x) * om[b]
func push(b: int, j: Vector2, p := Vector2.INF) -> void:      # impulse
	if type[b] != 2: return
	wake(b); vel[b] += j * im[b]
	if p != Vector2.INF: om[b] += (p - pos[b]).cross(j) * ii[b]
func move_to(b: int, p: Vector2, a := 0.0) -> void: ang[b] = a; pos[b] = p + com[b].rotated(a); wake(b); replace(b)
func replace(b: int) -> void: for s in _own[b]: _place(s)
func top(b: int) -> float:
	var t := -INF
	for s in _own[b]: t = maxf(t, _y1[s] - .03 - (bin[b] if tall else 0.0))
	return t
func low(b: int) -> float:
	var t := INF
	for s in _own[b]: t = minf(t, _y0[s] + .03 - (bin[b] if tall else 0.0))
	return t
func list() -> Array: return range(1, type.size()).filter(func(b: int) -> bool: return type[b] == 2)

func blast(p: Vector2, r: float, power: float, only := -1) -> void:
	for b in range(1, type.size()):
		if type[b] != 2 or layer[b] & only == 0: continue
		var d := pos[b] - p; var l := d.length()
		if l < r: wake(b); vel[b] += d / maxf(l, .1) * power * (1 - l / r) * minf(1.0, im[b] * 2 + .3); om[b] += (d.x if absf(d.x) > .01 else .3) * -power * .3 * (1 - l / r)
func touching(b: int) -> Array:
	var a := []
	for i in ca.size():
		if ci[i] <= 0: continue
		if ca[i] == b and not cb[i] in a: a.append(cb[i])
		elif cb[i] == b and not ca[i] in a: a.append(ca[i])
	return a
func inside(b: int, p: Vector2, r := 0.0) -> bool:           # is a circle touching this body
	for s in _own[b]:
		var v: PackedVector2Array = _wv[s]; var rr := r + _sr[s]
		if v.size() == 1:
			if p.distance_to(v[0]) < rr: return true
			continue
		var n: PackedVector2Array = _wn[s]; var ok := true; var near := INF
		for i in v.size():
			if n[i].dot(p - v[i]) > 0: ok = false; near = minf(near, Geometry2D.get_closest_point_to_segment(p, v[i], v[(i + 1) % v.size()]).distance_to(p))
		if ok or near < rr: return true
	return false
func find_at(p: Vector2, r := 0.0, only := -1, skip := 0) -> int:       # nearest body that touches the circle, 0 = none
	var best := 0; var bd := INF
	for b in range(1, type.size()): if type[b] == 2 and layer[b] & only and (skip == 0 or grp[b] != skip) and pos[b].distance_to(p) < bd and inside(b, p, r): best = b; bd = pos[b].distance_to(p)
	return best

# ================================================================ joints
func pin(a: int, b: int, p: Vector2, hz := 0.0, force := INF) -> int:           # a point of both stays together; hz > 0 = soft like a hand
	var i := pin_a.find(-1)
	if i < 0: i = pin_a.size(); pin_a.append(0); pin_b.append(0); pin_la.append(p); pin_lb.append(p); pin_hz.append(0); pin_max.append(0); pin_i.append(p); _pra.append(p); _prb.append(p); _pc.append(p); _k1.append(p); _k2.append(p); _pbr.append(0); _pms.append(0); _pis.append(0)
	pin_a[i] = a; pin_b[i] = b; pin_la[i] = (p - pos[a]).rotated(-ang[a]); pin_lb[i] = (p - pos[b]).rotated(-ang[b]); pin_hz[i] = hz; pin_max[i] = force; pin_i[i] = Vector2.ZERO; wake(a); wake(b)
	return i
func unpin(i: int) -> void: if pin_a[i] >= 0: wake(pin_a[i]); wake(pin_b[i]); pin_a[i] = -1
func pin_force(i: int) -> float: return pin_i[i].length() * sub / _dt
func twist(a: int, b: int, kind: int, x := 0.0, force := INF, hz := 5.0, z := 1.0) -> int:      # spring to an angle, motor, limit; angle = ang[b] - ang[a]
	var i := tw_a.find(-1)
	if i < 0: i = tw_a.size(); tw_a.append(0); tw_b.append(0); tw_k.append(0); tw_x.append(0); tw_hz.append(0); tw_z.append(0); tw_max.append(0); tw_i.append(0); _tm.append(0); _tc.append(0); _tbr.append(0); _tms.append(0); _tis.append(0)
	tw_a[i] = a; tw_b[i] = b; tw_k[i] = kind; tw_x[i] = x; tw_hz[i] = hz; tw_z[i] = z; tw_max[i] = force; tw_i[i] = 0
	return i
func untwist(i: int) -> void: tw_a[i] = -1
func hinge(a: int, b: int, p: Vector2, lo := -INF, hi := INF) -> int:           # pin with limits
	if lo > -INF: twist(a, b, LOW, lo)
	if hi < INF: twist(a, b, HIGH, hi)
	return pin(a, b, p)
func rod(a: int, b: int, pa: Vector2, pb: Vector2, length := -1.0, pull := false, hz := 0.0, z := 1.0) -> int:      # pull = rope, hz > 0 = rubber
	var i := rod_a.find(-1)
	if i < 0: i = rod_a.size(); rod_a.append(0); rod_b.append(0); rod_la.append(pa); rod_lb.append(pa); rod_len.append(0); rod_pull.append(0); rod_hz.append(0); rod_z.append(0); rod_i.append(0); _rn.append(pa); _rra.append(0); _rrb.append(0); _rm.append(0); _rc.append(0); _rbr.append(0); _rms.append(0); _ris.append(0)
	rod_a[i] = a; rod_b[i] = b; rod_la[i] = (pa - pos[a]).rotated(-ang[a]); rod_lb[i] = (pb - pos[b]).rotated(-ang[b]); rod_len[i] = length if length >= 0 else pa.distance_to(pb); rod_pull[i] = int(pull); rod_hz[i] = hz; rod_z[i] = z; rod_i[i] = 0; wake(a); wake(b)
	return i
func unrod(i: int) -> void: if rod_a[i] >= 0: wake(rod_a[i]); wake(rod_b[i]); rod_a[i] = -1
func rod_ends(i: int) -> Array: var a := rod_a[i]; var b := rod_b[i]; return [pos[a] + rod_la[i].rotated(ang[a]), pos[b] + rod_lb[i].rotated(ang[b])]
func rope(a: int, b: int, pa: Vector2, pb: Vector2, n: int, r := .08, o := {}) -> PackedInt32Array:       # chain of n small balls, returns their numbers
	var l := pa.distance_to(pb) / (n + 1); var q := a; var last := pa; var out := PackedInt32Array(); o = o.duplicate(); o.get_or_add("ld", .4); o.get_or_add("dens", 3.0)
	for i in n: var p := pa.lerp(pb, (i + 1.0) / (n + 1)); var c := body(p, [ball(r)], o); rod(q, c, last, p, l, true); q = c; last = p; out.append(c)
	rod(q, b, last, pb, l, true); rod(a, b, pa, pb, l * (n + 1), true)       # the last one keeps heavy loads from stretching the chain
	return out

# ================================================================ step
func step(dt: float) -> void:
	ticks += 1; _dt = dt; hits.clear(); _act.clear()
	for b in type.size():
		gnd[b] = -1
		if up[b] == 1 and (type[b] == 1 or type[b] == 2):
			if not pos[b].is_finite() or not is_finite(ang[b]) or not vel[b].is_finite() or not is_finite(om[b]): push_warning("phys: body %d lost" % b); pos[b] = Vector2(0, 50); vel[b] = Vector2.ZERO; ang[b] = 0; om[b] = 0
			_act.append(b)
	for i in _ord: if up[_sb[i]] == 1: _place(i)
	_find()
	var h := dt / sub
	_joints(h)
	var stiff := minf(HZ, .25 / h); var o1 := TAU * stiff; var s1 := 6.0 + h * o1; var s2 := h * o1 * s1; var s3 := 1.0 / (1.0 + s2)
	var br := o1 / s1; var ms := s2 * s3; var isc := s3
	o1 *= 2; s1 = 6.0 + h * o1; s2 = h * o1 * s1; s3 = 1.0 / (1.0 + s2)
	var br2 := o1 / s1; var ms2 := s2 * s3; var isc2 := s3
	var inv := 1.0 / h; var cc := ca.size()
	for q in sub:
		for b in _act:
			if type[b] == 2:
				var v := (vel[b] + grav * (gs[b] * h)) * (1.0 / (1.0 + h * ld[b])); var l := v.length_squared()
				if l > 4900: v *= 70.0 / sqrt(l)
				vel[b] = v; om[b] = clampf(om[b] / (1.0 + h * ad[b]), -50, 50)
		for c in cc:                                      # warm start
			var j := ci[c]
			if j == 0.0: continue
			var t := _it[c]; var a := ca[c]; var b := cb[c]; var f := cn[c] * j + _ct[c] * t
			vel[a] -= f * im[a]; om[a] -= ii[a] * (_ra[c] * j + _ta[c] * t); vel[b] += f * im[b]; om[b] += ii[b] * (_rb[c] * j + _tb[c] * t)
		_warm()
		_solve_joints(true, h)
		_solve(true, inv, br, ms, isc, br2, ms2, isc2)
		for b in _act: var d := vel[b] * h; var w := om[b] * h; pos[b] += d; _dp[b] += d; ang[b] += w; _da[b] += w
		_solve_joints(false, h)
		_solve(false, inv, br, ms, isc, br2, ms2, isc2)
	_finish(dt)

func _solve(soft: bool, inv: float, br: float, ms: float, isc: float, br2: float, ms2: float, isc2: float) -> void:
	for c in ca.size():
		var a := ca[c]; var b := cb[c]; var ma := im[a]; var mb := im[b]; var ja := ii[a]; var jb := ii[b]
		var va := vel[a]; var vb := vel[b]; var wa := om[a]; var wb := om[b]; var n := cn[c]; var p := ci[c]
		if p > 0.0:                                       # friction first, support has the last word
			var t := _ct[c]; var ta := _ta[c]; var tb := _tb[c]; var lim := _cf[c] * p; var o := _it[c]
			var x := clampf(o - _mt[c] * (t.dot(vb - va) + wb * tb - wa * ta), -lim, lim)
			_it[c] = x; x -= o; va -= t * (x * ma); wa -= ja * x * ta; vb += t * (x * mb); wb += jb * x * tb
		var ra := _ra[c]; var rb := _rb[c]
		var s := cs[c] + n.dot(_dp[b] - _dp[a]) + _da[b] * rb - _da[a] * ra
		var vn := n.dot(vb - va) + wb * rb - wa * ra; var j := 0.0
		if s > 0.0: j = -_mn[c] * (vn + s * inv)
		elif not soft: j = -_mn[c] * vn
		elif _hard[c]: j = -_mn[c] * ms2 * (vn + maxf(br2 * s, -4.0)) - isc2 * p
		else: j = -_mn[c] * ms * (vn + maxf(br * s, -4.0)) - isc * p
		var q := maxf(p + j, 0.0); ci[c] = q; j = q - p
		if q > _mx[c]: _mx[c] = q
		vel[a] = va - n * (j * ma); om[a] = wa - ja * j * ra; vel[b] = vb + n * (j * mb); om[b] = wb + jb * j * rb

func _finish(dt: float) -> void:
	var now := {}; _imp.clear()
	for c in ca.size():
		var a := ca[c]; var b := cb[c]; var v := _rv[c]; var key := _ck[c]; var pair := key >> 8
		if v < -1.0 and _mx[c] > 0.0:                     # bounce
			var e := maxf(re[a], re[b])
			if e > .06:
				var n := cn[c]; var vn := n.dot(vel[b] - vel[a]) + om[b] * _rb[c] - om[a] * _ra[c]; var p := ci[c]; var q := maxf(p - _mn[c] * (vn + e * v), 0); ci[c] = q; q -= p
				vel[a] -= n * (q * im[a]); om[a] -= ii[a] * q * _ra[c]; vel[b] += n * (q * im[b]); om[b] += ii[b] * q * _rb[c]
			if v < -1.6 and not _old.has(pair) and not now.has(pair): hits.append([a, b, cp[c], -v])
		if ci[c] > 0.0:
			now[pair] = 1; _imp[key] = Vector2(ci[c], _it[c]); var ny := cn[c].y
			if ny > .5 and (gnd[b] < 0 or ny > gn[b].y): gnd[b] = a; gn[b] = cn[c]
			elif ny < -.5 and (gnd[a] < 0 or -ny > gn[a].y): gnd[a] = b; gn[a] = -cn[c]
	_old = now
	for b in _act:
		_dp[b] = Vector2.ZERO; _da[b] = 0
		if quiet and gnd[b] >= 0 and absf(om[b]) < .25 and vel[b].length_squared() < .04: om[b] *= .8; vel[b] *= .94       # tall piles do not creep
		if ang[b] > 60 or ang[b] < -60: _unwind(b)
	if nap: _sleep(dt)

func _unwind(b: int) -> void:                 # keep angles small as long as no joint counts turns
	for i in tw_a.size(): if tw_a[i] >= 0 and tw_k[i] != MOTOR and (tw_a[i] == b or tw_b[i] == b): return
	ang[b] = wrapf(ang[b], -PI, PI)

func _sleep(dt: float) -> void:               # whole piles fall asleep together
	var root := PackedInt32Array(); root.resize(type.size())
	for b in type.size(): root[b] = b
	for b in _act:
		if type[b] == 2 and vel[b].length_squared() < .006 and absf(om[b]) < .08: calm[b] += dt
		else: calm[b] = 0
	for c in ca.size(): if ci[c] > 0.0: _link(root, ca[c], cb[c])
	for i in _pl: _link(root, pin_a[i], pin_b[i])
	for i in _rl: _link(root, rod_a[i], rod_b[i])
	var least := {}
	for b in _act:
		if type[b] != 2: continue
		var r := _root(root, b); least[r] = minf(least.get(r, 9.0), calm[b])
	for b in _act:
		if type[b] != 2: continue
		if least[_root(root, b)] > .6: up[b] = 0; vel[b] = Vector2.ZERO; om[b] = 0
	if _act.is_empty(): return
	for c in ca.size(): if up[ca[c]] == 0 and up[cb[c]] == 0 and ci[c] > 0: _ice[_ck[c]] = Vector2(ci[c], _it[c])
	if _ice.size() > 600: _ice.clear()

func _root(r: PackedInt32Array, i: int) -> int:
	while r[i] != i: r[i] = r[r[i]]; i = r[i]
	return i
func _link(r: PackedInt32Array, a: int, b: int) -> void:
	if type[a] == 1 or type[b] == 1:                      # something moving keeps what it touches awake
		var k := a if type[a] == 1 else b
		if vel[k].length_squared() > .0001 or absf(om[k]) > .001: calm[a] = 0; calm[b] = 0
	if type[a] == 2 and type[b] == 2: r[_root(r, a)] = _root(r, b)

# ================================================================ who touches whom
func ground(x0: float, step_: float, heights: PackedFloat32Array, o := {}) -> int: hx0 = x0; hstep = step_; hy = heights; hbody = body(Vector2.ZERO, [], o.merged({"type": 0})); return hbody
func _bumps(t: int, b: int) -> void:          # shape t against the bumpy ground
	var v: PackedVector2Array = _wv[t]; var r := _sr[t]; var m := maxf(.04, vel[b].length() * _dt); var last := hy.size() - 2; var key := (4095 << 12 | t) << 8
	if v.size() > 1:
		for i in v.size():
			var q := v[i]; var k := clampi(int((q.x - hx0) / hstep), 0, last); var h0 := hy[k]; var n := Vector2(h0 - hy[k + 1], hstep).normalized(); var d := n.dot(q - Vector2(hx0 + k * hstep, h0))
			if d < r + m: _con(hbody, b, n, q - n * ((d + r) / 2), d - r, key | i)
		return
	var c := v[0]; var got := false; var bd := r + m; var bp := Vector2.ZERO
	for k in range(clampi(int((c.x - r - hx0) / hstep), 0, last), clampi(int((c.x + r - hx0) / hstep), 0, last) + 1):
		var p := Vector2(hx0 + k * hstep, hy[k]); var e := Vector2(hstep, hy[k + 1] - hy[k]); var w := c - p; var u := w.dot(e) / e.length_squared()
		if u >= 0 and u <= 1:
			var n := Vector2(-e.y, e.x).normalized(); var d := n.dot(w)
			if d < r + m: got = true; _con(hbody, b, n, c - n * ((d + r) / 2), d - r, key | k & 127)
		else:
			var g := p + e if u > 1 else p; var d := g.distance_to(c)
			if d < bd: bd = d; bp = g
	if not got and bd < r + m and bd > .001 and c.y > bp.y: var n := (c - bp) / bd; _con(hbody, b, n, c - n * ((bd + r) / 2), bd - r, key | 200)

func _find() -> void:
	ca.clear(); cb.clear(); cn.clear(); cp.clear(); cs.clear(); ci.clear(); _ct.clear(); _ra.clear(); _rb.clear(); _ta.clear(); _tb.clear(); _mn.clear(); _mt.clear(); _cf.clear(); _it.clear(); _rv.clear(); _mx.clear(); _hard.clear(); _ck.clear()
	var p0 := _y0 if tall else _x0; var p1 := _y1 if tall else _x1; var q0 := _x0 if tall else _y0; var q1 := _x1 if tall else _y1
	for i in range(1, _ord.size()):                       # nearly sorted already
		var s := _ord[i]; var x := p0[s]; var j := i - 1
		while j >= 0 and p0[_ord[j]] > x: _ord[j + 1] = _ord[j]; j -= 1
		_ord[j + 1] = s
	var n := _ord.size()
	for i in n:
		var s := _ord[i]; var a := _sb[s]; var e := p1[s]; var y0 := q0[s]; var y1 := q1[s]; var g := grp[a]; var dyn := im[a] > 0 ; var on := up[a] == 1
		for k in range(i + 1, n):
			var t := _ord[k]
			if p0[t] > e: break
			if q0[t] > y1 or q1[t] < y0: continue
			var b := _sb[t]
			if a == b or not (dyn or im[b] > 0) or not (on or up[b] == 1) or g > 0 and g == grp[b] or mask[a] & layer[b] == 0 or mask[b] & layer[a] == 0: continue
			if s < t: _pair(s, t, a, b)
			else: _pair(t, s, b, a)
	if hbody:
		for s in _ord:
			var b := _sb[s]
			if type[b] == 2 and up[b] == 1 and mask[b] & layer[hbody]: _bumps(s, b)

func _pair(s: int, t: int, a: int, b: int) -> void:
	var before := ca.size(); var na: PackedVector2Array = _wv[s]; var nb: PackedVector2Array = _wv[t]
	var m := maxf(.04, (vel[b] - vel[a]).length() * _dt); var key := (s << 12 | t) << 8
	if na.size() == 1:
		if nb.size() == 1:
			var d := nb[0] - na[0]; var l := d.length(); var r := _sr[s] + _sr[t]
			if l - r < m: var n := d / l if l > .0001 else Vector2.UP; _con(a, b, n, na[0] + n * (_sr[s] + (l - r) / 2), l - r, key)
		else: _round(t, s, b, a, true, m, key)
	elif nb.size() == 1: _round(s, t, a, b, false, m, key)
	else: _flat(s, t, a, b, m, key)
	if ca.size() > before:                                # a moving body wakes a sleeping one
		if up[a] == 0 and type[a] == 2 and (type[b] == 1 or calm[b] == 0): _rouse(a)
		elif up[b] == 0 and type[b] == 2 and (type[a] == 1 or calm[a] == 0): _rouse(b)
func _rouse(b: int) -> void: up[b] = 1; calm[b] = 0; _act.append(b)

func _round(s: int, t: int, a: int, b: int, swap: bool, m: float, key: int) -> void:       # polygon s of a, circle t of b
	var v: PackedVector2Array = _wv[s]; var n: PackedVector2Array = _wn[s]; var c: Vector2 = _wv[t][0]; var r := _sr[s] + _sr[t]; var best := -INF; var e := 0
	for i in v.size():
		var d := n[i].dot(c - v[i])
		if d > best:
			if d > r + m: return
			best = d; e = i
	var p := v[e]; var q := v[(e + 1) % v.size()]; var no := n[e]; var l := best
	if best > .0001:
		var u := (c - p).dot(q - p); var w := p
		if u <= 0: w = p
		elif (c - q).dot(p - q) <= 0: w = q; u = -1
		if u <= 0:
			var d := c - w; l = d.length()
			if l > r + m: return
			if l > .0001: no = d / l
	var x := c - no * ((l - _sr[s] + _sr[t]) / 2)
	if swap: _con(b, a, -no, x, l - r, key)
	else: _con(a, b, no, x, l - r, key)

func _flat(s: int, t: int, a: int, b: int, m: float, key: int) -> void:       # two polygons (a pill has two corners)
	var va: PackedVector2Array = _wv[s]; var vb: PackedVector2Array = _wv[t]; var na: PackedVector2Array = _wn[s]; var nb: PackedVector2Array = _wn[t]; var r := _sr[s] + _sr[t]; var mr := m + r
	var ea := 0; var eb := 0; var sa := -INF; var sb := -INF
	for i in va.size():
		var n := na[i]; var o := n.dot(va[i]); var d := INF
		for p in vb: d = minf(d, n.dot(p))
		d -= o
		if d > sa:
			if d > mr: return
			sa = d; ea = i
	for i in vb.size():
		var n := nb[i]; var o := n.dot(vb[i]); var d := INF
		for p in va: d = minf(d, n.dot(p))
		d -= o
		if d > sb:
			if d > mr: return
			sb = d; eb = i
	var flip := sb > sa + .002
	if flip: var x := va; va = vb; vb = x; x = na; na = nb; nb = x; ea = eb
	var no := na[ea]; var inc := 0; var low_ := INF                  # edge that looks at us the most
	for i in vb.size():
		var d := no.dot(nb[i])
		if d < low_: low_ = d; inc = i
	var v11 := va[ea]; var i12 := (ea + 1) % va.size(); var v12 := va[i12]; var v21 := vb[inc]; var i22 := (inc + 1) % vb.size(); var v22 := vb[i22]
	if r > 0 and maxf(sa, sb) > .001:                         # rounded corners that only meet at the corner
		var q := Geometry2D.get_closest_points_between_segments(v11, v12, v21, v22); var d := q[1] - q[0]; var l := d.length()
		if l > mr: return
		if l > .001 and absf(d.dot(no)) < l * .999:
			d /= l; var r1 := _sr[t] if flip else _sr[s]; var x := q[0] + d * (r1 + (l - r) / 2)
			if flip: _con(a, b, -d, x, l - r, key | 250)
			else: _con(a, b, d, x, l - r, key | 250)
			return
	var tn := Vector2(-no.y, no.x); var up1 := tn.dot(v12 - v11); var up2 := tn.dot(v21 - v11); var lo2 := tn.dot(v22 - v11)
	if up2 < 0 or up1 < lo2: return
	var span := up2 - lo2; var p1 := v22; var p2 := v21
	if span > .0001:
		if lo2 < 0: p1 = v22.lerp(v21, -lo2 / span)
		if up2 > up1: p2 = v22.lerp(v21, (up1 - lo2) / span)
	var d1 := no.dot(p1 - v11); var d2 := no.dot(p2 - v11); var rr := (_sr[t] - _sr[s] if flip else _sr[s] - _sr[t])
	if d1 < mr: _con(a, b, -no if flip else no, p1 + no * ((rr - d1) / 2), d1 - r, key | (ea << 4 | i22) & 127 | int(flip) << 7)
	if d2 < mr: _con(a, b, -no if flip else no, p2 + no * ((rr - d2) / 2), d2 - r, key | (i12 << 4 | inc | 8) & 127 | int(flip) << 7)

func _con(a: int, b: int, n: Vector2, p: Vector2, s: float, key: int) -> void:
	var ra := p - pos[a]; var rb := p - pos[b]; var t := Vector2(-n.y, n.x); var ma := im[a]; var mb := im[b]; var ja := ii[a]; var jb := ii[b]
	var na := ra.cross(n); var nb := rb.cross(n); var ta := ra.cross(t); var tb := rb.cross(t); var m := ma + mb
	ca.append(a); cb.append(b); cn.append(n); cp.append(p); cs.append(s); _ct.append(t); _ra.append(na); _rb.append(nb); _ta.append(ta); _tb.append(tb)
	_mn.append(1.0 / (m + ja * na * na + jb * nb * nb)); _mt.append(1.0 / (m + ja * ta * ta + jb * tb * tb)); _cf.append(sqrt(fr[a] * fr[b]) * fric); _mx.append(0); _hard.append(1 if ma == 0 or mb == 0 else 0); _ck.append(key)
	_rv.append(n.dot(vel[b] - vel[a]) + om[b] * nb - om[a] * na)
	var w: Variant = _imp.get(key)
	if w == null and not _ice.is_empty(): w = _ice.get(key); _ice.erase(key)
	if w == null: ci.append(0); _it.append(0)
	else: ci.append(w.x); _it.append(w.y)

# ================================================================ joints, inside
func _soft(hz: float, z: float, h: float) -> Vector3: var o := TAU * hz; var a := 2 * z + h * o; var b := h * o * a; var c := 1.0 / (1.0 + b); return Vector3(o / a, b * c, c)

func _joints(h: float) -> void:
	_pl.clear(); _tl.clear(); _rl.clear(); var std := _soft(minf(60.0, .3 / h), 2.0, h)
	for i in pin_a.size():
		var a := pin_a[i]
		if a < 0: continue
		var b := pin_b[i]
		if up[a] == 0 and up[b] == 0: continue
		if up[a] == 0 and type[a] == 2: _rouse(a)
		if up[b] == 0 and type[b] == 2: _rouse(b)
		_pl.append(i); var ra := pin_la[i].rotated(ang[a]); var rb := pin_lb[i].rotated(ang[b]); var ja := ii[a]; var jb := ii[b]; var m := im[a] + im[b]
		_pra[i] = Vector2(-ra.y, ra.x); _prb[i] = Vector2(-rb.y, rb.x); _pc[i] = pos[b] + rb - pos[a] - ra
		var xx := m + ja * ra.y * ra.y + jb * rb.y * rb.y; var yy := m + ja * ra.x * ra.x + jb * rb.x * rb.x; var xy := -ja * ra.x * ra.y - jb * rb.x * rb.y; var det := xx * yy - xy * xy
		if det > 0: det = 1.0 / det
		_k1[i] = Vector2(yy, -xy) * det; _k2[i] = Vector2(-xy, xx) * det
		var s := std if pin_hz[i] <= 0 else _soft(pin_hz[i], 1.0, h); _pbr[i] = s.x; _pms[i] = s.y; _pis[i] = s.z
	for i in tw_a.size():
		var a := tw_a[i]
		if a < 0: continue
		var b := tw_b[i]; var m := ii[a] + ii[b]
		if m == 0 or up[a] == 0 and up[b] == 0: continue
		_tl.append(i); _tm[i] = 1.0 / m; _tc[i] = ang[b] - ang[a] - tw_x[i]; var s := std if tw_k[i] != SPRING else _soft(tw_hz[i], tw_z[i], h); _tbr[i] = s.x; _tms[i] = s.y; _tis[i] = s.z
	for i in rod_a.size():
		var a := rod_a[i]
		if a < 0: continue
		var b := rod_b[i]
		if up[a] == 0 and up[b] == 0: continue
		if up[a] == 0 and type[a] == 2: _rouse(a)
		if up[b] == 0 and type[b] == 2: _rouse(b)
		_rl.append(i); var ra := rod_la[i].rotated(ang[a]); var rb := rod_lb[i].rotated(ang[b]); var d := pos[b] + rb - pos[a] - ra; var l := d.length(); var n := d / l if l > .001 else Vector2.UP
		_rn[i] = n; var xa := ra.cross(n); var xb := rb.cross(n); _rra[i] = xa; _rrb[i] = xb; _rm[i] = 1.0 / maxf(.000001, im[a] + im[b] + ii[a] * xa * xa + ii[b] * xb * xb); _rc[i] = l - rod_len[i]
		if rod_pull[i] and _rc[i] < -1.0: rod_i[i] = 0
		var s := std if rod_hz[i] <= 0 else _soft(rod_hz[i], rod_z[i], h); _rbr[i] = s.x; _rms[i] = s.y; _ris[i] = s.z

func _warm() -> void:
	for i in _pl:
		var a := pin_a[i]; var b := pin_b[i]; var j := pin_i[i]
		vel[a] -= j * im[a]; om[a] -= ii[a] * _pra[i].dot(j); vel[b] += j * im[b]; om[b] += ii[b] * _prb[i].dot(j)
	for i in _tl: var j := tw_i[i]; om[tw_a[i]] -= ii[tw_a[i]] * j; om[tw_b[i]] += ii[tw_b[i]] * j
	for i in _rl:
		var a := rod_a[i]; var b := rod_b[i]; var j := rod_i[i]; var n := _rn[i] * j
		vel[a] -= n * im[a]; om[a] -= ii[a] * _rra[i] * j; vel[b] += n * im[b]; om[b] += ii[b] * _rrb[i] * j

func _solve_joints(soft: bool, h: float) -> void:
	for i in _tl:
		var a := tw_a[i]; var b := tw_b[i]; var k := tw_k[i]; var o := tw_i[i]; var w := om[b] - om[a]; var j := 0.0
		if k == SPRING: j = -_tm[i] * _tms[i] * (w + _tbr[i] * (_tc[i] + _da[b] - _da[a])) - _tis[i] * o; var x := tw_max[i] * h; j = clampf(o + j, -x, x)
		elif k == MOTOR: var x := tw_max[i] * h; j = clampf(o - _tm[i] * (w - tw_x[i]), -x, x)
		else:
			var c := _tc[i] + _da[b] - _da[a]; var g := 1.0 if k == LOW else -1.0; c *= g; w *= g; o *= g
			if c > 0: j = -_tm[i] * (w + c / h)
			elif soft: j = -_tm[i] * _tms[i] * (w + maxf(_tbr[i] * c, -8)) - _tis[i] * o
			else: j = -_tm[i] * w
			j = maxf(o + j, 0) * g; o *= g
		tw_i[i] = j; j -= o; om[a] -= ii[a] * j; om[b] += ii[b] * j
	for i in _rl:
		var a := rod_a[i]; var b := rod_b[i]; var n := _rn[i]; var o := rod_i[i]; var ra := _rra[i]; var rb := _rrb[i]; var v := n.dot(vel[b] - vel[a]) + om[b] * rb - om[a] * ra; var j := 0.0
		var c := _rc[i] + n.dot(_dp[b] - _dp[a]) + _da[b] * rb - _da[a] * ra; var spring := rod_hz[i] > 0
		if rod_pull[i] and c < 0: j = -_rm[i] * (v + c / h)
		elif soft or spring: j = -_rm[i] * _rms[i] * (v + _rbr[i] * c) - _ris[i] * o
		else: j = -_rm[i] * v
		j = o + j
		if rod_pull[i]: j = minf(j, 0)
		rod_i[i] = j; j -= o; vel[a] -= n * (j * im[a]); om[a] -= ii[a] * j * ra; vel[b] += n * (j * im[b]); om[b] += ii[b] * j * rb
	for i in _pl:
		var a := pin_a[i]; var b := pin_b[i]; var pa := _pra[i]; var pb := _prb[i]; var d := vel[b] + pb * om[b] - vel[a] - pa * om[a]; var o := pin_i[i]
		if soft or pin_hz[i] > 0:
			d += (_pc[i] + _dp[b] - _dp[a] + pb * _da[b] - pa * _da[a]) * _pbr[i]
			d = Vector2(_k1[i].dot(d), _k2[i].dot(d)) * -_pms[i] - o * _pis[i]
		else: d = -Vector2(_k1[i].dot(d), _k2[i].dot(d))
		if pin_max[i] < INF: d = (o + d).limit_length(pin_max[i] * h) - o
		pin_i[i] = o + d; vel[a] -= d * im[a]; om[a] -= ii[a] * pa.dot(d); vel[b] += d * im[b]; om[b] += ii[b] * pb.dot(d)
