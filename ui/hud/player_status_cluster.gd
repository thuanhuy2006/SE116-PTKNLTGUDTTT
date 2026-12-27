@tool
class_name PlayerStatusCluster
extends Control

## Cụm trạng thái người chơi (trên-trái) dùng khung cáo ngang 8 tinh thể (frame_player_fox.webp
## và mask_player_fox_apertures.webp). Toàn bộ hiệu ứng đổ màu và hào quang dùng hai shader
## GL Compatibility gắn sẵn trong scene: BehindReadyAura (hào quang mặt trời khi nộ đầy 100% và
## quầng sáng sau mỗi tinh thể đầy) cùng GaugeFills (rãnh HP ống trụ có vệt mất máu, huy
## hiệu nộ chân cáo và 8 tinh thể tỷ lệ theo tổng năng lượng). Hạt lửa CrystalFire_0..7 đặt phía sau
## GaugeFills và Frame để giữ sắc nét từng mặt cắt tinh thể.
## Đặc tả nguồn: ADR 0004, ADR 0008, ADR 0009 và Ticket 06.

## Báo chủ sở hữu giải lại bố cục khi tham số do nó đọc đổi; không mang dữ liệu.
signal layout_changed

const VIEWPORT_HEIGHT_SETTING := "display/window/size/viewport_height"
const FRAME_ASPECT := 957.0 / 403.0
const REF_CLUSTER_H := 148.0
const CRYSTAL_COUNT := 8
## Biên chặn dưới 8.0 khi chưa đủ weapon_max (> 1 ULP của fp16 tại 8.0 là 0.0078125).
const CRYSTAL_SUBFULL_CAP := 0.01

## Tọa độ UV chuẩn hóa đo từ frame_player_fox_8c.webp (957x403).
const AVATAR_CENTER_UV := Vector2(0.2440, 0.4417)
const AVATAR_RADIUS_H_UV := 0.2599
const AVATAR_OVERBLEED := 1.05
const PAW_CENTER_UV := Vector2(0.1087, 0.7407)
const PAW_KEYCAP_CENTER_UV := Vector2(0.1641, 0.8734)
const PAW_KEYCAP_SIZE_UV := Vector2(0.0580, 0.1250)
const HP_RECT_UV := Rect2(0.3459, 0.5285, 0.5496, 0.1365)
const CRYSTAL_CENTERS_UV: Array[Vector2] = [
	Vector2(0.4843, 0.4116),
	Vector2(0.5340, 0.4116),
	Vector2(0.5838, 0.4117),
	Vector2(0.6336, 0.4117),
	Vector2(0.6835, 0.4116),
	Vector2(0.7333, 0.4117),
	Vector2(0.7830, 0.4117),
	Vector2(0.8331, 0.4120),
]

const BLINK_ALPHA_LOW := 0.35
const BLINK_HALF_PERIOD := 0.08

## Tỷ lệ chiều cao cụm theo chiều cao viewport (148 / 648 -> 351 x 148, chừa khoảng trống trên WeaponBar y = 186).
@export var cluster_height_ratio: float = 0.228395:
	set(v):
		if v == cluster_height_ratio:
			return
		cluster_height_ratio = v
		_reapply_layout()
		layout_changed.emit()

## Lề trái-trên (25 / 648 @ 648p); GameHud đọc qua layout_changed.
@export var margin_ratio: float = 0.038580:
	set(v):
		if v == margin_ratio:
			return
		margin_ratio = v
		layout_changed.emit()

@export var frame_texture: Texture2D = null:
	set(v):
		frame_texture = v
		_apply_frame_textures()

@export var mask_texture: Texture2D = null:
	set(v):
		mask_texture = v
		_apply_frame_textures()

@export var ult_potion_texture: Texture2D = null:
	set(v):
		ult_potion_texture = v
		_apply_frame_textures()

@export_group("Avatar")
## Ảnh đại diện trong ô tròn phía sau viền đồng; rỗng thì dùng màu dự phòng và chữ caption.
@export var avatar_texture: Texture2D = null:
	set(v):
		avatar_texture = v
		_apply_avatar()
## Màu nền dự phòng cho đĩa avatar khi chưa có ảnh.
@export var avatar_color: Color = Color("#E8A0BF"):
	set(v):
		avatar_color = v
		_apply_avatar()
