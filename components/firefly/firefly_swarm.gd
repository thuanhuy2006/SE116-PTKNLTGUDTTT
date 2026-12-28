class_name FireflySwarm
extends Node3D

## ÁNH SÁNG CỦA FOXY (map Rừng đêm) – người chơi chỉ cần nhìn VÙNG SÁNG quanh mình (24/12/2026, trước đây phải đếm số con đom đóm).
##   - `count` (0..max_count) là lượng sáng nội bộ; vùng sáng co lại LIÊN TỤC theo thời gian (`level()`), đầy → tắt = `max_count` ×
##     `burn_interval` = 10 giây; `low_time` giây cuối chập chờn + tiếng báo.
##   - Tàn ở MỌI NƠI ngoài vùng sáng đèn / lồng, kể cả chỗ không sương và cả lúc đang thắp đèn. Chỉ lối sương tập (`harmless`) là không.
##   - Còn sáng (`is_lit`) là thắp được đèn, thắp KHÔNG tốn ánh sáng (FireflyLamp). Đứng trong đèn đã thắp / lồng đã mở thì hồi dần.
##   - Bị cướp / trúng đòn: `dim(phần)` – sóng sương mất một nửa, phấn bướm mất một phần tư; ong cướp HẾT (`steal_all`).
##   - Trong sương mà hết sáng – MẤT TỈNH TÁO (`mind`, shader sanity_dark): tầm nhìn vẫn ~80% nhưng đầu óc quay cuồng – màu nhạt dần, tim đập,
##     từ ~3 s cảnh chao đảo + nhòe đôi (điện thoại: camera nghiêng qua lại); từ `dark_hurt` 6 giây máu tụt đều (êm, không khựng / chớp đỏ),
##     có thể gục.
##   - Đầu map Foxy CHƯA có đàn (`has_swarm` = false): mở lồng đom đóm đầu tiên mới có ánh sáng.
##   - Về checkpoint (rơi vực / nước, hồi sinh) là MẤT đàn – lại gần lồng đã mở là có lại.
## Group "fog_clearer": NightFog đọc `fog_clear_points()` để khoét sương quanh Foxy.

signal changed(count: int)

## Sương dày từ mức này mới tính là "trong sương" (mất tỉnh táo, bị cào khi hết ánh sáng)
const FOG_BURNS := 0.75
const SAVE_SECTION := "forest_night"
const SAVE_KEY := "has_swarm"
const POOL_COLOR := Color(1.0, 0.78, 0.4, 0.3)
const CHILL := Color(0.66, 0.86, 1.0)
const DAMAGE_NUMBERS := preload("res://ui/hud/damage_numbers.gd")
const FOXY_LIFT := preload("res://components/firefly/foxy_lift.gd")
## ÁNH TRĂNG (nhận từ Cây Trăng, 27/12/2026): trắng bạc ánh hồng + cánh hoa bay cùng đom đóm – nhìn là biết ánh sáng đã KHÁC, không lẫn với màu vàng của
## đèn / lồng. Trước đó chỉ rộng thêm 0,8 m, lâu thêm 3 s, vẫn màu vàng: rời đèn 3 giây là bằng hệt lúc chưa nhận, không ai thấy mình mạnh lên
const MOON_POOL := Color(0.86, 0.82, 1.0, 0.36)
const MOON_LIGHT := Color(0.93, 0.9, 1.0)
const MOON_DOT := Color(1.0, 0.95, 0.98)
const PETAL := preload("res://assets/models/forest_night/moon_tree/petal.png")
const PETAL_SHADER := preload("res://assets/shaders/moon_orbit.gdshader")
const PETALS := 10

