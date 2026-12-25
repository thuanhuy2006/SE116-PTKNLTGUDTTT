@tool
class_name NightMoth
extends ForestEnemy

## Bướm đêm – miniboss Hồ Trăng (map Rừng đêm). Trận đấu xoay quanh việc GIỮ 4 NGỌN ĐÈN: `MothArena` giữ đèn, ánh trăng,
## bóng và luật thắng thua; script này chỉ là thân bướm và các đòn.
##   - DẬP ĐÈN: bay ra đèn, khép cánh ôm lấy ánh sáng `cover_time` giây rồi đèn TẮT CHẮC. Chém lúc này chỉ ăn sát thương, không cứu đèn.
##   - QUẠT PHẤN: lùi ra, hạ thấp, dựng cánh rồi KHỰNG lại, mắt cánh rực, phấn bị hút về phía nó → vỗ ra một làn sóng phấn chạy trên
##     đất (`MothDustWave`). 1 nhát, qua mỗi mốc máu thêm 1 nhát (tối đa 3), xong thì đứng thở `fan_recover` giây.
##   - LÓA: (a) Foxy thắp sáng một ngọn đèn ngay gần nó → mất ngay `flash_cost` máu tối đa, rơi `flash_daze` giây; (b) đủ 4 đèn sáng đủ lâu, trăng rọi → rơi `daze_time`
##     giây. Lúc lóa nhận ×`daze_mult`. Đang gồng quạt phấn mà bị lóa thì mất đòn.
##   - BỎ BÓNG LẠI: dập xong đèn nào thì cái bóng tuột khỏi cánh nó ở lại giữ đèn đó (`MothArena.shed_shadow` → `MothShade`). Bóng bị phá →
##     vệt đen chảy về, nó KHỰNG `flinch_time` giây (sà thấp, chém được) – bóng và bướm là một. Đang ra đòn thì làm nốt rồi mới khựng.
##   - CHỈ ÁNH SÁNG NGẮT ĐƯỢC NÓ: chém trúng lúc gồng / quạt / ôm đèn vẫn mất máu nhưng đòn chạy đúng nhịp (không khựng hình kéo dài đòn).
##   - Quạt xong chỉ đứng thở khi Foxy ở gần; Foxy đã chạy xa hơn `chase_dist` thì đuổi theo quạt tiếp ngay (một lần).
##   - 50% máu (`fog_at`, một lần): chuyển pha – MothArena giữ nhịp (`_update_turn`), thân bướm chỉ diễn: bay lên giữa sân (`turn_fly`), gầm
##     (`turn_roar`), xé bóng từng mảnh, bạc dần (`turn_tear`), vỗ sương tràn ra (`turn_fog`), tan vào sương (`turn_vanish`). Rồi thỉnh thoảng hiện ra trắng bạc quạt sóng lớn (`MothPhantom`). Thắp đủ 4 đèn
##     → trăng đánh thẳng vào nó (`struck_down`): rơi giữa sân, mất ngay `moon_cost` máu tối đa và choáng `moon_stun` giây.
##   - Trong pha sương nó còn đáp xuống ôm đèn ĐÚNG MỘT LẦN (`fog_snuff`, thân trắng bạc như `MothPhantom`): chém được, máu không tụt dưới
##     `fog_floor`; dập xong lại tan vào sương.
## MINIBOSS: thanh máu trên đầu y như quái tinh anh, chỉ khác MÀU (`_bar_color`); không dùng thanh máu boss của HUD.
## Gốc node luôn nằm trên mặt đất; độ cao bay là `_alt` (dời `visual` + vùng nhận đòn).

## Rơi xuống mốc máu: MothArena chạy cảnh chuyển pha
signal turned
signal vanished_done
signal daze_ended

enum Mode { HIDDEN, INTRO, HOVER, TO_LAMP, COVER, APPROACH, TELEGRAPH, FAN, RECOVER, DAZED, RISE, ROAR, VANISH, EXECUTE, GONE, LOOM, FLINCH }

const MODEL := "res://assets/models/enemies/forest/night_moth/night_moth.glb"
const LOOPS: Array[StringName] = [&"Move", &"Fly", &"Idle", &"Walk", &"CoverLoop", &"Stun"]
const WAVE := preload("res://entities/bosses/forest/moth_dust_wave.gd")
const PHANTOM := preload("res://entities/bosses/forest/moth_phantom.gd")
const DUST := Color(0.78, 0.66, 1.0)
const EYE_COLOR := Color(0.65, 0.24, 1.0)

