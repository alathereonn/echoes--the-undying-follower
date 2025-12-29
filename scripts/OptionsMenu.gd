extends Control

# ---------- helpers ----------
func _pick(paths: Array[String]) -> Node:
	for p in paths:
		var n := get_node_or_null(p)
		if n != null:
			return n
	return null

func _set_text(n: Node, t: String) -> void:
	if n == null:
		return
	if n is Label:
		(n as Label).text = t
	elif n is Button:
		(n as Button).text = t

func _get_text(n: Node) -> String:
	if n == null:
		return ""
	if n is Label:
		return (n as Label).text
	if n is Button:
		return (n as Button).text
	return ""

func _set_color(n: Node, c: Color) -> void:
	if n == null:
		return
	if n is Label:
		(n as Label).add_theme_color_override("font_color", c)
	elif n is Button:
		(n as Button).add_theme_color_override("font_color", c)

	# kebal theme (Back pasti keliatan kuning)
	if n is Control:
		(n as Control).self_modulate = c

func _clear_color(n: Node) -> void:
	if n == null:
		return
	if n is Label:
		(n as Label).remove_theme_color_override("font_color")
	elif n is Button:
		(n as Button).remove_theme_color_override("font_color")
	if n is Control:
		(n as Control).self_modulate = Color(1, 1, 1)

func _strip_arrow(t: String) -> String:
	return t.replace("> ", "").strip_edges()


# ---------- RETURN TARGET (ADDED) ----------
const META_RETURN_SCENE: StringName = &"options_return_scene"


# ---------- nodes ----------
@onready var s_master: HSlider = _pick([
	"Panel/AudioContainer/AudioGrid/MasterSlider",
	"Panel/AudioContainer/MasterSlider"
]) as HSlider

@onready var s_music: HSlider = _pick([
	"Panel/AudioContainer/AudioGrid/MusicSlider",
	"Panel/AudioContainer/MusicSlider"
]) as HSlider

@onready var s_sfx: HSlider = _pick([
	"Panel/AudioContainer/AudioGrid/SfxSlider",
	"Panel/AudioContainer/SfxSlider"
]) as HSlider

@onready var l_master: Label = _pick(["Panel/AudioContainer/AudioGrid/MasterLabel"]) as Label
@onready var l_music: Label  = _pick(["Panel/AudioContainer/AudioGrid/MusicLabel"]) as Label
@onready var l_sfx: Label    = _pick(["Panel/AudioContainer/AudioGrid/SfxLabel"]) as Label

@onready var v_master: Label = _pick(["Panel/AudioContainer/AudioGrid/MasterValue"]) as Label
@onready var v_music: Label  = _pick(["Panel/AudioContainer/AudioGrid/MusicValue"]) as Label
@onready var v_sfx: Label    = _pick(["Panel/AudioContainer/AudioGrid/SfxValue"]) as Label

@onready var l_res: Label = _pick([
	"Panel/AudioContainer/DisplayGrid/ResolutionLabel",
	"Panel/AudioContainer/AudioGrid/DisplayGrid/ResolutionLabel"
]) as Label

@onready var v_res: Node = _pick([
	"Panel/AudioContainer/DisplayGrid/ResolutionValue",
	"Panel/AudioContainer/AudioGrid/DisplayGrid/ResolutionValue"
])

@onready var l_fs: Label = _pick([
	"Panel/AudioContainer/DisplayGrid/FullScreenLabel",
	"Panel/AudioContainer/AudioGrid/DisplayGrid/FullScreenLabel"
]) as Label

@onready var v_fs: Node = _pick([
	"Panel/AudioContainer/DisplayGrid/FullScreenValue",
	"Panel/AudioContainer/AudioGrid/DisplayGrid/FullScreenValue"
])

@onready var back_node: Node = _pick([
	"Panel/AudioContainer/Back",
	"Back"
])

@onready var confirm_sfx: AudioStreamPlayer = (get_node_or_null("Sfx") as AudioStreamPlayer)


# ---------- state ----------
var items: Array[String] = ["master", "music", "sfx", "res", "fs", "back"]
var idx: int = 0
var locked: bool = false

var normal_color := Color(1, 1, 1)
var select_color := Color(1, 1, 0)

@export var volume_step: float = 0.05
@export var blink_steps: int = 6
@export var blink_interval: float = 0.05
@export var confirm_delay: float = 0.05

