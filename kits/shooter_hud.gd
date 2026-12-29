class_name SHud extends Control
# Crosshair, health, ammo, small map, kill feed, score table. Everything is drawn in one go.
var s: Shooter
var pic: SPic
var nums: Array = []             # [seat, pos, damage, time, head]
var feed: Array = []             # [by, id, gun, head, time]
var dirs: Array = []             # [from where, time]
var mark := 0.0
var mark_head := false
var mark_kill := 0.0
var red := 0.0
var big := ["", 0.0]
var small: ImageTexture
var _f := {}

func fnt(w: int) -> Font: return UI.font(w)
func txt(p: Vector2, t: String, size: int, c := UI.CREAM, al := 0, w := 900, line := 7) -> void:      # al: 0 left, 1 centre, 2 right
	var f := fnt(w); var x := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x; p.x -= x * al * .5
	if line: draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, line, Color(UI.DARK, c.a))
	draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
func box(r: Rect2, c: Color, rad := 10) -> void:
	var k := "%s%d" % [c.to_html(), rad]; if not _f.has(k): _f[k] = UI.sty(c, rad, 0)
	draw_style_box(_f[k], r)

func hit(id: int, p: Vector3, d: int, head: bool) -> void:
	mark = .16; mark_head = head
	for n in nums: if n[0] == id and n[3] < .45: n[2] += d; n[3] = 0.0; n[1] = p; n[4] = n[4] or head; return
	nums.append([id, p, d, 0.0, head])
func ouch(from: Vector3, d: int) -> void: red = minf(1, red + d / 60.0); dirs.append([from, 1.2]); if dirs.size() > 5: dirs.pop_front()
func kill(by: int, id: int, gi: int, head: bool) -> void: feed.append([by, id, gi, head, 6.0]); if feed.size() > 5: feed.pop_front()
func big_kill(id: int) -> void: mark_kill = .35; big = [L.t("%s falls apart!", "%s zerfällt!") % Game.me.nm(id), 1.5]
func col(id: int) -> Color: return Game.TEAMS[s.team[id]].lightened(.2) if s.team else Game.me.color(id)

func _process(dt: float) -> void:
	mark -= dt; mark_kill -= dt; red = maxf(0, red - dt * .9); big[1] -= dt
	for n in nums.duplicate(): n[3] += dt; if n[3] > .95: nums.erase(n)
	for f in feed.duplicate(): f[4] -= dt; if f[4] <= 0: feed.erase(f)
	for d in dirs.duplicate(): d[1] -= dt; if d[1] <= 0: dirs.erase(d)

func _map() -> void:
	var m := s.m; var im := Image.create(m.w * 4, m.h * 4, false, Image.FORMAT_RGBA8); var i := 0
	for y in m.h: for x in m.w: var h := m.height(i); im.fill_rect(Rect2i(x * 4, y * 4, 4, 4), Color(UI.DARK, .0) if m.d.rows[y][x] == " " else Color("#e9d8b0") if h >= 3 else Color("#8a6f58").lerp(Color("#c4a67c"), h / 2.5) if h > 0 else Color("#4a3830") if m.und[i] > 9 else Color("#6b5444")); i += 1
	small = ImageTexture.create_from_image(im)

