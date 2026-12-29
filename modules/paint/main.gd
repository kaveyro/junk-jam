extends Arena
const C := .75
var gw := 38
var gh := 22
var c := PackedByteArray()
var bu: Array = []          # flying buckets [pos, vel, seat, n]
var n := 0
var tex: ImageTexture
var im: Image
var bn := {}
var cnt := {}
var big := false                   # last 20 seconds: giant buckets
func setup() -> void: c.resize(gw * gh); area = Rect2(-gw * C / 2, -gh * C / 2, gw * C, gh * C); circle_spawn(6.5); K = {"c": c}; S = {"b": bu}; pack()
func dab(p: Vector3, r: float, i: int) -> void:
	var k := ids.find(i) + 1
	for y in range(floori((p.z - r) / C + gh / 2.0), ceili((p.z + r) / C + gh / 2.0) + 1): for x in range(floori((p.x - r) / C + gw / 2.0), ceili((p.x + r) / C + gw / 2.0) + 1):
		if x >= 0 and y >= 0 and x < gw and y < gh and Vector2((x + .5 - gw / 2.0) * C - p.x, (y + .5 - gh / 2.0) * C - p.z).length() < r: c[y * gw + x] = k
func at(p: Vector3) -> int: var x := clampi(floori(p.x / C + gw / 2.0), 0, gw - 1); var y := clampi(floori(p.z / C + gh / 2.0), 0, gh - 1); return c[y * gw + x]
func tick(dt: float) -> void:
	if not big and time > limit - 20: big = true; fx("say", [["Giant buckets!", "Rieseneimer!"], UI.ORANGE]); snd("gong")
	for k in ids.size():
		var i: int = ids[k]; var p := pad(i); var o: Dictionary = pl[i]; var u := at(o.p); o["cb"] = maxf(0, o.get("cb", 0.0) - dt)
		walk(i, p, dt, 7.6 if u == k + 1 else 6.4 if u == 0 else 4.7)
		if not o.air: dab(o.p, .8 * kn("size"), i)
		if p.hit[0] and o.cb <= 0 and o.stun <= 0: o.cb = .8 if big else 1.5; n += 1; bu.append([o.p + Vector3.UP * 1.5, Vector3(sin(o.f), 0, cos(o.f)) * 10 + Vector3.UP * 7, i, n]); fx("act", [i, "throw"]); snd("whoosh")
		if p.hit[1]: dash(i, 14, 1.3)
	for b in bu.duplicate():
		b[1].y -= 22 * kn("grav") * dt; b[0] += b[1] * dt
		if b[0].y <= .1:
			bu.erase(b); dab(b[0], 3.6 if big else 2.6, b[2]); fx("wave", [b[0], 3.8 if big else 2.7, Game.me.color(b[2])]); fx("burst", [b[0], Game.me.color(b[2]), 26]); snd("splash")
			for i in ids: if i != b[2] and pl[i].p.distance_to(b[0]) < (3.2 if big else 2.2): push(i, (pl[i].p - b[0]).normalized() * 6 + Vector3.UP * 5, .7)
	bump(); S.b = bu; pack()
	if int(time * 60) % 10 == 0: K.c = c; touch()
func count(i: int) -> int: return K.c.count(ids.find(i) + 1)
func rank() -> Array: K.c = c; return rank_by(count)
func chip(id: int) -> String: return "%d%%" % roundi(cnt.get(id, 0) * 100.0 / (gw * gh))
func on_key(_n: String) -> void:
	for i in ids: cnt[i] = count(i)
	if im == null: return
	for k in K.c.size(): var v: int = K.c[k]; im.set_pixel(k % gw, k / gw, Color("#efe4cc") if v == 0 else Game.me.color(ids[v - 1]))
	tex.update(im)
func bot(id: int, p: Pad, _dt: float) -> void:
	if time > mem(id, "t", 0.0):
		var best := -99.0; var to := Vector3.ZERO; var k := ids.find(id) + 1
		for j in 8: var q := Vector3(rng.randf_range(area.position.x, area.end.x), 0, rng.randf_range(area.position.y, area.end.y)); var s := (0.0 if at(q) == k else 6.0) - q.distance_to(pl[id].p) * .5; if s > best: best = s; to = q
		remember(id, "to", to); remember(id, "t", time + rng.randf_range(.5, 1.4))
	go(id, p, mem(id, "to", Vector3.ZERO), .5); if rng.randf() < .02: p.tap(0)
	if rng.randf() < .006: p.tap(1)
func build() -> void:
	area = Rect2(-gw * C / 2, -gh * C / 2, gw * C, gh * C); Make.world(self, Color("#a58be0"), Color("#fbe7d3"), knob.has("dark")); camera(Vector3(0, 24, 16.5), Vector3(0, 0, 0), 40); board(Vector3(gw * C, 1, gh * C), Color("#efe4cc"), Color("#4a3128"), -.03); decor(Junk.TOOLS, Color("#7d6a8c"), area, -1.3, 2)
	im = Image.create(gw, gh, false, Image.FORMAT_RGB8); im.fill(Color("#efe4cc")); tex = ImageTexture.create_from_image(im)
	var pm := PlaneMesh.new(); pm.size = Vector2(gw * C, gh * C); var sm := ShaderMaterial.new(); sm.shader = Shader.new()
	sm.shader.code = "shader_type spatial; uniform sampler2D t : source_color, filter_nearest; uniform vec2 n; float h(vec2 p){return fract(sin(dot(p,vec2(12.9,78.2)))*43758.5);} void fragment(){ vec2 w=UV*n; vec2 q=w+vec2(sin(w.y*5.1+w.x*1.7),cos(w.x*4.7+w.y*2.3))*.22+vec2(sin(w.y*13.),cos(w.x*11.))*.08; vec3 c=texture(t,q/n).rgb; vec3 base=vec3(.863,.768,.604); float wet=step(.04,distance(c,texture(t,vec2(-1.)).rgb*0.+base)); ALBEDO=c; ROUGHNESS=mix(.75,.16,wet*step(.02,abs(c.r-c.b))); vec2 e=vec2(.35,0.); float d=distance(c,texture(t,(q+e.xy)/n).rgb)-distance(c,texture(t,(q-e.xy)/n).rgb); float f=distance(c,texture(t,(q+e.yx)/n).rgb)-distance(c,texture(t,(q-e.yx)/n).rgb); NORMAL=normalize(NORMAL+vec3(d,0.,f)*.5); }"
	sm.set_shader_parameter("t", tex); sm.set_shader_parameter("n", Vector2(gw, gh)); Make.add(self, pm, sm, Vector3(0, .012, 0)); make_figs()
	for i in ids: Make.add(figs[i], Make.tube(.2, .16, .3), Make.mat(Color("#c9c5bd"), .3, 0, .6), Vector3(.62, .55, .1))
func view(dt: float) -> void:
	show_figs(dt); var on := {}
	for b in S.b: on[b[3]] = 1; if not bn.has(b[3]): bn[b[3]] = Make.add(self, Make.tube(.32, .24, .45), Make.mat(Game.me.color(b[2])), b[0]); bn[b[3]].rotation.x = randf()
	for b in S.b: bn[b[3]].position = b[0]; bn[b[3]].rotation.x += dt * 12
	for x in bn.keys(): if not on.has(x): bn[x].queue_free(); bn.erase(x)
