extends Talk
const N := 8
const SECS := 14.0
const DRUM := 1.5
var qs := []
var cur := -1
var ans := {}
var right := 0
func setup() -> void: qs = deck("trivia", N); start_talk()
func ask_next() -> void:
	cur += 1; ans.clear(); var q: Dictionary = qs[cur]; var o := shuffled(range(4)); right = o.find(0)
	K.merge({"q": q.q, "o": o.map(func(k: int) -> Array: return q.o[k]), "ok": -1, "c": cur + 1, "a": {}}, true); quip("last" if cur == N - 1 else "ask")
	for i in ids: ask(i, {"t": "choice", "q": q.q, "o": K.o, "quiet": true})
	begin("ask", SECS)
func on_answer(id: int, v: Variant) -> void: ans[id] = [v, left() / SECS]
func next(s: String) -> void:
	if s == "ask":
		var a := {}; var good := []; var double: int = 2 if cur == N - 1 else 1
		for i in ans:
			a[i] = ans[i][0]
			if a[i] == right: good.append(i); score(i, (50 + int(50 * ans[i][1])) * double)
		K.ok = right; K.a = a; cheer(good, ids.filter(func(i: int) -> bool: return not i in good))
		if good.size() == 1: quip_late("one", good[0])
		else: quip_late("none" if good.is_empty() else "all" if good.size() == ids.size() else "lead" if rng.randf() < .35 else "some", leader())
		begin("show", 5.6, false, DRUM)
	elif cur + 1 < qs.size(): ask_next()
	else: over = true
func bot_answer(_id: int, _f: Dictionary) -> Variant: return right if rng.randf() < .5 else rng.randi() % 4
func page() -> void:
	var v := sheet(1500); small_(v, L.t("Question %d of %d", "Frage %d von %d") % [K.c, N] + (L.t("  ·  double points!", "  ·  doppelte Punkte!") if K.c == N else ""), 27, UI.ORANGE if K.c == N else UI.BROWN); title(v, L.p(K.q)); v.add_child(UI.gap(4)); var c := four(v, K.o, 600)
	if K.ok < 0:
		if get_meta("q", 0) != K.c: set_meta("q", K.c); for i in 4: pop_in(c[i].get_parent(), .25 + i * .12, "pop", 1 + i * .12)
		return
	drum(DRUM); var wrong := range(4).filter(func(i: int) -> bool: return i != K.ok)
	for k in 3: late(DRUM * (.3 + .3 * k), func() -> void: paint_card(c[wrong[k]], MUTE); Sfx.play("tick", 1.2 - k * .15))
	late(DRUM, func() -> void: paint_card(c[K.ok], GOOD); UI.bounce(c[K.ok].get_parent(), 1.18, .35); Sfx.play("right" if K.a.values().has(K.ok) else "wrong"))
	for i in 4:
		var w := ids.filter(func(p: int) -> bool: return K.a.get(p, -1) == i)
		if w: who(c[i], w, 21, DRUM + (.35 if i == K.ok else 1.0))
