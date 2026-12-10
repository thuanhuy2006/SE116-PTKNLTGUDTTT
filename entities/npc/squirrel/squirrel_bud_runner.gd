class_name SquirrelBudRunner
extends SquirrelThief

## Sóc giành nụ hoa ở bãi hoa ong – lần gặp đầu (12/2026, thay câu đố 3 cọc dây leo + đuổi sóc).
## Bố trí thẳng hàng: bụi nụ hoa → cây treo tổ ong → cổng Ngã ba, cả cảnh diễn ra trước mặt người chơi.
##   1. Sóc nấp trong bụi (`route[0]`, có bụi che – `hide_scene`) cạnh nụ hoa, chưa hiện. Nụ hoa vào khung hình và Foxy
##      cách nụ dưới `trigger_radius` → sóc vọt ra giật nụ ngay (người chơi không kịp tới nụ trước).
##   2. Chạy theo `route`: tới điểm `bud_index` ngắt nụ; tới điểm `hive_index` (sát gốc cây tổ ong) đâm vào cây →
##      `hive.disturb()`: tổ rơi, ong ồ ra từ chỗ tổ vỡ.
##   3. Tới điểm cuối sát cổng: lia camera (gần thì chỉ rung), gặm `gnaw_time` giây → `is_on = true` (nguồn cho RootGate)
##      → chạy qua cổng tới `exit_point`, biến mất.
## Không có câu nhắc "đánh ong hay đi tiếp" – người chơi tự hiểu (bầy ong nằm giữa Foxy và cổng vừa mở).
## Lần gặp sau (SquirrelRescue) chờ `is_finished()`. Câu báo HUD (`*_text`) được DialogueManager thay bằng lời Sylph.

## Tổ ong bị sóc làm lay (BeehiveTrap – gọi `disturb()`)
@export var hive: NodePath
## Bụi hoa có nụ (chỗ sóc ngắt) – script tự dựng bụi hoa + nụ phát sáng ở đây
@export var bud_point := Vector3.ZERO
## Chỉ số điểm trong `route` trùng chỗ bụi hoa (sóc ngắt nụ khi tới điểm này)
@export var bud_index := 1
## Chỉ số điểm trong `route` sát gốc cây tổ ong (sóc đâm vào làm tổ rơi)
@export var hive_index := 2
## Bụi sóc nấp (dựng ở route[0])
@export var hide_scene := "res://assets/models/jungle/flower/flower_bush_green_large.tscn"
@export var bud_scene := "res://assets/models/jungle/flower/flower_bush_blue_bloom.tscn"
## Bên kia cổng – sóc chạy tới đây rồi biến mất
@export var exit_point := Vector3.ZERO
@export var gnaw_time := 1.8
@export var dash_speed := 9.0
@export_multiline var grab_text := "Sóc lao ra giành nụ hoa!"
@export_multiline var gate_text := "Sóc gặm đứt hàng rào gai – cổng Ngã ba mở!"

## Nguồn cho RootGate
var is_on := false
var _phase := 0        # 0 nấp trong bụi · 1 chạy (ngắt nụ) · 2 chờ camera · 3 gặm · 4 chạy qua cổng · 5 xong
var _bud_root: Node3D
var _bud: MeshInstance3D
var _gnaw_started := false
var _hide_bush: Node3D


func is_hittable() -> bool:
	return false


func on_tail_hit(_from_pos: Vector3, _from_echo: bool) -> void:
	if visible and _phase < 5:
		_say_text("Chít!")


func is_finished() -> bool:
	return _phase == 5


func _ready() -> void:
	super()
	_build_bud()
	_build_hide_bush()
	_amber_gem.visible = false


func _restore_cleared_state() -> void:
	is_on = true
	_phase = 5
	visible = false
	_area.monitorable = false
	if _bud_root:
		_bud_root.visible = false
	finished.emit.call_deferred()