var blink_colors: Array[Color] = [Color(1,1,0), Color(1,0,0), Color(1,1,1)]
var base_text: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(true)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

	# fallback kalau back_node ternyata null karena path beda
	if back_node == null:
		var found := find_children("Back", "", true, false)
		if found.size() > 0:
			back_node = found[0]

	# MATIIN UI DEFAULT NAV/FOKUS BIAR INPUT NGGAK KETELEN (INI KUNCI BACK BISA)
	_disable_ui_focus(s_master)
	_disable_ui_focus(s_music)
	_disable_ui_focus(s_sfx)
	_disable_ui_focus(v_res)
	_disable_ui_focus(v_fs)
	_disable_ui_focus(back_node)

	_cache_base_text()

	_setup_slider(s_master)
	_setup_slider(s_music)
	_setup_slider(s_sfx)

	# load values
	if s_master: s_master.value = float(Settings.master)
	if s_music:  s_music.value  = float(Settings.music)
	if s_sfx:    s_sfx.value    = float(Settings.sfx)

	# connect slider -> Settings
	if s_master:
		s_master.value_changed.connect(func(v: float) -> void:
			Settings.set_master(v)
			_update_value_labels()
			_update_visual()
		)
	if s_music:
		s_music.value_changed.connect(func(v: float) -> void:
			Settings.set_music(v)
			_update_value_labels()
			_update_visual()
		)
	if s_sfx:
		s_sfx.value_changed.connect(func(v: float) -> void:
			Settings.set_sfx(v)
			_update_value_labels()
			_update_visual()
		)

	_update_value_labels()
	_update_display_labels()

	idx = clampi(idx, 0, items.size() - 1)
	_update_visual()


func _disable_ui_focus(n: Node) -> void:
	if n == null:
		return
	if n is Control:
		var c := n as Control
		c.focus_mode = Control.FOCUS_NONE
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if n is Button:
		var b := n as Button
		b.flat = true


func _cache_base_text() -> void:
	for n in [l_master, l_music, l_sfx, l_res, l_fs]:
		if n:
			base_text[n] = _strip_arrow(n.text)
	if back_node != null:
		base_text[back_node] = _strip_arrow(_get_text(back_node))


func _setup_slider(s: HSlider) -> void:
	if s == null:
		return
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.editable = true
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE


# ---------- INPUT ----------
func _input(event: InputEvent) -> void:
	if locked:
		return

	var down := event.is_action_pressed("ui_down") or event.is_action_pressed("menu_down")
	var up := event.is_action_pressed("ui_up") or event.is_action_pressed("menu_up")
	var right := event.is_action_pressed("ui_right") or event.is_action_pressed("menu_right")
	var left := event.is_action_pressed("ui_left") or event.is_action_pressed("menu_left")
	var accept := event.is_action_pressed("ui_accept") or event.is_action_pressed("accept")

	if down:
		idx = (idx + 1) % items.size()
		_update_visual()
		accept_event()
		return

	if up:
		idx = (idx - 1 + items.size()) % items.size()
		_update_visual()
		accept_event()
		return

	if right:
		_change_current(+1)
		accept_event()
		return

	if left:
		_change_current(-1)
		accept_event()
		return

	if accept:
		accept_event()
		await _confirm_current()
		return


func _change_current(dir: int) -> void:
	var cur: String = items[idx]

	match cur:
		"master":
			if s_master:
				s_master.value = clampf(s_master.value + volume_step * dir, 0.0, 1.0)
		"music":
			if s_music:
				s_music.value = clampf(s_music.value + volume_step * dir, 0.0, 1.0)
		"sfx":
			if s_sfx:
				s_sfx.value = clampf(s_sfx.value + volume_step * dir, 0.0, 1.0)

		"res":
			if bool(Settings.fullscreen):
				# kalau fullscreen ON, jangan ubah resolution index sama sekali
				return

			var n: int = Settings.RESOLUTIONS.size()
			if n > 0:
				var next_i: int = (int(Settings.resolution_index) + dir + n) % n
				Settings.set_resolution_index(next_i)

		"fs":
			Settings.set_fullscreen(not bool(Settings.fullscreen))

		"back":
			pass

	_update_value_labels()
	_update_display_labels()
	_update_visual()


