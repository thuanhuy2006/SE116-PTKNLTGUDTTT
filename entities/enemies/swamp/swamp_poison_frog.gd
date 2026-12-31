@tool
class_name SwampPoisonFrog
extends ForestEnemy

## Ếch phun độc (GDD 5.1.5) – Vừa · Tầm xa, Ẩn nấp. Ngồi một chỗ (khúc gỗ nổi, gò lau sậy, xác thuyền…), phần lớn thời
## gian LẶN dưới nước (không nhận sát thương, đạn bay qua). Cứ `dive_time` s nổi lên (clip Surface, nước bắn): báo đòn
## như quái rừng – dấu "!" trên đầu + vòng đỏ dưới đất ở CHỖ cục độc sẽ rơi (0,2 s cuối khóa chỗ) – rồi phun cục độc
## bay vòng cung (`DesertAshAdder.VenomGlob`) thành vũng độc (chậm + mất máu theo nhịp), xong lặn xuống ngay
## (nổi tổng cộng ~1,8 s). Chỉ bắn được lúc đang nổi; Súng tự nhắm ếch đang nổi trong nón ±`gun_aim_cone` quanh
## hướng Foxy nhìn / giữ phím (group "gun_target" + `is_aimable()` – Foxy3D._facing_gun_switch). Không di chuyển,
## không chiếm lượt tấn công cận chiến (giới hạn 2 quái đánh cùng lúc chỉ tính quái cận chiến).

signal surfaced
signal dived

@export var dive_time := Vector2(2.2, 3.4)
@export var surface_time := 0.35
@export var glob_flight_time := 0.8
## Đón đầu: nhắm chỗ Foxy SẼ tới (vận tốc × thời gian tới lúc nọc rơi × `lead_factor`, tối đa `lead_max` m)
@export var lead_factor := 0.85
@export var lead_max := 4.5
## Số cục nọc mỗi lần phun (KillCountEncounter tăng ở giai đoạn sau): cục 1 đón đầu, cục sau nhắm chỗ Foxy lúc phun
@export var volley := 1
@export var gun_aim_cone := 30.0
## nổi lên lần đầu sau (s) – KillCountEncounter đặt khi cho ếch ngoi lên ở chỗ đứng
@export var first_dive := 1.2

@export var fan_reveal_stun := 1.3

var under := true
var _under_t := 0.0
var _ready_t := 0.0
var _shot := false
var _spat := false
var _aim := Vector3.ZERO
var _extra := 0


func _init() -> void:
	display_name = "Ếch phun độc"
	weapon_reactions = false   # đứng trên chỗ nấp giữa nước – không bị đẩy / hất khỏi chỗ nấp
	model_path = "res://assets/models/enemies/swamp/poison_frog/poison_frog.glb"
	model_scale = 1.45
	size_class = SizeClass.MEDIUM
	max_hp = 50.0
	damage = 10
	move_speed = 0.0
	turn_speed = 8.0
	attack_range = 40.0
	windup_time = 0.75
	recover_time = 0.3
	attack_cooldown = 0.0
	detect_radius = 40.0
	leash_radius = 80.0
	patrol_radius = 0.0
	knockback_immune = true
	heal_drop_chance = 0.0
	sleep_distance = 0.0


func body_radius() -> float:
	return 0.5

func body_height() -> float:
	return 0.9


func uses_gravity() -> bool:
	return false


func can_hazard_respawn() -> bool:
	return false


func attack_anim_time() -> float:
	return 0.4


func _build_visual() -> void:
	var skin := Color(0.35, 0.55, 0.3)
	add_part(sphere(0.5), skin, Vector3(0, 0.35, 0), Vector3(0.8, 0.55, 0.7))
	add_part(sphere(0.5), skin.lightened(0.1), Vector3(0, 0.5, 0.25), Vector3(0.6, 0.35, 0.45))
	for s in [-1, 1]:
		add_part(sphere(0.08, 6), Color(1, 0.8, 0.2), Vector3(0.18 * s, 0.68, 0.32), Vector3.ONE, Vector3.ZERO, null, 1.5)


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	add_to_group("ambush")
	_go_under(true)
	_under_t = first_dive


