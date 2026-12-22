class_name FutsalHUD
extends Control

var score: Array[int] = [0,0]
var seconds: float = 180.0
var phase: int = 0
var message: String = ""
var submessage: String = ""
var player_name: String = ""
var rival_name: String = ""
var stamina: float = 100
var health: float = 100
var rival_health: float = 100
var home_penalty: float = 0
var away_penalty: float = 0
var home_excluded: int = 0
var away_excluded: int = 0
var special: float = 0
var profile_status: String = "OFFLINE ROSTER"
var low_quality: bool = false
var camera_name: String = "FOLLOW"
var camera_drag: float = 0.0
var orbit_id: int = -1
var touch_move: Vector2 = Vector2.ZERO
var touch_seen: bool = false
var stick_id: int = -1
var stick_center: Vector2
var held: Dictionary = {}
var pending: Dictionary = {}
var font: Font = ThemeDB.fallback_font
const DARK := Color("#122337")
const GOLD := Color("#ffd477")
const LIGHT := Color("#eef3f6")
const RED := Color("#e45f59")
const BLUE := Color("#599bd9")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_seen = DisplayServer.is_touchscreen_available()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		held.clear()
		pending.clear()
		stick_id = -1
		touch_move = Vector2.ZERO

func set_phase(next_phase: int) -> void:
	if phase == next_phase: return
	phase = next_phase
	held.clear()
	pending.clear()
	stick_id = -1
	touch_move = Vector2.ZERO

func button_specs() -> Array[Dictionary]:
	var right: float = size.x-74
	var bottom: float = size.y-78
	var duel: bool = phase == FutsalRules.Phase.DUEL
	var specs: Array[Dictionary] = [
		{"id":"shoot" if not duel else "heavy","label":"SHOOT" if not duel else "KICK","at":Vector2(right,bottom),"r":54.0},
		{"id":"pass" if not duel else "light","label":"PASS" if not duel else "PUNCH","at":Vector2(right-115,bottom+1),"r":45.0},
		{"id":"heavy" if not duel else "guard","label":"TACKLE" if not duel else "BLOCK","at":Vector2(right,bottom-110),"r":44.0},
		{"id":"sprint","label":"SPRINT","at":Vector2(right-106,bottom-100),"r":43.0},
		{"id":"switch" if not duel else "special","label":"SWITCH" if not duel else "SUPER","at":Vector2(right-208,bottom),"r":39.0},
		{"id":"light","label":"PUNCH","at":Vector2(right-95,bottom-192),"r":32.0},
		{"id":"quality","label":"QUALITY","at":Vector2(size.x-46,size.y*0.34),"r":30.0},
		{"id":"special" if not duel else "dodge","label":"SUPER" if not duel else "DODGE","at":Vector2(right-205,bottom-100),"r":38.0}
	]
	if duel: specs.remove_at(5)
	return specs

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		touch_seen = true
		if touch.pressed:
			if phase == FutsalRules.Phase.FINISHED:
				pending["restart"] = true
				return
			if touch.position.x < size.x*0.35 and touch.position.y > size.y*0.40 and stick_id < 0:
				stick_id = touch.index
				stick_center = touch.position
				touch_move = Vector2.ZERO
			else:
				var used: bool = false
				for button: Dictionary in button_specs():
					if touch.position.distance_to(button["at"]) < float(button["r"])+9:
						var id: String = button["id"]
						held[touch.index] = id
						pending[id] = true
						used = true
						break
				if not used and touch.position.x > size.x*0.35 and touch.position.y < size.y*0.60:
					orbit_id = touch.index
		else:
			if touch.index == stick_id:
				stick_id = -1
				touch_move = Vector2.ZERO
			held.erase(touch.index)
			if orbit_id == touch.index: orbit_id = -1
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == stick_id:
			touch_move = ((drag.position-stick_center)/65.0).limit_length(1.0)
		elif drag.index == orbit_id:
			camera_drag += drag.relative.x * 0.006

func pressed(action: String) -> bool:
	var tap: bool = pending.has(action)
	pending.erase(action)
	return Input.is_action_just_pressed(action) or tap

func down(action: String) -> bool:
	return Input.is_action_pressed(action) or held.values().has(action)

