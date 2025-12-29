extends CanvasLayer
class_name EscapeEnd

@export_file("*.tscn") var title_scene_path: String = "res://scenes/ui/title_screen.tscn"
@export var trans_close_time: float = 0.22
@export var trans_open_time: float = 0.22

@export var delay_red_fade_in: float = 1.0
@export var red_fade_in_duration: float = 1.2
@export var delay_show_press_any_key: float = 5.0

@export var blink_interval: float = 0.35 # kuning <-> gelap

@onready var label_memento: Label = $Panel/Label
@onready var label_red: Label = $Panel/Label2
@onready var label_press: Label = $Panel/Label3
@onready var sfx: AudioStreamPlayer = $Sfx

var _can_continue := false
var _blink_timer := 0.0
var _blink_on := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(true)
	set_process(true)

	# state awal
	label_memento.visible = true
	label_memento.modulate.a = 1.0

	label_red.visible = true
	label_red.modulate.a = 0.0

	label_press.visible = true
	label_press.modulate.a = 0.0

	_can_continue = false
	_blink_timer = 0.0
	_blink_on = true

	# play sfx 28 detik (scene tetap jalan setelah selesai)
	if sfx and sfx.stream:
		sfx.play()

	# jalankan urutan
	_run_sequence()

func _run_sequence() -> void:
	# 0) memento muncul duluan + sfx sudah play di _ready()

	# 1) setelah 1 detik, teks merah fade in pelan
	await get_tree().create_timer(delay_red_fade_in).timeout
	_fade_label_to(label_red, 1.0, red_fade_in_duration)

	# 2) setelah total 5 detik, munculin “press any key”
	# (ini dari awal scene, bukan dari red fade in)
	var t := maxf(0.0, delay_show_press_any_key - delay_red_fade_in)
	await get_tree().create_timer(t).timeout
	label_press.modulate.a = 1.0
	_can_continue = true

func _fade_label_to(lbl: CanvasItem, target_alpha: float, duration: float) -> void:
	var tween := create_tween()
	tween.tween_property(lbl, "modulate:a", target_alpha, duration)

func _process(delta: float) -> void:
	# blink hanya setelah boleh continue dan label_press sudah muncul
	if not _can_continue:
		return

	_blink_timer += delta
	if _blink_timer >= blink_interval:
		_blink_timer = 0.0
		_blink_on = not _blink_on

		# kedap kedip: kuning -> gelap (bukan invisible)
		if _blink_on:
			label_press.modulate = Color(1, 1, 0, 1)  # kuning
		else:
			label_press.modulate = Color(0, 0, 0, 1)  # hitam

func _input(event: InputEvent) -> void:
	if not _can_continue:
		return

	# "Press any key": keyboard / gamepad
	# (mouse click tidak dihitung, tapi kalau mau bisa ditambah)
	if event is InputEventKey and event.pressed and not event.echo:
		_go_title()
	elif event is InputEventJoypadButton and event.pressed:
		_go_title()

func _go_title() -> void:
	# biar gak double input
	set_process_input(false)
	set_process_unhandled_input(false)
	set_process(false)

	# kalau sebelumnya ada pause dari scene lain, amanin
	get_tree().paused = false

	# autoload kamu bisa namanya "Transistion" atau "Transition"
	var tr := get_node_or_null("/root/Transistion")
	if tr == null:
		tr = get_node_or_null("/root/Transition")

	if tr != null and tr.has_method("transition_to"):
		await tr.call("transition_to", title_scene_path, trans_close_time, trans_open_time)
	else:
		get_tree().change_scene_to_file(title_scene_path)
