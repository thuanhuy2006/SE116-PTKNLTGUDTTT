@tool
class_name ForestSporePuff
extends ForestEnemy

## NẤM HỒI (đổi từ Nấm Phình, 12/2026) – Nhỏ · HỖ TRỢ (Role.SUPPORT). Không lao vào đánh. Luôn tỏa SƯƠNG HỒI MÁU
## (HealFog: lớp sương xanh ngọc MỎNG cùng kiểu sương ở cầu treo map Rừng, bán kính `fog_radius`) quanh mình và tự đi về
## GIỮA BẦY (trọng tâm đồng đội trong 14 m) → sương phủ cả bầy. Quái (ForestEnemy) đứng trong sương hồi `fog_heal`
## máu/s (hạt "+" xanh, số "+N"). Sương chỉ là hiệu ứng nhìn – không làm chậm, không che Foxy / quái.
## QUẠT thổi trúng sương → sương bị thổi tan theo hướng gió, tắt `fan_clear_time` s rồi tụ lại dần (`regrow_time` s).
## Không bị ngắt – muốn dừng hẳn phải HẠ nấm (sương tan theo). Foxy áp sát → rút rễ chạy (chậm).
## Hết đồng đội: kiểu Nấm Phình cũ – lạch bạch tới gần, phình mũ (vòng đỏ) rồi NỔ BÀO TỬ.

@export var burst_radius := 2.6
## Đám bào tử còn lại sau khi nổ (giây) và tốc độ còn lại của Foxy khi đứng trong đó
@export var cloud_time := 2.5
@export_range(0.1, 1.0) var cloud_slow := 0.55

@export_group("Sương hồi máu")
@export var fog_radius := 6.5
@export var fog_heal := 4.0
@export var fan_clear_time := 6.0
@export var regrow_time := 2.0
@export var fog_color := Color(0.35, 0.95, 0.7)

const HEAL_COLOR := Color(0.45, 1.0, 0.55)

var _burst_done := false
var _fog: HealFog


func _init() -> void:
	display_name = "Nấm Hồi"
	role = Role.SUPPORT
	support_flee = 4.5
	support_back = 0.0
	model_path = "res://assets/models/enemies/forest/spore_puff/spore_puff.glb"
	size_class = SizeClass.SMALL
	max_hp = 30.0
	damage = 10
	move_speed = 2.6
	attack_range = 1.9
	windup_time = 0.9
	recover_time = 1.2
	patrol_radius = 2.5
	knockback_strength = 5.0


func body_radius() -> float:
	return 0.36

func body_height() -> float:
	return 0.85


func attack_anim_time() -> float:
	return 0.5


## Tầm nổ thật (thân to hơn thì tầm tính từ tâm cũng dài ra – khớp `try_hit_player`)
func burst_reach() -> float:
	return burst_radius + maxf(total_scale() - 1.0, 0.0) * body_radius()


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.8, 0.75, 0.68), Vector3(0, 0.3, 0), Vector3(0.45, 0.6, 0.45))
	add_part(sphere(0.5), Color(0.45, 0.2, 0.55), Vector3(0, 0.62, -0.05), Vector3(0.85, 0.45, 0.85))


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_fog = HealFog.new()
	_fog.name = "HealFog"
	_fog.owner_puff = self
	_fog.radius = fog_radius
	_fog.heal_per_sec = fog_heal
	_fog.clear_time = fan_clear_time
	_fog.regrow_time = regrow_time
	_fog.color = fog_color
	_fog.top_level = true
	add_child(_fog)
	_fog.global_position = global_position


func set_active(on: bool) -> void:
	super(on)
	if _fog:
		_fog.visible = on


