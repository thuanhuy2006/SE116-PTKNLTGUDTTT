@tool
class_name PharaohMummyBoss
extends ForestEnemy

## Boss Lăng Mộ Pharaoh: PHARAOH KHAFRA
## Giai đoạn 1: Vua Xác Ướp Hồi Sinh (100 HP) — Cát vàng & Cổ ngữ xanh ngọc (Quạt 3 Trụ tại 50% HP)
## Giai đoạn 2: Thần Mặt Trời Bất Tử (130 HP) — Năng lượng Mặt Trời trắng-vàng & Cam đỏ
##   + Quang Pháo Mặt Trời 360° (vận chiêu 5s từ trung tâm, phải nấp sau 1 trong 4 Trụ góc NW/SW/NE/SE!)
##   + Mốc 50% HP: Khiên Mặt Trời + dùng Quạt phản 3 Cầu Cát Mặt Trời.

signal hp_changed(current_hp: float, max_hp_value: float)
signal boss_health_changed(current: float, max_value: float)
signal boss_active_changed(active: bool)
signal stage_changed(stage: int, max_hp_value: float)
signal phase_changed(stage: int, phase: int)
signal shield_state_changed(active: bool, prompt_text: String, progress: int, required: int)
signal supernova_state_changed(active: bool, remaining_sec: float, is_blasting: bool)

const BOSS_VFX := preload("res://entities/enemies/desert/pharaoh_boss_vfx.gd")
const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")
const TOMB_PILLAR_SCRIPT := preload("res://entities/enemies/desert/tomb_healing_pillar.gd")
const TOMB_PILLAR_SCENE := preload("res://entities/objects/desert/tomb_healing_pillar.tscn")
const TOMB_MINION_SCRIPT := preload("res://entities/enemies/desert/tomb_minion.gd")
const SOLAR_ORB_SCRIPT := preload("res://entities/enemies/desert/solar_sand_orb.gd")


const WAVE_FAN_SPEED := 6.5
const WAVE_FAN_HIT_RADIUS := 1.50
const WAVE_RING_SPEED := 6.0
const WAVE_RING_START_RADIUS := 1.6
const WAVE_RING_HALF_WIDTH := 0.80
const WAVE_INTERVAL_1_TO_2 := 1.25
const WAVE_INTERVAL_2_TO_3 := 1.45
const WAVE_RING_TELEGRAPH_LEAD := 0.65
const WAVE_POST_RECOVER_TIME := 1.90

enum BossSkill {
	S1_SLAM,
	S1_SAND_WAVE,
	S1_TOMB_PILLARS,
	S1_LUNGE,
	S2_SOLAR_SUPERNOVA,
	S2_BLINK_NOVA,
	S2_SOLAR_PILLARS,
	S2_GOLDEN_BARRAGE,
}

@export_group("Sân đấu")
## Tâm và khung của sân. Mặc định = phòng lăng mộ; Đấu trường Vô Tận đặt lại (levels/endless/bosses/pharaoh_set.tscn).
@export var arena_center: Vector3 = Vector3(3.0, 0.0, 0.0)
@export var arena_min: Vector2 = Vector2(-16.0, -16.0)
@export var arena_max: Vector2 = Vector2(15.0, 16.0)
## Hướng nhìn lúc trồi khỏi quan tài và lúc tụ Quang Pháo.
@export var front_dir: Vector3 = Vector3.LEFT
@export var wave_ring_max_radius: float = 42.0
@export_group("Stage 1 — Pharaoh Xác Ướp")
@export var stage1_max_hp: float = 500.0
@export var s1_speed_p1: float = 3.6
@export var s1_speed_p2: float = 4.4
@export var s1_slam_damage: int = 10
@export var s1_wave_damage: int = 10
@export var s1_pillar_damage: int = 10
@export var s1_lunge_damage: int = 15
@export var s1_pillar_count: int = 3
@export var s1_pillar_wind_hits: int = 5
@export var s1_pillar_heal_per_sec: float = 4.0
@export var s1_heal_cap_ratio: float = 1.0
@export var s1_minion_reinforce_interval: float = 9.0
@export var s1_max_active_minions: int = 5

@export_group("Stage 2 — Thần Mặt Trời Bất Tử")
@export var stage2_max_hp: float = 750.0
@export var s2_speed_p1: float = 5.0
@export var s2_speed_p2: float = 6.0
@export var s2_supernova_charge_time: float = 5.0
@export var s2_supernova_blast_duration: float = 2.2
@export var s2_supernova_cooldown: float = 40.0
@export var s2_supernova_instant_kill: bool = true
@export var s2_supernova_damage: int = 999
@export var s2_nova_damage: int = 15
@export var s2_pillar_damage: int = 15
@export var s2_barrage_damage: int = 15
@export var s2_reflected_orbs_required: int = 3
@export var s2_orb_spawn_interval: float = 2.6

@export_group("Shield & Transition")
@export var shield_break_damage: float = 40.0
@export var shield_stun_duration: float = 3.5
@export var cinematic_time_scale: float = 1.0
## Hệ số nhịp ra đòn & tần suất dùng chiêu (0.6 = chậm lại còn 60% tốc độ gốc)
@export var combat_tempo_scale: float = 0.6

var boss_stage: int = 1
var boss_phase: int = 1

var _s1_shield_triggered: bool = false
var _s2_shield_triggered: bool = false
var _shield_active: bool = false
var _is_transforming: bool = false

var _current_skill: BossSkill = BossSkill.S1_SLAM
var _last_skill: BossSkill = BossSkill.S1_TOMB_PILLARS
var _skill_done_time: float = 0.7
var _skill_dealt: bool = false
var _active_minions: Array[Node3D] = []
var _minion_reinforce_timer: float = 0.0
var _minion_spawn_seq: int = 0

# Lunge / Blink / Sequential Pillar state
var _lunge_dir: Vector3 = Vector3.LEFT
var _lunge_travel: float = 0.0
var _blink_teleported: bool = false
var _outer_nova_ring_pending: bool = false
var _outer_nova_timer: float = 0.0
var _outer_nova_center: Vector3 = Vector3.ZERO
var _seq_pillars_left: int = 0
var _seq_pillar_timer: float = 0.0
var _seq_waves_left: int = 0
var _seq_wave_index: int = 0
var _seq_wave_timer: float = 0.0
var _seq_wave_count: int = 1
var _seq_wave_spread: float = 0.0
var _seq_wave_speed: float = WAVE_FAN_SPEED
var _seq_ring_speed: float = WAVE_RING_SPEED
var _seq_wave_dist: float = 18.0
var _seq_wave_dmg: int = 2
var _seq_wave_is_solar: bool = false
var _seq_ring_telegraph_shown: bool = false

# 360° Solar Supernova state
var _supernova_active: bool = false
## Endless: đợt nổ Supernova hiện tại đã trúng Foxy chưa (chỉ trúng 1 lần / đợt, 85% Max HP).
var _supernova_endless_hit: bool = false
const ENDLESS_HOOKS := preload("res://data/endless/endless_hooks.gd")
## Endless: Supernova gây % Max HP thay vì chết ngay (tương thích Giáp Ảo, Tim Phượng Hoàng, Hồi sinh Vàng).
const ENDLESS_SUPERNOVA_RATIO := 0.85
var _supernova_blasting: bool = false
var _supernova_timer: float = 0.0
var _supernova_hit_tick: float = 0.0
var _supernova_cd_timer: float = 7.0
var _supernova_notify_tick: float = 0.0
var _supernova_root: Node3D = null
var _supernova_core: MeshInstance3D = null
var _supernova_core_mat: ShaderMaterial = null
var _supernova_ki_mat: ShaderMaterial = null
var _supernova_charge_ring: MeshInstance3D = null
var _supernova_vis: Dictionary = {}
var _supernova_warning_mi: MeshInstance3D = null
var _supernova_warning_mat: ShaderMaterial = null
var _supernova_volume_mi: MeshInstance3D = null
var _supernova_volume_mat: ShaderMaterial = null

# Shield & Counterplay tracking
var _active_pillars: Array[Node3D] = []
var _saved_s1_pillar_states: Array[Dictionary] = []
var _active_orbs: Array[Node3D] = []
var _tracked_fx: Array[Node] = []
var _orb_spawn_timer: float = 0.0
var _heal_vfx_timer: float = 0.0
var _reflected_orb_hits: int = 0

# Model meshes & FX nodes
var _stage1_mesh: MeshInstance3D
var _stage2_mesh: MeshInstance3D
var _shield_sphere: MeshInstance3D
var _shield_mat: ShaderMaterial
var _shield_ground_ring: MeshInstance3D
var _shield_ground_mat: ShaderMaterial
var _line_telegraph: MeshInstance3D
var _line_mat: ShaderMaterial
var _windup_shader_ring: MeshInstance3D
var _windup_ring_mat: ShaderMaterial
var _windup_bound_ring: MeshInstance3D
var _windup_bound_mat: ShaderMaterial
var _nova_ring_outer: MeshInstance3D
var _nova_outer_mat: ShaderMaterial
var _aura_ground_ring: MeshInstance3D
var _aura_ground_mat: ShaderMaterial
var _ki_aura_mesh: MeshInstance3D
var _ki_aura_mat: ShaderMaterial
var _boss_aura: OmniLight3D
var _ignored_player_id: int = 0
var _player_blocker: StaticBody3D
var _player_blocker_col: CollisionShape3D


func _build_player_blocker() -> void:
	if _player_blocker != null and is_instance_valid(_player_blocker):
		return
	_player_blocker = StaticBody3D.new()
	_player_blocker.name = "PlayerBodyBlocker"
	_player_blocker.collision_layer = 0
	_player_blocker.collision_mask = 0
	_player_blocker.add_to_group(&"xray_ignore")
	_player_blocker_col = CollisionShape3D.new()
	_player_blocker_col.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = 1.15
	cap.height = 2.8
	_player_blocker_col.shape = cap
	_player_blocker_col.position.y = 1.4
	_player_blocker_col.disabled = true
	_player_blocker.add_child(_player_blocker_col)
	add_child(_player_blocker)
	add_collision_exception_with(_player_blocker)


func _ensure_player_collision_exception() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = _find_player()
	if _player is PhysicsBody3D and is_instance_valid(_player):
		var pb := _player as PhysicsBody3D
		var pid := pb.get_instance_id()
		if pid != _ignored_player_id:
			add_collision_exception_with(pb)
			_ignored_player_id = pid
		if (pb.collision_mask & 32) == 0:
			pb.collision_mask |= 32
	if _player_blocker != null and is_instance_valid(_player_blocker):
		var enable_block := active and state != State.DEAD and not _is_transforming
		_player_blocker.collision_layer = 32 if enable_block else 0
		if _player_blocker_col != null:
			_player_blocker_col.disabled = not enable_block


func _keep_player_outside_body() -> void:
	if not active or state == State.DEAD or _is_transforming or _player == null or not is_instance_valid(_player):
		return
	var diff := _player.global_position - global_position
	diff.y = 0.0
	var min_dist := 1.60
	var d := diff.length()
	if d < min_dist:
		var push_dir := diff / d if d > 0.001 else forward()
		var pushed := _clamp_arena(global_position + push_dir * (min_dist + 0.02))
		_player.global_position = Vector3(pushed.x, _player.global_position.y, pushed.z)


func _init() -> void:
	display_name = "Pharaoh Khafra"
	weapon_reactions = false   # boss có cơ chế riêng
	add_to_group("boss")
	size_class = SizeClass.ELITE
	model_path = "res://assets/models/enemies/desert/pharaoh_khafra/pharaoh_khafra.glb"
	model_scale = 1.3
	model_offset = Vector3.ZERO
	max_hp = stage1_max_hp
	damage = 2
	move_speed = s1_speed_p1
	turn_speed = 8.0
	detect_radius = 65.0
	leash_radius = 70.0
	leash_time = 15.0
	attack_range = 16.0
	windup_time = 0.75 / maxf(combat_tempo_scale, 0.1)
	recover_time = 0.90 / maxf(combat_tempo_scale, 0.1)
	patrol_radius = 0.0
	interruptible = false
	knockback_immune = true
	solid_to_player = false     # boss tự giữ Foxy ngoài thân (PlayerBodyBlocker)
	start_active = false
	sleep_distance = 0.0
	heal_drop_chance = 0.0


