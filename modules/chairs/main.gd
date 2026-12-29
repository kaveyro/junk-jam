extends Arena
# Musical chairs on a giant record. Phases (K.ph): ready -> spin (record turns, chairs roll away) -> grab (needle jumps: sit down!) -> out.
const R := 9.6
var life := {}
var chairs: Array = []         # {n, p, v, f, by}
var stop_at := 0.0             # nobody but the host knows
var fake_at := 0.0             # the record nearly stops, just to tease
var om := 0.0                  # how fast the record turns
var gone: Array = []           # groups in the order they went out
var beat := 0.0
var beats := 0
var num := 0
var took := {}                 # tie-break: how quickly somebody sat
var log_: Array = []
var pt := 0.0
# picture
var disc: Node3D
var arm: Node3D
var sign_: Array = []
var rim: StandardMaterial3D
var cn := {}
var word: Label3D
var ang := 0.0
var notes: Array = []
var hearts := {}

func setup() -> void:
	phased = true; fence = false; circle_spawn(5.5); K = {"r": 0, "ph": "ready"}
	for i in ids: life[i] = 3 if ids.size() == 2 else 2 if ids.size() <= 4 else 1; took[i] = 0.0; pl[i]["sit"] = -1
	new_round()
func in_() -> Array: return ids.filter(func(i: int) -> bool: return life[i] > 0)
func phase(s: String, secs: float) -> void: K.ph = s; pt = 0; limit = time + secs; put(); if is_inside_tree(): touch()
func new_round() -> void:
	K.r += 1; chairs.clear(); var a := in_(); var n := a.size() - (2 if a.size() >= 6 else 1); var a0 := rng.randf() * TAU
	for k in n: num += 1; chairs.append({"n": num, "p": Vector2.from_angle(a0 + TAU * k / n) * (3.4 if n > 1 else 1.0), "v": Vector2.ZERO, "f": rng.randf() * TAU, "by": 0})
	for i in a: if pl[i].sit >= 0: pl[i].sit = -1; pl[i].p = keep(pl[i].p * 1.3); pl[i].p.y = 0
	phase("ready", 1.8)
static func keep(p: Vector3) -> Vector3: var q := Vector2(p.x, p.z).limit_length(R - .6); return Vector3(q.x, p.y, q.y)

func tick(dt: float) -> void:
	pt += dt; var a := in_(); var want := 0.0
	match K.ph:
		"ready": if time >= limit: phase("spin", 11.0); stop_at = time + rng.randf_range(3.6, 9.0) - minf(1.5, K.r * .25); fake_at = time + rng.randf_range(1.5, 3.0) if K.r > 1 and rng.randf() < .55 else -9.0
		"spin":
			want = (.75 + .07 * K.r) * sqrt(kn("speed")) * (1.0 if K.r % 2 else -1.0); if time > fake_at and time < fake_at + .8 and stop_at > fake_at + 1.6: want *= .06
			beat -= dt * absf(om) * 1.35
			if beat <= 0: beat = .3; beats += 1; snd("wood", [1.0, 1.25, 1.5, 1.25, 1.68, 1.5, 1.25, 1.12][beats % 8])
			if time >= stop_at: phase("grab", 7.0); snd("glitch", .8); snd("bell", 1.2); fx("scratch", []); fx("shake", [.3])
		"grab": if chairs.all(func(c: Dictionary) -> bool: return c.by > 0) or time >= limit: losers(a)
		"out":
			if time >= limit:
				if in_().size() <= 1 or time > 150: over = true
				else: new_round()
	om = move_toward(om, want, dt * (6.0 if K.ph == "grab" else 1.6))
	for i in a:
		var o: Dictionary = pl[i]
		if o.sit >= 0: ride(o); continue
		var p := pad(i); var v0: Vector3 = o.v; if K.ph == "out": o.v = Vector3.ZERO; continue
		walk(i, p, dt, 6.8, 48); if p.hit[0]: dash(i, 13, 1.0)
		if p.hit[1]: shove(i, 2.0, 13, .8, .45)
		o.p = o.p.rotated(Vector3.UP, -om * dt); o.f -= om * dt; var q := Vector2(o.p.x, o.p.z)
		if q.length() > R - .6: o.p = keep(o.p); var u := q.normalized(); var s := Vector2(o.v.x, o.v.z).dot(u); if s > 0: o.v -= Vector3(u.x, 0, u.y) * s * 1.3
	bump_free(a); roll(dt, a); put()
