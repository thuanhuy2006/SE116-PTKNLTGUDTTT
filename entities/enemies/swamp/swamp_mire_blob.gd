@tool
class_name SwampMireBlob
extends ForestEnemy

## Bọc Bùn (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Vừa · Tách đôi. Khối nhầy ba mắt nhảy lóc cóc tới rồi
## lao táp (vệt đỏ như Thỏ). Bị hạ thì VỠ thành `split_count` Bọc Bùn con (nhỏ, nhanh, ít máu, không rơi nguyên
## liệu, không tách nữa) văng ra hai bên – đừng đứng sát lúc kết liễu, và giữ sức cho lũ con.
## KHẮC KIẾM + QUẠT (map Đầm lầy → cần Súng): thân nhầy dính – gió Quạt không đẩy được (`knockback_immune`); mỗi
## đòn cận chiến làm bùn TÉ lên Foxy đứng sát (chậm `splash_slow` trong `splash_time` giây); hạ bằng cận chiến thì
## tách đôi, còn bị ĐẠN SÚNG hạ thì nổ gọn – không tách.

@export var lunge_speed := 6.5
@export_group("Khắc chế")
@export var splash_slow := 0.6
@export var splash_time := 1.2
@export_group("")
@export var lunge_time := 0.34
@export var split_count := 2
## 0 = con lớn (chết thì tách), 1 = con nhỏ sinh ra từ cú tách
@export var generation := 0
## Con nhỏ: cỡ so với con lớn, máu, sát thương
@export var child_scale := 0.6
@export var child_hp := 45.0
@export var child_damage := 5

var _bit := false


func _init() -> void:
	display_name = "Bọc Bùn"
	model_path = "res://assets/models/enemies/swamp/mire_blob/mire_blob.glb"
	size_class = SizeClass.MEDIUM
	max_hp = 50.0
	damage = 10
	move_speed = 3.0
	attack_range = 2.1
	windup_time = 0.7
	recover_time = 1.1
	patrol_radius = 2.5
	knockback_strength = 4.5
	knockback_immune = true


## Cận chiến: bùn té lên Foxy đứng sát → chậm (hồi chung với phản đòn – 1 lần mỗi chuỗi chém)
func damage_multiplier(_hit_dir: Vector3) -> float:
	if melee_weapon() and _thorn_cd <= 0.0 and _player_near(2.4):
		_thorn_cd = 0.9
		_burst(Color(0.3, 0.42, 0.22), 10)
		if _player.has_method("apply_player_slow"):
			_player.call("apply_player_slow", splash_slow, splash_time)
	return 1.0


func _player_near(r: float) -> bool:
	_player = _find_player() if is_inside_tree() else null
	if _player == null:
		return false
	var d := _player.global_position - global_position
	return absf(d.y) < 2.0 and Vector2(d.x, d.z).length() <= r + maxf(total_scale() - 1.0, 0.0) * body_radius()


func body_radius() -> float:
	return 0.42

func body_height() -> float:
	return 0.8


func attack_anim_time() -> float:
	return 0.42


func attack_controls_velocity() -> bool:
	return true


func _build_visual() -> void:
	var slime := Color(0.37, 0.54, 0.29)
	add_part(sphere(0.5), slime, Vector3(0, 0.22, 0), Vector3(0.9, 0.45, 0.9))
	add_part(sphere(0.5), slime.lightened(0.1), Vector3(0, 0.45, 0.05), Vector3.ONE * 0.6)


func lunge_reach() -> float:
	return lunge_speed * lunge_time + 0.95


func _windup_start() -> void:
	super()
	_ring.visible = false


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	show_lane(lunge_reach(), body_radius() * 2.0 + 0.5, 0.3 + 0.7 * k, windup_locked())


func _attack_start() -> void:
	super()
	_bit = false
	var dir := forward()
	velocity.x = dir.x * lunge_speed
	velocity.z = dir.z * lunge_speed
	velocity.y = 3.5


func _attack_update(_delta: float) -> Vector3:
	if not _bit and try_hit_player(0.95):
		_bit = true
	if _state_time >= lunge_time and is_on_floor():
		velocity.x *= 0.3
		velocity.z *= 0.3
		end_attack()
	return Vector3.ZERO


func _die(hit_dir: Vector3) -> void:
	if generation == 0 and split_count > 0 and is_inside_tree():
		if player_weapon() == W_GUN:
			_burst(Color(0.72, 0.89, 0.42), 16)        # đạn bắn nổ gọn – không tách
		else:
			_split(hit_dir)
	super(hit_dir)


## Vỡ thành các Bọc Bùn con văng sang hai bên (vuông góc hướng đòn kết liễu)
func _split(hit_dir: Vector3) -> void:
	ENEMY_SFX.act(self, ENEMY_SFX.SQUELCH, 0.9, 0.0)
	var fwd := Vector3(hit_dir.x, 0, hit_dir.z)
	fwd = fwd.normalized() if fwd.length() > 0.01 else forward()
	var side := fwd.cross(Vector3.UP).normalized()
	var big := base_scale()
	for i in split_count:
		var c: SwampMireBlob = (get_script() as Script).new()
		c.name = "%s_Con%d" % [name, i]
		c.generation = 1
		c.use_type_stats = false           # giữ số đặt tay bên dưới (file thông số là của con lớn)
		c.visual_scale = big * child_scale
		c.size_class = SizeClass.SMALL
		c.display_name = "Bọc Bùn con"
		c.max_hp = child_hp
		c.damage = child_damage
		c.move_speed = move_speed * 1.3
		c.windup_time = windup_time
		c.recover_time = recover_time
		c.windup_scale = 1.0
		c.recover_scale = 1.0
		c.material_drop = 0
		c.heal_drop_chance = 0.0
		c.detect_radius = maxf(detect_radius, 10.0)
		get_parent().add_child(c)
		var s := 1.0 if i % 2 == 0 else -1.0
		var dir := (side * s + fwd * 0.35 * float(i / 2)).normalized()
		var p := global_position + dir * 0.9 + Vector3.UP * 0.15
		c.global_position = p if _ground_at(p) else global_position + Vector3.UP * 0.15
		c.home = home
		c.spawn_in()
		# văng ra – trừ khi phía đó là mép vực / mép bờ (không hất con xuống nước)
		if _ground_at(global_position + dir * 2.6):
			c._knock = dir * 5.0
		c._attack_cd = 1.0                 # vừa tách ra chưa đánh ngay


func _ground_at(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN * 2.5, 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
