@tool
class_name DesertVulture
extends InfectedBee

## Kền kền (GDD 5.1.4) – Nhỏ · Bay. Lượn vòng rộng trên cao quanh tổ. Moveset 12/2026 – THẢ XƯƠNG (khác cú bổ nhào
## của Ong): báo đòn bằng một DẢI ĐỎ dài trên đất từ chỗ nó tới quá chỗ Foxy (`run_length`), rồi bay thẳng dọc dải đó
## thả xương nổ cứ `bomb_step` m một khúc – mỗi khúc có vòng đỏ nhỏ, nổ sau `bomb_fuse` giây, nổ lần lượt theo
## đường bay. Né: bước ngang ra khỏi dải. Bay hết dải thì đáp xuống đất nghỉ `low_time` giây → lúc dễ chém nhất.
## Dùng lại đường bay / lượn của Ong rừng (`InfectedBee`), thay đòn đánh.


func _init() -> void:
	display_name = "Kền kền"
	model_path = "res://assets/models/enemies/desert/vulture/vulture.glb"
	model_scale = 1.0
	model_offset = Vector3(0, -0.55, 0)
	size_class = SizeClass.SMALL
	max_hp = 30.0
	damage = 5
	move_speed = 4.6
	turn_speed = 7.0
	attack_range = 5.5
	windup_time = 0.7
	recover_time = 1.4
	patrol_radius = 4.5
	detect_radius = 9.0
	knockback_strength = 4.0
	hover_height = 2.0
	dive_speed = 11.0
	low_time = 1.3


@export_group("Thả xương")
@export var run_length := 12.0
@export var run_speed := 9.0
@export var bomb_step := 1.6
@export var bomb_fuse := 0.5
@export var bomb_radius := 1.15
@export var lane_width := 2.4

var _run_dir := Vector3.FORWARD
var _run_from := Vector3.ZERO
var _run_done := 0.0
var _next_bomb := 0.0


func body_radius() -> float:
	return 0.35

func body_height() -> float:
	return 0.6


## Model kền kền có sẵn vỗ cánh trong clip – không cần cánh dựng bằng code
func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.3, 0.24, 0.3), Vector3(0, 0.3, 0), Vector3(0.5, 0.45, 0.7))
	add_part(sphere(0.5), Color(0.85, 0.7, 0.75), Vector3(0, 0.45, 0.38), Vector3.ONE * 0.28)
	for s in [-1, 1]:
		add_part(box(Vector3(0.7, 0.04, 0.35)), Color(0.22, 0.18, 0.24), Vector3(0.5 * s, 0.4, 0))


# ---------- Thả xương (moveset 12/2026) ----------

func _windup_start() -> void:
	super()
	_ring.visible = false


func _windup_update(delta: float) -> void:
	_ring.visible = false
	set_tint(Color(1, 0.15, 0.1), 0.45 + 0.4 * sin(_state_time * 30.0))
	if _player and not windup_locked():
		face(_to_player())
	elif windup_locked():
		_target_facing = _facing
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	show_lane(_lane_len(), lane_width, 0.25 + 0.75 * k, windup_locked())
	body_pivot.position.x = sin(_state_time * 60.0) * 0.04


## Dải ném bom dài tới quá chỗ Foxy 4 m (trong khoảng `run_length` ± )
func _lane_len() -> float:
	var d := _to_player().length() if _player else run_length
	return clampf(d + 4.0, 6.0, run_length)


func _attack_start() -> void:
	_ring.visible = false
	set_tint(Color.WHITE, 0.0)
	_phase = 0
	_run_dir = forward()
	_run_from = global_position
	_run_done = 0.0
	_next_bomb = 0.8
	_dive_target = global_position + _run_dir * _lane_len()


func _attack_update(delta: float) -> Vector3:
	match _phase:
		0:
			var step := run_speed * delta
			_run_done += step
			var p := _run_from + _run_dir * _run_done
			velocity = _run_dir * run_speed
			global_position.x = p.x
			global_position.z = p.z
			global_position.y = move_toward(global_position.y, _ground_y() + hover_height + 0.4, 6.0 * delta)
			face(_run_dir)
			if _run_done >= _next_bomb:
				_next_bomb += bomb_step
				var b := EnemyFx.Blast.new()
				b.owner_enemy = self
				b.radius = bomb_radius
				b.delay = bomb_fuse
				b.damage = damage
				b.color = Color(1, 0.45, 0.2)
				# khúc xương rơi từ chân kền kền xuống, chạm đất thì nổ (trước: chỉ có vòng đỏ hiện trên đất)
				b.drop_visual = _bone_visual()
				var at := Vector3(global_position.x, _ground_y(), global_position.z)
				var gy := EnemyFx.ground_y(self, at)   # cùng cách dò đất như EnemyFx.Blast.spawn
				b.drop_height = maxf(global_position.y - gy, 1.5)
				EnemyFx.scene_parent(self).add_child(b)
				b.global_position = Vector3(at.x, gy + 0.05, at.z)
				b.on_blast = func(at: Vector3) -> void: EnemyFx.burst(get_parent(), at + Vector3.UP * 0.3, Color(0.92, 0.88, 0.75), 10, 4.0)
			if _run_done >= _dive_target.distance_to(_run_from) or _state_time > 3.0:
				_phase = 1
				_state_time = 0.0
				velocity = Vector3.ZERO
				_alt = 0.45
		1:
			velocity = Vector3.ZERO
			if _state_time > low_time:
				_phase = 2
				_state_time = 0.0
		2:
			_alt = move_toward(_alt, hover_height, 3.0 * delta)
			if _alt >= hover_height - 0.05:
				end_attack()
	return Vector3.ZERO


func attack_anim_time() -> float:
	return 0.8


func anim_for_state(speed: float) -> StringName:
	if state == State.ATTACK and _phase == 0:
		return &"Move"
	return super(speed)


## Khúc xương (2 đầu khớp + thân) màu ngà – vật thả của Kền kền
func _bone_visual() -> Node3D:
	var root := Node3D.new()
	var col := Color(0.93, 0.89, 0.78)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = Color(1.0, 0.55, 0.3) * 0.35
	var shaft := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.08
	c.bottom_radius = 0.08
	c.height = 0.7
	shaft.mesh = c
	shaft.material_override = m
	shaft.rotation.z = PI * 0.5
	root.add_child(shaft)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var knob := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.11
			sp.height = 0.22
			knob.mesh = sp
			knob.material_override = m
			knob.position = Vector3(0.36 * sx, 0.0, 0.07 * sz)
			root.add_child(knob)
	root.scale = Vector3.ONE * 1.6
	return root