func _ready() -> void:
	super._ready()
	_cache_stage_meshes()
	_apply_stage_visuals(1)
	if Engine.is_editor_hint():
		return
	_build_player_blocker()
	_configure_looping_animations()


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		super._exit_tree()
		return
	_cleanup_all_summons()
	super._exit_tree()


func _configure_looping_animations() -> void:
	if anim == null:
		return
	for clip_name in [&"Idle", &"Idle_Stage2", &"Move", &"Move_Stage2", &"Channel_Shield", &"Stun"]:
		if anim.has_animation(clip_name):
			anim.get_animation(clip_name).loop_mode = Animation.LOOP_LINEAR


func _cache_stage_meshes() -> void:
	if model == null:
		return
	_stage1_mesh = model.find_child("Stage1_Bandages", true, false) as MeshInstance3D
	_stage2_mesh = model.find_child("Stage2_SunAscended", true, false) as MeshInstance3D


func _apply_stage_visuals(stage: int) -> void:
	if _stage1_mesh != null:
		_stage1_mesh.visible = (stage == 1)
	if _stage2_mesh != null:
		_stage2_mesh.visible = (stage == 2)

	if _aura_ground_ring != null and _aura_ground_mat != null:
		_aura_ground_ring.visible = active
		if stage == 1:
			_aura_ground_mat.set_shader_parameter("color_core", BOSS_VFX.S1_TURQUOISE)
			_aura_ground_mat.set_shader_parameter("color_edge", BOSS_VFX.S1_SAND_GOLD)
			_aura_ground_mat.set_shader_parameter("alpha_strength", 0.78 if boss_phase >= 2 else 0.44)
			_aura_ground_mat.set_shader_parameter("emission_boost", 1.75 if boss_phase >= 2 else 1.25)
		else:
			var edge_col := BOSS_VFX.S2_CRIMSON if boss_phase >= 2 else BOSS_VFX.S2_SOLAR_PLASMA
			_aura_ground_mat.set_shader_parameter("color_core", BOSS_VFX.S2_SOLAR_CORE)
			_aura_ground_mat.set_shader_parameter("color_edge", edge_col)
			_aura_ground_mat.set_shader_parameter("alpha_strength", 0.92 if boss_phase >= 2 else 0.68)
			_aura_ground_mat.set_shader_parameter("emission_boost", 2.4 if boss_phase >= 2 else 1.9)

	if _ki_aura_mesh != null and _ki_aura_mat != null:
		_ki_aura_mesh.visible = (stage == 2 and active)
		if stage == 2:
			_ki_aura_mat.set_shader_parameter("ki_core_color", BOSS_VFX.S2_SOLAR_CORE)
			_ki_aura_mat.set_shader_parameter("ki_outer_color", BOSS_VFX.S2_CRIMSON if boss_phase >= 2 else BOSS_VFX.S2_SOLAR_PLASMA)
			_ki_aura_mat.set_shader_parameter("alpha_strength", 0.78 if boss_phase >= 2 else 0.56)
			_ki_aura_mat.set_shader_parameter("rise_speed", 4.2 if boss_phase >= 2 else 3.0)

	if _boss_aura != null:
		if stage == 1:
			_boss_aura.visible = (boss_phase >= 2)
			_boss_aura.light_color = Color(0.28, 0.92, 0.82)
			_boss_aura.light_energy = 1.6 if boss_phase >= 2 else 0.0
		else:
			_boss_aura.visible = true
			_boss_aura.light_color = Color(1.0, 0.28, 0.14) if boss_phase >= 2 else Color(1.0, 0.78, 0.22)
			_boss_aura.light_energy = 3.2 if boss_phase >= 2 else 2.2


func body_radius() -> float:
	return 1.62


func body_height() -> float:
	return 4.42


func attack_anim_time() -> float:
	return _skill_done_time


func stun_duration() -> float:
	return shield_stun_duration


func _build_fx() -> void:
	# 1. Vòm Khiên Shader (ultimate_aoe_dome.gdshader) + vòng cổ ngữ mặt đất
	_shield_sphere = MeshInstance3D.new()
	_shield_sphere.name = "PharaohShieldSphere"
	var sph := SphereMesh.new()
	sph.radius = 2.45
	sph.height = 4.90
	sph.radial_segments = 28
	sph.rings = 16
	_shield_sphere.mesh = sph
	_shield_mat = BOSS_VFX.make_dome_material(BOSS_VFX.S1_TURQUOISE, BOSS_VFX.S1_SAND_GOLD, 0.95)
	_shield_sphere.material_override = _shield_mat
	_shield_sphere.position = Vector3(0.0, 2.15, 0.0)
	_shield_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield_sphere.visible = false
	add_child(_shield_sphere)

	_shield_ground_ring = BOSS_VFX.make_ground_ring_mesh(2.9, {
		"color_core": BOSS_VFX.S1_TURQUOISE,
		"color_edge": BOSS_VFX.S1_SAND_GOLD,
		"alpha_strength": 0.95,
		"emission_boost": 2.0,
		"rot_speed": 3.5,
		"ring_radius": 0.88,
		"ring_width": 0.075,
		"swirl_arms": 8.0,
		"swirl_twist": 4.2,
		"inward_scroll": 1.8,
		"inner_mist": 0.40,
		"pulse_repeat": 2.0,
	})
	_shield_ground_ring.position.y = 0.06
	_shield_ground_ring.visible = false
	_shield_ground_mat = _shield_ground_ring.material_override as ShaderMaterial
	add_child(_shield_ground_ring)

	# 2. Dải báo đòn mặt đất dùng shader dòng chảy thay cho hình hộp thô
	_line_telegraph = MeshInstance3D.new()
	_line_telegraph.name = "BossLineTelegraph"
	var lplane := PlaneMesh.new()
	lplane.size = Vector2(1.0, 1.0)
	_line_telegraph.mesh = lplane
	_line_mat = WIND_VFX.create_wind_flow_material({
		"color_core": BOSS_VFX.S1_TURQUOISE,
		"color_edge": Color(1.0, 0.42, 0.14, 1.0),
		"alpha_strength": 1.45,
		"emission_boost": 2.6,
		"scroll_speed": Vector2(0.0, -3.5),
		"noise_scale": Vector2(2.2, 6.0),
		"threshold": 0.08,
		"feather": 0.22,
		"edge_fade_u": Vector2(0.18, 0.18),
		"edge_fade_v": Vector2(0.08, 0.14),
		"flutter_amp": 0.0,
	})
	_line_telegraph.material_override = _line_mat
	_line_telegraph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line_telegraph.visible = false
	add_child(_line_telegraph)

	# 3. Vòng báo đòn AoE mặt đất bằng shader vòng xoáy sắc nét + vòng biên ngoài cố định khớp bán kính sát thương
	_windup_shader_ring = BOSS_VFX.make_ground_ring_mesh(1.0, {
		"color_core": BOSS_VFX.S1_TURQUOISE,
		"color_edge": Color(1.0, 0.34, 0.12, 1.0),
		"alpha_strength": 1.45,
		"emission_boost": 2.8,
		"rot_speed": 4.2,
		"ring_radius": 0.88,
		"ring_width": 0.09,
		"swirl_arms": 6.0,
		"swirl_twist": 3.5,
		"inward_scroll": 2.0,
		"inner_mist": 0.48,
	})
	_windup_shader_ring.position.y = 0.06
	_windup_shader_ring.visible = false
	_windup_ring_mat = _windup_shader_ring.material_override as ShaderMaterial
	add_child(_windup_shader_ring)

	_windup_bound_ring = BOSS_VFX.make_ground_ring_mesh(1.0, {
		"color_core": BOSS_VFX.S1_TURQUOISE,
		"color_edge": Color(1.0, 0.34, 0.12, 1.0),
		"alpha_strength": 1.50,
		"emission_boost": 2.8,
		"rot_speed": -2.4,
		"ring_radius": 0.92,
		"ring_width": 0.06,
		"swirl_arms": 8.0,
		"swirl_twist": 2.0,
		"inward_scroll": 0.0,
		"inner_mist": 0.08,
	})
	_windup_bound_ring.name = "WindupBoundRing"
	_windup_bound_ring.position.y = 0.07
	_windup_bound_ring.visible = false
	_windup_bound_mat = _windup_bound_ring.material_override as ShaderMaterial
	add_child(_windup_bound_ring)

	# 4. Vòng báo Double Nova ngoài (Pha 2B)
	_nova_ring_outer = BOSS_VFX.make_ground_ring_mesh(1.0, {
		"color_core": BOSS_VFX.S2_SOLAR_CORE,
		"color_edge": BOSS_VFX.S2_CRIMSON,
		"alpha_strength": 1.55,
		"emission_boost": 3.0,
		"rot_speed": 5.5,
		"ring_radius": 0.88,
		"ring_width": 0.095,
		"swirl_arms": 8.0,
		"swirl_twist": 2.8,
		"inward_scroll": -2.6,
		"inner_mist": 0.30,
	})
	_nova_ring_outer.name = "OuterNovaRingTelegraph"
	_nova_ring_outer.top_level = true
	_nova_ring_outer.visible = false
	_nova_outer_mat = _nova_ring_outer.material_override as ShaderMaterial
	add_child(_nova_ring_outer)

	# 5. Vòng Hào quang chân & vỏ lửa Ki Mặt Trời cho Boss
	_aura_ground_ring = BOSS_VFX.make_ground_ring_mesh(2.15, {
		"color_core": BOSS_VFX.S1_TURQUOISE,
		"color_edge": BOSS_VFX.S1_SAND_GOLD,
		"alpha_strength": 0.44,
		"emission_boost": 1.35,
		"rot_speed": 1.8,
		"ring_radius": 0.84,
		"ring_width": 0.065,
		"swirl_arms": 6.0,
		"swirl_twist": 3.8,
		"inward_scroll": 1.2,
		"inner_mist": 0.28,
		"pulse_repeat": 1.5,
	})
	_aura_ground_ring.position.y = 0.04
	_aura_ground_ring.visible = false
	_aura_ground_mat = _aura_ground_ring.material_override as ShaderMaterial
	add_child(_aura_ground_ring)

	_ki_aura_mesh = MeshInstance3D.new()
	_ki_aura_mesh.name = "SolarKiAura"
	var kc := CylinderMesh.new()
	kc.top_radius = 1.65
	kc.bottom_radius = 1.15
	kc.height = 3.8
	kc.radial_segments = 24
	kc.rings = 4
	kc.cap_top = false
	kc.cap_bottom = false
	_ki_aura_mesh.mesh = kc
	_ki_aura_mat = BOSS_VFX.make_ki_aura_material(BOSS_VFX.S2_SOLAR_CORE, BOSS_VFX.S2_SOLAR_PLASMA, 0.56, 3.0)
	_ki_aura_mesh.material_override = _ki_aura_mat
	_ki_aura_mesh.position.y = 1.9
	_ki_aura_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ki_aura_mesh.visible = false
	add_child(_ki_aura_mesh)

	_boss_aura = OmniLight3D.new()
	_boss_aura.name = "PharaohAuraLight"
	_boss_aura.position = Vector3(0.0, 2.5, 0.0)
	_boss_aura.light_color = Color(1.0, 0.65, 0.20)
	_boss_aura.light_energy = 0.0
	_boss_aura.omni_range = 9.5
	_boss_aura.visible = false
	add_child(_boss_aura)


# ---------- Khởi tạo / Thức tỉnh / Kết thúc ----------

