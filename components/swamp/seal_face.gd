class_name SealFace
extends StaticBody3D

## Mặt tượng đá cổ dưới gốc Cây Tổ (④) – giữ 3 Ấn + cửa hầm boss. Hình: `assets/models/swamp/props/seal_face.tscn`
## (`SwampSealFaceBuilder`): đầu tượng khắc nổi, 3 hốc thoi (trán, mắt trái, mắt phải), miệng vòm bị hàm đá có răng
## + rễ Cây Tổ quấn ngang ngậm kín. Gốc node = chân giữa miệng ở mặt đất, mặt tượng nhìn +z.
## Mỗi lần nhặt một Ấn (`seals[i]` – GaugeGear, signal `picked`) → cắt cảnh (KHÔNG lia – các Ấn nhặt ở rất xa): cả
## màn tạm dừng, camera riêng đặt sẵn trước mặt tượng (`CAM_OFFSET`) bật lên, Ấn thứ i bay vào hốc của nó (trán → mắt
## trái → mắt phải theo thứ tự `seals`), lóe sáng tím, giữ `cut_hold` giây rồi cắt về camera Foxy. Ấn đã nhặt mà không
## qua signal (debug start) thì đặt sẵn, không cắt cảnh. Đủ 3 Ấn → `is_open` + signal `opened` (TideTree rút nước khỏi
## bãi) – cảnh của Ấn cuối giữ thêm để thấy miệng tượng mở. `mouth_source` (node có `is_on` – TideTree) bật → hàm đá
## sụt xuống đất, rễ ngang miệng héo rút, hết va chạm miệng → `mouth_open` (lối hầm boss).
## Va chạm: 2 khối má + khối trán (chừa miệng) + khối chặn miệng (tắt khi mở).

signal opened
signal mouth_opened
signal seal_placed(index: int)

const MODEL := "res://assets/models/swamp/props/seal_face.tscn"
## Vị trí camera cắt cảnh (hệ tọa độ của mặt tượng – mặt nhìn +z) và điểm nhìn
const CAM_OFFSET := Vector3(1.3, 3.2, 10.2)
const CAM_LOOK := Vector3(0, 2.5, 0)

@export var seals: Array[NodePath] = []
@export var mouth_source: NodePath
## Thời gian giữ cảnh sau khi Ấn vào hốc (giây)
@export var cut_hold := 1.4

var is_open := false
var mouth_open := false
## Đang chiếu cảnh đặt Ấn
var placing := false
var _vis: Node3D
var _mouth_block: CollisionShape3D
var _gems: Array[MeshInstance3D] = []
var _gem_pos: Array[Vector3] = []
var _placed: Array[bool] = []
var _queued: Array[bool] = []
var _queue: Array[int] = []
var _light: OmniLight3D
var _cam: Camera3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	collision_layer = 1
	collision_mask = 0
	var ps := load(MODEL) as PackedScene
	if ps:
		_vis = ps.instantiate()
		add_child(_vis)
		for i in 3:
			var g := _vis.get_node_or_null("Gem_%d" % (i + 1)) as MeshInstance3D
			if g:
				g.visible = false
				_gems.append(g)
				_gem_pos.append(g.position)
	for i in seals.size():
		_placed.append(false)
		_queued.append(false)
	var hw := SwampShapes.SEAL_W
	var mw := SwampShapes.SEAL_MOUTH_W
	var mt := SwampShapes.SEAL_MOUTH_Y0 + SwampShapes.SEAL_MOUTH_RISE
	for sx: float in [-1.0, 1.0]:
		_box(Vector3(hw - mw - 0.1, 3.0, 1.6), Vector3(sx * (mw + 0.1 + (hw - mw - 0.1) * 0.5), 1.5, -0.55))
	_box(Vector3(hw * 2.0 - 0.6, SwampShapes.SEAL_H - mt, 1.6), Vector3(0, mt + (SwampShapes.SEAL_H - mt) * 0.5, -0.55))
	_mouth_block = _box(Vector3(mw * 2.0, mt, 0.8), Vector3(0, mt * 0.5, 0.15))
	_light = OmniLight3D.new()
	_light.light_color = SwampShapes.SEAL_GLOW
	_light.light_energy = 0.0
	_light.omni_range = 5.0
	_light.position = Vector3(0, 3.0, 1.2)
	add_child(_light)
	_cam = Camera3D.new()
	_cam.name = "CutCamera"
	_cam.fov = 50.0
	add_child(_cam)
	_cam.look_at_from_position(to_global(CAM_OFFSET), to_global(CAM_LOOK), Vector3.UP)
	for i in seals.size():
		var s := get_node_or_null(seals[i])
		if s and s.has_signal("picked"):
			s.connect("picked", _on_picked.bind(i))
	_restore.call_deferred()