var cost := 0.0                           # milliseconds of the last picture, for tests/editor.gd perf
func _draw() -> void: var t := Time.get_ticks_usec(); _paint(); cost = (Time.get_ticks_usec() - t) / 1000.0
func _paint() -> void:
	var a: Array = pic.shown(pic.who)
	if a.is_empty() or Game.me.flow.phase not in ["play", "result"]: return
	if Game.me.flow.phase == "result": return
	var z := size; var c := z / 2; var ct := pic.ctl(); var g := SGuns.g(a[3]); var me: int = s.me(); if Game.testing: me = s.ids[clampi(pic._seat_view, 0, s.ids.size() - 1)]
	if red > .01: for i in 4: var w := 150.0 * red; var k := Color(.85, .12, .08, red * .5); var n := Color(k, 0); draw_polygon([PackedVector2Array([Vector2.ZERO, Vector2(z.x, 0), Vector2(z.x, w), Vector2(0, w)]), PackedVector2Array([Vector2(0, z.y), Vector2(z.x, z.y), Vector2(z.x, z.y - w), Vector2(0, z.y - w)]), PackedVector2Array([Vector2.ZERO, Vector2(0, z.y), Vector2(w, z.y), Vector2(w, 0)]), PackedVector2Array([Vector2(z.x, 0), z, Vector2(z.x - w, z.y), Vector2(z.x - w, 0)])][i], PackedColorArray([k, k, n, n]))
	for x in s.S.get("sm", []): if x[2] == 0 and pic.cam.position.distance_to(x[0] + Vector3.UP * 1.2) < 2.6: draw_rect(Rect2(Vector2.ZERO, z), Color("#efe9dc")); break
	if pic.alive:
		if g.has("ads") and ct and ct.aim > .9: _scope(z, c)
		elif g.get("shot", "") != "ads": _cross(c, ct, g)
	if mark > 0:
		var k := Color("#ff5a3a") if mark_kill > 0 else Color("#ffd84a") if mark_head else Color.WHITE; var r := 9.0 + mark * 40
		for q: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: draw_line(c + q * r, c + q * (r + 11), UI.DARK, 7); draw_line(c + q * r, c + q * (r + 11), k, 4)
	for d in dirs:
		var to: Vector3 = d[0] - pic.cam.position; var ang := atan2(to.x, to.z) - (pic.cam.rotation.y + PI); var v := Vector2(-sin(ang), -cos(ang)); var q := Vector2(-v.y, v.x); draw_colored_polygon(PackedVector2Array([c + v * 190, c + v * 160 + q * 44, c + v * 168, c + v * 160 - q * 44]), Color(1, .25, .15, minf(1, d[1])))
	for n in nums:
		if pic.cam.is_position_behind(n[1]): continue
		var p := pic.cam.unproject_position(n[1] + Vector3.UP * (.4 + n[3] * .7)); txt(p, str(n[2]), 34 if not n[4] else 44, Color(Color("#ffd84a") if n[4] else Color.WHITE, 1 - maxf(0, n[3] - .6) * 2.8), 1, 1000, 9)
	for w: Array in s.hud_marks():
		var pp: Vector3 = w[0] + Vector3.UP * 2.2
		if pic.cam.is_position_behind(pp): continue
		var p := pic.cam.unproject_position(pp).clamp(Vector2(60, 150), z - Vector2(60, 160)); draw_circle(p, 21, UI.DARK); draw_circle(p, 17, w[2]); txt(p + Vector2(0, 9), w[1], 24, UI.DARK, 1, 1000, 0); txt(p + Vector2(0, 42), "%d m" % pic.cam.position.distance_to(w[0]), 17, UI.CREAM, 1, 900, 6)
	# health and ammo
	if pic.alive:
		var k: Dictionary = s.kit_at(a[5]); var mx := maxf(k.get("hp", 100), a[4]); var hp := clampf(a[4] / mx, 0, 1); box(Rect2(36, z.y - 92, 330, 54), UI.DARK, 14); if hp > .02: box(Rect2(42, z.y - 86, 318 * hp, 42), Color("#5fc24a") if hp > .5 else UI.GOLD if hp > .25 else Color("#ee4b3a"), 10)
		txt(Vector2(58, z.y - 53), str(a[4]), 34, UI.CREAM, 0, 1000)
		var arm: float = s.S.get("arm", {}).get(pic.who, 0.0)
		if arm > 0: box(Rect2(36, z.y - 118, 330, 20), UI.DARK, 9); box(Rect2(41, z.y - 113, maxf(14, 320 * minf(1, arm / 50)), 10), Color("#7fc8e8"), 5)
		if ct:
			txt(Vector2(z.x - 40, z.y - 98), L.p(g.name), 25, Color(g.col).lightened(.35), 2)
			if g.mag > 0: txt(Vector2(z.x - 40, z.y - 42), "%d / %d" % [ct.ammo[ct.slot], g.mag] if ct.load_t <= 0 else L.t("reloading", "lädt nach"), 50 if ct.load_t <= 0 else 32, UI.CREAM if ct.ammo[ct.slot] > g.mag * .25 else Color("#ff7a5a"), 2, 1000, 10)
			for i in ct.bag.size():              # what can be thrown or used, the one in the hand is bright
				var left_: int = ct.bag[i][1]; var on: bool = i == ct.sel; var w := 260.0 if ct.bag.size() == 1 else 206.0; var r := Rect2(z.x / 2 - ct.bag.size() * (w + 10) / 2 + i * (w + 10) + 5, z.y - 70, w, 42); box(r, UI.DARK, 12)
				if left_ != 0: box(Rect2(r.position, Vector2(w * clampf(1 - ct.ab_cd / k.get("abcd", .5), .1, 1), 42)), (UI.TEAL if ct.ab_cd <= 0 else Color("#3f4f55")) if on else Color("#4a4f55"), 12)
				txt(r.position + Vector2(w / 2, 30), ("Q  " if on else "") + L.p(SGuns.AB[ct.bag[i][0]]) + ("" if left_ < 0 else "  ×%d" % left_), 23 if ct.bag.size() == 1 else 20, UI.CREAM if left_ != 0 else Color(UI.CREAM, .35), 1, 900, 0)
			if ct.bag.size() > 1: txt(Vector2(z.x / 2, z.y - 84), L.t("G: the next one", "G: das nächste"), 17, Color(UI.CREAM, .8), 1, 800, 5)
	if pic.who != me and pic.alive: txt(Vector2(c.x, z.y - 120), L.t("Watching ", "Du siehst ") + Game.me.nm(pic.who), 28, col(pic.who).lightened(.2), 1)
	elif not pic.alive and s.S.get("sec", {}).has(me): txt(Vector2(c.x, c.y + 150), L.t("Back in %d", "Zurück in %d") % s.S.sec[me], 40, UI.CREAM, 1, 1000, 10)
	s.hud_draw(self)
	# text in the middle and on top
	var y := 160.0
	var tx := s.scores(); if tx: txt(Vector2(c.x, 122), tx, 44, UI.CREAM, 1, 1000, 10); y = 166 + s.lower
	for l: Array in s.hud_text(): txt(Vector2(c.x, y), L.p(l[0]), 28, l[1], 1); y += 36
	if big[1] > 0: txt(Vector2(c.x, c.y + 120), big[0], 32, Color(UI.GOLD, minf(1, big[1] * 3)), 1)
	var no := s.hud_note(pic.who if pic.alive else me)
	if no: txt(Vector2(c.x, c.y + 76), L.p(no[0]), 27, UI.CREAM, 1); if no[1] > 0: box(Rect2(c.x - 150, c.y + 90, 300, 18), UI.DARK, 9); box(Rect2(c.x - 147, c.y + 93, maxf(12, 294 * no[1]), 12), UI.GOLD, 6)
	y = 100
	for f: Array in feed:
		var al := minf(1, f[4]); var nb: String = Game.me.nm(f[0]) if f[0] != f[1] else ""; var gn: String = L.p(SGuns.g(f[2]).name) if f[2] >= 0 else "✹"; var ft := fnt(900); var w1 := ft.get_string_size(nb, 0, -1, 22).x; var w2 := ft.get_string_size(gn, 0, -1, 17).x; var w3 := ft.get_string_size(Game.me.nm(f[1]), 0, -1, 22).x; var x := z.x - 40 - w1 - w2 - w3 - 52
		box(Rect2(x, y, w1 + w2 + w3 + 52, 34), Color(UI.DARK, .78 * al), 9); txt(Vector2(x + 12, y + 25), nb, 22, Color(col(f[0]).lightened(.15), al), 0, 900, 0); txt(Vector2(x + 24 + w1, y + 23), gn, 17, Color(UI.GOLD if f[3] else UI.CREAM, al * .85), 0, 900, 0); txt(Vector2(x + 38 + w1 + w2, y + 25), Game.me.nm(f[1]), 22, Color(col(f[1]).lightened(.15), al), 0, 900, 0); y += 40
	_small(me)
	if s._tab or Game.testing and "tab" in OS.get_cmdline_user_args(): _table(z)
	if not Game.testing and s.want_mouse() and not s.caught(): var q := s.click_at(c, z); box(Rect2(q.x - 230, q.y - 46, 460, 92), UI.ORANGE, 20); txt(q + Vector2(0, 2), L.t("Click to aim", "Zum Zielen klicken"), 38, UI.CREAM, 1, 1000); txt(q + Vector2(0, 32), L.t("Esc: menu", "Esc: Menü"), 19, UI.CREAM, 1)
	if pic.white > 0: draw_rect(Rect2(Vector2.ZERO, z), Color(1, .97, .9, minf(.95, pic.white * .8)))

