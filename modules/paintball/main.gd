extends Shooter
# Splat Attack: the floor is a picture with a few dots per metre. The host sends blots, every computer paints the same ones.
const D := 3                             # dots per metre
var dots := PackedByteArray()            # 0 none, 1 red, 2 blue, 3 cannot be painted
var tex := PackedByteArray()
var small := PackedByteArray()           # the same for the little map, RGBA
var total := 1
var cnt := [0, 0]                        # host
var own := {}
var bump_t := {}
var _dirty := true
var _img: ImageTexture
var _map: ImageTexture
var _mt := 0.0

func setup() -> void:
	base("paintball", [{"name": ["Squirt gun", "Spritzpistole"], "guns": [SGuns.no("spray")], "ab": "blob", "abn": -1, "abcd": 9.0, "slide": true}, {"name": ["Paint roller", "Farbrolle"], "guns": [SGuns.no("roller")], "ab": "blob", "abn": -1, "abcd": 8.0, "slide": true, "hp": 130}, {"name": ["Bucket tosser", "Eimerschleuder"], "guns": [SGuns.no("bucket")], "ab": "blob", "abn": -1, "abcd": 9.0, "slide": true}])
	again = 3.0; S.merge({"ar": [0, 0], "own": {}, "sec": {}, "stop": true, "mute": true, "ph": 0}); _canvas()
	for i in ids: own[i] = 0; set_kit(i, rng.randi() % 3); spawn(i, 0.0); ask(i, {"t": "choice", "q": ["Your tool", "Dein Werkzeug"], "o": K.kits.map(func(k: Dictionary) -> Array: return k.name), "botspeed": .3})
	for i in ids: _blot(pl[i].p.x, pl[i].p.z, 1.6, team[i], i)
func on_answer(id: int, v: Variant) -> void: if S.ph == 0: set_kit(id, int(v))

func _canvas() -> void:
	dots.resize(m.w * m.h * D * D); tex.resize(dots.size() * 2); small.resize(dots.size() * 4); total = 0
	for y in m.h * D: for x in m.w * D:
		var ok := m.open(y / D * m.w + x / D); dots[y * m.w * D + x] = 0 if ok else 3; total += int(ok)

func _blot(px: float, pz: float, r: float, t: int, by := 0) -> void:
	var tc: Color = Game.TEAMS[t]; var w := m.w * D; var hh := m.h * D; var cx := (px - m.ox) * D; var cy := (pz - m.oz) * D; var rr := r * D; var v := t + 1; var sd := px * 1.7 + pz * 2.3
	for y in range(maxi(0, int(cy - rr)), mini(hh, int(cy + rr) + 2)):
		for x in range(maxi(0, int(cx - rr)), mini(w, int(cx + rr) + 2)):
			var i := y * w + x; var o := dots[i]
			if o == 3 or o == v: continue
			var dx := x + .5 - cx; var dy := y + .5 - cy; var q := dx * dx + dy * dy; var a := rr * (.84 + .16 * sin(atan2(dy, dx) * 5 + sd))
			if q > a * a: continue
			dots[i] = v; tex[i * 2] = 255 if t == 0 else 0; tex[i * 2 + 1] = 255 if t == 1 else 0; small[i * 4] = tc.r8; small[i * 4 + 1] = tc.g8; small[i * 4 + 2] = tc.b8; small[i * 4 + 3] = 255
			if by: cnt[t] += 1; own[by] += 1; if o > 0: cnt[o - 1] -= 1
	_dirty = true

func splat(pos: Vector3, nrm: Vector3, by: int, r: float) -> void:
	var p := pos
	if nrm.y < .5: p += nrm * .5; r *= .7
	if p.y - m.floor_at(p) > 2.4: return
	_put(p, by, r)
func _put(p: Vector3, by: int, r: float) -> void: var x := snappedf(p.x, .05); var z := snappedf(p.z, .05); _blot(x, z, r, team[by], by); ev(["pt", x, z, r, team[by]])
func on_fx(n: String, a: Array) -> void:
	if n == "ev" and Game.me.net.client: for e in a: if e[0] == "pt": _blot(e[1], e[2], e[3], e[4])
	super(n, a)

func rolled(id: int, yaw: float) -> void:
	var o: Dictionary = pl[id]; var d := Vector3(sin(yaw), 0, cos(yaw)); _put(o.p + d * .8, id, 1.15)
	for t in alive(1 - team[id]):
		var q: Vector3 = pl[t].p - o.p; if absf(q.y) < 1.2 and q.length() < 1.9 and q.normalized().dot(d) > .4 and time - bump_t.get(t, -9.0) > .45: bump_t[t] = time; hurt(t, id, 70, SGuns.no("roller"), false)