@export var max_count := 8
@export var start_with_swarm := false
## Đã nhận ánh trăng (Cây Trăng nở hoa sau trận Bướm đêm): vùng sáng rộng hơn và lâu tàn hơn – nửa sau của map bật sẵn
@export var moon_light := false
## Nhỉnh hơn một ngọn đèn (`FireflyLamp.clear_radius` 5 m)
@export var moon_radius := 5.2
@export var moon_seconds := 13.0
## Còn trên chừng này phần thời gian thì vùng sáng giữ nguyên độ rộng, dưới đó mới co (ánh sáng thường co ngay từ giây đầu)
@export var moon_hold := 0.5
## Ngoài ánh đèn / lồng: bao nhiêu giây thì một con đom đóm tàn (đầy đàn 8 con = 10 s)
@export var burn_interval := 1.25
## Trong vùng sáng đèn đã thắp: bao nhiêu giây thì hồi một con (0 con → đầy đàn ≈ 3,6 s)
@export var refill_interval := 0.45
@export var radius_full := 3.8
@export var radius_min := 1.7
## Còn chừng này giây thì vùng sáng chập chờn báo sắp tắt
@export var low_time := 3.0
## Cạnh lồng đã mở: hồi nhanh hơn đèn
@export var cage_interval := 0.2
## Hết sáng trong sương: choáng sau `dark_warn` s, sau `dark_hurt` s máu tụt đều – mỗi `dark_tick` s mất `dark_damage` (2,5 máu / s)
@export var dark_warn := 3.0
@export var dark_hurt := 6.0
@export var dark_tick := 0.4
@export var dark_damage := 1

var has_swarm := false
var count := 0
var in_fog := false
## Tương thích code cũ (trước đây có chỉ số năng lượng riêng): 1 khi còn ánh sáng, 0 khi tối
var energy: float:
	get:
		return 1.0 if is_lit() else 0.0

var _pool: MeshInstance3D
var _was_resp := false
var _player: Node3D
var _dots: Array[MeshInstance3D] = []
var _phase: Array[Vector3] = []
var _light: OmniLight3D
var _petal_mm: MultiMeshInstance3D
var _petal_mat: ShaderMaterial
## 0 = màu đom đóm, 1 = màu ánh trăng · bừng sáng lúc vừa nhận (1 → 0)
var _moon := 0.0
var _gain := 0.0
var _t := 0.0
var _flash := 0.0
var _burn_t := 0.0
var _refill_t := 0.0
var _dark_t := 0.0
var _hurt_t := 0.0
var _dot_mat: StandardMaterial3D
var _dying: Array = []
var _homing: Array = []
## Ong đang nối sợi hút vào đàn (chỉ một con một lúc)
var drainer: Node = null
var drain_rest := 0.0
var weak := 0.0
var _low_told := false
var _mist: CPUParticles3D
## Phấn bóng bướm bịt mắt: còn bấy nhiêu giây vùng sáng chỉ còn một nửa
var smother := 0.0
## Đang xem cảnh (chuyển pha trận Bướm đêm): ánh sáng không tàn, bóng tối không cắn
var frozen := false
## Vừa bị ong hút một con: vùng sáng thụt lại rồi nở ra (1 → 0)
var _dip := 0.0
const MIND_SHADER := preload("res://assets/shaders/sanity_dark.gdshader")
const MIND_LITE_SHADER := preload("res://assets/shaders/sanity_dark_lite.gdshader")
## Ra khỏi bóng tối: từ kiệt quệ về tỉnh hẳn trong chừng này giây
const MIND_RECOVER := 1.0
## Mức mất tỉnh táo: 0 tỉnh · 1 lúc bắt đầu mất máu (`dark_hurt` s) · tối đa 1,5
var mind := 0.0
var _mind_rect: ColorRect
var _mind_mat: ShaderMaterial
var _beat_t := 0.0
var _beat := 0.0
var _seep_sum := 0
var _seep_show := 0.0
var _lite := false
var _swayed: Camera3D
var _dark_hinted := false
var _harmless := false
var _shock_t := 0.0
var _burning := false
## Đèn / lồng đang soi Foxy (null = không) · Foxy tự sáng nhẹ khi đứng chỗ tối
var _near_light: Node3D
var _lift: FOXY_LIFT


