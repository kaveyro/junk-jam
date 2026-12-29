extends Module
# The board between two games. Everybody picks a card at the same time, then one after the other has a turn: gadget, walk, what the field does. One thing happens at a time and is always announced.
# Host: q is a list of beats [seconds, what to do, wait for answers?]. K is the lasting state (it becomes Game.me.board), S the moving picture.
const Map := preload("res://boards/map.gd")
const Scene := preload("res://boards/scene.gd")
const Desk := preload("res://boards/desk.gd")
const ITEMS := {          # n name, d what it does, c price, w how often, foe = needs somebody to annoy
	"spring": {"n": ["Spring Shoes", "Sprungfedern"], "d": ["3 more steps", "3 Schritte mehr"], "c": 4, "w": 5},
	"glue": {"n": ["Glue", "Kleber"], "d": ["Someone only gets 1 step", "Jemand kommt nur 1 Schritt weit"], "c": 4, "w": 4, "foe": true},
	"hand": {"n": ["Long Fingers", "Lange Finger"], "d": ["Steal up to 8 coins", "Klau bis zu 8 Münzen"], "c": 6, "w": 4, "foe": true},
	"reverse": {"n": ["Reverse Gear", "Rückwärtsgang"], "d": ["Someone walks backwards", "Jemand läuft rückwärts"], "c": 4, "w": 4, "foe": true},
	"swap": {"n": ["Moving Box", "Umzugskarton"], "d": ["Swap places with someone", "Tausch den Platz mit jemandem"], "c": 6, "w": 3, "foe": true},
	"banana": {"n": ["Banana Peel", "Bananenschale"], "d": ["Leave it behind. Whoever comes slips", "Liegen lassen. Der Nächste rutscht aus"], "c": 3, "w": 5},
	"magnet": {"n": ["Magnet", "Magnet"], "d": ["3 coins from everyone near where you stop", "3 Münzen von allen in der Nähe, wenn du anhältst"], "c": 5, "w": 4},
	"stink": {"n": ["Stink Bomb", "Stinkbombe"], "d": ["Everyone near you drops 4 coins", "Alle um dich herum lassen 4 Münzen fallen"], "c": 4, "w": 4},
	"guard": {"n": ["Bodyguard", "Leibwächter"], "d": ["Stops the next nasty thing", "Wehrt die nächste Gemeinheit ab"], "c": 4, "w": 4},
	"remote": {"n": ["Remote Control", "Fernbedienung"], "d": ["The machine comes to where you stop", "Der Automat kommt dahin, wo du anhältst"], "c": 9, "w": 2},
}
const TWISTS := {
	"sale": {"n": ["Clearance Sale", "Ausverkauf"], "d": ["Cartridges for 12 coins", "Kassetten für 12 Münzen"]},
	"double": {"n": ["Double or Nothing", "Doppelt gemoppelt"], "d": ["Every field counts twice", "Alle Felder zählen doppelt"]},
	"two": {"n": ["One More Machine", "Noch ein Automat"], "d": ["An extra machine joins the board", "Ein weiterer Automat kommt aufs Brett"]},
	"over": {"n": ["Overvoltage", "Überspannung"], "d": ["Every game is crossed and pays double", "Jedes Spiel wird gekreuzt und zahlt doppelt"]},
}
const AWARDS := {
	"steps": [["Globetrotter", "Weltenbummler"], ["Walked the furthest", "Ist am weitesten gelaufen"]],
	"bump": [["Bumper Car", "Autoscooter"], ["Bumped into the most people", "Hat die meisten angerempelt"]],
	"trap": [["Trap Tester", "Fallenprüfer"], ["Tried out the most traps", "Hat die meisten Fallen ausprobiert"]],
	"item": [["Tinkerer", "Bastelkönig"], ["Used the most gadgets", "Hat am meisten Krempel benutzt"]],
	"lost": [["Open Pockets", "Offene Taschen"], ["Lost the most coins on the way", "Hat unterwegs die meisten Münzen verloren"]],
	"last": [["Good Loser", "Tapferer Verlierer"], ["Came last most often", "War am häufigsten Letzter"]],
	"duel": [["Scissorhand", "Scherenhand"], ["Won the most duels", "Hat die meisten Duelle gewonnen"]],
	"gift": [["Birthday Child", "Geburtstagskind"], ["Unpacked the most presents", "Hat die meisten Geschenke ausgepackt"]],
}
const FIELD := {          # what the cards and the legend say about a field
	"c": ["+3 coins", "+3 Münzen"], "t": ["Trap: -4", "Falle: -4"], "g": ["Present", "Geschenk"], "i": ["Junk stall", "Krempelstand"], "d": ["Duel", "Duell"],
	"e": ["Surprise", "Überraschung"], "x": ["Swap places", "Platztausch"], "o": ["Shortcut", "Abkürzung"], "r": ["Station", "Bahnhof"], "h": ["Hot plate", "Herdplatte"]}
const THINK := [60.0, 35.0, 20.0]      # seconds for the first card, every other card, a question on the way. Every answer gives at least MORE again, and it goes on as soon as all have answered.
const MORE := 15.0
const HOP := .34
var map: Map
var scene: Scene
var desk: Desk
var figs := {}
# host only
var q: Array = []
var _new: Array = []
var _bt := 0.0
var _wait := false
var _bl := 0.0                    # how long the beat has been running
var plan := {}                    # seat -> {card, item, to, way: {field: next}, cart: [indices]}
var todo := {}                    # seat -> questions still to ask
var said := {}                    # seat -> kind of question -> answer
var walk := {}                    # seat -> {path, k}
var seen := []                    # who came past a machine, first come first served: [seat, field]
var at := {}                      # seat -> where the figure stands right now
var face := {}
var mood := {}
var duels := []
var bumped := []                  # everybody is bumped once per round at most
var ride := {}                    # who sits in the train
static var ledger := {}            # who did what how often, only for the prizes at the end
var ended := false
var auto := {}                    # tests: what happened
var _ready_t := 0.0

func nm(i: int) -> String: return Game.me.nm(i)
func col(i: int) -> Color: return Game.me.color(i).lightened(.25)
func pair(f: String, g: String, a: Array) -> Array: return [f % a, g % a]
func last_rounds() -> bool: return K.round > K.rounds - 3
func twist(n: String) -> bool: return K.twist == n and last_rounds()
func price() -> int: return 12 if twist("sale") else 20
func machines() -> int: return 2 + (1 if twist("two") else 0)
func score(i: int) -> int: return K.carts[i].size() * 1000 + K.coins[i]
func order() -> Array: var a := ids.duplicate(); a.sort_custom(func(x: int, y: int) -> bool: return score(x) > score(y) or score(x) == score(y) and x < y); return a
func stat(i: int, k: String, n := 1) -> void: ledger[i][k] = ledger[i].get(k, 0) + n
static func game_name(c: Dictionary) -> Variant: return Filter.cat[c.g].name if Filter.cat.has(c.g) else AWARDS[c.a][0] if c.has("a") else ["Cartridge", "Kassette"]

