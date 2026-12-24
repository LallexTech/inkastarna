class_name FutsalControls
extends RefCounted

const ACTIONS: Dictionary = {
	"up":[KEY_W,KEY_UP],"down":[KEY_S,KEY_DOWN],
	"left":[KEY_A,KEY_LEFT],"right":[KEY_D,KEY_RIGHT],
	"shoot":[KEY_SPACE],"pass":[KEY_F],"sprint":[KEY_SHIFT],
	"light":[KEY_J],"heavy":[KEY_K],"guard":[KEY_L],
	"dodge":[KEY_E],"switch":[KEY_TAB],"special":[KEY_Q],
	"jump":[KEY_H],"target":[KEY_T],"grab":[KEY_U],
	"fight_heavy":[],
	"touch_leg":[],"headbutt":[KEY_N],"guard_tap":[],
	"slide":[],
	"restart":[KEY_R],"quality":[KEY_G],"camera":[KEY_V],"watch":[KEY_C],"leave":[KEY_ESCAPE]
}
const PAD: Dictionary = {
	"shoot":JOY_BUTTON_A,"pass":JOY_BUTTON_X,"sprint":JOY_BUTTON_LEFT_SHOULDER,
	"light":JOY_BUTTON_X,"heavy":JOY_BUTTON_Y,"guard":JOY_BUTTON_RIGHT_SHOULDER,
	"dodge":JOY_BUTTON_B,"switch":JOY_BUTTON_LEFT_STICK,"special":JOY_BUTTON_RIGHT_STICK,
	"jump":JOY_BUTTON_DPAD_DOWN,"target":JOY_BUTTON_DPAD_UP,"grab":JOY_BUTTON_DPAD_LEFT,
	"restart":JOY_BUTTON_START
}

static func install() -> void:
	for name: String in ACTIONS:
		var action := StringName(name)
		if InputMap.has_action(action): continue
		InputMap.add_action(action)
		for code: int in ACTIONS[name]:
			var key := InputEventKey.new()
			key.physical_keycode = code
			InputMap.action_add_event(action,key)
		if PAD.has(name):
			var pad := InputEventJoypadButton.new()
			pad.button_index = PAD[name]
			InputMap.action_add_event(action,pad)

static func movement(touch: Vector2) -> Vector3:
	var vector := Input.get_vector("left","right","up","down")
	var pads: Array[int] = Input.get_connected_joypads()
	if not pads.is_empty():
		var stick := Vector2(Input.get_joy_axis(pads[0],JOY_AXIS_LEFT_X),Input.get_joy_axis(pads[0],JOY_AXIS_LEFT_Y))
		if stick.length() > 0.2: vector = stick
	if touch.length() > 0.06: vector = touch
	return Vector3(vector.x,0,vector.y).limit_length(1.0)
