@tool
class_name SunMoonShrine
extends StaticBody3D

## Đền Nhật Nguyệt (khu ngày đêm): bệ đá tròn có bậc thang, 4 cột lửa (2 lửa mặt trời – cam, 2 lửa trăng – lam),
## mặt đền khắc hoa văn mặt trời + trăng khuyết (shader sun_moon_emblem). Foxy đứng lên mặt đền → nạp đầy năng lượng
## đổi ngày đêm của DayNightZone chứa nó (`recharge()`); hoa văn và lửa bừng sáng. Lại gần thì sáng viền
## (group "highlightable" – InteractHighlight). Dựng bằng code (@tool: thấy hình trong editor).
## Gốc node ở mặt đất, tâm bệ; bậc thang quay về +Z cục bộ.

signal charged

const STONE_TEX := "res://assets/textures/cliff_rock.png"
const MeshMerge := preload("res://components/perf/mesh_merge.gd")
const EMBLEM := preload("res://assets/shaders/sun_moon_emblem.gdshader")

@export var radius := 1.8
@export var height := 0.6
@export_multiline var charged_text := "Đền Nhật Nguyệt: đã nạp năng lượng – bấm Q để đổi ngày / đêm (1 lần)."

var _emblem: ShaderMaterial
var _flames: Array[MeshInstance3D] = []
var _flame_mats: Array[StandardMaterial3D] = []
var _area: Area3D
var _glow := 0.25
var _pulse := 0.0
var _t := 0.0
var _check := 0.0


func _ready() -> void:
	for c in get_children():
		c.queue_free()
	_build()
	if Engine.is_editor_hint():
		return
	for f in _flames:   # lửa co giãn riêng từng ngọn → không gộp chung với phần đá
		f.visible = false
	MeshMerge.merge(self, 2, "Stone")
	for f in _flames:
		f.visible = true
	add_to_group("highlightable")