# ---------------------------------------------------------------- start of a round
func setup() -> void:
	phased = true; limit = 1e6
	var g := Game.me; K = g.board.duplicate(true); K["round"] = int(g.flow.round); K["rounds"] = int(g.opt.rounds)
	var first := not K.has("id")
	if first:
		var a := Map.all(); var w: String = g.opt.get("board", "")
		K.merge({"id": w if w in a else a[rng.randi() % a.size()], "coins": {}, "carts": {}, "items": {}, "pos": {}, "shops": [], "idle": 0, "loose": {}, "nana": {}, "guard": [], "twist": "", "offer": [], "spec": {}, "thrown": [], "done": false, "hex": {}})
	map = Map.read(K.id); K["ph"] = "intro"; K["cards"] = []; K["pot"] = []; K["show"] = {}; K["pity"] = 0; K["in"] = []; K["award"] = {}; K["turn"] = 0; K["left"] = 0; K["next"] = 0; K["asked"] = []
	var gain := {}
	if first: ledger.clear()
	for i: int in ids:
		ledger.get_or_add(i, {})
		if not K.carts.has(i): K.carts[i] = []; K.items[i] = []; K.pos[i] = 0 if first else K.pos[K.pos.keys()[0]]; K.coins[i] = 10; g.coins[i] = 10
		gain[i] = maxi(0, g.coins.get(i, 0) - K.coins[i]); K.coins[i] = g.coins.get(i, 0)
	for i in K.pos.keys(): if not i in ids: for k in ["pos", "coins", "carts", "items", "hex"]: K[k].erase(i)
	for i: int in ids: at[i] = rest(i); face[i] = 0.0; mood[i] = ""
	if first: move_shops(); refill()
	S = {"p": at, "f": face, "m": mood, "c": [0.0, 0.0, 0.0, 30.0], "d": [], "t": 0.0}
	if K.round > K.rounds: finale(gain); return
	# what the last game brought besides its coins
	var notes := []
	if not first:
		var best: int = gain.values().max(); var worst: int = gain.values().min()
		if best > worst:
			var low := ids.filter(func(i: int) -> bool: return gain[i] == worst); for i in low: stat(i, "last")
			for i in ids: if gain[i] == best: stat(i, "win"); if i in K.thrown: K.coins[i] += 5; notes.append([pair("%s wins the cartridge they threw in: +5", "%s gewinnt mit der eigenen Kassette: +5", [nm(i)]), i])
			var poor: int = low[rng.randi() % low.size()]
			if K.items[poor].size() < 2: var it := draw_item(); K.items[poor].append(it); K["pity"] = poor; notes.append([pair("Comfort parcel for %s: %s", "Trostpaket für %s: %s", [nm(poor), ""]), poor, it])
		if K.twist == "over" and K.round > K.rounds - 2: for i in ids: K.coins[i] += gain[i]
	K["thrown"] = []
	if last_rounds() and not K.twist and K.round == K.rounds - 2: K["twist"] = TWISTS.keys()[rng.randi() % 4]
	if K.shops.size() < machines(): move_shops()
	next_spec()
	beat(3.4 if first else 2.4, func() -> void: look_all())
	if first and K.round == 1: beat(THINK[0], how, true)
	if K.round == K.rounds - 2: beat(3.2, func() -> void: K.ph = "twist"; look_shop(); touch(); snd("glitch"); snd("gong"))
	for x in notes: beat(2.3, func() -> void: look([x[1]], 13); cap(x[0] if x.size() < 3 else [x[0][0] + L_item(x[2])[0], x[0][1] + L_item(x[2])[1]], col(x[1])); mood[x[1]] = "cheer"; snd("coin"))
	beat(THINK[0 if first else 1], ask_plan, true); beat(.1, items); q.append_array(_new); _new = []

func L_item(k: String) -> Array: return ITEMS[k].n
func beat(s: float, f: Callable, wait := false) -> void: _new.append([s, f, wait])
func cap(t: Array, c := UI.CREAM) -> void: fx("cap", [t, c])
func draw_item(not_ := []) -> String:
	var a := []; for k in ITEMS: if not k in not_: for i in ITEMS[k].w: a.append(k)
	return a[rng.randi() % a.size()]

func refill() -> void:                    # three cartridges behind the glass, each with a crossing on the sticker
	var p: Array = Game.me.pool().filter(func(x: String) -> bool: return not K.offer.any(func(c: Dictionary) -> bool: return c.g == x)); var gen := {}
	for x in p: gen.get_or_add(Filter.cat[x].genre, []).append(x)
	while K.offer.size() < 3:
		if gen.is_empty(): K.offer.append(new_cart(Filter.cat.keys()[rng.randi() % Filter.cat.size()])); continue
		var k: String = gen.keys()[rng.randi() % gen.size()]; K.offer.append(new_cart(gen[k][rng.randi() % gen[k].size()])); gen.erase(k)
func new_cart(x: String) -> Dictionary: var c: Array = Filter.cat[x].get("cross", []); return {"g": x, "x": c[rng.randi() % c.size()] if c else Game.CROSS.keys()[rng.randi() % Game.CROSS.size()], "u": 0}

func move_shops() -> void:                # to a field that is not right in front of anybody
	var want := machines(); var old: Array = K.shops; K.shops = []; K.idle = 0
	for n in want:
		var best := -1; var bv := -1.0
		for k in 8:
			var c := rng.randi() % map.nodes.size()
			while map.type(c) != "c" or c in old or c in K.shops: c = rng.randi() % map.nodes.size()
			var v := 99.0; for i in ids: v = minf(v, map.dist(K.pos[i], c))
			v = 50 - absf(v - 6) - (20 if K.shops.any(func(s: int) -> bool: return map.near(s, c) < 7) else 0)      # one good round ahead of whoever is closest
			if v > bv: bv = v; best = c
		K.shops.append(best)

# ---------------------------------------------------------------- picture on the host
func rest(i: int, node := -1) -> Vector3:  # several figures share a field
	if node < 0: node = K.pos[i]
	var a := ids.filter(func(x: int) -> bool: return K.pos[x] == node or x == i); var n := a.size(); var p: Vector3 = map.pos(node)
	if n == 1: return p
	var w := TAU * a.find(i) / n + (.0 if n == 2 else .5); return p + Vector3(cos(w), 0, sin(w) * .85) * (.62 if n < 3 else .85 if n < 5 else 1.75)

func look(who: Array, d := 15.0) -> void: look_at_(who.map(func(i: int) -> Vector3: return map.pos(K.pos[i])), d)
func look_at_(ps: Array, d := 15.0) -> void:
	if ps.is_empty(): look_all(); return
	var a: Vector3 = ps[0]; var b := a
	for p: Vector3 in ps: a = a.min(p); b = b.max(p)
	var m := (a + b) / 2; S.c = [m.x, m.y, m.z, clampf(maxf((b.x - a.x) * 1.15, (b.z - a.z) * 2.1) + d, d, 39.0)]
func look_all() -> void: S.c = [0.0, 0.0, -.4, 37.0]
func look_shop() -> void: look_at_(K.shops.map(func(n: int) -> Vector3: return map.pos(n)), 17)
func calm() -> void: for i in ids: mood[i] = ""

func give(i: int, n: int, why := "") -> int:      # coins up or down, never below zero
	var had: int = K.coins[i]; K.coins[i] = maxi(0, had + n); var d: int = K.coins[i] - had
	if d < 0: stat(i, "lost", -d)
	if d != 0 or why: fx("coins", [i, d])
	return d
func pay(i: int, n: int) -> void: K.coins[i] -= n; fx("coins", [i, -n])