## Đi về giữa bầy (trọng tâm đồng đội) để sương phủ cả bầy; Foxy áp sát thì chạy
func _kit_support(to: Vector3, dist: float) -> Vector3:
	var allies := allies_near(14.0)
	if allies.is_empty():
		return _support_alone_chase(to, dist)
	if dist < support_flee:
		return (-to.normalized() + _side_dir(to) * 0.6).normalized() * move_speed * 0.8
	var c := Vector3.ZERO
	for e in allies:
		c += (e as Node3D).global_position
	c /= float(allies.size())
	var d := c - global_position
	d.y = 0.0
	if d.length() < 0.8:
		return Vector3.ZERO
	return d.normalized() * move_speed * clampf(d.length() / 2.5, 0.3, 1.0) + _separation() * move_speed * 0.4


## Có đồng đội thì không "đánh" (chỉ tỏa sương); một mình mới phình mũ nổ bào tử
func _can_start_attack() -> bool:
	return allies_near(14.0).is_empty()


func _windup_update(delta: float) -> void:
	super(delta)
	# Vòng báo đúng tầm nổ
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	var r := burst_reach() * (0.35 + 0.65 * k)
	_ring.scale = Vector3(r, 0.05, r)


func _attack_start() -> void:
	super()
	_burst_done = false


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if not _burst_done and _state_time >= 0.12:
		_burst_done = true
		_burst(Color(0.36, 1.0, 0.88), 16)
		shake_camera(0.12)
		Sfx.play_3d(&"enemy_spit", global_position, -1.0, 0.08)
		if try_hit_player(burst_radius) and _player and _player.has_method("apply_player_slow"):
			_player.call("apply_player_slow", cloud_slow, 1.5)
		SporeCloud.spawn(_cloud_parent(), global_position, burst_reach() * 0.85, cloud_time, cloud_slow)
	if _state_time >= 0.5:
		end_attack()
	return Vector3.ZERO


func _cloud_parent() -> Node:
	return get_parent() if get_parent() else get_tree().current_scene


## Chết → sương tan dần rồi biến mất
func _die(hit_dir: Vector3) -> void:
	if _fog and is_instance_valid(_fog):
		_fog.dissolve()
		_fog = null
	super(hit_dir)