## Đặt lại chu kỳ (lặn ngay, nổi sau `delay` s)
func restart_cycle(delay: float) -> void:
	_go_under(true)
	_under_t = delay


func set_active(on: bool) -> void:
	super(on)
	if on and under and _hurt_area:
		_hurt_area.collision_layer = 0
		collision_layer = 0
		visual.visible = false


# ---------- Phục kích (12/2026) ----------
## Quạt thổi trúng mặt nước chỗ ếch đang lặn → ếch bị ép nổi lên, choáng `fan_reveal_stun` s (×1,5, Kiếm ×2) rồi lặn
## luôn (lỡ lượt phun). Súng / Búa không lôi được ếch đang lặn.
func is_ambush_hidden() -> bool:
	return under and active and state != State.DEAD


func ambush_marker_radius() -> float:
	return 1.5


func ambush_hit(kind: StringName, _from: Vector3) -> bool:
	if kind != &"fan" or not under:
		return false
	_surface()
	_ready_t = 0.0
	_spat = true
	reveal_stun(fan_reveal_stun)
	return true


func is_aimable() -> bool:
	return not under and state != State.DEAD and active


func aim_cone() -> float:
	return gun_aim_cone


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or state == State.DEAD or not active:
		super(delta)
		return
	if under:
		_under_t -= delta
		if _under_t <= 0.0:
			_surface()
	elif _ready_t > 0.0:
		_ready_t -= delta
	super(delta)
	# phun xong, hồi đòn xong → lặn
	if not under and _spat and state == State.CHASE:
		_go_under(false)


func _can_start_attack() -> bool:
	return not under and _ready_t <= 0.0 and not _spat


func _take_token() -> bool:
	return true

func _release_token() -> void:
	_has_token = false


func _surface() -> void:
	under = false
	_spat = false
	_ready_t = surface_time
	visual.visible = true
	_hurt_area.collision_layer = 16
	collision_layer = 4
	if not is_in_group("gun_target"):
		add_to_group("gun_target")
	if not is_in_group("enemy"):
		add_to_group("enemy")
	play_once(&"Surface", surface_time)
	var tw := create_tween()
	tw.tween_property(visual, "position:y", 0.0, surface_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_splash()
	ENEMY_SFX.act(self, ENEMY_SFX.CROAK, 1.0, 0.0)
	_bar.visible = hp < max_hp
	# nổi lên là "!" (tới lúc báo đòn thì "!" của WINDUP nối tiếp)
	var tw2 := create_tween()
	tw2.tween_method(func(t: float) -> void:
		if not under and state in [State.IDLE, State.CHASE]:
			show_alert(t, 1.0), 0.0, surface_time + 0.3, surface_time + 0.3)
	surfaced.emit()


func _go_under(instant: bool) -> void:
	under = true
	_spat = false
	_under_t = randf_range(dive_time.x, dive_time.y)
	_hurt_area.collision_layer = 0
	collision_layer = 0
	remove_from_group("gun_target")
	remove_from_group("enemy")   # đang lặn: Kiếm / Súng / ultimate không nhắm tới
	_release_token()
	if state != State.DEAD:
		_set_state(State.IDLE)
	_bar.visible = false
	if instant:
		visual.position.y = -1.4
		visual.visible = false
		return
	play_once(&"Dive", 0.5)
	var tw := create_tween()
	tw.tween_interval(0.2)
	tw.tween_property(visual, "position:y", -1.4, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if under:
			visual.visible = false)
	_splash()
	dived.emit()


func _splash() -> void:
	if not is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 14
	p.lifetime = 0.55
	p.direction = Vector3.UP
	p.spread = 45.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -12, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	sm.radial_segments = 4
	sm.rings = 2
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.6, 0.72, 0.62)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = m
	p.mesh = sm
	add_child(p)
	p.position = Vector3(0, 0.2, 0)
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


