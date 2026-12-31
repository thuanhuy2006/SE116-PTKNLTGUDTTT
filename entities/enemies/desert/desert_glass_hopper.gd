@tool
class_name DesertGlassHopper
extends ForestEnemy

## Bọ Nhảy Thủy Tinh (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Vừa · Nhảy đè. Khối pha lê ba chân: thấy Foxy
## trong tầm `attack_range` thì thụp người, vòng đỏ hiện ở CHỖ FOXY ĐỨNG (bám theo tới lúc khóa) rồi bật nhảy theo
## cung đáp xuống đúng vòng đó – ai còn trong vòng `land_radius` thì mất máu. Đáp xong cắm chân xuống cát đứng yên
## `recover_time` giây (lúc phản công). Né: rời khỏi vòng đỏ khi nó đã khóa.
## KHẮC KIẾM (map Sa mạc → cần Quạt): vỏ pha lê – Kiếm chỉ gây `sword_mult` sát thương và mỗi chuỗi chém bắn mảnh
## pha lê ngược vào Foxy đứng sát. Quạt (đòn quạt hoặc gió / lốc) LẬT NGỬA nó: nằm giãy `flip_time` giây, nhận
## `flipped_mult` sát thương từ mọi vũ khí – lúc đó chém bằng Kiếm mới đau.

## Thời gian bay (giây) – càng dài càng dễ né
@export var leap_time := 0.62
@export var land_radius := 2.2
## Nhảy xa nhất (m) tính từ chỗ đứng
@export var max_leap := 7.5
@export_group("Khắc chế")
@export var sword_mult := 0.35
@export var shard_damage := 5
@export var flip_time := 2.6
@export var flipped_mult := 1.5

const GLASS := Color(0.5, 0.88, 0.98)

var _target := Vector3.ZERO
var _landed := false
var _land_t := 0.0
var _mark: MeshInstance3D
var _flipped := false
var _flip_tw: Tween


func _init() -> void:
	role = Role.GUARD
	display_name = "Bọ Nhảy Thủy Tinh"
	model_path = "res://assets/models/enemies/desert/glass_hopper/glass_hopper.glb"
	size_class = SizeClass.MEDIUM
	max_hp = 40.0
	damage = 10
	move_speed = 3.2
	attack_range = 6.0
	windup_time = 0.8
	recover_time = 1.2
	detect_radius = 9.0
	leash_radius = 14.0
	patrol_radius = 2.5
	knockback_strength = 4.5


func body_radius() -> float:
	return 0.42

func body_height() -> float:
	return 1.0


func attack_anim_time() -> float:
	return leap_time + 0.15


func attack_controls_velocity() -> bool:
	return true


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.2, 0.28, 0.4), Vector3(0, 0.55, 0), Vector3.ONE * 0.5)
	add_part(cone(0.16, 0.6, 5), Color(0.45, 0.85, 0.95), Vector3(0, 0.95, -0.05))


func _set_state(s: State) -> void:
	super(s)
	if _mark and s != State.WINDUP and s != State.ATTACK:
		_mark.visible = false
	if _flipped and s != State.STUN:
		_set_flipped(false)


# ---------- Khắc chế: vỏ pha lê / lật ngửa ----------

func damage_multiplier(_hit_dir: Vector3) -> float:
	if _flipped:
		return flipped_mult
	if player_weapon() == W_SWORD:
		if _thorn_cd <= 0.0:
			ENEMY_SFX.act(self, ENEMY_SFX.CRYSTAL, 1.5, -4.0)
		thorns(shard_damage, 2.3, GLASS)
		return sword_mult
	return 1.0


func take_hit(amount: float, hit_dir: Vector3) -> void:
	var fan := player_weapon() == W_FAN
	super(amount, hit_dir)
	if fan:
		flip()


## Gió Quạt (sóng gió / lốc / gió quanh mình) – Foxy3D.apply_enemy_displacement gọi
func apply_wind_impulse(_vel: Vector3 = Vector3.ZERO) -> void:
	flip()


func is_flipped() -> bool:
	return _flipped


## Lật ngửa: choáng `flip_time` giây, chân chổng lên trời
func flip() -> void:
	if _flipped or is_steady() or state == State.DEAD or not active:
		return
	_release_token()
	velocity = Vector3.ZERO
	_set_state(State.STUN)
	_set_flipped(true)
	_burst(GLASS, 10)
	ENEMY_SFX.act(self, ENEMY_SFX.CRYSTAL, 1.5, -4.0)


func stun_duration() -> float:
	return flip_time if _flipped else super()


func _set_flipped(on: bool) -> void:
	_flipped = on
	var n: Node3D = model if model else body_pivot
	if n == null:
		return
	if _flip_tw:
		_flip_tw.kill()
	var base_y := model_offset.y if n == model else 0.0
	_flip_tw = create_tween().set_parallel()
	_flip_tw.tween_property(n, "rotation:z", PI if on else 0.0, 0.25).set_trans(Tween.TRANS_BACK)
	_flip_tw.tween_property(n, "position:y", base_y + (0.95 if on else 0.0), 0.25)


## Mặt đất dưới điểm `p` (không có thì trả về INF – ví dụ Foxy đang ở trên vực)
func _ground_under(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, p + Vector3.DOWN * 4.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3.INF


func _pick_target() -> void:
	if _player == null:
		return
	var to := _to_player()
	if to.length() > max_leap:
		to = to.normalized() * max_leap
	var g := _ground_under(global_position + to)
	if g != Vector3.INF and absf(g.y - global_position.y) < 2.5:
		_target = g


func _windup_start() -> void:
	super()
	_ring.visible = false
	if _mark == null:
		_mark = make_ground_ring(land_radius)
	_target = global_position
	_pick_target()
	_mark.visible = true


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	if not windup_locked():
		_pick_target()
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	var r := land_radius * (0.45 + 0.55 * k)
	_mark.global_position = _target + Vector3.UP * 0.06
	_mark.scale = Vector3(r, 0.05, r)


func _attack_start() -> void:
	super()
	_landed = false
	_land_t = 0.0
	var d := _target - global_position
	velocity.x = d.x / leap_time
	velocity.z = d.z / leap_time
	velocity.y = gravity * leap_time * 0.5 + d.y / leap_time
	if _mark:
		_mark.scale = Vector3(land_radius, 0.05, land_radius)


func _attack_update(delta: float) -> Vector3:
	if not _landed:
		if (_state_time > 0.15 and is_on_floor()) or _state_time > leap_time + 0.8:
			_landed = true
			velocity.x = 0.0
			velocity.z = 0.0
			shake_camera(0.16)
			_burst(Color(0.5, 0.88, 0.98), 12)
			ENEMY_SFX.act(self, ENEMY_SFX.PUNCH, 1.5, -5.0)
			try_hit_player(land_radius)
			if _mark:
				_mark.visible = false
	else:
		_land_t += delta
		velocity.x = 0.0
		velocity.z = 0.0
		if _land_t >= 0.25:
			end_attack()
	return Vector3.ZERO