## Chữ dự phòng trên đĩa avatar khi chưa có ảnh.
@export var avatar_caption: String = "Foxy":
	set(v):
		avatar_caption = v
		_apply_avatar()

@export_group("HP Bar")
## Giá trị xem trước của thanh sinh lực ngang.
@export var health_value: float = 100.0:
	set(v):
		health_value = v
		if is_node_ready():
			_sync_hp_preview()
## Mức tối đa xem trước của thanh sinh lực.
@export var health_max_value: float = 100.0:
	set(v):
		health_max_value = v
		if is_node_ready():
			_sync_hp_preview()
## Hiện hay ẩn nhãn số trên thanh sinh lực.
@export var health_show_value: bool = true:
	set(v):
		health_show_value = v
		_apply_hp_readout()
## Giữ tương thích nhóm export ADR 0008.
@export var health_highlight_full: bool = false:
	set(v):
		health_highlight_full = v
		_sync_shaders()
@export var health_fill_color: Color = Color(0.88, 0.14, 0.20, 1.0):
	set(v):
		health_fill_color = v
		_sync_shaders()
@export var health_damage_color: Color = Color(0.45, 0.09, 0.13, 1.0):
	set(v):
		health_damage_color = v
		_sync_shaders()
@export var health_bg_color: Color = Color(0.11, 0.05, 0.06, 0.92):
	set(v):
		health_bg_color = v
		_sync_shaders()
@export var enable_damage_animation: bool = true:
	set(v):
		enable_damage_animation = v
		if not v and is_node_ready():
			_cut_hp_indicator()
@export var damage_animation_delay_ms: int = 500:
	set(v):
		damage_animation_delay_ms = maxi(0, v)
@export var damage_drain_duration: float = 0.5:
	set(v):
		damage_drain_duration = maxf(0.0, v)

@export_group("Ultimate Meter")
## Giá trị xem trước của huy hiệu nộ chân cáo.
@export var ultimate_value: float = 0.0:
	set(v):
		ultimate_value = v
		if is_node_ready():
			_sync_ult_preview()
## Mức tối đa xem trước của huy hiệu nộ.
@export var ultimate_max_value: float = 100.0:
	set(v):
		ultimate_max_value = v
		if is_node_ready():
			_sync_ult_preview()
@export var ultimate_show_value: bool = false
@export var ultimate_highlight_full: bool = true:
	set(v):
		ultimate_highlight_full = v
		_sync_shaders()
		_sync_particles()
@export var ultimate_glow_when_full: bool = true:
	set(v):
		ultimate_glow_when_full = v
		_sync_shaders()
		_sync_particles()
@export_range(0, 3) var ultimate_full_effect: int = 2:
	set(v):
		ultimate_full_effect = v
		_sync_shaders()
		_sync_particles()
@export var ultimate_key_label: String = "R":
	set(v):
		ultimate_key_label = v
		_apply_ult_key_label()
@export var ultimate_glow_color: Color = Color(1.0, 0.74, 0.16, 1.0):
	set(v):
		ultimate_glow_color = v
		_sync_shaders()

@export_group("Weapon Gauge")
## Giá trị xem trước của 8 tinh thể năng lượng (mỗi tinh thể chiếm 1/8 thanh năng lượng).
@export var weapon_value: float = 20.0:
	set(v):
		weapon_value = v
		if is_node_ready():
			_sync_weapon_preview()
## Mức tối đa xem trước của thanh tinh thể năng lượng.
@export var weapon_max_value: float = 20.0:
	set(v):
		weapon_max_value = v
		if is_node_ready():
			_sync_weapon_preview()
## Thời gian trượt mượt mực năng lượng giữa hai giá trị (0 = nhảy tức thì).
@export var weapon_smooth_duration: float = 0.14:
	set(v):
		weapon_smooth_duration = maxf(0.0, v)
@export var weapon_show_value: bool = false
@export var weapon_highlight_full: bool = true:
	set(v):
		weapon_highlight_full = v
		_sync_shaders()
		_sync_particles()
@export var weapon_glow_when_full: bool = true:
	set(v):
		weapon_glow_when_full = v
		_sync_shaders()
		_sync_particles()