func take_hit(amount: float, hit_dir: Vector3) -> void:
	if under:
		return
	super(amount, hit_dir)


func _windup_start() -> void:
	super()
	ENEMY_SFX.act(self, ENEMY_SFX.CROAK, 1.25, -3.0)   # phồng má
	if _player:
		_aim = _predict()
	_ring.top_level = true


## Chỗ Foxy sẽ đứng lúc nọc rơi (đón theo hướng đang chạy)
func _predict() -> Vector3:
	if _player == null:
		return _aim
	var v: Vector3 = (_player as CharacterBody3D).velocity if _player is CharacterBody3D else Vector3.ZERO
	v.y = 0.0
	var t := maxf(windup_time - _state_time, 0.0) + 0.15 + glob_flight_time
	var lead: Vector3 = v * t * lead_factor
	if lead.length() > lead_max:
		lead = lead.normalized() * lead_max
	var p: Vector3 = _player.global_position + lead
	p.y = _player.global_position.y
	return p


func _windup_update(delta: float) -> void:
	super(delta)
	if _player and not windup_locked():
		_aim = _predict()
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	_ring.global_position = _aim + Vector3.UP * 0.06
	_ring.scale = Vector3(1.0, 0.05, 1.0) * DesertAshAdder.PoisonPuddle.RADIUS * (0.4 + 0.6 * k)
	# phình má lấy đà
	body_pivot.scale = Vector3.ONE * (1.0 + 0.12 * k)


func _attack_start() -> void:
	_ring.visible = false
	_ring.top_level = false
	_ring.position = Vector3(0, 0.05, 0)
	set_tint(Color.WHITE, 0.0)
	Sfx.play_3d(&"enemy_spit", global_position, -1.5, 0.08)
	body_pivot.scale = Vector3.ONE
	_shot = false


func _attack_update(_delta: float) -> Vector3:
	velocity = Vector3.ZERO
	var mouth := global_position + Vector3.UP * 0.8 + forward() * 0.4
	if not _shot and _state_time >= 0.15:
		_shot = true
		_spat = true
		FrogGlob.launch(self, mouth, _aim, glob_flight_time, damage)
		_extra = volley - 1
	# các cục sau: nhắm thẳng chỗ Foxy đang đứng (bắt người đứng yên / chạy ngược)
	if _extra > 0 and _state_time >= 0.15 + 0.22 * (volley - _extra):
		_extra -= 1
		if _player:
			FrogGlob.launch(self, mouth, _player.global_position, glob_flight_time, damage)
	if _state_time >= 0.4 + 0.22 * (volley - 1):
		end_attack()
	return Vector3.ZERO


func _set_state(s: State) -> void:
	if _ring and s != State.WINDUP:
		_ring.top_level = false
		_ring.position = Vector3(0, 0.05, 0)
	if body_pivot and s != State.WINDUP:
		body_pivot.scale = Vector3.ONE
	super(s)


## Chết: ngất (sáng trắng) rồi chìm hẳn xuống nước
func _purify(_hit_dir: Vector3) -> void:
	remove_from_group("gun_target")
	if anim and anim.has_animation(&"Faint"):
		anim.speed_scale = 1.0
		anim.play(&"Faint", 0.08)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: set_tint(Color(1, 1, 0.9), sin(v * PI) * 1.3), 0.0, 1.0, 0.8)
	tw.tween_property(visual, "position:y", -1.6, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_splash()
		purified.emit(self)
		queue_free())



