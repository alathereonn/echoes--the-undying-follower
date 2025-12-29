extends Node

const PATH := "user://settings.cfg"

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440)
]

# DISPLAY
var fullscreen: bool = true
var resolution_index: int = 3 # default 1920x1080

# AUDIO (0.0 - 1.0)
var master := 1.0
var music := 1.0
var sfx := 1.0

# anti “balik ke 1920” / anti race
var _apply_token: int = 0


func _ready() -> void:
	load_settings()
	apply_audio()
	apply_display()


# =========================
# AUDIO
# =========================
func apply_audio() -> void:
	_set_bus_volume("Master", master)
	_set_bus_volume("Music", music)
	_set_bus_volume("SFX", sfx)

func set_master(v: float) -> void:
	master = clampf(v, 0.0, 1.0)
	apply_audio()
	save_settings()

func set_music(v: float) -> void:
	music = clampf(v, 0.0, 1.0)
	apply_audio()
	save_settings()

func set_sfx(v: float) -> void:
	sfx = clampf(v, 0.0, 1.0)
	apply_audio()
	save_settings()

func _set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return

	if linear <= 0.0001:
		AudioServer.set_bus_mute(idx, true)
		AudioServer.set_bus_volume_db(idx, -80.0)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(linear))


# =========================
# DISPLAY (FIX)
# =========================
func set_fullscreen(v: bool) -> void:
	fullscreen = v
	apply_display()
	save_settings()

func set_resolution_index(i: int) -> void:
	if RESOLUTIONS.size() <= 0:
		return
	resolution_index = clampi(i, 0, RESOLUTIONS.size() - 1)
	apply_display()
	save_settings()

func apply_display() -> void:
	# token supaya apply lama nggak nge-override apply baru
	_apply_token += 1
	var token := _apply_token
	call_deferred("_apply_display_impl", token)

func _apply_display_impl(token: int) -> void:
	# tunggu 1 frame biar perubahan mode/OS settle
	await get_tree().process_frame
	if token != _apply_token:
		return

	var win := get_tree().root as Window
	if win == null:
		return

	if RESOLUTIONS.size() <= 0:
		return

	resolution_index = clampi(resolution_index, 0, RESOLUTIONS.size() - 1)
	var size: Vector2i = RESOLUTIONS[resolution_index]

	if fullscreen:
		# FULLSCREEN: ukuran window nggak relevan (OS/engine bakal pakai resolusi monitor)
		# pakai fullscreen biasa (borderless) biar stabil
		win.mode = Window.MODE_FULLSCREEN
		return

	# WINDOWED: ini yang sering “balik”, jadi set MODE dulu, baru set size setelah 1 frame lagi
	win.mode = Window.MODE_WINDOWED

	await get_tree().process_frame
	if token != _apply_token:
		return

	win.size = size
	_center_window(win, size)

	# kadang perlu “nendang” lagi sekali biar nggak ke-restore OS
	await get_tree().process_frame
	if token != _apply_token:
		return

	win.size = size
	_center_window(win, size)

func _center_window(win: Window, size: Vector2i) -> void:
	var screen := DisplayServer.window_get_current_screen()
	var screen_size: Vector2i = DisplayServer.screen_get_size(screen)
	win.position = (screen_size - size) / 2


# =========================
# SAVE / LOAD
# =========================
func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master)
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "sfx", sfx)

	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "resolution_index", resolution_index)

	cfg.save(PATH)

func load_settings() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(PATH)
	if err != OK:
		return

	master = float(cfg.get_value("audio", "master", master))
	music  = float(cfg.get_value("audio", "music", music))
	sfx    = float(cfg.get_value("audio", "sfx", sfx))

	fullscreen = bool(cfg.get_value("display", "fullscreen", fullscreen))
	resolution_index = int(cfg.get_value("display", "resolution_index", resolution_index))
