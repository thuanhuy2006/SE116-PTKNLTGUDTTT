@tool
class_name DesertWingedSphinx
extends ForestEnemy

## Boss Tinh Anh Hộ Mộ Map 2 Sa Mạc: NHÂN SƯ CÓ CÁNH (Winged Sphinx).
## Vai trò thiết kế: dạy trước nhịp đối phó Boss chính Pharaoh Khafra (nấp sau 4 Trụ Đá khi Quang Pháo 360° vận chiêu,
## né quạt Sóng Cát & nhảy sóng tròn P2), đồng thời thưởng lớn cho vũ khí chủ đạo Map 2 (Quạt — Soft Counter):
##   - 300 HP (giữ tốc độ ra đòn nhanh căng tay), cao ~3.70 m (model_scale 1.55), 2 giai đoạn.
##   - Mốc giữa trận (<= 55% HP): gồng Quang Pháo Supernova 360° (bắt buộc nấp Trụ Đá) → nổ xong bùng Phase 2 Cuồng Nộ!
##   - 3 Lợi thế độc quyền của QUẠT (Kiếm/Súng/Búa vẫn đánh thắng bình thường 100%, không khóa bất tử):
##     1. Phản / Chém tan Sóng Cát (`fan_deflect`): canh Quạt phản sóng bay ngược (28 dmg, trần 45/đợt + choáng 1.8s); quạt bừa vẫn chém tan không mất máu!
##     2. Thổi tan Giáp Bão Cát P2 (`weapon_react`): 3 nhát Quạt thường hoặc 1 chiêu Gió Mạnh (Hold/E/Dash) phá giáp giảm 30% dmg → choáng 1.6s + nhận +25% dmg (6s).
##     3. Cắt đà Bay Vồ (`Attack_Pounce`): Gió Mạnh (Hold/E/Dash Quạt) trúng lúc Nhân Sư đang bay → hủy dậm nổ, gây 18 dmg + choáng 1.6s!
##     + Giữ nguyên luật Supernova nấp trụ, nhưng E Lốc Xoáy rỉa đủ 100% dmg khi boss tụ lực (thay vì 65%).

signal hp_changed(current_hp: float, max_hp_value: float)
signal boss_health_changed(current: float, max_value: float)
signal boss_active_changed(active: bool)
signal phase_changed(phase: int)
signal supernova_state_changed(active: bool, remaining_sec: float, is_blasting: bool)
signal sand_shroud_changed(active: bool)

const BOSS_VFX := preload("res://entities/enemies/desert/pharaoh_boss_vfx.gd")
const SPHINX_VFX := preload("res://entities/enemies/desert/winged_sphinx_vfx.gd")
const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")

enum SphinxSkill {
	CLAW_SWIPE,
	POUNCE_SLAM,
	WING_SAND_WAVE,
	WING_SAND_TORNADO,
	SOLAR_SUPERNOVA,
}

@export_group("Sân đấu")
@export var arena_center: Vector3 = Vector3.ZERO
@export var arena_min: Vector2 = Vector2(-15.2, -15.2)
@export var arena_max: Vector2 = Vector2(15.2, 15.2)
@export var front_dir: Vector3 = Vector3.LEFT

@export_group("Cân bằng Nhân Sư")
@export var claw_damage: int = 16
@export var pounce_damage: int = 20
@export var wave_damage: int = 16
@export var supernova_damage: int = 45
@export var supernova_charge_p1: float = 3.8
@export var supernova_charge_p2: float = 3.2
@export var supernova_blast_duration: float = 1.65
@export var supernova_cooldown: float = 22.0
@export var pounce_slam_radius: float = 4.4
@export var wave_fan_speed: float = 8.6
@export var tornado_damage: int = 15
@export var tornado_speed_p1: float = 12.2
@export var tornado_speed_p2: float = 13.6
@export var tornado_duration_p1: float = 1.35
@export var tornado_duration_p2: float = 1.45
@export var show_overhead_bar: bool = false

@export_group("Khắc chế Quạt (Soft Counter)")
@export var reflected_wave_damage: int = 20
@export var reflected_wave_batch_cap: int = 32
@export var reflected_wave_stun: float = 1.35
@export var wind_stun_immunity_sec: float = 5.5
@export var sand_shroud_damage_mult: float = 0.70
@export var sand_shroud_broken_vuln_mult: float = 1.25
@export var sand_shroud_vuln_duration: float = 5.5
@export var sand_shroud_regen_time: float = 12.0
@export var sand_shroud_wind_hits_needed: int = 3
@export var air_interrupt_damage: int = 16
@export var air_interrupt_stun: float = 1.35

const FAN_REST_BEFORE := 0.16

var boss_phase: int = 1
var _skill: SphinxSkill = SphinxSkill.POUNCE_SLAM
var _last_skill: SphinxSkill = SphinxSkill.WING_SAND_WAVE
var _claw_streak: int = 0
var _wing_skill_cd: float = 3.2
var _skill_elapsed: float = 0.0
var _skill_dur: float = 1.2
var _skill_hit_done: bool = false
var _skill_secondary_done: bool = false
var _skill_dir: Vector3 = Vector3.LEFT

# Pounce leap interpolation & P2 outer ring
var _pounce_start: Vector3 = Vector3.ZERO
var _pounce_target: Vector3 = Vector3.ZERO
var _pounce_ring: MeshInstance3D = null
var _pounce_airborne: bool = false
var _outer_ring_pending: bool = false
var _outer_ring_timer: float = 0.0
var _outer_ring_center: Vector3 = Vector3.ZERO
var _outer_ring_mesh: MeshInstance3D = null

# Wing Sand Wave telegraph + batch cap for Fan reflect
var _wave_lane: MeshInstance3D = null
var _wave_lane_mat: ShaderMaterial = null
var _wave_batch_seq: int = 0
var _wave_batch_dmg: Dictionary = {}
var _wave_batch_stunned: Dictionary = {}

# Fan timing tracker (canh nhát phản hoàn hảo vs spam chém tan) & chống stun-lock
var _fan_rest_t: float = 1.0
var _fan_fresh: bool = true
var _wind_react_cd: float = 0.0
var _wind_stun_immune_timer: float = 0.0

# Phase 2 Sand Shroud (Lớp Giáp Bão Cát Hộ Thân — Quạt thổi tan!)
var _sand_shroud_active: bool = false
var _sand_shroud_wind_hits: int = 0
var _sand_shroud_vuln_timer: float = 0.0
var _sand_shroud_regen_timer: float = 0.0
var _sand_shroud_vfx: Node3D = null

# 360° Mini Solar Supernova state
var _supernova_active: bool = false
var _supernova_blasting: bool = false
var _supernova_timer: float = 0.0
var _supernova_cd: float = 18.0
var _supernova_notify_tick: float = 0.0
var _supernova_hit_dealt: bool = false
var _supernova_block_fx_shown: bool = false
var _supernova_mid_triggered: bool = false
var _pending_phase2_after_nova: bool = false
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

# Phase 2 permanent aura + tracked FX
var _enrage_light: OmniLight3D = null
var _enrage_ring: MeshInstance3D = null
var _tracked_fx: Array[Node] = []
var _sk: Skeleton3D = null
var _step_timer: float = 0.0
var _claw_glint_shown: bool = false
var _rng_local := RandomNumberGenerator.new()


func _init() -> void:
	display_name = "Nhân Sư Hộ Mộ"
	add_to_group("boss")
	model_path = "res://assets/models/enemies/desert/winged_sphinx/winged_sphinx.glb"
	model_scale = 1.55
	model_offset = Vector3.ZERO
	size_class = SizeClass.ELITE
	max_hp = 300.0
	damage = 16
	move_speed = 5.4
	turn_speed = 7.5
	detect_radius = 38.0
	leash_radius = 48.0
	leash_time = 15.0
	attack_range = 14.0
	windup_time = 0.12
	recover_time = 0.85
	attack_cooldown = 0.45
	patrol_radius = 0.0
	interruptible = false
	knockback_immune = true
	weapon_reactions = true
	windup_pose = 0.0
	solid_to_player = true
	steady_time = 0.0
	eye_glare = 0.0
	infection = 0.0
	sleep_distance = 0.0
	heal_drop_chance = 0.0
	use_type_stats = true


func size_boost() -> float:
	return 1.0


func body_radius() -> float:
	return 1.45


func body_height() -> float:
	return 3.55


func attack_anim_time() -> float:
	return _skill_dur


func _bar_color() -> Color:
	return Color(0.95, 0.72, 0.25) if boss_phase == 1 else Color(0.86, 0.42, 1.0)


func _build_visual() -> void:
	add_part(box(Vector3(1.4, 1.3, 2.2)), Color(0.92, 0.84, 0.72), Vector3(0.0, 1.3, 0.0))
	add_part(sphere(0.65), Color(0.96, 0.88, 0.82), Vector3(0.0, 2.6, 1.0))


