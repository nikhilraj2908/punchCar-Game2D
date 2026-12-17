extends CanvasLayer
## Coordinates HUD top bar, modular KillFeed, TouchControls, StartMenu, and MatchSummary.

signal start_requested
signal restart_requested
signal home_requested

var _player: Car = null

@onready var top_bar: Control = $TopBar
@onready var exit_button: Button = $TopBar/ExitButton
@onready var alive_label: Label = $TopBar/Panel/HBox/AliveLabel
@onready var timer_label: Label = $TopBar/Panel/HBox/TimerLabel
@onready var kills_label: Label = $TopBar/Panel/HBox/KillsLabel
@onready var sudden_death_label: Label = $TopBar/SuddenDeathLabel
@onready var kill_feed: KillFeed = $KillFeed
@onready var touch_controls: Control = $TouchControls
@onready var start_menu: StartMenu = $StartMenu
@onready var summary_menu: MatchSummary = $MatchSummary


func _ready() -> void:
	start_menu.play_pressed.connect(func(): start_requested.emit())
	summary_menu.replay_pressed.connect(func(): restart_requested.emit())
	summary_menu.home_pressed.connect(func(): home_requested.emit())
	exit_button.pressed.connect(func(): home_requested.emit())
	touch_controls.punch_state_changed.connect(_on_touch_punch_changed)
	touch_controls.power_pressed.connect(_on_touch_power_pressed)
	sudden_death_label.visible = false


func bind_player(car: Car) -> void:
	_player = car


func _process(_delta: float) -> void:
	if _player != null and is_instance_valid(_player) and touch_controls.visible:
		if touch_controls.steer_vector.length_squared() > 0.01:
			_player.steer_input = touch_controls.steer_vector
		elif Input.get_vector("move_left", "move_right", "move_up", "move_down").length_squared() <= 0.01:
			_player.steer_input = Vector2.ZERO
		touch_controls.charge_ratio = _player.charge_ratio
		touch_controls.active_power = _player.current_power
		touch_controls.active_buff = _player.active_power
		var max_dur := PowerBox.duration_for(_player.active_power) if _player.active_power != 0 else 1.0
		touch_controls.buff_ratio = clampf(_player.power_time_remaining / max_dur, 0.0, 1.0)
		touch_controls.queue_redraw()


func _on_touch_punch_changed(held: bool) -> void:
	if _player != null and is_instance_valid(_player):
		_player.punch_held = held


func _on_touch_power_pressed() -> void:
	if _player != null and is_instance_valid(_player):
		_player.use_power()


func show_menu() -> void:
	start_menu.visible = true
	summary_menu.visible = false
	top_bar.visible = false
	touch_controls.visible = false
	sudden_death_label.visible = false
	kill_feed.clear_all()


func start_match_ui(total_cars: int) -> void:
	start_menu.visible = false
	summary_menu.visible = false
	top_bar.visible = true
	touch_controls.visible = true
	touch_controls.reset_controls()
	sudden_death_label.visible = false
	kill_feed.clear_all()
	update_stats(total_cars, 0.0, 0, 0.0)


func update_stats(alive: int, elapsed: float, kos: int, _charge_pct: float) -> void:
	alive_label.text = "ALIVE: %d" % alive
	var mins := int(elapsed) / 60
	var secs := int(elapsed) % 60
	timer_label.text = "%02d:%02d" % [mins, secs]
	kills_label.text = "KOs: %d" % kos


func set_sudden_death(active: bool) -> void:
	sudden_death_label.visible = active


func add_feed_message(msg: String) -> void:
	kill_feed.add_message(msg)


func show_summary(won: bool, placement: int, total: int, kos: int, elapsed: float) -> void:
	touch_controls.visible = false
	summary_menu.display(won, placement, total, kos, elapsed)