func guarded(i: int) -> bool:
	if not i in K.guard: return false
	K.guard.erase(i); fx("at", [map.pos(K.pos[i]) + Vector3.UP * 1.4, ["Blocked!", "Abgewehrt!"], Color("#9be08a")]); snd("ding"); return true

# ---------------------------------------------------------------- beats
func tick(dt: float) -> void:
	if ended or at.is_empty(): return
	_bt -= dt; _bl += dt; step_walk(dt)
	if ride:
		ride.t += dt / 1.8; var f: float = ride.t; if ride.t >= 1: ride = {}
		else: for i in ride.w: at[i] = map.rail_at(1.0 - f if ride.r else f) + Vector3(0, 1.0, 0)
	for i in ids: if not walk.has(i) and not (ride and i in ride.w): at[i] = (at[i] as Vector3).lerp(rest(i), 1 - exp(-12 * dt)) if (at[i] as Vector3).distance_squared_to(rest(i)) > .0004 else rest(i); face[i] = rotate_toward(face[i], 0.0, 6 * dt)
	S.t = maxf(0, _bt) if _wait else 0.0
	S.d = ids.filter(func(i: int) -> bool: return not Game.me.forms.has(i)) if _wait else []
	if _wait and _bl > .4 and Game.me.forms.is_empty(): _bt = minf(_bt, .25)
	if walk and K.ph == "move": return
	if _bt > 0: return
	if _wait: _wait = false; Game.me.unask()
	if q.is_empty(): ended = true; Game.me.coins.merge(K.coins, true); Game.me.board_done(); return
	var b: Array = q.pop_front(); _bt = b[0]; _wait = b[2]; _bl = 0; b[1].call(); q = _new + q; _new = []

func question(i: int, f: Dictionary) -> void: f.merge({"t": "choice", "own": true, "botspeed": .55 if K.ph == "plan" else .3}); ask(i, f)
func queue(i: int, f: Dictionary) -> void:        # several questions to the same person come one after the other
	if asked(i): todo.get_or_add(i, []).append(f)
	else: question(i, f)

func how() -> void:                       # before the very first card: what is this all about? Waits for everybody
	K.ph = "how"; touch()
	for i in ids: if not Game.is_bot(Game.me.seat(i)): question(i, {"kind": "ok", "q": ["Got it?", "Alles klar?"], "o": [["Let's go!", "Los geht's!"]]})

func ask_plan() -> void:
	K.ph = "plan"; calm(); S.c = [0.0, 0.0, 5.5, 44.0]      # leaves room for the cards
	var a := range(1, 9); for k in 5: a.remove_at(rng.randi() % a.size())
	K.cards = a; K.pot = [0, 0, 0]; K.pot[[0, 0, 1, 1, 2][rng.randi() % 5]] = 3 + 3 * ceili(ids.size() / 2.0) - (2 if ids.size() < 3 else 0); touch(); snd("whoosh")
	for i in ids: plan[i] = {"card": -1, "item": "", "to": 0, "way": {}, "cart": []}; card_form(i)

func card_form(i: int) -> void:
	var o := []; var to := []; var land := []
	for k in 3:
		var a := aim(i, k); to.append(a[0]); land.append(a[1]); var n: int = K.cards[k]; var pot := [" (+%d shared)" % K.pot[k], " (+%d geteilt)" % K.pot[k]] if K.pot[k] else ["", ""]
		o.append([("%d steps" if n > 1 else "%d step") % n + ": " + a[1][0] + pot[0], ("%d Schritte" if n > 1 else "%d Schritt") % n + ": " + a[1][1] + pot[1]])
	if plan[i].item == "" and not plan[i].cart and (K.items[i] or unused(i)): o.append(["Bag", "Tasche"])
	question(i, {"kind": "card", "q": ["How far?", "Wie weit?"], "o": o, "to": to, "land": land})
func aim(i: int, k: int) -> Array:        # [field, what is there] if this card is taken; -1 if the way still has to be chosen
	var p := path_of(i, k, 3 if plan[i].item == "spring" else 0); var shop: bool = K.coins[i] >= price() and p.any(func(n: int) -> bool: return n in K.shops)
	var t: Array = ["You pick the way", "Weg wählbar"] if p[-1] == -1 else field_name(p[-1]); return [p[-1], ["Machine!", "Automat!"] if shop else t]
func field_name(n: int) -> Array:
	var t := map.type(n); var m := 2 if twist("double") else 1
	match t:
		"c": return ["+%d coins" % (3 * m), "+%d Münzen" % (3 * m)]
		"t": return ["Trap: -%d" % (4 * m), "Falle: -%d" % (4 * m)]
		"h": return ["Hot! -%d" % (6 * m), "Heiß! -%d" % (6 * m)] if n in K.spec.get("hot", []) else ["Warm: +%d" % (7 * m), "Warm: +%d" % (7 * m)]
	return FIELD[t]
func unused(i: int) -> Array: var a := range(K.carts[i].size()).filter(func(k: int) -> bool: return K.carts[i][k].g != "" and not K.carts[i][k].u and not k in plan[i].cart); a.reverse(); return a
func bag_form(i: int) -> void:
	var o := []; var v := []
	for k: String in K.items[i]: o.append([ITEMS[k].n[0] + ": " + ITEMS[k].d[0], ITEMS[k].n[1] + ": " + ITEMS[k].d[1]]); v.append(k)
	if unused(i): o.append(["Throw in a cartridge: you pick the next game", "Kassette einwerfen: du bestimmst das nächste Spiel"]); v.append("cart")
	o.append(["Back", "Zurück"]); v.append("back"); question(i, {"kind": "bag", "q": ["Your bag", "Deine Tasche"], "o": o, "v": v})
func foe_form(i: int, k: String) -> void:
	var a := foes(i, k); question(i, {"kind": "foe", "it": k, "q": [ITEMS[k].n[0] + ": who?", ITEMS[k].n[1] + ": wer?"], "o": a.map(func(x: int) -> String: return nm(x)) + [["Back", "Zurück"]], "v": a + [0]})
func foes(i: int, k: String) -> Array:    # the three who are worth it
	var a := ids.filter(func(x: int) -> bool: return x != i)
	match k:
		"hand": a.sort_custom(func(x: int, y: int) -> bool: return K.coins[x] > K.coins[y])
		"swap": a.sort_custom(func(x: int, y: int) -> bool: return to_shop(K.pos[x]) < to_shop(K.pos[y]))
		_: a.sort_custom(func(x: int, y: int) -> bool: return score(x) > score(y))
	return a.slice(0, 3)
func cart_form(i: int) -> void:
	var a := unused(i).slice(0, 3); var two: bool = not plan[i].cart.is_empty()
	var o := a.map(func(k: int) -> Array: var c: Dictionary = K.carts[i][k]; var x: Array = Game.CROSS[c.x].name if two else game_name(c); return [("Cross with " if two else "") + x[0], ("Kreuzen mit " if two else "") + x[1]])
	question(i, {"kind": "cart", "q": ["Throw in a second one? It crosses the game.", "Noch eine dazu? Sie kreuzt das Spiel."] if two else ["Which game is next?", "Welches Spiel kommt als Nächstes?"], "o": o + [["No, just one", "Nein, nur eine"] if two else ["Back", "Zurück"]], "v": a + [-1]})

