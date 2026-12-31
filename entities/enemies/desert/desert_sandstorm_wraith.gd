@tool
class_name DesertSandstormWraith
extends ForestEnemy

## Linh thể bão cát (GDD 5.1.4) – Tinh anh, chỉ hiện ban đêm (đặt trong `NightSpawner`).
## - TƯỜNG BÃO (12/2026): lúc bão đang cuộn (`storm_on_time`) có vách cát xoáy bao quanh – CHẶN mọi sát thương
##   (`storm_armor` 0, chữ "BÃO CHẶN!"), đứng trong vách (< `storm_radius`) mất máu mỗi `storm_tick` s. Bão tự tan
##   `storm_off_time` s. QUẠT phẩy / lốc trúng lúc bão cuộn → TAN BÃO ngay, hiện thân `fan_off_time` s.
##   Lúc hở khiên: đứng chao đảo tại chỗ – không né lùi, không gọi lốc, không dịch chuyển (12/2026: cho Kiếm / Súng /
##   Búa kịp dồn đòn).
## - Giữ khoảng cách (vai TẦM XA, `ranged_keep` m). Đòn chính – GỌI LỐC CÁT: gồng (vòng đỏ ở chỗ lốc sẽ mọc) rồi
##   gọi `tornado_count` cột lốc (`SandTornado`) quanh Foxy, lốc trôi đuổi theo Foxy `tornado_life` s – chạm vào mất
##   máu + bị hất văng. Quạt phẩy trúng lốc → tan lốc. Tối đa `max_tornadoes` cột cùng lúc.
## - DỊCH CHUYỂN: Foxy áp sát (< `blink_trigger` m) lúc TƯỜNG BÃO CÒN, hồi `blink_cooldown` s → tan thành cát, hiện
##   lại cách Foxy `blink_dist` m ở hướng khác. Bão tan (tự tan / Quạt) thì không dịch chuyển – lúc dồn đòn.
## - Dưới 70% và 35% máu: triệu hồi `summon_count` hồn bão nhỏ (clip Summon).
## Không bị đẩy lùi, không bị ngắt đòn.

@export var storm_radius := 2.6
@export var storm_on_time := 5.0
@export var storm_off_time := 5.0
@export var storm_tick := 1.0
@export_range(0.0, 1.0) var storm_armor := 0.0
@export var tornado_count := 2
@export var max_tornadoes := 3
@export var tornado_life := 6.0
@export var tornado_speed := 2.6
@export var tornado_damage := 6
@export var blink_trigger := 3.2
@export var blink_cooldown := 9.0
@export var blink_dist := 8.0
@export var summon_count := 3
## Quạt thổi tan bão: số giây hiện thân (không giáp) trước khi bão cuộn lại
@export var fan_off_time := 4.0

const WISP_SCRIPT := "res://entities/enemies/desert/desert_storm_wisp.gd"

var storm_active := true
var _storm_time := 0.0
var _tick := 0.0
var _storm: Node3D
var _storm_mats: Array[ShaderMaterial] = []
var _wall: MeshInstance3D
var _wall_mat: ShaderMaterial
var _storm_debris: Node3D
var _cast_rings: Array[MeshInstance3D] = []
var _cast_spots: Array[Vector3] = []
var _cast_done := false
var _blink_cd := 4.0
var _blinking := 0.0
var _block_txt_cd := 0.0
var _summons_done := 0
var _summoning := 0.0


func _init() -> void:
	display_name = "Linh thể bão cát"
	model_path = "res://assets/models/enemies/desert/sandstorm_wraith/sandstorm_wraith.glb"
	model_scale = 1.35
	size_class = SizeClass.ELITE
	max_hp = 250.0
	damage = 15
	move_speed = 3.6
	turn_speed = 6.0
	role = Role.RANGED
	ranged_keep = 7.0
	attack_range = 11.0
	windup_time = 1.0
	recover_time = 1.3
	interruptible = false
	knockback_immune = true
	detect_radius = 11.0
	leash_radius = 18.0
	patrol_radius = 2.5
	heal_drop_chance = 1.0


func body_radius() -> float:
	return 0.6

func body_height() -> float:
	return 2.0


func attack_anim_time() -> float:
	return 0.8


