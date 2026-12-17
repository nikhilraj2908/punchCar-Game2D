extends Control
class_name PunchBattleSetup
## A drop-in Control scene. Set demo_mode = false and listen to battle_requested / back_requested.
signal battle_requested(selection: Dictionary)
signal back_requested
signal friends_requested(selection: Dictionary)
signal how_to_play_requested

@export var demo_mode: bool = false
@export_enum("home", "garage") var start_screen: String = "home"
const ARENAS := [
	{"id":"rooftop", "name":"ROOFTOP RUSH", "desc":"City rooftop • Street combat", "color":"#ffb455"},
	{"id":"glacier", "name":"ICE GLACIER", "desc":"Glacial shelf • Frosted surface", "color":"#65d8ff"},
	{"id":"volcano", "name":"VOLCANO", "desc":"Magma caldera • Molten edges", "color":"#ff7049"},
	{"id":"cyber", "name":"NEON CYBER", "desc":"Digital circuit • Neon walls", "color":"#dc8cff"}
]
const CARS := [
	{"name":"RALLY RAPTOR", "color":"#16d9ee", "id":"raptor"},
	{"name":"BRUTE GOLD", "color":"#f9bd48", "id":"brute"},
	{"name":"RED FURY", "color":"#ff526d", "id":"fury"},
	{"name":"NIGHT VIPER", "color":"#ab83ff", "id":"viper"}
]
const MODES := [
	{"name":"2:30 BLITZ", "desc":"Unlimited revives • Most KOs wins"},
	{"name":"10-KILL RACE", "desc":"Unlimited revives • First to 10 KOs"},
	{"name":"LAST CAR STANDING", "desc":"One life • Last survivor wins"}
]
const SAVE_PATH := "user://punch_ui_settings.cfg"
const BG := Color("#0b101a")
const PANEL := Color("#111c29")
const MUTED := Color("#96a5ba")
const WHITE := Color("#f5f8fc")
const LINE := Color("#334557")
const ACCENT := Color("#ffbf52")
var car_index: int = 0
var arena_index: int = 0
var mode_index: int = 0
var music: float = 0.75
var effects: float = 0.9
var vibration: bool = true
var screen: String = "home"
var _layer: Control
var _bg_layer: Control
var _title_font: Font = preload("res://assets/fonts/heading.ttf")
var _body_font: Font = preload("res://assets/fonts/body.ttf")

func _ready() -> void:
	_load()
	get_viewport().size_changed.connect(_center_layer)
	render(start_screen)


func _center_layer() -> void:
	if is_instance_valid(_layer):
		var vp := get_viewport_rect().size
		_layer.position = Vector2(maxf(0.0, (vp.x - 1280.0) * 0.5), maxf(0.0, (vp.y - 720.0) * 0.5))

func get_selection() -> Dictionary:
	return {"car_index":car_index, "car_id":CARS[car_index]["id"], "theme_index":arena_index,
		"theme_id":ARENAS[arena_index]["id"], "mode_index":mode_index, "music":music,
		"sound_effects":effects, "vibration":vibration}

func _save() -> void:
	var config := ConfigFile.new()
	for key in get_selection():
		config.set_value("setup", key, get_selection()[key])
	config.save(SAVE_PATH)
	if get_node_or_null("/root/GameSettings") != null:
		GameSettings.apply_battle_setup(get_selection())

func _load() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	car_index = clampi(int(config.get_value("setup", "car_index", 0)), 0, CARS.size() - 1)
	arena_index = clampi(int(config.get_value("setup", "theme_index", 0)), 0, ARENAS.size() - 1)
	mode_index = clampi(int(config.get_value("setup", "mode_index", 0)), 0, MODES.size() - 1)
	music = clampf(float(config.get_value("setup", "music", 0.75)), 0.0, 1.0)
	effects = clampf(float(config.get_value("setup", "sound_effects", 0.9)), 0.0, 1.0)
	vibration = bool(config.get_value("setup", "vibration", true))

func arena_texture(index: int) -> Texture2D:
	return load("res://assets/arena/%s.jpg" % ARENAS[index]["id"]) as Texture2D

