class_name FallDeathFx
extends RefCounted

## Hiệu ứng khi Foxy GỤC NGÃ và khi RƠI vào vùng chết (12/2026 – góp ý playtest: trước đây chết chỉ tối màn, rơi
## chỉ chớp đen nên người chơi không hiểu chuyện gì xảy ra). Level gọi:
##   - `death_begin(level, body)` (~3,2 s thật, 12/2026 – chậm hơn cho người chơi cảm nhận rõ mình đã gục):
##     khựng hình 0,15 s + chớp trắng nhẹ + tiếng "thụp" trầm → game chậm 0,4× trong 2 s, màn mất màu + viền đỏ,
##     camera tiến gần và xoay nhẹ quanh Foxy, nhạc nền nhỏ dần → Level giữ thêm ~1 s rồi mới tối màn.
##     `death_end(level)` gỡ lớp phủ / trả tốc độ game trước khi đổi scene.
##   - `fall_begin(level, body, kind)`: "water" → nước bắn tung, Foxy chìm xuống; "lava" → như nước nhưng tóe lửa cam
##     (map Núi); "void" → camera đứng lại nhìn Foxy
##     rơi khuất. Trả về câu chữ hiện lúc màn mờ (Level đưa vào ScreenFade).
##   - `respawn_flash(body)`: vòng sáng + Foxy bật nhẹ ở chỗ quay lại.
## Không đổi máu (rơi vực / nước giữ nguyên máu như cũ).

const OVERLAY_NAME := "FallDeathOverlay"
const DEATH_SLOW_SCALE := 0.4
const DEATH_SLOW_REAL_SEC := 2.0
const DEATH_FREEZE_SCALE := 0.02
const DEATH_FREEZE_REAL_SEC := 0.15
## Tổng thời gian thật từ lúc trúng đòn chí mạng tới lúc bắt đầu tối màn (Level._death_to_menu chờ đúng chừng này)
const DEATH_TOTAL_REAL_SEC := 3.2