func _build_visual() -> void:
	var sand := Color(0.8, 0.66, 0.46)
	add_part(sphere(0.5), sand, Vector3(0, 1.4, 0), Vector3(0.9, 0.8, 0.9))
	add_part(cone(0.5, 1.2, 8), sand.darkened(0.15), Vector3(0, 0.7, 0), Vector3.ONE, Vector3(PI, 0, 0))


const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")
const SAND_CORE := Color(1.0, 0.93, 0.74, 1.0)
const SAND_EDGE := Color(0.68, 0.46, 0.2, 1.0)


## Vật liệu gió (shader wind_flow – cùng kiểu gió Quạt) tô màu cát
static func sand_wind_mat(alpha: float, scroll: Vector2, noise: Vector2, offset := 0.0) -> ShaderMaterial:
	return WIND_VFX.create_wind_flow_material({
		"color_core": SAND_CORE,
		"color_edge": SAND_EDGE,
		"alpha_strength": alpha,
		"emission_boost": 0.9,
		"scroll_speed": scroll,
		"noise_scale": noise,
		"threshold": 0.22,
		"feather": 0.47,
		"edge_fade_u": Vector2(0.02, 0.02),
		"edge_fade_v": Vector2(0.16, 0.26),
		"flutter_amp": 0.06,
		"flutter_freq": 6.0,
		"time_offset": offset,
	})


## CÁT ĐÁ BAY XOÁY: viên sỏi / cục cát (khối nhỏ màu cát) xếp xoắn ốc quanh trục + bụi cát (CPUParticles3D, tọa độ
## cục bộ) bốc lên – gắn vào node đang xoay nên cả đám quay theo, nhìn rõ chiều xoáy. Trả về node chứa.
static func add_sand_debris(parent: Node3D, radius: float, height: float, count: int, dust: int) -> Node3D:
	var root := Node3D.new()
	root.name = "SandDebris"
	parent.add_child(root)
	var cols := [Color(0.78, 0.6, 0.36), Color(0.62, 0.46, 0.27), Color(0.9, 0.78, 0.55)]
	for i in count:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var sz := randf_range(0.07, 0.17)
		bm.size = Vector3(sz, sz * randf_range(0.6, 1.0), sz * randf_range(0.7, 1.2))
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = cols[i % cols.size()]
		m.roughness = 1.0
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var v := float(i) / float(count)
		var a := v * TAU * 3.0 + randf() * 0.6
		var r := radius * lerpf(0.45, 1.05, v) * randf_range(0.8, 1.1)
		mi.position = Vector3(cos(a) * r, v * height + randf() * 0.25, sin(a) * r)
		mi.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		root.add_child(mi)
	if dust > 0:
		var p := CPUParticles3D.new()
		p.name = "Dust"
		p.local_coords = true
		p.amount = dust
		p.lifetime = 1.2
		p.preprocess = 1.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_axis = Vector3.UP
		p.emission_ring_radius = radius * 0.9
		p.emission_ring_inner_radius = radius * 0.4
		p.emission_ring_height = 0.2
		p.direction = Vector3.UP
		p.spread = 20.0
		p.gravity = Vector3(0, 0.8, 0)
		p.initial_velocity_min = 0.8
		p.initial_velocity_max = 2.0
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.6
		var qm := QuadMesh.new()
		qm.size = Vector2(0.45, 0.45)
		var dm := StandardMaterial3D.new()
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		dm.vertex_color_use_as_albedo = true
		dm.albedo_color = Color(0.9, 0.76, 0.52, 0.55)
		# hạt bụi tròn mềm (gradient tỏa tròn) – không phải ô vuông
		var gt := GradientTexture2D.new()
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.5, 0.0)
		gt.width = 32
		gt.height = 32
		var rg := Gradient.new()
		rg.set_color(0, Color(1, 1, 1, 1))
		rg.set_color(1, Color(1, 1, 1, 0))
		gt.gradient = rg
		dm.albedo_texture = gt
		qm.material = dm
		p.mesh = qm
		var g := Gradient.new()
		g.set_color(0, Color(0.95, 0.82, 0.58, 0.7))
		g.set_color(1, Color(0.8, 0.62, 0.38, 0.0))
		p.color_ramp = g
		root.add_child(p)
	return root