func _build_fx() -> void:
	_rng_local.randomize()
	if model != null:
		var sks := model.find_children("*", "Skeleton3D", true, false)
		if sks.size() > 0:
			_sk = sks[0] as Skeleton3D
	if anim != null:
		for loop_name in [&"Idle", &"Run"]:
			if anim.has_animation(loop_name):
				anim.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
		anim.playback_default_blend_time = 0.14
		if anim.has_animation(&"Idle"):
			anim.play(&"Idle")

	# Vòng báo điểm rơi Pounce
	_pounce_ring = SPHINX_VFX.create_pounce_target_ring(pounce_slam_radius, false)
	add_child(_pounce_ring)

	# Vòng nổ phụ Phase 2 sau cú Pounce
	_outer_ring_mesh = BOSS_VFX.make_ground_ring_mesh(1.0, {
		"color_core": SPHINX_VFX.SOLAR_CORE,
		"color_edge": SPHINX_VFX.AMETHYST_CORE,
		"alpha_strength": 1.35,
		"emission_boost": 2.6,
		"rot_speed": -4.6,
		"ring_radius": 0.92,
		"ring_width": 0.09,
		"swirl_arms": 10.0,
		"swirl_twist": 4.0,
		"inward_scroll": -3.0,
		"inner_mist": 0.10,
	})
	_outer_ring_mesh.top_level = true
	_outer_ring_mesh.visible = false
	add_child(_outer_ring_mesh)

	# Vệt báo luồng gió Sóng Cát cánh (shader wind_flow mềm đẹp, không dùng khối đỏ thô)
	_wave_lane = MeshInstance3D.new()
	_wave_lane.name = "WingWaveTelegraphLane"
	var pl := PlaneMesh.new()
	pl.size = Vector2(1.0, 1.0)
	_wave_lane.mesh = pl
	_wave_lane_mat = WIND_VFX.create_wind_flow_material({
		"color_core": SPHINX_VFX.ROYAL_GOLD,
		"color_edge": SPHINX_VFX.AMETHYST_CORE,
		"alpha_strength": 0.85,
		"emission_boost": 2.0,
		"scroll_speed": Vector2(0.0, -3.5),
		"noise_scale": Vector2(3.0, 4.5),
		"threshold": 0.14,
		"feather": 0.25,
		"edge_fade_u": Vector2(0.12, 0.12),
		"edge_fade_v": Vector2(0.05, 0.16),
	})
	_wave_lane.material_override = _wave_lane_mat
	_wave_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wave_lane.visible = false
	add_child(_wave_lane)

	# Hào quang Cuồng Nộ Giai đoạn 2
	_enrage_light = OmniLight3D.new()
	_enrage_light.name = "SphinxEnrageLight"
	_enrage_light.position = Vector3(0.0, 2.3, 0.0)
	_enrage_light.light_color = Color(1.0, 0.72, 0.34)
	_enrage_light.omni_range = 9.0
	_enrage_light.light_energy = 0.0
	_enrage_light.visible = false
	add_child(_enrage_light)

	_enrage_ring = BOSS_VFX.make_ground_ring_mesh(2.5, {
		"color_core": SPHINX_VFX.ROYAL_GOLD,
		"color_edge": SPHINX_VFX.AMETHYST_CORE,
		"alpha_strength": 0.72,
		"emission_boost": 1.85,
		"rot_speed": 2.0,
		"ring_radius": 0.86,
		"ring_width": 0.09,
		"swirl_arms": 6.0,
		"swirl_twist": 2.4,
		"inward_scroll": 1.4,
		"inner_mist": 0.18,
	})
	_enrage_ring.position = Vector3(0.0, 0.05, 0.0)
	_enrage_ring.visible = false
	add_child(_enrage_ring)

	# Lớp Giáp Bão Cát Hộ Thân Phase 2 (Quạt thổi tan để phá giáp + choáng!)
	_sand_shroud_vfx = SPHINX_VFX.create_sand_shroud_vfx()
	add_child(_sand_shroud_vfx)


func begin_combat() -> void:
	home = arena_center
	hp = max_hp
	boss_phase = 1
	_supernova_cd = 18.0
	_supernova_mid_triggered = false
	_pending_phase2_after_nova = false
	_pounce_airborne = false
	_claw_streak = 0
	_wing_skill_cd = 3.2
	_wind_stun_immune_timer = 0.0
	_sand_shroud_active = false
	_sand_shroud_wind_hits = 0
	_sand_shroud_vuln_timer = 0.0
	_sand_shroud_regen_timer = 0.0
	_wave_batch_dmg.clear()
	_wave_batch_stunned.clear()
	if _sand_shroud_vfx != null:
		_sand_shroud_vfx.visible = false
	sand_shroud_changed.emit(false)
	set_active(true)
	if _bar != null and not show_overhead_bar:
		_bar.visible = false
	_player = _find_player()
	if _player != null:
		face(_to_player())
	_skill = SphinxSkill.POUNCE_SLAM
	_set_state(State.CHASE)
	boss_active_changed.emit(true)
	_emit_hp()
	Sfx.play_3d(&"boss_roar", global_position, 0.9, 0.04, 1.05)


func _emit_hp() -> void:
	var cur := maxf(hp, 0.0)
	hp_changed.emit(cur, max_hp)
	boss_health_changed.emit(cur, max_hp)


func _update_bar() -> void:
	super._update_bar()
	if _bar != null and not show_overhead_bar:
		_bar.visible = false


# ------------------------------------------------------------------ Vòng vật lý & Animation

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if state == State.DEAD:
		return
	# Boss miễn nhiễm đẩy lùi: luôn xóa _knock để không bao giờ bị trượt ngang ngoài ý muốn
	_knock = Vector3.ZERO
	_watch_fan_swing(delta)
	_wind_react_cd = maxf(0.0, _wind_react_cd - delta)
	_wind_stun_immune_timer = maxf(0.0, _wind_stun_immune_timer - delta)
	if state != State.ATTACK or (_skill != SphinxSkill.WING_SAND_WAVE and _skill != SphinxSkill.WING_SAND_TORNADO):
		_wing_skill_cd = maxf(0.0, _wing_skill_cd - delta)
	_tick_sand_shroud(delta)
	_tick_outer_pounce_ring(delta)

	if _supernova_active:
		_process_supernova(delta)
		return

	if active and not _asleep:
		_supernova_cd = maxf(0.0, _supernova_cd - delta)
		if _enrage_ring != null and _enrage_ring.visible:
			_enrage_ring.rotate_y(delta * 1.1)
		if _sand_shroud_vfx != null and _sand_shroud_vfx.visible:
			_sand_shroud_vfx.rotate_y(-delta * 2.6)

	super(delta)

	if _ring != null and _ring.visible:
		_ring.visible = false
	if _alert_sign != null and _alert_sign.visible:
		_alert_sign.visible = false

	# Tiếng bước chân & bụi cát nhẹ khi đang chạy đuổi
	if state == State.CHASE and Vector2(velocity.x, velocity.z).length() > 1.8:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.36 if boss_phase == 1 else 0.30
			Sfx.play_3d(&"footstep_stone", global_position, -9.0, 0.08, 0.72)
			if get_parent() != null:
				SPHINX_VFX._spawn_sand_puff(get_parent(), global_position + Vector3(0.0, 0.06, 0.0), 0.75, -forward() * 1.5, 0.42)


func _anim_update(delta: float, speed: float) -> void:
	if body_pivot != null:
		if state == State.STUN:
			body_pivot.position = body_pivot.position.lerp(Vector3(0.0, -0.14, 0.0), minf(delta * 10.0, 1.0))
			body_pivot.rotation.x = lerpf(body_pivot.rotation.x, 0.16, minf(delta * 10.0, 1.0))
			body_pivot.rotation.z = lerpf(body_pivot.rotation.z, sin(_state_time * 13.5) * 0.08, minf(delta * 12.0, 1.0))
		else:
			body_pivot.position = body_pivot.position.lerp(Vector3.ZERO, minf(delta * 10.0, 1.0))
			body_pivot.rotation = body_pivot.rotation.lerp(Vector3.ZERO, minf(delta * 10.0, 1.0))
	if anim == null or state == State.DEAD or _supernova_active:
		return
	if state == State.STUN:
		if anim.has_animation(&"Idle"):
			anim.speed_scale = 0.42
			if anim.current_animation != &"Idle":
				anim.play(&"Idle", 0.12)
		return
	if state == State.ATTACK or state == State.WINDUP:
		return
	var target_clip := &"Run" if speed > 0.6 else &"Idle"
	if anim.has_animation(target_clip) and anim.current_animation != target_clip:
		anim.speed_scale = (1.15 if boss_phase >= 2 else 1.0) if target_clip == &"Run" else 1.0
		anim.play(target_clip, 0.14)


# ------------------------------------------------------------------ Nhận sát thương, Giáp Bão Cát & Khắc chế Quạt

func _watch_fan_swing(delta: float) -> void:
	var f := _player as Foxy3D
	if f == null or f.fsm == null:
		_fan_fresh = true
		return
	var atk = f.fsm.states.attack
	if f.fsm.current_state != atk:
		_fan_rest_t += delta
		return
	if _fan_rest_t > 0.0:
		_fan_fresh = _fan_rest_t >= FAN_REST_BEFORE
		_fan_rest_t = 0.0
	elif atk.combo_index > 0:
		_fan_fresh = false


## Nhát Quạt chạm Sóng Cát có phải nhát canh đúng nhịp không (Hold / E Lốc / Dash luôn tính hoàn hảo!)
func is_fan_swing_fresh() -> bool:
	var f := _player as Foxy3D
	if f == null or f.fsm == null:
		return true
	if f.fsm.current_state != f.fsm.states.attack:
		return true
	return _fan_fresh and f.fsm.states.attack.combo_index == 0


func _is_fan_tornado_nearby() -> bool:
	if not is_inside_tree() or get_tree() == null:
		return false
	for t in get_tree().get_nodes_in_group("fan_tornado"):
		if t is Node3D and is_instance_valid(t):
			var d := (t as Node3D).global_position - global_position
			d.y = 0.0
			if d.length() <= 6.8:
				return true
	return false


func is_sand_shroud_active() -> bool:
	return _sand_shroud_active


func _tick_sand_shroud(delta: float) -> void:
	if _sand_shroud_vuln_timer > 0.0:
		_sand_shroud_vuln_timer = maxf(0.0, _sand_shroud_vuln_timer - delta)
	if boss_phase >= 2 and not _sand_shroud_active and not _supernova_active and state != State.STUN and state != State.DEAD:
		if _sand_shroud_regen_timer > 0.0:
			_sand_shroud_regen_timer -= delta
			if _sand_shroud_regen_timer <= 0.0:
				_activate_sand_shroud(false)


func _activate_sand_shroud(announce: bool = true) -> void:
	if state == State.DEAD:
		return
	_sand_shroud_active = true
	_sand_shroud_wind_hits = 0
	_sand_shroud_vuln_timer = 0.0
	_sand_shroud_regen_timer = 0.0
	if _sand_shroud_vfx != null:
		_sand_shroud_vfx.visible = true
	sand_shroud_changed.emit(true)
	if announce:
		get_tree().call_group("hud", "flash_message", "Bão Cát Hộ Thân (-30% ST)! Dùng QUẠT thổi tan để phá giáp & làm choáng!", 3.0)


func _break_sand_shroud() -> void:
	_sand_shroud_active = false
	_sand_shroud_wind_hits = 0
	_sand_shroud_vuln_timer = sand_shroud_vuln_duration
	_sand_shroud_regen_timer = sand_shroud_regen_time
	if _sand_shroud_vfx != null:
		_sand_shroud_vfx.visible = false
	sand_shroud_changed.emit(false)
	var host: Node = get_parent() if get_parent() != null else self
	SPHINX_VFX.spawn_sand_shroud_break_vfx(host, global_position)
	Sfx.play_3d(&"fan_wind_wave", global_position, 1.1, 0.04, 1.22)
	Sfx.play_3d(&"sword_storm_explode", global_position, 0.5, 0.05, 1.18)
	flash(SPHINX_VFX.WIND_CYAN, 0.22)
	shake_camera(0.22)
	get_tree().call_group("hud", "pop_text", global_position + Vector3.UP * 3.1, "TAN BÃO!", SPHINX_VFX.WIND_CYAN, 26)
	_enter_sphinx_stun(1.4, "TAN BÃO! Nhân Sư mất Giáp Bão Cát (+25% sát thương trong 5.5s)!", true)


