class_name LavaHazardZone
extends Area3D

## Vùng dung nham gây sát thương và đưa Foxy về vị trí đứng an toàn gần nhất.
## Đặt bên dưới các phiến đá nhảy parkour (`BasaltSteppingStone`) trên Sông Dung Nham.
## Dùng chung cho nước và đáy khe núi: `damage_amount` = 0 → chỉ đưa về (checkpoint gần nhất), không mất máu.

## 0 = không trừ máu, không có phản ứng trúng đòn (nước, đáy khe)
@export var damage_amount: int = 15
@export var safe_return_pos: Vector3 = Vector3.ZERO
@export var burn_cooldown: float = 0.85
@export var hazard_message: String = "Chạm dung nham nóng rực!"
@export var prefer_last_safe_pos: bool = false
@export var return_to_nearest_checkpoint: bool = false
@export var max_checkpoint_dist: float = 80.0
## Chỉ xét checkpoint người chơi đã chạm (không đưa vượt lên checkpoint phía trước); chưa chạm cái nào thì xét hết
@export var reached_checkpoints_only: bool = false
## Hoạt ảnh rơi (dùng chung với KillZone 3 map kia – Level.fall_to / FallDeathFx): "auto" = dung nham nếu
## `damage_amount` > 0, khe / sương / vực theo tên (gorge, mist, khe, vuc), còn lại là nước
@export_enum("auto", "water", "void", "lava") var fall_kind := "auto"

var _cd: float = 0.0
var _last_safe_pos: Vector3 = Vector3.ZERO
var _has_safe_pos: bool = false


func _ready() -> void:
	add_to_group("lava_hazard")
	collision_mask |= 4
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _cd > 0.0:
		_cd -= delta
	var ps := get_tree().get_nodes_in_group("player")
	if ps.is_empty():
		return
	var p := ps[0] as CharacterBody3D
	if p == null or not is_instance_valid(p):
		return
	if p.is_on_floor() and not overlaps_body(p):
		# Chỉ lưu điểm an toàn khi không đang đứng sát mép dung nham
		if global_position.distance_to(p.global_position) > 4.0:
			_last_safe_pos = p.global_position
			_has_safe_pos = true


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("enemy") and body.has_method("respawn_to_home"):
		if not body.has_method("can_hazard_respawn") or bool(body.call("can_hazard_respawn")):
			body.call("respawn_to_home", &"lava" if damage_amount > 0 else &"water")
		return
	if _cd > 0.0 or not body.is_in_group("player"):
		return
	trigger_burn(body)


func trigger_burn(body: Node3D) -> void:
	_cd = burn_cooldown
	if damage_amount > 0:
		Sfx.play_3d(&"water_splash", body.global_position, -1.5, 0.08, 0.72)
	else:
		Sfx.play_3d(&"water_splash", body.global_position, -2.5, 0.08, 1.0)
	var health := body.get_node_or_null("Health")
	if damage_amount > 0 and health != null and health.has_method("damage"):
		health.call("damage", damage_amount, global_position)
	# Hết máu vì dung nham → Level chạy hoạt ảnh gục ngã tại chỗ, không dịch chuyển xác đi
	if health != null and int(health.get("hp")) <= 0:
		return
	var dest := Vector3.ZERO
	var from_checkpoint := false
	if return_to_nearest_checkpoint:
		var cp_pos: Variant = _find_nearest_checkpoint_pos(body.global_position)
		if cp_pos is Vector3:
			dest = cp_pos as Vector3
			from_checkpoint = true
	if dest == Vector3.ZERO:
		dest = _last_safe_pos if (prefer_last_safe_pos and _has_safe_pos) else (safe_return_pos if safe_return_pos != Vector3.ZERO else _last_safe_pos)
	var final_dest: Variant = null
	if dest != Vector3.ZERO:
		final_dest = dest if from_checkpoint else (dest + Vector3(0.0, 0.35, 0.0))
	# Đang chơi thật: hoạt ảnh rơi như KillZone (nước bắn / chìm, màn tối có chữ, vòng sáng chỗ quay về)
	var level := _level_of(body)
	if level != null and bool(level.call("fall_to", body, _kind(), final_dest)):
		return
	get_tree().call_group("hud", "flash_message", hazard_message, 1.5)
	if dest != Vector3.ZERO and body is CharacterBody3D:
		(body as CharacterBody3D).velocity = Vector3.ZERO
		body.global_position = dest if from_checkpoint else (dest + Vector3(0.0, 0.35, 0.0))
		# Đo lại độ cao rơi từ chỗ mới – không thì đáp xuống checkpoint thấp hơn bị trừ máu rơi cao
		if "_air_top_y" in body:
			body.set("_air_top_y", body.global_position.y)


func _kind() -> String:
	if fall_kind != "auto":
		return fall_kind
	if damage_amount > 0:
		return "lava"
	var n := String(name).to_lower()
	for w in ["gorge", "mist", "khe", "vuc", "chasm"]:
		if n.contains(w):
			return "void"
	return "water"


func _level_of(body: Node) -> Node:
	var n := body.get_parent()
	while n != null:
		if n.has_method("fall_to"):
			return n
		n = n.get_parent()
	return null


func _find_nearest_checkpoint_pos(from_pos: Vector3) -> Variant:
	var best_cp: Node3D = null
	var best_dist := max_checkpoint_dist if max_checkpoint_dist > 0.0 else INF
	var cps := get_tree().get_nodes_in_group("checkpoint")
	if reached_checkpoints_only:
		var reached := cps.filter(func(c: Node) -> bool: return bool(c.get("activated")))
		if not reached.is_empty():
			cps = reached
	for n in cps:
		var cp := n as Node3D
		if cp == null or not is_instance_valid(cp):
			continue
		var d := from_pos.distance_to(cp.global_position)
		if d <= best_dist:
			best_dist = d
			best_cp = cp
	if best_cp == null:
		return null
	if best_cp.has_method("get_respawn_position"):
		return best_cp.call("get_respawn_position")
	return best_cp.global_position + Vector3(0.0, 0.35, 0.0)