func bump_free(a: Array) -> void:                                 # seated ones do not get pushed around
	for x in a.size(): for y in range(x + 1, a.size()):
		var u: Dictionary = pl[a[x]]; var w: Dictionary = pl[a[y]]; if u.sit >= 0 or w.sit >= 0: continue
		var d: Vector3 = w.p - u.p; d.y = 0; var l := d.length(); if l < rad() * 2 and l > .001: d *= (rad() * 2 - l) / l / 2; u.p -= d; w.p += d

func roll(dt: float, a: Array) -> void:
	for c: Dictionary in chairs:
		var br := (.7 if K.ph != "grab" else 5.0) * lerpf(1, kn("fric"), .6); c.v *= exp(-br * dt); c.p += c.v * dt; c.p = (c.p as Vector2).rotated(om * dt); c.v = (c.v as Vector2).rotated(om * dt); c.f += dt * (c.v.length() * .5 - om)
		if c.p.length() > R - .8: var u: Vector2 = c.p.normalized(); c.p = u * (R - .8); var s: float = c.v.dot(u); if s > 0: c.v -= u * s * 1.8
		for e: Dictionary in chairs:
			if e.n <= c.n: continue
			var d: Vector2 = e.p - c.p; var l := d.length(); if l > 1.7 or l < .001: continue
			d /= l; c.p -= d * (1.7 - l) / 2; e.p += d * (1.7 - l) / 2; var s: float = (c.v - e.v).dot(d); if s > 0: c.v -= d * s; e.v += d * s
		if c.by: continue
		for i in a:
			var o: Dictionary = pl[i]; if o.sit >= 0 or K.ph == "out": continue
			var d: Vector2 = c.p - Vector2(o.p.x, o.p.z); var l := d.length()
			if K.ph == "grab":
				if l < 1.15 and o.stun <= 0 and o.p.y < .8 and pt > .12: c.by = i; o.sit = c.n; o.v = Vector3.ZERO; took[i] += pt; c.v += Vector2(sin(o.f), cos(o.f)) * 4; snd("pop", 1.2); snd("squeak", 1.3); fx("sat", [i, o.p]); break
			elif l < .75 + rad() and l > .01: d /= l; c.p += d * (.75 + rad() - l); c.v += d * maxf(0, Vector2(o.v.x, o.v.z).dot(d) - c.v.dot(d)) * .9 + d * dt * 20
func ride(o: Dictionary) -> void: for c: Dictionary in chairs: if c.n == o.sit: o.p = Vector3(c.p.x, .85, c.p.y); o.v = Vector3.ZERO; o.air = false

func losers(a: Array) -> void:
	var l := a.filter(func(i: int) -> bool: return pl[i].sit < 0); var out := []
	for i in l: life[i] -= 1; fx("lost", [i, pl[i].p, life[i]]); if life[i] <= 0: out.append(i)
	if out: gone.append(out)
	for i in out: pl[i].on = false
	log_.append([K.r, a.size(), l.size(), snappedf(pt, .1)]); snd("aww"); phase("out", 2.0)

func put() -> void: S = {"c": chairs.map(func(c: Dictionary) -> Array: return [c.n, c.p, c.f, c.by]), "o": om, "l": life}; pack()
func rank() -> Array:
	var g: Array = []; var a := in_(); if a.size() > 1: a.sort_custom(func(x: int, y: int) -> bool: return life[x] > life[y] or life[x] == life[y] and took[x] < took[y])
	for i in a: g.append([i])
	var b := gone.duplicate(); b.reverse(); return g + b