func _ready() -> void:
	add_to_group("fog_clearer")
	add_to_group("firefly_swarm")
	top_level = true
	has_swarm = start_with_swarm or bool(SaveManager.get_value(SAVE_SECTION, SAVE_KEY, false))
	if has_swarm:
		count = max_count
	_dot_mat = StandardMaterial3D.new()
	_dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dot_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_dot_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_dot_mat.albedo_color = Color(1.0, 0.9, 0.45)
	_dot_mat.albedo_texture = _dot_tex()
	if moon_light:
		keep_moon()
	var q := QuadMesh.new()
	q.size = Vector2(0.32, 0.32)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in max_count:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = _dot_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_dots.append(mi)
		_phase.append(Vector3(rng.randf() * TAU, rng.randf_range(0.7, 1.3), rng.randf() * TAU))
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.86, 0.5)
	_light.shadow_enabled = false
	_light.position = Vector3(0, 2.4, 0)
	add_child(_light)
	# quầng sáng trên mặt đất (cộng màu) – đúng bán kính lỗ sương
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.albedo_color = POOL_COLOR
	pmat.albedo_texture = _soft_tex()
	pmat.render_priority = 5
	_pool = MeshInstance3D.new()
	_pool.mesh = pm
	_pool.material_override = pmat
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool.position.y = 0.06
	add_child(_pool)
	_build_petals()
	_tint_dots()
	# mất tỉnh táo khi ở trong sương không có ánh sáng
	var cl := CanvasLayer.new()
	cl.layer = 0   # trên cảnh 3D, dưới HUD – vẫn đọc được thanh máu
	add_child(cl)
	_mind_mat = ShaderMaterial.new()
	_lite = StylizedFire.lite_glow()
	_mind_mat.shader = MIND_LITE_SHADER if _lite else MIND_SHADER
	_mind_rect = ColorRect.new()
	_mind_rect.name = "SanityDark"
	_mind_rect.material = _mind_mat
	_mind_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mind_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mind_rect.visible = false
	cl.add_child(_mind_rect)
	_build_mist()
	_lift = FOXY_LIFT.new()
	_lift.name = "FoxyLift"
	add_child(_lift)
	_lift.setup(owner.get("player") as Node if owner else null)


## Đứng trong ánh đèn đã thắp / cạnh lồng đã mở: đom đóm bay về đàn, vùng sáng nở dần ra (đèn đang bị quái dập thì không)
func _refill(light: Node3D, delta: float) -> void:
	var cage := light is FireflyCage
	if light == null or (not cage and not has_swarm) or (not cage and (light as FireflyLamp).threat > 0.0):
		_refill_t = 0.0
		return
	_burn_t = maxf(0.0, _burn_t - delta * 4.0)
	if has_swarm and count >= max_count:
		_refill_t = 0.0
		return
	if not has_swarm:   # vừa hồi sinh: lại gần lồng đã mở là có đàn
		has_swarm = true
		SaveManager.set_value(SAVE_SECTION, SAVE_KEY, true)
	_refill_t += delta
	if _refill_t < (cage_interval if cage else refill_interval):
		return
	_refill_t = 0.0
	count += 1
	_spawn_dying(light.global_position + Vector3(0, 1.4, 0), _player.global_position + Vector3(0, 1.3, 0))
	changed.emit(count)


## Có ánh sáng không: phải có đàn và còn ít nhất 1 con
func is_lit() -> bool:
	return has_swarm and count > 0


## Chỗ Foxy đang đứng sáng tới đâu, 0..1 (FoxyLift dùng): trong vùng đèn / lồng = 1; ngoài đó thì theo đàn đom đóm – còn trên nửa là sáng đủ,
## cạn dần thì tối dần
func light_on_foxy() -> float:
	return 1.0 if is_instance_valid(_near_light) else smoothstep(0.0, 0.5, level())


