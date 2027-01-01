class_name SandCrest
extends Node3D

## Một sóng cát hình cung lăn sát đất ra xa (Nhân Sư, khu 6 map Sa mạc). Cao ngang đầu gối, rộng nên khó chạy vòng: NHẢY qua (hoặc lướt
## xuyên qua) là né được. Quạt không trả lại được. Dựng sẵn lúc vào màn, `launch()` dùng lại.

const SHADER := preload("res://assets/shaders/desert_sand_wave.gdshader")
const NOISE := preload("res://assets/textures/desert/ruin_noise.png")
const START := 1.7

var start := START            # sóng hiện ra cách gốc bấy nhiêu mét (thổi từ trên tường: ngay chân tường)
var speed := 8.0
var reach := 14.0
var half_angle := 1.05        # rad mỗi bên
var tail := 3.4               # vệt cát kéo dài sau mũi sóng
var high := 0.0               # ngọn sóng cao bấy nhiêu mét (0 = theo kiểu sóng)
var puffs := 1                # mỗi lần tung mấy cụm bụi: sóng dài thì nhiều hơn
var narrow := false           # sóng hẹp: mép gọn, đuôi đậm – đọc ra hình cái quạt
var clear_height := 0.75      # chân cao hơn bấy nhiêu là qua được
var thick := 0.5
var on_hit: Callable          # gọi khi trúng Foxy
var on_puff: Callable         # (vị trí, hướng) bụi dọc đường

var radius := 0.0
var live := false
var passed := false           # đã lăn qua Foxy mà không trúng
var _hit := false
var _over := false
var _puff_t := 0.0
var _mat: ShaderMaterial
static var _mesh: PlaneMesh


func _ready() -> void:
	top_level = true
	if _mesh == null:
		_mesh = PlaneMesh.new()
		_mesh.size = Vector2.ONE
		_mesh.subdivide_width = 47
		_mesh.subdivide_depth = 13
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.render_priority = 3
	_mat.set_shader_parameter("puff_tex", NOISE)
	_mat.set_shader_parameter("half_angle", half_angle)
	_mat.set_shader_parameter("seed", randf())
	if narrow:
		_mat.set_shader_parameter("edge", 0.80)
		_mat.set_shader_parameter("body_a", 0.92)
		_mat.set_shader_parameter("high", 1.25)
		_mat.set_shader_parameter("lit", Color(1.0, 0.90, 0.68))
		_mat.set_shader_parameter("mid", Color(0.80, 0.54, 0.29))
		_mat.set_shader_parameter("dark", Color(0.44, 0.27, 0.13))
	if high > 0.0:
		_mat.set_shader_parameter("high", high)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.material_override = _mat
	mi.custom_aabb = AABB(Vector3(-reach, -0.5, -3.0), Vector3(reach * 2.0, 3.0, reach + 4.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for g in ["xray_ignore", "no_highlight", "no_hit_flash"]:
		mi.add_to_group(g)
	add_child(mi)
	hide()
	set_physics_process(false)


func launch(at: Vector3, dir: Vector3) -> void:
	global_transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), at)
	reset_physics_interpolation()
	radius = start
	live = true
	passed = false
	_hit = false
	_over = false
	_puff_t = 0.0
	_show()
	show()
	set_physics_process(true)


func stop() -> void:
	live = false
	hide()
	set_physics_process(false)


func _show() -> void:
	_mat.set_shader_parameter("radius", radius)
	_mat.set_shader_parameter("back", minf(tail, radius))
	_mat.set_shader_parameter("gate", smoothstep(start, start + 0.8, radius) * (1.0 - smoothstep(reach - 2.5, reach, radius)))


## Foxy cách mũi sóng bao nhiêu mét (dương = sóng chưa tới), INF nếu ở ngoài cung
func gap_to(p: Vector3) -> float:
	var q := global_transform.affine_inverse() * p
	return Vector2(q.x, q.z).length() - radius if absf(atan2(q.x, q.z)) < half_angle * (0.88 if narrow else 0.93) else INF


func _physics_process(delta: float) -> void:
	var step := speed * delta
	var f := SandTravel.foxy_of(get_tree())
	radius += step
	if f and not _hit and radius < reach - 1.0:
		var g := gap_to(f.global_position)
		if g < thick and g > -thick - step:
			var up := f.global_position.y - global_position.y
			if up < clear_height and up > -1.5:
				_hit = true
				if on_hit.is_valid():
					on_hit.call()
		elif g <= -thick - step and g > -3.0 and not _over:
			_over = true
			passed = true
	_show()
	_puff_t -= delta
	if _puff_t <= 0.0 and on_puff.is_valid() and radius < reach - 2.0:
		_puff_t = 0.06
		for i in puffs:
			var a := randf_range(-0.85, 0.85) * half_angle
			var d := global_basis * Vector3(sin(a), 0, cos(a))
			on_puff.call(global_position + d * radius + Vector3.UP * 0.1, d)
	if radius >= reach:
		stop()