func set_dormant_in_tomb(tomb_pos: Vector3) -> void:
	_cleanup_all_summons()
	boss_stage = 1
	boss_phase = 1
	_s1_shield_triggered = false
	_s2_shield_triggered = false
	_shield_active = false
	_is_transforming = false
	_outer_nova_ring_pending = false
	_seq_pillars_left = 0
	_seq_waves_left = 0
	_seq_wave_index = 0
	_seq_ring_telegraph_shown = false
	_seq_wave_index = 0
	_seq_ring_telegraph_shown = false
	_supernova_cd_timer = 7.0

	max_hp = stage1_max_hp
	hp = max_hp
	move_speed = s1_speed_p1
	windup_time = 0.75
	recover_time = 0.90
	damage = s1_slam_damage

	global_position = tomb_pos
	home = arena_center
	face(front_dir)
	_facing = _target_facing
	if visual != null:
		visual.rotation.y = _facing
	_cache_stage_meshes()
	_apply_stage_visuals(1)
	set_active(false)
	boss_active_changed.emit(false)


func awaken_visual_step(emerge_pos: Vector3, step_out_pos: Vector3, time_scale: float = 1.0) -> void:
	cinematic_time_scale = time_scale
	var ts := maxf(time_scale, 0.02)
	collision_layer = 0
	if _hurt_area != null:
		_hurt_area.collision_layer = 0
	set_physics_process(false)
	active = false
	visible = true
	if _bar != null:
		_bar.visible = false

	_cache_stage_meshes()
	_apply_stage_visuals(1)
	global_position = emerge_pos
	home = step_out_pos
	face(front_dir)
	_facing = _target_facing
	if visual != null:
		visual.rotation.y = _facing
		visual.scale = Vector3.ONE * 0.78
	if anim != null and anim.has_animation(&"Alert"):
		anim.speed_scale = 1.0 / maxf(ts, 0.15)
		anim.play(&"Alert", 0.08)

	var rise_pos := emerge_pos + Vector3(0.0, 1.35, 0.0)
	var tw := create_tween()
	tw.tween_property(self, "global_position", rise_pos, 0.52 * ts).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if visual != null:
		tw.parallel().tween_property(visual, "scale", Vector3.ONE, 0.45 * ts).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if anim != null and anim.has_animation(&"Move"):
			anim.play(&"Move", 0.08)
	)
	tw.tween_property(self, "global_position", step_out_pos, 0.85 * ts).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if not is_inside_tree():
		return
	if anim != null and anim.has_animation(&"Alert"):
		anim.speed_scale = 1.0
		anim.play(&"Alert", 0.08)
	if get_parent() != null:
		BOSS_VFX.spawn_blink_vortex(get_parent(), step_out_pos, false)
	shake_camera(0.18)


func begin_combat() -> void:
	home = arena_center
	set_active(true)
	_ensure_player_collision_exception()
	if _bar != null:
		_bar.visible = false
	_apply_stage_visuals(boss_stage)
	_player = _find_player()
	_current_skill = _pick_next_skill()
	_set_state(State.CHASE)
	boss_active_changed.emit(true)
	_emit_hp_changed()
	stage_changed.emit(boss_stage, max_hp)
	phase_changed.emit(boss_stage, boss_phase)
	Sfx.play_3d(&"roar_pharaoh", global_position, 0.0, 0.04, 1.0)


func _update_bar() -> void:
	super._update_bar()
	if _bar != null:
		_bar.visible = false


## Phát đồng thời tín hiệu HP cũ và tín hiệu hợp đồng HudContract cho GameHud.
func _emit_hp_changed() -> void:
	hp_changed.emit(hp, max_hp)
	boss_health_changed.emit(hp, max_hp)


## Phát tín hiệu trạng thái khiên để controller cập nhật trực tiếp lên GameHud (ADR 0003).
func _emit_shield_state(active_flag: bool, prompt_text: String, progress: int, required: int) -> void:
	shield_state_changed.emit(active_flag, ENDLESS_HOOKS.boss_prompt(prompt_text), progress, required)


# ---------- Vòng xử lý, Khiên & Quang Pháo Mặt Trời 360° ----------

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return

	_ensure_player_collision_exception()
	_knock = Vector3.ZERO

	if boss_stage == 2 and not _supernova_active and not _shield_active and not _is_transforming:
		_supernova_cd_timer = maxf(0.0, _supernova_cd_timer - delta)

	_tick_outer_nova(delta)

	if _is_transforming:
		velocity = Vector3.ZERO
		if _flash > 0.0:
			_flash_update(delta)
		return

	if _shield_active:
		_process_shield(delta)
		return

	if _supernova_active:
		_process_supernova(delta)
		return

	super._physics_process(delta)
	_clamp_self_in_arena()
	_keep_player_outside_body()


func _clamp_arena(pos: Vector3) -> Vector3:
	return Vector3(
		clampf(pos.x, arena_min.x, arena_max.x),
		pos.y,
		clampf(pos.z, arena_min.y, arena_max.y)
	)


func _clamp_self_in_arena() -> void:
	if global_position.x < arena_min.x or global_position.x > arena_max.x or global_position.z < arena_min.y or global_position.z > arena_max.y:
		global_position = _clamp_arena(global_position)


func _process_shield(delta: float) -> void:
	_player = _find_player()
	_flash_update(delta)
	_prune_arrays()

	var to_center := Vector3(arena_center.x - global_position.x, 0.0, arena_center.z - global_position.z)
	if to_center.length() > 0.55:
		var spd := 6.5 if boss_stage == 2 else 5.0
		var v := to_center.normalized() * spd
		velocity.x = v.x
		velocity.z = v.z
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	_clamp_self_in_arena()
	_keep_player_outside_body()

	if _player != null:
		face(_to_player())
	_update_facing(delta)

	if _shield_sphere != null:
		_shield_sphere.visible = true
		var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.045
		_shield_sphere.scale = Vector3.ONE * pulse
		_shield_sphere.rotation.y += delta * 1.2
	if _shield_ground_ring != null:
		_shield_ground_ring.visible = true

	if anim != null and anim.has_animation(&"Channel_Shield") and anim.current_animation != &"Channel_Shield":
		anim.speed_scale = 1.0
		anim.play(&"Channel_Shield", 0.12)

	if boss_stage == 1:
		_prune_arrays()
		var alive_pillars := _active_pillars.size()
		if alive_pillars > 0:
			var cap := stage1_max_hp * s1_heal_cap_ratio
			if hp < cap:
				hp = minf(cap, hp + s1_pillar_heal_per_sec * float(alive_pillars) * delta)
				_emit_hp_changed()
				_heal_vfx_timer -= delta
				if _heal_vfx_timer <= 0.0:
					_heal_vfx_timer = 0.18
					var host_fx: Node = get_parent() if get_parent() != null else self
					BOSS_VFX.spawn_boss_heal_mote(host_fx, global_position)
				if _shield_mat != null:
					var heal_pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.010)
					_shield_mat.set_shader_parameter("rim_color", BOSS_VFX.S1_TURQUOISE.lerp(BOSS_VFX.S1_HEAL_EMERALD, heal_pulse))
					_shield_mat.set_shader_parameter("band_color", BOSS_VFX.S1_SAND_GOLD)
			if hp >= stage1_max_hp - 0.01:
				_on_stage1_healed_to_full()
				return
			_minion_reinforce_timer -= delta
			if _minion_reinforce_timer <= 0.0:
				_minion_reinforce_timer = s1_minion_reinforce_interval
				if get_active_minion_count() < s1_max_active_minions:
					var anchor_pillar := _active_pillars[_minion_spawn_seq % alive_pillars]
					var kind_next: int = TOMB_MINION_SCRIPT.MinionKind.SCORPION if (_minion_spawn_seq % 3 == 2) else TOMB_MINION_SCRIPT.MinionKind.SCARAB
					_minion_spawn_seq += 1
					if is_instance_valid(anchor_pillar):
						_spawn_shield_minion(anchor_pillar.global_position, kind_next)
	elif boss_stage == 2:
		_orb_spawn_timer -= delta
		if _orb_spawn_timer <= 0.0:
			_orb_spawn_timer = s2_orb_spawn_interval
			var unreflected := 0
			for orb in _active_orbs:
				if is_instance_valid(orb) and not bool(orb.get("reflected")):
					unreflected += 1
			if unreflected < 3:
				_spawn_solar_orb()


## Kích hoạt Quang Pháo Mặt Trời 360° (từ trung tâm, 5s vận chiêu -> 2.2s nổ bức xạ toàn phòng)
func trigger_solar_supernova() -> void:
	if _supernova_active or _shield_active or _is_transforming or state == State.DEAD:
		return
	_cancel_active_attacks()
	_release_token()
	set_tint(Color.WHITE, 0.0)
	_supernova_active = true
	_supernova_blasting = false
	_supernova_timer = maxf(s2_supernova_charge_time, 0.1)
	_supernova_hit_tick = 0.0
	_supernova_notify_tick = 0.0
	velocity = Vector3.ZERO

	var host: Node = get_parent() if get_parent() != null else self
	if global_position.distance_to(arena_center) > 1.2:
		BOSS_VFX.spawn_blink_vortex(host, global_position, true)
	global_position = arena_center
	BOSS_VFX.spawn_blink_vortex(host, arena_center, true)
	face(front_dir)
	_facing = _target_facing
	if visual != null:
		visual.rotation.y = _facing

	_build_supernova_charge_fx()
	# tiếng tụ dài ~5 s: kéo cho khớp thời gian tụ đang đặt
	ENEMY_SFX.act(self, ENEMY_SFX.SUPERNOVA, clampf(5.0 / _supernova_timer, 0.7, 1.6), 0.0)
	supernova_state_changed.emit(true, _supernova_timer, false)
	get_tree().call_group("hud", "flash_message", "KHAFRA TỤ QUANG PHÁO MẶT TRỜI 360°! Chạy nấp sau 1 trong 4 Trụ góc (Tây Bắc / Tây Nam / Đông Bắc / Đông Nam)!", 3.5)


func _build_supernova_charge_fx() -> void:
	_cleanup_supernova_fx()
	var host: Node = get_parent() if get_parent() != null else self
	_supernova_root = Node3D.new()
	_supernova_root.name = "SolarSupernovaVFX"
	host.add_child(_supernova_root)
	_supernova_root.global_position = arena_center

	# 1. Quả cầu Mặt Trời khổng lồ tụ lực trên cao (explosion_fireball.gdshader)
	_supernova_core = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 24
	sm.rings = 14
	_supernova_core.mesh = sm
	_supernova_core.position = Vector3(0.0, 4.4, 0.0)
	_supernova_core.scale = Vector3.ONE * 0.45
	_supernova_core_mat = BOSS_VFX.make_fireball_material(BOSS_VFX.S2_SOLAR_CORE, BOSS_VFX.S2_SOLAR_PLASMA, BOSS_VFX.S2_CRIMSON, 0.05, 4.2)
	_supernova_core.material_override = _supernova_core_mat
	_supernova_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_supernova_root.add_child(_supernova_core)

	# 2. Cột Ki tụ lực thẳng đứng
	var ki_cyl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.8
	cm.bottom_radius = 1.8
	cm.height = 7.0
	cm.radial_segments = 24
	cm.cap_top = false
	cm.cap_bottom = false
	ki_cyl.mesh = cm
	_supernova_ki_mat = BOSS_VFX.make_ki_aura_material(BOSS_VFX.S2_SOLAR_CORE, BOSS_VFX.S2_SOLAR_PLASMA, 0.78, 4.2)
	ki_cyl.material_override = _supernova_ki_mat
	ki_cyl.position = Vector3(0.0, 3.5, 0.0)
	ki_cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_supernova_root.add_child(ki_cyl)

	# 3. Vòng xoáy tụ năng lượng mặt sàn tại tâm Boss
	_supernova_charge_ring = BOSS_VFX.make_ground_ring_mesh(4.8, {
		"color_core": BOSS_VFX.S2_SOLAR_CORE,
		"color_edge": BOSS_VFX.S2_CRIMSON,
		"alpha_strength": 0.95,
		"emission_boost": 2.4,
		"rot_speed": 4.8,
		"ring_radius": 0.88,
		"ring_width": 0.07,
		"swirl_arms": 10.0,
		"swirl_twist": 5.5,
		"inward_scroll": 3.0,
		"inner_mist": 0.42,
		"pulse_repeat": 2.5,
	})
	_supernova_charge_ring.position = Vector3(0.0, 0.09, 0.0)
	_supernova_root.add_child(_supernova_charge_ring)

	# 4. Vùng cảnh báo đỏ 360° lan dần từ tâm ra kín phòng trong 5s (bị 4 cột góc chặn tự nhiên)
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	var excl: Array[RID] = [get_rid()]
	if _player is CollisionObject3D:
		excl.append((_player as CollisionObject3D).get_rid())
	var parent_scene := get_parent()
	if parent_scene != null and parent_scene.get_parent() != null:
		var seal := parent_scene.get_parent().get_node_or_null("Architecture/TombSealWall") as CollisionObject3D
		if seal != null:
			excl.append(seal.get_rid())
	_supernova_vis = BOSS_VFX.sample_supernova_visibility(space, arena_center, 35.0, 480, excl)

	_supernova_warning_mi = BOSS_VFX.build_supernova_warning_mesh(_supernova_vis)
	_supernova_warning_mi.position = Vector3.ZERO
	_supernova_warning_mat = _supernova_warning_mi.material_override as ShaderMaterial
	_supernova_root.add_child(_supernova_warning_mi)


