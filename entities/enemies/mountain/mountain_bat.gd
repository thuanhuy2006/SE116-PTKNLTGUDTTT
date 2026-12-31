@tool
class_name MountainBat
extends InfectedBee

## Dơi hang (map Núi, 12/2026 – chưa có trong GDD) – Nhỏ · Bay, Bầy (Role.PACK), PHỤC KÍCH. Kế thừa Ong rừng (bay lượn,
## bổ nhào cắn rồi ở sát đất `low_time` s – lúc dễ chém nhất).
## - Mới vào: TREO NGƯỢC ở độ cao `hang_height` (trần hang / vách đá; clip Hang), không lượn, không nhắm được bằng Kiếm.
## - Foxy tới gần `drop_radius` → cả đàn trong `flock_radius` quanh đó cùng thả mình xuống, rít lên rồi lượn vây.
## - Búa đập đất / sóng chấn trúng vùng bên dưới (Foxy3D.ambush_probe kind hammer) → đàn đang treo bị chấn RƠI BỊCH
##   xuống đất, choáng (đáp đất = land_stun, ×1,5 – Kiếm ×2).
## - Quạt thổi trúng dơi đang bay → rơi xuống đất (sẵn trong ForestEnemy.weapon_react cho quái bay).

@export var hang := true
@export var hang_height := 4.2
@export var drop_radius := 5.0
@export var flock_radius := 7.0

var _hanging := false


func _init() -> void:
	super()
	display_name = "Dơi hang"
	model_path = "res://assets/models/enemies/mountain/bat/bat.glb"
	model_offset = Vector3.ZERO
	infection = 0.0
	visual_scale = 1.0
	max_hp = 45.0
	damage = 6
	move_speed = 4.6
	hover_height = 1.6
	dive_speed = 11.0
	patrol_radius = 2.0
	detect_radius = 9.0


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	add_to_group("ambush")
	if hang:
		_set_hanging(true)


func _set_hanging(on: bool) -> void:
	_hanging = on
	if on:
		_alt = hang_height
		_bar.visible = false
	elif _alt > hover_height:
		_alt = hang_height


func is_hanging() -> bool:
	return _hanging


func _do_patrol(delta: float) -> Vector3:
	if _hanging:
		if _player_in_range(drop_radius):
			_drop_flock()
		return Vector3.ZERO
	return super(delta)


## Cả đàn treo quanh đây cùng thả xuống
func _drop_flock() -> void:
	for e in get_tree().get_nodes_in_group("ambush"):
		if e is MountainBat and (e as MountainBat).is_hanging() and (e as Node3D).global_position.distance_to(global_position) <= flock_radius:
			(e as MountainBat)._drop(false)


func _drop(stunned: bool) -> void:
	if not _hanging:
		return
	_hanging = false
	_burst(Color(0.45, 0.4, 0.5), 6)
	if stunned:
		reveal_stun(0.1)
		_launch(0.0, 0.6)    # rơi tự do xuống đất → choáng khi chạm đất
	else:
		play_once(&"Alert", 0.4)
		ENEMY_SFX.act(self, ENEMY_SFX.SCREECH, 1.5, -5.0)
		_set_state(State.CHASE)


func _move(want: Vector3, delta: float) -> void:
	if _hanging:
		velocity = Vector3.ZERO
		global_position.y = move_toward(global_position.y, _ground_y() + hang_height, 6.0 * delta)
		return
	super(want, delta)


func anim_for_state(speed: float) -> StringName:
	if _hanging:
		return &"Hang"
	return super(speed)


# ---------- Phục kích ----------
func is_ambush_hidden() -> bool:
	return _hanging and active and state != State.DEAD


func wake_ambush() -> void:
	if _hanging:
		_drop_flock()


func ambush_marker_pos() -> Vector3:
	return Vector3(global_position.x, _ground_y(), global_position.z)


func ambush_marker_radius() -> float:
	return 1.6


func ambush_hit(kind: StringName, _from: Vector3) -> bool:
	if kind != &"hammer" or not _hanging:
		return false
	_drop(true)
	return true