func _build_fx() -> void:
	# TƯỜNG BÃO: 2 lớp vách gió cát xoáy (shader gió như Quạt, màu cát) bao quanh thân
	_storm = Node3D.new()
	_storm.name = "Sandstorm"
	add_child(_storm)
	var layers := [[storm_radius * 0.92, storm_radius * 1.05, 2.9, 1.0, Vector2(2.4, 0.9), Vector2(2.6, 4.0), 0.0],
		[storm_radius * 1.02, storm_radius * 1.2, 3.2, 0.7, Vector2(-1.8, 0.6), Vector2(2.0, 3.2), 1.3]]
	for L in layers:
		var mi := MeshInstance3D.new()
		mi.mesh = WIND_VFX.build_vortex_funnel_mesh(L[2], L[0], L[1], 1.0, 36, 12, 1.2, 0.08)
		var m := sand_wind_mat(L[3], L[4], L[5], L[6])
		mi.material_override = m
		mi.set_meta(&"alpha", L[3])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_storm.add_child(mi)
		_storm_mats.append(m)
	# vòng gió cát dưới chân
	_wall = MeshInstance3D.new()
	_wall.name = "StormWall"
	_wall.mesh = WIND_VFX.build_vortex_funnel_mesh(0.7, storm_radius * 0.6, storm_radius * 1.25, 0.8, 32, 6, 1.6, 0.05)
	_wall_mat = sand_wind_mat(0.9, Vector2(3.0, 0.7), Vector2(3.4, 3.8), 0.6)
	_wall.material_override = _wall_mat
	_wall.set_meta(&"alpha", 0.9)
	_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_storm.add_child(_wall)
	_storm_debris = add_sand_debris(_storm, storm_radius * 1.05, 2.8, 26, 40)


func _physics_process(delta: float) -> void:
	if not Engine.is_editor_hint() and active and state != State.DEAD:
		_storm_update(delta)
		_blink_cd = maxf(_blink_cd - delta, 0.0)
		_block_txt_cd = maxf(_block_txt_cd - delta, 0.0)
		if _blinking > 0.0:
			_blinking -= delta
			velocity = Vector3.ZERO
			if _blinking <= 0.0:
				_blink_appear()
			return
		# chỉ dịch chuyển khi tường bão còn – lúc hở khiên (bão tan) thì đứng chịu đòn, không chạy
		if storm_active and _blink_cd <= 0.0 and _player and state in [State.CHASE, State.RECOVER, State.WINDUP] and _to_player().length() < blink_trigger:
			_blink_vanish()
			return
	if _summoning > 0.0 and state != State.DEAD:
		_summoning -= delta
		velocity = Vector3.ZERO
		_update_facing(delta)
		if model:
			_anim_update(delta, 0.0)
		return
	super(delta)


var _off_time := 4.0


## Quạt (fan_push / fan_pull) thổi tan bão
func weapon_react(kind: StringName, vel: Vector3, stun_hint := 0.0) -> bool:
	if kind in [&"fan_push", &"fan_pull"] and storm_active and weapon_reactions and active and state != State.DEAD:
		disperse_storm(true)
	return super(kind, vel, stun_hint)


func _storm_update(delta: float) -> void:
	_storm_time += delta
	if storm_active and _storm_time >= storm_on_time:
		disperse_storm()
	elif not storm_active and _storm_time >= _off_time:
		storm_active = true
		_storm_time = 0.0
		_set_storm_visible(true)
	_storm.rotate_y(delta * (5.0 if storm_active else 1.0))
	if _storm_debris:
		_storm_debris.visible = storm_active
		_storm_debris.rotate_y(delta * 2.5)   # cát đá xoáy nhanh hơn vách gió
	if storm_active and _player and not _asleep:
		_tick -= delta
		if _tick <= 0.0:
			_tick = storm_tick
			if _to_player().length() < storm_radius and absf(_player.global_position.y - global_position.y) < 2.0:
				hurt_player(5)


## Bão tan (hết giờ, hoặc Quạt phẩy gió sau này) – trong `storm_off_time` giây nhận đủ sát thương
func disperse_storm(by_fan := false) -> void:
	storm_active = false
	_storm_time = 0.0
	_off_time = fan_off_time if by_fan else storm_off_time
	_set_storm_visible(false)
	Sfx.play_3d(&"armor_break", global_position, 0.5, 0.05, 1.10)
	_burst(Color(0.95, 0.85, 0.6), 18 if by_fan else 10)
	if by_fan:
		float_text("TAN BÃO!", Color(0.6, 0.95, 1.0), global_position + Vector3.UP * (scaled_height() + 0.6))
		flash(Color(0.8, 1.0, 1.0), 0.2)
		_update_bar()