func _process(delta: float) -> void:
	_state_t += delta
	if _player == null or not is_instance_valid(_player):
		var ps := get_tree().get_nodes_in_group("player")
		_player = ps[0] if ps.size() > 0 else null
	_process_bud(delta)
	match _phase:
		0:
			visible = false
			if (_req == null or bool(_req.call("is_finished"))) and route.size() >= 2:
				global_position = route[0]
				if _player and _player.global_position.distance_to(bud_point) < trigger_radius and _bud_on_screen():
					_start_run()
		1:
			_advance(delta, dash_speed)
			_run_anim(delta)
			if _seg_t >= 1.0:
				if _idx == bud_index:
					_take_bud()
				if _idx == hive_index:
					_bump_hive()
				if _idx >= route.size() - 1:
					_phase = 2
					_state_t = 0.0
					_idle_anim(delta)
					# lia camera tới sóc; tới nơi mới bắt đầu gặm (người chơi thấy trọn cảnh mở cổng)
					CameraFocus.show(self, global_position, gnaw_time + 1.2, func() -> void: _begin_gnaw())
				else:
					_begin_segment(global_position, route[_idx + 1])
					_idx += 1
		2:
			_idle_anim(delta)
			if _state_t > 6.0:
				_begin_gnaw()      # dự phòng: camera không gọi lại
		3:
			_gnaw(delta)
			if _state_t >= gnaw_time:
				is_on = true
				Sfx.play_3d(&"lever_gate", global_position, -1.5, 0.05, 1.0)
				SaveManager.mark_cleared(self)
				get_tree().call_group("hud", "flash_message", gate_text, 3.0)
				_say_text("Xong rồi!")
				_phase = 4
				_state_t = 0.0
				_begin_segment(global_position, exit_point if exit_point != Vector3.ZERO else global_position)
		4:
			if _state_t > 0.6:
				_advance(delta, run_speed)
				_run_anim(delta)
			if _seg_t >= 1.0:
				_phase = 5
				var t := create_tween()
				t.tween_property(self, "scale", Vector3.ONE * 0.01, 0.35)
				t.tween_callback(func() -> void:
					visible = false
					finished.emit())
		5:
			pass
	_update_arrow_runner()


