class_name RootTunnel
extends Area3D

## Hầm rễ – lối tắt một chiều (map Rừng, 12/2026): hốc rễ dưới gốc thân rễ lớn ở Thung lũng. Lúc đầu bị bó rễ nhiễm
## bịt kín; khi nguồn `source` bật (RootNetwork – đứt đủ 3 củ rễ, thân rễ héo dần tới đây) thì bó rễ rút xuống, lộ
## miệng hầm. Foxy bước vào → màn tối nhanh → ra ở hốc rễ `exit` (Ngã ba) → sáng lại. Không cần đi ngược cả Thung lũng.
## Hình dựng bằng code (vòng rễ quanh miệng hầm + lòng hầm tối + bó rễ bịt). Hốc ra ở Ngã ba: `RootTunnelExit` (chỉ hình).

@export var source: NodePath
@export var exit: NodePath
@export var open_message := "Rễ héo để lộ hầm rễ – lối tắt về Ngã ba!"
@export var travel_text := "Theo hầm rễ về Ngã ba…"
@export var mouth_radius := 1.6

var is_open := false
var _busy := false
var _src: Node
var _bars: Node3D
var _cd := 0.0


func _ready() -> void:
	add_to_group(&"highlightable")
	collision_layer = 0
	collision_mask = 1 | 2
	monitoring = true
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = mouth_radius * 0.8
	cyl.height = 2.4
	cs.shape = cyl
	cs.position.y = 1.2
	add_child(cs)
	_build_visual(self, true)
	_src = get_node_or_null(source)
	body_entered.connect(_on_body)
	if _src != null and bool(_src.get("is_on")):
		_set_open(true, true)


## Hình miệng hầm: lòng tối + vòng rễ cong + (tùy) bó rễ bịt. Dùng chung cho hốc ra (`RootTunnel.build_exit`).
func _build_visual(host: Node3D, with_bars: bool) -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.02, 0.015, 0.03)
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var root_mat := StandardMaterial3D.new()
	root_mat.albedo_color = Color(0.3, 0.2, 0.14)
	root_mat.roughness = 0.9
	var hole := MeshInstance3D.new()
	hole.name = "Hole"
	var cm := CylinderMesh.new()
	cm.top_radius = mouth_radius
	cm.bottom_radius = mouth_radius * 0.8
	cm.height = 0.1
	hole.mesh = cm
	hole.material_override = dark
	hole.position.y = 0.06
	host.add_child(hole)
	# vòng rễ cong quanh miệng hầm (6 đoạn rễ uốn)
	for i in 7:
		var a := TAU * float(i) / 7.0
		var arc := MeshInstance3D.new()
		arc.name = "RootArc%d" % i
		var tm := TorusMesh.new()
		tm.inner_radius = 0.16
		tm.outer_radius = 0.34
		tm.rings = 10
		tm.ring_segments = 6
		arc.mesh = tm
		arc.material_override = root_mat
		arc.scale = Vector3(1.0, 2.2, 1.0)
		arc.position = Vector3(cos(a) * mouth_radius, 0.55, sin(a) * mouth_radius)
		arc.rotation = Vector3(0.0, -a, deg_to_rad(80.0))
		host.add_child(arc)
	# vòm rễ phía sau (phía bắc, xa camera) để miệng hầm đọc được từ camera trên cao
	for i in 3:
		var arch := MeshInstance3D.new()
		arch.name = "Arch%d" % i
		var tm2 := TorusMesh.new()
		tm2.inner_radius = mouth_radius * 0.95 - i * 0.12
		tm2.outer_radius = mouth_radius * 0.95 - i * 0.12 + 0.28
		tm2.rings = 16
		tm2.ring_segments = 6
		arch.mesh = tm2
		arch.material_override = root_mat
		arch.position = Vector3(0, 0.1, -0.3 - i * 0.12)
		arch.rotation = Vector3(deg_to_rad(80.0 - i * 6.0), 0, 0)
		host.add_child(arch)
	if not with_bars:
		return
	# bó rễ nhiễm bịt miệng hầm (InfectionTint nhuộm tím) – rút xuống khi mở
	_bars = Node3D.new()
	_bars.name = "Bars"
	host.add_child(_bars)
	var bar_mat := StandardMaterial3D.new()
	bar_mat.albedo_color = Color(0.36, 0.22, 0.32)
	for i in 5:
		var b := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.16
		c.bottom_radius = 0.24
		c.height = 2.6
		c.radial_segments = 6
		b.mesh = c
		b.material_override = bar_mat
		var t := float(i) / 4.0 - 0.5
		b.position = Vector3(t * mouth_radius * 1.6, 1.0, 0.0)
		b.rotation = Vector3(0.0, 0.0, t * 0.6 + (0.25 if i % 2 == 0 else -0.25))
		_bars.add_child(b)
	var body := StaticBody3D.new()
	body.name = "Block"
	var bs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(mouth_radius * 2.0, 2.4, mouth_radius * 2.0)
	bs.shape = box
	bs.position.y = 1.2
	body.add_child(bs)
	_bars.add_child(body)


func _physics_process(delta: float) -> void:
	_cd = maxf(0.0, _cd - delta)
	if not is_open and _src != null and bool(_src.get("is_on")):
		_set_open(true, false)


func _set_open(v: bool, instant: bool) -> void:
	is_open = v
	if _bars == null:
		return
	var blk := _bars.get_node_or_null("Block") as StaticBody3D
	if blk:
		blk.process_mode = Node.PROCESS_MODE_DISABLED
		for c in blk.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).set_deferred("disabled", true)
	if instant:
		_bars.visible = false
		return
	var tw := create_tween()
	tw.tween_property(_bars, "position:y", -2.8, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: _bars.visible = false)
	if open_message != "":
		get_tree().call_group("hud", "flash_message", open_message, 3.0)


func can_highlight() -> bool:
	return is_open


func _on_body(b: Node3D) -> void:
	if not is_open or _busy or _cd > 0.0 or not b.is_in_group("player"):
		return
	var ex := get_node_or_null(exit) as Node3D
	if ex == null:
		return
	_busy = true
	if "cinematic_lock" in b:
		b.set("cinematic_lock", true)
	if b is CharacterBody3D:
		(b as CharacterBody3D).velocity = Vector3.ZERO
	Sfx.play_3d(&"wood_break", global_position, -4.0, 0.06)
	await ScreenFade.fade_out(self, 0.35, travel_text)
	if is_instance_valid(b):
		b.global_position = ex.global_position + Vector3.UP * 0.3
		if b.has_method("reset_physics_interpolation"):
			b.reset_physics_interpolation()
	await get_tree().create_timer(0.35).timeout
	if is_instance_valid(b) and "cinematic_lock" in b:
		b.set("cinematic_lock", false)
	await ScreenFade.fade_in(self, 0.4)
	_cd = 1.0
	_busy = false


## Hốc rễ phía ra (chỉ hình, không va chạm) – gọi từ script dựng / chỉnh map
static func build_exit(host: Node3D, radius := 1.6) -> void:
	var t := RootTunnel.new()
	t.mouth_radius = radius
	t._build_visual(host, false)
	t.free()