func _build() -> void:
	var stone := StandardMaterial3D.new()
	if ResourceLoader.exists(STONE_TEX):
		stone.albedo_texture = load(STONE_TEX)
	stone.albedo_color = Color(0.62, 0.64, 0.55)
	stone.uv1_triplanar = true
	stone.uv1_scale = Vector3(0.6, 0.6, 0.6)
	stone.roughness = 0.95
	var trim := stone.duplicate() as StandardMaterial3D
	trim.albedo_color = Color(0.78, 0.76, 0.66)
	# Bệ tròn + gờ viền trên
	_mesh(_cyl(radius, radius + 0.05, height, 24), stone, Vector3(0, height / 2.0, 0))
	_mesh(_cyl(radius + 0.1, radius + 0.1, 0.12, 24), trim, Vector3(0, height - 0.04, 0))
	# Chân bệ loe
	_mesh(_cyl(radius + 0.12, radius + 0.22, 0.18, 24), trim, Vector3(0, 0.09, 0))
	# Mặt đền có hoa văn
	_emblem = ShaderMaterial.new()
	_emblem.shader = EMBLEM
	_emblem.set_shader_parameter("radius", radius)
	_emblem.set_shader_parameter("glow", _glow)
	_mesh(_cyl(radius - 0.02, radius - 0.02, 0.04, 40), _emblem, Vector3(0, height + 0.01, 0))
	# Bậc thang (+Z) + 2 lan can
	var steps := 3
	var sh := height / (steps + 1)
	for i in steps:
		var d := radius + 0.15 + i * 0.38
		_mesh(_box(Vector3(1.3, sh * (steps - i), 0.4)), stone, Vector3(0, sh * (steps - i) / 2.0, d))
	for s in [-1.0, 1.0]:
		var rail := _mesh(_box(Vector3(0.2, 0.22, steps * 0.38 + 0.5)), trim, Vector3(s * 0.75, height * 0.55, radius + 0.15 + steps * 0.19 - 0.05))
		rail.rotation.x = atan2(height, steps * 0.38 + 0.3)
	# 4 cột lửa (trước trái/phải lửa mặt trời, sau trái/phải lửa trăng)
	for i in 4:
		var a := deg_to_rad(45.0 + 90.0 * i)
		var pos := Vector3(sin(a), 0, cos(a)) * (radius + 0.05)
		var ph := height + 0.75
		_mesh(_box(Vector3(0.42, ph, 0.42)), stone, pos + Vector3(0, ph / 2.0, 0))
		_mesh(_box(Vector3(0.52, 0.12, 0.52)), trim, pos + Vector3(0, ph * 0.3, 0))
		_mesh(_box(Vector3(0.56, 0.22, 0.56)), trim, pos + Vector3(0, ph + 0.11, 0))
		var sun_side := cos(a) > 0.0
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color(1.0, 0.62, 0.2) if sun_side else Color(0.45, 0.65, 1.0)
		fm.emission_enabled = true
		fm.emission = fm.albedo_color
		var flame := _mesh(_cone(0.2, 0.55), fm, pos + Vector3(0, ph + 0.5, 0))
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flames.append(flame)
		_flame_mats.append(fm)
	# Va chạm: bệ trụ + dốc bậc thang
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius + 0.05
	cyl.height = height
	cs.shape = cyl
	cs.position.y = height / 2.0
	add_child(cs)
	var ramp_len := steps * 0.38 + 0.4
	var rs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(1.3, 0.1, sqrt(ramp_len * ramp_len + height * height))
	rs.shape = bx
	rs.position = Vector3(0, height / 2.0 - 0.05, radius + ramp_len / 2.0 - 0.1)
	rs.rotation.x = atan2(height, ramp_len)
	add_child(rs)
	for p in [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]:
		var pc := CollisionShape3D.new()
		var pb := BoxShape3D.new()
		pb.size = Vector3(0.42, height + 1.0, 0.42)
		pc.shape = pb
		pc.position = p.normalized() * (radius + 0.05) + Vector3(0, (height + 1.0) / 2.0, 0)
		add_child(pc)
	# Vùng nạp: trên mặt đền
	_area = Area3D.new()
	_area.name = "ChargeArea"
	_area.collision_layer = 0
	_area.collision_mask = 0xFFFF
	_area.monitoring = true
	add_child(_area)
	var ac := CollisionShape3D.new()
	var acyl := CylinderShape3D.new()
	acyl.radius = radius - 0.15
	acyl.height = 1.6
	ac.shape = acyl
	ac.position.y = height + 0.8
	_area.add_child(ac)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	# Lửa bập bùng
	for i in _flames.size():
		var f := _flames[i]
		var k := 1.0 + sin(_t * 9.0 + i * 1.7) * 0.12 + sin(_t * 23.0 + i) * 0.06
		f.scale = Vector3(1.0, k * (1.0 + _pulse * 0.6), 1.0)
		_flame_mats[i].emission_energy_multiplier = 1.2 + _pulse * 2.0
	_pulse = maxf(_pulse - delta * 0.8, 0.0)
	_glow = 0.25 + _pulse * 0.75 + sin(_t * 2.0) * 0.05
	_emblem.set_shader_parameter("glow", _glow)
	_check -= delta
	if _check <= 0.0:
		_check = 0.2
		for b in _area.get_overlapping_bodies():
			if b.is_in_group("player"):
				_charge(b as Node3D)
				break


func _charge(player: Node3D) -> void:
	var zone := _zone()
	if zone == null:
		return
	if zone.call("recharge"):
		_pulse = 1.0
		get_tree().call_group("hud", "flash_message", charged_text, 2.6)
		charged.emit()
	elif _pulse < 0.3:
		_pulse = 0.3   # đã đầy: chỉ ánh nhẹ khi đứng trên đền


## DayNightZone chứa đền
func _zone() -> Node:
	for z in get_tree().get_nodes_in_group("day_night_zone"):
		if z.has_method("contains") and z.call("contains", global_position):
			return z
	return null


## InteractHighlight: đền luôn sáng viền khi lại gần
func can_highlight() -> bool:
	return true


func _mesh(m: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _cyl(top: float, bottom: float, h: float, seg: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cone(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 6
	c.rings = 1
	return c