## Lượng sáng còn lại 0..1, tụt mượt theo thời gian
func level() -> float:
	if not is_lit():
		return 0.0
	return clampf((float(count) - _burn_t / maxf(burn_interval, 0.01)) / float(max_count), 0.0, 1.0)


## Còn bao nhiêu giây ánh sáng (nếu đứng ngoài đèn)
func seconds_left() -> float:
	return level() * max_count * burn_interval


## Bán kính vùng sáng (m) – co lại liên tục, mấy giây cuối chập chờn
func radius() -> float:
	if not is_lit():
		return 0.0
	var k := smoothstep(0.0, moon_hold, level()) if moon_light else level()
	var r := lerpf(radius_min, radius_full, k) * (1.0 - 0.35 * _dip) * (1.0 - 0.5 * weak)
	var left := seconds_left()
	if _burning and left < low_time:
		r *= 1.0 - (0.06 + 0.16 * (1.0 - left / low_time)) * absf(sin(_t * 9.0))
	return r


func fog_clear_points() -> Array[Vector4]:
	if _player == null:
		return []
	if not is_lit():
		# không có ánh sáng: chỉ một khe mờ quanh Foxy để còn thấy mình (không thấy đường); dời về bắc vì camera nhìn chéo – không thì
		# sương che mất đầu Foxy
		return [Vector4(_player.global_position.x, _player.global_position.z - 0.9, 2.0, 0.92)]
	# phần nguyên của w = 1: ánh trăng – sương quanh đó ánh bạc thay vì vàng (night_fog_v2)
	return [Vector4(_player.global_position.x, _player.global_position.z, radius(), 0.95 + (1.0 if moon_light else 0.0))]


## Mất một phần ánh sáng (sóng sương 0,5 · phấn / bóng bướm 0,25 của lượng ĐẦY): vùng sáng thụt lại thấy rõ, đom đóm văng về `to`
func dim(part: float, to: Vector3) -> bool:
	if not is_lit():
		return false
	var k := mini(count, maxi(1, roundi(part * max_count)))
	count -= k
	for i in k:
		_spawn_dying(_player.global_position + Vector3(0, 1.3, 0), to)
	_dip = 1.0
	_flash = 0.7
	changed.emit(count)
	return true


## Ong cướp sạch: tắt phụt. Trả false nếu vốn không có gì để cướp
func steal_all() -> bool:
	if not is_lit():
		return false
	count = 0
	_burn_t = 0.0
	changed.emit(count)
	return true


func give(n: int) -> void:
	if not has_swarm or n <= 0:
		return
	count = mini(max_count, count + n)
	_flash = 0.0
	changed.emit(count)


## Ong hút sáng: mỗi lúc chỉ một con được nối sợi; vừa có con no bỏ chạy thì các con khác chờ `drain_rest` giây
func can_drain(who: Node) -> bool:
	return is_lit() and drain_rest <= 0.0 and (not is_instance_valid(drainer) or drainer == who)


## Đom đóm bị cướp bay về: từng con đuổi theo Foxy, tới nơi mới nhập đàn
func give_back(n: int, from: Vector3) -> void:
	for i in n:
		var mi := _dot_node()
		mi.global_position = from
		var a := TAU * i / maxi(n, 1)
		_homing.append({"n": mi, "t": -0.09 * i, "from": from + Vector3(cos(a), 0.6, sin(a)) * 0.9})


func _update_homing(delta: float) -> void:
	for f in _homing.duplicate():
		f.t += delta / 0.8
		var mi: MeshInstance3D = f.n
		var k := clampf(f.t, 0.0, 1.0)
		var to := _player.global_position + Vector3(0, 1.3, 0)
		mi.global_position = (f.from as Vector3).lerp(to, k * k) + Vector3.UP * 1.2 * sin(k * PI)
		mi.scale = Vector3.ONE * (1.3 + 0.3 * sin(_t * 12.0))
		if f.t >= 1.0:
			mi.queue_free()
			_homing.erase(f)
			if has_swarm:
				if count == 0:
					_burn_t = 0.0
				give(1)
				Sfx.play(&"pickup_material", -4.0, 0.03, 1.3)