@export_group("Bướm đêm")
@export var fog_at := 0.5
@export var moon_cost := 0.25
@export var moon_stun := 6.0
@export var fly_speed := 8.5
@export var fly_alt := 2.3
@export var cover_time := 3.2
## Quạt phấn: nhát đầu gồng `fan_windup`, các nhát nối gồng `fan_windup_chain`; `fan_lock` giây cuối khóa hướng
@export var fan_windup := 1.05
@export var fan_windup_chain := 0.7
@export var fan_lock := 0.22
@export var fan_dist := 5.0
@export var fan_damage := 10
@export var fan_dim := 0.25
@export var fan_recover := 1.35
@export var daze_time := 4.5
@export var flash_daze := 2.5
@export var flash_cost := 0.08
@export var fog_floor := 0.32
@export var fog_cover_time := 3.6
@export var daze_mult := 1.3
@export var hover_time := 0.5
@export var flinch_time := 1.5
## Bóng đang vây Foxy trong đèn: bướm nghỉ thêm bấy nhiêu giây trước mỗi lượt quạt (mỗi lúc một con đánh)
@export var siege_rest := 0.2
## Quạt xong mà Foxy cách xa hơn chừng này (m): khỏi đứng thở, đuổi theo ngay. Lướt ngang né sóng (~7 m) vẫn tính là ở gần
@export var chase_dist := 9.0

var mode := Mode.HIDDEN
var arena: Node            # MothArena
var stage := 0             # 0 = trước pha sương, 1 = sau
var lamp: FireflyLamp      # đèn đang nhắm / đang ôm
var _mt := 0.0
var _clock := 0.0
var _alt := 8.0
var _alt_to := 2.3
var _alt_speed := 7.0
var _fan_done := false
var _flinch_due := false     # bóng bị phá lúc đang ra đòn: xong đòn mới khựng
var _chased := false
var _turn_t := -1.0          # chuyển pha: 0..1 đường bay về giữa sân (−1 = chưa bay)
var _turn_len := 0.7
var _turn_from := Vector3.ZERO
var _jerk := 0.0
var _last_snuff := false
var _fans_left := 1
var _chain := false          # nhát quạt nối
var _daze_len := 4.5
var _by_moon := false
var _cost_due := 0.0       # phần máu mất lúc chạm đất vì bị ánh sáng quật
var _silver: Array[ShaderMaterial] = []
var _gather: CPUParticles3D
var _orbit := 0.0
var _orbit_dir := 1.0
var _eye_mat: StandardMaterial3D
var _eye_e := 1.0
var _eye_to := 1.0
var _dust: CPUParticles3D
var _dir_lock := Vector3.FORWARD


func _init() -> void:
	display_name = "Bướm Đêm"
	size_class = SizeClass.ELITE
	use_type_stats = false
	model_path = MODEL
	visual_scale = 1.05
	max_hp = 800.0
	damage = 10
	weapon_reactions = false
	knockback_immune = true
	interruptible = false
	infection = 0.0
	eye_glare = 0.0
	heal_drop_chance = 0.0
	drops_material = false
	sleep_distance = 0.0
	separation_strength = 0.0
	windup_pose = 0.0
	turn_speed = 6.0
	start_active = false


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	add_to_group("boss")   # luật boss của chiêu thức (không bị cuốn / kéo)…
	add_to_group("miniboss")   # …nhưng thanh máu nằm trên đầu
	for n in LOOPS:
		if anim and anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		for i in m.get_surface_count():
			var src := m.surface_get_material(i) as StandardMaterial3D
			if src and src.resource_name == "WingEye":
				_eye_mat = src.duplicate() as StandardMaterial3D
				(mi as MeshInstance3D).set_surface_override_material(i, _eye_mat)
	_dust = make_dust(70)
	add_child(_dust)
	_gather = make_gather()
	add_child(_gather)


## Lấy đà quạt phấn: hạt phấn bị hút từ xung quanh về đôi cánh
static func make_gather() -> CPUParticles3D:
	var p := make_dust(46)
	p.one_shot = false
	p.explosiveness = 0.0
	p.lifetime = 0.5
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	p.emission_sphere_radius = 3.0
	p.direction = Vector3.ZERO
	p.spread = 180.0
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.4
	p.radial_accel_min = -26.0
	p.radial_accel_max = -20.0
	p.gravity = Vector3.ZERO
	p.damping_min = 0.0
	p.damping_max = 0.0
	return p


func size_boost() -> float:
	return 1.0

func body_radius() -> float:
	return 0.95

func body_height() -> float:
	return 1.7

func hurt_offset_y() -> float:
	return _alt

func uses_gravity() -> bool:
	return mode == Mode.DAZED   # chỉ khi nằm dưới đất mới là thân đặc (chặn Foxy)

## Không dùng clip Hurt / Alert theo trạng thái của quái thường
func play_once(_clip_name: StringName, _lock: float, _speed := 1.0) -> void:
	pass

func weapon_react(_kind: StringName, _vel: Vector3, _stun_hint := 0.0) -> bool:
	return true

func apply_stun(_duration: float, _knockdown := false) -> void:
	pass

func _mechanic_bonus() -> float:
	return daze_mult if mode == Mode.DAZED else 1.0


