class_name SunSealSlab
extends StaticBody3D

## Vách đá phong ấn mặt trời: tấm đá chắn khe đường, mặt trước (+Z cục bộ) có đĩa mặt trời vàng.
## Nhận tia nắng từ SolarMirror (`receive_beam`) liên tục `charge_time` giây → đĩa rực sáng, vách trượt xuống
## lòng đất (tắt va chạm), lia camera + 1 dòng HUD. Lưu SaveManager; vào lại màn thì vách đã hạ sẵn.
## Dựng hình bằng code (không cần asset riêng) – kích thước theo `size`.

signal opened

@export var size := Vector3(6.6, 5.2, 1.2)
@export var charge_time := 0.6
## Độ cao tâm đĩa mặt trời (m, từ chân vách) – đặt ngang tia gương; < 0 → 58% chiều cao
@export var disc_height := -1.0
@export var open_message := ""
## Khung chạm khắc 2 bên (cột) – trang trí
@export var side_posts := true

var is_on := false
var _charge := 0.0
var _beam_timer := 0.0
var _disc_mat: StandardMaterial3D
var _light: OmniLight3D
var _vis: Node3D
var _col: CollisionShape3D


func _ready() -> void:
	add_to_group(&"no_gun_auto_aim")
	_build()
	if SaveManager.is_cleared(self):
		is_on = true
		_vis.position.y = -size.y - 0.3
		_col.disabled = true
		_set_disc(1.0)


func _build() -> void:
	_vis = Node3D.new()
	_vis.name = "Visual"
	add_child(_vis)
	var stone := AqueductMeshKit.make_sandstone_mat()
	var slab := MeshInstance3D.new()
	slab.name = "Slab"
	var bm := BoxMesh.new()
	bm.size = size
	slab.mesh = bm
	slab.material_override = stone
	slab.position.y = size.y * 0.5
	_vis.add_child(slab)
	# Viền chạm trên đỉnh + gờ ngang
	var dark := stone.duplicate() as StandardMaterial3D
	dark.albedo_color = Color(0.78, 0.66, 0.5)
	for spec in [[Vector3(size.x + 0.3, 0.35, size.z + 0.25), size.y + 0.17], [Vector3(size.x + 0.1, 0.22, size.z + 0.12), size.y * 0.28]]:
		var band := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = spec[0]
		band.mesh = bb
		band.material_override = dark
		band.position.y = float(spec[1])
		_vis.add_child(band)
	# Đĩa mặt trời (trụ dẹt quay ra +Z) + các tia khắc
	var disc := MeshInstance3D.new()
	disc.name = "SunDisc"
	var cm := CylinderMesh.new()
	cm.top_radius = 1.05
	cm.bottom_radius = 1.05
	cm.height = 0.16
	disc.mesh = cm
	disc.rotation.x = PI * 0.5
	disc.position = Vector3(0.0, disc_height if disc_height > 0.0 else size.y * 0.58, size.z * 0.5 + 0.06)
	_disc_mat = StandardMaterial3D.new()
	_disc_mat.albedo_color = Color(0.86, 0.66, 0.22)
	_disc_mat.metallic = 0.6
	_disc_mat.roughness = 0.35
	_disc_mat.emission_enabled = true
	_disc_mat.emission = Color(1.0, 0.78, 0.25)
	disc.material_override = _disc_mat
	_vis.add_child(disc)
	for k in 8:
		var ray := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.18, 0.55, 0.1)
		ray.mesh = rb
		ray.material_override = _disc_mat
		var a := TAU * float(k) / 8.0
		ray.position = disc.position + Vector3(sin(a) * 1.45, cos(a) * 1.45, 0.0)
		ray.rotation.z = -a
		_vis.add_child(ray)
	if side_posts:
		for sx in [-1.0, 1.0]:
			var post := MeshInstance3D.new()
			var pb := BoxMesh.new()
			pb.size = Vector3(0.7, size.y + 0.9, size.z + 0.5)
			post.mesh = pb
			post.material_override = dark
			post.position = Vector3(sx * (size.x * 0.5 + 0.2), (size.y + 0.9) * 0.5, 0.0)
			add_child(post)   # cột 2 bên đứng yên (không hạ theo tấm đá)
			var pc := CollisionShape3D.new()
			var pbs := BoxShape3D.new()
			pbs.size = pb.size
			pc.shape = pbs
			pc.position = post.position
			add_child(pc)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.8, 0.35)
	_light.omni_range = 7.0
	_light.position = disc.position + Vector3(0, 0, 1.0)
	_vis.add_child(_light)
	_col = CollisionShape3D.new()
	_col.name = "SlabShape"
	var bs := BoxShape3D.new()
	bs.size = size
	_col.shape = bs
	_col.position.y = size.y * 0.5
	add_child(_col)
	_set_disc(0.0)


func _set_disc(t: float) -> void:
	if _disc_mat:
		_disc_mat.emission_energy_multiplier = lerpf(0.15, 3.5, t)
	if _light:
		_light.light_energy = lerpf(0.0, 2.6, t)


## Gọi từ SolarMirror mỗi khung khi tia chạm vào
func receive_beam(_is_night: bool = false) -> void:
	_beam_timer = 0.15


func _physics_process(delta: float) -> void:
	if is_on:
		return
	_beam_timer = maxf(_beam_timer - delta, 0.0)
	if _beam_timer > 0.0:
		_charge = minf(_charge + delta, charge_time)
	else:
		_charge = maxf(_charge - delta * 2.0, 0.0)
	_set_disc(_charge / maxf(charge_time, 0.01) * 0.6)
	if _charge >= charge_time:
		open()


func open() -> void:
	if is_on:
		return
	is_on = true
	SaveManager.mark_cleared(self)
	_set_disc(1.0)
	if open_message != "":
		get_tree().call_group("hud", "flash_message", open_message, 3.0)
	var sink := func() -> void:
		var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_interval(0.5)
		tw.tween_property(_vis, "position:y", -size.y - 0.3, 2.0)
		tw.tween_callback(func() -> void: _col.disabled = true)
	CameraFocus.show(self, global_position + Vector3.UP * 2.0, 2.6, sink)
	opened.emit()
