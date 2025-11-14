extends Control

func _on_chapteri_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/game_scene.tscn")

func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/title_screen.tscn") # Replace with function body.