func _confirm_current() -> void:
	locked = true

	if confirm_sfx and confirm_sfx.stream:
		confirm_sfx.stop()
		confirm_sfx.play()

	for step in range(blink_steps):
		var c: Color = blink_colors[step % blink_colors.size()]
		_apply_selected_color(c)
		await get_tree().create_timer(blink_interval).timeout

	if confirm_delay > 0.0:
		await get_tree().create_timer(confirm_delay).timeout

	var cur: String = items[idx]
	if cur == "res":
		_change_current(+1)
	elif cur == "fs":
		_change_current(+1)
	elif cur == "back":
		await _go_back() # <-- CHANGED (dulu hardcode title)
		locked = false
		return

	_update_visual()
	locked = false


# ---------- ADDED: go back to previous scene (or title if none) ----------
func _go_back() -> void:
	# kalau options dibuka dari PauseMenu sebagai overlay,
	# meta ini diisi PauseMenu: opt.set_meta("return_to_pause_menu", self)
	if has_meta("return_to_pause_menu"):
		# cukup tutup options, nanti PauseMenu muncul lagi (tree_exited)
		queue_free()
		return

	# fallback default: balik title
	await Transition.transition_to("res://scenes/ui/title_screen.tscn")



# ---------- updates ----------
func _update_value_labels() -> void:
	if v_master and s_master:
		v_master.text = str(roundi(s_master.value * 100.0)) + "%"
	if v_music and s_music:
		v_music.text = str(roundi(s_music.value * 100.0)) + "%"
	if v_sfx and s_sfx:
		v_sfx.text = str(roundi(s_sfx.value * 100.0)) + "%"


func _update_display_labels() -> void:
	if v_res:
		if bool(Settings.fullscreen):
			var screen := DisplayServer.window_get_current_screen()
			var r: Vector2i = DisplayServer.screen_get_size(screen)
			_set_text(v_res, str(r.x) + "x" + str(r.y))
		else:
			var i: int = clampi(int(Settings.resolution_index), 0, Settings.RESOLUTIONS.size() - 1)
			var r2: Vector2i = Settings.RESOLUTIONS[i]
			_set_text(v_res, str(r2.x) + "x" + str(r2.y))

	if v_fs:
		_set_text(v_fs, "ON" if bool(Settings.fullscreen) else "OFF")

# ---------- visuals ----------
func _reset_any(n: Node) -> void:
	if n == null:
		return
	_clear_color(n)
	if base_text.has(n):
		_set_text(n, str(base_text[n]))


func _update_visual() -> void:
	for n in [l_master, l_music, l_sfx, l_res, l_fs, back_node]:
		_reset_any(n)

	for n in [v_master, v_music, v_sfx, v_res, v_fs]:
		if n != null:
			_clear_color(n)

	if s_master: s_master.self_modulate = normal_color
	if s_music:  s_music.self_modulate = normal_color
	if s_sfx:    s_sfx.self_modulate = normal_color

	var cur: String = items[idx]
	match cur:
		"master":
			_mark_row(l_master, v_master, s_master)
		"music":
			_mark_row(l_music, v_music, s_music)
		"sfx":
			_mark_row(l_sfx, v_sfx, s_sfx)
		"res":
			_mark_pair(l_res, v_res)
		"fs":
			_mark_pair(l_fs, v_fs)
		"back":
			_mark_back(select_color)


func _apply_selected_color(c: Color) -> void:
	var cur: String = items[idx]
	match cur:
		"master":
			_mark_row(l_master, v_master, s_master, c)
		"music":
			_mark_row(l_music, v_music, s_music, c)
		"sfx":
			_mark_row(l_sfx, v_sfx, s_sfx, c)
		"res":
			_mark_pair(l_res, v_res, c)
		"fs":
			_mark_pair(l_fs, v_fs, c)
		"back":
			_mark_back(c)


func _mark_row(lab: Label, val: Label, slider: HSlider, c: Color = select_color) -> void:
	if lab:
		_set_color(lab, c)
		lab.text = "> " + str(base_text.get(lab, _strip_arrow(lab.text)))
	if val:
		_set_color(val, c)
	if slider:
		slider.self_modulate = c


func _mark_pair(lab: Label, val_node: Node, c: Color = select_color) -> void:
	if lab:
		_set_color(lab, c)
		lab.text = "> " + str(base_text.get(lab, _strip_arrow(lab.text)))
	if val_node:
		_set_color(val_node, c)


func _mark_back(c: Color) -> void:
	if back_node == null:
		return
	_set_color(back_node, c)
	var t := str(base_text.get(back_node, _strip_arrow(_get_text(back_node))))
	_set_text(back_node, "> " + t)
