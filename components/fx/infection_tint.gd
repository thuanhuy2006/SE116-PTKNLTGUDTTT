class_name InfectionTint
extends Node

## Nhuộm "bị nhiễm ngoài hành tinh" (tím + gân phát sáng – shader alien_infection) cho các vật tương tác được của map
## Rừng (12/2026 – góp ý playtest: vật tương tác chìm trong nền cây cỏ, cần nhìn là biết). Đặt 1 node này trong màn,
## gán `targets` (dây leo, củ rễ, gân rễ, cổng rễ lên Rừng trăng, khúc gỗ…). Vật không tương tác (cổng sóc cắn) KHÔNG gán.
## Lớp phủ đặt qua `material_overlay` của mọi MeshInstance3D con (bỏ mesh đã có overlay riêng / nhóm `no_highlight`).
## Vật dựng hình lúc chạy hoặc đổi hình (dây leo đứt, rễ sụp) → quét lại mỗi `rescan_interval` giây cho mesh mới.

const SHADER := preload("res://assets/shaders/alien_infection.gdshader")
const GRASS_WIND := "res://assets/shaders/grass_wind.gdshader"

@export var targets: Array[NodePath] = []
@export var tint_color := Color(0.42, 0.12, 0.62)
@export var vein_color := Color(1.0, 0.35, 0.95)
@export_range(0.0, 1.0) var tint_amount := 0.58
@export var rescan_interval := 0.75

var _mat: ShaderMaterial
var _sway_mats := {}
var _t := 0.0


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("tint_color", tint_color)
	_mat.set_shader_parameter("vein_color", vein_color)
	_mat.set_shader_parameter("tint_amount", tint_amount)
	_apply_all.call_deferred()


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = rescan_interval
		_apply_all()


func _apply_all() -> void:
	for p in targets:
		var n := get_node_or_null(p)
		if n == null:
			continue
		var stack: Array[Node] = [n]
		while not stack.is_empty():
			var c: Node = stack.pop_back()
			for k in c.get_children():
				stack.append(k)
			if c is MultiMeshInstance3D:
				_tint_multimesh(c as MultiMeshInstance3D)
			elif c is MeshInstance3D:
				var mi := c as MeshInstance3D
				if mi.mesh == null or mi.material_overlay != null or mi.is_in_group(&"no_highlight"):
					continue
				mi.material_overlay = _mat_for(mi)


## Mesh lay gió (grass_wind) → bản vật liệu riêng có `sway` khớp để lớp phủ lay cùng
func _mat_for(mi: MeshInstance3D) -> Material:
	var mat: Material = mi.material_override
	if mat == null and mi.mesh.get_surface_count() > 0:
		mat = mi.get_surface_override_material(0)
		if mat == null:
			mat = mi.mesh.surface_get_material(0)
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader and (mat as ShaderMaterial).shader.resource_path == GRASS_WIND:
		var v: Variant = (mat as ShaderMaterial).get_shader_parameter("sway")
		var sway := float(v) if v != null else 1.0
		if not _sway_mats.has(sway):
			var m := _mat.duplicate() as ShaderMaterial
			m.set_shader_parameter("sway", sway)
			_sway_mats[sway] = m
		return _sway_mats[sway]
	return _mat


## MultiMesh (lá đống lá dùng shader leaf_pile – alpha cắt hình lá, lớp phủ sẽ tô cả tấm vuông) → bật `infect` của chính
## shader đó; MultiMesh vật liệu thường (cành khô) → nhuộm tối tím
func _tint_multimesh(mm: MultiMeshInstance3D) -> void:
	if mm.has_meta(&"_infected") or mm.is_in_group(&"no_highlight"):
		return
	mm.set_meta(&"_infected", true)
	var mat := mm.material_override
	if mat is ShaderMaterial:
		var sm := (mat as ShaderMaterial).duplicate() as ShaderMaterial
		if _has_uniform(sm.shader, &"infect"):
			sm.set_shader_parameter("infect", tint_amount + 0.3)
			sm.set_shader_parameter("infect_vein", vein_color)
			mm.material_override = sm
	elif mat is StandardMaterial3D:
		var st := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		st.albedo_color = st.albedo_color.lerp(tint_color * 0.6, tint_amount)
		mm.material_override = st


static func _has_uniform(sh: Shader, u: StringName) -> bool:
	if sh == null:
		return false
	for d in sh.get_shader_uniform_list():
		if StringName(d.get("name", "")) == u:
			return true
	return false
