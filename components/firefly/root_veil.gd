@tool
extends StaticBody3D

## RỄ CÂY TRĂNG chắn đầu lối mòn cánh hoa: hai bó rễ mọc từ hai bên lối, vắt chéo vào nhau. Cây nở hoa → rễ rẽ ra hai bên như hai cánh cửa, nằm dọc
## mép lối (`part`). Trục X cục bộ = bề ngang lối, -Z = chiều đi. Mesh: tools/moon_tree_builder.gd (build_roots).

const LEFT := preload("res://assets/models/forest_night/moon_tree/roots_l.res")
const RIGHT := preload("res://assets/models/forest_night/moon_tree/roots_r.res")
const BARK := preload("res://assets/textures/tree_bark_painted.png")
const SUPPORT_FX := preload("res://entities/enemies/support_fx.gd")
const SWING := 82.0
const DARK := Color(0.95, 0.9, 1.0)
const LIVE := Color(1.9, 1.7, 1.75)

@export var width := 6.0

var is_open := false
var _shape: CollisionShape3D
var _halves: Array[Node3D] = []
var _mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("xray_ignore")
	_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width + 4.0, 5.0, 1.0)
	_shape.shape = bs
	_shape.position.y = 2.5
	add_child(_shape)
	_mat = bark_material()
	for s: float in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.position.x = s * (width * 0.5 + 0.35)
		add_child(piv)
		var mi := MeshInstance3D.new()
		mi.mesh = LEFT if s < 0.0 else RIGHT
		mi.material_override = _mat
		mi.scale = Vector3.ONE * (width / 6.0)
		piv.add_child(mi)
		_halves.append(piv)


static func bark_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = BARK
	m.albedo_color = DARK
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.6, 0.4, 0.6)
	m.roughness = 1.0
	m.emission_enabled = true      # tự sáng rất nhẹ cho đọc ra dáng rễ trong đêm (như vỏ Cây Trăng)
	m.emission = Color(0.035, 0.034, 0.06)
	return m


func _pose(k: float) -> void:
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		_halves[i].rotation.y = -s * deg_to_rad(SWING) * k
		_halves[i].position.y = -0.35 * clampf(k, 0.0, 1.0)


## Rẽ ra hai bên
func part() -> void:
	if is_open:
		return
	is_open = true
	_shape.set_deferred("disabled", true)
	Sfx.play_3d(&"wood_break", global_position, 2.0, 0.03, 0.55)
	SUPPORT_FX.burst(self, global_position + Vector3.UP * 0.6, Color(0.95, 0.85, 1.0), 26, 4.0, 0.26)
	var tw := create_tween().set_parallel()
	tw.tween_method(_pose, 0.0, 1.0, 1.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_mat, "albedo_color", LIVE, 1.0)


func open_now() -> void:
	is_open = true
	_shape.set_deferred("disabled", true)
	_mat.albedo_color = LIVE
	_pose(1.0)
