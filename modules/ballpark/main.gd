extends Talk
const N := 6
var qs := []
var cur := -1
var a := {}
func setup() -> void: qs = deck("numbers", N); start_talk()
func ask_it(i: int, again := false) -> void: ask(i, {"t": "text", "q": [("Digits only, please.\n" if again else "") + qs[cur].q[0], ("Bitte nur Ziffern.\n" if again else "") + qs[cur].q[1]], "max": 9, "num": true})
func nq() -> void:
	cur += 1; a.clear(); K["q"] = qs[cur].q; K["c"] = cur + 1; K["r"] = []; quip("last" if cur == N - 1 else "ask")
	for i in ids: ask_it(i)
	begin("ask", 28)
func on_answer(id: int, v: Variant) -> void:
	var d := ""
	for c: String in str(v): if c >= "0" and c <= "9": d += c
	if d == "": ask_it(id, true)
	else: a[id] = int(d)
func next(s: String) -> void:
	if s == "ask":
		var n := int(qs[cur].n); var o := a.keys(); o.sort_custom(func(x: int, y: int) -> bool: return absi(a[x] - n) < absi(a[y] - n)); var last := -1; var place := 0
		for k in o.size():
			var i: int = o[k]; var off := absi(a[i] - n)
			if off != last: place = k; last = off
			score(i, 150 if off == 0 else [100, 60, 40, 20, 10, 5, 0, 0][place])
		K["r"] = o.map(func(i: int) -> Array: return [i, a[i]]); K["n_"] = n
		if o: cheer(o.filter(func(i: int) -> bool: return absi(a[i] - n) == absi(a[o[0]] - n)), [o[-1]] if o.size() > 1 else [])
		if o and a[o[0]] == n: quip_late("exact", o[0])
		elif o: quip_late("far" if absi(a[o[-1]] - n) > n else "lead", leader())
		else: quip_late("timeup")
		var t := 1.0 + o.size() * .35 + 1.2; begin("show", t + 4.5, false, t)
	elif cur + 1 < N: nq()
	else: over = true
func bot_answer(_id: int, _f: Dictionary) -> Variant:
	var n: int = int(qs[cur].n); return str(maxi(1, roundi(n + rng.randfn(0, 25) if n > 1000 and n < 2100 else n * (1 + rng.randfn(0, .3)))))
static func fmt(n: int, year := false) -> String:
	var s := str(n); var o := ""
	if year or s.length() < 5: return s
	for i in s.length(): o += s[i]; if (s.length() - 1 - i) % 3 == 0 and i < s.length() - 1: o += "." if L.de else ","
	return o
func page() -> void:
	var v := sheet(1440); small_(v, L.t("Question %d of %d", "Frage %d von %d") % [K.c, N]); title(v, L.p(K.q))
	if K.ph != "show": title(v, L.t("The closest guess gets the most.", "Wer am nächsten dran ist, bekommt am meisten."), 32, UI.ORANGE); return
	var big := UI.text("???", 124, UI.ORANGE, 1000, true); v.add_child(big); var g := grid(v, 4); var n: int = int(K.n_)
	late(K.rv - 1.0, func() -> void: big.create_tween().tween_method(func(x: float) -> void: big.text = fmt(int(x)), n * .3, float(n), .95).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC); drum(1.0))
	late(K.rv, func() -> void: big.text = fmt(n); Sfx.play("ding"); UI.bounce(big, 1.3, .35))
	var by: Array = K.r.duplicate(); by.sort_custom(func(x: Array, y: Array) -> bool: return x[1] < y[1])          # first everybody by size, then the best one lights up
	for k in by.size():
		var r: Array = by[k]; var c := Game.me.color(r[0]); var x := card(g, Game.me.nm(r[0]), c, 26, 325); var l := UI.text(fmt(r[1]), 40, ink(c), 1000, true); x.add_child(l); pop_in(x.get_parent(), .5 + k * .35, "pop", .8 + k * .1)
		if absi(r[1] - n) != absi(K.r[0][1] - n): late(K.rv + .1, func() -> void: x.get_parent().modulate = Color(1, 1, 1, .5))
		else: late(K.rv + .1, func() -> void: UI.bounce(x.get_parent(), 1.3, .4))
