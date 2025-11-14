extends CharacterBody2D

class_name jasonblood

@export var move_speed: float = 100.0
@export var starting_direction: Vector2 = Vector2(0, 1)
@export var run_multiplier: float = 1.6   # kecepatan saat Shift

@onready var animation_tree: AnimationTree = $AnimationTree
@onready var anim_state: AnimationNodeStateMachinePlayback = animation_tree.get("parameters/playback")

var is_shooting := false  # biar cek 'not is_shooting' tidak error

func _ready():
	animation_tree.active = true
	update_animation_parameters(starting_direction.normalized())
	anim_state.travel("idle")

func _physics_process(_delta):
	var input_direction := Vector2(
		Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
		Input.get_action_strength("ui_down")  - Input.get_action_strength("ui_up")
	)

	# Hitung speed dulu
	var speed := move_speed
	if Input.is_action_pressed("run") and not is_shooting:
		speed *= run_multiplier

	# Gerak
	if input_direction.length() > 0.0:
		input_direction = input_direction.normalized()
		velocity = input_direction * speed
		update_animation_parameters(input_direction)
		anim_state.travel("walk")
	else:
		velocity = Vector2.ZERO
		anim_state.travel("idle")

	move_and_slide()

func update_animation_parameters(move_input: Vector2):
	animation_tree.set("parameters/walk/blend_position", move_input)
	animation_tree.set("parameters/idle/blend_position", move_input)
	animation_tree.set("parameters/gun/blend_position", move_input)  # ganti "gun" kalau namanya "shoot"