## Cục nọc của ếch: bay vòng cung tới `to`, dưới đất có vòng đỏ tím co lại báo chỗ rơi. Rơi trúng Foxy (trong
## `HIT_RADIUS`) → mất `damage` ngay; rồi thành vũng độc (DesertAshAdder.PoisonPuddle, ST mỗi nhịp = nửa `damage`).
class FrogGlob:
	extends Node3D

	const HIT_RADIUS := 1.15
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var secs := 0.8
	var damage := 10
	var _t := 0.0
	var _mark: MeshInstance3D
	var shooter: Node
	var deflected := false

	static func launch(owner_node: Node3D, a: Vector3, b: Vector3, flight: float, dmg: int) -> FrogGlob:
		var g := FrogGlob.new()
		g.name = "FrogGlob"
		g.shooter = owner_node
		g.from = a
		g.to = b
		g.secs = flight
		g.damage = dmg
		var parent: Node = owner_node.get_tree().current_scene if owner_node.get_tree().current_scene else owner_node.get_parent()
		parent.add_child(g)
		g.global_position = a
		return g

	func _ready() -> void:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.2
		sm.height = 0.4
		sm.radial_segments = 8
		sm.rings = 4
		mi.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.45, 0.75, 0.2)
		m.emission_enabled = true
		m.emission = Color(0.5, 0.9, 0.2)
		m.emission_energy_multiplier = 0.9
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_mark = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = HIT_RADIUS
		cm.bottom_radius = HIT_RADIUS
		cm.height = 0.03
		cm.radial_segments = 24
		_mark.mesh = cm
		var mm := StandardMaterial3D.new()
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.albedo_color = Color(0.85, 0.2, 0.45, 0.45)
		mm.no_depth_test = true
		_mark.material_override = mm
		_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mark.top_level = true
		add_child(_mark)
		_mark.global_position = to + Vector3.UP * 0.07

	func _enter_tree() -> void:
		add_to_group("enemy_projectile")

	## Quạt phản: bay vòng cung ngược về ếch, rơi trúng thì gây sát thương quái
	func fan_deflect(src: Vector3) -> void:
		if deflected:
			return
		deflected = true
		var PD = load("res://entities/enemies/projectile_deflect.gd")
		var t: Vector3 = PD.target_for(get_tree(), shooter, global_position)
		if t == Vector3.INF:
			var away := global_position - src
			away.y = 0.0
			t = global_position + away.normalized() * 6.0
		from = global_position
		to = Vector3(t.x, t.y - 0.7, t.z)
		secs = 0.55
		_t = 0.0
		if _mark:
			_mark.visible = false
		PD.mark(self)

	func _physics_process(delta: float) -> void:
		_t += delta
		var k := clampf(_t / secs, 0.0, 1.0)
		var p := from.lerp(to, k)
		p.y += sin(k * PI) * (1.2 if deflected else 2.0)
		global_position = p
		_mark.scale = Vector3(1.6 - 0.6 * k, 1.0, 1.6 - 0.6 * k)
		if k >= 1.0 and deflected:
			# ếch đang lặn thì không trúng được (ForestEnemy.take_hit của ếch bỏ qua) – vẫn nổ tóe
			load("res://entities/enemies/projectile_deflect.gd").hit_enemies(get_tree(), to + Vector3.UP * 0.5, 1.5, maxf(damage * 3.0, 15.0))
			queue_free()
			return
		if k >= 1.0:
			for pl in get_tree().get_nodes_in_group("player"):
				var pn := pl as Node3D
				var d := pn.global_position - to
				if absf(d.y) < 1.6 and Vector2(d.x, d.z).length() <= HIT_RADIUS:
					var h := pn.get_node_or_null("Health")
					if h:
						h.damage_light(damage, to)
			var pd := DesertAshAdder.PoisonPuddle.spawn(get_parent(), to, maxi(damage / 2, 1))
			pd.slow_mult = 0.6
			Sfx.play_3d(&"poison_sizzle", to, -3.0, 0.06)
			queue_free()
