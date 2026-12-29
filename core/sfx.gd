class_name Sfx
# Sounds and music. All files in sound/ were computed for this game, nothing is sampled.
static var lib := {}
static var pool: Array = []
static var mus: AudioStreamPlayer
static var cur := ""
static var low := 0.0            # a game may turn the music down (decibels), the next tune is loud again
static var i := 0

static func start(to: Node) -> void:
	for n in 14: var p := AudioStreamPlayer.new(); to.add_child(p); pool.append(p)
	mus = AudioStreamPlayer.new(); to.add_child(mus)
	volume()

static func volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(.0001, Cfg.d.vol)))
	if mus: mus.volume_db = linear_to_db(maxf(.0001, Cfg.d.music)) - 4 + low

static func duck(db: float, dt: float) -> void:      # call every picture while it should be quieter
	if low != db and mus: low = move_toward(low, db, dt * 14); volume()

static func snd(n: String) -> AudioStream:
	if not lib.has(n):
		lib[n] = null
		for e in ["wav", "ogg"]: if ResourceLoader.exists("res://sound/%s.%s" % [n, e]): lib[n] = load("res://sound/%s.%s" % [n, e])
	return lib[n]

const SPOKEN := {"ouch": 3, "yay": 3, "hup": 3, "laugh": 2, "fall": 2, "blab": 4}      # little toy voices: one of several is picked

static func say(n: String, who: int, vol := -4.0) -> void: play(n, .8 + fposmod(who * .37, .75), vol)      # everybody has an own pitch

static func play(n: String, pitch := 1.0, vol := 0.0) -> void:
	if SPOKEN.has(n): n += str(randi() % SPOKEN[n] + 1)
	var s := snd(n)
	if s == null or Game.testing or pool.is_empty(): return
	i = (i + 1) % pool.size(); var p: AudioStreamPlayer = pool[i]
	p.stream = s; p.pitch_scale = clampf(pitch * randf_range(.96, 1.04), .3, 3); p.volume_db = vol; p.play()

const BY_GENRE := {"arena": ["play", "play2"], "fight": ["fight"], "shooter": ["tense"], "sport": ["sport"], "race": ["race", "play"], "quick": ["play2"], "brain": ["think"], "draw": ["doodle"], "bluff": ["sneak"], "board": ["board"]}

static func for_game(info: Dictionary) -> String:      # a cartridge may ask for a tune, otherwise the genre decides
	var m: String = info.get("music", "")
	if m and not m in ["play", "tense", "think"] and snd("m_" + m): return m
	var l: Array = BY_GENRE.get(info.get("genre", ""), ["play"]); return l[absi(str(info.get("id", "")).hash()) % l.size()]

static func music(n: String) -> void:
	if n == cur and low: low = 0; volume()
	if n == cur or Game.testing: return
	cur = n; low = 0; var s := snd("m_" + n)
	if s is AudioStreamOggVorbis: s.loop = true
	if s == null: return
	var old := mus; mus = AudioStreamPlayer.new(); old.get_parent().add_child(mus); mus.stream = s; volume(); mus.play()
	var t := old.create_tween(); t.tween_property(old, "volume_db", -50.0, .5); t.tween_callback(old.queue_free)