## Phấn cánh: nan quạt hạt tím bạc, bắn một lần
static func make_dust(n: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = n
	p.lifetime = 0.75
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.6, 0.4, 0.3)
	p.direction = Vector3(0, 0.02, 1)
	p.spread = 34.0
	p.flatness = 0.75
	p.gravity = Vector3(0, -0.8, 0)
	p.initial_velocity_min = 7.0
	p.initial_velocity_max = 13.0
	p.damping_min = 6.0
	p.damping_max = 9.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.5
	var c := Curve.new()
	c.add_point(Vector2(0, 0.5))
	c.add_point(Vector2(0.3, 1.0))
	c.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = c
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55)
	q.material = dust_material()
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func dust_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = FireflySwarm._dot_tex()
	m.albedo_color = Color(DUST, 0.75)
	return m


static func warm_instanced_materials() -> Array[Material]:
	return [dust_material()]


# =====================================================================
# Điều khiển từ MothArena
# =====================================================================

## Vào trận. `at_lamp` ≠ null: cảnh mở màn – sà thẳng xuống dập đèn đó (không ngắt được)
func begin(at_lamp: FireflyLamp) -> void:
	hp = max_hp
	stage = 0   # gục là đánh lại từ đầu
	_flinch_due = false
	_chased = false
	_cost_due = 0.0
	_set_silver(false)
	set_active(true)
	remove_from_group("enemy")   # đang bay xuống thì chưa bị nhắm
	state = State.CHASE
	visual.scale = Vector3.ONE * total_scale()
	_last_snuff = false
	if at_lamp:
		lamp = at_lamp
		global_position = _flat(_cover_spot(lamp) + Vector3(0, 0, -3.0))
		_alt = 9.0
		face(lamp.global_position - global_position)
		_facing = _target_facing
		_go(Mode.INTRO)
	else:
		global_position = _flat(arena.call("center"))
		_alt = 9.0
		_go(Mode.HOVER)


## Trận dừng (Foxy gục / rời đi): biến mất, chờ vào lại
func withdraw() -> void:
	_drop_lamp()
	_set_silver(false)
	_go(Mode.HIDDEN)


## Lóa mắt `sec` giây. `by_moon` = đủ 4 đèn, trăng rọi (từ pha bóng đang ẩn thì rơi xuống giữa sân; vùng dậy thổi tắt đèn);
## không thì là ánh sáng bùng ra từ ngọn đèn vừa thắp ngay cạnh nó.
func daze(sec := daze_time, by_moon := true) -> void:
	if state == State.DEAD or (mode == Mode.DAZED and not by_moon) or mode in [Mode.ROAR, Mode.VANISH, Mode.EXECUTE, Mode.INTRO]:
		return
	if mode == Mode.GONE or mode == Mode.HIDDEN:
		set_active(true)
		state = State.CHASE
		visual.scale = Vector3.ONE * total_scale()
		global_position = _flat(arena.call("center"))
		_alt = 7.0
	_drop_lamp()
	_set_silver(false)
	_daze_len = sec
	_by_moon = by_moon
	if not by_moon:
		_cost_due = flash_cost
	_go(Mode.DAZED)


## Phá xong pha sương: trăng quật xuống giữa sân – chạm đất thì mất một khúc máu lớn, choáng dài
func struck_down() -> void:
	_set_silver(false)
	_cost_due = moon_cost
	daze(moon_stun, true)


## Chạm đất: mất một phần máu tối đa. Đèn (`flash_cost`) là bản nhỏ của trăng (`moon_cost`); trước pha sương không tụt quá mốc
func _pay_cost() -> void:
	var big := _cost_due > 0.15
	var least := max_hp * fog_at + 1.0 if stage == 0 else 1.0
	var cost := maxf(0.0, minf(max_hp * _cost_due, hp - least))
	_cost_due = 0.0
	hp -= cost
	var col := Color(0.8, 0.88, 1.0) if big else Color(1.0, 0.85, 0.5)
	if big:
		_burst_dust(1.0)
	SUPPORT_FX.burst(self, _core(), col, 60 if big else 26, 9.0 if big else 6.0, 0.4)
	SUPPORT_FX.ground_pulse(self, global_position + Vector3.UP * 0.1, 7.0 if big else 3.6, col)
	Sfx.play_3d(&"hammer_slam", global_position, 3.0 if big else -3.0, 0.02, 0.75 if big else 1.1)
	shake_camera(0.55 if big else 0.22)
	_bar_pulse(col)
	var dn := DAMAGE_NUMBERS.of(get_tree())
	if dn and cost >= 1.0:
		dn.call("pop", global_position + Vector3.UP * (scaled_height() + 0.6), cost, "−", col, 34 if big else 28, 0, "!")


## Pha sương, một lần: đáp xuống ôm đèn `l` (thân trắng bạc, thấy xuyên sương, chém được)
func fog_snuff(l: FireflyLamp) -> void:
	set_active(true)
	state = State.CHASE
	visual.scale = Vector3.ONE * total_scale()
	_set_silver(true)
	lamp = l
	global_position = _flat(_cover_spot(l) + Vector3(0, 0, -2.5))
	_alt = 6.0
	face(l.global_position - global_position)
	_facing = _target_facing
	_go(Mode.TO_LAMP)


