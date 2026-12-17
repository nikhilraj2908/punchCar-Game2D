extends Node
## Stores player-selected Game Mode, Arena Theme, Car Skin, and Audio/Vibration settings.

enum GameMode { BLITZ_230, KILL_RACE_10, LAST_CAR_STANDING }
enum ArenaTheme { CLASSIC_ARENA, ICE_AGE, VOLCANO, NEON_CYBER }

const SAVE_PATH := "user://punch_ui_settings.cfg"

const CAR_SKINS := [
	preload("res://assets/cars/raptor.png"),
	preload("res://assets/cars/brute.png"),
	preload("res://assets/cars/fury.png"),
	preload("res://assets/cars/viper.png"),
	preload("res://assets/visuals/cars/05_wraith_violet.png"),
	preload("res://assets/visuals/cars/06_ion_pink.png"),
	preload("res://assets/visuals/cars/07_wraith_teal.png"),
	preload("res://assets/visuals/cars/08_brute_gold.png"),
]

const CAR_NAMES := [
	"Rally Raptor",
	"Brute Gold",
	"Red Fury",
	"Night Viper",
	"Wraith Violet",
	"Ion Pink",
	"Wraith Teal",
	"Brute Classic",
]

var game_mode: int = GameMode.BLITZ_230
var arena_theme: int = ArenaTheme.CLASSIC_ARENA
var selected_car_idx: int = 0
var music_volume: float = 0.75
var sfx_volume: float = 0.90
var vibration_enabled: bool = true


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	selected_car_idx = clampi(int(config.get_value("setup", "car_index", 0)), 0, CAR_SKINS.size() - 1)
	arena_theme = clampi(int(config.get_value("setup", "theme_index", 0)), 0, 3)
	game_mode = clampi(int(config.get_value("setup", "mode_index", 0)), 0, 2)
	music_volume = clampf(float(config.get_value("setup", "music", 0.75)), 0.0, 1.0)
	sfx_volume = clampf(float(config.get_value("setup", "sound_effects", 0.9)), 0.0, 1.0)
	vibration_enabled = bool(config.get_value("setup", "vibration", true))


func apply_battle_setup(selection: Dictionary) -> void:
	selected_car_idx = clampi(int(selection.get("car_index", 0)), 0, CAR_SKINS.size() - 1)
	arena_theme = clampi(int(selection.get("theme_index", 0)), 0, 3)
	game_mode = clampi(int(selection.get("mode_index", 0)), 0, 2)
	music_volume = clampf(float(selection.get("music", 0.75)), 0.0, 1.0)
	sfx_volume = clampf(float(selection.get("sound_effects", 0.9)), 0.0, 1.0)
	vibration_enabled = bool(selection.get("vibration", true))


func get_car_texture(idx: int) -> Texture2D:
	return CAR_SKINS[clampi(idx, 0, CAR_SKINS.size() - 1)]


func get_car_name(idx: int) -> String:
	return CAR_NAMES[clampi(idx, 0, CAR_NAMES.size() - 1)]