func text_at(value: String, at: Vector2, width: float, px: int, color: Color = LIGHT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	draw_string(font,at,value,align,width,px,color)

func panel(rect: Rect2, color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(10)
	draw_style_box(style,rect)

func bar(at: Vector2, width: float, value: float, tint: Color) -> void:
	draw_rect(Rect2(at,Vector2(width,8)),Color("#304156"))
	draw_rect(Rect2(at,Vector2(width*clampf(value/100,0,1),8)),tint)

func _draw() -> void:
	var cx: float = size.x*0.5
	var duel: bool = phase == FutsalRules.Phase.DUEL
	panel(Rect2(cx-252,18,504,78),Color(0.055,0.10,0.16,0.96))
	draw_rect(Rect2(cx-252,18,7,78),BLUE)
	draw_rect(Rect2(cx+245,18,7,78),RED)
	text_at("INKASTARNA",Vector2(cx-244,48),172,18)
	text_at("RIVALS",Vector2(cx+72,48),172,18)
	text_at("%d" % score[0],Vector2(cx-244,79),172,29,GOLD)
	text_at("%d" % score[1],Vector2(cx+72,79),172,29,GOLD)
	text_at("%02d:%02d" % [int(seconds)/60,int(seconds)%60],Vector2(cx-70,59),140,31)
	text_at("FUTSAL FIGHT CLUB",Vector2(cx-70,80),140,11,Color("#9eb2c7"))
	if home_penalty > 0: text_at("−%d  %ds" % [home_excluded,ceili(home_penalty)],Vector2(cx-244,113),172,15,RED)
	if away_penalty > 0: text_at("−%d  %ds" % [away_excluded,ceili(away_penalty)],Vector2(cx+72,113),172,15,RED)
	panel(Rect2(18,18,205,77),Color(0.055,0.10,0.16,0.94))
	text_at(player_name.to_upper(),Vector2(30,45),180,19,LIGHT,HORIZONTAL_ALIGNMENT_LEFT)
	bar(Vector2(30,56),179,health if duel else stamina,GOLD)
	text_at("HP" if duel else "STAMINA  ·  SUPER "+("READY" if special<=0 else "%ds"%ceili(special)),Vector2(30,82),180,12,Color("#a8b7c9"),HORIZONTAL_ALIGNMENT_LEFT)
	if duel:
		panel(Rect2(size.x-223,18,205,77),Color(0.055,0.10,0.16,0.94))
		text_at(rival_name.to_upper(),Vector2(size.x-211,45),180,19)
		bar(Vector2(size.x-211,56),179,rival_health,RED)
		text_at("DUEL HP",Vector2(size.x-211,82),180,12)
	else:
		text_at(profile_status,Vector2(size.x-248,35),230,12,Color("#a8b7c9"),HORIZONTAL_ALIGNMENT_RIGHT)
	if not message.is_empty():
		panel(Rect2(cx-275,117,550,78),Color(0.055,0.10,0.16,0.91))
		text_at(message,Vector2(cx-265,153),530,29,GOLD)
		text_at(submessage,Vector2(cx-265,181),530,15)
	if touch_seen:
		var center := stick_center if stick_id >= 0 else Vector2(110,size.y-112)
		draw_circle(center,77,Color(0.04,0.10,0.18,0.60))
		draw_arc(center,77,0,TAU,48,Color("#c1d0df"),2,true)
		draw_circle(center+touch_move*54,31,Color(0.80,0.88,0.96,0.68))
		for spec: Dictionary in button_specs():
			var at: Vector2 = spec["at"]
			var rad: float = spec["r"]
			var id: String = spec["id"]
			draw_circle(at,rad,Color(0.94,0.69,0.27,0.87) if id in ["shoot","heavy"] else Color(0.08,0.15,0.23,0.84))
			draw_arc(at,rad,0,TAU,40,Color("#c1d0df"),2,true)
			text_at(spec["label"],at+Vector2(-rad,5),rad*2,15,DARK if id in ["shoot","heavy"] else LIGHT)
	else:
		panel(Rect2(cx-410,size.y-52,820,34),Color(0.055,0.10,0.16,0.90))
		var help: String = "WASD Move   •   J Combo   K Kick   L Block   E Dodge   V Camera" if duel else "WASD Move   •   SPACE Shoot   F Pass   J/K Fight   TAB Switch   V Camera   C Watch"
		text_at(help,Vector2(cx-405,size.y-29),810,15)
		text_at(camera_name+" · R Restart · G Quality",Vector2(15,size.y-15),240,12,Color("#9eb2c7"),HORIZONTAL_ALIGNMENT_LEFT)
