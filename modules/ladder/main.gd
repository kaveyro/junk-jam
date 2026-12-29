extends Shooter
# Gun Ladder: every kill is one step up (with five or more toys the first steps take two). The frying pan steals a step from the other one.
const STEPS := ["cork", "smg", "corn", "rifle", "toast", "staple", "balloon", "straw", "duck", "plunger"]
var _lead := 0

func setup() -> void:
	base("ladder", STEPS.map(func(n: String) -> Dictionary: return {"guns": [SGuns.no(n), SGuns.no("pan")] if n != "plunger" else [SGuns.no(n)], "hp": 100}))
	again = 2.2; K["two"] = ids.size() >= 5; S["sec"] = {}; S["best"] = 0; S["half"] = {}
	for id in ids: spawn(id)

func rules(_dt: float) -> void:
	var d := {}
	for id in ids: if not pl[id].on: d[id] = ceili(pl[id].back - time)
	S["sec"] = d

func killed(id: int, by: int, gun: int) -> void:
	if by == id: return
	if gun == SGuns.no("pan"):
		if pl[id].kit > 0: set_kit(id, pl[id].kit - 1)
		fx("say", [["%s got panned!" % Game.me.nm(id), "%s kriegt die Pfanne!" % Game.me.nm(id)], Game.CREAM])
	if pl[by].kit >= STEPS.size() - 1:
		if gun == SGuns.no("plunger"): pl[by]["won"] = 1; over = true; fx("say", [["%s plunges the crown!" % Game.me.nm(by), "%s holt den Pümpel-Pokal!" % Game.me.nm(by)], Game.me.color(by)]); snd("win")
		return
	pl[by].hp = minf(pl[by].max, pl[by].hp + 35)
	if K.two and pl[by].kit < 6 and gun != SGuns.no("pan") and not S.half.has(by): S.half[by] = 1; return
	S.half.erase(by); set_kit(by, pl[by].kit + 1)
	if pl[by].kit > S.best:
		S.best = pl[by].kit
		if S.best == STEPS.size() - 1: fx("say", [["%s has the plunger!" % Game.me.nm(by), "%s hat den Pümpel!" % Game.me.nm(by)], Game.me.color(by)]); snd("whistle")

func rank() -> Array: return rank_by(func(i: int) -> Array: return [pl[i].get("won", 0), pl[i].kit, pl[i].k, -pl[i].d])
func chip(id: int) -> String: return str(S.p[id][5] + 1) if S.get("p", {}).has(id) else ""
func hud_text() -> Array:
	var i := pic.who if pic else 0; if not S.p.has(i): return []
	var k: int = S.p[i][5]; var l := "   %d/2" % int(S.half.has(i)) if K.two and k < 6 else ""
	return [[["Step %d of %d" % [k + 1, STEPS.size()] + l, "Stufe %d von %d" % [k + 1, STEPS.size()] + l], Game.me.color(i).lightened(.3)], [["Next: " + SGuns.T[STEPS[k + 1]].name[0], "Danach: " + SGuns.T[STEPS[k + 1]].name[1]] if k < STEPS.size() - 1 else ["One hit with the plunger wins!", "Ein Treffer mit dem Pümpel gewinnt!"], UI.CREAM]]
func goal(id: int, b: SBot) -> Dictionary:
	if kit(id).guns.size() == 1 and b.foe: return {"p": pl[b.foe].p, "run": true}
	return {}