## Phủ / gỡ vật liệu trắng bạc của MothPhantom (vẽ nổi trên sương)
func _set_silver(on: bool, amount := 1.0) -> void:
	if on == not _silver.is_empty():
		for m in _silver:
			m.set_shader_parameter("alpha", 1.0)
			m.set_shader_parameter("silver", amount)
		return
	_silver.clear()
	for x in model.find_children("*", "MeshInstance3D", true, false):
		var mi := x as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			if on:
				mi.set_meta("mat_%d" % i, mi.get_surface_override_material(i))
				var m: ShaderMaterial = PHANTOM.silver_material(i > 0)
				m.set_shader_parameter("glow", 0.5)
				m.set_shader_parameter("silver", amount)
				mi.set_surface_override_material(i, m)
				_silver.append(m)
			elif mi.has_meta("mat_%d" % i):
				mi.set_surface_override_material(i, mi.get_meta("mat_%d" % i))


## Hết đèn, hết đom đóm: lao xuống## Tắt sạch đèn: sương phủ kín, bướm thôi ra đòn, hóa trắng bạc lượn vòng quanh Foxy chờ nó mất tỉnh táo (MothArena gọi `execute` lúc đỉnh
## điểm). Thắp lại được đèn thì `loom_end` – đứng gần là lóa mắt như thường.
func loom() -> void:
	if mode == Mode.LOOM or state == State.DEAD:
		return
	_drop_lamp()
	_set_silver(true)
	_go(Mode.LOOM)


func loom_end() -> void:
	if mode != Mode.LOOM:
		return
	_set_silver(false)
	_last_snuff = true
	_go(Mode.HOVER)


## Hết đèn, hết đom đóm: lao xuống kết liễu
func execute() -> void:
	if state == State.DEAD or mode == Mode.EXECUTE:
		return
	_set_silver(true)   # nổi trên sương
	_drop_lamp()
	set_active(true)
	state = State.CHASE
	visual.scale = Vector3.ONE * total_scale()
	_go(Mode.EXECUTE)


## Bóng của nó vừa bị phá, vệt đen chảy về tới nơi: đau, khựng lại sà thấp. Đang gồng / quạt / ôm đèn thì làm nốt đòn rồi mới khựng
func shadow_broken() -> void:
	if state == State.DEAD or not active:
		return
	set_tint(Color(0.75, 0.4, 1.0), 0.9)
	_flash = 0.3
	SUPPORT_FX.burst(self, _core(), Color(0.45, 0.2, 0.7), 26, 5.0, 0.35)
	Sfx.play_3d(&"armor_break", global_position, -2.0, 0.04, 1.25)
	if mode in [Mode.HOVER, Mode.TO_LAMP, Mode.APPROACH, Mode.RECOVER]:
		_drop_lamp()
		visual.scale = Vector3.ONE * total_scale()
		_go(Mode.FLINCH)
	elif mode in [Mode.TELEGRAPH, Mode.FAN, Mode.COVER]:
		_flinch_due = true


func is_busy_with(l: FireflyLamp) -> bool:
	return lamp == l and mode in [Mode.TO_LAMP, Mode.COVER, Mode.INTRO]


# =====================================================================
# Trạng thái
# =====================================================================

func _go(m: Mode) -> void:
	mode = m
	_mt = 0.0
	_eye_to = 1.0
	hide_alert()
	_gather.emitting = m == Mode.TELEGRAPH
	if visual:
		visual.position.x = 0.0
	match m:
		Mode.HIDDEN, Mode.GONE:
			set_active(false)
		Mode.INTRO:
			_alt_to = 0.35
			_alt_speed = 5.5
			_clip(&"Move", 1.2)
			Sfx.play_3d(&"fan_wind_wave", global_position, 2.0, 0.03, 0.7)
		Mode.HOVER:
			_alt_to = fly_alt
			_alt_speed = 6.0
			_orbit_dir = 1.0 if randf() < 0.5 else -1.0
			_clip(&"Move")
		Mode.TO_LAMP:
			_alt_to = 1.6
			_alt_speed = 6.0
			_clip(&"Move", 1.35)
			Sfx.play_3d(&"fan_swing", global_position, 1.0, 0.05, 0.7)
		Mode.COVER:
			_alt_to = 0.35
			_alt_speed = 6.0
			_clip(&"Cover", 1.5)
		Mode.APPROACH:
			_alt_to = 0.45
			_alt_speed = 5.0
			_clip(&"Move", 1.2)
		Mode.TELEGRAPH:
			_alt_to = 0.3
			_eye_to = 14.0
			_gather.position.y = 1.4
			# dựng cánh hết cỡ trong nửa đầu, nửa sau khựng ở tư thế đó
			_clip(&"Telegraph", 0.87 / (_windup() * 0.5))
			Sfx.play_3d(&"gun_kameha_charge", global_position, 0.0, 0.03, 1.5 if not _chain else 1.9)
		Mode.FAN:
			_fan_done = false
			_eye_to = 4.0
			_clip(&"Attack", 1.0, 0.03)
		Mode.RECOVER:
			_alt_to = 0.05
			_clip(&"Idle")
		Mode.DAZED:
			_flinch_due = false
			_alt_to = 0.0
			_alt_speed = 11.0
			_eye_to = 0.25
			_clip(&"Stun")
			StunStars.attach(self, scaled_height() + 0.5)
			Sfx.play_3d(&"armor_break", global_position, 1.0, 0.03, 0.8)
		Mode.RISE:
			_alt_to = fly_alt
			_alt_speed = 5.0
			_clip(&"Telegraph", 1.3)
		Mode.ROAR:
			_alt_to = 0.6
			_alt_speed = 6.0
			_eye_to = 0.3
			visual.scale = Vector3.ONE * total_scale()
			_clip(&"Hurt", 0.6, 0.05)
		Mode.FLINCH:
			_flinch_due = false
			_alt_to = 0.25
			_alt_speed = 9.0
			_eye_to = 0.3
			_clip(&"Hurt", 0.7, 0.05)
		Mode.VANISH:
			_clip(&"Move", 1.6)
			SUPPORT_FX.burst(self, _core(), EYE_COLOR, 40, 6.0, 0.4)
			Sfx.play_3d(&"day_night_switch", global_position, 1.0, 0.02, 0.6)
		Mode.LOOM:
			_alt_to = 1.9
			_alt_speed = 3.0
			_eye_to = 6.0
			_orbit = 0.0
			if _player:
				var o := global_position - _player.global_position
				_orbit = atan2(o.z, o.x)
			_clip(&"Move", 0.7)
			Sfx.play_3d(&"boss_roar", global_position, 1.0, 0.02, 0.7)
			shake_camera(0.3)
		Mode.EXECUTE:
			_alt = 9.0
			_alt_to = 0.6
			_alt_speed = 10.0
			_eye_to = 9.0
			_clip(&"Telegraph", 1.4)
			Sfx.play(&"boss_roar", 0.0, 0.02, 1.2)
	_update_hittable()


