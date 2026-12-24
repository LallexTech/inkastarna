class_name FutsalHUD
extends Control

var score: Array[int] = [0,0]
var seconds: float = 180.0
var phase: int = 0
var has_ball: bool = false
var message: String = ""
var submessage: String = ""
var player_name: String = ""
var rival_name: String = ""
var stamina: float = 100
var slide_recovery: float = 0
var health: float = 100
var guard_energy: float = 100
var guard_lock: float = 0
var target_name: String = ""
var target_health: float = 100
var fighter_indicators: Array[Dictionary] = []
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
var world_touches: Dictionary = {}
var gestures: Array[Dictionary] = []
var touch_picker: Callable
var grab_warning: float = 0
var touch_guide: Dictionary = {}
var last_touch_button: String = ""
var last_touch_position: Vector2 = Vector2.ZERO
var menu_open: bool = false
const HOLD_MS := 300
const DRAG_DISTANCE := 18.0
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
		world_touches.clear()
		gestures.clear()
		menu_open = false
		stick_id = -1
		touch_move = Vector2.ZERO

func set_phase(next_phase: int) -> void:
	if phase == next_phase: return
	phase = next_phase
	held.clear()
	pending.clear()
	world_touches.clear()
	gestures.clear()
	menu_open = false
	stick_id = -1
	touch_move = Vector2.ZERO

func button_specs() -> Array[Dictionary]:
	var right: float = size.x-68
	var bottom: float = size.y-72
	var duel: bool = phase == FutsalRules.Phase.DUEL
	var specs: Array[Dictionary] = [
		{"id":"shoot" if not duel and has_ball else "heavy","label":"SKOTT" if not duel and has_ball else "SPARK","at":Vector2(right,bottom),"r":50.0},
		{"id":"pass" if not duel and has_ball else "light","label":"PASS" if not duel and has_ball else "SLAG","at":Vector2(right-100,bottom),"r":38.0},
		{"id":"jump","label":"HOPP","at":Vector2(right,bottom-108),"r":39.0},
		{"id":"menu","label":"•••","at":Vector2(size.x-48,164),"r":30.0}
	]
	if duel or not has_ball:
		specs.append({"id":"guard","label":"BLOCK","at":Vector2(right-99,bottom-99),"r":38.0})
	if not duel:
		specs.append({"id":"switch","label":"BYT","at":Vector2(right-192,bottom),"r":32.0})
		if not has_ball:
			specs.append({"id":"slide","label":"GLID","at":Vector2(right-192,bottom-90),"r":32.0})
	if menu_open:
		for i: int in range(5):
			var id: String = ["dodge","special","camera","quality","target"][i]
			var title: String = ["DUCKA","SUPER","KAMERA","GFX","SIKTA"][i]
			specs.append({"id":id,"label":title,"at":Vector2(size.x-133,208+i*65),"r":28.0})
	return specs

func sprinting() -> bool:
	return down("sprint") or (touch_seen and touch_move.length() > .88)

func collect_holds() -> void:
	var now := Time.get_ticks_msec()
	for index: Variant in world_touches.keys():
		var touch: Dictionary = world_touches[index]
		if not touch["dragged"] and not touch["sent"] and now-int(touch["time"])>=HOLD_MS:
			if not str(touch["intent"].get("kind","" )).begins_with("self_"):
				gestures.append({"position":touch["start"],"hold":true,"intent":touch["intent"]})
			touch["sent"] = true
			world_touches[index] = touch

func grab_held() -> bool:
	for touch: Dictionary in world_touches.values():
		if not touch["dragged"] and str(touch["intent"].get("kind","" )).begins_with("self_") and Time.get_ticks_msec()-int(touch["time"])>=HOLD_MS:
			return true
	return false

