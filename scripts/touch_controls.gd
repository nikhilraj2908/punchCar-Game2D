extends Control
## Responsive mobile touch controls:
## Virtual thumbstick on the left + hold-to-charge PUNCH button on the right,
## dynamically positioned inside DisplayServer.get_display_safe_area().

signal punch_state_changed(held: bool)
signal power_pressed

const JOYSTICK_RADIUS := 92.0
const KNOB_RADIUS := 38.0
const PUNCH_BTN_RADIUS := 114.0
const POWER_BTN_RADIUS := 52.0
const SAFE_PADDING := 24.0

var steer_vector := Vector2.ZERO
var punch_held := false
var charge_ratio := 0.0
var active_power := 0
var active_buff := 0
var buff_ratio := 0.0

var _joy_touch_id := -1
var _punch_touch_id := -1
var _joy_center := Vector2(150.0, 560.0)
var _joy_knob := Vector2(150.0, 560.0)
var _punch_center := Vector2(1130.0, 560.0)
var _power_center := Vector2(1038.0, 484.0)


func _ready() -> void:
	modulate = Color(1.0, 1.0, 1.0, 0.55)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_recalculate_layout)
	_recalculate_layout()


func _recalculate_layout() -> void:
	var vp_size := get_viewport_rect().size
	var screen_size := Vector2(DisplayServer.screen_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())

	var left_margin := SAFE_PADDING
	var right_margin := SAFE_PADDING
	var bottom_margin := SAFE_PADDING

	if screen_size.x > 0.0 and screen_size.y > 0.0 and safe.size.x > 0.0:
		var scale_x := vp_size.x / screen_size.x
		var scale_y := vp_size.y / screen_size.y
		left_margin = maxf(SAFE_PADDING, safe.position.x * scale_x + 18.0)
		right_margin = maxf(SAFE_PADDING, (screen_size.x - safe.end.x) * scale_x + 18.0)
		bottom_margin = maxf(SAFE_PADDING, (screen_size.y - safe.end.y) * scale_y + 18.0)

	_joy_center = Vector2(left_margin + JOYSTICK_RADIUS + 20.0, vp_size.y - bottom_margin - JOYSTICK_RADIUS - 14.0)
	if _joy_touch_id == -1:
		_joy_knob = _joy_center

	_punch_center = Vector2(vp_size.x - right_margin - PUNCH_BTN_RADIUS - 20.0, vp_size.y - bottom_margin - PUNCH_BTN_RADIUS - 20.0)
	_power_center = _punch_center + Vector2(-176.0, -142.0)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return

	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		if ev.pressed:
			_handle_touch_down(ev.index, ev.position)
		else:
			_handle_touch_up(ev.index)
	elif event is InputEventScreenDrag:
		var ev := event as InputEventScreenDrag
		_handle_touch_drag(ev.index, ev.position)


func _handle_touch_down(idx: int, pos: Vector2) -> void:
	var vp_width := get_viewport_rect().size.x
	if active_power != 0 and pos.distance_to(_power_center) <= POWER_BTN_RADIUS * 1.45:
		power_pressed.emit()
		queue_redraw()
	elif pos.distance_to(_punch_center) <= PUNCH_BTN_RADIUS * 1.45 and _punch_touch_id == -1:
		_punch_touch_id = idx
		punch_held = true
		punch_state_changed.emit(true)
		queue_redraw()
	elif pos.x < vp_width * 0.5 and _joy_touch_id == -1:
		_joy_touch_id = idx
		_update_joystick(pos)


func _handle_touch_drag(idx: int, pos: Vector2) -> void:
	if idx == _joy_touch_id:
		_update_joystick(pos)


func _handle_touch_up(idx: int) -> void:
	if idx == _joy_touch_id:
		_joy_touch_id = -1
		_joy_knob = _joy_center
		steer_vector = Vector2.ZERO
		queue_redraw()
	elif idx == _punch_touch_id:
		_punch_touch_id = -1
		punch_held = false
		punch_state_changed.emit(false)
		queue_redraw()


func _update_joystick(pos: Vector2) -> void:
	var delta := pos - _joy_center
	var dist := delta.length()
	if dist > JOYSTICK_RADIUS:
		delta = delta.normalized() * JOYSTICK_RADIUS
	_joy_knob = _joy_center + delta
	steer_vector = delta / JOYSTICK_RADIUS
	if steer_vector.length() < 0.12:
		steer_vector = Vector2.ZERO
	queue_redraw()


func reset_controls() -> void:
	_joy_touch_id = -1
	_punch_touch_id = -1
	_joy_knob = _joy_center
	steer_vector = Vector2.ZERO
	punch_held = false
	charge_ratio = 0.0
	active_power = 0
	active_buff = 0
	buff_ratio = 0.0
	queue_redraw()