## SƯƠNG HỒI MÁU: 2 lớp mặt phẳng shader `heal_fog` (thấp 0,5 m dày hơn, cao 1,5 m mỏng) + vài cụm sương mờ trôi lơ lửng.
## Bám theo nấm (trượt mượt). Quái ForestEnemy trong `radius` hồi `heal_per_sec` máu/s. Quạt (group "ambush" →
## Foxy3D.ambush_probe kind fan) thổi tan: lỗ gió loang từ phía bị thổi, tắt `clear_time` s, tụ lại trong `regrow_time` s.
class HealFog:
	extends Node3D

	const SHADER := preload("res://assets/shaders/heal_fog.gdshader")
	## Camera xa hơn mức này (m) thì sương không cập nhật
	const FAR := 60.0

	var owner_puff: Node3D
	var radius := 6.5
	var heal_per_sec := 4.0
	var clear_time := 6.0
	var regrow_time := 2.0
	var color := Color(0.35, 0.95, 0.7)
	var _mats: Array[ShaderMaterial] = []
	var _puffs: Array[Node3D] = []
	var _puff_mat: StandardMaterial3D
	var _fade := 0.0
	var _cleared_t := 0.0
	var _hole := Vector3.ZERO
	var _hole_from := Vector2.ZERO
	var _tick := 0.0
	var _dying := false
	var _follow := false

	func _ready() -> void:
		add_to_group("ambush")
		add_to_group("heal_fog")
		add_to_group("no_hit_flash")   # nấm trúng đòn nháy trắng (combat_feel_vfx) – sương không bị phủ trắng theo
		var noise := FastNoiseLite.new()
		noise.frequency = 0.03
		noise.fractal_octaves = 3
		var tex := NoiseTexture2D.new()
		tex.width = 128
		tex.height = 128
		tex.seamless = true
		tex.noise = noise
		for layer in [[0.5, 0.34, 0.0], [1.5, 0.2, 0.41]]:
			var mi := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2.ONE * (radius * 2.0 + 0.5)
			mi.mesh = pm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var m := ShaderMaterial.new()
			m.shader = SHADER
			m.set_shader_parameter("noise_tex", tex)
			m.set_shader_parameter("fog_color", color)
			m.set_shader_parameter("density", layer[1])
			m.set_shader_parameter("radius", radius)
			m.set_shader_parameter("noise_offset", layer[2])
			m.set_shader_parameter("fade", 0.0)
			m.render_priority = 6 + _mats.size()   # thứ tự vẽ cố định (thấp → cao) – không đảo khi camera rung
			mi.material_override = m
			mi.position.y = layer[0]
			add_child(mi)
			_mats.append(m)
		# cụm sương mờ trôi lơ lửng (cho có chiều cao)
		_puff_mat = StandardMaterial3D.new()
		_puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_puff_mat.albedo_texture = ForestEnemy.SUPPORT_FX.texture(&"dot")
		_puff_mat.albedo_color = Color(color.r, color.g, color.b, 0.0)
		_puff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_puff_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_puff_mat.render_priority = 9
		var q := QuadMesh.new()
		q.size = Vector2(2.4, 1.6)
		for i in 9:
			var p := MeshInstance3D.new()
			p.mesh = q
			p.material_override = _puff_mat
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var a := TAU * float(i) / 9.0
			var rr := radius * (0.25 + 0.55 * fposmod(float(i) * 0.37, 1.0))
			p.position = Vector3(cos(a) * rr, 0.9 + 0.3 * float(i % 3), sin(a) * rr)
			p.set_meta(&"base", p.position)
			p.set_meta(&"ph", float(i) * 0.7)
			add_child(p)
			_puffs.append(p)

	func is_ambush_hidden() -> bool:
		return not _dying and _cleared_t <= 0.0 and _fade > 0.3

	func ambush_marker_pos() -> Vector3:
		return global_position

	func ambush_marker_radius() -> float:
		return radius

	## Quạt thổi trúng → lỗ gió loang từ chỗ bị thổi, sương tắt `clear_time` s
	func ambush_hit(kind: StringName, from: Vector3) -> bool:
		if kind != &"fan" or not is_ambush_hidden():
			return false
		_cleared_t = clear_time
		_hole_from = Vector2(from.x, from.z)
		_hole = Vector3(from.x, from.z, 0.5)
		if is_instance_valid(owner_puff) and owner_puff.has_method("float_text"):
			owner_puff.call("float_text", "THỔI TAN SƯƠNG!", Color(0.7, 1.0, 0.95), global_position + Vector3.UP * 2.2)
		Sfx.play_3d(&"fan_wind_wave", global_position, -4.0, 0.05, 1.2)
		return true

	func healing() -> bool:
		return not _dying and _cleared_t <= 0.0 and _fade > 0.5

	func dissolve() -> void:
		_dying = true

	func _physics_process(delta: float) -> void:
		if is_instance_valid(owner_puff) and not _dying:
			# Bám theo nấm nhưng bỏ qua rung nhỏ (nấm trúng đòn bị khựng / rung / đẩy nhẹ → sương không giật theo):
			# chỉ trôi tới khi nấm lệch quá 0,6 m, trôi chậm và mượt
			var target := owner_puff.global_position
			var off := Vector2(target.x - global_position.x, target.z - global_position.z).length()
			if off > 0.6:
				_follow = true
			elif off < 0.15:
				_follow = false
			if _follow:
				global_position = global_position.lerp(target, minf(delta * 1.6, 1.0))
		# độ dày: tụ lên / tan đi
		if _dying:
			_fade = maxf(_fade - delta / 0.8, 0.0)
			if _fade <= 0.0:
				queue_free()
				return
		elif _cleared_t > 0.0:
			_cleared_t -= delta
			_hole.z = minf(_hole.z + delta * radius * 5.0, radius * 3.0)
			_fade = maxf(_fade - delta / 0.5, 0.0)
			if _cleared_t <= 0.0:
				_hole = Vector3.ZERO
		else:
			_fade = minf(_fade + delta / regrow_time, 1.0)
		var c := global_position
		var cam := get_viewport().get_camera_3d()
		if cam != null and cam.global_position.distance_squared_to(c) > FAR * FAR:
			return   # ngoài khung hình, quái quanh đó cũng đang ngủ – khỏi đẩy tham số / trôi sương
		for m in _mats:
			m.set_shader_parameter("center", c)
			m.set_shader_parameter("fade", _fade)
			m.set_shader_parameter("hole", _hole)
		var t := Time.get_ticks_msec() * 0.001
		for p in _puffs:
			var b: Vector3 = p.get_meta(&"base")
			var ph := float(p.get_meta(&"ph"))
			p.position = b + Vector3(sin(t * 0.4 + ph) * 0.5, sin(t * 0.7 + ph) * 0.2, cos(t * 0.35 + ph) * 0.5)
		_puff_mat.albedo_color.a = 0.16 * _fade
		# hồi máu quái trong sương
		if not healing():
			return
		_tick += delta
		if _tick < 0.2:
			return
		var dt := _tick
		_tick = 0.0
		for e in get_tree().get_nodes_in_group("enemy"):
			var fe := e as ForestEnemy
			if fe == null or fe == owner_puff or not fe.active or fe.is_dead():
				continue   # nấm không tự hồi cho mình
			var d := fe.global_position - c
			if absf(d.y) < 3.0 and Vector2(d.x, d.z).length() <= radius:
				fe.heal(heal_per_sec * dt, self)


