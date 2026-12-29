class_name Slap extends Module
# Kit for side view (or top view) slapstick on Phys: bodies packed small into S, smooth picture, a papered attic room behind the stage.
const Junk = preload("res://kits/junk.gd")
var ph: Phys
var figs := {}
var props := {}                               # everyone: key -> picture
var glow := {}

func start(g := -20.0) -> Phys: ph = Phys.new(Vector2(0, g * kn("grav"))); ph.fric = kn("fric") if kn("fric") == 1 else .3; return ph
func dark() -> bool: return knob.has("dark")

var half := false                             # physics only every second tick (the picture is smoothed anyway): much cheaper in the browser
var _due := 0.0
var _odd := false
func phys(dt: float) -> bool:                 # true = something moved, pack() is worth it
	_due += dt; _odd = not _odd
	if half and _odd: ph.hits.clear(); return false
	ph.step(_due); _due = 0; return true

# --- 6 bytes per body: place in 1/200, angle in 1/10000 of a turn ---
func pack_b(list: Array) -> PackedByteArray:
	var o := PackedByteArray(); o.resize(list.size() * 6)
	for i in list.size():
		var b: int = list[i]; var p := ph.origin(b) if ph.has(b) else Vector2(0, -150)
		o.encode_s16(i * 6, clampi(roundi(p.x * 200), -32000, 32000)); o.encode_s16(i * 6 + 2, clampi(roundi(p.y * 200), -32000, 32000)); o.encode_u16(i * 6 + 4, int(fposmod(ph.ang[b], TAU) / TAU * 10000) if ph.has(b) else 0)
	return o
static func p_of(d: PackedByteArray, i: int) -> Vector2: return Vector2(d.decode_s16(i * 6) / 200.0, d.decode_s16(i * 6 + 2) / 200.0) if d.size() >= i * 6 + 6 else Vector2(0, -150)
static func a_of(d: PackedByteArray, i: int) -> float: return d.decode_u16(i * 6 + 4) / 10000.0 * TAU if d.size() >= i * 6 + 6 else 0.0
static func v3(p: Vector2, z := 0.0) -> Vector3: return Vector3(p.x, p.y, z)

func glide(n: Node3D, p: Vector2, a: float, dt: float, z := 0.0, k := 32.0) -> void:      # to the place in S, smooth but never lagging much
	var q := Vector3(p.x, p.y, z); var f := 1 - exp(-k * dt)
	n.visible = p.y > -100
	if n.position.distance_squared_to(q) > 16: n.position = q; n.rotation.z = a
	else: n.position = n.position.lerp(q, f); n.rotation.z = lerp_angle(n.rotation.z, a, f)

# --- bodies that come and go: slot -> body. S.b = places, S.k = kinds (number in KINDS, 255 = empty) ---
var KINDS: Array = Prop.ALL
var slots: Array = []                         # host
var slot_k := PackedByteArray()
var slot_n: Array = []                        # everyone: pictures
var _shown := PackedByteArray()
func put(b: int, kind: String) -> int:
	var i := slots.find(-1)
	if i < 0: i = slots.size(); slots.append(b); slot_k.append(255)
	slots[i] = b; slot_k[i] = KINDS.find(kind); return i
func toss(i: int) -> void: ph.drop(slots[i]); slots[i] = -1; slot_k[i] = 255
func send_slots() -> void: S["b"] = pack_b(slots); S["k"] = slot_k.duplicate()
func picture(kind: String, _slot: int) -> Node3D: return Prop.node(kind)
func slot_z(_i: int) -> float: return 0.0
func show_slots(dt: float) -> void:
	var k: PackedByteArray = S.get("k", PackedByteArray())
	for i in k.size():
		if i >= slot_n.size(): slot_n.append(null); _shown.append(255)
		if _shown[i] != k[i]:
			if slot_n[i]: slot_n[i].queue_free(); slot_n[i] = null
			_shown[i] = k[i]
			if k[i] != 255: var n := picture(KINDS[k[i]], i); add_child(n); slot_n[i] = n; n.position = v3(p_of(S.b, i), slot_z(i)); n.rotation.z = a_of(S.b, i)
		if slot_n[i]: glide(slot_n[i], p_of(S.b, i), a_of(S.b, i), dt, slot_z(i))

func on_fx(n: String, a: Array) -> void: if n == "act" and figs.has(a[0]): figs[a[0]].act(a[1])

var _quiet := 0.0
func thuds(dt: float, least := 3.0) -> void:   # sounds and dust of the loudest impact, not too many at once
	_quiet -= dt
	if _quiet > 0: return
	var b := least; var w: Array = []
	for h: Array in ph.hits: if h[3] > b: b = h[3]; w = h
	if w: _quiet = .1; snd("kick" if b < 7 else "hit", clampf(1.35 - b * .04, .55, 1.3)); fx("burst", [v3(w[2], .6), Color("#e8d9bd"), clampi(int(b * .5) - 1, 1, 6)])

