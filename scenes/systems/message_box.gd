extends CanvasLayer
class_name MessageBox

signal closed

@export var interact_action: StringName = &"interact"
@export var pause_game: bool = true

@onready var root: Control = $Root
@onready var panel: Control = $Root/Panel
@onready var label: RichTextLabel = $Root/Panel/Label

# Kamu sekarang punya 3 player terpisah (sesuai scene tree screenshot)
@onready var sfx_pickup: AudioStreamPlayer = get_node_or_null("SfxPickup")
@onready var sfx_door_fail: AudioStreamPlayer = get_node_or_null("SfxDoorFail")
@onready var sfx_door_ok: AudioStreamPlayer = get_node_or_null("SfxDoorOk")
# optional kalau suatu saat kamu pakai default
@onready var sfx_default: AudioStreamPlayer = get_node_or_null("Sfx")

var _open := false

# blokir E sampai dilepas (anti loop pintu)
var _block_interact_until_release: bool = false

enum SfxType { DEFAULT, PICKUP, DOOR_FAIL, DOOR_OK }

func is_open() -> bool:
	return _open

func is_interact_blocked() -> bool:
	return _block_interact_until_release

func _ready() -> void:
	add_to_group("message_box")
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_unhandled_input(true)
	set_process(true)

	if root == null: push_error("MessageBox: node 'Root' tidak ditemukan. Nama harus Root")
	if panel == null: push_error("MessageBox: node 'Root/Panel' tidak ditemukan. Nama harus Panel")
	if label == null: push_error("MessageBox: node 'Root/Panel/Label' tidak ditemukan. Nama harus Label")

	if root:
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.offset_left = 0
		root.offset_top = 0
		root.offset_right = 0
		root.offset_bottom = 0
		root.visible = false

	if panel:
		panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		panel.offset_left = 40
		panel.offset_right = -40
		panel.offset_top = -160
		panel.offset_bottom = -40

	if label:
		label.set_anchors_preset(Control.PRESET_FULL_RECT)
		label.offset_left = 24
		label.offset_top = 18
		label.offset_right = -24
		label.offset_bottom = -18
		label.bbcode_enabled = false

	hide()

func _process(_delta: float) -> void:
	if _block_interact_until_release and not Input.is_action_pressed(interact_action):
		_block_interact_until_release = false

func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event.is_action_pressed(interact_action):
		close()
		_block_interact_until_release = true
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()

func _play_sfx(kind: int) -> void:
	var p: AudioStreamPlayer = null
	match kind:
		SfxType.PICKUP:
			p = sfx_pickup
		SfxType.DOOR_FAIL:
			p = sfx_door_fail
		SfxType.DOOR_OK:
			p = sfx_door_ok
		_:
			p = sfx_default

	if p and p.stream:
		p.play()

# ✅ kompatibel lama: open(text)
# ✅ baru: open(text, MessageBox.SfxType.DOOR_FAIL)
func open(text: String, sfx_type: int = SfxType.DEFAULT) -> void:
	if _open:
		return
	_open = true

	if label:
		label.text = text

	if root:
		root.visible = true
	show()

	_play_sfx(sfx_type)

	if pause_game:
		get_tree().paused = true

func close() -> void:
	if not _open:
		return
	_open = false

	if root:
		root.visible = false
	hide()

	if pause_game:
		get_tree().paused = false

	emit_signal("closed")