func chip(id: int) -> String: return ("♥".repeat(S.l[id]) if S.l[id] > 0 else "✕") if S.has("l") else ""

var mind := {}
func bot(id: int, p: Pad, dt: float) -> void:
	if not mind.has(id): mind[id] = {"w": 0.0, "to": Vector3.ZERO, "re": 9.0}
	var m: Dictionary = mind[id]; var o: Dictionary = pl[id]; p.move = Vector2.ZERO; m.w -= dt; if not o.on or o.sit >= 0: return
	if K.ph == "grab":
		m.re -= dt; if m.re > 0: go(id, p, m.to, 1.0); return
		var best := INF; var to: Vector3 = o.p
		for c: Dictionary in chairs:
			if c.by: continue
			var q := Vector3(c.p.x + c.v.x * .2, 0, c.p.y + c.v.y * .2); var l: float = q.distance_to(o.p)
			for e in in_(): if e != id and pl[e].sit < 0 and pl[e].p.distance_to(q) < l - 1.2: l += 2.5
			if l < best: best = l; to = q
		go(id, p, to, .1); if best < 4 and best > 1.6 and rng.randf() < .05: p.tap(0)
		var e: int = near(id, in_().filter(func(i: int) -> bool: return pl[i].sit < 0)); if e and pl[e].p.distance_to(o.p) < 1.7 and rng.randf() < .06: p.tap(1)
		return
	m.re = rng.randf_range(.16, .5)
	if m.w <= 0: m.w = rng.randf_range(.5, 1.4); m.to = Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)); if chairs and rng.randf() < .65: var c: Dictionary = chairs[rng.randi() % chairs.size()]; m.to = Vector3(c.p.x, 0, c.p.y) * 1.25
	go(id, p, m.to, 1.0); if rng.randf() < .006 and K.ph == "spin": p.tap(1)

