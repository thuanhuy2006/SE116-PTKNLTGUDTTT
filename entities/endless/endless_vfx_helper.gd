extends RefCounted

## Hiệu ứng hình + âm thanh của Chế độ Vô Tận (TICKET-06). Chỉ gọi từ code Endless → Cốt truyện không đổi.
## - VFX 3D nhẹ, tự hủy: mesh unshaded cộng sáng (StandardMaterial3D – chạy tốt trên GL Compatibility, không shader
##   riêng, không hạt GPU). Mỗi hiệu ứng vào group "endless_vfx" + meta "fx" = loại (test đếm được).
## - SFX phát qua scripts/sfx.gd → AudioManager (preload, không tham chiếu tĩnh autoload).
## - `counts` / `sfx_log`: thống kê tĩnh cho autotest.

const SFX := preload("res://scripts/sfx.gd")
const GROUP := &"endless_vfx"
const GOLD := Color(1.0, 0.82, 0.3)
const STAR_COLORS: Array[Color] = [Color(1, 1, 1), Color(1.0, 0.85, 0.35), Color(1.0, 0.62, 0.15)]

## Sự kiện → SFX có sẵn trong assets/audio/SFX.
const SFX_EVENTS := {
	&"buy": &"anvil_ring",
	&"star_up": &"anvil_ring",
	&"augment": &"checkpoint",
	&"revive": &"pickup_heal",
	&"boss_win": &"chest_open",
	&"phoenix": &"ult_big_explosion",
	&"shield": &"armor_break",
}

## Sự kiện dùng chung một tiếng: [cao độ, dB] riêng.
const SFX_TUNE := {&"buy": [1.25, -4.0], &"star_up": [0.85, -1.0]}

static var counts: Dictionary = {}
static var sfx_log: Array[StringName] = []


static func reset_stats() -> void:
	counts.clear()
	sfx_log.clear()


static func _count(kind: StringName) -> void:
	counts[kind] = int(counts.get(kind, 0)) + 1


## Phát SFX của sự kiện Endless (`buy`, `star_up`, `augment`, `revive`, `boss_win`, `phoenix`, `shield`).
static func sfx(event: StringName, pitch: float = 1.0) -> void:
	var id: StringName = SFX_EVENTS.get(event, event)
	sfx_log.append(event)
	var tune: Array = SFX_TUNE.get(event, [1.0, 0.0])
	SFX.play(id, float(tune[1]), 0.04, pitch * float(tune[0]))


# --- Vật liệu / mesh dùng chung ------------------------------------------------------------

static func _mat(color: Color, alpha: float = 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	return m


static func _spawn(parent: Node, kind: StringName, mesh: Mesh, color: Color, pos: Vector3, alpha: float = 0.85) -> MeshInstance3D:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color, alpha)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	mi.add_to_group(GROUP)
	mi.set_meta("fx", kind)
	mi.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(mi)
	mi.global_position = pos
	_count(kind)
	return mi


static func _ring_mesh(radius: float, thickness: float = 0.12) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = maxf(radius - thickness, 0.01)
	t.outer_radius = radius
	t.rings = 32
	t.ring_segments = 6
	return t


## Tween phóng to + mờ dần rồi tự hủy.
static func _pop(mi: MeshInstance3D, from_scale: Vector3, to_scale: Vector3, time: float) -> void:
	if mi == null:
		return
	mi.scale = from_scale
	var mat := mi.material_override as StandardMaterial3D
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", to_scale, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mat, "albedo_color:a", 0.0, time).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)


# --- Hiệu ứng ---------------------------------------------------------------------------------

## Vòng xung chấn 3D khi Hồi sinh bằng Vàng (vàng kim, lan 6 m) + cột sáng.
static func revive_shockwave(parent: Node, pos: Vector3, radius: float = 6.0) -> void:
	var ring := _spawn(parent, &"revive", _ring_mesh(1.0, 0.1), GOLD, pos + Vector3.UP * 0.15)
	_pop(ring, Vector3.ONE * 0.3, Vector3(radius, 1.0, radius), 0.6)
	var col := CylinderMesh.new()
	col.top_radius = 0.6
	col.bottom_radius = 0.9
	col.height = 5.0
	var pillar := _spawn(parent, &"revive_pillar", col, Color(1.0, 0.95, 0.7), pos + Vector3.UP * 2.5, 0.5)
	_pop(pillar, Vector3(1, 0.2, 1), Vector3(1.6, 1.0, 1.6), 0.8)
	sfx(&"revive")


## Tim Phượng Hoàng: quả cầu lửa cam bung ra + vòng lửa.
static func phoenix_burst(parent: Node, pos: Vector3) -> void:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	var ball := _spawn(parent, &"phoenix", s, Color(1.0, 0.5, 0.12), pos + Vector3.UP * 1.0, 0.7)
	_pop(ball, Vector3.ONE * 0.4, Vector3.ONE * 2.6, 0.55)
	var ring := _spawn(parent, &"phoenix_ring", _ring_mesh(1.0, 0.15), Color(1.0, 0.35, 0.05), pos + Vector3.UP * 0.2)
	_pop(ring, Vector3.ONE * 0.5, Vector3(4.0, 1.0, 4.0), 0.7)
	sfx(&"phoenix")