func _process_supernova(delta: float) -> void:
	_player = _find_player()
	_flash_update(delta)
	_supernova_timer = maxf(0.0, _supernova_timer - delta)

	if not _supernova_blasting:
		# Vận chiêu 5s + lan rộng vùng cảnh báo đỏ từ 0% -> 100%
		var total_c := maxf(s2_supernova_charge_time, 0.1)
		var u := clampf(1.0 - (_supernova_timer / total_c), 0.0, 1.0)
		if body_pivot != null:
			body_pivot.position.y = lerpf(0.0, 0.85, clampf(u * 2.5, 0.0, 1.0))
		if _supernova_core != null:
			_supernova_core.scale = Vector3.ONE * lerpf(0.45, 2.35, u)
			_supernova_core.rotate_y(delta * 2.5)
		if _supernova_warning_mat != null:
			_supernova_warning_mat.set_shader_parameter("expand_radius", lerpf(0.02, 1.03, u))
		if anim != null and anim.has_animation(&"Channel_Shield") and anim.current_animation != &"Channel_Shield":
			anim.speed_scale = 1.0
			anim.play(&"Channel_Shield", 0.10)

		_supernova_notify_tick -= delta
		if _supernova_notify_tick <= 0.0:
			_supernova_notify_tick = 0.08
			supernova_state_changed.emit(true, _supernova_timer, false)

		if _supernova_timer <= 0.0:
			_start_supernova_blast()
	else:
		# Đang bùng nổ bức xạ 360° (2.2s)
		_supernova_hit_tick -= delta
		if _supernova_hit_tick <= 0.0:
			_supernova_hit_tick = 0.18
			if not _is_player_covered_by_pillar():
				_deal_supernova_lethal_damage()

		if _supernova_timer <= 0.0:
			_finish_supernova()


func _start_supernova_blast() -> void:
	_supernova_blasting = true
	_supernova_timer = maxf(s2_supernova_blast_duration, 0.1)
	_supernova_hit_tick = 0.0
	_supernova_endless_hit = false
	supernova_state_changed.emit(true, 0.0, true)
	Sfx.play_3d(&"ult_big_explosion", global_position, 1.5, 0.03)

	if anim != null and anim.has_animation(&"Attack_Sweep"):
		anim.speed_scale = 1.0
		anim.play(&"Attack_Sweep", 0.06)

	_spawn_supernova_blast_vfx()
	shake_camera(0.32)

	if not _is_player_covered_by_pillar():
		_deal_supernova_lethal_damage()


