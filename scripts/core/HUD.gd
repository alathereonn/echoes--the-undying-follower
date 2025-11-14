# HUD.gd
extends CanvasLayer
@onready var hp_bar = $HP
@onready var sanity_bar = $Sanity
func _ready():
	GameState.connect("hint", Callable(self, "_on_hint"))
func _process(_d):
	hp_bar.value = GameState.hp
	sanity_bar.value = GameState.sanity
func _on_hint(text):
	$HintLabel.text = text
	$HintLabel.show(); $HintTimer.start()