## Trúng sóng sương lúc hết đom đóm: mất tỉnh táo ngay từ mức 2 (tầm nhìn khép lại)
func dark_shock() -> void:
	_shock_t = 1.2


## Mở lồng đom đóm đầu tiên: nhận đàn (lưu lại)
func obtain() -> void:
	if not has_swarm:
		has_swarm = true
		SaveManager.set_value(SAVE_SECTION, SAVE_KEY, true)
	refill_full()


## Đã có ánh trăng từ trước (nửa sau, hoặc vào lại nửa đầu khi Cây Trăng đã nở): áp ngay, không hiệu ứng
func keep_moon() -> void:
	moon_light = true
	radius_full = moon_radius
	burn_interval = moon_seconds / max_count
	_moon = 1.0
	_tint_dots()


## Cây Trăng nở hoa: đàn đầy lại, vùng sáng đổi màu và NỞ RA trong `sec` giây rồi giữ luôn. Không nở quá rồi co lại (ấn tượng cuối thành "nhỏ đi"),
## không dùng `_flash` (chớp đỏ = tín hiệu bị cướp ánh sáng)
func receive_moon(sec := 1.6) -> void:
	if moon_light:
		return
	obtain()
	var from := radius_full
	keep_moon()
	radius_full = from
	_moon = 0.0
	_gain = 1.0
	_flash = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "radius_full", moon_radius, sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_moon", 1.0, sec * 0.7)
	tw.tween_property(self, "_gain", 0.0, sec * 1.4).set_trans(Tween.TRANS_SINE)
	tw.tween_method(func(_v: float) -> void: _tint_dots(), 0.0, 1.0, sec * 0.7)
	tw.chain().tween_callback(_tint_dots)


## Mất đàn (về checkpoint): không còn ánh sáng tới khi mở lồng đom đóm mới
func lose() -> void:
	has_swarm = false
	count = 0
	SaveManager.set_value(SAVE_SECTION, SAVE_KEY, null)
	changed.emit(count)


func refill_full() -> void:
	var was := count < max_count
	count = max_count
	_burn_t = 0.0
	if was:
		changed.emit(count)