func take_gestures() -> Array[Dictionary]:
	collect_holds()
	var result := gestures.duplicate()
	gestures.clear()
	return result

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		touch_seen = true
		if touch.pressed and not touch.canceled:
			last_touch_position = touch.position
			if phase == FutsalRules.Phase.FINISHED:
				pending["restart"] = true
				return
			var used := false
			for button: Dictionary in button_specs():
				if touch.position.distance_to(button["at"]) < float(button["r"])+8:
					var id: String = button["id"]
					last_touch_button = id
					if id == "menu":
						menu_open = not menu_open
					else:
						held[touch.index] = id
						if id == "guard": pending["guard_tap"] = true
						else: pending[id] = true
						if menu_open: menu_open = false
					used = true
					break
			if used: return
			if menu_open:
				menu_open = false
				return
			if touch.position.x < 220 and touch.position.y > size.y-220 and stick_id < 0:
				stick_id = touch.index
				stick_center = touch.position
				touch_move = Vector2.ZERO
			elif touch.position.y > 125:
				var intent: Dictionary = touch_picker.call(touch.position) if touch_picker.is_valid() else {}
				world_touches[touch.index] = {"start":touch.position,"last":touch.position,"time":Time.get_ticks_msec(),"dragged":false,"sent":false,"intent":intent}
		else:
			if touch.index == stick_id:
				stick_id = -1
				touch_move = Vector2.ZERO
			held.erase(touch.index)
			if world_touches.has(touch.index):
				var tracked: Dictionary = world_touches[touch.index]
				if not touch.canceled and not tracked["dragged"] and not tracked["sent"]:
					gestures.append({"position":tracked["start"],"hold":Time.get_ticks_msec()-int(tracked["time"])>=HOLD_MS,"intent":tracked["intent"]})
				world_touches.erase(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == stick_id:
			touch_move = ((drag.position-stick_center)/65.0).limit_length(1.0)
		elif world_touches.has(drag.index):
			var tracked: Dictionary = world_touches[drag.index]
			if not tracked["sent"] and (tracked["dragged"] or drag.position.distance_to(tracked["start"]) > DRAG_DISTANCE):
				var last: Vector2 = tracked["last"] if tracked["dragged"] else tracked["start"]
				camera_drag += (drag.position.x-last.x)*.006
				tracked["dragged"] = true
			tracked["last"] = drag.position
			world_touches[drag.index] = tracked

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
	panel(Rect2(18,18,205,108),Color(0.055,0.10,0.16,0.94))
	text_at(player_name.to_upper(),Vector2(30,41),180,18,LIGHT,HORIZONTAL_ALIGNMENT_LEFT)
	bar(Vector2(30,49),179,health,RED)
	bar(Vector2(30,64),179,stamina,GOLD)
	bar(Vector2(30,79),179,guard_energy,BLUE if guard_lock<=0 else RED)
	text_at("BOLLÄGARE" if has_ball else ("HP · STAMINA · BLOCK" if guard_lock<=0 else "BLOCK EXHAUSTED"),Vector2(30,108),180,12,Color("#a8b7c9"),HORIZONTAL_ALIGNMENT_LEFT)
	if not target_name.is_empty():
		panel(Rect2(size.x-223,18,205,77),Color(0.055,0.10,0.16,0.94))
		text_at(target_name.to_upper(),Vector2(size.x-211,45),180,18,GOLD)
		bar(Vector2(size.x-211,56),179,target_health,RED)
		text_at("TARGET LOCK",Vector2(size.x-211,82),180,12)
	elif duel:
		panel(Rect2(size.x-223,18,205,77),Color(0.055,0.10,0.16,0.94))
		text_at(rival_name.to_upper(),Vector2(size.x-211,45),180,19)
		bar(Vector2(size.x-211,56),179,rival_health,RED)
		text_at("DUEL HP",Vector2(size.x-211,82),180,12)
	else:
		text_at(profile_status,Vector2(size.x-248,35),230,12,Color("#a8b7c9"),HORIZONTAL_ALIGNMENT_RIGHT)
	for item: Dictionary in fighter_indicators:
		var at: Vector2 = item["at"]
		draw_rect(Rect2(at-Vector2(31,2),Vector2(62,7)),Color("#111d2b"))
		draw_rect(Rect2(at-Vector2(29,0),Vector2(58*clampf(float(item["health"])/100,0,1),3)),RED if item["enemy"] else BLUE)
		if bool(item["locked"]):
			var chest: Vector2 = item["chest"]
			draw_arc(chest,25,-.6,.6,20,GOLD,2,true)
			draw_arc(chest,25,PI-.6,PI+.6,20,GOLD,2,true)
	if not message.is_empty():
		panel(Rect2(cx-275,117,550,78),Color(0.055,0.10,0.16,0.91))
		text_at(message,Vector2(cx-265,153),530,29,GOLD)
		text_at(submessage,Vector2(cx-265,181),530,15)
	if touch_seen:
		if touch_guide.has("base"):
			var base: Vector2 = touch_guide["base"]
			var top: Vector2 = touch_guide["top"]
			var upper := base.lerp(top,.74)
			var lower := base.lerp(top,.23)
			for guide: Dictionary in [{"at":upper,"label":"SLAG"},{"at":lower,"label":"SPARK"}]:
				var at: Vector2 = guide["at"]
				var label_at := at-Vector2(92,11)
				draw_line(label_at+Vector2(48,11),at,Color(1,.83,.47,.65),1.5,true)
				panel(Rect2(label_at,Vector2(48,22)),Color(0.055,0.10,0.16,0.78))
				text_at(guide["label"],label_at+Vector2(0,15),48,12,GOLD)
		var center := stick_center if stick_id >= 0 else Vector2(110,size.y-112)
		draw_circle(center,77,Color(0.04,0.10,0.18,0.60))
		draw_arc(center,77,0,TAU,48,Color("#c1d0df"),2,true)
		draw_circle(center+touch_move*54,31,Color(0.80,0.88,0.96,0.68))
		for spec: Dictionary in button_specs():
			var at: Vector2 = spec["at"]
			var rad: float = spec["r"]
			var id: String = spec["id"]
			draw_circle(at,rad,Color(0.94,0.69,0.27,0.87) if id in ["shoot","heavy"] else Color(0.08,0.15,0.23,0.84))
			draw_arc(at,rad,0,TAU,40,GOLD if id=="guard" and grab_warning>0 else Color("#c1d0df"),4 if id=="guard" and grab_warning>0 else 2,true)
			if id=="slide" and slide_recovery>0:
				draw_arc(at,rad-3,-PI/2,-PI/2+TAU*(1-clampf(slide_recovery/.5,0,1)),40,GOLD,4,true)
			if id=="guard":
				var shield := PackedVector2Array([at+Vector2(-9,-12),at+Vector2(9,-12),at+Vector2(8,0),at+Vector2(0,6),at+Vector2(-8,0)])
				draw_colored_polygon(shield,GOLD if grab_warning>0 else LIGHT)
				text_at("BLOCK",at+Vector2(-rad,20),rad*2,12)
			else: text_at(spec["label"],at+Vector2(-rad,5),rad*2,15,DARK if id in ["shoot","heavy"] else LIGHT)
		panel(Rect2(cx-278,size.y-38,556,34),Color(0.055,0.10,0.16,0.90))
		var touch_help := "SKOTT · PASS · HOPP · BYT" if has_ball else "Ben: spark · huvud: slag · håll dig själv: grepp"
		text_at(touch_help,Vector2(cx-275,size.y-15),550,16,LIGHT)
	else:
		panel(Rect2(cx-410,size.y-52,820,34),Color(0.055,0.10,0.16,0.90))
		var help: String = "WASD Rör · J/K Slå/sparka · L Block · H Hopp · U Grepp · T Sikta" if duel else "WASD Rör · Space Skott · F Pass · Shift+K Glid · H+K Flykick · U Grepp · Tab Byt"
		text_at(help,Vector2(cx-405,size.y-29),810,15)
		text_at(camera_name+" · R Restart · G Quality",Vector2(15,size.y-15),240,12,Color("#9eb2c7"),HORIZONTAL_ALIGNMENT_LEFT)
	if grab_warning>0:
		panel(Rect2(cx-160,205,320,44),Color(0.40,0.12,0.08,0.96))
		text_at("GREPP!  ·  BLOCKERA" if touch_seen else "GRAB!  ·  BLOCK (L)",Vector2(cx-155,230),310,19,GOLD)
		draw_rect(Rect2(cx-145,238,290*clampf(grab_warning/.4,0,1),4),GOLD)
