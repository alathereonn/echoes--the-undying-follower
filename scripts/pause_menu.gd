extends CanvasLayer

# --- drag dari inspector: res://scenes/ui/option_menu.tscn
@export var option_menu_scene: PackedScene

# ===== safe getter =====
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

# ===== nodes (sesuai tree kamu) =====
@onready var ui_root: Control = $Control
@onready var pause_panel: Control = $Control/Panel
var _opt_overlay: Node = null
@onready var btn_continue: Button = (_n("Control/Panel/VBoxContainer/Continue") as Button)
@onready var btn_options: Button  = (_n("Control/Panel/VBoxContainer/Options") as Button)
@onready var btn_home: Button     = (_n("Control/Panel/VBoxContainer/Main Menu") as Button)
@onready var sfx: AudioStreamPlayer = (_n("Sfx") as AudioStreamPlayer)

var normal_color := Color(1, 1, 1)
var select_color := Color(1, 1, 0)

@export var blink_steps: int = 6
@export var blink_interval: float = 0.06
var blink_colors: Array[Color] = [Color(1,1,0), Color(1,0,0), Color(1,1,1)]

var items: Array[Button] = []
var idx: int = 0
var locked: bool = false

# === ADDED (tanpa ubah flow): simpan text asli dari Inspector ===
var _base_texts: Array[String] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_unhandled_input(true) # lebih aman daripada _input buat pause menu
	set_process_input(true)

	# fallback kalau path beda tapi namanya sama
	if btn_continue == null: btn_continue = _btn_by_name("Continue")
	if btn_options == null:  btn_options  = _btn_by_name("Options")
	if btn_home == null:     btn_home     = _btn_by_name("Main Menu")

	if btn_continue == null or btn_options == null or btn_home == null:
		push_error("PauseMenu: tombol tidak ketemu. Pastikan ada Button: Continue, Options, Main Menu")
		return

	items = [btn_continue, btn_options, btn_home]

	# pause game (menu tetap jalan karena ALWAYS)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

	# cache text asli dari Inspector (biar CAPS gak berubah karena b.name)
	_base_texts.clear()
	for b in items:
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.flat = true
		_base_texts.append(_strip_prefix(b.text))

	idx = clampi(idx, 0, items.size() - 1)
	_update_visual()

func _unhandled_input(event: InputEvent) -> void:
	if locked or items.is_empty():
		return

	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		return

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

	if event.is_action_pressed("ui_accept") or event.is_action_pressed("accept"):
		get_viewport().set_input_as_handled()
		_confirm_and_activate(idx)
		return

func _update_visual() -> void:
	for i in range(items.size()):
		var b := items[i]

		# pakai text asli (Inspector), bukan b.name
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

	# BLINK: timer harus process_always = true karena tree paused
	for step in range(blink_steps):
		var c: Color = blink_colors[step % blink_colors.size()]
		_apply_selected_color(c)
		await get_tree().create_timer(blink_interval, true).timeout

	# balikkan warna normal selection
	_update_visual()

	match i:
		0:
			_resume_game()
		1:
			_open_options()
		2:
			_to_main_menu()

	locked = false

func _apply_selected_color(c: Color) -> void:
	if items.is_empty():
		return
	for j in range(items.size()):
		var b := items[j]
		var cc := (c if j == idx else normal_color)
		b.add_theme_color_override("font_color", cc)
		b.self_modulate = cc

func _resume_game() -> void:
	get_tree().paused = false
	queue_free()

func _to_main_menu() -> void:
	# matiin input biar gak dobel
	set_process_input(false)

	# hilangin UI pause dulu (biar gak nyisa 1 frame)
	visible = false

	# unpause sebelum transisi (biar Transition bisa jalan normal)
	get_tree().paused = false

	# kasih 1 frame buat nge-render perubahan visible=false
	await get_tree().process_frame

	# PAKAI TRANSITION (ini yang bikin fade muncul)
	await Transition.transition_to("res://scenes/ui/title_screen.tscn")

func _open_options() -> void:
	if option_menu_scene == null:
		push_error("PauseMenu: option_menu_scene belum di-assign di Inspector!")
		return

	# hide panel tombol pause biar nggak numpuk
	pause_panel.visible = false
	set_process_input(false)

	var opt := option_menu_scene.instantiate()
	opt.process_mode = Node.PROCESS_MODE_ALWAYS

	# penting: biar Back di option menu tau ini dari PauseMenu
	opt.set_meta("return_to_pause_menu", self)

	# >>> INI KUNCI: add ke UI ROOT (Control full screen), BUKAN ke root scene / Node2D
	ui_root.add_child(opt)
	_opt_overlay = opt

	# paksa full rect biar layoutnya bener (nggak “kepotong”)
	if opt is Control:
		var c := opt as Control
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.offset_left = 0
		c.offset_top = 0
		c.offset_right = 0
		c.offset_bottom = 0
		c.position = Vector2.ZERO

	# ketika option menu ditutup (Back -> queue_free), balikin pause menu
	opt.tree_exited.connect(func() -> void:
		_opt_overlay = null
		pause_panel.visible = true
		set_process_input(true)
		_update_visual()
	)