# ---------------------------------------------------------------- picture
func build() -> void:
	var dark: bool = knob.has("dark"); Make.world(self, Color("#c05a3a"), Color("#f3c98a"), dark); camera(Vector3(0, 20.4, 15.6), Vector3(0, 0, -.35), 40); var j := Junk.new(); var W := Color("#9a5a34")
	j.box(Vector3(31, 2.2, 22.6), W, Vector3(1.5, -1.5, 0), Vector3.ZERO, .5); j.box(Vector3(30.2, .3, 21.8), Color("#b98a58"), Vector3(1.5, -.46, 0), Vector3.ZERO, .12); j.tube(R + .5, R + .7, .5, Color("#b4bcc4"), Vector3(0, -.3, 0), Vector3.ZERO, 64)
	for k in 4: j.tube(.75, .85, .7, Color("#3a2a24"), Vector3(-12.2, .05, 8.8 - k * 2.1)); j.box(Vector3(.14, .06, .6), Color("#f6ead0"), Vector3(-12.2, .42, 8.6 - k * 2.1), Vector3.ZERO, .02)
	for k in 7: j.box(Vector3(.3, .12, 5.0), Color("#5c3420"), Vector3(12.3 + k * .55, -.28, 6.6), Vector3.ZERO, .05)
	j.tube(1.5, 1.7, .9, Color("#b4bcc4"), Vector3(13, .1, -7.6)); j.bake(self); decor(["cassette", "books", "tape", "mug", "bulb", "spool", "ball"], Color("#6f4430"), Rect2(-14, -10, 31, 20), -2.6, 4)
	disc = Node3D.new(); add_child(disc); Make.add(disc, Make.tube(R + .12, R + .12, .3, 72), Make.mat(Color("#221d26"), .22), Vector3(0, -.15, 0)); for k in 9: Make.add(disc, Make.ring(R - .3 - k * .68, R - .2 - k * .68), Make.mat(Color("#3b3542"), .3), Vector3(0, .0, 0), Vector3(1, .25, 1))
	Make.add(disc, Make.tube(3.1, 3.1, .06, 48), Make.mat(Color("#e8553a"), .6), Vector3(0, .01, 0)); Make.add(disc, Make.ring(2.5, 2.7), Make.mat(UI.CREAM, .6), Vector3(0, .03, 0), Vector3(1, .2, 1)); Make.add(disc, Make.tube(.28, .28, .3), Make.mat(Color("#b4bcc4"), .2, 0, .4), Vector3(0, .1, 0))
	for k in 2: var l := Make.label(disc, ["JUNK JAM", "33 1/3"][k], Vector3(0, .06, -1.3 + k * 2.6), 90, UI.CREAM, false); l.rotation.x = -PI / 2; l.outline_size = 0
	for k in 3: var s := Make.add(disc, Make.round_box(Vector3(.12, .02, 5.4), .01), Brawl.soft(Color(1, 1, 1, .1)), Vector3(cos(k * 2.1), 0, sin(k * 2.1)) * 6.3 + Vector3.UP * .02); s.rotation.y = -k * 2.1 + PI / 2
	rim = StandardMaterial3D.new(); rim.emission_enabled = true; Make.add(self, Make.ring(R + .15, R + .5), rim, Vector3(0, .02, 0), Vector3(1, .8, 1))
	arm = Node3D.new(); arm.position = Vector3(13, 1.2, -7.6); add_child(arm); var st := Make.mat(Color("#d8dde2"), .2, 0, .4); Make.add(arm, Make.tube(.7, .8, 1.2), st, Vector3(0, -.3, 0)); Make.add(arm, Make.pill(.2, 10.5), st, Vector3(-4.6, .3, 0), Vector3.ONE, Vector3(0, 0, PI / 2)); Make.add(arm, Make.ball(.8), st, Vector3(1.4, .3, 0), Vector3(1.3, .9, .9)); Make.box(arm, Vector3(1.9, .5, 1.0), Color("#e8553a"), Vector3(-10.2, .15, 0), .14); Make.add(arm, Make.tube(.12, .02, .5, 8), st, Vector3(-10.8, -.3, 0))
	for k in 2: var b := StandardMaterial3D.new(); b.emission_enabled = true; sign_.append(b); Make.add(self, Make.ball(.85), b, Vector3(-12.2, 1.2, -5.6 - k * 2.4)); Make.add(self, Make.ring(.75, 1.05), Make.mat(Color("#3a2a24")), Vector3(-12.2, .7, -5.6 - k * 2.4))
	word = Make.label(self, "", Vector3(0, 3.4, -6), 190, UI.CREAM); word.pixel_size = .013
	for k in 6: var n := Node3D.new(); add_child(n); notes.append(n); var c := Make.mat([UI.GOLD, UI.ORANGE, Color("#6fd0c0")][k % 3], .4, .4); Make.add(n, Make.ball(.3), c, Vector3.ZERO, Vector3(1.2, .9, .7)); Make.add(n, Make.pill(.07, 1.2), c, Vector3(.28, .55, 0)); Make.add(n, Make.round_box(Vector3(.5, .18, .1), .04), c, Vector3(.48, 1.05, 0))
	make_figs()

func chair(k: int) -> Node3D:
	var n := Node3D.new(); var c: Color = [Color("#e8ac34"), Color("#1f8a83"), Color("#d9503a"), Color("#8c5bb0")][k % 4]; var g := Make.mat(Color("#8f98a2"), .25, 0, .4)
	for q in 5: var a := TAU * q / 5; Make.add(n, Make.pill(.09, .85), g, Vector3(sin(a) * .36, .22, cos(a) * .36), Vector3.ONE, Vector3(PI / 2, a, 0)); Make.add(n, Make.ball(.13), Make.mat(Color("#2b1d18")), Vector3(sin(a) * .74, .13, cos(a) * .74))
	Make.add(n, Make.tube(.12, .12, .5), g, Vector3(0, .45, 0)); Make.box(n, Vector3(1.35, .3, 1.3), c, Vector3(0, .75, 0), .14); Make.add(n, Make.pill(.08, .9), g, Vector3(0, 1.05, -.66)); Make.box(n, Vector3(1.25, 1.05, .28), c, Vector3(0, 1.65, -.68), .13); return n