## Gió Quạt (sóng gió / lốc / đòn quạt) thổi tan bão – Foxy3D.apply_enemy_displacement gọi (12/2026)
func apply_wind_impulse(_vel: Vector3 = Vector3.ZERO) -> void:
	if storm_active:
		disperse_storm()


func _set_storm_visible(on: bool) -> void:
	for c in _storm.get_children():
		var mi := c as MeshInstance3D
		if mi and mi.material_override is ShaderMaterial:
			var sm := mi.material_override as ShaderMaterial
			var full := float(mi.get_meta(&"alpha", 0.55))
			var from := float(sm.get_shader_parameter("alpha_strength"))
			create_tween().tween_method(func(v: float) -> void: sm.set_shader_parameter("alpha_strength", v), from, full if on else 0.0, 0.4)


func damage_multiplier(_hit_dir: Vector3) -> float:
	if storm_active and player_weapon() == W_FAN:
		disperse_storm()      # đòn quạt cũng tạt tan bão (đòn này đã ăn đủ sát thương)
		return 1.0
	if storm_active and _block_txt_cd <= 0.0 and is_inside_tree():
		_block_txt_cd = 1.2
		float_text("BÃO CHẶN!", Color(0.95, 0.8, 0.5), global_position + Vector3.UP * (scaled_height() + 0.5))
	return storm_armor if storm_active else 1.0


# ---------- Dịch chuyển ----------
func _blink_vanish() -> void:
	_blink_cd = blink_cooldown
	_blinking = 0.6
	_release_token()
	_set_state(State.CHASE)
	_burst(Color(0.95, 0.82, 0.55), 18)
	ForestEnemy.SUPPORT_FX.burst(get_parent(), global_position + Vector3.UP * 1.0, Color(0.95, 0.82, 0.55), 20, 4.0, 0.25)
	visual.visible = false
	_storm.visible = false
	_hurt_area.collision_layer = 0
	_bar.visible = false


func _blink_appear() -> void:
	var p := _player if _player else _find_player()
	var spot := global_position
	if p:
		var base := atan2(global_position.x - p.global_position.x, global_position.z - p.global_position.z)
		for k in 8:
			var a := base + PI + randf_range(-1.6, 1.6) if k < 6 else base + randf_range(-1.0, 1.0)
			var cand := p.global_position + Vector3(sin(a), 0.0, cos(a)) * blink_dist
			var q := PhysicsRayQueryParameters3D.create(cand + Vector3.UP * 2.5, cand + Vector3.DOWN * 4.0, 1)
			q.exclude = [get_rid()]
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty() and absf(hit.position.y - p.global_position.y) < 1.5:
				spot = hit.position + Vector3.UP * 0.05
				break
	global_position = spot
	visual.visible = true
	_storm.visible = true
	_hurt_area.collision_layer = 16
	_bar.visible = true
	ForestEnemy.SUPPORT_FX.burst(get_parent(), global_position + Vector3.UP * 1.0, Color(0.95, 0.82, 0.55), 20, 4.0, 0.25)
	float_text("DỊCH CHUYỂN", Color(0.95, 0.82, 0.55), global_position + Vector3.UP * (scaled_height() + 0.5))
	if p:
		face(p.global_position - global_position)


func is_blinking() -> bool:
	return _blinking > 0.0


func _on_hit_reaction(_heavy: bool) -> void:
	var thresholds := [0.7, 0.35]
	if _summons_done < thresholds.size() and hp <= max_hp * thresholds[_summons_done]:
		_summons_done += 1
		_summon.call_deferred()


func _summon() -> void:
	if state == State.DEAD:
		return
	get_tree().call_group("hud", "flash_message", "Linh thể bão cát gọi hồn bão!", 1.6)
	_summoning = 1.0
	play_once(&"Summon", 1.0)
	Sfx.play_3d(&"fan_tornado", global_position, -1.5, 0.06, 1.15)
	_burst(Color(0.95, 0.8, 0.5), 12)
	var script: Script = load(WISP_SCRIPT)
	for i in summon_count:
		var w: ForestEnemy = script.new()
		w.name = "StormWisp%d" % i
		get_parent().add_child(w)
		var a := TAU * i / summon_count + randf() * 0.5
		w.global_position = global_position + Vector3(cos(a), 0.3, sin(a)) * 2.2
		w.home = w.global_position
		w.spawn_in()