func _spawn_supernova_blast_vfx() -> void:
	if _supernova_root == null or not is_instance_valid(_supernova_root):
		return

	if _supernova_warning_mi != null and is_instance_valid(_supernova_warning_mi):
		_supernova_warning_mi.visible = false
	if _supernova_charge_ring != null and is_instance_valid(_supernova_charge_ring):
		_supernova_charge_ring.visible = false

	# 1. Đèn chớp rọi rực mặt trời (bật bóng đổ thật sau các cột góc)
	var bl := OmniLight3D.new()
	bl.position = Vector3(0.0, 2.8, 0.0)
	bl.light_color = Color(1.0, 0.80, 0.32)
	bl.light_energy = 4.2
	bl.omni_range = 36.0
	bl.shadow_enabled = true
	_supernova_root.add_child(bl)

	# 2. Khối / Khung Ánh Sáng 360° đặc liền mạch cao 4.6m (không có kẽ hở giữa các tia!)
	if _supernova_vis.is_empty():
		var space := get_world_3d().direct_space_state if is_inside_tree() else null
		_supernova_vis = BOSS_VFX.sample_supernova_visibility(space, arena_center, 35.0, 480, [get_rid()])

	_supernova_volume_mi = BOSS_VFX.build_supernova_light_volume(_supernova_vis, 4.6)
	_supernova_volume_mat = _supernova_volume_mi.material_override as ShaderMaterial
	_supernova_volume_mi.scale = Vector3(0.08, 0.65, 0.08)
	_supernova_root.add_child(_supernova_volume_mi)

	var vtw := _supernova_volume_mi.create_tween()
	vtw.tween_property(_supernova_volume_mi, "scale", Vector3.ONE, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	vtw.tween_interval(maxf(s2_supernova_blast_duration - 0.40, 0.08))
	if _supernova_volume_mat != null:
		vtw.tween_method(func(a: float) -> void:
			if is_instance_valid(_supernova_volume_mat):
				_supernova_volume_mat.set_shader_parameter("fade_alpha", a)
		, 1.0, 0.0, 0.24)

	# 3. Các đốm lửa plasma tóe sáng dọc mặt trước của các cột đón sáng
	var hit_pillar: Array = _supernova_vis.get("hit_pillar", [])
	var hit_positions: PackedVector3Array = _supernova_vis.get("hit_positions", PackedVector3Array())
	var last_flare_idx := -99
	for i in range(hit_pillar.size()):
		if bool(hit_pillar[i]) and (i - last_flare_idx) >= 8:
			last_flare_idx = i
			var flare := MeshInstance3D.new()
			var fsm := SphereMesh.new()
			fsm.radius = 0.44
			fsm.height = 0.88
			fsm.radial_segments = 12
			fsm.rings = 8
			flare.mesh = fsm
			flare.material_override = BOSS_VFX.make_fireball_material(BOSS_VFX.S2_SOLAR_CORE, BOSS_VFX.S2_SOLAR_PLASMA, BOSS_VFX.S2_CRIMSON, 0.12, float(i))
			flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_supernova_root.add_child(flare)
			flare.global_position = hit_positions[i] + Vector3(0.0, 0.45, 0.0)


func _is_player_covered_by_pillar() -> bool:
	if _player == null or not is_instance_valid(_player) or not is_inside_tree():
		return true
	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	var from := arena_center + Vector3(0.0, 1.35, 0.0)
	var to := _player.global_position + Vector3(0.0, 1.0, 0.0)
	var ex: Array[RID] = [get_rid()]
	if _player is CollisionObject3D:
		ex.append((_player as CollisionObject3D).get_rid())
	return BOSS_VFX.supernova_ray(space, from, to, ex).cover


func _deal_supernova_lethal_damage() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var h := _player.get_node_or_null("Health")
	if ENDLESS_HOOKS.is_active():
		# Endless: 85% Max HP, một lần duy nhất mỗi đợt nổ (không bào chết liên tiếp mỗi 0,18 s)
		# đang bất tử thoáng qua thì chưa tính: hết bất tử mà vẫn đứng trống là trúng
		if _supernova_endless_hit or h == null or int(h.get("hp")) <= 0 or bool(h.call("is_immune")):
			return
		_supernova_endless_hit = true
		h.damage(ceili(float(h.get("max_hp")) * ENDLESS_SUPERNOVA_RATIO), arena_center)
		return
	if not s2_supernova_instant_kill:
		hurt_player(s2_supernova_damage)
		return
	if h != null and int(h.get("hp")) <= 0:
		return
	if h != null:
		# Gây chết ngay lập tức, bỏ qua khoảng miễn nhiễm i-frame thông thường
		if h.has_method("damage"):
			h.set("invulnerable", false)
			h.damage(maxi(s2_supernova_damage, 999), arena_center)
		if int(h.get("hp")) > 0:
			h.set("hp", 0)
			h.changed.emit(0, int(h.get("max_hp")))
			if h.has_signal("died"):
				h.died.emit()
	else:
		hurt_player(999)


func _finish_supernova() -> void:
	_supernova_active = false
	_supernova_blasting = false
	_supernova_cd_timer = s2_supernova_cooldown
	_cleanup_supernova_fx()
	if body_pivot != null:
		body_pivot.position.y = 0.0
	supernova_state_changed.emit(false, 0.0, false)
	_current_skill = _pick_next_skill()
	_set_state(State.RECOVER)


func _cleanup_supernova_fx() -> void:
	_supernova_core = null
	_supernova_core_mat = null
	_supernova_ki_mat = null
	_supernova_charge_ring = null
	_supernova_warning_mi = null
	_supernova_warning_mat = null
	_supernova_volume_mi = null
	_supernova_volume_mat = null
	_supernova_vis.clear()
	if _supernova_root != null and is_instance_valid(_supernova_root):
		_supernova_root.queue_free()
	_supernova_root = null


func is_supernova_active() -> bool:
	return _supernova_active


# ---------- Chọn mục tiêu & Đuổi ----------

func _desired_skill_range() -> float:
	match _current_skill:
		BossSkill.S1_SLAM:
			return 4.2
		BossSkill.S1_LUNGE:
			return 10.5
		BossSkill.S2_BLINK_NOVA, BossSkill.S2_SOLAR_SUPERNOVA:
			return 28.0
		_:
			return 15.0


func _do_chase(_delta: float) -> Vector3:
	if _player == null:
		return Vector3.ZERO
	if boss_stage == 2 and _supernova_cd_timer <= 0.0:
		trigger_solar_supernova()
		return Vector3.ZERO
	var to := _to_player()
	var dist := to.length()
	face(to)
	if dist <= _desired_skill_range() and _can_start_attack():
		if _current_skill == BossSkill.S2_SOLAR_SUPERNOVA:
			trigger_solar_supernova()
			return Vector3.ZERO
		if _take_token():
			_set_state(State.WINDUP)
			_windup_start()
			return Vector3.ZERO
	if dist > 0.2:
		return to.normalized() * move_speed
	return Vector3.ZERO


func _do_return(_delta: float) -> Vector3:
	if _player != null:
		_set_state(State.CHASE)
	return Vector3.ZERO


# ---------- Nhận đòn & Chuyển Phase / Stage ----------

func take_hit(amount: float, hit_dir: Vector3) -> void:
	if state == State.DEAD or not active or _is_transforming:
		return
	if _shield_active:
		ENEMY_SFX.hit(self, true)
		if _shield_sphere != null:
			_shield_sphere.scale = Vector3.ONE * 1.12
		flash(Color(1.0, 0.88, 0.35), 0.10)
		if get_parent() != null:
			BOSS_VFX.spawn_spark_burst(get_parent(), global_position + Vector3(0.0, 2.0, 0.0), BOSS_VFX.S1_SAND_GOLD, BOSS_VFX.S1_TURQUOISE, 6, 1.8, 2.0, 0.30)
		return

	hp = maxf(0.0, hp - maxf(amount, 0.0))
	ENEMY_SFX.hit(self)
	flash(Color.WHITE, 0.10)
	_freeze = 0.04
	shake_camera(0.08)
	_burst(Color(1.0, 0.90, 0.55) if boss_stage == 2 else Color(0.25, 0.92, 0.82), 6)
	_emit_hp_changed()

	if boss_stage == 1:
		if hp <= 0.0:
			_start_stage2_transformation()
			return
		if not _s1_shield_triggered and hp <= max_hp * 0.5:
			_start_stage1_shield_event()
			return
	else:
		if hp <= 0.0:
			_cleanup_all_summons()
			_emit_shield_state(false, "", 0, 0)
			boss_active_changed.emit(false)
			_die(hit_dir)
			return
		if not _s2_shield_triggered and hp <= max_hp * 0.5:
			_start_stage2_shield_event()
			return

	if not _supernova_active and state not in [State.WINDUP, State.ATTACK, State.STUN]:
		play_once(&"Hurt", 0.25)


func _cancel_active_attacks() -> void:
	if _ring != null:
		_ring.visible = false
	if _windup_shader_ring != null:
		_windup_shader_ring.visible = false
	if _windup_bound_ring != null:
		_windup_bound_ring.visible = false
	_hide_line_telegraph()
	if _nova_ring_outer != null:
		_nova_ring_outer.visible = false
	_outer_nova_ring_pending = false
	_seq_pillars_left = 0
	_seq_waves_left = 0
	_seq_wave_index = 0
	_seq_ring_telegraph_shown = false


func _start_stage1_shield_event() -> void:
	_s1_shield_triggered = true
	_shield_active = true
	_heal_vfx_timer = 0.0
	_cancel_active_attacks()
	_release_token()
	set_tint(Color.WHITE, 0.0)
	if _shield_sphere != null:
		_shield_sphere.visible = true
	if _shield_mat != null:
		_shield_mat.set_shader_parameter("rim_color", BOSS_VFX.S1_TURQUOISE)
		_shield_mat.set_shader_parameter("band_color", BOSS_VFX.S1_SAND_GOLD)
	if _shield_ground_ring != null:
		_shield_ground_ring.visible = true
	if _shield_ground_mat != null:
		_shield_ground_mat.set_shader_parameter("color_core", BOSS_VFX.S1_TURQUOISE)
		_shield_ground_mat.set_shader_parameter("color_edge", BOSS_VFX.S1_SAND_GOLD)

	_minion_reinforce_timer = s1_minion_reinforce_interval
	_minion_spawn_seq = 0
	_prune_arrays()
	if _active_pillars.is_empty():
		_spawn_healing_pillars()
	else:
		for p in _active_pillars:
			if is_instance_valid(p):
				if p.has_method("set_attackable"):
					p.call("set_attackable", true)
				_spawn_shield_minion(p.global_position, TOMB_MINION_SCRIPT.MinionKind.SCARAB)
	var total := maxi(s1_pillar_count, _active_pillars.size())
	var remaining := _active_pillars.size()
	var cleared := maxi(total - remaining, 0)
	var msg := "Dùng QUẠT thổi tan %d Trụ Hồi Máu & dọn quái Lăng Mộ! (%d/%d)" % [remaining, cleared, total]
	_emit_shield_state(true, msg, cleared, total)
	get_tree().call_group("hud", "flash_message", ENDLESS_HOOKS.boss_prompt("Pharaoh Khafra bật Khiên Cát & triệu hồi lính hộ vệ! Dùng QUẠT thổi tan %d Trụ Hồi Máu!" % remaining), 3.8)


func _on_stage1_healed_to_full() -> void:
	_shield_active = false
	_s1_shield_triggered = false
	if _shield_sphere != null:
		_shield_sphere.visible = false
	if _shield_ground_ring != null:
		_shield_ground_ring.visible = false
	_banish_shield_minions()
	_saved_s1_pillar_states.clear()
	for p in _active_pillars:
		if not is_instance_valid(p):
			continue
		var is_dispersed_pillar := bool(p.get("is_dispersed"))
		var hits_left := int(p.call("get_wind_hits_left")) if p.has_method("get_wind_hits_left") else s1_pillar_wind_hits
		if not is_dispersed_pillar and hits_left > 0:
			_saved_s1_pillar_states.append({
				"spot_index": int(p.get_meta("spot_index", -1)),
				"pos": p.global_position,
				"hits_left": hits_left,
			})
		if p.has_method("vanish_into_sand"):
			p.call("vanish_into_sand")
		else:
			p.queue_free()
	_active_pillars.clear()
	_emit_shield_state(false, "", 0, 0)
	_current_skill = _pick_next_skill()
	_set_state(State.CHASE)
	get_tree().call_group("hud", "flash_message", "Pharaoh Khafra đã hồi đầy máu! Các Trụ Cát tạm tan biến cho đến pha hồi tiếp theo!", 3.5)


func _instantiate_healing_pillar(spot_index: int, pos: Vector3, hits_left: int, parent: Node) -> StaticBody3D:
	var p := TOMB_PILLAR_SCENE.instantiate() as StaticBody3D
	p.name = "TombHealingPillar_%d" % spot_index
	p.set_meta("spot_index", spot_index)
	p.set("boss_ref", self)
	p.set("wind_hits_required", s1_pillar_wind_hits)
	parent.add_child(p)
	p.global_position = pos
	if hits_left > 0 and p.has_method("configure_initial_hits"):
		p.call("configure_initial_hits", hits_left)
	p.connect("dispersed", func(pillar: TombHealingPillar) -> void:
		_on_healing_pillar_dispersed(pillar)
		if not _shield_active:
			_banish_shield_minions()
	)
	_active_pillars.append(p)
	return p


func _spawn_healing_pillars() -> void:
	var spots := [
		arena_center + Vector3(-7.5, 0.0, -13.0),
		arena_center + Vector3(-7.5, 0.0, 13.0),
		arena_center + Vector3(12.0, 0.0, 0.0),
	]
	var guard_kinds := [
		TOMB_MINION_SCRIPT.MinionKind.SCARAB,
		TOMB_MINION_SCRIPT.MinionKind.SCARAB,
		TOMB_MINION_SCRIPT.MinionKind.SCORPION,
	]
	var parent: Node = get_parent() if get_parent() != null else self
	if not _saved_s1_pillar_states.is_empty():
		for i in range(_saved_s1_pillar_states.size()):
			var entry: Dictionary = _saved_s1_pillar_states[i]
			var spot_idx := int(entry.get("spot_index", i))
			var pos: Vector3 = entry.get("pos", spots[i % spots.size()])
			var hits_left := int(entry.get("hits_left", s1_pillar_wind_hits))
			_instantiate_healing_pillar(spot_idx, pos, hits_left, parent)
			_spawn_shield_minion(pos, guard_kinds[maxi(spot_idx, 0) % guard_kinds.size()])
		_saved_s1_pillar_states.clear()
		return
	var count := mini(s1_pillar_count, spots.size())
	for i in range(count):
		_instantiate_healing_pillar(i, spots[i], s1_pillar_wind_hits, parent)
		_spawn_shield_minion(spots[i], guard_kinds[i % guard_kinds.size()])


func _spawn_shield_minion(pillar_pos: Vector3, kind: int) -> Node3D:
	var parent: Node = get_parent() if get_parent() != null else self
	var m := TOMB_MINION_SCRIPT.new() as ForestEnemy
	m.name = "TombMinion_%s_%d" % ["Scorpion" if kind == TOMB_MINION_SCRIPT.MinionKind.SCORPION else "Scarab", _rng.randi_range(100, 9999)]
	m.call("configure_kind", kind)
	parent.add_child(m)
	var inward := Vector3(arena_center.x - pillar_pos.x, 0.0, arena_center.z - pillar_pos.z)
	inward = inward.normalized() if inward.length_squared() > 0.001 else Vector3.LEFT
	var tangent := Vector3(-inward.z, 0.0, inward.x) * _rng.randf_range(-1.1, 1.1)
	var clamped := _clamp_arena(Vector3(pillar_pos.x, 0.0, pillar_pos.z) + inward * 2.2 + tangent)
	m.global_position = Vector3(clamped.x, 0.05, clamped.z)
	BOSS_VFX.spawn_spark_burst(
		parent,
		m.global_position + Vector3(0.0, 0.7, 0.0),
		BOSS_VFX.S1_TURQUOISE,
		BOSS_VFX.S1_SAND_GOLD,
		8,
		2.0,
		2.6,
		0.36
	)
	_active_minions.append(m)
	return m


func _banish_shield_minions() -> void:
	for m in _active_minions:
		if is_instance_valid(m):
			if m.has_method("banish_in_sand"):
				m.call("banish_in_sand")
			else:
				m.queue_free()
	_active_minions.clear()


func _on_healing_pillar_dispersed(pillar: Node3D) -> void:
	_active_pillars.erase(pillar)
	_prune_arrays()
	if not _shield_active or boss_stage != 1:
		return
	var total := maxi(s1_pillar_count, 1)
	var cleared := total - _active_pillars.size()
	if _active_pillars.size() > 0:
		var msg := "Dùng QUẠT thổi tan %d Trụ Hồi Máu (%d/%d)" % [total, cleared, total]
		_emit_shield_state(true, msg, cleared, total)
	else:
		_break_shield_and_advance_phase(1)


func _start_stage2_shield_event() -> void:
	if _supernova_active:
		_supernova_active = false
		_supernova_blasting = false
		_cleanup_supernova_fx()
		if body_pivot != null:
			body_pivot.position.y = 0.0
		supernova_state_changed.emit(false, 0.0, false)

	_s2_shield_triggered = true
	_shield_active = true
	_reflected_orb_hits = 0
	_orb_spawn_timer = s2_orb_spawn_interval
	_cancel_active_attacks()
	_release_token()
	set_tint(Color.WHITE, 0.0)
	if _shield_sphere != null:
		_shield_sphere.visible = true
	if _shield_mat != null:
		_shield_mat.set_shader_parameter("rim_color", BOSS_VFX.S2_SOLAR_PLASMA)
		_shield_mat.set_shader_parameter("band_color", BOSS_VFX.S2_SOLAR_CORE)
	if _shield_ground_ring != null:
		_shield_ground_ring.visible = true
	if _shield_ground_mat != null:
		_shield_ground_mat.set_shader_parameter("color_core", BOSS_VFX.S2_SOLAR_CORE)
		_shield_ground_mat.set_shader_parameter("color_edge", BOSS_VFX.S2_SOLAR_PLASMA)

	_spawn_solar_orb()
	var msg := "Dùng QUẠT phản lại Cầu Cát Mặt Trời vào Boss (0/%d)" % s2_reflected_orbs_required
	_emit_shield_state(true, msg, 0, s2_reflected_orbs_required)
	get_tree().call_group("hud", "flash_message", ENDLESS_HOOKS.boss_prompt("Thần Mặt Trời bật Khiên Nắng Chói! Dùng QUẠT phản Cầu Cát vào Boss!"), 3.5)


func spawn_solar_orb() -> Node3D:
	return _spawn_solar_orb()


func _spawn_solar_orb() -> Node3D:
	var parent: Node = get_parent() if get_parent() != null else self
	var orb := SOLAR_ORB_SCRIPT.new() as Area3D
	orb.name = "SolarSandOrb_%d" % _rng.randi_range(100, 9999)
	var offset_ang := _rng.randf_range(-0.9, 0.9)
	var dir := forward().rotated(Vector3.UP, offset_ang)
	var spawn_p := _clamp_arena(global_position + dir * 2.8)
	orb.set("target_boss", self)
	parent.add_child(orb)
	orb.global_position = Vector3(spawn_p.x, 1.45, spawn_p.z)
	_active_orbs.append(orb)
	return orb


func on_reflected_orb_hit() -> void:
	if not _shield_active or boss_stage != 2:
		return
	_reflected_orb_hits += 1
	flash(Color(0.30, 0.96, 1.0), 0.18)
	shake_camera(0.14)
	if get_parent() != null:
		BOSS_VFX.spawn_spark_burst(get_parent(), global_position + Vector3(0.0, 2.0, 0.0), BOSS_VFX.REFLECT_CYAN, Color.WHITE, 14, 2.5, 3.0, 0.40)
	if _reflected_orb_hits < s2_reflected_orbs_required:
		var msg := "Dùng QUẠT phản lại Cầu Cát Mặt Trời vào Boss (%d/%d)" % [_reflected_orb_hits, s2_reflected_orbs_required]
		_emit_shield_state(true, msg, _reflected_orb_hits, s2_reflected_orbs_required)
	else:
		_break_shield_and_advance_phase(2)


func _break_shield_and_advance_phase(stage_num: int) -> void:
	_shield_active = false
	if _shield_sphere != null:
		_shield_sphere.visible = false
	if _shield_ground_ring != null:
		_shield_ground_ring.visible = false
	_cleanup_all_summons()
	_emit_shield_state(false, "", 0, 0)

	hp = maxf(1.0, hp - shield_break_damage)
	_emit_hp_changed()

	var tempo := maxf(combat_tempo_scale, 0.1)
	boss_phase = 2
	if stage_num == 1:
		move_speed = s1_speed_p2
		recover_time = 0.72 / tempo
		windup_time = 0.65 / tempo
		damage = s1_lunge_damage
	else:
		move_speed = s2_speed_p2
		recover_time = 0.54 / tempo
		windup_time = 0.54 / tempo
		damage = s2_nova_damage

	_apply_stage_visuals(boss_stage)
	phase_changed.emit(boss_stage, boss_phase)
	if get_parent() != null:
		BOSS_VFX.spawn_slam_or_nova_impact(get_parent(), global_position, 4.2, stage_num == 2, false)
	Sfx.play_3d(&"armor_break", global_position, 1.0, 0.04)
	shake_camera(0.24)
	flash(Color(0.55, 0.96, 1.0), 0.28)
	_set_state(State.STUN)
	if anim != null and anim.has_animation(&"Stun"):
		anim.speed_scale = 1.0
		anim.play(&"Stun", 0.08)

	var phase_msg := "Khiên Cát vỡ tan! Pharaoh Khafra rơi vào Lời Nguyền Lăng Mộ!" if stage_num == 1 else "Khiên Mặt Trời vỡ nát! Khafra hóa Cuồng Nộ Thần Mặt Trời!"
	get_tree().call_group("hud", "flash_message", phase_msg, 3.0)


func _start_stage2_transformation() -> void:
	if _is_transforming or boss_stage == 2:
		return
	_is_transforming = true
	_shield_active = false
	if _shield_sphere != null:
		_shield_sphere.visible = false
	if _shield_ground_ring != null:
		_shield_ground_ring.visible = false
	_cancel_active_attacks()
	_cleanup_all_summons()
	_release_token()
	_emit_shield_state(false, "", 0, 0)

	_player = _find_player()
	if _player != null:
		var push := _player.global_position - global_position
		push.y = 0.0
		if push.length() < 5.0:
			var push_dir := push.normalized() if push.length_squared() > 0.001 else Vector3.LEFT
			var safe_pos := _clamp_arena(global_position + push_dir * 5.6)
			_player.global_position = Vector3(safe_pos.x, _player.global_position.y, safe_pos.z)

	var ts := maxf(cinematic_time_scale, 0.05)
	get_tree().call_group("hud", "flash_message", "Ánh sáng Thần Ra thức tỉnh! Khafra — Thần Mặt Trời Bất Tử trỗi dậy!", 3.2)

	if anim != null and anim.has_animation(&"Transform_Stage2"):
		anim.speed_scale = 1.0 / ts
		anim.play(&"Transform_Stage2", 0.08)
	flash(Color(1.0, 0.86, 0.30), 0.45 * ts)
	if get_parent() != null:
		BOSS_VFX.spawn_blink_vortex(get_parent(), global_position, true)
	Sfx.play_3d(&"roar_pharaoh", global_position, 0.0, 0.04, 0.85)
	shake_camera(0.26)

	await get_tree().create_timer(1.2 * ts).timeout
	if not is_inside_tree() or state == State.DEAD:
		return

	boss_stage = 2
	boss_phase = 1
	_supernova_cd_timer = 7.0
	var tempo := maxf(combat_tempo_scale, 0.1)
	max_hp = stage2_max_hp
	hp = stage2_max_hp
	move_speed = s2_speed_p1
	windup_time = 0.65 / tempo
	recover_time = 0.72 / tempo
	damage = s2_nova_damage

	_cache_stage_meshes()
	_apply_stage_visuals(2)
	if get_parent() != null:
		BOSS_VFX.spawn_slam_or_nova_impact(get_parent(), global_position, 5.5, true, false)
	Sfx.play_3d(&"sword_storm_explode", global_position, 1.0, 0.04, 0.85)
	shake_camera(0.28)
	stage_changed.emit(2, max_hp)
	phase_changed.emit(2, 1)
	_emit_hp_changed()

	await get_tree().create_timer(1.1 * ts).timeout
	if not is_inside_tree() or state == State.DEAD:
		return

	_is_transforming = false
	_current_skill = _pick_next_skill()
	_set_state(State.CHASE)


# ---------- Tấn công & Kỹ năng 2 Stage / 4 Phase ----------

func _pick_next_skill() -> BossSkill:
	var pool: Array[BossSkill] = []
	var dist := _to_player().length() if _player != null else 8.0

	if boss_stage == 1:
		pool = [BossSkill.S1_SLAM, BossSkill.S1_SAND_WAVE, BossSkill.S1_TOMB_PILLARS]
		if boss_phase >= 2:
			pool.append(BossSkill.S1_LUNGE)
		if dist <= 5.2 and _last_skill != BossSkill.S1_SLAM:
			return BossSkill.S1_SLAM
	else:
		if _supernova_cd_timer <= 0.0:
			_last_skill = BossSkill.S2_SOLAR_SUPERNOVA
			return BossSkill.S2_SOLAR_SUPERNOVA
		pool = [BossSkill.S2_BLINK_NOVA, BossSkill.S2_SOLAR_PILLARS, BossSkill.S2_GOLDEN_BARRAGE]

	var filtered: Array[BossSkill] = []
	for s in pool:
		if s != _last_skill:
			filtered.append(s)
	if filtered.is_empty():
		filtered = pool
	var chosen := filtered[_rng.randi() % filtered.size()]
	_last_skill = chosen
	return chosen


func _skill_windup_time(s: BossSkill) -> float:
	var tempo := maxf(combat_tempo_scale, 0.1)
	match s:
		BossSkill.S1_SLAM:
			return (0.75 if boss_phase == 1 else 0.62) / tempo
		BossSkill.S1_SAND_WAVE, BossSkill.S2_GOLDEN_BARRAGE:
			return 0.65 / tempo
		BossSkill.S1_LUNGE, BossSkill.S2_BLINK_NOVA:
			return (0.65 if boss_phase == 1 else 0.54) / tempo
		BossSkill.S1_TOMB_PILLARS:
			return (0.58 if boss_phase == 1 else 0.48) / tempo
		BossSkill.S2_SOLAR_PILLARS:
			return 0.52 / tempo
	return 0.70 / tempo


func _line_telegraph_size() -> Vector2:
	if _current_skill == BossSkill.S1_LUNGE:
		return Vector2(2.0, 11.0)
	if _current_skill == BossSkill.S2_GOLDEN_BARRAGE:
		return Vector2(4.0 if boss_phase == 1 else 5.0, 18.0)
	return Vector2(2.6 if boss_phase == 1 else 3.6, 18.0)


func _windup_start() -> void:
	windup_time = _skill_windup_time(_current_skill)
	_skill_dealt = false
	_blink_teleported = false
	_seq_pillars_left = 0
	_seq_waves_left = 0
	_seq_wave_index = 0
	_seq_ring_telegraph_shown = false

	var dir := _to_player().normalized() if _player != null and _to_player().length_squared() > 0.001 else forward()
	_lunge_dir = dir
	face(dir)
	_ring.visible = false

	var is_solar := (boss_stage == 2)
	var core_col := BOSS_VFX.S2_SOLAR_CORE if is_solar else BOSS_VFX.S1_TURQUOISE
	var edge_col := BOSS_VFX.S2_SOLAR_PLASMA if is_solar else Color(1.0, 0.36, 0.14, 1.0)

	if _current_skill == BossSkill.S1_SLAM or _current_skill == BossSkill.S2_BLINK_NOVA:
		if _windup_shader_ring != null and _windup_ring_mat != null:
			_windup_shader_ring.visible = true
			_windup_shader_ring.scale = Vector3(0.5, 1.0, 0.5)
			_windup_ring_mat.set_shader_parameter("color_core", core_col)
			_windup_ring_mat.set_shader_parameter("color_edge", edge_col)
		if _windup_bound_ring != null and _windup_bound_mat != null:
			var target_r := 6.0 if _current_skill == BossSkill.S1_SLAM else 6.5
			_windup_bound_ring.visible = true
			_windup_bound_ring.scale = Vector3(target_r, 1.0, target_r)
			_windup_bound_mat.set_shader_parameter("color_core", core_col)
			_windup_bound_mat.set_shader_parameter("color_edge", edge_col)
		_hide_line_telegraph()
	elif _current_skill in [BossSkill.S1_SAND_WAVE, BossSkill.S1_LUNGE, BossSkill.S2_GOLDEN_BARRAGE]:
		var line_sz := _line_telegraph_size()
		_show_line_telegraph(dir, line_sz.y, line_sz.x, core_col, edge_col)
		if _windup_shader_ring != null:
			_windup_shader_ring.visible = false
		if _windup_bound_ring != null:
			_windup_bound_ring.visible = false
	else:
		if _windup_shader_ring != null and _windup_ring_mat != null:
			_windup_shader_ring.visible = true
			_windup_shader_ring.scale = Vector3(2.2, 1.0, 2.2)
			_windup_ring_mat.set_shader_parameter("color_core", core_col)
			_windup_ring_mat.set_shader_parameter("color_edge", edge_col)
		if _windup_bound_ring != null:
			_windup_bound_ring.visible = false
		_hide_line_telegraph()


func _windup_update(_delta: float) -> void:
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	var is_solar := (boss_stage == 2)
	if _player != null:
		var to_p := _to_player()
		if _current_skill in [BossSkill.S1_SAND_WAVE, BossSkill.S1_LUNGE, BossSkill.S2_GOLDEN_BARRAGE]:
			face(to_p)
			if k < 0.72 and to_p.length_squared() > 0.001:
				_lunge_dir = to_p.normalized()
				if _line_telegraph != null and _line_telegraph.visible:
					var line_sz := _line_telegraph_size()
					var core_col := BOSS_VFX.S2_SOLAR_CORE if is_solar else BOSS_VFX.S1_TURQUOISE
					var edge_col := BOSS_VFX.S2_SOLAR_PLASMA if is_solar else Color(1.0, 0.36, 0.14, 1.0)
					_show_line_telegraph(_lunge_dir, line_sz.y, line_sz.x, core_col, edge_col)

	if _windup_shader_ring != null and _windup_shader_ring.visible:
		if _current_skill == BossSkill.S1_SLAM:
			var rr := lerpf(0.8, 6.0, k)
			_windup_shader_ring.scale = Vector3(rr, 1.0, rr)
		elif _current_skill == BossSkill.S2_BLINK_NOVA:
			if k >= 0.45 and not _blink_teleported:
				_blink_teleported = true
				_teleport_near_player()
			var rr := lerpf(0.9, 6.5, k)
			_windup_shader_ring.scale = Vector3(rr, 1.0, rr)

	var pulse_col := Color(1.0, 0.68, 0.16) if is_solar else Color(0.25, 0.90, 0.80)
	set_tint(pulse_col, 0.35 + 0.35 * sin(_state_time * 24.0))


func _show_line_telegraph(dir: Vector3, length_v: float, width_v: float, core_col: Color, edge_col: Color) -> void:
	if _line_telegraph == null:
		return
	var yaw := atan2(dir.x, dir.z)
	_line_telegraph.visible = true
	_line_telegraph.scale = Vector3(width_v, 1.0, length_v)
	_line_telegraph.rotation.y = yaw
	_line_telegraph.position = dir * (length_v * 0.5) + Vector3(0.0, 0.06, 0.0)
	if _line_mat != null:
		_line_mat.set_shader_parameter("color_core", core_col)
		_line_mat.set_shader_parameter("color_edge", edge_col)


func _hide_line_telegraph() -> void:
	if _line_telegraph != null:
		_line_telegraph.visible = false


func _teleport_near_player() -> void:
	var host: Node = get_parent() if get_parent() != null else self
	BOSS_VFX.spawn_blink_vortex(host, global_position, boss_stage == 2)
	if _player != null:
		var ang := _rng.randf() * TAU
		var target_pos := _player.global_position + Vector3(cos(ang), 0.0, sin(ang)) * 4.4
		target_pos.y = global_position.y
		global_position = _clamp_arena(target_pos)
		face(_to_player())
		_facing = _target_facing
		if visual != null:
			visual.rotation.y = _facing
	BOSS_VFX.spawn_blink_vortex(host, global_position, boss_stage == 2)


func _attack_start() -> void:
	super._attack_start()
	if _windup_shader_ring != null:
		_windup_shader_ring.visible = false
	if _windup_bound_ring != null:
		_windup_bound_ring.visible = false
	_hide_line_telegraph()
	_skill_dealt = false
	_lunge_travel = 0.0

	var tempo := maxf(combat_tempo_scale, 0.1)
	if anim != null:
		anim.speed_scale = tempo
	match _current_skill:
		BossSkill.S1_SLAM:
			_skill_done_time = 0.65 / tempo
		BossSkill.S1_SAND_WAVE:
			_skill_done_time = WAVE_INTERVAL_1_TO_2 + WAVE_INTERVAL_2_TO_3 + 0.35
			_seq_waves_left = 3
			_seq_wave_index = 0
			_seq_wave_timer = 0.0
			_seq_ring_telegraph_shown = false
			_seq_wave_count = 1 if boss_phase == 1 else 3
			_seq_wave_spread = 0.0 if boss_phase == 1 else 54.0
			_seq_wave_speed = WAVE_FAN_SPEED
			_seq_ring_speed = WAVE_RING_SPEED
			_seq_wave_dist = 18.0
			_seq_wave_dmg = s1_wave_damage
			_seq_wave_is_solar = false
			_skill_dealt = true
		BossSkill.S1_TOMB_PILLARS:
			_skill_done_time = 0.68 / tempo
			var p_cnt := 7 if boss_phase == 1 else 9
			_cast_tomb_pillars(p_cnt)
			_skill_dealt = true
		BossSkill.S1_LUNGE:
			_skill_done_time = 0.72 / tempo
			face(_lunge_dir)
			if get_parent() != null:
				BOSS_VFX.spawn_blink_vortex(get_parent(), global_position, false)
		BossSkill.S2_BLINK_NOVA:
			_skill_done_time = 0.62 / tempo
		BossSkill.S2_SOLAR_PILLARS:
			_skill_done_time = (1.65 if boss_phase == 1 else 2.00) / tempo
			_seq_pillars_left = 3 if boss_phase == 1 else 4
			_seq_pillar_timer = 0.05 / tempo
			_skill_dealt = true
		BossSkill.S2_GOLDEN_BARRAGE:
			_skill_done_time = WAVE_INTERVAL_1_TO_2 + WAVE_INTERVAL_2_TO_3 + 0.35
			_seq_waves_left = 3
			_seq_wave_index = 0
			_seq_wave_timer = 0.0
			_seq_ring_telegraph_shown = false
			_seq_wave_count = 3 if boss_phase == 1 else 5
			_seq_wave_spread = 60.0 if boss_phase == 1 else 96.0
			_seq_wave_speed = WAVE_FAN_SPEED
			_seq_ring_speed = WAVE_RING_SPEED
			_seq_wave_dist = 18.0
			_seq_wave_dmg = s2_barrage_damage
			_seq_wave_is_solar = true
			_skill_dealt = true


func _attack_update(delta: float) -> Vector3:
	match _current_skill:
		BossSkill.S1_SLAM:
			if not _skill_dealt and _state_time >= 0.18:
				_skill_dealt = true
				try_hit_player(6.0, s1_slam_damage)
				var host: Node = get_parent() if get_parent() != null else self
				BOSS_VFX.spawn_slam_or_nova_impact(host, global_position, 6.0, false, false)
				Sfx.play_3d(&"hammer_slam", global_position, 1.0, 0.05, 0.80)
				shake_camera(0.22)
			if _state_time >= _skill_done_time:
				_finish_skill()

		BossSkill.S1_SAND_WAVE, BossSkill.S2_GOLDEN_BARRAGE:
			_seq_wave_timer -= delta
			# Báo vòng tụ lực dưới chân Boss trước khi tung Đợt 3 (Sóng tròn 360°)
			if _seq_waves_left == 1 and _seq_wave_index == 2 and _seq_wave_timer <= WAVE_RING_TELEGRAPH_LEAD and _seq_wave_timer > 0.0:
				if not _seq_ring_telegraph_shown:
					_seq_ring_telegraph_shown = true
					if _windup_shader_ring != null and _windup_ring_mat != null:
						var core_col := BOSS_VFX.S2_SOLAR_CORE if _seq_wave_is_solar else BOSS_VFX.S1_TURQUOISE
						var edge_col := BOSS_VFX.S2_SOLAR_PLASMA if _seq_wave_is_solar else Color(1.0, 0.36, 0.14, 1.0)
						_windup_ring_mat.set_shader_parameter("color_core", core_col)
						_windup_ring_mat.set_shader_parameter("color_edge", edge_col)
						_windup_shader_ring.visible = true
				if _windup_shader_ring != null:
					var prog := clampf(1.0 - (_seq_wave_timer / WAVE_RING_TELEGRAPH_LEAD), 0.0, 1.0)
					var rr := lerpf(1.4, 4.8, prog)
					_windup_shader_ring.scale = Vector3(rr, 1.0, rr)
			if _seq_waves_left > 0 and _seq_wave_timer <= 0.0:
				var cur_idx := _seq_wave_index
				_seq_wave_index += 1
				_seq_waves_left -= 1
				if cur_idx < 2:
					if _player != null:
						var d := _to_player()
						d.y = 0.0
						if d.length_squared() > 0.001:
							_lunge_dir = d.normalized()
							face(_lunge_dir)
					_spawn_sand_wave_fan(_seq_wave_count, _seq_wave_spread, _seq_wave_speed, _seq_wave_dist, _seq_wave_dmg, _seq_wave_is_solar)
					_seq_wave_timer = WAVE_INTERVAL_1_TO_2 if cur_idx == 0 else WAVE_INTERVAL_2_TO_3
				else:
					_seq_ring_telegraph_shown = false
					if _windup_shader_ring != null:
						_windup_shader_ring.visible = false
					_spawn_circular_ground_wave(_seq_ring_speed, wave_ring_max_radius, _seq_wave_dmg, _seq_wave_is_solar)
					shake_camera(0.20)
			if _seq_waves_left <= 0 and _state_time >= _skill_done_time:
				_finish_skill()

		BossSkill.S1_LUNGE:
			var step := 16.0 * delta
			_lunge_travel += step
			if not _skill_dealt and try_hit_player(body_radius() + 1.15, s1_lunge_damage):
				_skill_dealt = true
				if get_parent() != null:
					BOSS_VFX.spawn_slam_or_nova_impact(get_parent(), global_position, 3.2, false, false)
			if _lunge_travel >= 11.0 or _state_time >= _skill_done_time or is_on_wall():
				_finish_skill()
				return Vector3.ZERO
			return _lunge_dir * 16.0

		BossSkill.S2_BLINK_NOVA:
			if not _skill_dealt and _state_time >= 0.16:
				_skill_dealt = true
				try_hit_player(6.5, s2_nova_damage)
				var host: Node = get_parent() if get_parent() != null else self
				BOSS_VFX.spawn_slam_or_nova_impact(host, global_position, 6.5, true, false)
				Sfx.play_3d(&"sword_storm_explode", global_position, 0.8, 0.05, 0.90)
				shake_camera(0.26)
				if boss_phase >= 2:
					_outer_nova_ring_pending = true
					_outer_nova_timer = 0.55
					_outer_nova_center = global_position
					if _nova_ring_outer != null:
						_nova_ring_outer.visible = true
						_nova_ring_outer.global_position = Vector3(_outer_nova_center.x, 0.08, _outer_nova_center.z)
						_nova_ring_outer.scale = Vector3(6.2, 1.0, 6.2)
			if _state_time >= _skill_done_time:
				_finish_skill()

		BossSkill.S2_SOLAR_PILLARS:
			_seq_pillar_timer -= delta
			if _seq_pillars_left > 0 and _seq_pillar_timer <= 0.0:
				_seq_pillars_left -= 1
				_seq_pillar_timer = 0.52 / maxf(combat_tempo_scale, 0.1)
				_cast_arena_explosions(3, 3.0, 1.05, s2_pillar_damage, true)
			if _seq_pillars_left <= 0 and _state_time >= _skill_done_time:
				_finish_skill()

		_:
			if _state_time >= _skill_done_time:
				_finish_skill()

	return Vector3.ZERO


func _default_recover_time() -> float:
	var tempo := maxf(combat_tempo_scale, 0.1)
	if boss_stage == 1:
		return (0.90 if boss_phase == 1 else 0.72) / tempo
	return (0.72 if boss_phase == 1 else 0.54) / tempo


func _finish_skill() -> void:
	if _current_skill in [BossSkill.S1_SAND_WAVE, BossSkill.S2_GOLDEN_BARRAGE]:
		recover_time = WAVE_POST_RECOVER_TIME
	else:
		recover_time = _default_recover_time()
	_current_skill = _pick_next_skill()
	end_attack()


func _tick_outer_nova(delta: float) -> void:
	if not _outer_nova_ring_pending:
		return
	_outer_nova_timer -= delta
	if _nova_ring_outer != null:
		var prog := 1.0 - clampf(_outer_nova_timer / 0.55, 0.0, 1.0)
		var rr := lerpf(6.2, 11.5, prog)
		_nova_ring_outer.scale = Vector3(rr, 1.0, rr)
	if _outer_nova_timer <= 0.0:
		_outer_nova_ring_pending = false
		if _nova_ring_outer != null:
			_nova_ring_outer.visible = false
		if _player != null:
			var rel := _player.global_position - _outer_nova_center
			if absf(rel.y) <= 2.2:
				rel.y = 0.0
				var dist := rel.length()
				if dist >= 6.0 and dist <= 11.5:
					hurt_player(s2_nova_damage)
		var host: Node = get_parent() if get_parent() != null else self
		BOSS_VFX.spawn_slam_or_nova_impact(host, _outer_nova_center, 11.5, true, true)
		Sfx.play_3d(&"sword_storm_explode", _outer_nova_center, 1.0, 0.05, 0.82)
		shake_camera(0.24)


# ---------- Spawn Lưỡi Liềm Sóng Cát / Sóng Mặt Trời & Cột Năng Lượng ----------

func _spawn_sand_wave_fan(count: int, spread_deg: float, speed_v: float, max_dist: float, dmg_v: int, is_solar: bool) -> void:
	var host: Node = get_parent() if get_parent() != null else self
	var base_dir := _lunge_dir
	if base_dir.length_squared() < 0.001:
		base_dir = forward()
	var step_rad := deg_to_rad(spread_deg / float(maxi(count - 1, 1))) if count > 1 else 0.0
	var start_rad := -deg_to_rad(spread_deg * 0.5) if count > 1 else 0.0
	Sfx.play_3d(&"fan_wind_wave", global_position, 0.5, 0.06, 0.95 if is_solar else 0.82)

	for i in range(count):
		var dir := base_dir.rotated(Vector3.UP, start_rad + step_rad * float(i)).normalized()
		var wave := BOSS_VFX.build_crescent_sand_wave(is_solar)
		wave.name = "PharaohCrescentWave_%d" % _rng.randi_range(100, 9999)
		host.add_child(wave)
		_register_fx(wave)
		wave.global_position = _clamp_arena(global_position + dir * 1.6) + Vector3(0.0, 0.28, 0.0)
		wave.rotation.y = atan2(dir.x, dir.z)
		var start_pos := wave.global_position

		var main_mat := wave.get_meta("main_mat", null) as ShaderMaterial
		var crest_mat := wave.get_meta("crest_mat", null) as ShaderMaterial
		var ground_mat := wave.get_meta("ground_mat", null) as ShaderMaterial
		var fleck_mat := wave.get_meta("fleck_mat", null) as StandardMaterial3D
		var main_alpha := float(wave.get_meta("main_alpha", 1.65 if is_solar else 1.50))
		var crest_alpha := float(wave.get_meta("crest_alpha", 1.85 if is_solar else 1.70))
		var ground_alpha := float(wave.get_meta("ground_alpha", 1.35 if is_solar else 1.25))
		var actual_dist := max_dist
		if is_inside_tree() and get_world_3d() != null:
			var space := get_world_3d().direct_space_state
			if space != null:
				var ray_from := Vector3(start_pos.x, 1.0, start_pos.z)
				var ray_to := Vector3(start_pos.x + dir.x * max_dist, 1.0, start_pos.z + dir.z * max_dist)
				var rq := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1)
				var rex: Array[RID] = [get_rid()]
				if _player is CollisionObject3D and is_instance_valid(_player):
					rex.append((_player as CollisionObject3D).get_rid())
				var p_scene := get_parent()
				if p_scene != null and p_scene.get_parent() != null:
					var seal_col := p_scene.get_parent().get_node_or_null("Architecture/TombSealWall") as CollisionObject3D
					if seal_col != null:
						rex.append(seal_col.get_rid())
				rq.exclude = rex
				var rhit := space.intersect_ray(rq)
				if not rhit.is_empty():
					var rcol := rhit.get("collider") as Node
					var hit_blocker := false
					while rcol != null:
						if rcol.is_in_group(&"solar_cover_blocker") or rcol.is_in_group(&"solar_cover_pillar"):
							hit_blocker = true
							break
						rcol = rcol.get_parent()
					if hit_blocker:
						var hp3: Vector3 = rhit["position"]
						actual_dist = maxf(Vector2(hp3.x - start_pos.x, hp3.z - start_pos.z).length() - 0.85, 0.15)
		var travel_t := maxf(actual_dist / maxf(speed_v, 1.0), 0.05)
		var end_pos := start_pos + dir * actual_dist
		var tw := wave.create_tween()
		tw.tween_method(func(u: float) -> void:
			if not is_instance_valid(wave) or not is_inside_tree():
				return
			wave.global_position = start_pos.lerp(end_pos, u)
			var scl := lerpf(0.95, 1.15, u)
			var scl_y := lerpf(0.65, 0.80, u)
			wave.scale = Vector3(scl, scl_y, scl)
			var fade := 1.0 - BOSS_VFX.smoothstep_f(0.88, 1.0, u)
			if main_mat != null:
				main_mat.set_shader_parameter("alpha_strength", main_alpha * fade)
			if crest_mat != null:
				crest_mat.set_shader_parameter("alpha_strength", crest_alpha * fade)
			if ground_mat != null:
				ground_mat.set_shader_parameter("alpha_strength", ground_alpha * fade)
			if fleck_mat != null:
				fleck_mat.albedo_color.a = fade
			if not wave.has_meta("hit") and _player != null and is_instance_valid(_player):
				var d := _player.global_position - Vector3(wave.global_position.x, _player.global_position.y, wave.global_position.z)
				var dy := _player.global_position.y - global_position.y
				if d.length() <= WAVE_FAN_HIT_RADIUS and dy <= 0.85 and dy >= -0.5:
					wave.set_meta("hit", true)
					hurt_player(dmg_v)
		, 0.0, 1.0, travel_t)
		tw.tween_callback(wave.queue_free)


