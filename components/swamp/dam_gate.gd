class_name DamGate
extends StaticBody3D

## Cửa đập giữa hai hồ (cửa ra của một đảo): hai trụ đá + song gỗ chắn khe rộng `width` (trục x cục bộ), cao từ đáy
## bùn tới `top`. Mở khi đủ điều kiện: (`needs_unlock` → đã `unlock()` – chìa khóa cống) và mọi `sources` bật
## (`is_on`). Mở: song gỗ chìm xuống, hết va chạm, lia camera (lần đầu). `is_on` = đã mở. Gốc node ở mặt nước Thấp
## (y 0), tâm khe.

@export var width := 8.0
@export var top := 6.0
@export var bottom := -1.8
@export var needs_unlock := false
@export var sources: Array[NodePath] = []
@export var announce := true
## Mở sẵn từ đầu (song gỗ đã chìm, không HUD / lia camera) – cửa ① (thuyền chỉ cần nước Cao để nổi)
@export var start_open := false
## Cánh chắn vô hình mỗi bên (m, nối tiếp ngoài 2 trụ, cao tới `top` + 0,8) – chặn nhảy từ đỉnh đập thấp vòng qua
## cửa. Không mất khi cửa mở (chỉ khe giữa 2 trụ mở ra).
@export var wing := 0.0
## Mở cửa → nước tràn vào hồ `raise_ctrl` (SwampWaterLevel) lên mực `raise_to` (ví dụ cầu phao nổi lên); camera lia
## tới `raise_focus` (tọa độ thế giới, giữa đoạn nước dâng) thay cho chính cửa, giữ `raise_hold` s để thấy nước dâng.
@export var raise_ctrl: NodePath
@export var raise_to := -1
@export var raise_focus := Vector3.ZERO
@export var raise_hold := 3.6

var unlocked := false
var is_open := false
var is_on: bool:
	get:
		return is_open
var _bars: Node3D
var _bar_cs: CollisionShape3D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group("bullet_pass_through")
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.5, 0.5, 0.45)
	var tex := load("res://assets/textures/cliff_rock.png") as Texture2D
	if tex:
		stone.albedo_texture = tex
		stone.uv1_triplanar = true
		stone.uv1_scale = Vector3.ONE * 0.35
	var h := top - bottom
	for s in [-1.0, 1.0]:
		var p := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.8, h + 0.8, 2.4)
		p.mesh = bm
		p.material_override = stone
		p.position = Vector3(s * (width * 0.5 + 0.9), bottom + (h + 0.8) * 0.5, 0)
		add_child(p)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = bm.size
		cs.shape = bs
		cs.position = p.position
		add_child(cs)
	if wing > 0.0:
		for s in [-1.0, 1.0]:
			var wc := CollisionShape3D.new()
			var wb := BoxShape3D.new()
			wb.size = Vector3(wing, h + 0.8, 1.4)
			wc.shape = wb
			wc.position = Vector3(s * (width * 0.5 + 1.8 + wing * 0.5), bottom + (h + 0.8) * 0.5, 0)
			add_child(wc)
	# song gỗ mục (texture ván – SwampPlankKit)
	var wood := SwampPlankKit.wood_material(Color(0.36, 0.27, 0.18), false) if ResourceLoader.exists(SwampPlankKit.DIR + "planks_wood_tile.png") else StandardMaterial3D.new()
	if wood.albedo_texture == null:
		wood.albedo_color = Color(0.36, 0.27, 0.18)
	_bars = Node3D.new()
	add_child(_bars)
	var n := int(width / 0.9)
	for k in n:
		var b := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.16
		cm.bottom_radius = 0.18
		cm.height = h
		b.mesh = cm
		b.material_override = wood
		b.position = Vector3(-width * 0.5 + 0.45 + k * width / n, bottom + h * 0.5, 0)
		_bars.add_child(b)
	for y in [bottom + h * 0.35, top - 0.5]:
		var beam := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(width, 0.3, 0.35)
		beam.mesh = bb
		beam.material_override = wood
		beam.position = Vector3(0, y, 0)
		_bars.add_child(beam)
	_bar_cs = CollisionShape3D.new()
	var bs2 := BoxShape3D.new()
	bs2.size = Vector3(width, h, 0.6)
	_bar_cs.shape = bs2
	_bar_cs.position = Vector3(0, bottom + h * 0.5, 0)
	add_child(_bar_cs)
	if start_open:
		is_open = true
		_bar_cs.disabled = true
		_bars.position.y = -(top - bottom) - 0.5


func unlock() -> void:
	unlocked = true


func _physics_process(_delta: float) -> void:
	if is_open:
		return
	if needs_unlock and not unlocked:
		return
	for s in sources:
		var n := get_node_or_null(s)
		if n != null and not bool(n.get("is_on")):
			return
	open()


func open() -> void:
	if is_open:
		return
	is_open = true
	Sfx.play_3d(&"lever_gate", global_position, -0.5, 0.05)
	_bar_cs.disabled = true
	var tw := create_tween()
	tw.tween_property(_bars, "position:y", -(top - bottom) - 0.5, 1.6).set_trans(Tween.TRANS_SINE)
	get_tree().call_group("hud", "flash_message", "Cửa đập đã mở!", 2.0)
	var rc := get_node_or_null(raise_ctrl) if not raise_ctrl.is_empty() else null
	if rc and raise_to >= 0:
		rc.call("set_level", raise_to)
		if announce:
			CameraFocus.show(self, raise_focus, raise_hold)
	elif announce:
		CameraFocus.show(self, global_position + Vector3(0, 2, 0), 1.6)
