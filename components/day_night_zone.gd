class_name DayNightZone
extends Area3D

## Khu ngày đêm (GDD 3.8, 9.5): chỉ khi Foxy đứng trong khu thì phím `time_switch` mới đổi được giờ.
## Rời khu: cả màn trở lại ban ngày nhưng khu NHỚ trạng thái của nó; quay lại thì khu khôi phục giờ đã chọn.
## Vật đổi theo giờ (DayNightObject) và quái đêm (NightSpawner) đặt bên trong khu.
## Màn có khu này phải tắt `handle_input` của `day_night_cylce.gd` (đèn mặt trời).
## Hình khối khu: CollisionShape3D con (thường là BoxShape3D cao để phủ hết chiều cao).
## Năng lượng đổi giờ (`use_charges`): mỗi lần đổi tốn 1 nấc; hết nấc thì phải đứng lên Đền Nhật Nguyệt
## (SunMoonShrine) để nạp lại (`recharge()`). Vùng khóa (`lock_rects`, ví dụ mê cung trong sương) không đổi giờ được.

signal player_entered
signal player_exited
signal zone_time_changed(night: bool)

## Tên hiển thị trên HUD
@export var zone_name := "Khu ngày đêm"
## Trạng thái ban đầu của khu
@export var start_night := false
## Đổi giờ tốn năng lượng (nạp ở Đền Nhật Nguyệt)
@export var use_charges := false
@export var max_charges := 1
@export_multiline var empty_text := "Hết năng lượng đổi ngày đêm – đứng lên Đền Nhật Nguyệt để nạp."
## Vùng không đổi giờ được: (x0, z0, x1, z1) mét thế giới
@export var lock_rects: Array[Vector4] = []
@export_multiline var lock_text := "Sương quá dày – không thấy trời để đổi ngày đêm."

signal charges_changed(charges: int)

var player_inside := false
var zone_night := false
var charges := 0
var _player: Node3D


func _ready() -> void:
	add_to_group("day_night_zone")
	collision_layer = 0
	collision_mask = 1 | 2
	monitorable = false
	zone_night = bool(SaveManager.get_node_state(self, start_night))
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


func _unhandled_input(event: InputEvent) -> void:
	if not player_inside or not InputMap.has_action("time_switch"):
		return
	if event.is_action_pressed("time_switch"):
		toggle()
		get_viewport().set_input_as_handled()


func _get_day_night() -> Node:
	if is_inside_tree():
		return get_node_or_null("/root/DayNight")
	return null


func toggle() -> void:
	var dn := _get_day_night()
	if dn != null and bool(dn.get("is_switching")):
		return
	if _player and is_locked(_player.global_position):
		get_tree().call_group("hud", "flash_message", lock_text, 2.0)
		return
	var current_night := bool(dn.get("is_night")) if dn != null else zone_night
	# Vùng canh (EnemyClearSource.guard_rect): chặn gọi trời sáng khi quái đêm canh lối còn sống,
	# hoặc cho đổi về đêm miễn phí nếu đang kẹt ở ban ngày (tránh kẹt vĩnh viễn sau mê cung Rừng trăng)
	var free := false
	if _player:
		for g in get_tree().get_nodes_in_group(&"day_night_guard"):
			if not g.has_method(&"time_switch_rule"):
				continue
			var rule := int(g.call(&"time_switch_rule", self, _player.global_position, current_night))
			if rule == 1:
				get_tree().call_group("hud", "flash_message", str(g.get("guard_text")), 2.4)
				return
			if rule == 2:
				free = true
				get_tree().call_group("hud", "flash_message", str(g.get("guard_free_text")), 2.4)
	if use_charges and not free:
		if charges <= 0:
			get_tree().call_group("hud", "flash_message", empty_text, 2.2)
			return
		charges -= 1
		charges_changed.emit(charges)
	zone_night = not current_night
	SaveManager.set_node_state(self, zone_night)
	if dn != null:
		dn.call("set_night", zone_night)
	Sfx.play(&"day_night_switch", -1.0, 0.03)
	zone_time_changed.emit(zone_night)


func _on_enter(b: Node3D) -> void:
	if not b.is_in_group("player"):
		return
	player_inside = true
	_player = b
	player_entered.emit()
	var dn := _get_day_night()
	var dn_night := bool(dn.get("is_night")) if dn != null else false
	if zone_night != dn_night:
		_set_when_ready(zone_night)
	if use_charges:
		get_tree().call_group("hud", "flash_message", "%s – đứng lên Đền Nhật Nguyệt để nạp năng lượng, rồi bấm Q đổi ngày / đêm" % zone_name, 2.6)
	else:
		get_tree().call_group("hud", "flash_message", "%s – bấm Q để đổi ngày / đêm" % zone_name, 2.2)


func _on_exit(b: Node3D) -> void:
	if not b.is_in_group("player"):
		return
	player_inside = false
	player_exited.emit()
	var dn := _get_day_night()
	var dn_night := bool(dn.get("is_night")) if dn != null else false
	if dn_night:
		_set_when_ready(false)


## Đang đổi giờ dở thì chờ xong rồi mới đổi
func _set_when_ready(night: bool) -> void:
	var dn := _get_day_night()
	while dn != null and bool(dn.get("is_switching")):
		await get_tree().process_frame
	if (player_inside and night != zone_night) or (not player_inside and night):
		return
	if dn != null:
		dn.call("set_night", night)


## Đặt giờ của khu từ sự kiện (không tốn nấc, bỏ qua vùng khóa) – ví dụ hạ xong bầy sói thì trời sáng
func force_time(night: bool) -> void:
	zone_night = night
	if player_inside:
		_set_when_ready(night)
	zone_time_changed.emit(zone_night)


## Nạp đầy năng lượng đổi giờ (Đền Nhật Nguyệt). Trả về true nếu có nạp thêm.
func recharge() -> bool:
	if charges >= max_charges:
		return false
	charges = max_charges
	charges_changed.emit(charges)
	return true


## Vị trí nằm trong vùng khóa đổi giờ
func is_locked(pos: Vector3) -> bool:
	for r in lock_rects:
		if pos.x >= r.x and pos.x <= r.z and pos.z >= r.y and pos.z <= r.w:
			return true
	return false


## Vị trí `pos` có nằm trong khu không
func contains(pos: Vector3) -> bool:
	for c in get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			var cs := c as CollisionShape3D
			var local := cs.global_transform.affine_inverse() * pos
			var half := ((cs.shape as BoxShape3D).size) / 2.0
			if absf(local.x) <= half.x and absf(local.y) <= half.y and absf(local.z) <= half.z:
				return true
	return false