func is_full() -> bool:
	return has_swarm and count >= max_count


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta * 2.0)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	var p := _player.global_position
	global_position = p
	# vừa hồi sinh ở checkpoint xong → mất đàn đom đóm
	var lvl := get_tree().current_scene
	var resp: bool = lvl != null and lvl.get("is_respawning") == true
	if _was_resp and not resp:
		lose()
		_dark_t = 0.0
	_was_resp = resp
	in_fog = _in_fog(p)
	var near_light := _near_lit_light(p)
	_near_light = near_light
	var sheltered := near_light != null
	_refill(near_light, delta)
	# đom đóm tàn dần Ở MỌI NƠI, cả ngoài sương (trừ trong ánh đèn / lồng và lối sương hướng dẫn) – ra khỏi ánh đèn là
	# đồng hồ chạy, nên lồng ở cửa mỗi vùng sương mới có ý nghĩa. Ngoài sương hết đom đóm thì không bị phạt gì thêm
	_burning = is_lit() and not sheltered and not _harmless and not frozen
	if _burning:
		_burn_t += delta
		if _burn_t >= burn_interval:
			_burn_t = 0.0
			count -= 1
			_spawn_dying(p + Vector3(0, 1.4, 0), p + Vector3(randf_range(-0.6, 0.6), 3.2, randf_range(-0.6, 0.6)))
			changed.emit(count)
	if _burning and in_fog and seconds_left() < low_time:
		if not _low_told:
			_low_told = true
			Sfx.play(&"stamina_empty", -9.0, 0.02, 1.35)
	elif level() > 0.5:
		_low_told = false
	# sương cắn khi không có ánh sáng
	var dark := in_fog and not sheltered and not is_lit() and not _harmless and not resp and not frozen
	if dark:
		_dark_t += delta
	elif is_lit() or sheltered or resp:
		_dark_t = 0.0
	else:     # sương chỉ hé ra một lúc (gió hút trước sóng sương) hoặc vừa ra khỏi sương: hồi dần chứ không xóa sạch
		_dark_t = maxf(0.0, minf(_dark_t, dark_hurt) - delta * 1.5)
	if _shock_t > 0.0:
		_shock_t = 0.0 if is_lit() or sheltered else _shock_t - delta
		_dark_t = maxf(_dark_t, dark_warn + 0.6)
	if _dark_t >= dark_hurt:
		_hurt_t -= delta
		if _hurt_t <= 0.0:
			_hurt_t = dark_tick
			_seep()
	else:
		_hurt_t = 0.0
	_update_mind(delta)
	_lift.setup(_player)
	_lift.update(light_on_foxy(), delta)
	_animate(delta)
	_update_dying(delta)
	_update_homing(delta)
	drain_rest = maxf(0.0, drain_rest - delta)
	_dip = maxf(0.0, _dip - delta * 2.2)
	smother = maxf(0.0, smother - delta)
	weak = move_toward(weak, 0.0 if smother <= 0.0 else 1.0, delta * 3.5)


## Mất tỉnh táo: tăng theo thời gian ở trong bóng tối, có ánh sáng lại thì tan trong `MIND_RECOVER` giây
func _update_mind(delta: float) -> void:
	var target := clampf(_dark_t / maxf(dark_hurt, 0.1), 0.0, 1.5)
	mind = target if target > mind else move_toward(mind, target, delta * 1.5 / MIND_RECOVER)
	_mist.emitting = _dark_t >= dark_warn
	_beat = maxf(0.0, _beat - delta * 3.5)
	_mind_rect.visible = mind > 0.001
	_sway_camera()
	if not _mind_rect.visible:
		_beat_t = 0.0
		return
	if _dark_t >= dark_warn * 0.5:
		_beat_t -= delta
		if _beat_t <= 0.0:
			var k := clampf(mind, 0.0, 1.5) / 1.5
			_beat_t = lerpf(1.15, 0.5, k)
			_beat = 1.0
			Sfx.play(&"heartbeat", lerpf(-6.0, 3.0, k), 0.02, lerpf(0.92, 1.12, k))
	if _dark_t > 10.0 and not _dark_hinted:
		_dark_hinted = true
		get_tree().call_group("hud", "show_hint", "Không còn ánh sáng… phải quay lại đèn hoặc lồng đom đóm!")
	var vp := get_viewport()
	var cam := vp.get_camera_3d()
	var size := vp.get_visible_rect().size
	if cam and _player and size.y > 0.0:
		_mind_mat.set_shader_parameter("center", cam.unproject_position(_player.global_position + Vector3.UP) / size)
		_mind_mat.set_shader_parameter("aspect", size.x / size.y)
	_mind_mat.set_shader_parameter("mind", mind)
	_mind_mat.set_shader_parameter("beat", _beat)