const DEATH_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 grey = mix(vec3(g), vec3(g) * vec3(1.08, 0.92, 0.9), 0.5);
	vec3 col = mix(c, grey, amount * 0.9);
	vec2 d = SCREEN_UV - vec2(0.5);
	float v = smoothstep(0.32, 0.78, length(d * vec2(1.25, 1.0)));
	col = mix(col, vec3(0.22, 0.02, 0.03), v * amount * 0.85);
	col *= 1.0 - 0.25 * amount;
	COLOR = vec4(col, 1.0);
}
"""


static var _death_seq := 0


# ------------------------------------------------------------------ chết

static func death_begin(level: Node, body: Node3D) -> void:
	if level == null or not level.is_inside_tree():
		return
	_death_seq += 1
	var seq := _death_seq
	var tree := level.get_tree()
	var layer := _overlay(level)
	var rect := layer.get_node("Rect") as ColorRect
	var mat := rect.material as ShaderMaterial
	# 1) khựng hình + chớp trắng nhẹ + tiếng "thụp" trầm
	var flash := ColorRect.new()
	flash.name = "Flash"
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1, 1, 1, 0.5)
	layer.add_child(flash)
	var ftw := layer.create_tween()
	ftw.set_ignore_time_scale(true)
	ftw.tween_property(flash, "color:a", 0.0, 0.45).set_delay(0.08)
	ftw.tween_callback(flash.queue_free)
	var sfx := tree.root.get_node_or_null("AudioManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", &"hammer_slam", -3.0, 0.0, 0.55)
	if body != null and body.has_method("trigger_screen_shake"):
		body.call("trigger_screen_shake", 0.22, 0.4)
	# giữ time_scale theo từng khung (hitstop của đòn đánh tự trả về 1.0 sẽ bị ghi đè lại)
	await _hold_time_scale(tree, DEATH_FREEZE_SCALE, DEATH_FREEZE_REAL_SEC, seq)
	if _death_seq != seq or not is_instance_valid(level) or not level.is_inside_tree():
		return
	# 2) chậm 0,4× – mất màu + viền đỏ, camera tiến gần + xoay nhẹ, nhạc nền nhỏ dần
	Engine.time_scale = DEATH_SLOW_SCALE
	var tw := layer.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_method(func(a: float) -> void: mat.set_shader_parameter("amount", a), 0.0, 1.0, 1.4)
	if is_instance_valid(body) and body.is_inside_tree():
		if body.has_method("set_camera_zoom"):
			# tween của Foxy chạy theo thời gian game (0,4×) → 0,9 s game ≈ 2,2 s thật
			body.call("set_camera_zoom", 0.66, 0.9)
		var cp := body.get_node_or_null("CameraPivot") as Node3D
		if cp != null:
			var otw := body.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			otw.set_ignore_time_scale(true)
			otw.tween_property(cp, "rotation:y", cp.rotation.y + deg_to_rad(14.0), 3.0)
	var am := tree.root.get_node_or_null("AudioManager")
	if am != null and am.has_method("stop_bgm"):
		am.call("stop_bgm", 2.6)
	await _hold_time_scale(tree, DEATH_SLOW_SCALE, DEATH_SLOW_REAL_SEC, seq)
	if _death_seq != seq:
		return
	Engine.time_scale = 1.0


static func _hold_time_scale(tree: SceneTree, scale: float, real_sec: float, seq: int) -> void:
	var end := Time.get_ticks_msec() + int(real_sec * 1000.0)
	while _death_seq == seq and Time.get_ticks_msec() < end:
		Engine.time_scale = scale
		await tree.process_frame


static func death_end(level: Node) -> void:
	_death_seq += 1
	if Engine.time_scale == DEATH_SLOW_SCALE or Engine.time_scale == DEATH_FREEZE_SCALE:
		Engine.time_scale = 1.0
	_remove_overlay(level)


# ------------------------------------------------------------------ rơi

## kind: "water" | "lava" | "void". Trả về dòng chữ để hiện khi màn mờ.
static func fall_begin(level: Node, body: Node3D, kind: String) -> String:
	if body == null or not body.is_inside_tree():
		return ""
	# camera đứng lại tại chỗ rơi (không chúi theo Foxy xuống đáy vực / nước)
	if body.has_method("lock_camera_to"):
		var cp := body.get_node_or_null("CameraPivot") as Node3D
		body.call("lock_camera_to", cp.global_position if cp != null else body.global_position)
	if kind == "water" or kind == "lava":
		var surface := body.global_position
		_splash(level, surface, kind == "lava")
		var vis := body.get_node_or_null("VisualRoot") as Node3D
		if vis != null:
			var tw := body.create_tween()
			tw.tween_property(vis, "position:y", vis.position.y - 1.4, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if kind == "lava":
			return "Rơi vào dung nham – quay lại chỗ an toàn"
		return "Rơi xuống nước – quay lại chỗ an toàn"
	if kind == "storm":  # vực bão cát (StormGorge) đã tự diễn cảnh bị cuốn
		return "Bị bão cát cuốn đi – quay lại chỗ an toàn"
	if kind == "sand":   # hố cát lún (SandPit) đã tự diễn cảnh chìm
		return "Bị cát lún nuốt – quay lại chỗ an toàn"
	if kind == "dark":
		return "Đom đóm tắt hết – quay về chỗ có ánh sáng"
	if kind == "nolight":
		return "Quá tối – cần đom đóm mới đi được trong sương"
	return "Rơi xuống vực – quay lại chỗ an toàn"


## Gỡ khóa camera, trả hình Foxy về chỗ cũ (gọi khi màn đang tối, ngay trước khi dịch chuyển)
static func fall_reset(body: Node3D) -> void:
	if body == null:
		return
	var vis := body.get_node_or_null("VisualRoot") as Node3D
	if vis != null:
		vis.position.y = 0.0
		vis.scale = Vector3.ONE
	if body.has_method("unlock_camera"):
		body.call("unlock_camera")


## Vòng sáng + Foxy bật nhẹ ở chỗ quay lại
static func respawn_flash(body: Node3D) -> void:
	if body == null or not body.is_inside_tree():
		return
	var host := body.get_parent()
	var root := Node3D.new()
	root.name = "RespawnFlash"
	host.add_child(root)
	root.global_position = body.global_position + Vector3(0, 0.05, 0)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.75
	tm.outer_radius = 0.95
	tm.rings = 24
	ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.85, 0.45, 0.9)
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.scale = Vector3(0.3, 1.0, 0.3)
	root.add_child(ring)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.85, 0.5)
	light.light_energy = 3.0
	light.omni_range = 4.0
	light.position.y = 1.0
	root.add_child(light)
	var sparks := CPUParticles3D.new()
	sparks.one_shot = true
	sparks.amount = 24
	sparks.lifetime = 0.8
	sparks.explosiveness = 0.9
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	sparks.emission_ring_axis = Vector3.UP
	sparks.emission_ring_radius = 0.8
	sparks.emission_ring_inner_radius = 0.6
	sparks.emission_ring_height = 0.1
	sparks.direction = Vector3.UP
	sparks.spread = 15.0
	sparks.initial_velocity_min = 2.0
	sparks.initial_velocity_max = 3.5
	sparks.gravity = Vector3(0, -2.0, 0)
	sparks.scale_amount_min = 0.06
	sparks.scale_amount_max = 0.12
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(1.0, 0.92, 0.6)
	sm.material = smat
	sparks.mesh = sm
	sparks.emitting = true
	root.add_child(sparks)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(2.2, 1.0, 2.2), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.6)
	tw.tween_property(light, "light_energy", 0.0, 0.8)
	tw.chain().tween_interval(0.4)
	tw.chain().tween_callback(root.queue_free)
	var vis := body.get_node_or_null("VisualRoot") as Node3D
	if vis != null:
		vis.scale = Vector3(0.6, 1.3, 0.6)
		var tv := body.create_tween()
		tv.tween_property(vis, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play(&"checkpoint", -6.0, 0.03, 1.2)


# ------------------------------------------------------------------ nội bộ

static func _overlay(level: Node) -> CanvasLayer:
	var root := level.get_tree().root
	var layer := root.get_node_or_null(OVERLAY_NAME) as CanvasLayer
	if layer != null:
		return layer
	layer = CanvasLayer.new()
	layer.name = OVERLAY_NAME
	layer.layer = 80   # dưới ScreenFade (90), trên HUD
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var rect := ColorRect.new()
	rect.name = "Rect"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = DEATH_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("amount", 0.0)
	rect.material = mat
	layer.add_child(rect)
	root.add_child(layer)
	return layer


static func _remove_overlay(level: Node) -> void:
	if level == null or not level.is_inside_tree():
		return
	var layer := level.get_tree().root.get_node_or_null(OVERLAY_NAME)
	if layer != null:
		layer.queue_free()


static func _splash(level: Node, at: Vector3, lava: bool = false) -> void:
	var host: Node = level
	var root := Node3D.new()
	root.name = "WaterSplash"
	host.add_child(root)
	root.global_position = at
	var drop_mat := StandardMaterial3D.new()
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.albedo_color = Color(1.0, 0.55, 0.15, 0.95) if lava else Color(0.85, 0.95, 1.0, 0.9)
	var dm := SphereMesh.new()
	dm.radius = 0.5
	dm.height = 1.0
	dm.radial_segments = 6
	dm.rings = 3
	dm.material = drop_mat
	var drops := CPUParticles3D.new()
	drops.one_shot = true
	drops.amount = 40
	drops.lifetime = 0.9
	drops.explosiveness = 0.95
	drops.mesh = dm
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	drops.emission_sphere_radius = 0.4
	drops.direction = Vector3.UP
	drops.spread = 35.0
	drops.initial_velocity_min = 4.0
	drops.initial_velocity_max = 7.5
	drops.gravity = Vector3(0, -14.0, 0)
	drops.scale_amount_min = 0.08
	drops.scale_amount_max = 0.2
	drops.emitting = true
	root.add_child(drops)
	# vòng sóng lan trên mặt nước
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.8
	tm.outer_radius = 1.0
	tm.rings = 24
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(1.0, 0.6, 0.2, 0.85) if lava else Color(0.9, 0.97, 1.0, 0.8)
	ring.material_override = rm
	ring.scale = Vector3(0.4, 0.3, 0.4)
	root.add_child(ring)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(3.2, 0.3, 3.2), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(rm, "albedo_color:a", 0.0, 0.9)
	tw.chain().tween_interval(0.4)
	tw.chain().tween_callback(root.queue_free)