## Đánh trúng được lúc nào: bay cao, đang vào trận, đang gầm / tan thì không
func _hittable() -> bool:
	return active and _alt < 1.9 and mode in [Mode.COVER, Mode.APPROACH, Mode.TELEGRAPH, Mode.FAN, Mode.RECOVER, Mode.DAZED, Mode.TO_LAMP, Mode.FLINCH]


func _update_hittable() -> void:
	var on := _hittable()
	collision_layer = 4 if on else 0
	_hurt_area.collision_layer = 16 if on else 0
	if on != is_in_group("enemy"):
		if on:
			add_to_group("enemy")
		else:
			remove_from_group("enemy")
	refresh_hurt_height()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or state == State.DEAD or not active or arena == null:
		return
	_hold_player_outside(delta)
	_flash_update(delta)
	if _freeze > 0.0:
		_freeze -= delta
		return
	_mt += delta
	_clock += delta
	_player = _find_player()
	match mode:
		Mode.INTRO:
			var k := clampf(_mt / 1.3, 0.0, 1.0)
			_move_to(_cover_spot(lamp), lerpf(5.0, 1.5, k), delta)
			face(lamp.global_position - global_position)
			if _mt > 1.2 and anim.current_animation == &"Move":
				_clip(&"Cover", 1.3)
			if _mt > 1.75 and anim.current_animation == &"Cover":
				_clip(&"CoverLoop")
			lamp.threat = clampf((_mt - 1.5) / 1.5, 0.0, 1.0)
			if _mt >= 3.0:
				_snuff_now()
		Mode.HOVER:
			_hover(delta)
		Mode.TO_LAMP:
			if lamp == null or not lamp.is_on:
				_leave_lamp()
			elif _move_to(_cover_spot(lamp), fly_speed, delta):
				_go(Mode.COVER)
		Mode.COVER:
			_cover(delta)
		Mode.APPROACH:
			_approach(delta)
		Mode.TELEGRAPH:
			var wu := _windup()
			if _mt < wu - fan_lock:
				face(_to_player())
				# lùi lấy đà
				if _mt < wu * 0.4:
					global_position -= forward() * 2.6 * delta
					_clamp_in_arena()
			else:
				_target_facing = _facing
				visual.position.x = 0.05 * sin(_mt * 95.0)   # khựng, run lên
			var k := clampf(_mt / (wu * 0.5), 0.0, 1.0)
			visual.scale = Vector3.ONE * total_scale() * (1.0 + 0.14 * k)
			show_alert(_mt, wu - _mt)
			if _mt >= wu:
				_dir_lock = forward()
				_go(Mode.FAN)
		Mode.FAN:
			_target_facing = _facing
			visual.scale = visual.scale.move_toward(Vector3.ONE * total_scale(), delta * 1.2)
			if not _fan_done and _mt >= 0.1:
				_fan_done = true
				_fan_wave()
			if _mt >= 0.5:
				_fans_left -= 1
				if _fans_left > 0:
					_chain = true
					_go(Mode.TELEGRAPH)
				elif _flinch_due:
					_go(Mode.FLINCH)
				else:
					_go(Mode.RECOVER)
		Mode.RECOVER:
			_target_facing = _facing
			if _mt >= fan_recover:
				_chased = false
				_go(Mode.HOVER)
			elif _mt > 0.3 and not _chased and _to_player().length() > chase_dist:
				_chased = true
				_fans_left = 1 + stage
				_chain = false
				_go(Mode.APPROACH)
		Mode.DAZED:
			_target_facing = _facing
			visual.scale = Vector3.ONE * total_scale()
			if _cost_due > 0.0 and _alt <= 0.05:
				_pay_cost()
			if _mt >= _daze_len:
				_go(Mode.RISE)
		Mode.FLINCH:
			_target_facing = _facing
			visual.scale = Vector3.ONE * total_scale()
			visual.position.x = 0.09 * sin(_mt * 60.0) * maxf(0.0, 1.0 - _mt / 0.6)
			if _mt >= flinch_time:
				_go(Mode.HOVER)
		Mode.RISE:
			if _mt >= (0.75 if _by_moon else 0.4):
				_burst_dust(1.0)
				shake_camera(0.25)
				Sfx.play_3d(&"fan_tornado", global_position, 1.0, 0.03, 0.9)
				if _by_moon:
					daze_ended.emit()
				else:
					_last_snuff = true   # lóa vì đèn xong thì chắc chắn quạt phấn trước – không bị khóa bằng đèn mãi
				_go(Mode.HOVER)
		Mode.ROAR:
			if _turn_t >= 0.0:
				_turn_t = minf(1.0, _turn_t + delta / _turn_len)
				global_position = _flat(_turn_from.lerp(arena.call("center"), smoothstep(0.0, 1.0, _turn_t)))
			face(Vector3(0, 0, 1))
			_jerk = maxf(0.0, _jerk - delta * 3.0)
			visual.position.x = 0.12 * sin(_mt * 80.0) * _jerk
			visual.scale = Vector3.ONE * total_scale() * (1.0 + 0.16 * _jerk)
			for m in _silver:
				m.set_shader_parameter("glow", maxf(0.35, _jerk))
		Mode.VANISH:
			_alt_to = 4.0
			if _silver.is_empty():
				visual.scale = Vector3.ONE * total_scale() * maxf(0.02, 1.0 - _mt / 0.6)
			for m in _silver:      # thân trắng bạc: nhạt dần vào sương chứ không teo lại
				m.set_shader_parameter("alpha", clampf(1.0 - _mt / 0.6, 0.0, 1.0))
			if _mt >= 0.6:
				vanished_done.emit()
				_go(Mode.GONE)
				return
		Mode.LOOM:
			# vòng lượn siết dần khi Foxy mất tỉnh táo
			if _player:
				_orbit += delta * 0.75
				var rr := lerpf(7.0, 3.4, clampf(float(arena.call("madness")), 0.0, 1.0))
				_move_to(_player.global_position + Vector3(cos(_orbit), 0, sin(_orbit)) * rr, fly_speed, delta)
		Mode.EXECUTE:
			_execute(delta)
	if not active:
		return
	_alt = move_toward(_alt, _alt_to, _alt_speed * delta)
	var bob := 0.18 * sin(_clock * 3.2) if _alt > 1.0 else 0.0
	visual.position.y = _alt + bob
	if mode in [Mode.TELEGRAPH, Mode.FAN, Mode.DAZED, Mode.RECOVER]:
		_facing = rotate_toward(_facing, _target_facing, turn_speed * 1.3 * delta)
		visual.rotation.y = _facing
	else:
		_update_facing(delta)
	_eye_e = lerpf(_eye_e, _eye_to, minf(delta * 5.0, 1.0))
	if _eye_mat:
		_eye_mat.emission_energy_multiplier = _eye_e
	_update_bar()
	_status_update(delta)
	_update_hittable()