func car_texture(index: int) -> Texture2D:
	return load("res://assets/cars/%s.png" % CARS[index]["id"]) as Texture2D

func render(next_screen: String) -> void:
	screen = next_screen
	if is_instance_valid(_bg_layer):
		remove_child(_bg_layer)
		_bg_layer.queue_free()
	if is_instance_valid(_layer):
		remove_child(_layer)
		_layer.queue_free()

	_bg_layer = Control.new()
	_bg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg_layer)
	var full_bg := Panel.new()
	full_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	full_bg.add_theme_stylebox_override("panel", _style(BG, Color.TRANSPARENT, 0, 0))
	_bg_layer.add_child(full_bg)

	_layer = Control.new()
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.size = Vector2(1280, 720)
	add_child(_layer)
	_center_layer()

	if screen == "home":
		_show_home()
		return
	if screen == "arena":
		_show_arena()
		return
	if screen == "friends" or screen == "how_to":
		_show_home_details(screen)
		return
	_full_image(arena_texture(arena_index), Color(0.63,0.68,0.8,0.18))
	_full_shade(Color("#101725c9"))
	_header()
	if screen == "settings":
		_show_settings()
	else:
		_show_garage()


func _full_image(tex: Texture2D, tint: Color=Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.modulate = tint
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_layer.add_child(t)
	return t


func _full_shade(col: Color) -> void:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.add_theme_stylebox_override("panel", _style(col, Color.TRANSPARENT, 0, 0))
	_bg_layer.add_child(p)

func _style(fill: Color, border: Color, radius: int=10, width: int=1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	return s

func _place(n: Control, r: Rect2) -> void:
	_layer.add_child(n)
	n.position = r.position
	n.size = r.size

func _rect(r: Rect2, color: Color, border: Color=Color.TRANSPARENT, radius: int=0, width: int=0) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _style(color,border,radius,width))
	_place(p,r)
	return p

func _label(value: String, r: Rect2, pt: int=18, color: Color=WHITE, bold: bool=false, align: int=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = value
	l.add_theme_font_override("font",_title_font if bold else _body_font)
	l.add_theme_font_size_override("font_size",pt)
	l.add_theme_color_override("font_color",color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(l,r)
	return l

func _image(tex: Texture2D, r: Rect2, tint: Color=Color.WHITE, fit: bool=false) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if fit else TextureRect.STRETCH_SCALE
	t.modulate = tint
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(t,r)
	return t

func _button(value: String, r: Rect2, action: Callable, active: bool=false, pt: int=22) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size = r.size
	b.add_theme_font_override("font",_title_font)
	b.add_theme_font_size_override("font_size",pt)
	b.add_theme_color_override("font_color",BG if active else WHITE)
	b.add_theme_color_override("font_hover_color",BG if active else WHITE)
	b.add_theme_color_override("font_pressed_color",BG if active else WHITE)
	b.add_theme_stylebox_override("normal",_style(ACCENT if active else PANEL, ACCENT if active else LINE, 9, 1))
	b.add_theme_stylebox_override("hover",_style(Color("#ffd88d") if active else Color("#273e52"),ACCENT,9,2))
	b.add_theme_stylebox_override("pressed",_style(Color("#eaa135") if active else Color("#325066"),ACCENT,9,2))
	b.add_theme_stylebox_override("focus",_style(Color.TRANSPARENT,Color("#fff2bf"),9,3))
	b.pressed.connect(action)
	_place(b,r)
	return b

func _hit(r: Rect2, action: Callable, tooltip: String) -> void:
	var b := Button.new()
	b.tooltip_text = tooltip
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal",_style(Color.TRANSPARENT,Color.TRANSPARENT,8,0))
	b.add_theme_stylebox_override("hover",_style(Color(1,1,1,0.055),WHITE,8,1))
	b.add_theme_stylebox_override("pressed",_style(Color(1,1,1,0.09),ACCENT,8,2))
	b.add_theme_stylebox_override("focus",_style(Color.TRANSPARENT,ACCENT,8,2))
	b.pressed.connect(action)
	_place(b,r)

func _header() -> void:
	_rect(Rect2(0,0,1280,83),Color("#090f19ef"))
	_rect(Rect2(0,82,1280,1),LINE)
	_rect(Rect2(38,20,7,43),ACCENT,Color.TRANSPARENT,2)
	_label("PUNCH CAR",Rect2(58,13,215,35),32,WHITE,true)
	_label("ROYALE",Rect2(60,47,165,19),17,ACCENT,true)
	_button("GARAGE",Rect2(514,21,119,42),func(): render("garage"),screen=="garage",21)
	_button("SETTINGS",Rect2(645,21,119,42),func(): render("settings"),screen=="settings",21)
	_button("← BACK",Rect2(1115,21,125,42),_back,false,21)

func _back() -> void:
	_save()
	if screen != "garage":
		render("garage")
	elif start_screen == "home":
		render("home")
	else:
		back_requested.emit()

func _home_menu_action(value: String, r: Rect2, icon_kind: String, action: Callable, active: bool=false, pt: int=27, compact: bool=false) -> Button:
	var b := _button(value,r,action,active,pt)
	b.tooltip_text = value
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var fg := BG if active else WHITE
	var edge := ACCENT if active else Color("#717f92")
	var normal := _style(ACCENT if active else Color("#101b29f1"),edge,10,2 if active else 1)
	var hover := _style(Color("#ffdc90") if active else Color("#263a4c"),ACCENT,10,2)
	var pressed := _style(Color("#e9a336") if active else Color("#243344"),ACCENT,10,2)
	for style in [normal,hover,pressed]:
		style.content_margin_left = 46 if compact else 65
		style.content_margin_right = 15 if compact else 50
		style.shadow_color = Color(0,0,0,0.4)
		style.shadow_size = 5
		style.shadow_offset = Vector2(0,4)
	b.add_theme_stylebox_override("normal",normal)
	b.add_theme_stylebox_override("hover",hover)
	b.add_theme_stylebox_override("pressed",pressed)
	var left_icon := HomeButtonIcon.new()
	left_icon.kind = icon_kind
	left_icon.ink = fg if active else ACCENT
	b.add_child(left_icon)
	left_icon.position = Vector2(12 if compact else 22,(r.size.y-28)/2)
	left_icon.size = Vector2(28,28)
	if not compact:
		var arrow := HomeButtonIcon.new()
		arrow.kind = "arrow"
		arrow.ink = fg
		b.add_child(arrow)
		arrow.position = Vector2(r.size.x-42,(r.size.y-28)/2)
		arrow.size = Vector2(28,28)
	return b

func _home_background() -> void:
	var background: Texture2D = load("res://assets/menu/home_art.jpg") as Texture2D
	if background != null:
		_full_image(background)
	var texture := GradientTexture2D.new()
	var shade := Gradient.new()
	shade.offsets = PackedFloat32Array([0.0,0.24,0.47,0.62,1.0])
	shade.colors = PackedColorArray([Color("#07101cbb"),Color("#08101b35"),Color("#08101b05"),Color("#08101b75"),Color("#060b14ed")])
	texture.gradient = shade
	texture.width = 2
	texture.height = 720
	texture.fill_from = Vector2(0,0)
	texture.fill_to = Vector2(0,1)
	var grad := _full_image(texture)
	grad.stretch_mode = TextureRect.STRETCH_SCALE

func _show_home() -> void:
	_home_background()
	var title := _label("PUNCH CAR",Rect2(290,26,700,83),76,WHITE,true,HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_shadow_color",Color("#050911e9"))
	title.add_theme_constant_override("shadow_offset_x",2)
	title.add_theme_constant_override("shadow_offset_y",4)
	title.add_theme_constant_override("shadow_outline_size",5)
	var subtitle := _label("ROYALE",Rect2(402,102,476,62),62,ACCENT,true,HORIZONTAL_ALIGNMENT_CENTER)
	subtitle.add_theme_color_override("font_shadow_color",Color("#060b14e8"))
	subtitle.add_theme_constant_override("shadow_offset_y",3)
	_rect(Rect2(432,137,62,3),ACCENT,Color.TRANSPARENT,1)
	_rect(Rect2(786,137,62,3),ACCENT,Color.TRANSPARENT,1)
	_label("8 CARS  •  1 CHAMPION",Rect2(340,173,600,30),18,WHITE,false,HORIZONTAL_ALIGNMENT_CENTER)
	_rect(Rect2(390,416,500,254),Color("#080f1bd7"),Color("#516274"),14,1)
	_home_menu_action("PLAY SOLO",Rect2(408,434,464,68),"play",_enter,true,32)
	_home_menu_action("PLAY WITH FRIENDS",Rect2(408,514,464,58),"friends",_friends,false,26)
	_home_menu_action("GARAGE & SETTINGS",Rect2(408,585,227,56),"garage",func(): render("garage"),false,20,true)
	_home_menu_action("HOW TO PLAY",Rect2(645,585,227,56),"info",_how_to,false,20,true)

func _friends() -> void:
	_save()
	friends_requested.emit(get_selection())
	if demo_mode:
		render("friends")

func _how_to() -> void:
	how_to_play_requested.emit()
	if demo_mode:
		render("how_to")

func _show_home_details(detail: String) -> void:
	_home_background()
	_rect(Rect2(300,117,680,477),Color("#0c1523f5"),LINE,15,2)
	_rect(Rect2(330,143,6,45),ACCENT,Color.TRANSPARENT,2)
	if detail == "friends":
		_label("PLAY WITH FRIENDS",Rect2(350,140,560,50),39,WHITE,true)
		_label("Multiplayer is connected in your main game.",Rect2(350,232,580,35),20,MUTED)
		_label("Return to the main menu to test other UI screens.",Rect2(350,278,580,35),18,MUTED)
	else:
		_label("HOW TO PLAY",Rect2(350,140,560,50),39,WHITE,true)
		var steps := [
			["DRIVE","Use the movement controls to dodge opponents and hazards."],
			["PUNCH","Launch your boxing glove to knock rivals away."],
			["POWER UP","Collect mystery boxes and use your equipped power."]
		]
		for i in range(steps.size()):
			var y := 209+i*95
			_rect(Rect2(336,y,608,82),PANEL,LINE,9,1)
			_label(steps[i][0],Rect2(353,y+4,560,29),25,ACCENT,true)
			_label(steps[i][1],Rect2(353,y+36,560,31),16,WHITE)
	_button("BACK TO MENU",Rect2(674,524,270,47),func(): render("home"),true,24)

func _show_garage() -> void:
	_label("BATTLE SETUP",Rect2(38,96,600,57),45,WHITE,true)
	_label("Choose your car and arena",Rect2(39,148,600,25),17,MUTED)
	_label("YOUR CAR",Rect2(38,185,550,32),25,ACCENT,true)
	_label("SELECT ARENA",Rect2(627,185,600,32),25,ACCENT,true)
	_rect(Rect2(38,222,562,392),Color("#111c29"),LINE,12,1)
	var c: Color = Color(CARS[car_index]["color"])
	_rect(Rect2(52,236,534,254),Color("#172839"),Color("#2c4353"),10,1)
	var stage := GarageStage.new()
	stage.accent = c
	stage.car_tex = car_texture(car_index)
	_place(stage,Rect2(52,236,534,254))
	_label("↔ DRAG TO ROTATE 360°",Rect2(62,244,240,22),12,MUTED)
	_label(CARS[car_index]["name"],Rect2(60,490,520,40),32,c,true,HORIZONTAL_ALIGNMENT_CENTER)
	for i in range(CARS.size()):
		var r := Rect2(56+i*133,542,124,60)
		var col := Color(CARS[i]["color"])
		_rect(r,Color("#0c1622"),col if i==car_index else LINE,8,2 if i==car_index else 1)
		_image(car_texture(i),Rect2(r.position+Vector2(6,0),r.size-Vector2(12,0)),Color.WHITE,true)
		_hit(r,func(index: int=i): car_index=index; render("garage"),CARS[i]["name"])
	for i in range(ARENAS.size()):
		var r := Rect2(627+(i%2)*313,222+floori(float(i)/2.0)*202,300,190)
		var col := Color(ARENAS[i]["color"])
		_rect(r,Color("#101a28"),col if i==arena_index else LINE,10,2 if i==arena_index else 1)
		var thumbnail := _image(arena_texture(i),Rect2(r.position+Vector2(6,6),Vector2(288,120)))
		thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_rect(Rect2(r.position+Vector2(6,126),Vector2(288,2)),col)
		_label(ARENAS[i]["name"],Rect2(r.position+Vector2(13,130),Vector2(274,29)),25,WHITE,true)
		_label(ARENAS[i]["desc"],Rect2(r.position+Vector2(13,161),Vector2(276,20)),13,MUTED)
		if i == arena_index:
			_rect(Rect2(r.position+Vector2(225,11),Vector2(61,25)),col,Color.TRANSPARENT,5)
			_label("SELECTED",Rect2(r.position+Vector2(225,11),Vector2(61,25)),13,BG,true,HORIZONTAL_ALIGNMENT_CENTER)
		_hit(r,func(index: int=i): arena_index=index; render("garage"),ARENAS[i]["name"])
	_rect(Rect2(0,637,1280,83),Color("#090f19"))
	_rect(Rect2(0,637,1280,1),LINE)
	_label("MATCH MODE",Rect2(39,646,270,19),12,MUTED)
	_label(MODES[mode_index]["name"],Rect2(38,665,275,35),25,WHITE,true)
	_button("CHANGE MODE",Rect2(302,655,160,45),func(): render("settings"),false,20)
	_button("ENTER ARENA   →",Rect2(903,651,337,53),_enter,true,28)

func _show_settings() -> void:
	_label("GAME SETTINGS",Rect2(38,96,600,57),45,WHITE,true)
	_label("Match rules, audio and controls",Rect2(39,148,600,25),17,MUTED)
	_rect(Rect2(38,194,665,421),Color("#111c29"),LINE,12,1)
	_label("MATCH MODE",Rect2(60,210,580,38),27,ACCENT,true)
	for i in range(MODES.size()):
		var r := Rect2(60,263+i*104,621,92)
		var selected := i==mode_index
		_rect(r,Color("#213242") if selected else Color("#0d1723"),ACCENT if selected else LINE,9,2 if selected else 1)
		_rect(Rect2(r.position+Vector2(14,15),Vector2(5,62)),ACCENT if selected else LINE,Color.TRANSPARENT,2)
		_label(MODES[i]["name"],Rect2(r.position+Vector2(32,9),Vector2(550,38)),28,WHITE,true)
		_label(MODES[i]["desc"],Rect2(r.position+Vector2(33,49),Vector2(545,26)),17,MUTED)
		_rect(Rect2(r.position+Vector2(579,34),Vector2(20,20)),Color.TRANSPARENT,ACCENT if selected else MUTED,10,2)
		if selected:
			_rect(Rect2(r.position+Vector2(584,39),Vector2(10,10)),ACCENT,Color.TRANSPARENT,5)
		_hit(r,func(index: int=i): mode_index=index; render("settings"),MODES[i]["name"])
	_rect(Rect2(725,194,515,421),Color("#111c29"),LINE,12,1)
	_label("AUDIO",Rect2(750,211,450,38),27,ACCENT,true)
	_slider("Music volume",music,264,func(v: float): music=v)
	_slider("Sound effects",effects,355,func(v: float): effects=v)
	_rect(Rect2(750,454,461,1),LINE)
	_label("CONTROLS",Rect2(750,466,450,36),27,ACCENT,true)
	_label("Vibration",Rect2(751,522,240,42),20,WHITE)
	_button("ON" if vibration else "OFF",Rect2(1101,522,109,42),func(): vibration=not vibration; render("settings"),vibration,22)
	_rect(Rect2(0,637,1280,83),Color("#090f19"))
	_button("RESET DEFAULTS",Rect2(38,651,205,53),_reset,false,22)
	_button("SAVE & BACK",Rect2(903,651,337,53),func(): _save(); render("garage"),true,28)

func _slider(title: String, value: float, y: int, on_changed: Callable) -> void:
	_label(title,Rect2(750,y,340,30),19,WHITE)
	var percent := _label("%d%%" % roundi(value*100),Rect2(1110,y,100,30),18,ACCENT,false,HORIZONTAL_ALIGNMENT_RIGHT)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 1
	slider.step = 0.01
	slider.value = value
	var track := _style(Color("#273949"),LINE,4,0)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	slider.add_theme_stylebox_override("slider",track)
	slider.add_theme_stylebox_override("grabber_area",_style(ACCENT,ACCENT,4,0))
	slider.add_theme_stylebox_override("grabber_area_highlight",_style(Color("#ffd88d"),ACCENT,4,0))
	slider.add_theme_constant_override("center_grabber",1)
	slider.value_changed.connect(func(v: float): percent.text = "%d%%" % roundi(v*100); on_changed.call(v))
	_place(slider,Rect2(752,y+35,458,30))

func _reset() -> void:
	mode_index=0
	music=0.75
	effects=0.9
	vibration=true
	render("settings")

func _enter() -> void:
	_save()
	battle_requested.emit(get_selection())
	if demo_mode:
		render("arena")

func _show_arena() -> void:
	_image(arena_texture(arena_index),Rect2(0,0,1280,720))
	var pit := ArenaPreview.new()
	pit.accent = Color(ARENAS[arena_index]["color"])
	_place(pit,Rect2(0,0,1280,720))
	_rect(Rect2(415,24,450,64),Color("#0c1624ed"),LINE,12,2)
	_label(ARENAS[arena_index]["name"],Rect2(427,29,426,32),28,WHITE,true,HORIZONTAL_ALIGNMENT_CENTER)
	_label("Arena visual preview",Rect2(427,60,426,20),13,MUTED,false,HORIZONTAL_ALIGNMENT_CENTER)
	_button("← GARAGE",Rect2(28,28,146,43),func(): render("garage"),false,21)

class GarageStage extends Control:
	const RAPTOR_3D: PackedScene = preload("res://assets/cars_3d/rally_raptor.glb")
	var accent: Color = Color("#16d9ee")
	var car_tex: Texture2D
	var _yaw: float = 0.85
	var _pitch: float = -0.26
	var _dragging: bool = false
	var _viewport: SubViewport
	var _model_pivot: Node3D

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_DRAG
		_build_3d_showroom()

	func _build_3d_showroom() -> void:
		_viewport = SubViewport.new()
		_viewport.own_world_3d = true
		_viewport.transparent_bg = true
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_viewport.size = Vector2i(534, 254)
		add_child(_viewport)

		var root := Node3D.new()
		_viewport.add_child(root)

		var cam := Camera3D.new()
		cam.fov = 34.0
		cam.position = Vector3(0.0, 1.35, 5.2)
		cam.look_at_from_position(cam.position, Vector3(0.0, 0.32, 0.0), Vector3.UP)
		root.add_child(cam)

		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("#bad8f3")
		env.ambient_light_energy = 0.85
		var sky := Sky.new()
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color("#6c9fce")
		sky_mat.sky_horizon_color = Color("#c2d5e6")
		sky.sky_material = sky_mat
		env.sky = sky
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		cam.environment = env

		var key := DirectionalLight3D.new()
		key.rotation_degrees = Vector3(-42, -35, 0)
		key.light_color = Color("#fff2dd")
		key.light_energy = 1.6
		root.add_child(key)

		var fill := DirectionalLight3D.new()
		fill.rotation_degrees = Vector3(-24, 140, 0)
		fill.light_color = Color("#88cbff")
		fill.light_energy = 0.9
		root.add_child(fill)

		_model_pivot = Node3D.new()
		root.add_child(_model_pivot)

		var model := RAPTOR_3D.instantiate() as Node3D
		# Model nose points +X; rotate -90 deg around Y so nose faces +Z (front view toward camera).
		model.rotation.y = -PI * 0.5
		model.scale = Vector3.ONE * 0.62
		_model_pivot.add_child(model)

		for item in model.find_children("*", "MeshInstance3D", true, false):
			var mesh := item as MeshInstance3D
			for i in mesh.get_surface_override_material_count():
				var orig := mesh.get_active_material(i)
				if orig is StandardMaterial3D:
					var m_name := orig.resource_name
					if m_name.begins_with("RaptorPaint"):
						var mat := orig.duplicate() as StandardMaterial3D
						mat.albedo_color = accent.darkened(0.66) if m_name == "RaptorPaintDark" else accent
						mesh.set_surface_override_material(i, mat)

		var tex_rect := TextureRect.new()
		tex_rect.texture = _viewport.get_texture()
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(tex_rect)
		_apply_orbit()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_dragging = mb.pressed
		elif event is InputEventMouseMotion and _dragging:
			var mm := event as InputEventMouseMotion
			_yaw += mm.relative.x * 0.012
			_pitch = clampf(_pitch + mm.relative.y * 0.006, -0.55, 0.15)
			_apply_orbit()
		elif event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			_dragging = st.pressed
		elif event is InputEventScreenDrag:
			var sd := event as InputEventScreenDrag
			_yaw += sd.relative.x * 0.012
			_pitch = clampf(_pitch + sd.relative.y * 0.006, -0.55, 0.15)
			_apply_orbit()

	func _apply_orbit() -> void:
		if is_instance_valid(_model_pivot):
			_model_pivot.rotation = Vector3(_pitch + 0.26, _yaw, 0.0)
		queue_redraw()

	func _draw() -> void:
		var plat_center := Vector2(267, 198)
		for i in range(3):
			draw_set_transform(plat_center, 0.0, Vector2(1.0, 0.28))
			draw_arc(Vector2.ZERO, 158.0 + i * 30.0, 0, TAU, 100, Color(accent, 0.25 - i * 0.04), 2, true)
		draw_set_transform(plat_center, 0.0, Vector2(1.0, 0.28))
		for k in range(12):
			var tick_a := _yaw + TAU * float(k) / 12.0
			var d := Vector2.from_angle(tick_a)
			draw_line(d * 140.0, d * 176.0, Color(accent, 0.32), 2.2, true)
		draw_set_transform(Vector2.ZERO)
		draw_line(Vector2(8, 226), Vector2(526, 226), Color(accent, 0.18), 1)

class ArenaPreview extends Control:
	var accent: Color
	func _ready() -> void: mouse_filter=Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		for p in [Vector2(640,222),Vector2(315,415),Vector2(965,415)]:
			draw_circle(p,62,Color(accent,0.2))
			draw_circle(p,53,Color("#0a0e17"))
			draw_arc(p,55,0,TAU,80,accent,4,true)
			draw_arc(p,65,0,TAU,80,Color(accent,0.45),1,true)
			for i in range(12):
				var a:=TAU*i/12
				draw_line(p+Vector2.from_angle(a)*57,p+Vector2.from_angle(a)*62,accent,2,true)

class HomeButtonIcon extends Control:
	var kind: String = "play"
	var ink: Color = Color.WHITE
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		match kind:
			"play":
				draw_colored_polygon(PackedVector2Array([Vector2(8,4),Vector2(23,14),Vector2(8,24)]),ink)
			"arrow":
				draw_line(Vector2(10,6),Vector2(18,14),ink,2.7,true)
				draw_line(Vector2(18,14),Vector2(10,22),ink,2.7,true)
			"friends":
				draw_arc(Vector2(10,8),4.4,0,TAU,24,ink,2,true)
				draw_arc(Vector2(20,9),3.6,0,TAU,24,ink,2,true)
				draw_arc(Vector2(10,24),9.0,PI,TAU,24,ink,2,true)
				draw_arc(Vector2(20,24),7.0,PI*1.45,TAU,24,ink,2,true)
			"garage":
				draw_arc(Vector2(14,14),7.5,0,TAU,36,ink,2.2,true)
				draw_arc(Vector2(14,14),3.2,0,TAU,24,ink,2,true)
				for i in range(8):
					var direction := Vector2.from_angle(TAU*i/8)
					draw_line(Vector2(14,14)+direction*8,Vector2(14,14)+direction*11.5,ink,3,true)
			"info":
				draw_arc(Vector2(14,14),10.5,0,TAU,40,ink,2.1,true)
				draw_arc(Vector2(14,10),4,PI,TAU,28,ink,2,true)
				draw_line(Vector2(18,10),Vector2(14,15),ink,2,true)
				draw_line(Vector2(14,15),Vector2(14,17),ink,2,true)
				draw_circle(Vector2(14,21),1.3,ink)
