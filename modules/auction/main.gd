extends Talk
const Junk = preload("res://kits/junk.gd")
const N := 14
const FALL := 7.0
const SET := 40
const START := 200
const SETS := [["Kitchen", "Küche"], ["Toys", "Spielzeug"], ["Workshop", "Werkstatt"]]
const Y := 2.35
var qs := []
var r := -1
var val := 0
var hi := 0
var have := {}
var buyer := 0
var price := 0
var item: Node3D
var stamp := -1
var num: Label
var tagp: Control
var last := 0
func setup() -> void:
	qs = deck("auction", N)
	for i in ids: have[i] = [0, 0, 0]
	start_talk(3.8)
	for i in ids: pts[i] = START
	K.pts = pts.duplicate()
func item_() -> void:
	r += 1; var q: Dictionary = qs[r]; var lo: int = [10, 20, 0, 40, 0, 30, 60, 0, 50, 20, 0, 80, 40, 0][r]; hi = [80, 100, 140, 120, 200, 150, 160, 250, 200, 140, 220, 180, 260, 300][r]; val = rng.randi_range(lo, hi); buyer = 0
	K.merge({"it": q, "lo": lo, "hi": hi, "c": r + 1, "b": 0, "v": -1, "h": have.duplicate(true)}, true)
	say([["What a beauty! Do not touch.", "Was für ein Prachtstück! Nicht anfassen."], ["My cousin has two of these.", "Mein Cousin hat zwei davon."], ["A bargain! Or rubbish. Or both.", "Ein Schnäppchen! Oder Müll. Oder beides."], ["Who wants it? Nobody? Everybody?", "Wer will es? Keiner? Alle?"]][rng.randi() % 4] if r < N - 1 else ["The last piece. It could be anything!", "Das letzte Stück. Es könnte alles sein!"])
	begin("sale", 2.0 + FALL, false)
func now() -> int: return int(ceilf(hi * clampf(left() / FALL, 0, 1)))
func lit() -> Array: return []
func tick(dt: float) -> void:
	if step_ == "sale":
		price = now(); S["v"] = price
		if left() < FALL:
			var o := ids.filter(func(i: int) -> bool: return pad(i).hit[0] and pts[i] >= price)
			if o: buyer = o[rng.randi() % o.size()]; fx("sold", [buyer, price]); limit = time
			for i in ids: if pad(i).hit[0] and pts[i] < price: fx("poor", [i])
	super(dt)
func next(s: String) -> void:
	match s:
		"sale":
			K.b = buyer; K["pr"] = price; K.v = val; K["bo"] = 0; var q: Dictionary = qs[r]
			if buyer:
				var b: int = SET * mini(3, have[buyer][q.s]); have[buyer][q.s] += 1; K.bo = b; var gain := val + b - price; score(buyer, gain); K["gain"] = gain; tell(q.hi if val > (K.lo + hi) / 2 else q.lo); cheer([buyer] if gain >= 0 else [], [buyer] if gain < 0 else []); say(["Sold to %s!" % Game.me.nm(buyer), "Verkauft an %s!" % Game.me.nm(buyer)])
			else: say(["Nobody? I will take it home then.", "Keiner? Dann nehm ich es mit nach Hause."])
			begin("show", 5.0 if buyer else 3.2, false, 1.8 if buyer else .3)
		_:
			if r + 1 < N: item_()
			else: over = true
func bot(id: int, p: Pad, _dt: float) -> void:
	p.move = Vector2.ZERO
	if step_ != "sale" or left() > FALL: return
	var mean: float = (K.lo + hi) / 2.0 + SET * mini(3, have[id][qs[r].s])
	if now() < mean * (.5 + .55 * fposmod(sin(id * 12.9 + r * 78.2) * 43.7, 1.0)) and rng.randf() < .25: p.tap(0)
func build() -> void:
	super(); shelf(Y, 11.4, Color("#7a4a86")); Make.add(self, Make.tube(1.25, 1.35, .4, 40), Make.mat(UI.GOLD, .3), Vector3(-.9, Y + .2, -1.6)); Make.add(self, Make.tube(1.1, 1.1, .06, 40), Make.mat(Color("#7a1f3a"), .8), Vector3(-.9, Y + .42, -1.6))
	item = Node3D.new(); add_child(item); item.position = Vector3(-.9, Y + .46, -1.6)