func _apply_wind_to_sand_shroud(is_heavy_wind: bool) -> void:
	if not _sand_shroud_active:
		return
	if not is_heavy_wind and _wind_react_cd > 0.0:
		return
	_wind_react_cd = 0.20
	var gain := sand_shroud_wind_hits_needed if is_heavy_wind else 1
	_sand_shroud_wind_hits += gain
	if _sand_shroud_wind_hits >= sand_shroud_wind_hits_needed:
		_break_sand_shroud()
	else:
		flash(SPHINX_VFX.WIND_CYAN, 0.12)
		Sfx.play_3d(&"fan_swing", global_position, 0.4, 0.06, 1.35)
		var rem := maxi(sand_shroud_wind_hits_needed - _sand_shroud_wind_hits, 1)
		get_tree().call_group("hud", "pop_text", global_position + Vector3.UP * 2.8, "RẠN BÃO (%d)" % rem, SPHINX_VFX.WIND_CYAN, 20)


func _interrupt_pounce_by_wind(vel: Vector3) -> void:
	_skill_hit_done = true
	_pounce_airborne = false
	_outer_ring_pending = false
	if _pounce_ring != null:
		_pounce_ring.visible = false
	if _outer_ring_mesh != null:
		_outer_ring_mesh.visible = false
	var host: Node = get_parent() if get_parent() != null else self
	SPHINX_VFX.spawn_air_interrupt_vfx(host, global_position)
	Sfx.play_3d(&"fan_wind_wave", global_position, 1.2, 0.04, 1.15)
	Sfx.play_3d(&"hammer_slam", global_position, 0.6, 0.06, 0.92)
	flash(SPHINX_VFX.WIND_CYAN, 0.22)
	shake_camera(0.24)
	get_tree().call_group("hud", "pop_text", global_position + Vector3.UP * 3.1, "LỆCH CÁNH!", SPHINX_VFX.WIND_CYAN, 26)
	var dir := Vector3(vel.x, 0.0, vel.z)
	_apply_bonus_counter_damage(float(air_interrupt_damage), dir.normalized() if dir.length_squared() > 0.01 else -forward())
	if state != State.DEAD:
		_enter_sphinx_stun(air_interrupt_stun, "LỆCH CÁNH! Gió Quạt đã quật ngã Nhân Sư giữa không trung!")


func _enter_sphinx_stun(duration: float, banner_msg: String = "", bypass_immunity: bool = false) -> void:
	if state == State.DEAD or _supernova_active:
		return
	if not bypass_immunity and _wind_stun_immune_timer > 0.0:
		return
	_wind_stun_immune_timer = wind_stun_immunity_sec
	_hide_wave_lane()
	_pounce_airborne = false
	_outer_ring_pending = false
	if _pounce_ring != null:
		_pounce_ring.visible = false
	if _outer_ring_mesh != null:
		_outer_ring_mesh.visible = false
	set_tint(Color.WHITE, 0.0)
	_skill = _pick_next_skill()
	_react_stun(duration, true)
	if banner_msg != "":
		get_tree().call_group("hud", "flash_message", banner_msg, 2.4)


## Khắc chế riêng của QUẠT (`fan_push` / `fan_pull`): cắt đà bay vồ (Hold / E Lốc) & thổi tan Giáp Bão Cát P2.
## Luôn trả về true để Nhân Sư giữ miễn nhiễm xô đẩy / hất tung của boss!
func weapon_react(kind: StringName, vel: Vector3, stun_hint := 0.0) -> bool:
	if state == State.DEAD or not active or _supernova_active:
		return true
	if kind in [&"fan_push", &"fan_pull"]:
		# Hold Quạt: stun_hint = 0.38; E Lốc Xoáy: fan_pull; Dash Quạt: stun_hint = 0.65 (không tự cắt đà Pounce!)
		var is_skill_wind := (kind == &"fan_pull") or (stun_hint >= 0.36 and stun_hint <= 0.45)
		var is_heavy_wind := is_skill_wind or stun_hint >= 0.55 or vel.length() >= 19.0
		if is_skill_wind and _wind_stun_immune_timer <= 0.0 and state == State.ATTACK and _skill == SphinxSkill.POUNCE_SLAM and _pounce_airborne and not _skill_hit_done:
			_interrupt_pounce_by_wind(vel)
			return true
		if _sand_shroud_active:
			_apply_wind_to_sand_shroud(is_heavy_wind)
			return true
	return true


## Khi Sóng Cát bị Quạt phản ngược bay trúng Nhân Sư!
func on_reflected_sand_wave_hit(hit_dir: Vector3, batch_id: int) -> void:
	if state == State.DEAD or not active:
		return
	var host: Node = get_parent() if get_parent() != null else self
	SPHINX_VFX.spawn_reflected_wave_impact_vfx(host, global_position)
	Sfx.play_3d(&"sword_storm_explode", global_position, 0.9, 0.05, 1.15)
	flash(SPHINX_VFX.WIND_CYAN, 0.20)
	shake_camera(0.20)

	var taken := int(_wave_batch_dmg.get(batch_id, 0))
	var room := maxi(reflected_wave_batch_cap - taken, 0)
	var dmg_now := mini(reflected_wave_damage, room)
	_wave_batch_dmg[batch_id] = taken + dmg_now
	if dmg_now > 0:
		_apply_bonus_counter_damage(float(dmg_now), hit_dir)

	# Nếu đang có Giáp Bão Cát P2, ăn chính sóng cát phản cũng phá tan giáp ngay!
	if state != State.DEAD and _sand_shroud_active:
		_break_sand_shroud()
		return

	if state != State.DEAD and not _supernova_active and not bool(_wave_batch_stunned.get(batch_id, false)):
		_wave_batch_stunned[batch_id] = true
		_enter_sphinx_stun(reflected_wave_stun, "PHẢN GIÓ TRÚNG ĐÍCH! Nhân Sư choáng — lao lên xả sát thương!")


func _apply_bonus_counter_damage(amount: float, hit_dir: Vector3) -> void:
	if state == State.DEAD or amount <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	_freeze = 0.04
	_damage_number(amount, 0.0, false, true, false)
	_burst(SPHINX_VFX.WIND_CYAN, 10)
	_emit_hp()
	if hp <= 0.0:
		_cleanup_all_fx()
		boss_active_changed.emit(false)
		_die(hit_dir)
		return
	if boss_phase < 2 and hp <= max_hp * 0.30 and not _supernova_active:
		_enter_phase2()


func take_hit(amount: float, hit_dir: Vector3) -> void:
	if state == State.DEAD or not active:
		return
	var mult := 1.0
	var reduced_tag := false
	var bonus_tag := false
	if _supernova_active:
		# Lốc Xoáy Quạt thả giữa sân lúc chạy nấp trụ được rỉa đủ 100% sát thương!
		if _is_fan_tornado_nearby():
			mult = 1.0
		else:
			mult = 0.65
			reduced_tag = true
	elif _sand_shroud_active:
		mult = sand_shroud_damage_mult
		reduced_tag = true
	elif _sand_shroud_vuln_timer > 0.0:
		mult = sand_shroud_broken_vuln_mult
		bonus_tag = true

	var dealt := maxf(amount * mult, 0.0)
	hp = maxf(0.0, hp - dealt)
	ENEMY_SFX.hit(self, reduced_tag)
	flash(SPHINX_VFX.WIND_CYAN if bonus_tag else Color(1.0, 0.94, 0.82), 0.09)
	_freeze = 0.03
	shake_camera(0.06)
	if dealt > 0.0:
		_damage_number(dealt, 0.0, reduced_tag, bonus_tag, false)
	_burst(SPHINX_VFX.WIND_CYAN if bonus_tag else (SPHINX_VFX.AMETHYST_CORE if boss_phase >= 2 else SPHINX_VFX.ROYAL_GOLD), 5)
	_emit_hp()

	if hp <= 0.0:
		_cleanup_all_fx()
		boss_active_changed.emit(false)
		_die(hit_dir)
		return

	# Với 300 HP: mốc 55% sẽ kích hoạt Supernova #1 rồi sang Phase 2 ngay sau khi nổ;
	# chỉ nhảy thẳng Phase 2 nếu Supernova #1 đã qua hoặc người chơi burst tụt sâu <= 30% HP!
	if boss_phase < 2 and not _supernova_active and ((_supernova_mid_triggered and hp <= max_hp * 0.55) or hp <= max_hp * 0.30):
		_enter_phase2()


func _enter_phase2() -> void:
	if boss_phase >= 2:
		return
	boss_phase = 2
	_pending_phase2_after_nova = false
	move_speed = 6.5
	recover_time = 0.62
	attack_cooldown = 0.28
	if _enrage_light != null:
		_enrage_light.visible = true
		_enrage_light.light_energy = 2.6
	if _enrage_ring != null:
		_enrage_ring.visible = true
	if get_parent() != null:
		SPHINX_VFX.spawn_phase2_enrage_burst(get_parent(), global_position)
	flash(SPHINX_VFX.AMETHYST_CORE, 0.30)
	Sfx.play_3d(&"boss_roar", global_position, 1.2, 0.04, 0.92)
	shake_camera(0.26)
	phase_changed.emit(2)
	_activate_sand_shroud(false)
	get_tree().call_group("hud", "flash_message", "Nhân Sư Cuồng Nộ + Bão Cát Hộ Thân (-30% ST)! Dùng QUẠT thổi tan để phá giáp!", 3.2)


# ------------------------------------------------------------------ AI chọn chiêu & di chuyển