func path_of(i: int, card: int, bonus := 0, guess := false) -> Array:       # walks until it ends, or until a fork nobody has decided: last entry -1
	var n: int = K.pos[i]; var o := []; var hex: Dictionary = K.hex.get(i, {})
	for s in 1 if hex.has("glue") else K.cards[card] + bonus:
		var nx: Array = map.nodes[n].n
		if hex.has("rev"): n = map.nodes[n].b[0]; o.append(n); continue
		if nx.size() > 1 and not plan[i].way.has(n):
			if not guess: o.append(-1); return o
			n = nx[0] if to_shop(nx[0]) <= to_shop(nx[1]) else nx[1]; o.append(n); continue
		n = plan[i].way.get(n, nx[0]) if nx.size() > 1 else nx[0]; o.append(n)
	return o
func way_form(i: int) -> void:
	var p := path_of(i, plan[i].card, 3 if plan[i].item == "spring" else 0)
	if not p.has(-1): return
	var n: int = p[-2] if p.size() > 1 else K.pos[i]; var a: Array = map.nodes[n].n.duplicate(); a.sort_custom(func(x: int, y: int) -> bool: return map.pos(x).x < map.pos(y).x)
	var o := []; var to := []
	for x: int in a:                       # what is at the end of each way?
		plan[i].way[n] = x; var e: Array = aim(i, plan[i].card); plan[i].way.erase(n); var w: int = map.nodes[x].w; var d := to_shop(x) + 1; to.append(e[0])
		o.append([map.ways[w][0] + ": " + e[1][0] + ("" if e[1][0] == "Machine!" else "  (machine in %d)" % d), map.ways[w][1] + ": " + e[1][1] + ("" if e[1][0] == "Machine!" else "  (Automat in %d)" % d)])
	o.insert(1, ["Other card", "Andere Karte"]); to.insert(1, -1)
	question(i, {"kind": "way", "n": n, "q": ["Which way?", "Welcher Weg?"], "o": o, "v": [a[0], -1, a[1]], "to": to})
func to_shop(n: int) -> int:
	var d := 99
	for s in K.shops: d = mini(d, map.dist(n, s))
	return d

func on_answer(i: int, v: Variant) -> void:
	var f: Dictionary = _forms.get(i, {}); if f.is_empty(): return
	var k: String = f.kind; var x: Variant = f.v[v] if f.has("v") else v; _forms.erase(i)
	match k:
		"card":
			if v == 3: bag_form(i)
			else: plan[i].card = v; plan[i].way.clear(); way_form(i)
		"way":
			if x == -1: card_form(i)
			else: plan[i].way[f.n] = x; way_form(i)
		"bag":
			if x is String and x == "back": card_form(i)
			elif x is String and x == "cart": cart_form(i)
			elif ITEMS[x].has("foe"): foe_form(i, x)
			else: plan[i].item = x; card_form(i)
		"foe":
			if x == 0: bag_form(i)
			else: plan[i].item = f.it; plan[i].to = x; card_form(i)
		"cart":
			if x == -1 and not plan[i].cart: bag_form(i)
			else:
				if x != -1: plan[i].cart.append(x)
				if x != -1 and plan[i].cart.size() < 2 and unused(i): cart_form(i)
				else: card_form(i)
		_:
			said.get_or_add(i, {})[k] = x
			if k == "shop" and x is Dictionary and K.coins[i] >= price() * 2 + 5: shop_form(i, "shop2", K.offer.filter(func(c: Dictionary) -> bool: return c.g != x.g), price() + 5)
	if todo.get(i, []) and not asked(i): question(i, todo[i].pop_front())
	if _wait and not Game.is_bot(Game.me.seat(i)): _bt = maxf(_bt, MORE)
var _forms := {}
func ask(i: int, f: Dictionary) -> void: _forms[i] = f; super(i, f)

# ---------------------------------------------------------------- one after the other
func items() -> void:
	K.ph = "move"; calm(); var n := ids.size(); var line := range(n).map(func(k: int) -> int: return ids[(k + K.round - 1) % n])      # somebody else starts every round
	for i in ids: if plan[i].card < 0: plan[i].card = 1
	for k in n: beat(.6 if Game.is_bot(Game.me.seat(line[k])) else 1.0, turn.bind(line[k], line[k + 1] if k + 1 < n else 0))
	beat(.05, finish)

func turn(i: int, next: int) -> void:
	calm(); seen = []; duels.clear(); said.clear(); todo.clear(); K.ph = "move"; K["turn"] = i; K["next"] = next; K["left"] = path_of(i, plan[i].card, 0, true).size(); touch(); look([i], 13); snd("tick"); fx("act", [i, "jump"])
	if plan[i].item: beat(2.3, use.bind(i)); auto["item"] = auto.get("item", 0) + 1
	beat(.05, start_walk.bind(i))

func use(i: int) -> void:
	calm(); var k: String = plan[i].item; var t: int = plan[i].to; K.items[i].erase(k); stat(i, "item"); var c := col(i); var n: Array = ITEMS[k].n; var a := [nm(i), nm(t) if t else ""]
	look([i, t] if t else [i], 14); fx("item", [i, k, t]); snd("whoosh")
	if t and guarded(t): cap(pair("%s wanted to annoy %s. The bodyguard said no.", "%s wollte %s ärgern. Der Leibwächter war dagegen.", a), c); plan[i].item = ""; touch(); return
	match k:
		"spring": cap(pair("%s puts on spring shoes: +3 steps", "%s zieht Sprungfedern an: +3 Schritte", [nm(i)]), c); fx("act", [i, "jump"]); snd("jump")
		"glue": K.hex.get_or_add(t, {})["glue"] = true; cap(pair("%s pours glue under %s: only 1 step next time", "%s kippt %s Kleber hin: nächstes Mal nur 1 Schritt", a), c); fx("act", [t, "hurt"]); mood[t] = "sad"; snd("splash")
		"hand": var d := -give(t, -8); give(i, d); cap([a[0] + " steals %d coins from " % d + a[1], a[0] + " klaut %d Münzen von " % d + a[1]], c); mood[t] = "sad"; mood[i] = "cheer"; snd("coin")
		"reverse": K.hex.get_or_add(t, {})["rev"] = true; cap(pair("%s puts %s in reverse: backwards next time", "%s legt bei %s den Rückwärtsgang ein", a), c); mood[t] = "stun"; snd("reload")
		"swap": var p: int = K.pos[i]; K.pos[i] = K.pos[t]; K.pos[t] = p; plan[i].way.clear(); plan[t].way.clear(); cap(pair("%s swaps places with %s", "%s tauscht mit %s den Platz", a), c); fx("act", [i, "jump"]); fx("act", [t, "jump"]); snd("boost")
		"banana": K.nana[K.pos[i]] = i; cap(pair("%s drops a banana peel. By accident, of course.", "%s verliert eine Bananenschale. Aus Versehen, klar.", [nm(i)]), c); snd("pop")
		"guard": K.guard.append(i); cap(pair("%s hires a bodyguard", "%s heuert einen Leibwächter an", [nm(i)]), c); snd("join")
		"magnet": cap(pair("%s switches on the magnet", "%s schaltet den Magneten ein", [nm(i)]), c); snd("buzz")
		"remote": cap(pair("%s has the remote. The machine is on its way.", "%s hat die Fernbedienung. Der Automat kommt angelaufen.", [nm(i)]), c); snd("beep")
		"stink":
			cap(pair("%s opens a stink bomb", "%s öffnet eine Stinkbombe", [nm(i)]), c); fx("stink", [K.pos[i]]); snd("buzz", .6)
			for x in ids: if x != i and map.near(K.pos[x], K.pos[i]) <= 3 and not guarded(x): var d := -give(x, -4); mood[x] = "scared"; if d: K.loose[K.pos[x]] = K.loose.get(K.pos[x], 0) + d
	touch()

