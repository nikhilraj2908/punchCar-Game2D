extends Control
## Room Lobby screen (Ludo King style):
## Displays Room Code, Host LAN IP, 8 common-arena player slots, Bot-fill toggle, and Ready/Start.

signal left_room

@onready var room_code_label: Label = $Card/Margin/VBox/CodeBanner/CodeHBox/CodeVBox/RoomCodeLabel
@onready var ip_hint_label: Label = $Card/Margin/VBox/CodeBanner/CodeHBox/CodeVBox/IpHintLabel
@onready var copy_code_btn: Button = $Card/Margin/VBox/CodeBanner/CodeHBox/CopyButton
@onready var slots_vbox: VBoxContainer = $Card/Margin/VBox/SlotsScroll/SlotsVBox
@onready var fill_bots_toggle: CheckButton = $Card/Margin/VBox/FillBotsToggle
@onready var action_btn: Button = $Card/Margin/VBox/ActionButton
@onready var leave_btn: Button = $Card/Margin/VBox/LeaveButton


func _ready() -> void:
	copy_code_btn.pressed.connect(_on_copy_pressed)
	fill_bots_toggle.toggled.connect(_on_fill_bots_toggled)
	action_btn.pressed.connect(_on_action_pressed)
	leave_btn.pressed.connect(_on_leave_pressed)

	RoomManager.room_updated.connect(refresh_ui)
	RoomManager.room_error.connect(_on_room_error)
	refresh_ui()


func refresh_ui() -> void:
	if not is_node_ready():
		return

	room_code_label.text = "ROOM: %s" % RoomManager.room_code
	ip_hint_label.text = "LAN IP: %s (Port %d)" % [RoomManager.get_local_ip_hint(), RoomManager.DEFAULT_PORT]

	fill_bots_toggle.set_pressed_no_signal(RoomManager.fill_with_bots)
	fill_bots_toggle.disabled = not RoomManager.is_host

	if not RoomManager.in_room or multiplayer.multiplayer_peer == null:
		action_btn.text = "READY"
		action_btn.disabled = true
		_rebuild_slots()
		return

	if RoomManager.is_host:
		action_btn.text = "START MATCH"
		action_btn.disabled = (RoomManager.players.size() < 2 and not RoomManager.fill_with_bots)
	else:
		var my_id := multiplayer.get_unique_id()
		var am_ready := false
		for p in RoomManager.players:
			if int(p.get("peer_id", -1)) == my_id:
				am_ready = bool(p.get("ready", false))
				break
		action_btn.text = "NOT READY" if am_ready else "READY"
		action_btn.disabled = false

	_rebuild_slots()


func _rebuild_slots() -> void:
	for child in slots_vbox.get_children():
		child.queue_free()

	for slot_idx in RoomManager.MAX_PLAYERS:
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(0, 40)
		row.add_theme_constant_override("separation", 12)

		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(26, 26)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER

		var name_lbl := Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 18)

		var status_lbl := Label.new()
		status_lbl.add_theme_font_size_override("font_size", 15)

		if slot_idx < RoomManager.players.size():
			var p: Dictionary = RoomManager.players[slot_idx]
			var c_idx := clampi(int(p.get("color_idx", slot_idx)), 0, RoomManager.CAR_COLORS.size() - 1)
			swatch.color = RoomManager.CAR_COLORS[c_idx]
			var tag := " (HOST)" if bool(p.get("is_host", false)) else ""
			name_lbl.text = "%d. %s%s" % [slot_idx + 1, str(p.get("name", "Player")), tag]
			var is_ready := bool(p.get("ready", false))
			status_lbl.text = "READY" if is_ready else "WAITING"
			status_lbl.add_theme_color_override(
				"font_color",
				Color(0.35, 0.95, 0.55) if is_ready else Color(1.0, 0.8, 0.35)
			)
		elif RoomManager.fill_with_bots:
			swatch.color = RoomManager.CAR_COLORS[slot_idx % RoomManager.CAR_COLORS.size()].darkened(0.35)
			name_lbl.text = "%d. AI Bot (Auto-Fill)" % [slot_idx + 1]
			name_lbl.add_theme_color_override("font_color", Color(0.65, 0.72, 0.8))
			status_lbl.text = "BOT"
			status_lbl.add_theme_color_override("font_color", Color(0.55, 0.75, 0.9))
		else:
			swatch.color = Color(0.18, 0.22, 0.28, 0.8)
			name_lbl.text = "%d. Empty Slot" % [slot_idx + 1]
			name_lbl.add_theme_color_override("font_color", Color(0.45, 0.5, 0.58))
			status_lbl.text = "OPEN"
			status_lbl.add_theme_color_override("font_color", Color(0.45, 0.5, 0.58))

		row.add_child(swatch)
		row.add_child(name_lbl)
		row.add_child(status_lbl)
		slots_vbox.add_child(row)


func _on_copy_pressed() -> void:
	DisplayServer.clipboard_set(RoomManager.room_code)
	copy_code_btn.text = "COPIED!"
	get_tree().create_timer(1.5).timeout.connect(func():
		if is_instance_valid(copy_code_btn):
			copy_code_btn.text = "COPY"
	)


func _on_fill_bots_toggled(pressed: bool) -> void:
	RoomManager.set_fill_with_bots(pressed)


func _on_action_pressed() -> void:
	if RoomManager.is_host:
		RoomManager.request_start_match()
	else:
		RoomManager.toggle_ready()


func _on_leave_pressed() -> void:
	RoomManager.leave_room()
	left_room.emit()


func _on_room_error(_msg: String) -> void:
	if visible:
		left_room.emit()
