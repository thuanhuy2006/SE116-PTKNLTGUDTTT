class_name MountainRisingStones
extends Node3D

## Trụ bazan trồi (Ấn 2): các con `BasaltSteppingStone_*` nằm chìm dưới sông dung nham `sink_depth` m,
## tắt va chạm. `reveal(false)` cho từng trụ trồi lên lần lượt (cách nhau `stagger` s, mỗi trụ `rise_time` s)
## kèm bụi + hạt lửa quanh chân, trồi xong mới bật va chạm. `reveal(true)` đặt ngay về chỗ cũ (khôi phục khi
## vào lại màn). An toàn khi cây đang pause nếu node này `PROCESS_MODE_ALWAYS` (tween tạo trên chính node này,
## các trụ con kế thừa chế độ chạy).

const DUST_COLOR := Color(0.32, 0.29, 0.27, 0.75)
const EMBER_COLOR := Color(1.0, 0.45, 0.08)

@export var sink_depth := 3.2
@export var rise_time := 1.3
@export var stagger := 0.35

var revealed := false

var _stones: Array[Node3D] = []
var _base_y: Array[float] = []


func _ready() -> void:
	for c in get_children():
		if c is Node3D and not (c is GPUParticles3D or c is CPUParticles3D):
			_stones.append(c as Node3D)
			_base_y.append((c as Node3D).position.y)
	if revealed:
		return
	for s in _stones:
		s.position.y -= sink_depth
		_set_collision(s, false)


## Tâm các trụ khi đã trồi (toạ độ thế giới) – điểm nhìn của camera cắt cảnh.
func focus_point() -> Vector3:
	if _stones.is_empty():
		return global_position
	var sum := Vector3.ZERO
	for i in _stones.size():
		var p := _stones[i].position
		p.y = _base_y[i]
		sum += p
	return to_global(sum / float(_stones.size()))


## Thời gian từ lúc `reveal(false)` tới khi trụ cuối trồi xong (giây) – cắt cảnh giữ ít nhất chừng này.
func reveal_duration() -> float:
	if _stones.is_empty():
		return 0.0
	return (_stones.size() - 1) * stagger + rise_time


## Cho các trụ trồi lên. `instant` = đặt ngay, không hiệu ứng.
func reveal(instant: bool) -> void:
	if revealed:
		if instant:
			_snap_all()
		return
	revealed = true
	if instant or not is_inside_tree():
		_snap_all()
		return
	for i in _stones.size():
		var s := _stones[i]
		var tw := create_tween()
		tw.tween_interval(i * stagger)
		tw.tween_callback(_rise_fx.bind(s))
		tw.tween_property(s, "position:y", _base_y[i], rise_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(_set_collision.bind(s, true))


func _snap_all() -> void:
	for i in _stones.size():
		_stones[i].position.y = _base_y[i]
		_set_collision(_stones[i], true)


func _set_collision(stone: Node, on: bool) -> void:
	for cs in stone.find_children("*", "CollisionShape3D", true, false):
		(cs as CollisionShape3D).disabled = not on


## Bụi đá + hạt lửa nhỏ bung quanh chân trụ lúc bắt đầu trồi.
func _rise_fx(stone: Node3D) -> void:
	var foot := to_global(Vector3(stone.position.x, stone.position.y + sink_depth, stone.position.z))
	_burst(foot, DUST_COLOR, 18, 0.18, 1.2, Vector3(0, -1.5, 0), false)
	_burst(foot, EMBER_COLOR, 14, 0.06, 0.9, Vector3(0, -3.0, 0), true)


func _burst(at: Vector3, color: Color, amount: int, size: float, life: float, grav: Vector3, glow: bool) -> void:
	var ps := CPUParticles3D.new()
	ps.one_shot = true
	ps.emitting = false
	ps.amount = amount
	ps.lifetime = life
	ps.explosiveness = 0.85
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	ps.emission_ring_axis = Vector3.UP
	ps.emission_ring_radius = 1.2
	ps.emission_ring_inner_radius = 0.6
	ps.emission_ring_height = 0.1
	ps.direction = Vector3.UP
	ps.spread = 35.0
	ps.initial_velocity_min = 1.5
	ps.initial_velocity_max = 3.5
	ps.gravity = grav
	ps.damping_min = 1.0
	ps.damping_max = 2.0
	var m := SphereMesh.new()
	m.radius = size
	m.height = size * 2.0
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 3.0
	m.material = mat
	ps.mesh = m
	var sc := Curve.new()
	sc.add_point(Vector2(0, 1))
	sc.add_point(Vector2(1, 0))
	ps.scale_amount_curve = sc
	add_child(ps)
	ps.global_position = at
	ps.emitting = true
	get_tree().create_timer(life + 0.5, true).timeout.connect(ps.queue_free)
