extends Control
## "Play With Friends" setup screen (Ludo King style):
## Choose player name & car color, then Create a Room or Join with a Room Code.

signal back_pressed
signal entered_lobby

var _color_idx := 0

@onready var name_input: LineEdit = $Card/Margin/VBox/ProfileRow/NameInput
@onready var prev_color_btn: Button = $Card/Margin/VBox/ColorRow/PrevColorButton
@onready var color_swatch: ColorRect = $Card/Margin/VBox/ColorRow/ColorSwatch
@onready var color_label: Label = $Card/Margin/VBox/ColorRow/ColorNameLabel
@onready var next_color_btn: Button = $Card/Margin/VBox/ColorRow/NextColorButton

@onready var create_room_btn: Button = $Card/Margin/VBox/CreateRoomButton
@onready var room_code_input: LineEdit = $Card/Margin/VBox/JoinCard/JoinVBox/CodeInput
@onready var host_ip_input: LineEdit = $Card/Margin/VBox/JoinCard/JoinVBox/HostIpInput
@onready var join_room_btn: Button = $Card/Margin/VBox/JoinCard/JoinVBox/JoinRoomButton
@onready var status_label: Label = $Card/Margin/VBox/StatusLabel
@onready var back_btn: Button = $Card/Margin/VBox/BackButton


func _ready() -> void:
	name_input.text = RoomManager.local_name
	_color_idx = RoomManager.local_color_idx
	_update_color_ui()

	prev_color_btn.pressed.connect(_on_prev_color)
	next_color_btn.pressed.connect(_on_next_color)
	create_room_btn.pressed.connect(_on_create_room)
	join_room_btn.pressed.connect(_on_join_room)
	back_btn.pressed.connect(_on_back_pressed)

	RoomManager.room_joined.connect(_on_room_joined)
	RoomManager.room_error.connect(_on_room_error)


func reset_status() -> void:
	status_label.text = ""
	join_room_btn.disabled = false
	create_room_btn.disabled = false


func _on_prev_color() -> void:
	_color_idx = (_color_idx - 1 + RoomManager.CAR_COLORS.size()) % RoomManager.CAR_COLORS.size()
	_update_color_ui()


func _on_next_color() -> void:
	_color_idx = (_color_idx + 1) % RoomManager.CAR_COLORS.size()
	_update_color_ui()


func _update_color_ui() -> void:
	color_swatch.color = RoomManager.CAR_COLORS[_color_idx]
	color_label.text = RoomManager.CAR_COLOR_NAMES[_color_idx]


func _on_create_room() -> void:
	status_label.text = "Creating room..."
	RoomManager.create_room(name_input.text, _color_idx)


func _on_join_room() -> void:
	status_label.text = "Connecting to room..."
	join_room_btn.disabled = true
	var ok := RoomManager.join_room(
		room_code_input.text,
		host_ip_input.text,
		name_input.text,
		_color_idx
	)
	if not ok:
		join_room_btn.disabled = false


func _on_room_joined() -> void:
	reset_status()
	entered_lobby.emit()


func _on_room_error(msg: String) -> void:
	status_label.text = msg
	join_room_btn.disabled = false
	create_room_btn.disabled = false


func _on_back_pressed() -> void:
	RoomManager.leave_room()
	reset_status()
	back_pressed.emit()
