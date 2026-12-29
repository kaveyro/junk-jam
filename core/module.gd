class_name Module extends Node3D
# One cartridge. The host runs setup() and tick(); every computer runs build() and view() and only looks at K and S.
# A module knows the core and its kit, never another module. It never hands out coins, it only says who placed where.
var info := {}
var ids: Array = []              # seats that play
var team := {}                   # seat -> 0 or 1 in team games
var K := {}                      # rarely changes, sent reliably after touch()
var S := {}                      # changes all the time, sent 30 times a second
var knob := {}                   # what a crossing turns: grav, fric, speed, size, dark
var time := 0.0
var limit := 90.0
var over := false
var phased := false               # the module ends itself, limit only drives the clock
var rng := RandomNumberGenerator.new()
var cam: Camera3D
var _shake := 0.0
var _home := Transform3D()

# --- for the module to fill in ---
func setup() -> void: pass                               # host: fill K and S
func build() -> void: pass                               # everyone: figures, floor, camera
func tick(_dt: float) -> void: pass                      # host: 60 times a second
func view(_dt: float) -> void: pass                      # everyone: move the picture to S
func bot(_id: int, _p: Pad, _dt: float) -> void: pass    # host: press buttons for a bot
func rank() -> Array: return [ids]                       # host: groups of seats, best first
func chip(_id: int) -> String: return ""                 # short text next to a name (points, lives)
func on_fx(_n: String, _a: Array) -> void: pass
func on_answer(_id: int, _v: Variant) -> void: pass
func bot_answer(_id: int, form: Dictionary) -> Variant: return rng.randi() % maxi(1, form.get("o", [0]).size())
func on_key(_n: String) -> void: pass                    # everyone: K changed

# --- helpers ---
func kn(n: String, normal := 1.0) -> float: return knob.get(n, normal)
func pad(id: int) -> Pad: return Game.me.pad(id)
func touch() -> void: Game.me.send_keep()
func fx(n: String, a := []) -> void: Game.me.send_fx(n, a)
func snd(n: String, pitch := 1.0) -> void: fx("snd", [n, pitch])
func ask(id: int, form: Dictionary) -> void: Game.me.ask(id, form)
func asked(id: int) -> bool: return Game.me.forms.has(id)
func left() -> float: return maxf(0, limit - time)

func rank_by(val: Callable) -> Array:                    # highest value first, equal values share a place
	var g := {}
	for i in ids: g.get_or_add(val.call(i), []).append(i)
	var k := g.keys(); k.sort(); k.reverse()
	return k.map(func(x: Variant) -> Array: return g[x])

func rank_teams(a: float, b: float) -> Array:
	var t := [[], []]
	for i in ids: t[team[i]].append(i)
	if is_equal_approx(a, b): return [t[0] + t[1]]
	return [t[0], t[1]] if a > b else [t[1], t[0]]

static var skip_fx := false                              # tests fast-forward without a heap of bursts
func do_fx(n: String, a: Array) -> void:                 # common effects, everything else goes to the module
	if skip_fx and n in ["snd", "shake", "burst", "boom", "say", "at"]: return
	if n == "act" and a.size() > 1 and a[1] is String and a[1] in ["hurt", "break"] and a[0] is int: Game.me.buzz(a[0], 180 if a[1] == "hurt" else 320)
	match n:
		"snd": Sfx.play(a[0], a[1])
		"shake": _shake = maxf(_shake, a[0])
		"burst": FX.burst(self, a[0], a[1], a[2] if a.size() > 2 else 14)
		"boom": FX.boom(self, a[0], a[1] if a.size() > 1 else 2.0); _shake = maxf(_shake, .5); Sfx.play("boom")
		"say": Game.me.hud.pop(a[0], a[1] if a.size() > 1 else Game.CREAM)
		"at": FX.word(self, a[0], a[1], a[2] if a.size() > 2 else Color.WHITE)
		_: on_fx(n, a)

func sync(have: Dictionary, want: Array, make: Callable) -> void:       # keep one node per entry [key, …] of a list
	var on := {}
	for w in want: on[w[0]] = 1; if not have.has(w[0]): have[w[0]] = make.call(w)
	for k in have.keys(): if not on.has(k): have[k].queue_free(); have.erase(k)

func camera(from: Vector3, to: Vector3, fov := 40.0) -> void:
	if not cam: cam = Camera3D.new(); add_child(cam)
	cam.fov = fov; cam.position = from; cam.look_at_from_position(from, to); cam.current = true; _home = cam.transform

func shake_view(dt: float) -> void:
	if not cam or _home == Transform3D(): return
	_shake = maxf(0, _shake - dt * 1.8)
	var s := _shake * _shake
	cam.transform = _home.translated_local(Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * s * 1.2)
