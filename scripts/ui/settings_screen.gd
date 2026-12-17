extends Control
## Settings & Match Setup screen:
## Choose Game Mode (2:30 Blitz / 10-Kill Race / Last Car Standing),
## Arena Theme (Classic / Ice Age / Volcano / Neon Cyber), and Car Skin.

signal back_pressed
signal play_requested

var _selected_style: StyleBoxFlat
var _normal_style: StyleBoxFlat

@onready var mode_blitz_btn: Button = $Card/Margin/VBox/ModeRow/BlitzButton
@onready var mode_race_btn: Button = $Card/Margin/VBox/ModeRow/KillRaceButton
@onready var mode_lcs_btn: Button = $Card/Margin/VBox/ModeRow/LastStandingButton

@onready var theme_classic_btn: Button = $Card/Margin/VBox/ThemeRow/ClassicButton
@onready var theme_ice_btn: Button = $Card/Margin/VBox/ThemeRow/IceButton
@onready var theme_volcano_btn: Button = $Card/Margin/VBox/ThemeRow/VolcanoButton
@onready var theme_cyber_btn: Button = $Card/Margin/VBox/ThemeRow/CyberButton

@onready var prev_car_btn: Button = $Card/Margin/VBox/CarRow/PrevCarButton
@onready var car_preview: TextureRect = $Card/Margin/VBox/CarRow/CarPreview
@onready var car_name_label: Label = $Card/Margin/VBox/CarRow/CarNameLabel
@onready var next_car_btn: Button = $Card/Margin/VBox/CarRow/NextCarButton

@onready var back_btn: Button = $Card/Margin/VBox/BottomRow/BackButton
@onready var play_btn: Button = $Card/Margin/VBox/BottomRow/PlayButton


func _ready() -> void:
	_selected_style = StyleBoxFlat.new()
	_selected_style.bg_color = Color(0.06, 0.24, 0.36, 0.98)
	_selected_style.border_width_left = 3
	_selected_style.border_width_top = 3
	_selected_style.border_width_right = 3
	_selected_style.border_width_bottom = 4
	_selected_style.border_color = Color(0.35, 0.96, 1.0, 1.0)
	_selected_style.set_corner_radius_all(12)

	_normal_style = StyleBoxFlat.new()
	_normal_style.bg_color = Color(0.04, 0.08, 0.14, 0.92)
	_normal_style.border_width_left = 2
	_normal_style.border_width_top = 2
	_normal_style.border_width_right = 2
	_normal_style.border_width_bottom = 2
	_normal_style.border_color = Color(0.18, 0.35, 0.48, 0.65)
	_normal_style.set_corner_radius_all(12)

	mode_blitz_btn.pressed.connect(func(): _select_mode(GameSettings.GameMode.BLITZ_230))
	mode_race_btn.pressed.connect(func(): _select_mode(GameSettings.GameMode.KILL_RACE_10))
	mode_lcs_btn.pressed.connect(func(): _select_mode(GameSettings.GameMode.LAST_CAR_STANDING))

	theme_classic_btn.pressed.connect(func(): _select_theme(GameSettings.ArenaTheme.CLASSIC_ARENA))
	theme_ice_btn.pressed.connect(func(): _select_theme(GameSettings.ArenaTheme.ICE_AGE))
	theme_volcano_btn.pressed.connect(func(): _select_theme(GameSettings.ArenaTheme.VOLCANO))
	theme_cyber_btn.pressed.connect(func(): _select_theme(GameSettings.ArenaTheme.NEON_CYBER))

	prev_car_btn.pressed.connect(_on_prev_car)
	next_car_btn.pressed.connect(_on_next_car)
	back_btn.pressed.connect(func(): back_pressed.emit())
	play_btn.pressed.connect(func(): play_requested.emit())

	refresh_ui()


func refresh_ui() -> void:
	if not is_node_ready():
		return
	_apply_choice_style(mode_blitz_btn, GameSettings.game_mode == GameSettings.GameMode.BLITZ_230)
	_apply_choice_style(mode_race_btn, GameSettings.game_mode == GameSettings.GameMode.KILL_RACE_10)
	_apply_choice_style(mode_lcs_btn, GameSettings.game_mode == GameSettings.GameMode.LAST_CAR_STANDING)

	_apply_choice_style(theme_classic_btn, GameSettings.arena_theme == GameSettings.ArenaTheme.CLASSIC_ARENA)
	_apply_choice_style(theme_ice_btn, GameSettings.arena_theme == GameSettings.ArenaTheme.ICE_AGE)
	_apply_choice_style(theme_volcano_btn, GameSettings.arena_theme == GameSettings.ArenaTheme.VOLCANO)
	_apply_choice_style(theme_cyber_btn, GameSettings.arena_theme == GameSettings.ArenaTheme.NEON_CYBER)

	car_preview.texture = GameSettings.get_car_texture(GameSettings.selected_car_idx)
	car_name_label.text = GameSettings.get_car_name(GameSettings.selected_car_idx)


func _apply_choice_style(btn: Button, selected: bool) -> void:
	var style := _selected_style if selected else _normal_style
	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", style)
	btn.add_theme_stylebox_override("pressed", style)
	btn.add_theme_color_override("font_color", Color(0.42, 0.98, 1.0) if selected else Color(0.88, 0.93, 0.98))


func _select_mode(m: int) -> void:
	GameSettings.game_mode = m
	refresh_ui()


func _select_theme(t: int) -> void:
	GameSettings.arena_theme = t
	refresh_ui()


func _on_prev_car() -> void:
	var n := GameSettings.CAR_SKINS.size()
	GameSettings.selected_car_idx = (GameSettings.selected_car_idx - 1 + n) % n
	refresh_ui()


func _on_next_car() -> void:
	var n := GameSettings.CAR_SKINS.size()
	GameSettings.selected_car_idx = (GameSettings.selected_car_idx + 1) % n
	refresh_ui()
