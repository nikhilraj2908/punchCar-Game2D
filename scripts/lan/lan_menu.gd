extends Control
## Native UI for LAN browsing and the eight-seat ready room.
const BG := Color("#0b111d")
const PANEL := Color("#111d2be8")
const LINE := Color("#3b4e60")
const GOLD := Color("#ffbf52")
const WHITE := Color("#f5f8fc")
const MUTED := Color("#9aaec4")
const GREEN := Color("#59e6a4")
const HOME := "res://scenes/ui/HomeScreen.tscn"
const PORTRAITS := [
	preload("res://assets/cars/raptor.png"),preload("res://assets/cars/brute.png"),
	preload("res://assets/cars/fury.png"),preload("res://assets/cars/viper.png")
]
var _heading: Font = preload("res://assets/fonts/heading.ttf")
var _body: Font = preload("res://assets/fonts/body.ttf")
var _layer: Control
var _bg_layer: Control
var _room_rows: VBoxContainer
var _status: Label
var _name_edit: LineEdit
var _room_edit: LineEdit
var _ip_edit: LineEdit
var _player_name := "Player"
var _room_name := "Punch Car Battle"
var _status_text := ""
var _skin := 0
var _last_room := false

func _ready() -> void:
	get_viewport().size_changed.connect(_center_layer)
	Lan.rooms_changed.connect(_refresh_rooms)
	Lan.lobby_changed.connect(_on_lobby)
	Lan.status_changed.connect(_on_status)
	Lan.connected.connect(_on_lobby)
	Lan.connection_lost.connect(_on_status)
	_status_text = Lan._status
	_player_name = "Player %d" % randi_range(10,99)
	_skin=clampi(int(Lan.local_selection.get("car_index",0)),0,3)
	if Lan.in_room:
		_show_lobby()
	else:
		_show_browser()
		Lan.start_discovery()

func _exit_tree() -> void:
	if not Lan.in_room and not Lan.joining:
		Lan.stop_discovery()

func _on_status(value: String) -> void:
	_status_text=value
	if is_instance_valid(_status):
		_status.text=value

func _on_lobby() -> void:
	if Lan.in_match:
		return
	if Lan.in_room:
		_show_lobby()
	elif _last_room:
		_show_browser()

