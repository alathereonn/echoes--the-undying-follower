extends CanvasLayer
# kalau root kamu ternyata bukan CanvasLayer, ganti jadi:
# extends Control

@export var hold_time: float = 7.0
@export var title_scene_path: String = "res://scenes/ui/title_screen.tscn"

@onready var ui_root: Control = $Control
@onready var sfx: AudioStreamPlayer = $Sfx

var _running := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	# biar cover full layar
	if ui_root:
		ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		ui_root.offset_left = 0
		ui_root.offset_top = 0
		ui_root.offset_right = 0
		ui_root.offset_bottom = 0

	_start()

func _start() -> void:
	if _running:
		return
	_running = true

	# pastikan game tidak dalam keadaan paused (biar transition aman)
	if get_tree():
		get_tree().paused = false

	# play sfx
	if sfx and sfx.stream:
		sfx.stop()
		sfx.play()

	# tunggu beberapa detik (timer tetap jalan walau paused -> true)
	await get_tree().create_timer(hold_time, true).timeout

	# stop sfx sebelum pindah
	if sfx:
		sfx.stop()

	# pindah ke title pakai Transition kalau ada
	if Engine.has_singleton("Transition"):
		# kalau Transition kamu autoload script biasa, ini tetap bisa dipanggil sebagai global
		await Transition.transition_to(title_scene_path)
	else:
		get_tree().change_scene_to_file(title_scene_path)

func _exit_tree() -> void:
	if sfx:
		sfx.stop()
