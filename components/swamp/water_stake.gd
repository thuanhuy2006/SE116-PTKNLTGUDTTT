@tool
class_name WaterStake
extends Node3D

## Cọc đo nước: cọc gỗ cắm từ đáy lên, quấn 3 vòng màu đúng ở độ cao 3 mực nước (`levels`, y thế giới) – cùng màu
## thước trên Tháp điều thủy (`WaterTower.LEVEL_COLORS`) để người chơi đoán nước lên / xuống thì chỗ này ra sao.
## Gốc node ở chân cọc (đáy); trang trí, không va chạm.

@export var levels: Array = [0.0, 2.0, 4.0]:
	set(v):
		levels = v
		_rebuild()
@export var top := 5.6:
	set(v):
		top = v
		_rebuild()


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for ch in get_children():
		if ch.has_meta("gen"):
			remove_child(ch)
			ch.free()
	var base := global_position.y if is_inside_tree() else position.y
	var h := maxf(top - base, 1.0)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.4, 0.3, 0.2)
	var post := MeshInstance3D.new()
	post.set_meta("gen", true)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.12
	cm.bottom_radius = 0.16
	cm.height = h
	cm.radial_segments = 8
	post.mesh = cm
	post.material_override = wood
	post.position.y = h * 0.5
	add_child(post)
	for i in levels.size():
		var ring := MeshInstance3D.new()
		ring.set_meta("gen", true)
		var rm := CylinderMesh.new()
		rm.top_radius = 0.19
		rm.bottom_radius = 0.19
		rm.height = 0.18
		rm.radial_segments = 10
		ring.mesh = rm
		var m := StandardMaterial3D.new()
		var col: Color = WaterTower.LEVEL_COLORS[clampi(i, 0, 2)]
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.5
		ring.material_override = m
		ring.position.y = float(levels[i]) + 0.05 - base
		add_child(ring)