func view(dt: float) -> void:
	super(dt)
	if not K.has("it"): return
	if stamp != K.c:
		stamp = K.c
		for n in item.get_children(): n.queue_free()
		var j := Junk.new(); j.thing(K.it.k, Vector3.ZERO, 0, .95, K.c * 3); j.bake(item); item.scale = Vector3.ONE * .01; var tw := create_tween(); tw.tween_property(item, "scale", Vector3.ONE, .5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); Sfx.play("whoosh")
	item.rotation.y += dt * (.9 if K.ph == "sale" else 2.2); item.rotation.x = .12
	if K.ph == "sale" and is_instance_valid(num):
		var v: int = S.get("v", K.hi); num.text = str(v); num.add_theme_color_override("font_color", UI.DARK if v > K.hi * .5 else Color("#c43a2c"))
		if v != last and v / 10 != last / 10: Sfx.play("tick", .8 + .9 * v / K.hi, -4); UI.bounce(tagp, 1.06, .12)
		last = v
func on_fx(n: String, a: Array) -> void:
	if n == "sold": figs[a[0]].act("jump"); Sfx.play("gong", 1.3)
	elif n == "poor": Sfx.play("wrong", 1.2, -6); float_up(desks[a[0]].at, L.t("Too expensive!", "Zu teuer!"), Color("#ff8a7a"), 32)
	else: super(n, a)
func page() -> void:
	var v := sheet(1300, 84, 800); small_(v, L.t("Item %d of %d  ·  Collection: %s (+%d for each one you already own)", "Stück %d von %d  ·  Sammlung: %s (+%d für jedes, das du schon hast)") % [K.c, N, L.p(SETS[K.it.s]), SET], 25); title(v, L.p(K.it.n), 48)
	var o := Control.new(); box.add_child(o); o.position = cam.unproject_position(Vector3(3.6, Y + 1.5, -1.6)) - Vector2(230, 130); o.size = Vector2(460, 260); tagp = UI.panel(UI.CREAM, 24, 18, 10); o.add_child(tagp); tagp.size = o.size; tagp.pivot_offset = o.size / 2; var c := UI.col(0); c.alignment = BoxContainer.ALIGNMENT_CENTER; tagp.add_child(c)
	var worth := L.t("worth %d to %d", "wert: %d bis %d") % [K.lo, K.hi]
	if K.ph == "sale":
		num = UI.text(str(K.hi), 130, UI.DARK, 1000, true); c.add_child(num); c.add_child(UI.text(worth, 32, UI.BROWN, 800, true))
		for i in ids: if K.h[i][K.it.s] > 0: var h := at_(desks[i].at + Vector3(0, .75, 0), 150); var l := UI.outline(UI.text(L.t("Set +%d", "Set +%d") % (SET * mini(3, K.h[i][K.it.s])), 26, UI.GOLD, 900, true), 12); h.add_child(l)
		return
	if not K.b: c.add_child(UI.text(L.t("Nobody!", "Keiner!"), 70, UI.BROWN, 1000, true)); c.add_child(UI.text(L.t("Worth %d", "Wert %d") % K.v, 40, UI.BROWN, 800, true)); return
	c.add_child(UI.text(L.t("%s pays %d", "%s zahlt %d") % [Game.me.nm(K.b), K.pr], 38, UI.BROWN, 900, true)); var l := UI.text("? ? ?", 96, UI.DARK, 1000, true); c.add_child(l); var g := UI.text(" ", 36, GOOD, 900, true); c.add_child(g); drum(1.6)
	var tw := box.create_tween(); tw.tween_interval(.5); tw.tween_method(func(x: float) -> void: l.text = str(int(x)), 0.0, float(K.v), 1.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	late(1.8, func() -> void:
		g.text = (L.t("Set +%d   ", "Set +%d   ") % K.bo if K.bo else "") + (L.t("Profit %d", "Gewinn %d") if K.gain >= 0 else L.t("Loss %d", "Verlust %d")) % absi(K.gain); g.add_theme_color_override("font_color", Color("#2f8a45") if K.gain >= 0 else Color("#c43a2c")); UI.bounce(tagp, 1.2, .4); Sfx.play("right" if K.gain >= 0 else "wrong"))
	if K.gain < 0: late(1.8, func() -> void: float_up(desks[K.b].at, "−%d" % -K.gain, Color("#ff8a7a")))