func _do_chase(delta: float) -> Vector3:
	if _player == null or not is_instance_valid(_player):
		_player = _find_player()
		if _player == null:
			return Vector3.ZERO
	var to := _to_player()
	to.y = 0.0
	var dist := to.length()
	face(to)

	# Với 300 HP: 1 mốc Quang Pháo giữa trận ở <= 55% HP (sau đó sang Phase 2 ngay),
	# và chỉ gồng thêm lần 2 nếu trận kéo dài hết cooldown 22s ở Phase 2!
	var should_nova := false
	if not _supernova_mid_triggered and hp <= max_hp * 0.55:
		_supernova_mid_triggered = true
		if boss_phase < 2:
			_pending_phase2_after_nova = true
		should_nova = true
	elif boss_phase >= 2 and _supernova_cd <= 0.0 and hp > max_hp * 0.12:
		should_nova = true

	if should_nova and _can_start_attack():
		trigger_solar_supernova()
		return Vector3.ZERO

	var desired_range := _skill_desired_range(_skill)
	if dist <= desired_range and _can_start_attack():
		_set_state(State.WINDUP)
		_windup_start()
		return Vector3.ZERO

	if dist > 2.2:
		return to.normalized() * move_speed
	return Vector3.ZERO


func _do_return(_delta: float) -> Vector3:
	if _player != null:
		_set_state(State.CHASE)
	return Vector3.ZERO


func _skill_desired_range(s: SphinxSkill) -> float:
	match s:
		SphinxSkill.CLAW_SWIPE:
			return 5.2
		SphinxSkill.POUNCE_SLAM:
			return 12.6
		SphinxSkill.WING_SAND_WAVE:
			return 14.5
		SphinxSkill.WING_SAND_TORNADO:
			return 15.5
	return 14.0


func _pick_next_skill() -> SphinxSkill:
	var dist := _to_player().length() if _player != null else 8.0
	var pool: Array[SphinxSkill] = []
	var allow_wing := _wing_skill_cd <= 0.0

	if not allow_wing:
		# Trong cooldown chiêu cánh tầm xa: ép áp sát spam đánh tay Cào Móng & Nhảy Vồ liên tục!
		if dist <= 5.8:
			pool = [SphinxSkill.CLAW_SWIPE, SphinxSkill.CLAW_SWIPE, SphinxSkill.CLAW_SWIPE, SphinxSkill.POUNCE_SLAM]
		else:
			pool = [SphinxSkill.POUNCE_SLAM, SphinxSkill.POUNCE_SLAM, SphinxSkill.CLAW_SWIPE]
	else:
		if dist <= 5.8:
			pool = [
				SphinxSkill.CLAW_SWIPE, SphinxSkill.CLAW_SWIPE, SphinxSkill.CLAW_SWIPE,
				SphinxSkill.POUNCE_SLAM, SphinxSkill.POUNCE_SLAM,
				SphinxSkill.WING_SAND_TORNADO,
				SphinxSkill.WING_SAND_WAVE,
			]
		elif dist <= 10.5:
			pool = [
				SphinxSkill.POUNCE_SLAM, SphinxSkill.POUNCE_SLAM, SphinxSkill.POUNCE_SLAM,
				SphinxSkill.CLAW_SWIPE,
				SphinxSkill.WING_SAND_TORNADO, SphinxSkill.WING_SAND_TORNADO,
				SphinxSkill.WING_SAND_WAVE,
			]
		else:
			pool = [
				SphinxSkill.POUNCE_SLAM, SphinxSkill.POUNCE_SLAM, SphinxSkill.POUNCE_SLAM,
				SphinxSkill.WING_SAND_TORNADO, SphinxSkill.WING_SAND_TORNADO,
				SphinxSkill.WING_SAND_WAVE,
			]

	var filtered: Array[SphinxSkill] = []
	for s in pool:
		# Cho phép Cào Tay đánh 2 nhịp liên tiếp để tạo áp lực cận chiến, các chiêu khác không lặp 2 lần liền!
		if s == SphinxSkill.CLAW_SWIPE:
			if _claw_streak < 2:
				filtered.append(s)
		elif s != _last_skill:
			filtered.append(s)
	if filtered.is_empty():
		filtered = pool
	var chosen := filtered[_rng_local.randi() % filtered.size()]
	if chosen == SphinxSkill.CLAW_SWIPE:
		_claw_streak += 1
	else:
		_claw_streak = 0
	_last_skill = chosen
	return chosen


# ------------------------------------------------------------------ Thực thi 3 đòn chiến đấu (Claw / Pounce / WingSandWave)

func _windup_start() -> void:
	# Dùng pha WINDUP rất ngắn (0.04s) để chuyển ngay sang State.ATTACK nơi clip animation gốc chạy trọn vẹn!
	windup_time = 0.04
	velocity.x = 0.0
	velocity.z = 0.0
	_knock = Vector3.ZERO
	if _ring != null:
		_ring.visible = false
	var to := _to_player()
	to.y = 0.0
	_skill_dir = to.normalized() if to.length_squared() > 0.001 else forward()
	face(_skill_dir)