func _style(fill: Color, edge: Color, radius: int=10, width: int=1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=edge
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	return style

func _put(node: Control,r: Rect2) -> void:
	_layer.add_child(node)
	node.position=r.position
	node.size=r.size

func _panel(r: Rect2, fill: Color=PANEL, edge: Color=LINE, radius: int=12) -> Panel:
	var item:=Panel.new()
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	item.add_theme_stylebox_override("panel",_style(fill,edge,radius))
	_put(item,r)
	return item

func _text(value: String,r: Rect2,pt: int=18,color: Color=WHITE,bold: bool=false,align: int=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l:=Label.new()
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font",_heading if bold else _body)
	l.add_theme_font_size_override("font_size",pt)
	l.add_theme_color_override("font_color",color)
	l.text=value
	l.horizontal_alignment=align
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_put(l,r)
	return l

func _button(value: String,r: Rect2,action: Callable,primary: bool=false,pt: int=23) -> Button:
	var b:=Button.new()
	b.text=value
	b.custom_minimum_size=r.size
	_skin_button(b,primary,pt)
	b.pressed.connect(action)
	_put(b,r)
	return b

func _skin_button(b: Button,primary: bool=false,pt: int=22) -> void:
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",_heading)
	b.add_theme_font_size_override("font_size",pt)
	b.add_theme_color_override("font_color",BG if primary else WHITE)
	b.add_theme_color_override("font_hover_color",BG if primary else WHITE)
	b.add_theme_color_override("font_pressed_color",BG if primary else WHITE)
	b.add_theme_color_override("font_disabled_color",MUTED)
	b.add_theme_stylebox_override("normal",_style(GOLD if primary else Color("#1c2d3f"),GOLD if primary else LINE,8,1))
	b.add_theme_stylebox_override("hover",_style(Color("#ffd892") if primary else Color("#304558"),GOLD,8,2))
	b.add_theme_stylebox_override("pressed",_style(Color("#dc9c38") if primary else Color("#233749"),GOLD,8,2))
	b.add_theme_stylebox_override("disabled",_style(Color("#172231"),LINE,8,1))
	b.add_theme_stylebox_override("focus",_style(Color.TRANSPARENT,Color.WHITE,8,2))

func _field(value: String,placeholder: String,r: Rect2,limit: int=24) -> LineEdit:
	var e:=LineEdit.new()
	e.text=value
	e.placeholder_text=placeholder
	e.max_length=limit
	e.add_theme_font_override("font",_body)
	e.add_theme_font_size_override("font_size",18)
	e.add_theme_color_override("font_color",WHITE)
	e.add_theme_color_override("font_placeholder_color",MUTED)
	var st:=_style(Color("#0c1520"),LINE,7,1)
	st.content_margin_left=12
	st.content_margin_right=12
	e.add_theme_stylebox_override("normal",st)
	e.add_theme_stylebox_override("focus",_style(Color.TRANSPARENT,GOLD,7,2))
	_put(e,r)
	return e

func _option(values: Array,r: Rect2,selected: int,action: Callable,enabled: bool=true) -> OptionButton:
	var b:=OptionButton.new()
	for value in values:
		b.add_item(str(value))
	b.select(clampi(selected,0,values.size()-1))
	b.disabled=not enabled
	_skin_button(b,false,20)
	b.item_selected.connect(action)
	_put(b,r)
	return b

func _image(tex: Texture2D,r: Rect2,tint: Color=Color.WHITE,cover: bool=false) -> void:
	var item:=TextureRect.new()
	item.texture=tex
	item.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.modulate=tint
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_put(item,r)

func _center_layer() -> void:
	if is_instance_valid(_layer):
		var vp := get_viewport_rect().size
		_layer.position = Vector2(maxf(0.0, (vp.x - 1280.0) * 0.5), maxf(0.0, (vp.y - 720.0) * 0.5))


func _base(title: String,subtitle: String) -> void:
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
	var bg_panel := Panel.new()
	bg_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_panel.add_theme_stylebox_override("panel", _style(BG, Color.TRANSPARENT, 0, 0))
	_bg_layer.add_child(bg_panel)
	var bg_art := TextureRect.new()
	bg_art.texture = preload("res://assets/menu/home_art.jpg")
	bg_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_art.modulate = Color(0.6, 0.65, 0.8, 0.14)
	bg_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_layer.add_child(bg_art)

	_layer=Control.new()
	_layer.size=Vector2(1280,720)
	add_child(_layer)
	_center_layer()
	_panel(Rect2(0,0,1280,83),Color("#090f19ef"),LINE,0)
	_panel(Rect2(38,20,6,43),GOLD,GOLD,2)
	_text("PUNCH CAR",Rect2(58,15,210,34),32,WHITE,true)
	_text("ROYALE",Rect2(60,49,145,20),17,GOLD,true)
	_text(title,Rect2(290,12,690,58),37,WHITE,true,HORIZONTAL_ALIGNMENT_CENTER)
	_button("← BACK",Rect2(1110,20,130,43),_leave,false,21)
	_text(subtitle,Rect2(39,97,1200,31),18,MUTED)
	_panel(Rect2(0,650,1280,70),Color("#090f19"),LINE,0)
	_status=_text(_status_text,Rect2(39,660,1202,46),17,MUTED)

func _show_browser() -> void:
	_last_room=false
	_base("PLAY WITH FRIENDS","Connect to the same Wi-Fi or hotspot to play together.")
	_panel(Rect2(38,142,416,490))
	_text("YOUR PROFILE",Rect2(62,157,360,36),27,GOLD,true)
	_text("Player name",Rect2(63,205,360,25),17,MUTED)
	_name_edit=_field(_player_name,"Your name",Rect2(62,238,368,48))
	_name_edit.text_changed.connect(func(t: String): _player_name=t)
	_text("Room name",Rect2(63,306,360,25),17,MUTED)
	_room_edit=_field(_room_name,"Choose room name",Rect2(62,339,368,48))
	_room_edit.text_changed.connect(func(t: String): _room_name=t)
	_button("＋  CREATE ROOM",Rect2(62,406,368,62),_create,true,28)
	_text("Manual connection",Rect2(63,492,360,30),22,WHITE,true)
	_ip_edit=_field("","Host IP, e.g. 192.168.1.5",Rect2(62,531,368,45),45)
	_button("JOIN BY IP",Rect2(62,585,368,35),func(): _join(_ip_edit.text),false,20)
	_panel(Rect2(473,142,767,490))
	_text("AVAILABLE ROOMS",Rect2(498,155,470,42),30,GOLD,true)
	_button("REFRESH",Rect2(1087,159,126,37),func(): Lan.stop_discovery(); Lan.start_discovery(); _refresh_rooms(),false,19)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	_put(scroll,Rect2(498,218,715,389))
	_room_rows=VBoxContainer.new()
	_room_rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_room_rows.add_theme_constant_override("separation",10)
	scroll.add_child(_room_rows)
	_refresh_rooms()

func _refresh_rooms() -> void:
	if _last_room or not is_instance_valid(_room_rows):
		return
	for child in _room_rows.get_children():
		_room_rows.remove_child(child)
		child.queue_free()
	if Lan.rooms.is_empty():
		var l:=Label.new()
		l.text="Searching for LAN rooms…\nCreate a room on another device or join by IP."
		l.add_theme_font_override("font",_body)
		l.add_theme_font_size_override("font_size",18)
		l.add_theme_color_override("font_color",MUTED)
		l.custom_minimum_size=Vector2(665,95)
		l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		_room_rows.add_child(l)
		return
	for room in Lan.rooms.values():
		var b:=Button.new()
		b.custom_minimum_size=Vector2(660,93)
		b.text="%s  |  %s/8\n%s  •  %s" % [room["name"],room["count"],Lan.THEME_NAMES[room["theme"]],Lan.MODE_NAMES[room["mode"]]]
		b.disabled=room["count"]>=8 or Lan.joining
		_skin_button(b,false,24)
		var address: String=room["ip"]
		b.pressed.connect(func(): _join(address))
		b.tooltip_text="Join %s at %s" % [room["name"],address]
		_room_rows.add_child(b)

func _create() -> void:
	Lan.host_room(_player_name,_room_name,_skin,int(Lan.local_selection.get("theme_index",0)),int(Lan.local_selection.get("mode_index",0)))

func _join(ip: String) -> void:
	if not Lan.joining:
		Lan.join_room(ip,_player_name,_skin)

func _show_lobby() -> void:
	_last_room=true
	_base("READY ROOM",Lan.room_name+"   •   "+str(Lan.roster.size())+"/8 PLAYERS")
	_panel(Rect2(38,142,800,490))
	_text("PLAYERS",Rect2(60,153,360,37),27,GOLD,true)
	_text("READY WHEN ALL PLAYERS ARE SET",Rect2(454,154,359,37),15,MUTED,false,HORIZONTAL_ALIGNMENT_RIGHT)
	var ids:=Lan.roster.keys()
	ids.sort()
	for i in range(8):
		var x:=60+(i%2)*382
		var y:=202+floori(float(i)/2.0)*101
		_panel(Rect2(x,y,360,91),Color("#0d1826"),LINE,8)
		if i<ids.size():
			var id: int=ids[i]
			var data: Dictionary=Lan.roster[id]
			_image(PORTRAITS[int(data.get("skin",0))],Rect2(x+7,y+8,88,75))
			_text(str(data.get("name","Player"))+("  (HOST)" if id==1 else ""),Rect2(x+104,y+9,238,35),23,WHITE,true)
			var is_ready: bool=data.get("ready",false)
			_text("READY" if is_ready else "NOT READY",Rect2(x+104,y+48,237,28),16,GREEN if is_ready else GOLD)
		else:
			_text("OPEN SLOT",Rect2(x+14,y+10,330,33),24,MUTED,true,HORIZONTAL_ALIGNMENT_CENTER)
			_text("Waiting for player",Rect2(x+14,y+46,330,29),15,MUTED,false,HORIZONTAL_ALIGNMENT_CENTER)
	_panel(Rect2(858,142,382,490))
	_text("MATCH SETUP",Rect2(881,154,335,36),27,GOLD,true)
	_text("Arena",Rect2(881,200,330,23),16,MUTED)
	_option(Lan.THEME_NAMES,Rect2(881,229,335,44),Lan.theme_index,func(i: int): Lan.set_match_options(i,Lan.mode_index),Lan.hosting)
	_text("Game mode",Rect2(881,285,330,23),16,MUTED)
	_option(Lan.MODE_NAMES,Rect2(881,314,335,44),Lan.mode_index,func(i: int): Lan.set_match_options(Lan.theme_index,i),Lan.hosting)
	_text("Your car",Rect2(881,370,330,23),16,MUTED)
	var player: Dictionary=Lan.roster.get(Lan.local_id(),{})
	_option(Lan.SKIN_NAMES,Rect2(881,399,335,44),int(player.get("skin",0)),func(i: int): Lan.set_skin(i))
	var ready: bool=player.get("ready",false)
	_button("✓ READY" if ready else "MARK READY",Rect2(881,460,335,50),func(): Lan.set_ready(not ready),not ready,26)
	if Lan.hosting:
		var start:=_button("START MATCH →",Rect2(881,523,335,59),func(): Lan.start_match(),true,28)
		start.disabled=not Lan.can_start()
		_text("At least 2 players • All ready",Rect2(881,589,335,23),13,MUTED)
	else:
		_text("Waiting for host to start",Rect2(881,531,335,43),21,MUTED,true,HORIZONTAL_ALIGNMENT_CENTER)
	_status.text="Room open.  Host IP: "+_local_address() if Lan.hosting else "Connected to host. Select a car and mark Ready."

func _local_address() -> String:
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
			return ip
	return "See device Wi-Fi settings"

func _leave() -> void:
	Lan.close_room()
	get_tree().change_scene_to_file(HOME)
