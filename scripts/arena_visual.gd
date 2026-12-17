extends Node2D
## Full-screen landscape arena graphics over the eight physics walls.
## Uses the 4 selectable arena themes from GameSettings.

const ARENAS := {
	GameSettings.ArenaTheme.CLASSIC_ARENA: preload("res://assets/arena/rooftop.jpg"),
	GameSettings.ArenaTheme.ICE_AGE: preload("res://assets/arena/glacier.jpg"),
	GameSettings.ArenaTheme.VOLCANO: preload("res://assets/arena/volcano.jpg"),
	GameSettings.ArenaTheme.NEON_CYBER: preload("res://assets/arena/cyber.jpg"),
}

const WORLD_SIZE := Vector2(2520, 1800)

@export_enum("Rooftop Rush", "Ice Glacier", "Volcano", "Neon Cyber") var arena_theme := 0:
	set(value):
		arena_theme = value
		GameSettings.arena_theme = value
		queue_redraw()


func _ready() -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-4000, -4000, 8000, 8000), Color("#080f19"))
	var art: Texture2D = ARENAS.get(GameSettings.arena_theme, ARENAS[GameSettings.ArenaTheme.CLASSIC_ARENA])
	draw_texture_rect(art, Rect2(-WORLD_SIZE * 0.5, WORLD_SIZE), false)