# --- the room ---
func room(wall: Color, band: Color, y0 := -1.5, z := -7.0, sd := 1, shelf := ["books", "mug", "ball", "pot", "jar", "die"], w := 34.0) -> void:      # y0 = height of the skirting
	var j := Junk.new(); var g := RandomNumberGenerator.new(); g.seed = sd; var wood := Color("#8a5535")
	j.box(Vector3(w * 2.4, 46, .4), wall, Vector3(0, y0 + 18, z), Vector3.ZERO, .02)
	for i in range(-14, 15): j.box(Vector3(w / 28, 46, .06), wall.lerp(band, .5), Vector3(i * w / 11, y0 + 18, z + .22), Vector3.ZERO, .01)
	j.box(Vector3(w * 2.4, 1.5, .5), wood.lightened(.1), Vector3(0, y0 + .4, z + .2), Vector3.ZERO, .08); j.box(Vector3(w * 2.4, .22, .7), wood.lightened(.25), Vector3(0, y0 + 1.2, z + .25), Vector3.ZERO, .06)
	for s: float in [-1.0, 1.0]:                                # picture and shelf at both sides
		var x := s * w * .33; var y := y0 + 11.5
		j.box(Vector3(3.6, 2.9, .3), Color("#c9973f"), Vector3(x * 1.15, y + .4, z + .4), Vector3(0, 0, g.randf_range(-.09, .09)), .12); j.box(Vector3(2.9, 2.2, .32), Color("#f4ead2"), Vector3(x * 1.15, y + .4, z + .45), Vector3.ZERO, .03)
		var c := [Color("#4ea04e"), Color("#3a78c2"), Color("#d9432f"), Color("#f2bd2c")][g.randi() % 4] as Color; j.ball(.62, c, Vector3(x * 1.15 - .4, y + .2, z + .6), Vector3(1.2, 1, .12)); j.ball(.4, c.lightened(.3), Vector3(x * 1.15 + .6, y + .7, z + .6), Vector3(1, 1, .12))
		if shelf.is_empty(): continue
		j.box(Vector3(6.4, .3, 1.7), wood, Vector3(x, y - 5.0, z + 1.0), Vector3.ZERO, .06)
		for k: float in [-2.4, 2.4]: j.box(Vector3(.25, .8, 1.1), wood.darkened(.15), Vector3(x + k, y - 5.5, z + .8), Vector3.ZERO, .05)
		for i in 4: j.thing(shelf[g.randi() % shelf.size()], Vector3(x - 2.3 + i * 1.5, y - 4.85, z + 1.1), g.randf_range(-.6, .6), .5, g.randi() % 7)
	j.bake(self, .8)

func slab(w: float, h: float, d: float, p: Vector3, c: Color, trim: Color, legs := 0.0) -> Node3D:       # table or shelf, p = middle of the top edge
	var j := Junk.new(); j.box(Vector3(w, h, d), c, Vector3(0, -h / 2, 0), Vector3.ZERO, minf(.12, h * .3)); j.box(Vector3(w + .12, minf(.18, h * .4), d + .14), trim, Vector3(0, -minf(.09, h * .2), 0), Vector3.ZERO, .05)
	if legs > 0: for s: float in [-1.0, 1.0]: j.box(Vector3(.45, legs, .45), c.darkened(.25), Vector3(s * (w / 2 - .5), -h - legs / 2, 0), Vector3.ZERO, .08)
	var n := MeshInstance3D.new(); n.mesh = Prop.bake(j); n.material_override = Prop._mat; n.position = p; add_child(n)
	return n

# piece of a disc lying flat (angles counter-clockwise seen from above, top at 0)
static func wedge(r0: float, r1: float, a0: float, a1: float, h: float, n := 7) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var f := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, no: Vector3) -> void: for v: Vector3 in [a, b, c, a, c, d]: st.set_normal(no); st.add_vertex(v)
	for k in n:
		var a := lerpf(a0, a1, float(k) / n); var b := lerpf(a0, a1, (k + 1.0) / n); var u := Vector3(cos(a), 0, -sin(a)); var v := Vector3(cos(b), 0, -sin(b)); var y := Vector3.DOWN * h; var m := (u + v).normalized()
		f.call(u * r0, v * r0, v * r1, u * r1, Vector3.UP); f.call(u * r1, v * r1, v * r1 + y, u * r1 + y, m)
		if r0 > .1: f.call(v * r0, u * r0, u * r0 + y, v * r0 + y, -m)
	for e: Array in [[a0, -1.0], [a1, 1.0]]:
		var u := Vector3(cos(e[0]), 0, -sin(e[0])); var y := Vector3.DOWN * h; var no: Vector3 = Vector3(-sin(e[0]), 0, -cos(e[0])) * e[1]
		if e[1] < 0: f.call(u * r0, u * r1, u * r1 + y, u * r0 + y, no)
		else: f.call(u * r1, u * r0, u * r0 + y, u * r1 + y, no)
	st.index(); return st.commit()
