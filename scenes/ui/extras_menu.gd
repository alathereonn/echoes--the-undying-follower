extends CanvasLayer

# ===== helpers =====
func _n(path: String) -> Node:
	return get_node_or_null(path)

func _btn_by_name(name: String) -> Button:
	var found := find_children(name, "Button", true, false)
	if found.size() > 0:
		return found[0] as Button
	return null

func _strip_prefix(s: String) -> String:
	# bersihin kalau text sudah keburu ada prefix dari run sebelumnya
	while s.begins_with("> "):
		s = s.substr(2)
	while s.begins_with("  "):
		s = s.substr(2)
	return s

# ===== nodes =====
@onready var ui_root: Control = _n("Control") as Control

@onready var btn_instagram: Button = (_n("Control/Panel/VBoxContainer/Instagram") as Button)
@onready var btn_github: Button    = (_n("Control/Panel/VBoxContainer/Github") as Button)
@onready var btn_facebook: Button  = (_n("Control/Panel/VBoxContainer/Facebook") as Button)
@onready var btn_back: Button      = (_n("Control/Panel/VBoxContainer/Back") as Button)

@onready var sfx: AudioStreamPlayer = (_n("Sfx") as AudioStreamPlayer)

var normal_color := Color(1,1,1)
var select_color := Color(1,1,0)

@export var blink_steps: int = 6
@export var blink_interval: float = 0.06
var blink_colors: Array[Color] = [Color(1,1,0), Color(1,0,0), Color(1,1,1)]

var items: Array[Button] = []
var idx: int = 0
var locked: bool = false

# === ADDED: simpan text asli dari Inspector (biar CAPS gak berubah) ===
var _base_texts: Array[String] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(true)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

	# full rect (biar rapi kalau di-overlay)
	if ui_root:
		ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		ui_root.offset_left = 0
		ui_root.offset_top = 0
		ui_root.offset_right = 0
		ui_root.offset_bottom = 0

	# fallback by name (anti path beda)
	if btn_instagram == null: btn_instagram = _btn_by_name("Instagram")
	if btn_github == null:    btn_github    = _btn_by_name("Github")
	if btn_facebook == null:  btn_facebook  = _btn_by_name("Facebook")
	if btn_back == null:      btn_back      = _btn_by_name("Back")

	if btn_instagram == null or btn_github == null or btn_facebook == null or btn_back == null:
		push_error("ExtrasMenu: Button tidak ketemu. Pastikan namanya: Instagram, Github, Facebook, Back")
		return

	items = [btn_instagram, btn_github, btn_facebook, btn_back]
	idx = clampi(idx, 0, items.size() - 1)

	# === CACHE TEXT ASLI dari Inspector (sebelum _update_visual() nimpain) ===
	_base_texts.clear()
	for b in items:
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.flat = true
		_base_texts.append(_strip_prefix(b.text))

	_update_visual()

func _input(event: InputEvent) -> void:
	if locked or items.is_empty():
		return

	# NAV
	if event.is_action_pressed("ui_down"):
		get_viewport().set_input_as_handled()
		idx = (idx + 1) % items.size()
		_update_visual()
		return

	if event.is_action_pressed("ui_up"):
		get_viewport().set_input_as_handled()
		idx = (idx - 1 + items.size()) % items.size()
		_update_visual()
		return

	# ESC / pause JANGAN ngapa-ngapain (biar gak bug abu-abu)
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		return

	# ACCEPT
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("accept"):
		get_viewport().set_input_as_handled()
		await _confirm_and_activate(idx)
		return

func _update_visual() -> void:
	for i in range(items.size()):
		var b := items[i]

		# === FIX: pakai text asli (Inspector), bukan b.name ===
		var base := b.name
		if i < _base_texts.size() and _base_texts[i] != "":
			base = _base_texts[i]

		b.text = ("> " if i == idx else "  ") + base
		var c := (select_color if i == idx else normal_color)
		b.add_theme_color_override("font_color", c)
		b.self_modulate = c

func _beep() -> void:
	if sfx and sfx.stream:
		sfx.stop()
		sfx.play()

func _confirm_and_activate(i: int) -> void:
	if locked:
		return
	locked = true
	_beep()

	for step in range(blink_steps):
		var c: Color = blink_colors[step % blink_colors.size()]
		_apply_selected_color(c)
		await get_tree().create_timer(blink_interval, true).timeout

	_update_visual()

	match i:
		0:
			OS.shell_open("https://www.instagram.com/alathereonn_")
		1:
			OS.shell_open("https://github.com/alathereonn") # ganti ini
		2:
			OS.shell_open("https://www.facebook.com/share/1G7PGJwgMg/")
		3:
			await Transition.transition_to("res://scenes/ui/title_screen.tscn")

	locked = false

func _apply_selected_color(c: Color) -> void:
	for j in range(items.size()):
		var b := items[j]
		var cc := (c if j == idx else normal_color)
		b.add_theme_color_override("font_color", cc)
		b.self_modulate = cc

func _close() -> void:
	queue_free()
