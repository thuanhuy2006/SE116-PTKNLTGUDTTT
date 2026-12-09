@tool
extends EditorScript

# Tên action: danh sách phím (physical keycode)
const ACTIONS := {
	"right":    [KEY_RIGHT, KEY_D],
	"left":     [KEY_LEFT, KEY_A],
	"up":       [KEY_W, KEY_UP],
	"down":     [KEY_S, KEY_DOWN],
	"jump":     [KEY_SPACE],
	"attack":   [KEY_J],
	"shoot":	[KEY_K],
	"dash": [KEY_SHIFT],
	"echo":        [KEY_Q, KEY_O],
	"echo_cancel": [KEY_R],
	"ultimate":    [KEY_Q],
	"time_switch": [KEY_U],
	"interact":  [KEY_E],
	"skill_e":   [KEY_E],
	"weapon_sword":  [KEY_1, KEY_KP_1],
	"weapon_fan":    [KEY_2, KEY_KP_2],
	"weapon_gun":    [KEY_3, KEY_KP_3],
	"weapon_hammer": [KEY_4, KEY_KP_4],
}
const MOUSE_ACTIONS := {
	"attack": [MOUSE_BUTTON_LEFT],
	"dash":   [MOUSE_BUTTON_RIGHT],
}
const DEADZONE := 0.2


func _run() -> void:
	for action: String in ACTIONS:
		var events: Array[InputEvent] = []
		for key: Key in ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			events.append(ev)
		if MOUSE_ACTIONS.has(action):
			for btn: MouseButton in MOUSE_ACTIONS[action]:
				var mev := InputEventMouseButton.new()
				mev.button_index = btn
				events.append(mev)

		ProjectSettings.set_setting("input/" + action, {
			"deadzone": DEADZONE,
			"events": events,
		})

	var err := ProjectSettings.save()
	if err == OK:
		print("Đã ghi %d action vào Input Map." % ACTIONS.size())
	else:
		push_error("Lỗi khi lưu project.godot: %s" % error_string(err))