func _draw() -> void:
	# Compact high-contrast touch controls, with original touch targets.
	var cyan := Color("#56eafe")
	var muted := Color("#2d6379")
	var navy := Color(0.025, 0.07, 0.12, 0.85)
	var font := preload("res://assets/visuals/ui/fonts/title.ttf")
	draw_circle(_joy_center, JOYSTICK_RADIUS + 6.0, Color(0.0, 0.02, 0.04, 0.45))
	draw_circle(_joy_center, JOYSTICK_RADIUS, navy)
	draw_arc(_joy_center, JOYSTICK_RADIUS, 0.0, TAU, 60, muted, 3.0, true)
	draw_arc(_joy_center, JOYSTICK_RADIUS - 7.0, 0.0, TAU, 60, Color(0.20, 0.58, 0.68, 0.42), 1.5, true)
	for i in range(4):
		var a := float(i) * PI * 0.5
		var d := Vector2.from_angle(a)
		draw_line(_joy_center + d * 68.0, _joy_center + d * 84.0, cyan, 3.0, true)
	draw_circle(_joy_knob, KNOB_RADIUS + 4.0, Color(0.0, 0.03, 0.06, 0.75))
	draw_circle(_joy_knob, KNOB_RADIUS, Color("#257b9b"))
	draw_circle(_joy_knob, KNOB_RADIUS - 4.0, Color("#12394e"))
	draw_arc(_joy_knob, KNOB_RADIUS - 2.0, 0, TAU, 48, cyan, 2.2, true)

	var charged := charge_ratio >= 0.85
	var btn_color := Color("#ffb83e") if charged else (Color("#f44862") if punch_held else Color("#ce2849"))
	draw_circle(_punch_center, PUNCH_BTN_RADIUS + 9.0, navy)
	draw_circle(_punch_center, PUNCH_BTN_RADIUS, btn_color.darkened(0.5))
	draw_circle(_punch_center, PUNCH_BTN_RADIUS - 5.0, btn_color)
	draw_arc(_punch_center, PUNCH_BTN_RADIUS - 6.0, -PI * 0.95, -PI * 0.05, 30, Color(1, 1, 1, 0.35), 3.0, true)
	draw_arc(_punch_center, PUNCH_BTN_RADIUS + 7.0, 0.0, TAU, 64, muted, 2.5, true)
	if charge_ratio > 0.02:
		draw_arc(_punch_center, PUNCH_BTN_RADIUS + 8.0, -PI * 0.5, -PI * 0.5 + TAU * charge_ratio, 48, Color("#ffe079") if charged else cyan, 5.5, true)
	var text_str := "MEGA!" if charged else "PUNCH"
	var text_size := font.get_string_size(text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 44)
	draw_string(font, _punch_center + Vector2(-text_size.x * 0.5, 14.0), text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color("#162029") if charged else Color.WHITE)

	# Dedicated Power button (1 power at a time, separate from permanent Punch)
	var pwr_label := PowerBox.label_for(active_power) if active_power != 0 else "PWR"
	var pwr_col := PowerBox.color_for(active_power).darkened(0.15) if active_power != 0 else Color(0.14, 0.19, 0.27, 0.72)
	var pwr_ring := PowerBox.color_for(active_power).lightened(0.25) if active_power != 0 else Color(0.28, 0.42, 0.52, 0.55)

	draw_circle(_power_center, POWER_BTN_RADIUS + 6.0, navy)
	draw_circle(_power_center, POWER_BTN_RADIUS, pwr_col)
	draw_arc(_power_center, POWER_BTN_RADIUS + 2.0, 0.0, TAU, 40, pwr_ring, 3.0, true)
	var pwr_size := font.get_string_size(pwr_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
	draw_string(font, _power_center + Vector2(-pwr_size.x * 0.5, 6.0), pwr_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE if active_power != 0 else Color(0.55, 0.65, 0.75))

	if active_buff != 0 and buff_ratio > 0.0:
		var buff_pos := _power_center + Vector2(0.0, -96.0)
		var buff_col := PowerBox.color_for(active_buff)
		draw_circle(buff_pos, 32.0, navy)
		draw_arc(buff_pos, 29.0, -PI * 0.5, -PI * 0.5 + TAU * buff_ratio, 36, buff_col, 5.0, true)
		var b_lbl := PowerBox.label_for(active_buff)
		var b_size := font.get_string_size(b_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		draw_string(font, buff_pos + Vector2(-b_size.x * 0.5, 5.0), b_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, buff_col)
