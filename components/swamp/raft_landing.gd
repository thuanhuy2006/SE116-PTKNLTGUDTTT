class_name RaftLanding
extends Node3D

## Chỗ bè cập bến ở map Đầm lầy (trận bè mở màn ngay trong swamp.tscn): gốc node = tâm bè khi đã cập (mép bắc bè chạm
## cầu ván `Ben_Be` cuối dốc bùn xuống từ bãi A Bến Cổ ①).
## - Lúc đánh: bè (`raft` – SwampRaft) đứng yên giữa nước phía nam Bến Cổ, cảnh hai bờ (`SwampDrift`) trôi qua → cảm giác
##   bè đang trôi. Nhóm `stage` (bè + chỗ nấp ếch + cảnh trôi + trận) luôn nổi theo mực nước thật của hồ ① (hạ / dâng sau
##   này bè vẫn nằm trên mặt nước).
## - `approach(drift, cruise)` (KillCountEncounter gọi khi thắng): cảnh trôi dừng NGAY, đồng thời bè bắt đầu chạy THẬT
##   về phía bắc với đúng tốc độ trôi lúc đó (chuyển động nhìn thấy liền mạch), tăng dần lên `cruise` m/s rồi phanh
##   `brake` m/s² dừng đúng chỗ cập → `docked`. Điểm hồi sinh chuyển lên bờ (`land_point`) ngay khi bắt đầu cập.
## - `set_arrived()`: đặt bè ở bến ngay (debug / test). Foxy bước lên bờ (vùng quanh `land_point`) → `landed` + HUD.
## Bè là AnimatableBody3D (sync_to_physics) → Foxy đứng trên bè được chở theo.

signal docked
signal landed

@export var raft: NodePath
## Node chứa toàn bộ trận bè – y luôn = mực nước hồ ở chỗ đó
@export var stage: NodePath
## Chỗ đứng trên bờ sau khi cập (tọa độ thế giới) – điểm hồi sinh mới + vùng báo "đặt chân lên bờ"
@export var land_point := Vector3.ZERO
@export var accel := 0.6
@export var brake := 0.6

var arrived := false
var _approaching := false
var _v := 0.0
var _cruise := 3.4
var _landed := false


func _ready() -> void:
	var zone := Area3D.new()
	zone.name = "LandZone"
	zone.collision_layer = 0
	zone.collision_mask = 1 | 2
	zone.monitorable = false
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(10.0, 4.0, 8.0)
	cs.shape = bs
	zone.add_child(cs)
	add_child(zone)
	zone.global_position = land_point
	zone.body_entered.connect(_on_land)


func _raft() -> Node3D:
	return get_node_or_null(raft) as Node3D


func land_spawn() -> Vector3:
	return land_point + Vector3.UP * 0.5


func approach(drift: Node, cruise: float) -> void:
	_cruise = cruise
	_v = float(drift.get("speed")) if drift else 2.2
	if drift and drift.has_method("set_speed_now"):
		drift.call("set_speed_now", 0.0)
	var lv := _level()
	if lv:
		lv.set("respawn_position", land_spawn())
	_approaching = true


func set_arrived() -> void:
	var r := _raft()
	if r:
		r.global_position = Vector3(global_position.x, r.global_position.y, global_position.z)
		r.set("travel_speed", 0.0)
	_approaching = false
	arrived = true


func _physics_process(delta: float) -> void:
	_follow_water()
	if not _approaching:
		return
	var r := _raft()
	if r == null:
		_approaching = false
		return
	var to := Vector2(global_position.x - r.global_position.x, global_position.z - r.global_position.z)
	var dist := to.length()
	if dist <= _v * delta + 0.01:
		set_arrived()
		docked.emit()
		return
	# phanh sao cho dừng đúng chỗ cập; còn xa thì tăng dần lên tốc độ cập bến
	var stop_d := _v * _v / (2.0 * brake)
	if dist <= stop_d:
		_v = maxf(_v - brake * delta, 0.25)
	else:
		_v = minf(_v + accel * delta, _cruise)
	var step := to.normalized() * _v * delta
	r.global_position += Vector3(step.x, 0.0, step.y)
	r.set("travel_speed", _v)


## Cả trận bè nổi theo mực nước thật của hồ (mực đổi sau này – bè đã cập vẫn nằm trên mặt nước)
func _follow_water() -> void:
	var st := get_node_or_null(stage) as Node3D
	if st == null:
		return
	var lm := SwampLakeMap.find(get_tree())
	var c := lm.ctrl_at(st.global_position) if lm else null
	if c:
		var wy := float(c.call("water_y"))
		if not is_equal_approx(st.global_position.y, wy):
			st.global_position.y = wy


func _on_land(b: Node3D) -> void:
	if _landed or not arrived or not b.is_in_group("player"):
		return
	_landed = true
	get_tree().call_group("hud", "flash_message", "Đặt chân lên Bến Cổ!", 2.5)
	landed.emit()


func _level() -> Node:
	var n: Node = self
	while n:
		if "respawn_position" in n:
			return n
		n = n.get_parent()
	return null
