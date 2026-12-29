class_name Cfg
# Settings, stored in the user folder.
static var d := {"name": "", "de": false, "vol": 0.8, "music": 0.5, "full": true, "sens": 1.0, "quality": 2, "last_ip": "", "look": {}, "off": []}
const FILE := "user://settings.json"

static func load_file() -> void:
	var x: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	if x is Dictionary: for k in d: if x.has(k) and typeof(x[k]) == typeof(d[k]): d[k] = x[k]
	d.quality = int(d.quality)
	L.de = d.de

static func save() -> void:
	d.de = L.de
	if Game.testing: return
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(d, "\t"))

# Graphics: 0 low, 1 medium, 2 high
static func gfx() -> void:
	var v: Viewport = Engine.get_main_loop().root; var q: int = clampi(d.quality, 0, 2)
	v.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]; v.scaling_3d_scale = [.65, .85, 1.0][q]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][q], true)