@export_range(0, 3) var weapon_full_effect: int = 1:
	set(v):
		weapon_full_effect = v
		_sync_shaders()
		_sync_particles()
@export var weapon_crystal_color: Color = Color(0.22, 0.72, 1.0, 1.0):
	set(v):
		weapon_crystal_color = v
		_sync_shaders()
		_tint_crystal_particles()
@export var weapon_crystal_empty_color: Color = Color(0.13, 0.18, 0.24, 0.88):
	set(v):
		weapon_crystal_empty_color = v
		_sync_shaders()
@export_group("")

## Dữ liệu runtime hiện hành (tách riêng khỏi export xem trước để không bị ghi đè).
var hp_current: float = 100.0
var hp_max: float = 100.0
var ultimate_current: float = 0.0
var ultimate_max: float = 100.0
var weapon_current: float = 20.0
var weapon_max: float = 20.0

var _viewport_height := 0.0
var _hp_damage_value := 100.0
var _hp_damage_alpha := 1.0
var _hp_heal_flash := 0.0
var _weapon_display_crystals := 8.0
var _blink_tween: Tween
var _phase_tween: Tween
var _drain_tween: Tween
var _heal_tween: Tween
var _weapon_tween: Tween
var _crystal_fires: Array[CPUParticles2D] = []

@onready var _aura_rect: ColorRect = %BehindReadyAura
@onready var _crystal_fire_root: Control = %CrystalFire
@onready var _avatar: CircularFrameWidget = %Avatar
@onready var _gauge_fills: ColorRect = %GaugeFills
@onready var _frame_rect: TextureRect = %Frame
@onready var _hp_readout: Label = %HpReadout
@onready var _ult_key_label: Label = %UltKeyLabel
@onready var _ult_sparks: CPUParticles2D = %UltReadySparks


func _ready() -> void:
	_collect_crystal_fires()
	_ensure_unique_materials()
	hp_max = health_max_value
	hp_current = clampf(health_value, 0.0, hp_max) if hp_max > 0.0 else 0.0
	_hp_damage_value = hp_current
	ultimate_max = ultimate_max_value
	ultimate_current = clampf(ultimate_value, 0.0, ultimate_max) if ultimate_max > 0.0 else 0.0
	weapon_max = maxf(0.0, weapon_max_value)
	weapon_current = clampf(weapon_value, 0.0, weapon_max) if weapon_max > 0.0 else 0.0
	_kill_weapon_tween()
	_weapon_display_crystals = _weapon_target_crystals()
	_apply_frame_textures()
	_apply_avatar()
	_apply_ult_key_label()
	_apply_hp_readout()
	_tint_crystal_particles()
	_sync_shaders()
	_sync_particles()
	if Engine.is_editor_hint():
		apply_viewport_height(float(ProjectSettings.get_setting(VIEWPORT_HEIGHT_SETTING)))


func _collect_crystal_fires() -> void:
	_crystal_fires.clear()
	if _crystal_fire_root == null:
		return
	for i in CRYSTAL_COUNT:
		var p := _crystal_fire_root.get_node_or_null("CrystalFire_%d" % i) as CPUParticles2D
		if p != null:
			_crystal_fires.append(p)


func _ensure_unique_materials() -> void:
	if _gauge_fills != null and _gauge_fills.material is ShaderMaterial:
		_gauge_fills.material = (_gauge_fills.material as ShaderMaterial).duplicate()
	if _aura_rect != null and _aura_rect.material is ShaderMaterial:
		_aura_rect.material = (_aura_rect.material as ShaderMaterial).duplicate()