func _cross(c: Vector2, ct: SCtl, g: Dictionary) -> void:
	var melee: bool = g.get("shot", "") in ["melee", "roll"]; var gap := 7.0
	if ct and not melee: gap = clampf(tan(ct.spread(g) + g.get("ps", 0.0)) / tan(deg_to_rad(pic.cam.fov / 2)) * size.y / 2, 5, 150)
	if melee: draw_arc(c, 13, 0, TAU, 24, UI.DARK, 6); draw_arc(c, 13, 0, TAU, 24, UI.CREAM, 3); return
	for q: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: draw_line(c + q * gap, c + q * (gap + 12), UI.DARK, 6); draw_line(c + q * (gap + 1), c + q * (gap + 11), UI.CREAM, 3)
	draw_circle(c, 3.4, UI.DARK); draw_circle(c, 2.0, UI.CREAM)

func _scope(z: Vector2, c: Vector2) -> void:
	var r := z.y * .46
	draw_arc(c, r + 1000, 0, TAU, 96, Color("#1a120f"), 2000); draw_arc(c, r, 0, TAU, 96, Color("#ff7fb6"), 14); draw_line(c - Vector2(r, 0), c - Vector2(14, 0), UI.DARK, 3); draw_line(c + Vector2(14, 0), c + Vector2(r, 0), UI.DARK, 3); draw_line(c + Vector2(0, 14), c + Vector2(0, r), UI.DARK, 3); draw_circle(c, 3, Color("#ff3a2a"))