## Đám bào tử lơ lửng sau cú nổ: không gây sát thương, Foxy đứng trong thì chậm. Tự tan.
class SporeCloud:
	extends Node3D

	var radius := 2.2
	var life := 2.5
	var slow_mult := 0.55
	var _t := 0.0
	var _mat: StandardMaterial3D

	static func spawn(parent: Node, at: Vector3, r: float, secs: float, slow: float) -> SporeCloud:
		var c := SporeCloud.new()
		c.name = "SporeCloud"
		c.radius = r
		c.life = secs
		c.slow_mult = slow
		parent.add_child(c)
		c.global_position = at + Vector3.UP * 0.05
		return c

	func _ready() -> void:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.albedo_color = Color(0.36, 1.0, 0.88, 0.32)
		var disc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = 0.04
		cm.radial_segments = 20
		disc.mesh = cm
		disc.material_override = _mat
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(disc)
		# vài cụm bào tử trôi lên
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		sm.radial_segments = 6
		sm.rings = 4
		for i in 9:
			var p := MeshInstance3D.new()
			p.mesh = sm
			p.material_override = _mat
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var a := TAU * float(i) / 9.0
			var rr := radius * (0.3 + 0.6 * fposmod(float(i) * 0.37, 1.0))
			p.position = Vector3(cos(a) * rr, 0.2, sin(a) * rr)
			add_child(p)
			var tw := p.create_tween().set_loops()
			tw.tween_property(p, "position:y", 0.9, 0.9 + 0.1 * float(i % 3)).set_trans(Tween.TRANS_SINE)
			tw.tween_property(p, "position:y", 0.2, 0.9 + 0.1 * float(i % 3)).set_trans(Tween.TRANS_SINE)
		scale = Vector3(0.3, 1, 0.3)
		create_tween().tween_property(self, "scale", Vector3.ONE, 0.18)

	func _physics_process(delta: float) -> void:
		_t += delta
		for pl in get_tree().get_nodes_in_group("player"):
			var pn := pl as Node3D
			if pn == null:
				continue
			var d := pn.global_position - global_position
			if absf(d.y) < 1.6 and Vector2(d.x, d.z).length() <= radius and pn.has_method("apply_player_slow"):
				pn.call("apply_player_slow", slow_mult, 0.3)
		_mat.albedo_color.a = 0.32 * clampf((life - _t) / 0.6, 0.0, 1.0)
		if _t >= life:
			queue_free()