func killed(id: int, by: int, _gun: int) -> void: if by != id: _put(pl[id].p, by, 2.3)
func under(p: Vector3) -> int:           # 0 nothing, 1 red, 2 blue
	var x := int((p.x - m.ox) * D); var y := int((p.z - m.oz) * D)
	return dots[y * m.w * D + x] % 3 if x >= 0 and y >= 0 and x < m.w * D and y < m.h * D else 0
func feel(id: int, c: SCtl) -> void:
	var u := under(c.p) if c.ground else 0; c.surf = 0 if u == 0 else 1 if u == team[id] + 1 else -1
	if c.surf > 0 and c.low and c.kit: c.soak += 1; if c.soak % 5 == 0 and c.ammo[c.slot] < SGuns.g(c.gun()).mag: c.ammo[c.slot] += 1 if SGuns.g(c.gun()).mag > 10 or c.soak % 15 == 0 else 0; c.load_t = 0

func rules(_dt: float) -> void:
	if S.ph == 0 and time > 5: S.ph = 1; S.stop = false; S.mute = false; Game.me.unask(); limit += 5; snd("go")
	var d := {}
	for i in ids: if not pl[i].on: d[i] = ceili(pl[i].back - time)
	S["sec"] = d; S["ar"] = [snappedf(100.0 * cnt[0] / total, .1), snappedf(100.0 * cnt[1] / total, .1)]
	if _step % 6 == 0: for i in ids: S.own[i] = own[i] / (D * D)
	for i in ids: if pl[i].on and _step % 6 == 0 and under(pl[i].p) == team[i] + 1 and pl[i].hp < pl[i].max: pl[i].hp += 1
func rank() -> Array: return rank_teams(cnt[0], cnt[1])
func chip(id: int) -> String: return "%d m²" % S.get("own", {}).get(id, 0)
func hud_text() -> Array: return [[["Pick a tool", "Such dir ein Werkzeug aus"], UI.GOLD]] if S.ph == 0 else []
func hud_draw(h: SHud) -> void:
	var w := 620.0; var x := h.size.x / 2 - w / 2; var y := 92.0; var a: Array = S.ar; h.box(Rect2(x - 5, y - 5, w + 10, 44), UI.DARK, 16); if a[0] > 2: h.box(Rect2(x, y, w * a[0] / 100, 34), Game.TEAMS[0], 11)
	if a[1] > 2: h.box(Rect2(x + w * (1 - a[1] / 100), y, w * a[1] / 100, 34), Game.TEAMS[1], 11)
	h.txt(Vector2(x + 16, y + 26), "%d %%" % roundi(a[0]), 25, UI.CREAM, 0, 1000); h.txt(Vector2(x + w - 16, y + 26), "%d %%" % roundi(a[1]), 25, UI.CREAM, 2, 1000)
func paper() -> Texture2D: return _map

func build() -> void:
	super(); if dots.is_empty(): _canvas()
	if pic: pic.ground.set_shader_parameter("painted", 1.0); pic.ground.set_shader_parameter("ca", Game.TEAMS[0]); pic.ground.set_shader_parameter("cb", Game.TEAMS[1])
func view(dt: float) -> void:
	super(dt); _mt -= dt
	if not pic or not _dirty: return
	_dirty = false; var im := Image.create_from_data(m.w * D, m.h * D, false, Image.FORMAT_RG8, tex)
	if not _img: _img = ImageTexture.create_from_image(im); pic.ground.set_shader_parameter("paint", _img)
	else: _img.update(im)
	if _mt > 0: return
	_mt = .3
	var q := Image.create_from_data(m.w * D, m.h * D, false, Image.FORMAT_RGBA8, small)
	if not _map: _map = ImageTexture.create_from_image(q)
	else: _map.update(q)

var aims := {}
func goal(id: int, _b: SBot) -> Dictionary:
	if S.ph == 0: return {"p": pl[id].p, "stay": true}
	var t: Vector3 = aims.get(id, Vector3.INF)
	if t == Vector3.INF or t.distance_to(pl[id].p) < 1.6 or under(t) == team[id] + 1 and rng.randf() < .3:
		var bv := INF
		for k in 14:
			var c := rng.randi() % (m.w * m.h); if not m.open(c) or m.cyi[c] or m.nav.get_point_connections(c).size() < 3: continue
			var q := m.mid(c); var v: float = q.distance_to(pl[id].p) + (18 if under(q) == team[id] + 1 else 0 if under(q) == 0 else 3); if v < bv: bv = v; t = q
		aims[id] = t
	return {"p": t, "spray": true}