func _hover(delta: float) -> void:
	var c: Vector3 = arena.call("center")
	_orbit += _orbit_dir * delta * 0.9
	_move_to(c + Vector3(cos(_orbit), 0, sin(_orbit)) * 4.0, fly_speed * 0.55, delta)
	var besieged: bool = arena.call("besieging")
	if _mt < hover_time + (siege_rest if besieged else 0.0):
		return
	# dập đèn và quạt phấn luôn xen kẽ
	var l: FireflyLamp = arena.call("pick_lamp")
	if l and not _last_snuff:
		_last_snuff = true
		lamp = l
		_go(Mode.TO_LAMP)
	else:
		_last_snuff = false
		_fans_left = 1 + stage
		_chain = false
		_go(Mode.APPROACH)


func _cover(delta: float) -> void:
	if lamp == null or not lamp.is_on:
		_leave_lamp()
		return
	_move_to(_cover_spot(lamp), 4.0, delta)
	face(lamp.global_position - global_position)
	if _mt > 0.42 and anim.current_animation == &"Cover":
		_clip(&"CoverLoop")
	var need := fog_cover_time if _in_fog() else cover_time
	lamp.threat = clampf(_mt / need, 0.02, 1.0)
	_eye_to = 1.0 + 3.0 * lamp.threat
	if _mt >= need:
		_snuff_now()