func _windup_update(_delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_knock = Vector3.ZERO
	if _ring != null:
		_ring.visible = false
	set_tint(Color.WHITE, 0.0)


func _attack_start() -> void:
	_skill_elapsed = 0.0
	_skill_hit_done = false
	_skill_secondary_done = false
	_claw_glint_shown = false
	_pounce_airborne = false
	velocity.x = 0.0
	velocity.z = 0.0
	_knock = Vector3.ZERO
	set_tint(Color.WHITE, 0.0)

	var to := _to_player()
	to.y = 0.0
	if to.length_squared() > 0.001:
		_skill_dir = to.normalized()
	face(_skill_dir)

	var spd := 1.05 if boss_phase == 1 else 1.18
	match _skill:
		SphinxSkill.CLAW_SWIPE:
			_skill_dur = 1.24 / spd
			_play_clip(&"Attack_ClawSwipe", spd)
			Sfx.play_3d(&"fan_tornado", global_position, -7.0, 0.06, 1.15)
		SphinxSkill.POUNCE_SLAM:
			_skill_dur = 1.52 / spd
			_play_clip(&"Attack_Pounce", spd)
			_pounce_start = global_position
			_pounce_target = _compute_pounce_target()
			if _pounce_ring != null:
				_pounce_ring.visible = true
				_pounce_ring.global_position = Vector3(_pounce_target.x, 0.07, _pounce_target.z)
				_pounce_ring.scale = Vector3(0.45, 1.0, 0.45)
			Sfx.play_3d(&"boss_roar", global_position, -5.0, 0.05, 1.25)
		SphinxSkill.WING_SAND_WAVE:
			_skill_dur = 1.84 / spd
			_play_clip(&"Attack_WingSandWave", spd)
			_show_wave_lane(_skill_dir, false)
			Sfx.play_3d(&"fan_tornado", global_position, -4.0, 0.05, 0.85)
		SphinxSkill.WING_SAND_TORNADO:
			_skill_dur = 1.78 / spd
			_play_clip(&"Attack_WingSandWave", spd * 1.04)
			_show_wave_lane(_skill_dir, true)
			Sfx.play_3d(&"fan_tornado", global_position, -2.0, 0.05, 1.08)


func _play_clip(clip: StringName, spd: float) -> void:
	if anim == null or not anim.has_animation(clip):
		return
	anim.speed_scale = spd
	anim.play(clip, 0.08)
	anim.seek(0.0, true)


func _attack_update(delta: float) -> Vector3:
	# Phanh cứng vận tốc ngang trong suốt mọi đòn đánh (tránh trượt quán tính từ pha CHASE do attack_controls_velocity = true!)
	velocity.x = 0.0
	velocity.z = 0.0
	_knock = Vector3.ZERO
	_skill_elapsed += delta
	var spd := 1.05 if boss_phase == 1 else 1.18
	var t_clip := _skill_elapsed * spd   # thời gian thực tương ứng với timeline gốc (30 FPS) của clip!

	match _skill:
		SphinxSkill.CLAW_SWIPE:
			# Bám hướng Foxy trong 0.36s đầu khi đang giơ chân, khóa hướng ở 0.36s để người chơi lướt né!
			if t_clip < 0.36 and _player != null:
				var to := _to_player()
				to.y = 0.0
				if to.length_squared() > 0.001:
					_skill_dir = to.normalized()
					face(_skill_dir)
			if not _claw_glint_shown and t_clip >= 0.40:
				_claw_glint_shown = true
				set_tint(SPHINX_VFX.ROYAL_GOLD, 0.45)
				Sfx.play_3d(&"hammer_charge_tier", global_position, -5.0, 0.05, 1.18)
			if not _skill_hit_done and t_clip >= 0.60:
				_skill_hit_done = true
				set_tint(Color.WHITE, 0.0)
				var host: Node = get_parent() if get_parent() != null else self
				SPHINX_VFX.spawn_claw_slash_vfx(host, global_position, _skill_dir, boss_phase >= 2)
				Sfx.play_3d(&"fan_wind_wave", global_position, 0.5, 0.06, 1.12)
				shake_camera(0.14)
				var claw_reach := 5.2 if boss_phase == 1 else 5.65
				var claw_angle := 62.0 if boss_phase == 1 else 68.0
				_try_cone_hit(claw_reach, claw_angle, claw_damage + (2 if boss_phase >= 2 else 0))

		SphinxSkill.POUNCE_SLAM:
			# Pha 1 (0.0 .. 0.42s): Rình thấp bám mục tiêu nhẹ & phóng to vòng cảnh báo điểm rơi
			if t_clip < 0.42:
				_pounce_airborne = false
				if t_clip < 0.34 and _player != null:
					_pounce_target = _compute_pounce_target()
					var to_t := _pounce_target - global_position
					to_t.y = 0.0
					if to_t.length_squared() > 0.001:
						_skill_dir = to_t.normalized()
						face(_skill_dir)
				if _pounce_ring != null:
					var prog := clampf(t_clip / 0.42, 0.0, 1.0)
					_pounce_ring.global_position = Vector3(_pounce_target.x, 0.07, _pounce_target.z)
					var rs := lerpf(0.42, 1.0, prog)
					_pounce_ring.scale = Vector3(rs, 1.0, rs)
			# Pha 2 (0.42 .. 1.04s): Bay vồ trên không — Gió Mạnh của Quạt (Hold/E/Dash) có thể cắt đà "LỆCH CÁNH!"
			elif t_clip < 1.04:
				_pounce_airborne = true
				if not _skill_secondary_done and t_clip >= 0.48:
					_skill_secondary_done = true
					_pounce_start = global_position
					Sfx.play_3d(&"fan_wind_wave", global_position, 0.2, 0.05, 0.88)
				if _skill_secondary_done:
					var u := clampf((t_clip - 0.48) / 0.56, 0.0, 1.0)
					var ease_u := u * u * (3.0 - 2.0 * u)
					var nx := lerpf(_pounce_start.x, _pounce_target.x, ease_u)
					var nz := lerpf(_pounce_start.z, _pounce_target.z, ease_u)
					var clamped := _clamp_arena(Vector3(nx, global_position.y, nz))
					global_position.x = clamped.x
					global_position.z = clamped.z
				if _pounce_ring != null:
					_pounce_ring.scale = Vector3.ONE
			# Pha 3 (1.04s): Dậm chấn động mặt cát!
			elif not _skill_hit_done:
				_pounce_airborne = false
				_skill_hit_done = true
				if _pounce_ring != null:
					_pounce_ring.visible = false
				var host: Node = get_parent() if get_parent() != null else self
				var dmg_p := pounce_damage + (2 if boss_phase >= 2 else 0)
				SPHINX_VFX.spawn_pounce_slam_vfx(host, global_position, pounce_slam_radius, boss_phase >= 2)
				Sfx.play_3d(&"hammer_slam", global_position, 1.2, 0.05, 0.82)
				shake_camera(0.24)
				try_hit_player(pounce_slam_radius, dmg_p)
				# Phase 2: nổ thêm vòng sóng ngoài (4.4m -> 8.6m sau 0.55s) ép người chơi áp sát vào trong hoặc nhảy né!
				if boss_phase >= 2:
					_outer_ring_pending = true
					_outer_ring_timer = 0.55
					_outer_ring_center = global_position
					if _outer_ring_mesh != null:
						_outer_ring_mesh.visible = true
						_outer_ring_mesh.global_position = Vector3(_outer_ring_center.x, 0.08, _outer_ring_center.z)
						_outer_ring_mesh.scale = Vector3(pounce_slam_radius, 1.0, pounce_slam_radius)

		SphinxSkill.WING_SAND_WAVE:
			# Bám hướng trong 0.55s đầu lúc đang giơ cao 2 cánh lên trời, sau đó khóa hướng báo rõ đường gió
			if t_clip < 0.55 and _player != null:
				var to := _to_player()
				to.y = 0.0
				if to.length_squared() > 0.001:
					_skill_dir = to.normalized()
					face(_skill_dir)
					_show_wave_lane(_skill_dir, false)
			# Đúng frame 24-26 (t = 0.84s): Đập mạnh 2 cánh về trước phóng quạt Sóng Cát (không kèm vòng tròn 360° của Pharaoh)!
			if not _skill_hit_done and t_clip >= 0.84:
				_skill_hit_done = true
				_hide_wave_lane()
				var host: Node = get_parent() if get_parent() != null else self
				SPHINX_VFX.spawn_wing_gust_burst(host, global_position, _skill_dir, boss_phase >= 2)
				var cnt := 3 if boss_phase == 1 else 5
				var spr := 46.0 if boss_phase == 1 else 74.0
				var dmg_w := wave_damage + (2 if boss_phase >= 2 else 0)
				_spawn_sand_wave_fan(cnt, spr, wave_fan_speed, 24.0, dmg_w, boss_phase >= 2)
				shake_camera(0.18)

		SphinxSkill.WING_SAND_TORNADO:
			# Bám hướng trong 0.50s đầu lúc giơ cánh tụ xoáy, sau đó KHÓA HƯỚNG để player nhìn kịp và né sang ngang!
			if t_clip < 0.50 and _player != null:
				var to := _to_player()
				to.y = 0.0
				if to.length_squared() > 0.001:
					_skill_dir = to.normalized()
					face(_skill_dir)
					_show_wave_lane(_skill_dir, true)
			if not _skill_hit_done and t_clip >= 0.82:
				_skill_hit_done = true
				_hide_wave_lane()
				var host: Node = get_parent() if get_parent() != null else self
				# Chỉ bung vòng xoáy tụ khí Tím-Đỏ + Gió Xoáy (KHÔNG lẫn 2 lưỡi sóng của Sóng Cát!)
				SPHINX_VFX.spawn_tornado_cast_vortex(host, global_position, _skill_dir, boss_phase >= 2)
				_spawn_sand_tornado_volley(boss_phase >= 2)
				shake_camera(0.20)

	if _skill_elapsed >= _skill_dur:
		_finish_standard_skill()
	return Vector3.ZERO


func _finish_standard_skill() -> void:
	set_tint(Color.WHITE, 0.0)
	velocity.x = 0.0
	velocity.z = 0.0
	_knock = Vector3.ZERO
	_pounce_airborne = false
	if _pounce_ring != null:
		_pounce_ring.visible = false
	_hide_wave_lane()
	# Đặt cooldown chiêu vỗ cánh SAU KHI kết thúc đòn để đảm bảo ít nhất 2-3 đòn Cào/Vồ giữa 2 lần vỗ cánh!
	if _skill == SphinxSkill.WING_SAND_WAVE or _skill == SphinxSkill.WING_SAND_TORNADO:
		_wing_skill_cd = 5.5 if boss_phase == 1 else 4.5
	recover_time = 0.82 if boss_phase == 1 else 0.58
	_skill = _pick_next_skill()
	end_attack()


func _try_cone_hit(reach: float, half_angle_deg: float, dmg_v: int) -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	var to := _player.global_position - global_position
	if absf(to.y) > 2.2:
		return false
	to.y = 0.0
	var dist := to.length()
	if dist > reach:
		return false
	if dist > 0.4:
		var cos_ang := to.normalized().dot(_skill_dir)
		if cos_ang < cos(deg_to_rad(half_angle_deg)):
			return false
	hurt_player(dmg_v)
	return true


func _compute_pounce_target() -> Vector3:
	if _player == null:
		return _clamp_arena(global_position + forward() * 6.5)
	var to := _player.global_position - global_position
	to.y = 0.0
	var d := clampf(to.length(), 3.2, 11.2)
	var dir := to.normalized() if to.length_squared() > 0.001 else forward()
	var cand := _clamp_arena(global_position + dir * d)
	# Tránh đáp chồng lên tâm 4 cột đá che chắn
	for cp in get_tree().get_nodes_in_group(&"solar_cover_pillar"):
		if cp is Node3D:
			var cp_pos := (cp as Node3D).global_position
			var diff := Vector2(cand.x - cp_pos.x, cand.z - cp_pos.z)
			if diff.length() < 3.1:
				var push := diff.normalized() if diff.length_squared() > 0.001 else Vector2(1.0, 0.0)
				cand.x = cp_pos.x + push.x * 3.1
				cand.z = cp_pos.z + push.y * 3.1
	return _clamp_arena(cand)


func _show_wave_lane(dir: Vector3, is_tornado: bool = false) -> void:
	if _wave_lane == null:
		return
	var len_m := 17.5 if is_tornado else 16.0
	var w_m := (3.4 if boss_phase == 1 else 5.2) if is_tornado else (4.4 if boss_phase == 1 else 6.2)
	_wave_lane.visible = true
	_wave_lane.scale = Vector3(w_m, 1.0, len_m)
	_wave_lane.rotation.y = atan2(dir.x, dir.z)
	_wave_lane.position = dir * (len_m * 0.5 + 1.0) + Vector3(0.0, 0.06, 0.0)
	if _wave_lane_mat != null:
		if is_tornado:
			_wave_lane_mat.set_shader_parameter("color_core", SPHINX_VFX.AMETHYST_CORE if boss_phase == 1 else SPHINX_VFX.SOLAR_PLASMA)
			_wave_lane_mat.set_shader_parameter("color_edge", SPHINX_VFX.AMETHYST_DEEP if boss_phase == 1 else SPHINX_VFX.SOLAR_CRIMSON)
			_wave_lane_mat.set_shader_parameter("scroll_speed", Vector2(0.0, -5.8))
		else:
			_wave_lane_mat.set_shader_parameter("color_core", SPHINX_VFX.SOLAR_CORE if boss_phase >= 2 else SPHINX_VFX.ROYAL_GOLD)
			_wave_lane_mat.set_shader_parameter("color_edge", SPHINX_VFX.SOLAR_PLASMA if boss_phase >= 2 else SPHINX_VFX.AMETHYST_CORE)
			_wave_lane_mat.set_shader_parameter("scroll_speed", Vector2(0.0, -3.5))


func _hide_wave_lane() -> void:
	if _wave_lane != null:
		_wave_lane.visible = false


# ------------------------------------------------------------------ Sóng Cát lưỡi liềm (Quạt phản/chém tan!) & Sóng tròn 360°

func _spawn_sand_wave_fan(count: int, spread_deg: float, speed_v: float, max_dist: float, dmg_v: int, is_enraged: bool) -> void:
	var host: Node = get_parent() if get_parent() != null else self
	var base_dir := _skill_dir if _skill_dir.length_squared() > 0.001 else forward()
	var step_rad := deg_to_rad(spread_deg / float(maxi(count - 1, 1))) if count > 1 else 0.0
	var start_rad := -deg_to_rad(spread_deg * 0.5) if count > 1 else 0.0
	_wave_batch_seq += 1
	var batch_id := _wave_batch_seq
	_wave_batch_dmg[batch_id] = 0
	_wave_batch_stunned[batch_id] = false
	Sfx.play_3d(&"fan_wind_wave", global_position, 0.8, 0.05, 0.96 if is_enraged else 0.86)

	for i in range(count):
		var dir := base_dir.rotated(Vector3.UP, start_rad + step_rad * float(i)).normalized()
		var start_pos := _clamp_arena(global_position + dir * 1.8) + Vector3(0.0, 0.30, 0.0)

		# Kiểm tra vật cản (cột đá / tường phòng) chặn sóng cát
		var actual_dist := max_dist
		if is_inside_tree() and get_world_3d() != null:
			var space := get_world_3d().direct_space_state
			if space != null:
				var ex: Array[RID] = [get_rid()]
				if _player is CollisionObject3D and is_instance_valid(_player):
					ex.append((_player as CollisionObject3D).get_rid())
				var rres := BOSS_VFX.supernova_ray(space, Vector3(start_pos.x, 1.0, start_pos.z), Vector3(start_pos.x + dir.x * max_dist, 1.0, start_pos.z + dir.z * max_dist), ex)
				if bool(rres.get("hit", false)):
					var hp3: Vector3 = rres["position"]
					actual_dist = maxf(Vector2(hp3.x - start_pos.x, hp3.z - start_pos.z).length() - 0.75, 0.2)

		var proj := SphinxSandWave.new()
		proj.name = "SphinxWave_%d" % _rng_local.randi_range(100, 9999)
		host.add_child(proj)
		_register_fx(proj)
		proj.launch(self, _player, start_pos, dir, speed_v, actual_dist, dmg_v, is_enraged, batch_id)


func _spawn_sand_tornado_volley(is_enraged: bool) -> void:
	var host: Node = get_parent() if get_parent() != null else self
	var base_dir := _skill_dir if _skill_dir.length_squared() > 0.001 else forward()
	var angles_deg: Array[float] = [0.0]
	if is_enraged:
		angles_deg = [-17.0, 17.0]
	var move_spd := tornado_speed_p2 if is_enraged else tornado_speed_p1
	var life_sec := tornado_duration_p2 if is_enraged else tornado_duration_p1
	var dmg_t := tornado_damage + (2 if is_enraged else 0)
	Sfx.play_3d(&"fan_tornado", global_position, 1.0, 0.05, 1.12 if is_enraged else 0.98)

	for a_deg in angles_deg:
		var dir := base_dir.rotated(Vector3.UP, deg_to_rad(a_deg)).normalized()
		var start_pos := _clamp_arena(global_position + dir * 2.1)
		start_pos.y = global_position.y
		var torn := SphinxSandTornado.new()
		torn.name = "SphinxTornado_%d" % _rng_local.randi_range(100, 9999)
		host.add_child(torn)
		_register_fx(torn)
		torn.launch(self, _player, start_pos, dir, move_spd, life_sec, dmg_t, is_enraged)


func _tick_outer_pounce_ring(delta: float) -> void:
	if not _outer_ring_pending:
		return
	_outer_ring_timer -= delta
	if _outer_ring_mesh != null:
		var prog := 1.0 - clampf(_outer_ring_timer / 0.55, 0.0, 1.0)
		var rr := lerpf(pounce_slam_radius, pounce_slam_radius + 4.4, prog)
		_outer_ring_mesh.scale = Vector3(rr, 1.0, rr)
	if _outer_ring_timer <= 0.0:
		_outer_ring_pending = false
		if _outer_ring_mesh != null:
			_outer_ring_mesh.visible = false
		if _player != null and is_instance_valid(_player):
			var rel := _player.global_position - _outer_ring_center
			if absf(rel.y) <= 1.4:
				var fd := Vector2(rel.x, rel.z).length()
				if fd >= pounce_slam_radius - 0.2 and fd <= pounce_slam_radius + 4.4:
					hurt_player(pounce_damage)
		var host: Node = get_parent() if get_parent() != null else self
		BOSS_VFX.spawn_slam_or_nova_impact(host, _outer_ring_center, pounce_slam_radius + 4.4, true, true)
		Sfx.play_3d(&"sword_storm_explode", _outer_ring_center, 0.8, 0.05, 0.90)
		shake_camera(0.20)


# ------------------------------------------------------------------ CHIÊU DẠY BÀI CHÍNH: QUANG PHÁO NHÂN SƯ 360°

func trigger_solar_supernova() -> void:
	if _supernova_active or state == State.DEAD:
		return
	_hide_wave_lane()
	_pounce_airborne = false
	if _pounce_ring != null:
		_pounce_ring.visible = false
	_release_token()
	set_tint(Color.WHITE, 0.0)
	_supernova_active = true
	_supernova_blasting = false
	_supernova_hit_dealt = false
	_supernova_block_fx_shown = false
	_supernova_timer = supernova_charge_p1 if boss_phase == 1 else supernova_charge_p2
	_supernova_notify_tick = 0.0
	velocity = Vector3.ZERO

	var host: Node = get_parent() if get_parent() != null else self
	if global_position.distance_to(arena_center) > 1.4:
		SPHINX_VFX.spawn_blink_sand_vortex(host, global_position, boss_phase >= 2)
	global_position = Vector3(arena_center.x, global_position.y, arena_center.z)
	SPHINX_VFX.spawn_blink_sand_vortex(host, arena_center, boss_phase >= 2)
	if _player != null:
		face(_to_player())
	else:
		face(front_dir)
	_facing = _target_facing
	if visual != null:
		visual.rotation.y = _facing

	_build_supernova_charge_fx()
	if anim != null and anim.has_animation(&"Attack_Supernova"):
		anim.speed_scale = 0.72
		anim.play(&"Attack_Supernova", 0.12)
		anim.seek(0.0, true)

	Sfx.play_3d(&"boss_roar", global_position, 1.3, 0.03, 0.96)
	Sfx.play_3d(&"hammer_charge_tier", global_position, 0.8, 0.04, 0.72)
	supernova_state_changed.emit(true, _supernova_timer, false)
	get_tree().call_group("hud", "flash_message", "NHÂN SƯ TỤ QUANG PHÁO 360°! Chạy nấp sau 1 trong 4 Trụ Đá để chắn tia sáng!", 3.2)


func _build_supernova_charge_fx() -> void:
	_cleanup_supernova_fx()
	var host: Node = get_parent() if get_parent() != null else self
	_supernova_root = Node3D.new()
	_supernova_root.name = "SphinxSupernovaVFX"
	host.add_child(_supernova_root)
	_supernova_root.global_position = arena_center

	# 1. Quả cầu Mặt Trời-Thạch Anh tụ lực trên cao giữa 2 cánh Nhân Sư
	_supernova_core = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 24
	sm.rings = 14
	_supernova_core.mesh = sm
	_supernova_core.position = Vector3(0.0, 4.6, 0.0)
	_supernova_core.scale = Vector3.ONE * 0.45
	_supernova_core_mat = BOSS_VFX.make_fireball_material(SPHINX_VFX.SOLAR_CORE, SPHINX_VFX.ROYAL_GOLD, SPHINX_VFX.AMETHYST_CORE, 0.06, 2.7)
	_supernova_core.material_override = _supernova_core_mat
	_supernova_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_supernova_root.add_child(_supernova_core)

	# 2. Cột Ki tụ lực thẳng đứng màu Vàng-Tím Hoàng Gia
	var ki_cyl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.9
	cm.bottom_radius = 1.9
	cm.height = 6.8
	cm.radial_segments = 24
	cm.cap_top = false
	cm.cap_bottom = false
	ki_cyl.mesh = cm
	_supernova_ki_mat = BOSS_VFX.make_ki_aura_material(SPHINX_VFX.SOLAR_CORE, SPHINX_VFX.AMETHYST_CORE, 0.78, 4.5)
	ki_cyl.material_override = _supernova_ki_mat
	ki_cyl.position = Vector3(0.0, 3.4, 0.0)
	ki_cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_supernova_root.add_child(ki_cyl)

	# 3. Vòng xoáy cổ ngữ mặt sàn tại tâm Nhân Sư
	_supernova_charge_ring = BOSS_VFX.make_ground_ring_mesh(4.8, {
		"color_core": SPHINX_VFX.SOLAR_CORE,
		"color_edge": SPHINX_VFX.AMETHYST_CORE,
		"alpha_strength": 1.0,
		"emission_boost": 2.4,
		"rot_speed": 5.0,
		"ring_radius": 0.88,
		"ring_width": 0.075,
		"swirl_arms": 10.0,
		"swirl_twist": 5.2,
		"inward_scroll": 3.2,
		"inner_mist": 0.42,
		"pulse_repeat": 2.5,
	})
	_supernova_charge_ring.position = Vector3(0.0, 0.09, 0.0)
	_supernova_root.add_child(_supernova_charge_ring)

	# 4. Vùng cảnh báo 360° cắt bóng thật sau 4 Trụ Đá (cùng hệ hình ảnh với Pharaoh Khafra!)
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	var excl: Array[RID] = [get_rid()]
	if _player is CollisionObject3D and is_instance_valid(_player):
		excl.append((_player as CollisionObject3D).get_rid())
	_supernova_vis = BOSS_VFX.sample_supernova_visibility(space, arena_center, 30.0, 360, excl)
	_supernova_warning_mi = BOSS_VFX.build_supernova_warning_mesh(_supernova_vis)
	_supernova_warning_mat = _supernova_warning_mi.material_override as ShaderMaterial
	if _supernova_warning_mat != null:
		_supernova_warning_mat.set_shader_parameter("fill_color", Color(0.86, 0.16, 0.28, 1.0))
		_supernova_warning_mat.set_shader_parameter("rim_color", Color(1.0, 0.72, 0.22, 1.0))
	_supernova_root.add_child(_supernova_warning_mi)


func _process_supernova(delta: float) -> void:
	_player = _find_player()
	_flash_update(delta)
	_supernova_timer = maxf(0.0, _supernova_timer - delta)

	if not _supernova_blasting:
		var total_c := supernova_charge_p1 if boss_phase == 1 else supernova_charge_p2
		var u := clampf(1.0 - (_supernova_timer / maxf(total_c, 0.1)), 0.0, 1.0)
		if _supernova_core != null:
			_supernova_core.scale = Vector3.ONE * lerpf(0.45, 2.25, u)
			_supernova_core.rotate_y(delta * 2.8)
		if _supernova_warning_mat != null:
			_supernova_warning_mat.set_shader_parameter("expand_radius", lerpf(0.02, 1.03, u))

		# Giữ nhịp gồng Sun-Halo (0.60s..1.50s) của clip Attack_Supernova cho tới lúc nổ!
		if anim != null and anim.has_animation(&"Attack_Supernova"):
			var anim_t := lerpf(0.0, 1.50, clampf(u * 1.15, 0.0, 1.0))
			if u > 0.45:
				anim_t = 1.05 + 0.35 * sin(u * PI * 4.0)
			anim.seek(anim_t, true)

		_supernova_notify_tick -= delta
		if _supernova_notify_tick <= 0.0:
			_supernova_notify_tick = 0.08
			supernova_state_changed.emit(true, _supernova_timer, false)

		if _supernova_timer <= 0.0:
			_start_supernova_blast()
	else:
		# Trong pha nổ (1.65s): nếu Foxy bước ra ngoài cột vẫn bị đánh 1 lần; nếu nấp yên sau cột thì hiện feedback chắn!
		var covered := _is_player_covered_by_pillar()
		if not covered and not _supernova_hit_dealt:
			_supernova_hit_dealt = true
			hurt_player(supernova_damage)
			shake_camera(0.32)
			get_tree().call_group("hud", "flash_message", "Trúng Quang Pháo (-%d HP)! Hãy chạy nấp sau 4 Trụ Đá!" % supernova_damage, 2.5)
		elif covered and not _supernova_block_fx_shown and _player != null:
			_supernova_block_fx_shown = true
			var host: Node = get_parent() if get_parent() != null else self
			SPHINX_VFX.spawn_pillar_block_feedback(host, _player.global_position)
			Sfx.play_3d(&"weapon_block", _player.global_position, 0.5, 0.05, 1.1)
			get_tree().call_group("hud", "flash_message", "Trụ Đá đã chắn Quang Pháo! Chuẩn bị lao lên phản công!", 2.2)

		if _supernova_timer <= 0.0:
			_finish_supernova()


func _start_supernova_blast() -> void:
	_supernova_blasting = true
	_supernova_timer = maxf(supernova_blast_duration, 0.2)
	supernova_state_changed.emit(true, 0.0, true)
	Sfx.play_3d(&"ult_big_explosion", global_position, 1.2, 0.04, 1.05)
	shake_camera(0.28)

	# Phát đoạn bung nổ + mệt rũ của clip Attack_Supernova (1.55s -> 2.77s)
	if anim != null and anim.has_animation(&"Attack_Supernova"):
		anim.speed_scale = 0.85
		anim.play(&"Attack_Supernova", 0.04)
		anim.seek(1.56, true)

	_spawn_supernova_blast_vfx()


func _spawn_supernova_blast_vfx() -> void:
	if _supernova_root == null or not is_instance_valid(_supernova_root):
		return
	if _supernova_warning_mi != null:
		_supernova_warning_mi.visible = false
	if _supernova_charge_ring != null:
		_supernova_charge_ring.visible = false

	var bl := OmniLight3D.new()
	bl.position = Vector3(0.0, 3.0, 0.0)
	bl.light_color = Color(1.0, 0.78, 0.36)
	bl.light_energy = 4.0
	bl.omni_range = 32.0
	bl.shadow_enabled = true
	_supernova_root.add_child(bl)

	if _supernova_vis.is_empty():
		var space := get_world_3d().direct_space_state if is_inside_tree() else null
		_supernova_vis = BOSS_VFX.sample_supernova_visibility(space, arena_center, 30.0, 360, [get_rid()])

	_supernova_volume_mi = BOSS_VFX.build_supernova_light_volume(_supernova_vis, 4.4)
	_supernova_volume_mat = _supernova_volume_mi.material_override as ShaderMaterial
	if _supernova_volume_mat != null:
		_supernova_volume_mat.set_shader_parameter("core_color", SPHINX_VFX.SOLAR_CORE)
		_supernova_volume_mat.set_shader_parameter("mid_color", SPHINX_VFX.ROYAL_GOLD)
		_supernova_volume_mat.set_shader_parameter("outer_color", SPHINX_VFX.AMETHYST_CORE)
		_supernova_volume_mat.set_shader_parameter("intensity", 1.35)
	_supernova_volume_mi.scale = Vector3(0.08, 0.65, 0.08)
	_supernova_root.add_child(_supernova_volume_mi)

	var vtw := _supernova_volume_mi.create_tween()
	vtw.tween_property(_supernova_volume_mi, "scale", Vector3.ONE, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	vtw.tween_interval(maxf(supernova_blast_duration - 0.42, 0.08))
	if _supernova_volume_mat != null:
		vtw.tween_method(func(a: float) -> void:
			if is_instance_valid(_supernova_volume_mat):
				_supernova_volume_mat.set_shader_parameter("fade_alpha", a)
		, 1.0, 0.0, 0.26)

	# Đốm lửa plasma tóe sáng dọc mặt trước của 4 Cột Đá khi chặn tia Quang Pháo
	var hit_pillar: Array = _supernova_vis.get("hit_pillar", [])
	var hit_positions: PackedVector3Array = _supernova_vis.get("hit_positions", PackedVector3Array())
	var last_idx := -99
	for i in range(hit_pillar.size()):
		if bool(hit_pillar[i]) and (i - last_idx) >= 7:
			last_idx = i
			var flare := MeshInstance3D.new()
			var fsm := SphereMesh.new()
			fsm.radius = 0.42
			fsm.height = 0.84
			fsm.radial_segments = 10
			fsm.rings = 8
			flare.mesh = fsm
			flare.material_override = BOSS_VFX.make_fireball_material(SPHINX_VFX.SOLAR_CORE, SPHINX_VFX.ROYAL_GOLD, SPHINX_VFX.AMETHYST_CORE, 0.14, float(i))
			flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_supernova_root.add_child(flare)
			flare.global_position = hit_positions[i] + Vector3(0.0, 0.55, 0.0)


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
	return bool(BOSS_VFX.supernova_ray(space, from, to, ex).get("cover", false))


func _finish_supernova() -> void:
	_supernova_active = false
	_supernova_blasting = false
	_supernova_cd = supernova_cooldown
	_cleanup_supernova_fx()
	supernova_state_changed.emit(false, 0.0, false)
	# Gom mượt mốc Phase 2 ngay sau lần Quang Pháo đầu tiên ở 55% HP!
	if _pending_phase2_after_nova and boss_phase < 2 and state != State.DEAD:
		_enter_phase2()
	# Cửa sổ mệt rũ 1.55s sau Quang Pháo cho người chơi lao ra phản công đã tay!
	recover_time = 1.55
	_skill = _pick_next_skill()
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


# ------------------------------------------------------------------ Dọn VFX & Gục ngã (Death)

func _clamp_arena(pos: Vector3) -> Vector3:
	return Vector3(
		clampf(pos.x, arena_min.x, arena_max.x),
		pos.y,
		clampf(pos.z, arena_min.y, arena_max.y)
	)


func _register_fx(n: Node) -> void:
	for i in range(_tracked_fx.size() - 1, -1, -1):
		if not is_instance_valid(_tracked_fx[i]):
			_tracked_fx.remove_at(i)
	_tracked_fx.append(n)


func _cleanup_all_fx() -> void:
	_cleanup_supernova_fx()
	_supernova_active = false
	_supernova_blasting = false
	_pounce_airborne = false
	_outer_ring_pending = false
	_sand_shroud_active = false
	if _pounce_ring != null:
		_pounce_ring.visible = false
	if _outer_ring_mesh != null:
		_outer_ring_mesh.visible = false
	if _enrage_ring != null:
		_enrage_ring.visible = false
	if _enrage_light != null:
		_enrage_light.visible = false
	if _sand_shroud_vfx != null:
		_sand_shroud_vfx.visible = false
	sand_shroud_changed.emit(false)
	_hide_wave_lane()
	for fx in _tracked_fx:
		if is_instance_valid(fx):
			fx.queue_free()
	_tracked_fx.clear()
	supernova_state_changed.emit(false, 0.0, false)


func _purify_model(_hit_dir: Vector3) -> void:
	_cleanup_all_fx()
	Sfx.play_3d(&"boss_roar", global_position, 1.1, 0.04, 0.78)
	shake_camera(0.24)
	if get_parent() != null:
		SPHINX_VFX.spawn_phase2_enrage_burst(get_parent(), global_position)
	if anim != null and anim.has_animation(&"Death"):
		anim.speed_scale = 1.0
		anim.play(&"Death", 0.10)
		anim.seek(0.0, true)

	# Cho chạy hết trọn vẹn clip Death (1.83s nằm gục dáng Nhân Sư Giza) rồi tan sáng vàng-tím!
	var tw := create_tween()
	tw.tween_interval(1.95)
	tw.tween_method(func(v: float) -> void:
		set_tint(SPHINX_VFX.ROYAL_GOLD, sin(v * PI) * 1.45)
	, 0.0, 1.0, 0.65)
	tw.tween_property(visual, "scale", Vector3.ZERO, 0.40).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		purified.emit(self)
		queue_free()
	)


# ------------------------------------------------------------------ Inner Class: Sóng Cát có thể bị QUẠT phản / chém tan

class SphinxSandWave extends Node3D:
	var deflected: bool = false      # ProjectileDeflect.deflect_near đọc trực tiếp biến này!
	var shattered: bool = false
	var owner_boss: Node3D = null
	var target_player: Node3D = null
	var dir: Vector3 = Vector3.FORWARD
	var speed: float = 8.6
	var back_speed: float = 19.5
	var max_dist: float = 24.0
	var dmg: int = 16
	var batch_id: int = 0

	var _visual: Node3D = null
	var _main_mat: ShaderMaterial = null
	var _crest_mat: ShaderMaterial = null
	var _ground_mat: ShaderMaterial = null
	var _fleck_mat: StandardMaterial3D = null
	var _main_alpha: float = 1.6
	var _crest_alpha: float = 1.85
	var _ground_alpha: float = 1.3
	var _dist: float = 0.0
	var _hit_player: bool = false
	var _floor_y: float = 0.0

	func launch(boss_node: Node3D, player_node: Node3D, start_pos: Vector3, launch_dir: Vector3, move_spd: float, dist_limit: float, dmg_v: int, is_enraged: bool, batch_v: int) -> void:
		owner_boss = boss_node
		target_player = player_node
		dir = Vector3(launch_dir.x, 0.0, launch_dir.z).normalized()
		speed = maxf(move_spd, 1.0)
		max_dist = maxf(dist_limit, 0.5)
		dmg = dmg_v
		batch_id = batch_v
		_floor_y = boss_node.global_position.y if is_instance_valid(boss_node) else 0.0
		global_position = start_pos
		rotation.y = atan2(dir.x, dir.z)

		_visual = SPHINX_VFX.build_sphinx_sand_wave(is_enraged)
		add_child(_visual)
		_main_mat = _visual.get_meta("main_mat", null) as ShaderMaterial
		_crest_mat = _visual.get_meta("crest_mat", null) as ShaderMaterial
		_ground_mat = _visual.get_meta("ground_mat", null) as ShaderMaterial
		_fleck_mat = _visual.get_meta("fleck_mat", null) as StandardMaterial3D
		_main_alpha = float(_visual.get_meta("main_alpha", 1.6))
		_crest_alpha = float(_visual.get_meta("crest_alpha", 1.85))
		_ground_alpha = float(_visual.get_meta("ground_alpha", 1.3))
		add_to_group("enemy_projectile")

	## Gọi bởi ProjectileDeflect.deflect_near (Đánh thường Quạt / Hold Quạt) hoặc khi chạm E Lốc Xoáy
	func fan_deflect(from: Vector3, force_perfect: bool = false) -> void:
		if deflected or shattered or not is_inside_tree():
			return
		var host: Node = get_parent() if get_parent() != null else self
		var is_perfect := force_perfect
		if not is_perfect:
			if is_instance_valid(owner_boss) and owner_boss.has_method("is_fan_swing_fresh"):
				is_perfect = bool(owner_boss.call("is_fan_swing_fresh"))
			else:
				is_perfect = true

		# Quạt spam bừa không canh nhịp: vẫn CHÉM TAN bảo vệ Foxy khỏi sát thương, chỉ không phản ngược gây choáng!
		if not is_perfect:
			deflected = true
			shattered = true
			SPHINX_VFX.spawn_wave_deflect_vfx(host, global_position, -dir, false)
			Sfx.play_3d(&"fan_swing", global_position, 0.4, 0.06, 1.35)
			get_tree().call_group("hud", "pop_text", global_position + Vector3.UP * 0.9, "CHÉM TAN!", SPHINX_VFX.WIND_CYAN, 18)
			queue_free()
			return

		deflected = true
		_dist = 0.0
		max_dist = 32.0
		var to_boss := (owner_boss.global_position - global_position) if is_instance_valid(owner_boss) else (global_position - from)
		to_boss.y = 0.0
		dir = to_boss.normalized() if to_boss.length_squared() > 0.01 else -dir
		rotation.y = atan2(dir.x, dir.z)
		SPHINX_VFX.tint_sand_wave_reflected(_visual)
		SPHINX_VFX.spawn_wave_deflect_vfx(host, global_position, dir, true)
		Sfx.play_3d(&"fan_wind_wave", global_position, 0.9, 0.05, 1.28)
		get_tree().call_group("hud", "pop_text", global_position + Vector3.UP * 0.95, "PHẢN GIÓ!", SPHINX_VFX.WIND_CYAN, 23)

	func _parried_by_fan(player: Node3D) -> bool:
		var f := player as Foxy3D
		if f == null or f.fsm == null or f.current_weapon != Foxy3D.WEAPON_FAN:
			return false
		var st = f.fsm.current_state
		# Chỉ vung Quạt chủ động hướng về phía sóng mới đỡ phản được (bỏ Dash tự phản để boss giữ áp lực!)
		if st == f.fsm.states.attack and f.forward().dot(-dir) > 0.25:
			return true
		return false

	func _physics_process(delta: float) -> void:
		if shattered or not is_inside_tree():
			return
		var step := (back_speed if deflected else speed) * delta

		if deflected:
			if is_instance_valid(owner_boss) and not (owner_boss.has_method("is_dead") and bool(owner_boss.call("is_dead"))):
				var to_b := owner_boss.global_position - global_position
				to_b.y = 0.0
				if to_b.length_squared() > 0.01:
					dir = to_b.normalized()
					rotation.y = atan2(dir.x, dir.z)
				var hit_r := 2.4
				if owner_boss.has_method("body_radius"):
					hit_r = float(owner_boss.call("body_radius")) + 1.15
				if to_b.length() <= hit_r + step:
					owner_boss.call("on_reflected_sand_wave_hit", dir, batch_id)
					queue_free()
					return
		else:
			# Chạm E Lốc Xoáy Quạt trên sân → tự động phản ngược hoàn hảo!
			if get_tree() != null:
				for t in get_tree().get_nodes_in_group("fan_tornado"):
					if t is Node3D and is_instance_valid(t):
						var dt := Vector2((t as Node3D).global_position.x - global_position.x, (t as Node3D).global_position.z - global_position.z).length()
						if dt <= 2.45:
							fan_deflect((t as Node3D).global_position, true)
							return

			if not _hit_player and target_player != null and is_instance_valid(target_player):
				var flat_d := Vector2(target_player.global_position.x - global_position.x, target_player.global_position.z - global_position.z).length()
				var dy := target_player.global_position.y - _floor_y
				if flat_d <= 1.55 and dy <= 0.88 and dy >= -0.5:
					if _parried_by_fan(target_player):
						fan_deflect(target_player.global_position, false)
						return
					_hit_player = true
					if is_instance_valid(owner_boss) and owner_boss.has_method("hurt_player"):
						owner_boss.call("hurt_player", dmg)

		global_position += dir * step
		_dist += step
		var u := clampf(_dist / maxf(max_dist, 0.5), 0.0, 1.0)
		var sc := lerpf(1.05, 1.24, u) if deflected else lerpf(0.95, 1.18, u)
		scale = Vector3(sc, lerpf(0.74, 0.86, u) if deflected else lerpf(0.68, 0.82, u), sc)
		var fade := 1.0 - BOSS_VFX.smoothstep_f(0.86, 1.0, u)
		if _main_mat != null: _main_mat.set_shader_parameter("alpha_strength", _main_alpha * fade)
		if _crest_mat != null: _crest_mat.set_shader_parameter("alpha_strength", _crest_alpha * fade)
		if _ground_mat != null: _ground_mat.set_shader_parameter("alpha_strength", _ground_alpha * fade)
		if _fleck_mat != null: _fleck_mat.albedo_color.a = fade
		if _dist >= max_dist:
			queue_free()


# ------------------------------------------------------------------ Inner Class: Gió Xoáy Nhân Sư (Tiến nhanh, nhanh tan, KHÔNG bị phản!)

class SphinxSandTornado extends Node3D:
	var owner_boss: Node3D = null
	var target_player: Node3D = null
	var dir: Vector3 = Vector3.FORWARD
	var speed: float = 12.2
	var lifetime: float = 1.35
	var dmg: int = 15
	var is_enraged: bool = false

	var _visual: Node3D = null
	var _elapsed: float = 0.0
	var _hit_player: bool = false
	var _wind_clash_trimmed: bool = false
	var _puff_t: float = 0.0

	func launch(boss_node: Node3D, player_node: Node3D, start_pos: Vector3, launch_dir: Vector3, move_spd: float, life_sec: float, dmg_v: int, enraged_v: bool) -> void:
		owner_boss = boss_node
		target_player = player_node
		dir = Vector3(launch_dir.x, 0.0, launch_dir.z).normalized()
		speed = maxf(move_spd, 2.0)
		lifetime = maxf(life_sec, 0.45)
		dmg = dmg_v
		is_enraged = enraged_v
		global_position = start_pos
		scale = Vector3.ONE * 0.36
		_visual = SPHINX_VFX.build_sphinx_sand_tornado(is_enraged)
		add_child(_visual)
		# Cố tình KHÔNG add vào "enemy_projectile" để Quạt KHÔNG phản ngược làm vô hiệu boss!
		add_to_group("sphinx_sand_tornado")

	func _dissipate() -> void:
		var host: Node = get_parent() if get_parent() != null else self
		SPHINX_VFX.spawn_tornado_dissipate_vfx(host, global_position, is_enraged)
		queue_free()

	func _physics_process(delta: float) -> void:
		if not is_inside_tree():
			return
		_elapsed += delta
		var step := speed * delta
		var next_pos := global_position + dir * step

		# Va cột đá / tường phòng → vỡ bụi cát và tan ngay!
		if get_world_3d() != null and get_world_3d().direct_space_state != null:
			var space := get_world_3d().direct_space_state
			var ex: Array[RID] = []
			if owner_boss is CollisionObject3D and is_instance_valid(owner_boss):
				ex.append((owner_boss as CollisionObject3D).get_rid())
			if target_player is CollisionObject3D and is_instance_valid(target_player):
				ex.append((target_player as CollisionObject3D).get_rid())
			var rres := BOSS_VFX.supernova_ray(space, global_position + Vector3(0.0, 1.0, 0.0), next_pos + Vector3(0.0, 1.0, 0.0) + dir * 0.65, ex)
			if bool(rres.get("hit", false)):
				_dissipate()
				return

		global_position = next_pos

		# Nếu va trực tiếp vào Lốc E / Gió Hold của Foxy → chỉ tan sớm hơn một chút (0.35s), không phản ngược!
		if not _wind_clash_trimmed and get_tree() != null:
			for grp in ["fan_tornado", "fan_wind_wave"]:
				for wn in get_tree().get_nodes_in_group(grp):
					if wn is Node3D and is_instance_valid(wn):
						var dw := Vector2((wn as Node3D).global_position.x - global_position.x, (wn as Node3D).global_position.z - global_position.z).length()
						if dw <= 2.3:
							_wind_clash_trimmed = true
							_elapsed += 0.35
							break
				if _wind_clash_trimmed:
					break

		# Bụi cát nhẹ theo đuôi lốc khi lao nhanh
		_puff_t -= delta
		if _puff_t <= 0.0 and get_parent() != null:
			_puff_t = 0.14
			SPHINX_VFX._spawn_sand_puff(get_parent(), global_position + Vector3(0.0, 0.08, 0.0), 0.85, -dir * 2.2 + Vector3(0.0, 0.4, 0.0), 0.32)

		# Kiểm tra trúng Foxy (1 lần duy nhất mỗi cơn lốc để tránh đa hit chết oan)
		if not _hit_player and target_player != null and is_instance_valid(target_player):
			var flat_d := Vector2(target_player.global_position.x - global_position.x, target_player.global_position.z - global_position.z).length()
			var dy := target_player.global_position.y - global_position.y
			if flat_d <= 1.60 and dy <= 2.4 and dy >= -0.6:
				_hit_player = true
				if is_instance_valid(owner_boss) and owner_boss.has_method("hurt_player"):
					owner_boss.call("hurt_player", dmg)
				Sfx.play_3d(&"fan_wind_wave", global_position, 0.6, 0.05, 0.90)

		# Phóng to nhanh trong 0.20s đầu như chiêu E Foxy, rồi thu nhỏ & tan mịn trong 0.30s cuối!
		var grow := clampf(_elapsed / 0.20, 0.0, 1.0)
		var rem := maxf(lifetime - _elapsed, 0.0)
		var fade := clampf(rem / 0.32, 0.0, 1.0)
		var s := lerpf(0.36, 1.0, 1.0 - pow(1.0 - grow, 2.0)) * lerpf(0.45, 1.0, fade)
		scale = Vector3(s, lerpf(0.55, 1.0, grow) * lerpf(0.70, 1.0, fade), s)
		SPHINX_VFX.update_sphinx_sand_tornado(_visual, delta, fade)

		if _elapsed >= lifetime:
			_dissipate()