func start_walk(i: int) -> void:
	K.ph = "move"; calm(); var hex: Dictionary = K.hex.get(i, {}); var p := [K.pos[i]] + path_of(i, plan[i].card, 3 if plan[i].item == "spring" else 0, true); K.hex.erase(i)
	if hex: cap(pair("%s is stuck: only 1 step", "%s klebt fest: nur 1 Schritt", [nm(i)]) if hex.has("glue") else pair("%s walks backwards", "%s läuft rückwärts", [nm(i)]), col(i))
	walk[i] = {"path": p, "k": 0.0, "n": 0}; K["left"] = p.size() - 1
	if plan[i].item == "remote": K.shops[0] = p[-1]
	var w := ids.filter(func(x: int) -> bool: return plan[x].card == plan[i].card); if K.pot[plan[i].card]: give(i, maxi(1, K.pot[plan[i].card] / w.size()))      # the coins on a card go to everyone who picked it
	touch(); snd("go"); beat(.3, landed.bind(i))

func step_walk(dt: float) -> void:
	var stepped := false
	for i: int in walk.keys():
		var o: Dictionary = walk[i]; var p: Array = o.path; o.k += dt / HOP
		if o.k < 0: continue
		if K.ph == "move" and Game.is_bot(Game.me.seat(i)): o.k += dt / HOP * .3
		if not o.has("s"): o["s"] = at[i]
		while o.k >= o.n + 1 and walk.has(i):
			o.n += 1; stepped = true; K.pos[i] = p[o.n]; stat(i, "steps"); if K.ph == "move": K["left"] = p.size() - 1 - o.n; touch()
			if not pass_field(i, p[o.n]): o.path = p.slice(0, o.n + 1); p = o.path
			if o.n >= p.size() - 1: K["left"] = 0; walk.erase(i); fx("act", [i, "land"])
		if not walk.has(i): continue
		var a: Vector3 = map.pos(p[o.n]); var b: Vector3 = map.pos(p[o.n + 1]) if o.n + 2 < p.size() else rest(i, p[o.n + 1]); var f: float = o.k - o.n; if o.n == 0: a = o.s
		var side := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * .95 * (f if o.n == 0 else 1.0) * (1 - f if o.n + 2 >= p.size() else 1.0)      # nobody walks inside somebody else
		at[i] = a.lerp(b, f) + side + Vector3.UP * 4 * f * (1 - f) * (.8 + absf(b.y - a.y) * .4); face[i] = lerp_angle(face[i], atan2(b.x - a.x, b.z - a.z), 1 - exp(-20 * dt))
	if stepped: snd("step", 1.0 + rng.randf() * .4)
	if walk and K.ph == "move": look_at_(walk.keys().map(func(i: int) -> Vector3: return at[i]), 15)

func pass_field(i: int, n: int) -> bool:           # false = stop here
	if K.loose.has(n): give(i, K.loose[n]); K.loose.erase(n); snd("coin"); touch()
	if n in K.shops and K.ph == "move" and not seen: seen.append([i, n])
	if K.nana.has(n):
		K.nana.erase(n); touch()
		if not guarded(i): give(i, -3); mood[i] = "stun"; fx("act", [i, "trip"]); snd("whistle"); fx("at", [map.pos(n) + Vector3.UP, ["Whoops!", "Hoppla!"], Color("#f7c325")]); return false
	return true

func landed(i: int) -> void:
	K["left"] = 0; var n: int = K.pos[i]; var here := ids.filter(func(x: int) -> bool: return K.pos[x] == n and not x in bumped); touch()
	if here.size() > 1 and i in here and K.round > 1: beat(1.9, func() -> void:       # in the first round all come from the same field
		var spilt := 0; bumped.append_array(here)
		for x in here: stat(x, "bump"); fx("act", [x, "hurt"]); mood[x] = "stun"; spilt -= give(x, -mini(2, K.coins[x]))
		if spilt: var to: Array = map.nodes[n].n + map.nodes[n].b; var t: int = to[rng.randi() % to.size()]; K.loose[t] = K.loose.get(t, 0) + spilt
		look([i], 13); cap(pair("%s bumps into %s: 2 coins each fall out", "%s rempelt %s an: Allen fallen 2 Münzen runter", [nm(i), ", ".join(here.filter(func(x: int) -> bool: return x != i).map(nm))]), col(i)); fx("burst", [map.pos(n) + Vector3.UP, Color("#f7c325"), 16]); snd("hit"); fx("shake", [.5]); touch())
	if plan[i].item == "magnet": beat(1.9, func() -> void:
		calm(); var a := ids.filter(func(x: int) -> bool: return x != i and map.near(K.pos[x], K.pos[i]) <= 4); look([i] + a, 15); var sum := 0
		for x in a: if not guarded(x): sum -= give(x, -3)
		give(i, sum); fx("item", [i, "magnet", 0]); snd("coin"); cap([nm(i) + "'s magnet catches %d coins" % sum, "Der Magnet von " + nm(i) + " fängt %d Münzen" % sum], col(i)); touch())
	beat(.05, ask_field.bind(i))

func ask_field(i: int) -> void:           # whoever is there decides, the others watch
	K.ph = "ask"; calm(); var who := []
	if seen and K.coins[i] >= price(): who.append(i); shop_form(i, "shop", K.offer, price())
	match map.type(K.pos[i]):
		"i":
			if K.items[i].size() < 2:
				var a := []; for k in 3: a.append(draw_item(a))
				a = a.filter(func(k: String) -> bool: return ITEMS[k].c <= K.coins[i])
				if a: who.append(i); queue(i, {"kind": "item", "q": ["Junk stall. Need something?", "Krempelstand. Brauchst du was?"], "o": a.map(func(k: String) -> Array: return [ITEMS[k].n[0] + ", %d coins: " % ITEMS[k].c + ITEMS[k].d[0], ITEMS[k].n[1] + ", %d Münzen: " % ITEMS[k].c + ITEMS[k].d[1]]) + [["No, thanks", "Nein, danke"]], "v": a + [""]})
		"x": var a := foes(i, "swap"); who.append(i); queue(i, {"kind": "swap", "q": ["Swap places with whom? (steps to the machine)", "Mit wem tauschst du den Platz? (Schritte zum Automaten)"], "o": a.map(func(x: int) -> String: return nm(x) + " (%d)" % to_shop(K.pos[x])) + [["Nobody", "Mit keinem"]], "v": a + [0]})
		"d":
			var o: int = foes(i, "hand")[0]; duels.append([i, o])
			for d: Array in [[i, o], [o, i]]: who.append(d[0]); queue(d[0], {"kind": "duel", "q": ["Duel with %s!" % nm(d[1]), "Duell mit %s!" % nm(d[1])], "o": [["Rock", "Stein"], ["Scissors", "Schere"], ["Paper", "Papier"]]})
	if who: K["asked"] = who; touch(); beat(THINK[2], look.bind(who, 14), true)
	beat(.05, field.bind(i))

