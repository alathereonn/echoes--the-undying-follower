extends Area2D
class_name ExitDoor

@export var required_keys: int = 3
@export_file("*.tscn") var win_scene_path: String = "res://scenes/ui/escape_end.tscn"

@export var need_key_message: String = "It won’t open. Not without the keys to escape the hell."
@export var ready_message: String = "The door remembers you. It lets you go."

@export var interact_radius: float = 72.0

# optional: bikin Marker2D anak pintu namanya InteractPoint
@onready var interact_point: Node2D = get_node_or_null("InteractPoint")

var _await_release: bool = false
var _pending_win: bool = false


func _process(_delta: float) -> void:
	# ====== GATE GLOBAL MESSAGEBOX ======
	var box := get_tree().get_first_node_in_group("message_box") as MessageBox
	if box != null and (box.is_open() or box.is_interact_blocked()):
		return

	# ====== GATE LOKAL PINTU: tunggu tombol dilepas ======
	if _await_release:
		if not Input.is_action_pressed("interact"):
			_await_release = false
		return

	if Input.is_action_just_pressed("interact"):
		_try_interact()


func _try_interact() -> void:
	var box := get_tree().get_first_node_in_group("message_box") as MessageBox
	if box == null:
		print("[EXITDOOR] MessageBox tidak ditemukan (group 'message_box')")
		return

	if box.is_open():
		return

	var player := _find_player_anywhere()
	if player == null:
		print("[EXITDOOR] Player (jasonblood) tidak ditemukan")
		return

	var p := interact_point.global_position if interact_point else global_position
	var d := p.distance_to(player.global_position)
	if d > interact_radius:
		return

	_await_release = true

	if player.keys < required_keys:
		_pending_win = false
		var txt := "%s (%d/%d)" % [need_key_message, player.keys, required_keys]

		# ✅ pakai SFX khusus pintu gagal
		box.open(txt, MessageBox.SfxType.DOOR_FAIL)

		box.closed.connect(func():
			pass
		, CONNECT_ONE_SHOT)
		return

	# keys cukup → buka message "lengkap", saat ditutup langsung pindah scene
	_pending_win = true
	var ok := "%s (%d/%d)" % [ready_message, player.keys, required_keys]

	# ✅ pakai SFX khusus pintu sukses
	box.open(ok, MessageBox.SfxType.DOOR_OK)

	box.closed.connect(func():
		if _pending_win:
			_pending_win = false
			get_tree().paused = false

			if win_scene_path != "":
				# ✅ autoload kamu namanya "Transition"
				if Engine.has_singleton("Transition"):
					Transition.transition_to(win_scene_path, 0.22, 0.22)
				else:
					get_tree().change_scene_to_file(win_scene_path)
			else:
				push_warning("ExitDoor: win_scene_path kosong!")
	, CONNECT_ONE_SHOT)


func _find_player_anywhere() -> jasonblood:
	var gp := get_tree().get_first_node_in_group("player") as jasonblood
	if gp != null:
		return gp
	return _find_player_recursive(get_tree().current_scene)

func _find_player_recursive(root: Node) -> jasonblood:
	if root is jasonblood:
		return root
	for c in root.get_children():
		var r := _find_player_recursive(c)
		if r != null:
			return r
	return null