## Proc Trang bị: "lightning" (tia sét trắng vàng), "fire" (bùng lửa), "frost" (tinh thể băng).
static func proc_fx(parent: Node, pos: Vector3, kind: StringName) -> void:
	match kind:
		&"lightning":
			var c := CylinderMesh.new()
			c.top_radius = 0.06
			c.bottom_radius = 0.12
			c.height = 3.2
			var bolt := _spawn(parent, &"proc_lightning", c, Color(1.0, 0.95, 0.55), pos + Vector3.UP * 1.6, 0.95)
			if bolt != null:
				bolt.rotation = Vector3(randf_range(-0.25, 0.25), 0.0, randf_range(-0.25, 0.25))
			_pop(bolt, Vector3.ONE, Vector3(2.5, 1.0, 2.5), 0.18)
		&"fire":
			var s := SphereMesh.new()
			s.radius = 0.45
			s.height = 0.9
			_pop(_spawn(parent, &"proc_fire", s, Color(1.0, 0.45, 0.1), pos + Vector3.UP * 0.8, 0.7),
				Vector3.ONE * 0.5, Vector3(1.3, 1.8, 1.3), 0.35)
		&"frost":
			var p := PrismMesh.new()
			p.size = Vector3(0.5, 0.9, 0.5)
			_pop(_spawn(parent, &"proc_frost", p, Color(0.55, 0.9, 1.0), pos + Vector3.UP * 0.7, 0.8),
				Vector3.ONE * 0.6, Vector3.ONE * 1.4, 0.4)
		&"root":
			var ring := _spawn(parent, &"proc_root", _ring_mesh(1.0, 0.14), Color(0.32, 0.88, 0.42), pos + Vector3.UP * 0.15, 0.85)
			_pop(ring, Vector3.ONE * 0.5, Vector3(3.5, 1.0, 3.5), 0.45)
		&"aftershock":
			var shock := _spawn(parent, &"proc_aftershock", _ring_mesh(1.0, 0.18), Color(1.0, 0.55, 0.18), pos + Vector3.UP * 0.15, 0.9)
			_pop(shock, Vector3.ONE * 0.4, Vector3(4.2, 1.0, 4.2), 0.4)


## Kiếm Mốc 4: nhát chém nổ chéo – 2 vệt sáng bắt chéo trước mặt Foxy.
static func cross_slash(parent: Node, pos: Vector3, forward: Vector3) -> void:
	var yaw := atan2(forward.x, forward.z)
	for sign_v in [-1.0, 1.0]:
		var b := BoxMesh.new()
		b.size = Vector3(0.18, 0.05, 3.4)
		var mi := _spawn(parent, &"cross_slash", b, Color(0.75, 0.95, 1.0), pos + Vector3.UP * 0.9, 0.9)
		if mi != null:
			mi.rotation = Vector3(0.0, yaw + sign_v * 0.785, 0.0)
		_pop(mi, Vector3(1.0, 1.0, 0.3), Vector3(2.4, 1.0, 1.0), 0.3)


## Búa Mốc 5: vùng dung nham đỏ cam nhấp nháy, tồn tại `duration` giây.
static func lava_zone(parent: Node, pos: Vector3, radius: float, duration: float) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = 0.06
	var mi := _spawn(parent, &"lava", c, Color(1.0, 0.32, 0.05), pos + Vector3.UP * 0.06, 0.55)
	if mi == null:
		return null
	var mat := mi.material_override as StandardMaterial3D
	var tw := mi.create_tween()
	tw.set_loops(maxi(int(duration / 0.6), 1))
	tw.tween_property(mat, "albedo_color:a", 0.3, 0.3)
	tw.tween_property(mat, "albedo_color:a", 0.6, 0.3)
	mi.get_tree().create_timer(duration, true, false, true).timeout.connect(func() -> void:
		if is_instance_valid(mi):
			mi.queue_free())
	return mi


## Vòng Giáp Ảo quanh Foxy: xuất hiện khi modifier có virtual_shield > 0, tự ẩn khi giáp hết.
static func attach_shield_ring(mod: Node, foxy: Node3D) -> Node3D:
	var ring := ShieldRing.new()
	ring.name = "ShieldRing"
	ring.mod = mod
	ring.foxy = foxy
	mod.add_child(ring)
	return ring


class ShieldRing extends MeshInstance3D:
	var mod: Node
	var foxy: Node3D
	var _was_on: bool = false
	var _t: float = 0.0

	func _ready() -> void:
		top_level = true
		mesh = SphereMesh.new()
		(mesh as SphereMesh).radius = 1.05
		(mesh as SphereMesh).height = 2.1
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(1.0, 0.82, 0.3, 0.22)
		material_override = m
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_to_group(&"endless_vfx")
		set_meta("fx", &"shield")
		visible = false

	func _process(delta: float) -> void:
		if mod == null or not is_instance_valid(mod) or foxy == null or not is_instance_valid(foxy):
			return
		var on := float(mod.get("virtual_shield")) > 0.0
		if on and not _was_on:
			var helper = load("res://entities/endless/endless_vfx_helper.gd")
			helper._count(&"shield")
			helper.sfx(&"shield", 1.3)
		_was_on = on
		visible = on
		if on:
			_t += delta
			global_position = foxy.global_position + Vector3.UP * 0.9
			var s := 1.0 + 0.05 * sin(_t * 6.0)
			scale = Vector3(s, 1.15 * s, s)


# --- UI ------------------------------------------------------------------------------------------

## Nâng sao 2★ / 3★: nhấn sáng vàng nút / nhãn (modulate > 1 rồi trả về), phát SFX theo sao.
static func star_flash(ctrl: CanvasItem, star: int) -> void:
	_count(StringName("star_up_%d" % clampi(star, 2, 3)))
	if ctrl != null and is_instance_valid(ctrl):
		var hot := Color(2.4, 2.0, 0.8) if star >= 3 else Color(2.0, 1.75, 0.7)
		ctrl.modulate = hot
		var tw := ctrl.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(ctrl, "modulate", Color.WHITE, 0.9 if star >= 3 else 0.6)


static func star_color(star: int) -> Color:
	return STAR_COLORS[clampi(star, 1, 3) - 1]