## Giải tỷ lệ chiều cao cụm và đặt lại toàn bộ lớp theo tỷ lệ khung 957x403.
func apply_viewport_height(h: float) -> void:
	_viewport_height = h
	var cluster_h := roundf(cluster_height_ratio * h)
	var cluster_w := roundf(cluster_h * FRAME_ASPECT)
	var scale_k := cluster_h / REF_CLUSTER_H
	size = Vector2(cluster_w, cluster_h)

	if _aura_rect != null:
		_aura_rect.position = Vector2(-0.15 * cluster_w, -0.15 * cluster_h)
		_aura_rect.size = Vector2(1.30 * cluster_w, 1.30 * cluster_h)

	if _gauge_fills != null:
		_gauge_fills.position = Vector2.ZERO
		_gauge_fills.size = Vector2(cluster_w, cluster_h)

	if _frame_rect != null:
		_frame_rect.position = Vector2.ZERO
		_frame_rect.size = Vector2(cluster_w, cluster_h)

	if _avatar != null:
		var av_r := (AVATAR_RADIUS_H_UV * cluster_h) * AVATAR_OVERBLEED
		_avatar.diameter = av_r * 2.0
		_avatar.position = Vector2(
			AVATAR_CENTER_UV.x * cluster_w - av_r,
			AVATAR_CENTER_UV.y * cluster_h - av_r,
		)
		_avatar.size = Vector2(av_r * 2.0, av_r * 2.0)
		_apply_avatar()

	if _hp_readout != null:
		_hp_readout.position = Vector2(HP_RECT_UV.position.x * cluster_w, HP_RECT_UV.position.y * cluster_h)
		_hp_readout.size = Vector2(HP_RECT_UV.size.x * cluster_w, HP_RECT_UV.size.y * cluster_h)
		_hp_readout.add_theme_font_size_override("font_size", maxi(8, roundi(cluster_h * 0.088)))
		_hp_readout.add_theme_constant_override("outline_size", maxi(1, roundi(cluster_h * 0.018)))

	if _ult_key_label != null:
		var kw := PAW_KEYCAP_SIZE_UV.x * cluster_w
		var kh := PAW_KEYCAP_SIZE_UV.y * cluster_h
		_ult_key_label.position = Vector2(
			PAW_KEYCAP_CENTER_UV.x * cluster_w - kw * 0.5,
			PAW_KEYCAP_CENTER_UV.y * cluster_h - kh * 0.52,
		)
		_ult_key_label.size = Vector2(kw, kh)
		_ult_key_label.add_theme_font_size_override("font_size", maxi(8, roundi(cluster_h * 0.088)))
		_ult_key_label.add_theme_constant_override("outline_size", maxi(1, roundi(cluster_h * 0.015)))

	if _ult_sparks != null:
		_ult_sparks.position = Vector2(PAW_CENTER_UV.x * cluster_w, PAW_CENTER_UV.y * cluster_h)
		_ult_sparks.emission_ring_radius = 0.195 * cluster_h
		_ult_sparks.emission_ring_inner_radius = 0.115 * cluster_h
		_ult_sparks.gravity = Vector2(0.0, -8.0 * scale_k)
		_ult_sparks.initial_velocity_min = 10.0 * scale_k
		_ult_sparks.initial_velocity_max = 26.0 * scale_k
		_ult_sparks.scale_amount_min = 0.18 * scale_k
		_ult_sparks.scale_amount_max = 0.38 * scale_k

	for i in mini(_crystal_fires.size(), CRYSTAL_CENTERS_UV.size()):
		var p := _crystal_fires[i]
		p.position = Vector2(
			CRYSTAL_CENTERS_UV[i].x * cluster_w,
			(CRYSTAL_CENTERS_UV[i].y - 0.024) * cluster_h,
		)
		p.emission_rect_extents = Vector2(4.6 * scale_k, 5.8 * scale_k)
		p.gravity = Vector2(0.0, -24.0 * scale_k)
		p.initial_velocity_min = 14.0 * scale_k
		p.initial_velocity_max = 28.0 * scale_k
		p.damping_min = 5.0 * scale_k
		p.damping_max = 10.0 * scale_k
		p.scale_amount_min = 0.16 * scale_k
		p.scale_amount_max = 0.34 * scale_k


## Luôn cắt tròn avatar bằng shader mask vì khung đồng vẽ phía trên che mép ngoài.
func set_touch_layout(_on: bool) -> void:
	if _avatar != null:
		_avatar.shader_mask = true