func _animate(_delta: float) -> void:
	var r := radius()
	var lit := is_lit()
	# con sắp tàn (nửa sau của chu kỳ tàn) chập chờn – báo sắp mất một con
	var fading := seconds_left() < low_time
	for i in _dots.size():
		var d := _dots[i]
		d.visible = i < count and lit
		if not d.visible:
			continue
		var ph := _phase[i]
		var a := ph.x + _t * 0.9 * ph.y
		var rr := lerpf(0.7, 1.4, 0.5 + 0.5 * sin(_t * 0.7 + ph.z))
		d.position = Vector3(cos(a) * rr, 1.3 + 0.45 * sin(_t * 1.7 + ph.z), sin(a) * rr)
		var s := 0.75 + 0.35 * sin(_t * 6.0 + ph.z * 3.0)
		if fading:
			s *= 0.3 + 0.7 * absf(sin(_t * 14.0))
		if weak > 0.0:
			s *= lerpf(1.0, 0.25 + 0.75 * absf(sin(_t * 17.0 + ph.x * 5.0)), weak)
		d.scale = Vector3.ONE * s
	_light.omni_range = r * 2.2
	_light.light_energy = (1.0 + 2.0 * level()) * (1.0 - 0.45 * weak) * (1.0 + 1.2 * _gain) if lit else 0.0
	_light.light_color = Color(1.0, 0.84, 0.5).lerp(MOON_LIGHT, _moon).lerp(Color(1.0, 0.3, 0.25), _flash)
	_pool.visible = lit
	_pool.scale = Vector3(r, 1.0, r) * 1.45
	(_pool.material_override as StandardMaterial3D).albedo_color = POOL_COLOR.lerp(MOON_POOL, _moon) \
			.lerp(Color(1.0, 0.97, 1.0, 0.75), _gain).lerp(Color(1.0, 0.3, 0.25, 0.4), _flash)
	_petal_mm.visible = lit and _moon > 0.0
	if _petal_mm.visible:
		_petal_mat.set_shader_parameter("amount", level() * _moon)


func _tint_dots() -> void:
	_dot_mat.albedo_color = Color(1.0, 0.9, 0.45).lerp(MOON_DOT, _moon)


## Cánh hoa bay quanh đàn (1 lượt vẽ); ánh sáng cạn dần thì tắt từng cánh
func _build_petals() -> void:
	_petal_mat = _petal_material()
	var q := QuadMesh.new()
	q.size = Vector2(0.34, 0.34)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = PETALS
	mm.custom_aabb = AABB(Vector3(-2.6, 0, -2.6), Vector3(5.2, 2.6, 5.2))
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in PETALS:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), (i + rng.randf() * 0.5) / PETALS, rng.randf(), 0.08 + 0.42 * i / (PETALS - 1.0)))
	_petal_mm = MultiMeshInstance3D.new()
	_petal_mm.name = "MoonPetals"
	_petal_mm.multimesh = mm
	_petal_mm.material_override = _petal_mat
	_petal_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_petal_mm.visible = false
	_petal_mm.add_to_group("xray_ignore")
	_petal_mm.add_to_group("no_highlight")
	add_child(_petal_mm)


static func _petal_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PETAL_SHADER
	m.set_shader_parameter("tex", PETAL)
	return m


## Một con đom đóm rời đàn: bay từ `from` tới `to` rồi tắt
func _spawn_dying(from: Vector3, to: Vector3) -> void:
	var mi := _dot_node()
	mi.global_position = from
	_dying.append({"n": mi, "t": 0.0, "from": from, "to": to})


func _dot_node() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.36, 0.36)
	mi.mesh = q
	mi.material_override = _dot_mat
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _update_dying(delta: float) -> void:
	for f in _dying.duplicate():
		f.t += delta / 0.9
		var mi: MeshInstance3D = f.n
		var k := minf(f.t, 1.0)
		mi.global_position = (f.from as Vector3).lerp(f.to, k * (2.0 - k))
		mi.scale = Vector3.ONE * (1.0 - k) * (0.6 + 0.4 * absf(sin(f.t * 20.0)))
		if f.t >= 1.0:
			mi.queue_free()
			_dying.erase(f)


