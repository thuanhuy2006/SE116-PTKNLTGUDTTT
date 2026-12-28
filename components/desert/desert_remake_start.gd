extends Node

## Scene chơi thử: chạy thẳng (F6) là chơi lại từ đầu – bỏ quái đã hạ / điểm lưu của lần trước, cầm sẵn Quạt.

func _enter_tree() -> void:
	var lv := SandTravel.level_of(self)
	var sm := get_node_or_null("/root/SaveManager")
	if lv and sm and lv.scene_file_path != "":
		# F6: màn vào cây TRƯỚC khi SaveManager đọc file lưu → phải đọc trước, xóa rồi ghi ngay, không thì tiến trình cũ quay lại
		if not sm.is_node_ready():
			sm.call("_ready")
		Level.reset_map_progress(sm, lv.scene_file_path)
		sm.call("flush")


func _ready() -> void:
	_give_fan.call_deferred()


func _give_fan() -> void:
	var f := SandTravel.foxy_of(get_tree())
	if f and f.current_weapon != Foxy3D.WEAPON_FAN:
		f.switch_weapon(Foxy3D.WEAPON_FAN)
