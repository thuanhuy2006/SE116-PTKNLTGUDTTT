class_name GaugeGear
extends Area3D

## Bánh răng đồng của trụ điều thủy: lơ lửng xoay trên bệ đá, cột sáng. Foxy chạm → nhặt, lắp luôn vào `gauge`
## (`WaterGauge.unlock()`), HUD báo, camera lia tới trụ.

signal picked

@export var gauge: NodePath
@export var message := "Nhặt được bánh răng – đã lắp vào trụ điều thủy ở Làng!"
## Hình: "gear" bánh răng đồng · "helm" bánh lái gỗ · "key" chìa khóa cống · "seal" ấn đá tím (cổng Đảo Tổ)
@export_enum("gear", "helm", "key", "seal") var look := "gear"
## Ẩn tới khi node này phát `died` (quái giữ ấn, ví dụ cá sấu chúa) – hiện ra chỗ quái chết
@export var reveal_on: NodePath
@export var reveal_offset := Vector3.ZERO
## Nhặt rồi thì nhớ (chơi tiếp từ checkpoint không hiện lại). Tắt cho Ấn 2: nhặt nó là khởi động chạy lũ (`FloodRun`) –
## chết / thoát trước khi thoát lũ thì phải nhặt lại để chạy lại; thoát lũ xong `SwampDebugStart` tự dựng lại.
@export var persist := true

## Đã nhặt (cổng ấn `SealGate` đọc)
var taken: bool:
	get:
		return _done

## Cho `FloatingProp.route_source` (bánh lái mở phà xác thuyền)
var is_on: bool:
	get:
		return _done

var _vis: Node3D
var _t := 0.0
var _done := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 | 2
	monitorable = false
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 1.2
	cs.shape = sp
	cs.position.y = 1.0
	add_child(cs)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.45, 0.46, 0.4)
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.7
	bm.bottom_radius = 0.9
	bm.height = 0.5
	base.mesh = bm
	base.material_override = stone
	base.position.y = 0.25
	add_child(base)
	_vis = Node3D.new()
	_vis.position.y = 1.5
	add_child(_vis)
	var gm := StandardMaterial3D.new()
	if look == "seal":
		gm.albedo_color = Color(0.55, 0.4, 0.9)
		gm.emission = Color(0.7, 0.5, 1.0)
	gm.albedo_color = Color(0.85, 0.68, 0.3) if look != "seal" else Color(0.55, 0.4, 0.9)
	gm.metallic = 0.6
	gm.roughness = 0.35
	gm.emission_enabled = true
	gm.emission = Color(0.9, 0.65, 0.25) if look != "seal" else Color(0.7, 0.5, 1.0)
	gm.emission_energy_multiplier = 0.5
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.45
	dm.bottom_radius = 0.45
	dm.height = 0.14
	disc.mesh = dm
	disc.material_override = gm
	disc.rotation.x = PI * 0.5
	_vis.add_child(disc)
	if look == "seal":
		var gem := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.7, 0.9, 0.3)
		gem.mesh = pm
		gem.material_override = gm
		_vis.add_child(gem)
		var gem2 := MeshInstance3D.new()
		gem2.mesh = pm
		gem2.material_override = gm
		gem2.rotation.z = PI
		gem2.position.y = -0.55
		_vis.add_child(gem2)
		disc.visible = false
	if look == "key":
		disc.visible = false
		var ring := MeshInstance3D.new()
		var tk := TorusMesh.new()
		tk.inner_radius = 0.16
		tk.outer_radius = 0.26
		ring.mesh = tk
		ring.material_override = gm
		ring.rotation.x = PI * 0.5
		ring.position.x = -0.35
		_vis.add_child(ring)
		var shaft := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.7, 0.08, 0.08)
		shaft.mesh = sb
		shaft.material_override = gm
		shaft.position.x = 0.15
		_vis.add_child(shaft)
		for k in 2:
			var bit := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(0.08, 0.2, 0.08)
			bit.mesh = bb
			bit.material_override = gm
			bit.position = Vector3(0.3 + k * 0.15, -0.12, 0)
			_vis.add_child(bit)
	if look == "helm":
		dm.top_radius = 0.18
		dm.bottom_radius = 0.18
		var rim := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.48
		tm.outer_radius = 0.6
		rim.mesh = tm
		rim.material_override = gm
		rim.rotation.x = PI * 0.5
		_vis.add_child(rim)
	for k in (8 if look == "gear" or look == "helm" else 0):
		var tooth := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(0.16, 0.18, 0.14) if look == "gear" else Vector3(0.08, 0.95, 0.08)
		tooth.mesh = tb
		tooth.material_override = gm
		var a := k * TAU / 8.0
		tooth.position = Vector3(cos(a) * 0.52, sin(a) * 0.52, 0) if look == "gear" else Vector3(cos(a) * 0.35, sin(a) * 0.35, 0)
		tooth.rotation.z = a if look == "gear" else a - PI * 0.5
		_vis.add_child(tooth)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.35
	cm.bottom_radius = 0.5
	cm.height = 6.0
	beam.mesh = cm
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	lm.albedo_color = Color(1.0, 0.8, 0.4, 0.25)
	beam.material_override = lm
	beam.position.y = 3.0
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	body_entered.connect(_on_body)
	if not reveal_on.is_empty():
		var src := get_node_or_null(reveal_on)
		# quái giữ đồ đã bị hạ từ lượt trước mà chưa nhặt → đồ hiện sẵn ở chỗ đặt
		if src and src.has_signal("died") and not _was_cleared(src):
			visible = false
			monitoring = false
			src.connect("died", func(e: Node) -> void:
				var at := (e as Node3D).global_position
				global_position = Vector3(at.x, global_position.y, at.z) + reveal_offset
				visible = true
				set_deferred("monitoring", true))
	if persist and _was_cleared(self):
		_done = true
		visible = false
		monitoring = false
		_unlock_gauge.call_deferred()


func _unlock_gauge() -> void:
	var g := get_node_or_null(gauge)
	if g and g.has_method("unlock"):
		g.call("unlock")


func _process(delta: float) -> void:
	_t += delta
	if _vis and not _done:
		_vis.rotation.y = _t * 1.6
		_vis.position.y = 1.5 + sin(_t * 2.0) * 0.12


func _on_body(b: Node3D) -> void:
	if _done or not b.is_in_group("player"):
		return
	_done = true
	if persist:
		_remember_cleared()
	_unlock_gauge()
	var g := get_node_or_null(gauge)
	get_tree().call_group("hud", "flash_message", message, 3.0)
	if g:
		CameraFocus.show(self, (g as Node3D).global_position + Vector3(0, 6, 0), 1.6)
	picked.emit()
	var tw := create_tween()
	tw.tween_property(_vis, "scale", Vector3.ZERO, 0.4)
	tw.tween_callback(queue_free)


## SaveManager lúc chạy (không gọi thẳng tên autoload: test `--script` biên dịch trước khi autoload đăng ký)
func _was_cleared(n: Node) -> bool:
	var sm := get_node_or_null("/root/SaveManager")
	return sm != null and bool(sm.call("is_cleared", n))


func _remember_cleared() -> void:
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null:
		sm.call("mark_cleared", self)