## Cập nhật máu hiện tại / tối đa, kích hoạt vệt mất máu trễ hoặc hủy ngay khi hồi máu.
func set_hp(current: float, max_val: float) -> void:
	var new_current := clampf(current, 0.0, max_val) if max_val > 0.0 else 0.0
	var previous := hp_current
	if new_current == hp_current and max_val == hp_max:
		return
	hp_current = new_current
	hp_max = max_val
	if new_current > previous:
		_cut_hp_indicator()
	elif new_current < previous:
		if not enable_damage_animation:
			_cut_hp_indicator()
		else:
			_hp_damage_value = maxf(_hp_damage_value, previous)
			_restart_hp_grace()
	_apply_hp_readout()
	_sync_shaders()


## Cập nhật mức nộ chân cáo; đủ 100% thì bật hào quang mặt trời và tia sáng vàng.
func set_ultimate(current: float, max_val: float) -> void:
	ultimate_max = max_val
	ultimate_current = clampf(current, 0.0, max_val) if max_val > 0.0 else 0.0
	_sync_shaders()
	_sync_particles()


## Cập nhật năng lượng 8 tinh thể vũ khí (tỷ lệ theo max_val; trượt mượt và chỉ phát sáng khi tinh thể đầy 1.0).
func set_weapon_resource(current: float, max_val: float) -> void:
	weapon_max = maxf(0.0, max_val)
	weapon_current = clampf(current, 0.0, weapon_max) if weapon_max > 0.0 else 0.0
	var target := _weapon_target_crystals()
	if Engine.is_editor_hint() or not is_inside_tree() or weapon_smooth_duration <= 0.0 \
			or is_equal_approx(_weapon_display_crystals, target):
		_kill_weapon_tween()
		_weapon_display_crystals = target
		_sync_shaders()
		_sync_particles()
		return
	_kill_weapon_tween()
	_weapon_tween = create_tween()
	_weapon_tween.tween_method(_set_weapon_display_crystals, _weapon_display_crystals, target, weapon_smooth_duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Đổi tông màu tinh thể năng lượng theo vũ khí đang cầm.
func set_weapon_color(base_color: Color, _full_color: Color = Color.WHITE) -> void:
	weapon_crystal_color = base_color


## Nháy xanh ngắn trên thanh HP khi nhận hồi máu.
func flash_heal() -> void:
	if not is_inside_tree():
		return
	if _heal_tween != null and _heal_tween.is_valid():
		_heal_tween.kill()
	_hp_heal_flash = 1.0
	_sync_shaders()
	_heal_tween = create_tween()
	_heal_tween.tween_method(_set_heal_flash, 1.0, 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Vùng chữ nhật toàn cục của rãnh HP (dùng đặt số hồi máu và đồng bộ HUD Vô Tận).
func get_hp_trough_global_rect() -> Rect2:
	var gpos := global_position
	return Rect2(
		gpos + Vector2(HP_RECT_UV.position.x * size.x, HP_RECT_UV.position.y * size.y),
		Vector2(HP_RECT_UV.size.x * size.x, HP_RECT_UV.size.y * size.y),
	)


func _set_heal_flash(v: float) -> void:
	_hp_heal_flash = v
	_sync_shaders()


func _sync_hp_preview() -> void:
	if not Engine.is_editor_hint():
		return
	_kill_hp_tweens()
	hp_max = health_max_value
	hp_current = clampf(health_value, 0.0, hp_max) if hp_max > 0.0 else 0.0
	_hp_damage_value = hp_current
	_apply_hp_readout()
	_sync_shaders()


func _sync_ult_preview() -> void:
	if not Engine.is_editor_hint():
		return
	ultimate_max = ultimate_max_value
	ultimate_current = clampf(ultimate_value, 0.0, ultimate_max) if ultimate_max > 0.0 else 0.0
	_sync_shaders()
	_sync_particles()


func _sync_weapon_preview() -> void:
	if not Engine.is_editor_hint():
		return
	_kill_weapon_tween()
	weapon_max = maxf(0.0, weapon_max_value)
	weapon_current = clampf(weapon_value, 0.0, weapon_max) if weapon_max > 0.0 else 0.0
	_weapon_display_crystals = _weapon_target_crystals()
	_sync_shaders()
	_sync_particles()


func _is_weapon_full() -> bool:
	return weapon_max > 0.0 and weapon_current >= weapon_max


func _weapon_display_upper_bound() -> float:
	return float(CRYSTAL_COUNT) if _is_weapon_full() else (float(CRYSTAL_COUNT) - CRYSTAL_SUBFULL_CAP)


func _weapon_target_crystals() -> float:
	if weapon_max <= 0.0:
		return 0.0
	if weapon_current >= weapon_max:
		return float(CRYSTAL_COUNT)
	# Nhân trước khi chia để các mốc chẵn (1/8..7/8) chính xác và chặn dưới 8.0 khi chưa đủ weapon_max
	return clampf((weapon_current * float(CRYSTAL_COUNT)) / weapon_max, 0.0, float(CRYSTAL_COUNT) - CRYSTAL_SUBFULL_CAP)


func _set_weapon_display_crystals(v: float) -> void:
	_weapon_display_crystals = clampf(v, 0.0, _weapon_display_upper_bound())
	_sync_shaders()
	_sync_particles()


func _kill_weapon_tween() -> void:
	if _weapon_tween != null:
		_weapon_tween.kill()
		_weapon_tween = null


func _reapply_layout() -> void:
	if not is_node_ready() or _viewport_height <= 0.0:
		return
	apply_viewport_height(_viewport_height)


func _apply_frame_textures() -> void:
	if not is_node_ready():
		return
	if _frame_rect != null:
		_frame_rect.texture = frame_texture
		_frame_rect.visible = frame_texture != null
	if _gauge_fills != null and _gauge_fills.material is ShaderMaterial:
		var gm := _gauge_fills.material as ShaderMaterial
		gm.set_shader_parameter("mask_tex", mask_texture)
		gm.set_shader_parameter("ult_potion_tex", ult_potion_texture)


func _apply_avatar() -> void:
	if not is_node_ready() or _avatar == null:
		return
	_avatar.shader_mask = true
	_avatar.texture = avatar_texture
	_avatar.fallback_color = avatar_color
	_avatar.caption = avatar_caption


func _apply_ult_key_label() -> void:
	if not is_node_ready() or _ult_key_label == null:
		return
	_ult_key_label.text = ultimate_key_label
	_ult_key_label.visible = ultimate_key_label != ""


func _apply_hp_readout() -> void:
	if not is_node_ready() or _hp_readout == null:
		return
	_hp_readout.text = "%d / %d" % [maxi(0, roundi(hp_current)), maxi(0, roundi(hp_max))]
	_hp_readout.visible = health_show_value


func _hp_ratio() -> float:
	return clampf(hp_current / hp_max, 0.0, 1.0) if hp_max > 0.0 else 0.0


func _hp_damage_ratio() -> float:
	return clampf(_hp_damage_value / hp_max, 0.0, 1.0) if hp_max > 0.0 else 0.0


func _ult_ratio() -> float:
	return clampf(ultimate_current / ultimate_max, 0.0, 1.0) if ultimate_max > 0.0 else 0.0


func _sync_shaders() -> void:
	if not is_node_ready():
		return
	var hp_r := _hp_ratio()
	var dmg_r := maxf(hp_r, _hp_damage_ratio())
	var ult_r := _ult_ratio()
	var crystals := clampf(_weapon_display_crystals, 0.0, _weapon_display_upper_bound())
	var ult_glow := 1.0 if (ultimate_glow_when_full and ultimate_full_effect > 0) else 0.0
	var cryst_glow := 1.0 if (weapon_glow_when_full and weapon_full_effect > 0) else 0.0

	if _gauge_fills != null and _gauge_fills.material is ShaderMaterial:
		var gm := _gauge_fills.material as ShaderMaterial
		gm.set_shader_parameter("hp_ratio", hp_r)
		gm.set_shader_parameter("hp_damage_ratio", dmg_r)
		gm.set_shader_parameter("hp_damage_alpha", _hp_damage_alpha)
		gm.set_shader_parameter("hp_heal_flash", _hp_heal_flash)
		gm.set_shader_parameter("hp_fill_color", health_fill_color)
		gm.set_shader_parameter("hp_damage_color", health_damage_color)
		gm.set_shader_parameter("hp_bg_color", health_bg_color)
		gm.set_shader_parameter("ult_ratio", ult_r)
		gm.set_shader_parameter("ult_glow_enabled", ult_glow)
		gm.set_shader_parameter("weapon_crystals", crystals)
		gm.set_shader_parameter("crystal_glow_enabled", cryst_glow)
		gm.set_shader_parameter("crystal_color", weapon_crystal_color)
		gm.set_shader_parameter("crystal_empty_color", weapon_crystal_empty_color)

	if _aura_rect != null and _aura_rect.material is ShaderMaterial:
		var am := _aura_rect.material as ShaderMaterial
		am.set_shader_parameter("ult_ratio", ult_r)
		am.set_shader_parameter("ult_glow_enabled", ult_glow)
		am.set_shader_parameter("ult_glow_color", ultimate_glow_color)
		am.set_shader_parameter("weapon_crystals", crystals)
		am.set_shader_parameter("crystal_glow_enabled", cryst_glow)
		am.set_shader_parameter("crystal_color", weapon_crystal_color)


func _sync_particles() -> void:
	if not is_node_ready():
		return
	var ult_full := _ult_ratio() >= 0.999 and ultimate_glow_when_full and ultimate_full_effect > 0
	if _ult_sparks != null:
		_ult_sparks.emitting = ult_full
	var crystals := clampf(_weapon_display_crystals, 0.0, _weapon_display_upper_bound())
	var glow_on := weapon_glow_when_full and weapon_full_effect > 0
	var is_full := _is_weapon_full()
	for i in _crystal_fires.size():
		var fill_i := clampf(crystals - float(i), 0.0, 1.0)
		var allow_full := i < CRYSTAL_COUNT - 1 or is_full
		_crystal_fires[i].emitting = glow_on and allow_full and fill_i >= 1.0


func _tint_crystal_particles() -> void:
	if not is_node_ready():
		return
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.70, 1.0])
	grad.colors = PackedColorArray([
		Color(0.90, 0.98, 1.0, 0.0),
		weapon_crystal_color.lerp(Color.WHITE, 0.55) * Color(1.0, 1.0, 1.0, 0.62),
		Color(weapon_crystal_color.r, weapon_crystal_color.g, weapon_crystal_color.b, 0.36),
		Color(weapon_crystal_color.r * 0.5, weapon_crystal_color.g * 0.7, weapon_crystal_color.b, 0.0),
	])
	for p in _crystal_fires:
		p.color_ramp = grad


