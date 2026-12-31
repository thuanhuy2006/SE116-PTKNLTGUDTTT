@tool
class_name MountainLodestoneMite
extends ForestEnemy

## Mạt Từ Thạch (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Vừa · Nam châm. Con mạt sáu chân cõng khối đá từ, cực
## đỏ / xanh nhấp nháy. Đòn thường: vòng từ trường (`pull_radius`) HÚT Foxy về phía nó trong lúc gồng rồi đập
## xuống (vòng `slam_radius`). Khi đã tích từ (`_charge` ≥ `volley_from`): bắn trả cả chùm mảnh sắt hình quạt.
## KHẮC KIẾM + QUẠT + SÚNG (map Núi → cần Búa): đạn Súng bị khối từ HÚT VÀO – không mất máu, mỗi viên tích 1 nấc từ
## (tối đa `max_charge`) để bắn trả; Kiếm / Quạt chỉ gây `blade_mult` (lưỡi kim loại bị từ trường lệch đi).
## Búa đá đập gây `hammer_mult` và XẢ HẾT từ đã tích.

@export var pull_radius := 5.5
@export var pull_speed := 3.2
@export var slam_radius := 2.4
@export var shard_speed := 12.0
@export var shard_range := 12.0
@export var shard_damage := 8
@export_group("Khắc chế")
@export var blade_mult := 0.5
@export var hammer_mult := 1.3
@export var max_charge := 6
@export var volley_from := 3

const NORTH := Color(1.0, 0.3, 0.25)
const SOUTH := Color(0.3, 0.55, 1.0)

var _charge := 0
var _volley := false
var _done := false
var _aim := Vector3.ZERO


func _init() -> void:
	display_name = "Mạt Từ Thạch"
	model_path = "res://assets/models/enemies/mountain/lodestone_mite/lodestone_mite.glb"
	size_class = SizeClass.MEDIUM
	max_hp = 90.0
	damage = 12
	move_speed = 2.8
	turn_speed = 6.0
	attack_range = 4.5
	windup_time = 1.0
	recover_time = 1.4
	detect_radius = 11.0
	leash_radius = 16.0
	patrol_radius = 2.5
	knockback_immune = true


func body_radius() -> float:
	return 0.6

func body_height() -> float:
	return 1.0


func attack_anim_time() -> float:
	return 0.45


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.3, 0.3, 0.34), Vector3(0, 0.45, 0), Vector3(1.1, 0.6, 1.3))
	add_part(box(Vector3(0.7, 0.5, 0.5)), NORTH, Vector3(0, 0.95, -0.15), Vector3.ONE, Vector3.ZERO, null, 0.8)
	add_part(box(Vector3(0.7, 0.5, 0.5)), SOUTH, Vector3(0, 0.95, 0.35), Vector3.ONE, Vector3.ZERO, null, 0.8)


func charge() -> int:
	return _charge


## Tầm bắn khi đã tích từ – xa hơn tầm hút
func _can_start_attack() -> bool:
	return true


func _do_chase(delta: float) -> Vector3:
	attack_range = 10.0 if _charge >= volley_from else 4.5
	return super(delta)


func _windup_start() -> void:
	super()
	_volley = _charge >= volley_from
	_ring.visible = not _volley
	if _player:
		_aim = _player.global_position


func _windup_update(delta: float) -> void:
	super(delta)
	var k := windup_progress()
	if _volley:
		_ring.visible = false
		if _player and not windup_locked():
			_aim = _player.global_position
		show_lane(shard_range * 0.8, 0.5, 0.3 + 0.7 * k, windup_locked(), 0.5)
		return
	var r := pull_radius + maxf(total_scale() - 1.0, 0.0) * body_radius()
	var hit := slam_radius + maxf(total_scale() - 1.0, 0.0) * body_radius()
	_ring.scale = Vector3(hit, 0.05, hit) * (0.3 + 0.7 * k)   # vòng đỏ = tầm ĐẬP, không phải tầm hút
	warn_tint(NORTH if fmod(_state_time, 0.2) < 0.1 else SOUTH, 0.5)
	# từ trường hút Foxy về phía mình (va chạm thật – không kéo xuyên vách)
	if _player and _player is CharacterBody3D and not windup_locked():   # khóa thì thôi hút: lúc để thoát ra
		var to := global_position - _player.global_position
		to.y = 0.0
		var d := to.length()
		if d <= r and d > slam_radius * 0.6 and absf(_player.global_position.y - global_position.y) < 2.0:
			(_player as CharacterBody3D).move_and_collide(to / d * pull_speed * (0.4 + 0.6 * k) * delta)


func _attack_start() -> void:
	super()
	hide_lane()
	_done = false


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if not _done and _state_time >= 0.1:
		_done = true
		if _volley:
			_fire_volley()
		else:
			_burst(SOUTH, 12)
			shake_camera(0.2)
			Sfx.play_3d(&"hammer_slam", global_position, -4.0, 0.08)
			try_hit_player(slam_radius)
	if _state_time >= 0.45:
		end_attack()
	return Vector3.ZERO


func _fire_volley() -> void:
	var n := clampi(_charge, 3, max_charge) | 1      # số lẻ → luôn có 1 mảnh bay thẳng vào chỗ nhắm
	_charge = 0
	_update_charge_tint()
	Sfx.play_3d(&"enemy_spit", global_position, -2.0, 0.08)
	var from := global_position + Vector3.UP * (0.9 * total_scale()) + forward() * 0.5
	# nhắm thẳng vào thân Foxy (cao 0,6 m) – bắn ngang từ lưng con mạt sẽ bay lướt qua đầu
	var dir := (_aim + Vector3.UP * 0.6) - from
	dir = dir.normalized() if dir.length() > 0.01 else forward()
	var parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
	for i in n:
		var a := deg_to_rad(12.0 * (float(i) - float(n - 1) * 0.5))
		var b := ChargeShard.new()
		b.name = "ChargeShard"
		b.owner_enemy = self
		b.damage = shard_damage
		b.velocity = dir.rotated(Vector3.UP, a) * shard_speed
		b.max_dist = shard_range
		parent.add_child(b)
		b.global_position = from


# ---------- Khắc chế: hút đạn / Búa xả từ ----------

func damage_multiplier(_hit_dir: Vector3) -> float:
	match player_weapon():
		W_GUN:
			_charge = mini(_charge + 1, max_charge)
			_update_charge_tint()
			_burst(SOUTH, 5)
			return 0.0
		W_HAMMER:
			if _charge > 0:
				_charge = 0
				_update_charge_tint()
				_burst(NORTH, 14)
			return hammer_mult
		W_SWORD, W_FAN:
			_burst(Color(0.7, 0.7, 0.8), 4)
			return blade_mult
	return 1.0


func _update_charge_tint() -> void:
	if _charge > 0:
		flash(SOUTH, 0.15)


## Mảnh sắt tích từ bắn trả: mũi gai (ThornBolt) đổi sang màu xanh từ
class ChargeShard:
	extends ForestThornSeer.ThornBolt

	func _ready() -> void:
		super()
		for c in find_children("*", "MeshInstance3D", true, false):
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(0.45, 0.7, 1.0)
			(c as MeshInstance3D).material_override = m
