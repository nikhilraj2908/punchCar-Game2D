extends Control
class_name StartMenu
## Modular start menu overlay.

signal play_pressed

@onready var play_button: Button = $Card/VBox/PlayButton


func _ready() -> void:
	play_button.pressed.connect(func(): play_pressed.emit())