func _snuff_now() -> void:
	_last_snuff = true
	var l := lamp
	lamp = null
	if l:
		l.threat = 0.0
		l.snuff()
		SUPPORT_FX.burst(self, l.global_position + Vector3.UP * 1.3, EYE_COLOR, 24, 4.0, 0.3)
		Sfx.play_3d(&"stamina_empty", l.global_position, 2.0, 0.03, 0.7)
		if not _in_fog():
			arena.call("shed_shadow", l)
	_leave_lamp()


func _in_fog() -> bool:
	return arena != null and bool(arena.get("shade_phase"))


## Xong với ngọn đèn: pha thường thì bay lượn tiếp, pha sương thì tan lại vào sương
func _leave_lamp() -> void:
	if _in_fog():
		arena.call("fog_snuff_done")
		_go(Mode.VANISH)
	else:
		_go(Mode.FLINCH if _flinch_due else Mode.HOVER)


func _drop_lamp() -> void:
	if lamp:
		lamp.threat = 0.0
	lamp = null


func _approach(delta: float) -> void:
	if _player == null:
		return
	var to := _to_player()
	to.y = 0.0
	var d := to.length()
	face(to)
	if d > fan_dist + 0.3:
		var step := to.normalized() * minf(fly_speed * 1.05 * delta, d - fan_dist)
		global_position += Vector3(step.x, 0, step.z)
	elif d < fan_dist - 1.0:
		global_position -= to.normalized() * 5.0 * delta
	_clamp_in_arena()
	if (d <= fan_dist + 0.6 and _mt > 0.3 and _alt < 0.9) or _mt > 2.4:
		if _mt < 4.0 and bool(arena.call("shade_attacking")):
			return   # bóng đang gom / quả cầu đang bay: đợi, không đánh chồng
		_go(Mode.TELEGRAPH)


func _windup() -> float:
	return fan_windup_chain if _chain else fan_windup


## Vỗ cánh: một làn sóng phấn chạy ra trước mặt
func _fan_wave() -> void:
	_burst_dust(0.0)
	Sfx.play_3d(&"fan_wind_wave", global_position, 4.0, 0.03, 0.85)
	Sfx.play_3d(&"fan_tornado", global_position, -4.0, 0.03, 1.3)
	shake_camera(0.2)
	var w := WAVE.new() as MothDustWave
	w.name = "DustWave"
	w.arena = arena
	w.damage = fan_damage
	w.dim_part = fan_dim
	arena.add_child(w)
	w.global_position = global_position
	w.global_rotation = Vector3(0, atan2(_dir_lock.x, _dir_lock.z), 0)


## Phấn bay theo hướng cánh quạt; `all_round` 1 = tỏa tròn (lúc vùng dậy)
func _burst_dust(all_round: float) -> void:
	_dust.position = Vector3(0, _alt + 0.9, 0)
	_dust.rotation.y = _facing
	_dust.spread = lerpf(34.0, 180.0, all_round)
	_dust.restart()
	_dust.emitting = true


func _execute(_delta: float) -> void:
	if _player == null:
		return
	global_position = _flat(_player.global_position + Vector3(0, 0, -1.6))
	face(_to_player())
	if _mt >= 0.95 and not _fan_done:
		_fan_done = true
		_burst_dust(1.0)
		shake_camera(0.5)
		Sfx.play(&"hammer_slam", 0.0, 0.02, 0.7)
		var h := _player.get_node_or_null("Health")
		if h and int(h.get("hp")) > 0:
			h.set("_invuln", 0.0)
			h.set("_quiet_immune", 0.0)
			h.call("damage", 9999, global_position)
	elif _mt < 0.9:
		_fan_done = false


# =====================================================================
# Nhận đòn
# =====================================================================

func take_hit(amount: float, hit_dir: Vector3) -> void:
	if state == State.DEAD or not _hittable():
		return
	if _in_fog():   # chỉ bào được tới `fog_floor` – phần còn lại để dành cho cú trăng quật
		amount = minf(amount, maxf(0.0, hp - max_hp * fog_floor) / maxf(_mechanic_bonus(), 0.01))
	super(amount, hit_dir)
	if state == State.DEAD:
		return
	if mode in [Mode.TELEGRAPH, Mode.FAN, Mode.COVER, Mode.APPROACH, Mode.TO_LAMP]:
		_freeze = 0.0      # đang ra đòn: trúng đòn vẫn nháy + mất máu nhưng không khựng hình (trước đây chém liên tục kéo 1,05 s gồng thành 1,5 s)
	_check_stage()


func _check_stage() -> bool:
	if stage == 0 and hp <= max_hp * fog_at:
		hp = max_hp * fog_at
		stage = 1
		_flinch_due = false
		_drop_lamp()
		_turn_t = -1.0
		_go(Mode.ROAR)
		turned.emit()
		return true
	return false


# ---------------------------------------------------------------- các động tác của cảnh chuyển pha (MothArena._update_turn gọi)

