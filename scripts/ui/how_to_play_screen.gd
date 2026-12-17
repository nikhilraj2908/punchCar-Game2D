extends Control
## Modular How To Play screen displaying controls, punch rules, and arena hazards.

signal back_pressed

@onready var back_button: Button = $Card/Margin/VBox/BackButton


func _ready() -> void:
	back_button.pressed.connect(func(): back_pressed.emit())
