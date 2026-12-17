extends Control
## Home / Title screen powered by BattleSetup (Home, Garage, Settings)
## plus Play With Friends, Room Lobby, and How To Play overlays.

const MAIN_SCENE_PATH := "res://scenes/Main.tscn"

@onready var battle_setup: PunchBattleSetup = $BattleSetup
@onready var how_to_play_screen: Control = $HowToPlayScreen
@onready var friends_screen: Control = $PlayWithFriendsScreen
@onready var lobby_screen: Control = $RoomLobbyScreen


func _ready() -> void:
	how_to_play_screen.visible = false
	friends_screen.visible = false
	lobby_screen.visible = false

	battle_setup.battle_requested.connect(_on_battle_requested)
	battle_setup.friends_requested.connect(_on_friends_requested)
	battle_setup.how_to_play_requested.connect(_on_how_to_play_requested)

	how_to_play_screen.back_pressed.connect(_on_how_to_play_back)
	friends_screen.back_pressed.connect(_on_friends_back)
	friends_screen.entered_lobby.connect(_on_entered_lobby)
	lobby_screen.left_room.connect(_on_left_room)


func _on_battle_requested(selection: Dictionary) -> void:
	GameSettings.apply_battle_setup(selection)
	RoomManager.leave_room()
	get_tree().change_scene_to_file(MAIN_SCENE_PATH)


func _on_friends_requested(selection: Dictionary) -> void:
	GameSettings.apply_battle_setup(selection)
	Lan.local_selection = selection
	get_tree().change_scene_to_file("res://scenes/ui/LanMenu.tscn")


func _on_friends_back() -> void:
	friends_screen.visible = false


func _on_entered_lobby() -> void:
	friends_screen.visible = false
	lobby_screen.refresh_ui()
	lobby_screen.visible = true


func _on_left_room() -> void:
	lobby_screen.visible = false


func _on_how_to_play_requested() -> void:
	how_to_play_screen.visible = true


func _on_how_to_play_back() -> void:
	how_to_play_screen.visible = false