func turn_fly(sec: float) -> void:
	_turn_from = global_position
	_turn_t = 0.0
	_turn_len = maxf(sec, 0.05)
	_alt_to = 1.7
	_alt_speed = 4.0
	_clip(&"Move", 1.5)
	Sfx.play_3d(&"fan_swing", global_position, 0.0, 0.03, 0.55)


func turn_roar() -> void:
	_eye_to = 10.0
	_jerk = 1.0
	_clip(&"Alert", 1.4, 0.1)
	Sfx.play(&"boss_roar", 1.0, 0.02, 1.3)
	shake_camera(0.35)


## Xé ra một cái bóng: giật mạnh, thân bạc thêm một bậc (`amount` 0..1)
func turn_tear(amount: float) -> void:
	_set_silver(true, amount)
	_jerk = 1.0
	_clip(&"Hurt", 1.1, 0.04)
	SUPPORT_FX.burst(self, _core(), Color(0.45, 0.2, 0.7), 26, 6.0, 0.35)
	Sfx.play_3d(&"sword_slash_2", global_position, 3.0, 0.03, 0.5)
	shake_camera(0.22)


## Mất hết bóng: xòe cánh vỗ một cái, sương tràn ra từ nó
func turn_fog() -> void:
	_set_silver(true)
	_jerk = 1.0
	_clip(&"Attack", 0.9, 0.05)
	_burst_dust(1.0)
	SUPPORT_FX.ground_pulse(self, global_position + Vector3.UP * 0.1, 9.0, Color(0.85, 0.92, 1.0))
	Sfx.play(&"fan_tornado", 0.0, 0.02, 0.6)
	Sfx.play(&"fan_wind_wave", 0.0, 0.02, 0.7)
	shake_camera(0.4)


func turn_vanish() -> void:
	_go(Mode.VANISH)


## Đòn cực mạnh (chiêu R) không được bỏ qua pha bóng
func _die(hit_dir: Vector3) -> void:
	if _check_stage():
		return
	_drop_lamp()
	hide_alert()
	hp = 0.0
	_gather.emitting = false
	mode = Mode.GONE
	super(hit_dir)


## Hạ xong: ngất, thân tan thành bụi sáng rồi biến mất (không chạy trốn như quái thường)
func _purify(_hit_dir: Vector3) -> void:
	_eye_to = 0.0
	if anim and anim.has_animation(&"Faint"):
		anim.speed_scale = 1.0
		anim.play(&"Faint", 0.1)
	var tw := create_tween()
	tw.tween_property(visual, "position:y", 0.0, 0.4)
	tw.tween_method(func(v: float) -> void: set_tint(Color(1.0, 0.95, 0.75), v), 0.0, 1.3, 0.8)
	tw.tween_callback(func() -> void:
		SUPPORT_FX.burst(self, _core(), Color(1.0, 0.85, 0.45), 60, 4.0, 0.35)
		Sfx.play_3d(&"checkpoint", global_position, 0.0, 0.02, 0.8))
	tw.tween_property(visual, "scale", Vector3.ONE * 0.02, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		purified.emit(self)
		queue_free())


# =====================================================================
# Tiện ích
# =====================================================================

func _clip(n: StringName, speed := 1.0, blend := 0.18) -> void:
	if anim == null or not anim.has_animation(n):
		return
	anim.active = true
	anim.speed_scale = speed
	if anim.current_animation != n:
		anim.play(n, blend)
	elif not LOOPS.has(n):
		anim.seek(0.0, true)


## Đứng ở phía bắc đèn, quay về nam: cánh khép trùm lấy đèn, hoa văn mắt hướng về camera
func _cover_spot(l: FireflyLamp) -> Vector3:
	return _flat(l.global_position + Vector3(0, 0, -1.75))


func _flat(p: Vector3) -> Vector3:
	return Vector3(p.x, home.y, p.z)


func _core() -> Vector3:
	return global_position + Vector3.UP * (_alt + 0.9)


## Bay tới điểm (mặt phẳng ngang); true = đã tới
func _move_to(p: Vector3, speed: float, delta: float) -> bool:
	var d := p - global_position
	d.y = 0.0
	var l := d.length()
	if l < 0.12:
		return true
	var step := minf(speed * delta, l)
	global_position += d / l * step
	if l > 0.6:
		face(d)
	return false


func _clamp_in_arena() -> void:
	var c: Vector3 = arena.call("center")
	var d := global_position - c
	d.y = 0.0
	var r: float = float(arena.get("radius")) - 1.5
	if d.length() > r:
		global_position = _flat(c + d.normalized() * r)


func _bar_color() -> Color:
	return Color(0.72, 0.36, 1.0)


func _update_bar() -> void:
	super()
	if _bar and mode in [Mode.HIDDEN, Mode.INTRO, Mode.GONE, Mode.VANISH, Mode.EXECUTE]:
		_bar.visible = false


## Rơi / kẹt thì trận tự lo, không về `home` như quái thường
func can_hazard_respawn() -> bool:
	return false
