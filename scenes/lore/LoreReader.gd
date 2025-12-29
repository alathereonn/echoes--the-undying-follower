extends CanvasLayer
class_name LoreReader

signal lore_closed

@onready var panel: Control = $Panel
@onready var lore_label: RichTextLabel = $Panel/LoreLabel
@onready var hint_label: Label = $Panel/HintLabel
@onready var backdrop: ColorRect = $Panel/Backdrop
@onready var sfx_open: AudioStreamPlayer = $SfxOpen

@export var interact_action: StringName = &"interact"

# anti auto-reopen (biar gak kebuka lagi gara-gara key masih kepencet)
@export var reopen_cooldown: float = 0.20
var _cooldown_left: float = 0.0

var _open := false


func _ready() -> void:
	add_to_group("lore_reader")

	# biar tetap bisa input & process meski game pause
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)
	set_process_unhandled_input(true)

	# layout full (aman untuk semua resolusi)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)

	lore_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	lore_label.offset_left = 32
	lore_label.offset_top = 32
	lore_label.offset_right = -32
	lore_label.offset_bottom = -72

	# richtext setting
	lore_label.bbcode_enabled = false
	lore_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	lore_label.scroll_active = true
	lore_label.fit_content = false

	# hint: cuma E
	hint_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint_label.offset_left = 16
	hint_label.offset_right = -16
	hint_label.offset_top = -52
	hint_label.offset_bottom = -16
	hint_label.text = "E : EXIT"

	panel.visible = false
	hide()


func open_text(text: String) -> void:
	if _cooldown_left > 0.0:
		print("DEBUG LORE: OPEN blocked (cooldown)")
		return
	if _open:
		return

	_open = true
	panel.visible = true
	show()
	
	if sfx_open and sfx_open.stream:
		sfx_open.play()

	lore_label.clear()
	lore_label.text = text
	lore_label.scroll_to_line(0)

	print("DEBUG LORE: OPEN -> paused")
	get_tree().paused = true


func close() -> void:
	if not _open:
		return

	_open = false
	panel.visible = false
	hide()

	get_tree().paused = false

	_cooldown_left = reopen_cooldown
	print("DEBUG LORE: CLOSE -> unpaused, cooldown =", _cooldown_left)

	emit_signal("lore_closed")


func is_open() -> bool:
	return _open


func _process(delta: float) -> void:
	if _cooldown_left > 0.0:
		_cooldown_left -= delta


func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return

	if event.is_action_pressed(interact_action):
		print("DEBUG LORE: interact pressed -> close")
		close()
		get_viewport().set_input_as_handled()