## Đã mở miệng tượng ở lượt chơi map này (lưu theo node – xóa khi hoàn thành map): vào lại map (chết ở màn boss / thoát
## giữa chừng) thì mặt tượng đủ 3 Ấn + miệng mở sẵn, Ấn không rơi lại, bãi triều đã rút → đi thẳng vào hầm boss
func _restore() -> void:
	var st: Variant = SaveManager.get_node_state(self)
	if not (st is Dictionary and bool((st as Dictionary).get("mouth", false))):
		return
	for np in seals:
		var sn := get_node_or_null(np)
		if sn:
			sn.queue_free()
	var src := get_node_or_null(mouth_source)
	if src and src.has_method("restore_done"):
		src.call("restore_done")
	set_state(true, true)
	mouth_opened.emit()


func _box(size: Vector3, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	add_child(cs)
	return cs


func taken_count() -> int:
	var n := 0
	for p in seals:
		var s := get_node_or_null(p)
		if s == null or bool(s.get("taken")):
			n += 1
	return n


func placed_count() -> int:
	return _placed.count(true)


func _on_picked(i: int) -> void:
	if i >= _placed.size() or _placed[i] or _queued[i]:
		return
	_queued[i] = true
	_queue.append(i)
	if not placing:
		_run_queue()


func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return
	# Ấn đã nhặt mà không qua signal (debug start / test) → đặt sẵn, không cắt cảnh
	for i in seals.size():
		if _placed[i] or _queued[i]:
			continue
		var s := get_node_or_null(seals[i])
		if s == null or bool(s.get("taken")):
			_set_gem(i, true)
	if not is_open and not placing and seals.size() > 0 and placed_count() >= seals.size():
		_finish_open()
	if is_open and not mouth_open and not placing:
		_try_mouth(true)


func _set_gem(i: int, on: bool) -> void:
	_placed[i] = on
	if i < _gems.size():
		_gems[i].visible = on
		_gems[i].position = _gem_pos[i]
		_gems[i].scale = Vector3.ONE
	_light.light_energy = 0.8 * placed_count()


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


## Chiếu lần lượt các Ấn đang chờ
func _run_queue() -> void:
	placing = true
	var p := _player()
	var cut := p != null and (not ("camera_focus_enabled" in p) or bool(p.get("camera_focus_enabled")))
	var prev_cam: Camera3D = null
	var was_paused := get_tree().paused
	var huds := {}
	if cut:
		prev_cam = get_viewport().get_camera_3d()
		get_tree().paused = true
		_cam.make_current()
		# HUD vẫn chạy trong lúc màn dừng (dòng thông báo hiện / tắt đúng giờ)
		for h in get_tree().get_nodes_in_group("hud"):
			# HudHost (group "hud") + GameHud nó điều khiển (dòng thông báo hiện trên GameHud)
			for n: Variant in [h, h.get("hud") if "hud" in h else null]:
				if n is Node and not huds.has(n):
					huds[n] = (n as Node).process_mode
					(n as Node).process_mode = Node.PROCESS_MODE_ALWAYS
	while not _queue.is_empty():
		var i: int = _queue.pop_front()
		await _place_one(i, cut)
		if not is_open and placed_count() >= seals.size():
			_finish_open()
			if cut:
				await _try_mouth(false)
		if cut:
			await get_tree().create_timer(cut_hold, true).timeout
	if cut:
		_cam.current = false
		if prev_cam and is_instance_valid(prev_cam):
			prev_cam.make_current()
		get_tree().paused = was_paused
		for h in huds:
			if is_instance_valid(h):
				h.process_mode = huds[h]
		var hp := p.get_node_or_null("Health") if is_instance_valid(p) else null
		if hp and hp.has_method("grant_quiet_immunity"):
			hp.call("grant_quiet_immunity", 0.8)
	placing = false


## Ấn thứ i hiện ra trước hốc, bay vào, lóe sáng
func _place_one(i: int, cut: bool) -> void:
	if i >= _gems.size():
		_placed[i] = true
		return
	var g := _gems[i]
	var to := _gem_pos[i]
	var tw := create_tween()
	if cut:
		tw.tween_interval(0.35)
	tw.tween_callback(func() -> void:
		g.position = to + Vector3(0.0, -0.4, 3.2)
		g.scale = Vector3.ONE * 0.4
		g.rotation = Vector3.ZERO
		g.visible = true)
	var fly := 0.6 if cut else 0.3
	tw.tween_property(g, "position", to, fly).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(g, "scale", Vector3.ONE, fly)
	tw.parallel().tween_property(g, "rotation:y", TAU, fly)
	tw.tween_callback(func() -> void:
		_placed[i] = true
		_burst(g.global_position)
		seal_placed.emit(i))
	# lóe sáng rồi dịu lại theo số Ấn đã vào
	tw.tween_property(_light, "light_energy", 5.0, 0.08)
	tw.parallel().tween_property(g, "scale", Vector3.ONE * 1.35, 0.08)
	tw.tween_property(g, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_light, "light_energy", 0.8 * (placed_count() + 1), 0.6)
	tw.tween_callback(func() -> void:
		if placed_count() < seals.size():
			get_tree().call_group("hud", "flash_message", "Ấn đã vào mặt tượng đá (%d / %d)" % [placed_count(), seals.size()], 2.2))
	await tw.finished
	_light.light_energy = 0.8 * placed_count()


## Tia sáng tím bung ra ở hốc vừa nhận Ấn
func _burst(at: Vector3) -> void:
	var ps := CPUParticles3D.new()
	ps.one_shot = true
	ps.emitting = false
	ps.amount = 28
	ps.lifetime = 0.7
	ps.explosiveness = 0.95
	ps.direction = Vector3(0, 0, 1)
	ps.spread = 75.0
	ps.initial_velocity_min = 1.5
	ps.initial_velocity_max = 3.5
	ps.gravity = Vector3.ZERO
	ps.damping_min = 2.0
	ps.damping_max = 3.0
	ps.scale_amount_min = 0.5
	ps.scale_amount_max = 1.0
	var m := SphereMesh.new()
	m.radial_segments = 6   # cầu mặc định của Godot 4.224 tam giác – nhân số hạt thì rất nặng
	m.rings = 3
	m.radius = 0.05
	m.height = 0.1
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = SwampShapes.SEAL_GLOW
	mat.emission_enabled = true
	mat.emission = SwampShapes.SEAL_GLOW
	mat.emission_energy_multiplier = 3.0
	m.material = mat
	ps.mesh = m
	var sc := Curve.new()
	sc.add_point(Vector2(0, 1))
	sc.add_point(Vector2(1, 0))
	ps.scale_amount_curve = sc
	add_child(ps)
	ps.global_position = at + Vector3(0, 0, 0.15)
	ps.emitting = true
	get_tree().create_timer(1.2, true).timeout.connect(ps.queue_free)


func _finish_open() -> void:
	is_open = true
	_light.light_energy = 2.4
	opened.emit()


## Nguồn mở miệng đã bật → mở (`focus` = lia camera như cũ; trong cảnh cắt thì không)
func _try_mouth(focus: bool) -> void:
	if mouth_source.is_empty():
		return
	var s := get_node_or_null(mouth_source)
	if s == null:
		return
	if s.has_method("_check_seal"):
		s.call("_check_seal")
	if bool(s.get("is_on")):
		await open_mouth(focus)


## Hàm đá sụt xuống, rễ ngang miệng héo rút → lối hầm boss
func open_mouth(with_focus := true) -> void:
	if not mouth_open:
		Sfx.play(&"weapon_unlock", 0.0, 0.02)
	if mouth_open:
		return
	mouth_open = true
	SaveManager.set_node_state(self, {"mouth": true})
	if _mouth_block:
		_mouth_block.set_deferred("disabled", true)
	if with_focus:
		CameraFocus.show(self, global_position + Vector3(0, 1.2, 0), 2.0)
	if _vis == null:
		mouth_opened.emit()
		return
	var jaw := _vis.get_node_or_null("Jaw") as Node3D
	var roots := _vis.get_node_or_null("MouthRoots") as Node3D
	var tw := create_tween()
	if roots:
		tw.tween_property(roots, "scale", Vector3(1.0, 0.05, 0.6), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(roots.hide)
	if jaw:
		tw.tween_callback(func() -> void: Sfx.play(&"stone_door", -1.0, 0.03, 0.9))
		tw.tween_property(jaw, "position:y", -2.3, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: mouth_opened.emit())
	await tw.finished


## Debug start / test: đặt sẵn trạng thái
func set_state(placed: bool, opened_mouth: bool) -> void:
	if placed:
		is_open = true
		for i in seals.size():
			_set_gem(i, true)
		_light.light_energy = 2.4
	if opened_mouth:
		mouth_open = true
		if _mouth_block:
			_mouth_block.disabled = true
		if _vis:
			(_vis.get_node("Jaw") as Node3D).position.y = -2.3
			(_vis.get_node("MouthRoots") as Node3D).hide()