func _start_run() -> void:
	_phase = 1
	_state_t = 0.0
	visible = true
	_area.monitorable = false
	Sfx.play_3d(&"jump", global_position, -2.0, 0.08, 1.45)
	_say_text("Chít chít!")
	get_tree().call_group("hud", "flash_message", grab_text, 2.5)
	started.emit()
	_idx = 0
	_begin_segment(global_position, route[1])
	_idx = 1
	# bụi nấp rung lên khi sóc vọt ra
	if is_instance_valid(_hide_bush):
		var t := _hide_bush.create_tween()
		t.tween_property(_hide_bush, "scale", Vector3(2.1, 1.5, 2.1), 0.08)
		t.tween_property(_hide_bush, "scale", Vector3.ONE * 1.8, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Nụ hoa đang nằm trong khung hình camera (người chơi thấy được) – sóc chỉ giật khi đó
func _bud_on_screen() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return true
	var at := bud_point + Vector3.UP * 1.75
	if cam.is_position_behind(at) or not cam.is_position_in_frustum(at):
		return false
	var sp := cam.unproject_position(at)
	var vs := get_viewport().get_visible_rect().size
	return sp.x > vs.x * 0.1 and sp.x < vs.x * 0.9 and sp.y > vs.y * 0.18 and sp.y < vs.y * 0.85


## Đâm sầm vào gốc cây tổ ong: sóc khựng lại, tổ rơi, ong ồ ra
func _bump_hive() -> void:
	_say_text("Á!")
	var tw := create_tween()
	tw.tween_property(_vis, "position:y", 0.4, 0.08)
	tw.tween_property(_vis, "position:y", 0.0, 0.16)
	var h := get_node_or_null(hive)
	if h and h.has_method("disturb"):
		h.call("disturb")


## Bụi che chỗ sóc nấp (route[0])
func _build_hide_bush() -> void:
	if route.is_empty() or not ResourceLoader.exists(hide_scene):
		return
	# anh em với sóc (sóc ẩn lúc nấp thì bụi vẫn hiện)
	var bush: Node3D = (load(hide_scene) as PackedScene).instantiate()
	bush.name = "SquirrelHideBush"
	bush.position = route[0] + Vector3(0, 0, -0.4)
	bush.scale = Vector3.ONE * 1.8
	_hide_bush = bush
	get_parent().add_child.call_deferred(bush)


func _take_bud() -> void:
	if is_instance_valid(_bud):
		var t := _bud.create_tween()
		t.tween_property(_bud, "scale", Vector3.ONE * 0.01, 0.15)
		t.tween_callback(func() -> void:
			_bud.visible = false
			_bud_root.visible = false)
	for n in ["Beam", "Ring", "Sparkle"]:
		var c := _bud_root.get_node_or_null(n) as Node3D if _bud_root else null
		if c:
			c.visible = false
	# nụ ngậm trong miệng to + sáng hơn để người chơi thấy sóc đang mang vật phẩm
	_amber_gem.scale = Vector3.ONE * 1.7
	if _amber_gem is MeshInstance3D:
		var mi := _amber_gem as MeshInstance3D
		var gm := mi.get_surface_override_material(0) as StandardMaterial3D
		if gm:
			gm = gm.duplicate() as StandardMaterial3D
			gm.emission_energy_multiplier = 2.0
			mi.set_surface_override_material(0, gm)
	_amber_gem.visible = true
	Sfx.play_3d(&"pickup_material", global_position, -1.5, 0.06, 1.25)
	_say_text("Của tớ!")


func _begin_gnaw() -> void:
	if _gnaw_started:
		return
	_gnaw_started = true
	_phase = 3
	_state_t = 0.0
	_say_text("Rắc rắc…")


func _gnaw(_delta: float) -> void:
	_body.position.y = absf(sin(_state_t * 22.0)) * 0.06
	_body.rotation.x = 0.25 + sin(_state_t * 22.0) * 0.08
	_tail.rotation.z = sin(_state_t * 10.0) * 0.3


## Bụi hoa + nụ hoa (màu `carry_color`) dựng kiểu VẬT PHẨM cho người chơi nhận ra từ xa: nụ to lơ lửng xoay trên bụi,
## quầng sáng nhấp nháy, cột sáng dọc, đốm lấp lánh bay lên, vòng sáng dưới đất. Sóc ngắt mất thì tắt hết.
func _build_bud() -> void:
	if bud_point == Vector3.ZERO:
		return
	# anh em với sóc (sóc ẩn lúc nấp thì nụ hoa vẫn hiện); cha của sóc là Node3D gốc tọa độ thế giới
	_bud_root = Node3D.new()
	_bud_root.name = "BudBush"
	_bud_root.position = bud_point
	get_parent().add_child.call_deferred(_bud_root)
	if ResourceLoader.exists(bud_scene):
		var bush: Node3D = (load(bud_scene) as PackedScene).instantiate()
		bush.scale = Vector3.ONE * 1.6
		_bud_root.add_child(bush)
	var glow := carry_color.lerp(Color.WHITE, 0.35)
	# nụ hoa: búp + 3 đài lá xanh
	_bud = MeshInstance3D.new()
	_bud.name = "Bud"
	_bud.position = Vector3(0, 1.75, 0)
	_bud_root.add_child(_bud)
	var m := Vis.mat(carry_color, true).duplicate() as StandardMaterial3D
	m.emission_energy_multiplier = 2.2
	var core := Vis.node(_bud, "Core", Vis.sphere(0.3, 0.75), m, Vector3(0, 0.08, 0))
	core.scale = Vector3(0.85, 1.0, 0.85)
	var g := Vis.mat(Color(0.35, 0.75, 0.3), true).duplicate() as StandardMaterial3D
	g.emission_energy_multiplier = 0.6
	for k in 3:
		var a := TAU * k / 3.0
		Vis.node(_bud, "Sepal%d" % k, Vis.sphere(0.16, 0.42), g, Vector3(cos(a) * 0.14, -0.1, sin(a) * 0.14),
			Vector3(cos(a) * 0.7, 0, sin(a) * 0.7))
	for c in _bud.get_children():
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# quầng sáng quanh nụ
	var halo_m := StandardMaterial3D.new()
	halo_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_m.albedo_color = Color(glow.r, glow.g, glow.b, 0.2)
	halo_m.cull_mode = BaseMaterial3D.CULL_FRONT
	var halo := Vis.node(_bud, "Halo", Vis.sphere(0.7, 1.4), halo_m, Vector3(0, 0.05, 0))
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# cột sáng dọc (mờ dần lên trên) – thấy từ xa qua tán cây thấp
	var beam_m := StandardMaterial3D.new()
	beam_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_m.albedo_color = Color(glow.r, glow.g, glow.b, 0.32)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 1)
	gt.fill_to = Vector2(0, 0)
	beam_m.albedo_texture = gt
	var beam := Vis.node(_bud_root, "Beam", Vis.cyl(0.22, 0.32, 7.0, 10), beam_m, Vector3(0, 1.75 + 3.5, 0))
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# vòng sáng dưới chân bụi
	var ring_m := halo_m.duplicate() as StandardMaterial3D
	ring_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring_m.albedo_color = Color(glow.r, glow.g, glow.b, 0.5)
	var tm := TorusMesh.new()
	tm.inner_radius = 1.05
	tm.outer_radius = 1.25
	tm.rings = 24
	tm.ring_segments = 4
	var ring := Vis.node(_bud_root, "Ring", tm, ring_m, Vector3(0, 0.08, 0))
	ring.scale = Vector3(1, 0.15, 1)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# đốm lấp lánh bay lên
	var sp := CPUParticles3D.new()
	sp.name = "Sparkle"
	sp.amount = 10
	sp.lifetime = 1.6
	sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sp.emission_sphere_radius = 0.5
	sp.direction = Vector3.UP
	sp.spread = 15.0
	sp.gravity = Vector3.ZERO
	sp.initial_velocity_min = 0.5
	sp.initial_velocity_max = 0.9
	sp.scale_amount_min = 0.5
	sp.scale_amount_max = 1.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.09, 0.09)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.vertex_color_use_as_albedo = true
	qm.material = pm
	sp.mesh = qm
	var cr := Gradient.new()
	cr.set_color(0, Color(1, 1, 1, 1))
	cr.set_color(1, Color(glow.r, glow.g, glow.b, 0))
	sp.color_ramp = cr
	sp.position = Vector3(0, 1.75, 0)
	_bud_root.add_child(sp)
	if SaveManager.is_cleared(self):
		_bud_root.visible = false


func _process_bud(delta: float) -> void:
	if _bud_root == null or not _bud_root.visible or not is_instance_valid(_bud) or not _bud.visible:
		return
	_bud.rotation.y += delta * 1.6
	_bud.position.y = 1.75 + sin(_state_t * 2.4) * 0.12
	var k := 1.0 + sin(_state_t * 4.0) * 0.12
	_bud.get_node("Halo").scale = Vector3.ONE * k
	var ring := _bud_root.get_node_or_null("Ring") as Node3D
	if ring:
		ring.scale = Vector3(k, 0.15, k)


func _update_arrow_runner() -> void:
	if not visible or _phase < 1 or _phase >= 5:
		_arrow.visible = false
		return
	var saved := state
	state = State.RUN
	_update_arrow()
	state = saved