## Phóng làn sóng tròn 360° lan toàn bản đồ (Đợt 3) — xuyên trụ/tượng, buộc người chơi nhảy qua
func _spawn_circular_ground_wave(speed_v: float, max_radius: float, dmg_v: int, is_solar: bool) -> void:
	var host: Node = get_parent() if get_parent() != null else self
	var wave := BOSS_VFX.build_circular_ground_wave(is_solar)
	wave.name = "PharaohCircularWave_%d" % _rng.randi_range(100, 9999)
	host.add_child(wave)
	_register_fx(wave)
	var origin := global_position
	wave.global_position = origin

	var start_r := WAVE_RING_START_RADIUS
	var travel_t := maxf((max_radius - start_r) / maxf(speed_v, 1.0), 0.1)
	var tw := wave.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(wave) or not is_inside_tree():
			return
		var cur_r := lerpf(start_r, max_radius, u)
		var fade := 1.0 - BOSS_VFX.smoothstep_f(0.90, 1.0, u)
		BOSS_VFX.update_circular_ground_wave(wave, cur_r, WAVE_RING_HALF_WIDTH, fade)
		if not wave.has_meta("hit") and _player != null and is_instance_valid(_player):
			var flat_dist := Vector2(_player.global_position.x - origin.x, _player.global_position.z - origin.z).length()
			var dy := _player.global_position.y - origin.y
			if absf(flat_dist - cur_r) <= WAVE_RING_HALF_WIDTH and dy <= 0.85 and dy >= -0.5:
				wave.set_meta("hit", true)
				hurt_player(dmg_v)
	, 0.0, 1.0, travel_t)
	tw.tween_callback(wave.queue_free)


