extends CharacterBody2D
@onready var sm := $StateMachine
var heat := {} # key:String "x_y" -> count
var target: Node2D

func log_player_cell(p: Vector2i) -> void:
	var k = "%d_%d" % [p.x, p.y]
	heat[k] = (heat.get(k, 0) + 1)

func next_patrol_point() -> Vector2:
	# pilih sel dengan count tertinggi tapi belum dikunjungi baru2 ini
	var best := null; var score := -1
	for k in heat.keys():
		if heat[k] > score:
			score = heat[k]; best = k
	if best:
		var parts = best.split("_")
		return Vector2(int(parts[0]), int(parts[1])) * 64.0 # tile size
	return global_position + Vector2(256,0)

func _physics_process(delta):
	sm.tick(delta)
	# contoh: tiap 1s, log posisi pemain dibulatkan ke grid