func shop_form(i: int, k: String, a: Array, p: int) -> void:
	queue(i, {"kind": k, "q": ["Buy a cartridge? (%d coins)" % p, "Kassette kaufen? (%d Münzen)" % p] if k == "shop" else ["Another one? (%d coins)" % p, "Noch eine? (%d Münzen)" % p], "o": a.map(func(c: Dictionary) -> Variant: return game_name(c)) + [["No, thanks", "Nein, danke"]], "v": a.duplicate(true) + [0]})

func got(i: int, k: String, other: Variant) -> Variant: return said.get(i, {}).get(k, other)

func field(i: int) -> void:               # what the field does
	K.ph = "show"; K["asked"] = []; touch(); var m := 2 if twist("double") else 1; var n: int = K.pos[i]; var t := map.type(n)
	var c: Variant = got(i, "shop", 0)
	if c is Dictionary:
		beat(2.6, buying.bind(i, c, price())); c = got(i, "shop2", 0); if c is Dictionary: beat(2.2, buying.bind(i, c, price() + 5))
		beat(2.0, func() -> void: move_shops(); K.offer = []; refill(); look_shop(); cap(["The machine wanders off", "Der Automat zieht weiter"]); snd("jump"); touch())
	elif seen: beat(1.7, func() -> void: look([i], 13); cap(pair("%s passes the machine and buys nothing", "%s geht am Automaten vorbei, ohne zu kaufen", [nm(i)]) if K.coins[i] >= price() else [nm(i) + " is at the machine but needs %d coins" % price(), nm(i) + " steht am Automaten, braucht aber %d Münzen" % price()], col(i)))
	match t:
		"c": beat(1.1, func() -> void: calm(); look([i], 13); snd("coin"); give(i, 3 * m); mood[i] = "cheer"; cap([nm(i) + ": +%d coins" % (3 * m), nm(i) + ": +%d Münzen" % (3 * m)], col(i)); touch())
		"t": beat(1.8, func() -> void:
			calm(); look([i], 13); snd("crack"); fx("shake", [.35]); stat(i, "trap"); fx("act", [i, "hurt"]); mood[i] = "sad"; fx("snap", [[n]]); touch()
			if not guarded(i): give(i, -4 * m); cap([nm(i) + " steps into a trap: -%d coins" % (4 * m), nm(i) + " tritt in eine Falle: -%d Münzen" % (4 * m)], col(i)))
		"g": beat(2.0, func() -> void:
			calm(); look([i], 13); snd("right"); stat(i, "gift"); mood[i] = "cheer"; var k := draw_item(K.items[i])
			if K.items[i].size() < 2: K.items[i].append(k); fx("item", [i, k, 0]); cap([nm(i) + " unpacks: " + ITEMS[k].n[0], nm(i) + " packt aus: " + ITEMS[k].n[1]], col(i))
			else: give(i, 5 * m); cap([nm(i) + "'s bag is full: +%d coins instead" % (5 * m), "Tasche voll, also +%d Münzen für " % (5 * m) + nm(i)], col(i))
			touch())
		"i":
			var k: String = got(i, "item", "")
			if k: beat(1.9, func() -> void: look([i], 13); pay(i, mini(K.coins[i], ITEMS[k].c)); K.items[i].append(k); fx("item", [i, k, 0]); cap([nm(i) + " buys: " + ITEMS[k].n[0], nm(i) + " kauft: " + ITEMS[k].n[1]], col(i)); snd("coin"); touch())
			else: beat(1.3, func() -> void: look([i], 13); cap(pair("%s leaves the junk stall with nothing", "%s nimmt nichts vom Krempelstand", [nm(i)]), col(i)))
		"o": if map.holes.has(n): beat(2.2, func() -> void: calm(); look([i], 15); snd("boost"); cap(names([i], map.d.get("hole", ["%s: down the mouse hole", "%s: ab ins Mauseloch"])), col(i)); K.pos[i] = map.holes[n]; fx("act", [i, "jump"]); touch())
		"e": beat(3.2, event.bind([i], m))
		"x":
			var o: int = got(i, "swap", 0)
			if o: beat(2.2, func() -> void:
				look([i, o], 14)
				if guarded(o): touch(); return
				var p: int = K.pos[i]; K.pos[i] = K.pos[o]; K.pos[o] = p; cap(pair("%s swaps places with %s", "%s tauscht mit %s den Platz", [nm(i), nm(o)]), col(i)); fx("act", [i, "jump"]); fx("act", [o, "jump"]); snd("boost"); touch())
			else: beat(1.3, func() -> void: look([i], 13); cap(pair("%s stays right here", "%s bleibt lieber hier", [nm(i)]), col(i)))
		"r": beat(1.4, func() -> void: look([i], 13); cap(pair("%s waits for the train", "%s wartet auf die Bahn", [nm(i)]), col(i)))
		"h": beat(1.9, func() -> void:
			calm(); look([i], 13)
			if not n in K.spec.hot: give(i, 7 * m); mood[i] = "cheer"; snd("coin"); cap([nm(i) + " is nice and warm: +%d coins" % (7 * m), nm(i) + " hat es schön warm: +%d Münzen" % (7 * m)], col(i))
			else:
				fx("act", [i, "jump"]); mood[i] = "scared"; snd("splash")
				if not guarded(i): give(i, -6 * m); cap([nm(i) + " burns both feet: -%d coins" % (6 * m), nm(i) + " verbrennt sich die Füße: -%d Münzen" % (6 * m)], col(i))
			touch())
	for d in duels: beat(2.9, duel.bind(d[0], d[1], m))

func finish() -> void:                    # after the last turn: what only this board has, and the games
	K.ph = "show"; K["turn"] = 0; K["next"] = 0; calm(); touch(); look_all(); mech_beats(2 if twist("double") else 1)
	if K.round == K.rounds - 3 and not K.twist:
		var l: int = order()[-1]; var t := TWISTS.keys(); t.remove_at(rng.randi() % t.size())
		beat(THINK[1], func() -> void:
			K.ph = "ask"; K["asked"] = [l]; said.clear(); touch(); look([l], 14)
			queue(l, {"kind": "twist", "q": ["You are last, so you decide: what happens in the last three rounds?", "Du bist Letzter, also entscheidest du: Was passiert in den letzten drei Runden?"], "o": t.map(func(k: String) -> Array: return [TWISTS[k].n[0] + ": " + TWISTS[k].d[0], TWISTS[k].n[1] + ": " + TWISTS[k].d[1]]), "v": t}), true)
		beat(.05, func() -> void: K.ph = "show"; K["asked"] = []; K["twist"] = got(l, "twist", TWISTS.keys()[rng.randi() % 4]); touch())
	beat(.05, throw_in)

func names(a: Array, t: Array) -> Array: var s := ", ".join(a.map(nm)); return [t[0] % s, t[1] % s]

func buying(i: int, c: Dictionary, cost: int) -> void:
	calm(); look([i], 11)
	if K.coins[i] < cost: return
	var k := -1
	for x in K.offer.size(): if K.offer[x].g == c.g: k = x
	if k < 0:                                 # somebody was faster
		if K.offer.is_empty(): refill()
		k = 0
	var got_: Dictionary = K.offer[k]; K.offer.remove_at(k); pay(i, cost); K.carts[i].append(got_); mood[i] = "cheer"; stat(i, "buy"); auto["buy"] = auto.get("buy", 0) + 1
	fx("cart", [i, got_.g]); cap([nm(i) + " gets " + game_name(got_)[0], nm(i) + " bekommt " + game_name(got_)[1]], col(i)); snd("win"); fx("burst", [map.pos(K.pos[i]) + Vector3.UP * 2, Color("#f2b134"), 26]); touch()