func _small(me: int) -> void:
	if not small: _map()
	var k := minf(250.0 / s.m.w, 210.0 / s.m.h); var sz := Vector2(s.m.w, s.m.h) * k; var o := Vector2(36, 100); box(Rect2(o - Vector2(6, 6), sz + Vector2(12, 12)), Color(UI.DARK, .7), 12); draw_texture_rect(small, Rect2(o, sz), false, Color(1, 1, 1, .92))
	var at := func(p: Vector3) -> Vector2: return o + Vector2(p.x - s.m.ox, p.z - s.m.oz) * k
	_over(o, sz, k)
	var pn := s.m.place(pic.cam.position) if s.m.zones else []; if pn: txt(Vector2(o.x + sz.x / 2, o.y + sz.y + 36), L.p(pn), 24, UI.CREAM, 1)
	for w: Array in s.hud_marks(): var p: Vector2 = at.call(w[0]); draw_circle(p, 9, UI.DARK); draw_circle(p, 7, w[2]); txt(p + Vector2(0, 5), w[1], 13, UI.DARK, 1, 1000, 0)
	for i: int in s.ids:
		var a: Array = pic.shown(i); if a.is_empty() or not a[2] & Shooter.ON: continue
		if s.foe(me, i) and i != me and s.time - pic.seen_at.get(i, -9.0) > 1.6: continue
		var p: Vector2 = at.call(a[0]); var d := Vector2(sin(a[1].x), cos(a[1].x)); var q := Vector2(-d.y, d.x); var r := 9.0 if i == me else 7.0
		draw_colored_polygon(PackedVector2Array([p + d * r * 1.7, p + q * r - d * r * .6, p - q * r - d * r * .6]), UI.DARK); draw_colored_polygon(PackedVector2Array([p + d * r * 1.15, p + q * r * .62 - d * r * .35, p - q * r * .62 - d * r * .35]), Color.WHITE if i == me else col(i))
func _over(o: Vector2, sz: Vector2, _k: float) -> void:
	if s.has_method("paper") and s.call("paper"): draw_texture_rect(s.call("paper"), Rect2(o, sz), false, Color(1, 1, 1, .8))

func _table(z: Vector2) -> void:
	var o := s.ids.duplicate(); var sc := func(i: int) -> int: return s.S.sc[s.ids.find(i)]
	o.sort_custom(func(a: int, b: int) -> bool: return [s.team.get(a, 0), -sc.call(a)] < [s.team.get(b, 0), -sc.call(b)])
	var h := 70.0 + o.size() * 50; var r := Rect2(z.x / 2 - 380, z.y / 2 - h / 2, 760, h); box(r, Color(UI.DARK, .88), 20); var y := r.position.y + 44
	txt(Vector2(r.position.x + 500, y), L.t("hits", "Treffer"), 22, Color(UI.CREAM, .7), 1, 800, 0); txt(Vector2(r.position.x + 640, y), L.t("falls", "Zerfallen"), 22, Color(UI.CREAM, .7), 1, 800, 0); y += 16
	for i: int in o: var v: int = sc.call(i); box(Rect2(r.position.x + 20, y, 720, 44), Color(col(i), .85), 10); txt(Vector2(r.position.x + 40, y + 32), Game.me.nm(i), 27, UI.CREAM, 0); txt(Vector2(r.position.x + 500, y + 32), str(v / 1000), 27, UI.CREAM, 1); txt(Vector2(r.position.x + 640, y + 32), str(v % 1000), 27, UI.CREAM, 1); y += 50
