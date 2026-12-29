extends Talk
# The four things lie in the four directions of the stick. Pushing them one after the other is the answer.
const N := 7
const SECS := 20.0
const STEP := .8
var qs := []
var cur := -1
var place := []          # direction -> right position 0..3
var got := {}
var fin := {}
func setup() -> void: qs = deck("order", N); start_talk()
func ask_next() -> void:
	cur += 1; var q: Dictionary = qs[cur]; place = shuffled(range(4)); got.clear(); fin.clear()
	for i in ids: got[i] = []
	K.merge({"q": q.q, "o": place.map(func(k: int) -> Array: return q.o[k]), "u": q.u, "c": cur + 1, "r": [], "v": [], "g": {}}, true); quip("last" if cur == N - 1 else "ask"); begin("ask", SECS, false)
func lit() -> Array: return fin.keys() if step_ == "ask" else []
func tick(dt: float) -> void:
	if step_ == "ask":
		for i in ids:
			var d := flick(i)
			if pad(i).hit[0] and got[i].size() < 4: got[i] = []
			if d < 0 or d in got[i] or got[i].size() >= 4: continue
			got[i].append(d)
			if got[i].size() == 3: got[i].append(range(4).filter(func(k: int) -> bool: return not k in got[i])[0])      # the last one is clear
			if got[i].size() == 4: fin[i] = left() / SECS
		if fin.size() == ids.size() and left() > .6: limit = time + .6
	S["pr"] = {}; for i in got: S.pr[i] = got[i].size() if step_ == "ask" else 0
	S["g"] = got if step_ == "ask" else {}
	super(dt)
func next(s: String) -> void:
	if s == "ask":
		var perfect := []; var right := {}
		for i in ids:
			var a: Array = got[i].map(func(d: int) -> int: return place[d]); var n := 0
			for x in a.size(): for y in range(x + 1, a.size()): if a[x] < a[y]: n += 1
			right[i] = n if a.size() == 4 else 0
			if right[i] == 6: perfect.append(i); score(i, 100 + int(50 * fin[i]))
			else: score(i, maxi(0, right[i] - 1) * 10)
		K.r = place.duplicate(); K.g = right; K.v = qs[cur].v if qs[cur].show else []
		cheer(perfect, ids.filter(func(i: int) -> bool: return right[i] < 4)); var t := .6 + 4 * STEP
		if perfect.size() == 1: tell(line("one", perfect[0], rng))
		else: quip_late("none" if perfect.is_empty() else "all" if perfect.size() == ids.size() else "lead", leader())
		begin("show", t + 4.2, false, t)
	elif cur + 1 < N: ask_next()
	else: over = true
func bot(id: int, p: Pad, dt: float) -> void:
	if step_ != "ask": p.move = Vector2.ZERO; return
	var free := bot_push(id, p, dt); var q: float = SECS - left() - 2.0 - (id * 7 + cur * 5) % 6 * .5
	if not free or q < 0 or got[id].size() >= 4 or q < got[id].size() * .9: return
	var want := place.find(got[id].size())
	if rng.randf() < .25 or want in got[id]: want = range(4).filter(func(k: int) -> bool: return not k in got[id]).pick_random()
	bot_push(id, p, 0, want)
static func num(v: float) -> String:
	if v < 0: return L.t("%d BC", "%d v. Chr.") % int(-v)
	var s := str(v) if v != floorf(v) else str(int(v))
	if v >= 10000:
		var o := ""
		for i in s.length(): o += s[i] + (("." if L.de else ",") if (s.length() - 1 - i) % 3 == 0 and i < s.length() - 1 else "")
		s = o
	return s.replace(".", ",") if L.de and v < 100 else s
func page() -> void:
	var v := sheet(1500); small_(v, L.t("Row %d of %d", "Reihe %d von %d") % [K.c, N]); title(v, L.p(K.q), 54); small_(v, L.t("Push the stick towards the first, then the second … A starts again.", "Stick zum Ersten drücken, dann zum Zweiten … Mit A von vorn.") if K.ph == "ask" else " ", 28, UI.ORANGE)
	var c := four(v, K.o, 610, 38); set_meta("cards", c); var own := []
	for i in 4:
		var b := UI.text(" ", 34, UI.DARK, 1000, true); c[i].add_child(b); own.append(b); c[i].add_theme_constant_override("separation", 0)
		if K.ph == "ask": pop_in(c[i].get_parent(), .25 + i * .12, "pop", 1 + i * .12); continue
		var k: int = K.r[i]; var t := .6 + k * STEP; c[i].get_parent().modulate = Color(1, 1, 1, .6)
		late(t, func() -> void:
			b.text = "%d.  " % (k + 1) + ((num(K.v[k]) + ("" if K.u[0] == "-" else " " + L.p(K.u))) if K.v else ""); c[i].get_parent().modulate = Color.WHITE; paint_card(c[i], [Color("#fbe08a"), Color("#f9c65a"), Color("#f5a341"), Color("#ee7d33")][k]); UI.bounce(c[i].get_parent(), 1.15, .3); Sfx.play("ding", .8 + k * .2))
	set_meta("own", own)
	if K.ph == "show":
		var w := ids.filter(func(i: int) -> bool: return K.g[i] == 6); var l := small_(v, " ", 30); late(K.rv, func() -> void: l.text = L.t("Flawless: ", "Fehlerfrei: ") + ", ".join(w.map(func(i: int) -> String: return Game.me.nm(i))) if w else L.t("Nobody was flawless.", "Fehlerfrei war niemand."))
func view(dt: float) -> void:
	super(dt); var me_ := Game.me.own_screen()
	if K.ph != "ask" or not me_: return
	var g: Array = S.get("g", {}).get(me_, []); var own: Array = get_meta("own", [])
	for i in own.size(): if is_instance_valid(own[i]): own[i].text = "%d." % (g.find(i) + 1) if i in g else " "
