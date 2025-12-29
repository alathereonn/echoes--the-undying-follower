extends VideoStreamPlayer

@export_file("*.tscn") var next_scene: String = "res://scenes/ui/title_screen.tscn"

func _ready() -> void:
	autoplay = true
	loop = false
	finished.connect(_on_video_finished)

func _on_video_finished() -> void:
	get_tree().change_scene_to_file(next_scene)
