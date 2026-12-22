class_name DragonHitPart
extends Node3D

## Một "điểm trúng đòn" trên thân Rồng Đỏ (đầu, ngực, đuôi, tay…), gắn vào xương qua BoneAttachment3D nên đi theo
## hoạt ảnh. Rồng dài ~32 m nên không thể dùng 1 tâm duy nhất: kiếm / búa / đạn của Foxy đo khoảng cách tới
## `global_position` của mục tiêu → mỗi phần là một mục tiêu riêng (có HurtArea3D con), đòn trúng chuyển về boss.
## Boss bật / tắt `active` (chưa vào trận, đang cắt cảnh, đã chết → không nhắm, không trúng).
## Group "gun_air_target": đạn súng bay 3D tới đúng điểm này (đầu cao 3–4 m, rồng bay cao 20 m) – xem gun_bullet.gd.

var boss: Node = null
var part_name: StringName = &"body"
## hệ số sát thương của phần này (đầu ×1,2, đuôi ×0,8…)
var damage_mult := 1.0
var radius := 1.6
var active := false
## Điểm trúng ảo cho chiêu kỹ năng vươn lên cao (RedDragonBoss.skill_proxy): không va chạm, không vào group nhắm
var is_proxy := false
## Gắn cứng vào xương: chiêu của Foxy (cuốn, ghim, đẩy, rung) không được dời điểm này – dời đi là lệch mãi, đòn sau không
## trúng rồng nữa
var knockback_immune := true

var _hurt: HurtArea3D


func _ready() -> void:
	_hurt = HurtArea3D.new()
	_hurt.name = "HurtArea3D"
	_hurt.collision_layer = 16
	_hurt.collision_mask = 0
	_hurt.monitoring = false
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = radius
	cs.shape = sp
	_hurt.add_child(cs)
	add_child(_hurt)
	_hurt.hurt.connect(_on_hurt)
	if not is_proxy:
		add_to_group("gun_air_target")
	set_active(active)


func set_active(on: bool) -> void:
	active = on
	if _hurt:
		_hurt.collision_layer = 16 if on and not is_proxy else 0
	if is_proxy:
		return
	if on:
		add_to_group("enemy")
	elif is_in_group("enemy"):
		remove_from_group("enemy")


func is_dead() -> bool:
	return boss == null or not is_instance_valid(boss) or bool(boss.call("is_dead"))


## Foxy hút lại gần khi chém: dừng ở mép phần thân này
func body_radius() -> float:
	return radius


func _on_hurt(dir: Vector3, dmg: float) -> void:
	if not active or boss == null or not is_instance_valid(boss):
		return
	boss.call("take_hit", dmg * damage_mult, dir, self)