## Tinh anh: không chờ lượt tấn công
func _take_token() -> bool:
	_has_token = true
	return true


func _release_token() -> void:
	_has_token = false


func _alive_tornadoes() -> int:
	var n := 0
	for t in get_tree().get_nodes_in_group("sand_tornado"):
		if is_instance_valid(t) and t.get("owner_enemy") == self:
			n += 1
	return n


func _can_start_attack() -> bool:
	return storm_active and _alive_tornadoes() < max_tornadoes and _blinking <= 0.0


## Hở khiên (bão tan): đứng chao đảo tại chỗ – không né lùi, không gọi lốc, không dịch chuyển (lúc dồn đòn cho mọi vũ khí)
func _kit_ranged(to: Vector3, dist: float, delta: float) -> Vector3:
	if not storm_active:
		return Vector3.ZERO
	return super(to, dist, delta)


var _cast_center := Vector3.ZERO

## Gồng: vòng đỏ ở chỗ từng cột lốc sẽ mọc (quanh Foxy)
func _windup_start() -> void:
	super()
	_ring.visible = false
	_cast_done = false
	_cast_center = _player.global_position if _player else global_position
	_cast_spots.clear()
	var n := mini(tornado_count, max_tornadoes - _alive_tornadoes())
	var base := randf() * TAU
	for i in n:
		var a := base + TAU * i / maxi(n, 1)
		_cast_spots.append(Vector3(sin(a), 0.0, cos(a)) * 3.2)
	while _cast_rings.size() < _cast_spots.size():
		_cast_rings.append(make_ground_ring(SandTornado.RADIUS))
	play_once(&"Summon", windup_time)


func _windup_update(delta: float) -> void:
	warn_tint(Color(1, 0.6, 0.2), 0.3 + 0.3 * sin(_state_time * 20.0))
	var k := windup_progress()
	if _player and not windup_locked():
		_cast_center = _player.global_position
	var c := _cast_center
	for i in _cast_rings.size():
		var r := _cast_rings[i]
		r.visible = i < _cast_spots.size()
		if r.visible:
			r.global_position = c + _cast_spots[i] + Vector3.UP * 0.06
			var sc := SandTornado.RADIUS * (0.4 + 0.6 * k)
			r.scale = Vector3(sc, 0.05, sc)
	if _player:
		face(_to_player())


func _hide_cast_rings() -> void:
	for r in _cast_rings:
		r.visible = false


func _attack_start() -> void:
	super()
	var c := _cast_center   # chỗ đã khóa, đúng vòng đỏ đang hiện
	for i in _cast_spots.size():
		SandTornado.spawn(self, c + _cast_spots[i], tornado_life, tornado_speed, tornado_damage)
	_hide_cast_rings()
	_burst(Color(0.95, 0.8, 0.5), 12)
	Sfx.play_3d(&"fan_swing", global_position, 0.0, 0.08, 0.6)


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if _state_time >= 0.6:
		end_attack()
	return Vector3.ZERO


func _set_state(s2: State) -> void:
	if s2 != State.WINDUP:
		_hide_cast_rings()
	super(s2)


func set_active(on: bool) -> void:
	super(on)
	_hide_cast_rings()


func _purify_model(_hit_dir: Vector3) -> void:
	_storm.visible = false
	DesertSandstoneGolem.dissolve(self, 1.4)



