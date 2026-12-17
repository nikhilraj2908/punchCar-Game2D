extends Control
class_name MatchSummary
## Modular post-match summary overlay.

signal replay_pressed
signal home_pressed

@onready var title_label: Label = $Card/VBox/TitleLabel
@onready var stats_label: Label = $Card/VBox/StatsLabel
@onready var replay_button: Button = $Card/VBox/ReplayButton
@onready var home_button: Button = $Card/VBox/HomeButton


func _ready() -> void:
	replay_button.pressed.connect(func(): replay_pressed.emit())
	home_button.pressed.connect(func(): home_pressed.emit())


func display(won: bool, placement: int, total: int, kos: int, elapsed: float) -> void:
	visible = true
	title_label.text = "CHAMPION!" if won else "ELIMINATED!"
	title_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2) if won else Color(1.0, 0.35, 0.38))
	var mins := int(elapsed) / 60
	var secs := int(elapsed) % 60
	stats_label.text = "Rank: #%d / %d\nKnockouts: %d\nTime Survived: %02d:%02d" % [placement, total, kos, mins, secs]