func view(dt: float) -> void:
	if not S.has("c"): return
	show_figs(dt); var t := Time.get_ticks_msec() / 1000.0; ang -= S.o * dt; disc.rotation.y = ang; var ph: String = K.ph; var stop := ph == "grab"; var on := ph == "spin"
	sync(cn, S.c, func(c: Array) -> Node3D: var n := chair(c[0]); add_child(n); n.position = Vector3(c[1].x, 9 + c[0] % 3 * 1.5, c[1].y); return n)
	for c: Array in S.c: var n: Node3D = cn[c[0]]; n.position = n.position.lerp(Vector3(c[1].x, 0, c[1].y), 1 - exp(-(7.0 if ph == "ready" else 26.0) * dt)); n.rotation.y = lerp_angle(n.rotation.y, c[2], 1 - exp(-20 * dt)); n.scale = Vector3.ONE * ((1 + .09 * absf(sin(t * 9))) if stop and not c[3] else 1.0)
	for c: Array in S.c: if c[3] and figs.has(c[3]): var f: Fig = figs[c[3]]; f.position = cn[c[0]].position + Vector3.UP * .82; f.rotation.y = c[2]; f.mood = "sit" if ph == "grab" else "cheer"; f.air = false; f.vel = Vector3.ZERO
	arm.rotation = Vector3(0, lerp_angle(arm.rotation.y, (.27 + sin(t * 3) * .012) if on else .1 if stop else -.1, 1 - exp(-9 * dt)), lerpf(arm.rotation.z, .0 if on else -.2, 1 - exp(-(14.0 if stop else 5.0) * dt)))
	rim.albedo_color = Color("#ff3a20") if stop else Color("#58d06a") if on else Color("#e8ac34"); rim.emission = rim.albedo_color; rim.emission_energy_multiplier = (1.0 + sin(t * 22)) if stop else .35
	for k in 2: var c := [Color("#58e06a"), Color("#ff3a20")][k] as Color; var lit := on if k == 0 else stop; sign_[k].albedo_color = c if lit else c.darkened(.75); sign_[k].emission = c; sign_[k].emission_energy_multiplier = 1.4 if lit else 0.0
	word.visible = stop or ph == "ready"; word.text = L.t("SIT DOWN!", "HINSETZEN!") if stop else L.t("Round %d", "Runde %d") % K.r; word.modulate = Color("#ff6a4a") if stop else UI.CREAM; word.scale = Vector3.ONE * (1 + .1 * sin(t * 20) if stop else 1.0)
	for k in notes.size(): var n: Node3D = notes[k]; n.visible = on; var u := fposmod(t * .35 + k / 6.0, 1); var a := k * 2.4; n.position = Vector3(cos(a) * 10.6, .5 + u * 4.5, sin(a) * 7.6 - 1.5); n.rotation.z = sin(t * 4 + k) * .35; n.scale = Vector3.ONE * sin(u * PI) * 1.3
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	match n:
		"scratch": FX.ring(self, Vector3.ZERO, R + 2, Color("#ff5a3a"), .5)
		"sat": FX.burst(self, a[1] + Vector3.UP, Game.me.color(a[0]).lightened(.2), 10, 5)
		"lost": FX.word(self, a[1], ["Out!", "Raus!"] if a[2] <= 0 else ["No chair!", "Kein Stuhl!"], Game.me.color(a[0]).lightened(.3)); FX.burst(self, a[1] + Vector3.UP, Game.me.color(a[0]), 16, 7); figs[a[0]].act("trip")