## Cột lốc cát: trôi đuổi theo Foxy, chạm vào → mất máu + bị hất văng (Health.damage đẩy ra xa tâm lốc), mỗi
## `HIT_CD` s tối đa một lần. Quạt phẩy trúng (projectile_deflect: group enemy_projectile) → tan lốc.
class SandTornado:
	extends Node3D

	const RADIUS := 1.3
	const HIT_CD := 0.8
	var owner_enemy: Node
	var life := 6.0
	var speed := 2.6
	var damage := 6
	var deflected := false
	var _t := 0.0
	var _hit_cd := 0.0
	var _pivot: Node3D

	static func spawn(owner_node: Node3D, at: Vector3, life_s: float, spd: float, dmg: int) -> SandTornado:
		var t := SandTornado.new()
		t.name = "SandTornado"
		t.owner_enemy = owner_node
		t.life = life_s
		t.speed = spd
		t.damage = dmg
		var parent: Node = owner_node.get_tree().current_scene if owner_node.get_tree().current_scene else owner_node.get_parent()
		parent.add_child(t)
		t.global_position = at
		return t

	func _enter_tree() -> void:
		add_to_group("enemy_projectile")
		add_to_group("sand_tornado")

	## Cột lốc: phễu gió cát (shader gió như lốc Quạt) – lõi xoáy nhanh + vỏ loe + cổ cuộn sát đất
	func _ready() -> void:
		_pivot = Node3D.new()
		add_child(_pivot)
		var W = load("res://entities/player_3d/wind_vfx_helpers.gd")
		var parts := [
			[W.build_vortex_funnel_mesh(3.4, 0.2, RADIUS * 1.0, 1.4, 32, 16, 1.6, 0.05), 1.35, Vector2(2.8, 1.4), Vector2(3.2, 5.5), 0.0],
			[W.build_vortex_funnel_mesh(3.7, 0.34, RADIUS * 1.4, 1.5, 32, 16, 1.15, 0.09), 0.95, Vector2(2.0, 0.9), Vector2(2.4, 4.2), 1.2],
			[W.build_vortex_funnel_mesh(0.7, 0.3, RADIUS * 1.25, 0.75, 28, 6, 1.8, 0.06), 1.1, Vector2(3.2, 0.8), Vector2(3.5, 4.0), 0.5],
		]
		for P in parts:
			var mi := MeshInstance3D.new()
			mi.mesh = P[0]
			mi.material_override = DesertSandstormWraith.sand_wind_mat(P[1], P[2], P[3], P[4])
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_pivot.add_child(mi)
		DesertSandstormWraith.add_sand_debris(_pivot, RADIUS, 3.0, 18, 30)
		# vệt bụi cát dưới chân lốc
		var ring := MeshInstance3D.new()
		ring.mesh = W.build_vortex_funnel_mesh(0.25, RADIUS * 0.9, RADIUS * 1.9, 0.6, 28, 4, 2.2, 0.05)
		ring.material_override = DesertSandstormWraith.sand_wind_mat(1.2, Vector2(3.6, 0.5), Vector2(3.0, 3.0), 0.3)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pivot.add_child(ring)
		scale = Vector3(0.2, 0.2, 0.2)
		create_tween().tween_property(self, "scale", Vector3.ONE, 0.3)

	## Quạt phẩy trúng: tan lốc
	func fan_deflect(_from: Vector3) -> void:
		if deflected:
			return
		deflected = true
		get_tree().call_group("hud", "pop_text", global_position + Vector3.UP * 2.6, "TAN LỐC!", Color(0.7, 0.95, 1.0), 20)
		_vanish()

	func _vanish() -> void:
		remove_from_group("sand_tornado")
		remove_from_group("enemy_projectile")
		set_physics_process(false)
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector3(1.4, 0.05, 1.4), 0.3)
		tw.tween_callback(queue_free)

	func _physics_process(delta: float) -> void:
		_t += delta
		_hit_cd = maxf(_hit_cd - delta, 0.0)
		_pivot.rotate_y(delta * 11.0)
		var dead_owner: bool = owner_enemy == null or not is_instance_valid(owner_enemy) or int(owner_enemy.get("state")) == 8
		if _t >= life or dead_owner:
			_vanish()
			return
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p == null:
			return
		var d := p.global_position - global_position
		d.y = 0.0
		if d.length() > 0.2:
			global_position += d.normalized() * speed * delta
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.5, global_position + Vector3.DOWN * 3.0, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			global_position.y = hit.position.y
		if _hit_cd <= 0.0 and d.length() <= RADIUS and absf(p.global_position.y - global_position.y) < 2.4:
			_hit_cd = HIT_CD
			var h := p.get_node_or_null("Health")
			if h:
				h.damage(damage, global_position)
			if p.has_method("apply_player_slow"):
				p.call("apply_player_slow", 0.7, 0.8)
