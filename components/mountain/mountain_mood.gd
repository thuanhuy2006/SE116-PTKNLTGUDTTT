@tool
class_name MountainMood
extends Node

## Tông ánh sáng của map Núi: ban ngày / ban đêm. Đổi `time_of_day` trong Inspector là cả map đổi ngay (thấy trong editor).
## Chỉ đổi hình ảnh (đèn Sun, bầu trời, sáng môi trường, sương, glow) – KHÔNG đụng DayNight nên quái, nhạc giữ nguyên;
## HUD đọc `is_night()` qua group "fixed_time" để vẽ đúng mặt trời / mặt trăng.
## Hướng đèn giữ như ban ngày: lưới đổ bóng TerrainShadow và phần núi đã cắt bỏ tính theo hướng đó.

enum TimeOfDay { DAY, NIGHT }

const MOODS := {
	TimeOfDay.DAY: {
		"sun_color": Color(1.0, 0.96, 0.88), "sun_energy": 1.15, "shadow_opacity": 1.0,
		"sky_top": Color(0.26, 0.54, 0.86), "sky_horizon": Color(0.74, 0.86, 0.96),
		"ground_horizon": Color(0.56, 0.64, 0.56), "ground_bottom": Color(0.28, 0.34, 0.28),
		"ambient_color": Color(0.0, 0.0, 0.0), "sky_contribution": 0.60, "ambient_energy": 0.88,
		"exposure": 1.02, "glow_threshold": 1.05, "glow_intensity": 0.50,
		"fog_color": Color(0.72, 0.82, 0.92), "fog_density": 0.0005,
		"contrast": 1.0, "saturation": 1.0, "mist_tint": Color.WHITE,
	},
	TimeOfDay.NIGHT: {
		"sun_color": Color(0.74, 0.82, 1.0), "sun_energy": 0.42, "shadow_opacity": 0.85,
		"sky_top": Color(0.03, 0.05, 0.13), "sky_horizon": Color(0.14, 0.18, 0.34),
		"ground_horizon": Color(0.10, 0.12, 0.22), "ground_bottom": Color(0.04, 0.05, 0.10),
		"ambient_color": Color(0.50, 0.54, 0.72), "sky_contribution": 0.0, "ambient_energy": 0.42,
		"exposure": 1.05, "glow_threshold": 0.95, "glow_intensity": 0.75,
		"fog_color": Color(0.12, 0.16, 0.32), "fog_density": 0.0022,
		"contrast": 1.04, "saturation": 0.82, "mist_tint": Color(0.30, 0.36, 0.54),
	},
}

@export_enum("Ban ngày", "Ban đêm") var time_of_day: int = TimeOfDay.DAY:
	set(v):
		time_of_day = v
		apply()
@export var sun_path := NodePath("../Sun")
@export var environment_path := NodePath("../WorldEnvironment")


func _enter_tree() -> void:
	add_to_group(&"fixed_time")


func _ready() -> void:
	apply()


func is_night() -> bool:
	return time_of_day == TimeOfDay.NIGHT


## Biển sương trong hố không nhận ánh sáng → nhân màu này cho khỏi trắng toát giữa đêm.
func mist_tint() -> Color:
	return MOODS[time_of_day]["mist_tint"]


func apply() -> void:
	if not is_inside_tree():
		return
	apply_to(get_node_or_null(sun_path) as DirectionalLight3D, get_node_or_null(environment_path) as WorldEnvironment, time_of_day)
	get_tree().call_group(&"gorge_mist", &"set_tint", mist_tint())


static func apply_to(sun: DirectionalLight3D, we: WorldEnvironment, time: int) -> void:
	var m: Dictionary = MOODS[time]
	if sun != null:
		sun.light_color = m["sun_color"]
		sun.light_energy = m["sun_energy"]
		sun.shadow_opacity = m["shadow_opacity"]
	if we == null or we.environment == null:
		return
	var env := we.environment
	var sky := env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
	if sky != null:
		sky.sky_top_color = m["sky_top"]
		sky.sky_horizon_color = m["sky_horizon"]
		sky.ground_horizon_color = m["ground_horizon"]
		sky.ground_bottom_color = m["ground_bottom"]
	env.ambient_light_color = m["ambient_color"]
	env.ambient_light_sky_contribution = m["sky_contribution"]
	env.ambient_light_energy = m["ambient_energy"]
	env.tonemap_exposure = m["exposure"]
	env.glow_hdr_threshold = m["glow_threshold"]
	env.glow_intensity = m["glow_intensity"]
	env.fog_light_color = m["fog_color"]
	env.fog_density = m["fog_density"]
	env.adjustment_enabled = m["contrast"] != 1.0 or m["saturation"] != 1.0
	env.adjustment_contrast = m["contrast"]
	env.adjustment_saturation = m["saturation"]