func _cast_tomb_pillars(count: int) -> void:
	_cast_arena_explosions(count, 2.85, 1.15, s1_pillar_damage, false)


func _cast_arena_explosions(count: int, radius: float, delay: float, dmg_v: int, is_solar: bool) -> void:
	var p_pos := _player.global_position if _player != null else global_position + forward() * 5.0
	p_pos.y = 0.0
	var spots: Array[Vector3] = [_clamp_arena(p_pos)]
	var min_spacing := radius * 2.35
	var attempts := 0
	while spots.size() < count and attempts < count * 18:
		attempts += 1
		var rx := _rng.randf_range(arena_min.x + 2.5, arena_max.x - 2.5)
		var rz := _rng.randf_range(arena_min.y + 2.5, arena_max.y - 2.5)
		var cand := _clamp_arena(Vector3(rx, 0.0, rz))
		var too_close := false
		for s in spots:
			if cand.distance_to(s) < min_spacing:
				too_close = true
				break
		if not too_close:
			spots.append(cand)
	for pt in spots:
		_spawn_delayed_pillar(pt, radius, delay, dmg_v, is_solar)


func _spawn_delayed_pillar(pos: Vector3, radius: float, delay: float, dmg_v: int, is_solar: bool) -> void:
	if not is_inside_tree():
		return
	var host: Node = get_parent() if get_parent() != null else self
	var on_erupt := func() -> void:
		if _player != null:
			var rel := _player.global_position - Vector3(pos.x, _player.global_position.y, pos.z)
			if absf(_player.global_position.y - pos.y) <= 2.4:
				rel.y = 0.0
				if rel.length() <= radius:
					hurt_player(dmg_v)
		Sfx.play_3d(&"hammer_shockwave", pos, 0.5, 0.07, 1.0 if is_solar else 0.85)
		shake_camera(0.14)
	var marker := BOSS_VFX.spawn_erupting_pillar_vfx(host, pos, radius, delay, is_solar, on_erupt)
	_register_fx(marker)