func duel(a: int, b: int, m: int) -> void:
	calm(); look([a, b], 12); var x: int = got(a, "duel", rng.randi() % 3); var y: int = got(b, "duel", rng.randi() % 3); var pot := mini(6 * m, maxi(3, mini(K.coins[a], K.coins[b])))
	fx("duel", [a, b, x, y]); var win := 0 if x == y else a if (x + 1) % 3 == y else b; snd("hit")
	if win == 0: cap(pair("%s against %s: a draw. Embarrassing.", "%s gegen %s: unentschieden. Peinlich.", [nm(a), nm(b)])); give(a, 1); give(b, 1)
	else:
		var lose := b if win == a else a; var d := -give(lose, -pot); give(win, maxi(3, d)); stat(win, "duel"); mood[win] = "cheer"; mood[lose] = "sad"; fx("act", [win, "punch"]); fx("act", [lose, "hurt"])
		cap([nm(win) + " beats " + nm(lose) + " and takes %d coins" % maxi(3, d), nm(win) + " schlägt " + nm(lose) + " und nimmt sich %d Münzen" % maxi(3, d)], col(win))
	touch()

func event(w: Array, m: int) -> void:
	calm(); var e: String = ["rain", "tax", "wind", "shake", "parcel", "paw", "cross", "machine"][rng.randi() % 8]; auto[e] = auto.get(e, 0) + 1; look_all(); fx("event", [e, w[0]]); snd("glitch")
	match e:
		"rain":
			for k in 7: var n := rng.randi() % map.nodes.size(); K.loose[n] = K.loose.get(n, 0) + 2 * m
			cap(["It is raining coins. Go and get them.", "Es regnet Münzen. Holt sie euch."])
		"tax":
			var r: int = foes(0, "hand")[0]; look([r], 24); cap([nm(r) + " is the richest and buys everyone a round", nm(r) + " hat am meisten und gibt eine Runde aus"], col(r))
			for i in ids: if i != r and K.coins[r] > 0: give(i, -give(r, -2 * m))
		"wind":
			cap(["Someone left the window open. Everyone back two fields.", "Da hat jemand das Fenster offen gelassen. Alle zwei Felder zurück."])
			for i in ids: walk[i] = {"path": [K.pos[i], map.nodes[K.pos[i]].b[0], map.nodes[map.nodes[K.pos[i]].b[0]].b[0]], "k": -.5, "n": 0}
		"shake":
			cap(["Someone bumped the table. Everyone is somewhere else now.", "Jemand ist an den Tisch gestoßen. Alle stehen woanders."]); fx("shake", [1.0]); var a := ids.map(func(i: int) -> int: return K.pos[i])
			for k in ids.size(): K.pos[ids[k]] = a[(k + 1) % a.size()]; fx("act", [ids[k], "jump"])
		"parcel":
			cap(["Post for everyone who has no gadget", "Post für alle, die keinen Krempel haben"]); for i in ids: if K.items[i].is_empty(): var k := draw_item(); K.items[i].append(k); fx("item", [i, k, 0])
		"paw":
			var c: int = K.pos[w[0]]; look_at_([map.pos(c)], 24); fx("paw", [c]); var hit := ids.filter(func(i: int) -> bool: return map.near(K.pos[i], c) <= 3)
			cap(names(hit, ["The cat wants to play: %s", "Die Katze will spielen: %s"])); for i in hit: if not guarded(i): give(i, -3 * m); mood[i] = "scared"
		"cross": Game.me.set_next("", Game.CROSS.keys()[rng.randi() % Game.CROSS.size()]); cap(["Loose contact! The next game gets crossed.", "Wackelkontakt! Das nächste Spiel wird gekreuzt."])
		"machine": move_shops(); look_shop(); cap(["The machine is bored and wanders off", "Dem Automaten ist langweilig. Er zieht weiter."])
	touch()

# ---------------------------------------------------------------- what only this board has
func next_spec() -> void:                 # known before anybody picks a card
	var m: Dictionary = map.d.mech
	match m.k:
		"train": if not K.spec.has("at"): K.spec = {"at": 0}
		"hob": var a := range(m.plates.size()); a.remove_at(rng.randi() % a.size()); K.spec = {"hot": a.map(func(k: int) -> int: return int(m.plates[k]))}
		"mower": K.spec = {"at": K.spec.get("at", int(m.at)), "go": rng.randi_range(3, 6), "path": []}
		"tide": K.spec = {"up": K.round % 2 == 0}

func mech_beats(m: int) -> void:
	var c: Dictionary = map.d.mech
	match c.k:
		"train":
			var a: int = [int(c.a), int(c.b)][K.spec.at]; var b: int = [int(c.b), int(c.a)][K.spec.at]
			beat(.05, func() -> void:
				var w := ids.filter(func(i: int) -> bool: return K.pos[i] == a); K.spec.at = 1 - K.spec.at; touch(); fx("train", [w]); snd("whistle")
				if w: beat(2.2, func() -> void:
					K.ph = "ride"; cap(names(w, ["All aboard! %s takes the train.", "Einsteigen! Mit der Bahn fährt: %s"])); look_at_([map.pos(a), map.pos(b)], 20); ride = {"w": w, "t": 0.0, "r": K.spec.at == 0}; for i in w: K.pos[i] = b
					touch()))
		"mower":
			beat(.4, func() -> void:
				var p := [K.spec.at]; for k in K.spec.go: p.append(map.nodes[p[-1]].b[0])
				var w := ids.filter(func(i: int) -> bool: return K.pos[i] in p); K.spec.path = p; K.spec.at = p[-1]; touch(); fx("mow", [p]); snd("buzz", .5); look_at_(p.map(func(n: int) -> Vector3: return map.pos(n)), 17)
				beat(1.9 if w else .9, func() -> void:
					for n in p: K.loose.erase(n); K.nana.erase(n)
					if w: cap(names(w, ["Free haircut for %s", "Gratis-Haarschnitt für %s"])); fx("shake", [.5]); snd("hit")
					for i in w: if not guarded(i): give(i, -5 * m); fx("act", [i, "hurt"]); mood[i] = "stun"
					touch()))
		"tide":
			if not K.spec.up: return
			var w := ids.filter(func(i: int) -> bool: return map.nodes[K.pos[i]].w == 1); if w.is_empty(): return
			beat(2.0, func() -> void:
				look(w, 17); snd("splash"); cap(names(w, ["Washed down the drain: %s", "Vom Wasser weggespült: %s"])); for i in w: K.pos[i] = int(c.to); mood[i] = "scared"; fx("act", [i, "jump"])
				touch())

