extends CanvasLayer

@onready var ui_root: Control = $Control
@onready var btn_instagram: Button = $Control/Panel/VBoxContainer/Instagram
@onready var btn_youtube: Button = $Control/Panel/VBoxContainer/YGithub
@onready var btn_discord: Button = $Control/Panel/VBoxContainer/Facebook
@onready var btn_back: Button = $Control/Panel/VBoxContainer/Back
@onready var sfx: AudioStreamPlayer = get_node_or_null("Sfx") as AudioStreamPlayer

var normal_color := Color(1,1,1)
var select_color := Color(1,1,0)

@export var blink_steps: int = 6
@export var blink_interval: float = 0.06
var blink_colors: Array[Color] = [Color(1,1,0), Color(1,0,0), Color(1,1,1)]

var items: Array[Button] = []
var idx := 0
var locked := false

# === ADDED (tanpa ubah flow): simpan text asli dari Inspector ===
var _base_texts: Array[String] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_unhandled_input(true)

	# amanin full rect
	if ui_root:
		ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		ui_root.offset_left = 0
		ui_root.offset_top = 0
		ui_root.offset_right = 0
		ui_root.offset_bottom = 0

	items = [btn_instagram, btn_youtube, btn_discord, btn_back]

	# cache text asli dari Inspector (biar CAPS gak berubah karena b.name)
	_base_texts.clear()
	for b in items:
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.flat = true
		_base_texts.append(b.text)

	_update_visual()

func _unhandled_input(event: InputEvent) -> void:
	if locked or items.is_empty():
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

	# ESC / pause => balik (biar enak)
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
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
	if locked: return
	locked = true
	_beep()

	for step in range(blink_steps):
		var c: Color = blink_colors[step % blink_colors.size()]
		_apply_selected_color(c)
		await get_tree().create_timer(blink_interval).timeout

	_update_visual()

	match i:
		0:
			OS.shell_open("https://www.instagram.com/alathereonn_")
		1:
			OS.shell_open("https://github.com/alathereonn")
		2:
			OS.shell_open("https://discord.gg/kode_invite")
		3:
			_close()

	locked = false

func _apply_selected_color(c: Color) -> void:
	for j in range(items.size()):
		var b := items[j]
		var cc := (c if j == idx else normal_color)
		b.add_theme_color_override("font_color", cc)
		b.self_modulate = cc

func _close() -> void:
	# kalau dipanggil dari TitleScreen overlay, biasanya kamu set meta balik
	if has_meta("return_to_title") and is_instance_valid(get_meta("return_to_title")):
		queue_free()
		return

	queue_free()