func _register_fx(n: Node) -> void:
	_prune_arrays()
	_tracked_fx.append(n)


func _prune_arrays() -> void:
	for arr in [_active_pillars, _active_orbs, _tracked_fx, _active_minions]:
		for i in range(arr.size() - 1, -1, -1):
			if not is_instance_valid(arr[i]):
				arr.remove_at(i)


func _cleanup_all_summons() -> void:
	_cleanup_supernova_fx()
	_supernova_active = false
	_supernova_blasting = false
	_saved_s1_pillar_states.clear()
	_heal_vfx_timer = 0.0
	for p in _active_pillars:
		if is_instance_valid(p):
			p.queue_free()
	_active_pillars.clear()
	_banish_shield_minions()
	for o in _active_orbs:
		if is_instance_valid(o):
			o.queue_free()
	_active_orbs.clear()
	for fx in _tracked_fx:
		if is_instance_valid(fx):
			fx.queue_free()
	_tracked_fx.clear()
	_cancel_active_attacks()
	if _shield_sphere != null:
		_shield_sphere.visible = false
	if _shield_ground_ring != null:
		_shield_ground_ring.visible = false
	if body_pivot != null:
		body_pivot.position.y = 0.0


func get_active_pillar_count() -> int:
	_prune_arrays()
	return _active_pillars.size()


func get_active_minion_count() -> int:
	_prune_arrays()
	var alive := 0
	for m in _active_minions:
		if is_instance_valid(m) and (not m.has_method("is_active_minion") or bool(m.call("is_active_minion"))):
			alive += 1
	return alive


func get_active_orb_count() -> int:
	_prune_arrays()
	return _active_orbs.size()


func is_shield_active() -> bool:
	return _shield_active


# ---------- Animation & Thanh tẩy / Gục ngã ----------

func anim_for_state(speed: float) -> StringName:
	if _shield_active:
		return &"Channel_Shield"
	match state:
		State.WINDUP:
			return &"Telegraph"
		State.ATTACK:
			if _current_skill in [BossSkill.S1_SAND_WAVE, BossSkill.S1_TOMB_PILLARS, BossSkill.S2_SOLAR_PILLARS, BossSkill.S2_GOLDEN_BARRAGE]:
				return &"Attack_Cast"
			return &"Attack"
		State.STUN:
			return &"Stun"
		State.RECOVER:
			return &"Idle_Stage2" if boss_stage == 2 else &"Idle"
	if boss_stage == 2:
		return &"Move_Stage2" if speed > 0.35 else &"Idle_Stage2"
	return &"Move" if speed > 0.35 else &"Idle"


func _purify_model(_hit_dir: Vector3) -> void:
	_cleanup_all_summons()
	Sfx.play_3d(&"roar_pharaoh", global_position, 0.0, 0.04, 0.76)
	if _aura_ground_ring != null:
		_aura_ground_ring.visible = false
	if _ki_aura_mesh != null:
		_ki_aura_mesh.visible = false
	var ts := maxf(cinematic_time_scale, 0.05)
	if anim != null and anim.has_animation(&"Faint"):
		anim.speed_scale = 1.0 / maxf(ts, 0.15)
		anim.play(&"Faint", 0.08)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: set_tint(Color(1.0, 0.92, 0.55), sin(v * PI) * 1.4), 0.0, 1.0, 0.65 * ts)
	tw.tween_property(visual, "scale", Vector3.ZERO, 0.35 * ts).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		purified.emit(self)
		queue_free()
	)


## Boss: giữ cỡ đã chỉnh tay, không nhận hệ số to thêm của quái tinh anh.
func size_boost() -> float:
	return 1.0