# ---------------------------------------------------------------- 5. cartridges go into the console
func throw_in() -> void:
	K.ph = "show"
	var a := []
	var o := order(); o.reverse()
	for i in o: for k in plan[i].cart: a.append([i, k])
	K.idle += 1
	if K.idle > 4 and not a: beat(1.3, func() -> void: move_shops(); look_shop(); cap(["Nobody buys anything? The machine moves on.", "Keiner kauft was? Der Automat zieht weiter."]); snd("jump"); touch())
	if a:
		a = a.slice(0, 2); var c := a.map(func(x: Array) -> Dictionary: return K.carts[x[0]][x[1]]); auto["throw"] = auto.get("throw", 0) + a.size()
		beat(3.4, func() -> void:
			K.ph = "throw"; for k in a.size(): c[k].u = 1; if not a[k][0] in K.thrown: K.thrown.append(a[k][0]); mood[a[k][0]] = "cheer"
			K["in"] = a.map(func(x: Array) -> Array: return [x[0], K.carts[x[0]][x[1]].g, K.carts[x[0]][x[1]].x]); look_all(); snd("reload"); snd("gong"); touch()
			Game.me.set_next(c[0].g, c[1].x if c.size() > 1 else ""))
	elif twist("over") and Game.me._next_cross == "": Game.me.set_next("", Game.CROSS.keys()[rng.randi() % Game.CROSS.size()])
	beat(.9, func() -> void: calm(); look_all())

# ---------------------------------------------------------------- the end
func finale(gain: Dictionary) -> void:
	if K.twist == "over": for i in ids: K.coins[i] += gain[i]
	K.ph = "awards"; K["done"] = true; K["award"] = {}
	beat(2.4, func() -> void: look_all(); snd("gong"))
	var a := AWARDS.keys().filter(func(k: String) -> bool: return ids.any(func(i: int) -> bool: return ledger[i].get(k, 0) > 0))
	for n in mini(2 if K.rounds <= 6 else 3, a.size()):
		var k: String = a.pop_at(rng.randi() % a.size()); var w := ids.duplicate(); w.sort_custom(func(x: int, y: int) -> bool: var p: int = ledger[x].get(k, 0); var r: int = ledger[y].get(k, 0); return p > r or p == r and score(x) < score(y))
		beat(1.7, func() -> void: calm(); K.award = {"k": k, "id": 0}; look_all(); snd("buzz", .5); touch())
		beat(2.6, func() -> void: K.award = {"k": k, "id": w[0], "n": ledger[w[0]].get(k, 0)}; K.carts[w[0]].append({"g": "", "a": k, "x": "", "u": 1}); look([w[0]], 11); S.c[2] -= 1.7; S.c[1] += 1.2; mood[w[0]] = "cheer"; fx("cart", [w[0], ""]); fx("burst", [map.pos(K.pos[w[0]]) + Vector3.UP * 2, Color("#f2b134"), 30]); snd("win"); touch())
	beat(1.0, func() -> void: K.award = {}; calm(); look_all(); touch()); q.append_array(_new); _new = []

func rank() -> Array: return rank_by(score)

# ---------------------------------------------------------------- bots: imagine every card, take the nicest one
func worth(i: int, p: Array) -> float:
	if p.is_empty(): return 0
	var v := 0.0; var n: int = p[-1]; var g: bool = i in K.guard; var rich: bool = K.coins[i] >= price()
	v += {"c": 3.0, "t": 0.0 if g else -4.0, "g": 4.0, "i": 2.0 if K.items[i].size() < 2 else 0.0, "d": 1.5, "e": 1.0, "x": 4.0 if rich else 1.0, "o": 1.0, "r": 1.0, "h": 0.0}.get(map.type(n), 0.0)
	for x in p:
		if x in K.shops and rich: v += 25
		v += K.loose.get(x, 0) - (4 if K.nana.has(x) else 0)
	if K.spec.has("hot") and map.type(n) == "h": v += -6 if n in K.spec.hot else 7
	if K.spec.has("go"): var d := map.dist(n, K.spec.at); if d <= K.spec.go and map.nodes[n].w == 0: v -= 4
	if K.spec.get("up", false) and map.nodes[n].w == 1: v -= 5
	return v - to_shop(n) * (.5 if rich else .15) + rng.randf() * 8.0

func bot_answer(i: int, f: Dictionary) -> Variant:
	match f.kind:
		"card":
			if f.o.size() > 3 and not plan[i].has("thought"): plan[i]["thought"] = true; if rng.randf() < (.55 if K.items[i] else .0) or unused(i) and rng.randf() < .3: return 3
			var best := 0; var bv := -INF
			for k in 3: var p := path_of(i, k, 3 if plan[i].item == "spring" else 0, true); var v := worth(i, p) + float(K.pot[k]) / maxf(1, ids.size() * .7) + rng.randf() * 4; if v > bv: bv = v; best = k
			return best
		"way": var a := worth(i, [f.v[0]]) - to_shop(f.v[0]); var b := worth(i, [f.v[2]]) - to_shop(f.v[2]); return 0 if a > b else 2
		"bag":
			var o := []; for k in f.v.size(): if f.v[k] != "back" and not (f.v[k] == "remote" and K.coins[i] < price()) and not (f.v[k] == "cart" and rng.randf() < .4): o.append(k)
			return o[rng.randi() % o.size()] if o else f.v.size() - 1
		"foe": return 0 if rng.randf() < .7 else rng.randi() % (f.v.size() - 1)
		"cart": return 0 if not plan[i].cart or rng.randf() < .5 else f.v.size() - 1
		"shop", "shop2": return rng.randi() % (f.o.size() - 1)
		"item": return rng.randi() % f.o.size()
		"swap": return 0 if to_shop(K.pos[f.v[0]]) < to_shop(K.pos[i]) and K.coins[i] >= price() * .7 else 3 if f.o.size() > 3 else f.o.size() - 1
	return rng.randi() % f.o.size()

# ---------------------------------------------------------------- everyone: picture
func chip(i: int) -> String: return "%d▣  %d●" % [K.carts.get(i, []).size(), K.coins.get(i, 0)] if K.has("carts") else ""
func build() -> void:
	if not map: map = Map.read(K.id)
	scene = Scene.new(); scene.b = self; add_child(scene); scene.build()
	for i in ids: var f := Fig.of(i); f.position = S.p[i]; add_child(f); figs[i] = f; f.scale = Vector3.ONE * 1.12
	desk = Desk.new(); desk.b = self; add_child(desk)
func on_key(_n: String) -> void: if scene: scene.changed(); desk.changed()
func on_fx(n: String, a: Array) -> void:
	match n:
		"act": if figs.has(a[0]): figs[a[0]].act(a[1])
		"cap": desk.caption(a[0], a[1])
		_: scene.effect(n, a)
func view(dt: float) -> void:
	if not S.has("p") or not scene: return
	for i in figs:
		var f: Fig = figs[i]; var p: Vector3 = S.p.get(i, f.position); var o := f.position; f.position = o.lerp(p, 1 - exp(-26 * dt)); var d := (f.position - o) / maxf(dt, .001)
		f.vel = Vector3(d.x, 0, d.z).limit_length(6); f.air = p.y - map.pos(K.pos.get(i, 0)).y > .3; f.rotation.y = lerp_angle(f.rotation.y, S.f.get(i, 0.0), 1 - exp(-14 * dt)); f.mood = S.m.get(i, "")
		var many := ids.filter(func(x: int) -> bool: return K.pos.get(x, -1) == K.pos.get(i, -2)); f.scale = f.scale.lerp(Vector3.ONE * (1.12 if many.size() < 3 else .95 if many.size() < 5 else .76), 1 - exp(-5 * dt))
		if f.tag: f.tag.position.y = lerpf(f.tag.position.y, 2.35 + (.0 if many.size() < 3 else .55 * (many.find(i) % 3)), .1)
	scene.view(dt); desk.view(dt)