func _cut_hp_indicator() -> void:
	_kill_hp_tweens()
	_hp_damage_value = hp_current
	_hp_damage_alpha = 1.0
	_sync_shaders()


func _restart_hp_grace() -> void:
	_kill_hp_tweens()
	_hp_damage_alpha = 1.0
	_blink_tween = create_tween().set_loops()
	_blink_tween.tween_method(_set_damage_alpha, 1.0, BLINK_ALPHA_LOW, BLINK_HALF_PERIOD)
	_blink_tween.tween_method(_set_damage_alpha, BLINK_ALPHA_LOW, 1.0, BLINK_HALF_PERIOD)
	if damage_animation_delay_ms > 0:
		_phase_tween = create_tween()
		_phase_tween.tween_interval(float(damage_animation_delay_ms) / 1000.0)
		_phase_tween.tween_callback(_start_hp_drain)
	else:
		_start_hp_drain()


func _set_damage_alpha(v: float) -> void:
	_hp_damage_alpha = v
	_sync_shaders()


func _start_hp_drain() -> void:
	if _blink_tween != null:
		_blink_tween.kill()
		_blink_tween = null
	_phase_tween = null
	_hp_damage_alpha = 1.0
	_drain_tween = create_tween()
	_drain_tween.tween_method(_set_hp_damage_value, _hp_damage_value, hp_current, damage_drain_duration)
	_drain_tween.tween_callback(_finish_hp_drain)


func _set_hp_damage_value(v: float) -> void:
	_hp_damage_value = v
	_sync_shaders()


func _finish_hp_drain() -> void:
	_drain_tween = null
	_hp_damage_value = hp_current
	_sync_shaders()


func _kill_hp_tweens() -> void:
	for tw: Tween in [_blink_tween, _phase_tween, _drain_tween]:
		if tw != null:
			tw.kill()
	_blink_tween = null
	_phase_tween = null
	_drain_tween = null
	_hp_damage_alpha = 1.0