## Sương lạnh ngấm vào người: máu tụt đều, có thể gục. Êm hoàn toàn (PlayerHealth.seep) – mỗi nhịp 0,4 s mà khựng / chớp đỏ / đứng hình thì
## cả màn hình giật liên tục. Số máu mất gộp lại, ~1,2 s hiện một lần.
func _seep() -> void:
	var h := _player.get_node_or_null("Health")
	if h == null or not h.has_method("seep") or not h.call("seep", dark_damage):
		return
	_seep_sum += dark_damage
	_seep_show += dark_tick
	if _seep_show < 1.2:
		return
	var dn := DAMAGE_NUMBERS.of(get_tree())
	if dn:
		dn.call("pop", _player.global_position + Vector3.UP * 2.2, float(_seep_sum), "-", CHILL, 17, 77001)
	_seep_sum = 0
	_seep_show = 0.0


## Bản điện thoại không nhòe đôi được: camera nghiêng qua lại theo nhịp choáng
func _sway_camera() -> void:
	var k := smoothstep(0.35, 1.0, mind) if _lite else 0.0
	var cam := get_viewport().get_camera_3d()
	if k > 0.0 and cam != null and _player != null and _player.is_ancestor_of(cam):
		if _swayed != cam and is_instance_valid(_swayed):
			_swayed.rotation.z = 0.0
		_swayed = cam
		cam.rotation.z = deg_to_rad(2.4) * k * sin(_t * 1.5) + deg_to_rad(0.7) * k * sin(_t * 3.7)
	elif is_instance_valid(_swayed):
		_swayed.rotation.z = 0.0
		_swayed = null


## Hơi sương lạnh cuộn VÀO Foxy lúc đứng trong tối – lý do máu tụt phải nhìn thấy được
func _build_mist() -> void:
	_mist = CPUParticles3D.new()
	_mist.name = "ColdMist"
	_mist.emitting = false
	_mist.amount = 14
	_mist.lifetime = 1.5
	_mist.local_coords = true
	_mist.position.y = 0.9
	_mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_mist.emission_ring_axis = Vector3.UP
	_mist.emission_ring_radius = 2.4
	_mist.emission_ring_inner_radius = 1.9
	_mist.emission_ring_height = 0.6
	_mist.gravity = Vector3.ZERO
	_mist.radial_accel_min = -2.4
	_mist.radial_accel_max = -1.8
	_mist.tangential_accel_min = 0.5
	_mist.tangential_accel_max = 0.9
	_mist.scale_amount_min = 0.8
	_mist.scale_amount_max = 1.3
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.8, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.34), Color(1, 1, 1, 0.26), Color(1, 1, 1, 0)])
	_mist.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(1.3, 1.3)
	_mist.mesh = q
	_mist.material_override = mist_material()
	_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mist)


static func mist_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = CHILL
	m.albedo_texture = _soft_tex()
	m.render_priority = 24
	return m


## Vật liệu hạt (instancing) – ShaderWarmup vẽ trước
static func warm_instanced_materials() -> Array[Material]:
	return [mist_material(), _petal_material()]


## Vệt sáng tròn mềm đều, không viền (quầng dưới chân Foxy, hơi sương)
static func _soft_tex() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.65, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.72), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


func _in_fog(p: Vector3) -> bool:
	_harmless = false
	var hit := false
	for f in get_tree().get_nodes_in_group("night_fog"):
		# theo sương NHÌN THẤY, không theo khung `rect` (mép khung trông như không có sương mà đom đóm vẫn tàn)
		if (f as NightFog).thickness_at(p) >= FOG_BURNS:
			hit = true
			if f.get("harmless") == true:
				_harmless = true
	return hit


func _near_lit_light(p: Vector3) -> Node3D:
	for n in get_tree().get_nodes_in_group("firefly_light"):
		if n.has_method("lights_point") and n.lights_point(p):
			return n
	return null


static func _pool_tex() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.55))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.7, Color(1, 1, 1, 0.4))
	g.add_point(0.86, Color(1, 1, 1, 0.75))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t


static func _dot_tex() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.25, Color(1, 1, 1, 0.9))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 32
	t.height = 32
	return t
