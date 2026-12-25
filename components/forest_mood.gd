class_name ForestMood
extends Node

## Tông màu chung cho cả map rừng, đổi theo ngày – đêm (không đổi theo khu):
##   - Ngày: âm u, mát (xanh lam lục) – đúng giá trị Environment đặt sẵn trong ForestV2Builder._build_environment.
##   - Đêm: tím xanh, sương thấp sát mặt đất.
## Chuyển dần cùng lúc mặt trời / mặt trăng đổi (theo `current_time` của day_night_cylce trên đèn Sun).
## Sương thấp bám độ cao MẶT ĐẤT dưới Foxy (sương theo độ cao của Godot tính theo y thế giới – dời mức sương theo
## địa hình thì ở thung lũng hay cao nguyên đều mờ như nhau; dò địa hình chứ không lấy y của Foxy để khi Foxy nhảy /
## đứng trên cành, cầu thì sương không phủ dày cả vùng bên dưới).
## Tia nắng xiên (LightShafts) chỉ hiện ban ngày.

@export var environment: WorldEnvironment
@export var sun: DirectionalLight3D
@export var terrain: ForestTerrain
## Mức sương thấp ban đêm so với mặt đất (m)
@export var haze_offset := 0.6
@export var shaft_color := Color(1.0, 0.93, 0.75)
@export var shaft_strength := 1.0
## Ghi đè tông đêm cho map này (khóa giống NIGHT; để trống = dùng NIGHT) – map Rừng đêm tối và xanh lam hơn
@export var night_tone: Dictionary = {}

## Kéo tối cả rừng (1 = bình thường, 0 = đen): trận Bướm đêm hạ dần theo số đèn bị dập. Nhân vào ánh trăng + sáng môi trường,
## KHÔNG đụng tới đèn lồng / quầng sáng / đom đóm nên chỗ có đèn càng nổi. Ai đổi thì phải trả về 1.
var dim := 1.0
var _last_dim := 1.0
var _sun_base := -1.0

const NIGHT := {
	"fog": Color(0.42, 0.36, 0.62), "fog_density": 0.75, "fog_end": 68.0, "height_density": 0.4,
	"ambient": Color(0.5, 0.44, 0.7), "ambient_energy": 0.72, "saturation": 0.9, "contrast": 1.12,
}

var _day := {}
var _player: Node3D
## Giá trị đã áp lần trước – không đặt lại Environment / vật liệu khi không đổi (mỗi lần gán là một lệnh gửi
## RenderingServer; trước 12/2026 gán ~10 thuộc tính mỗi khung dù ban ngày chẳng đổi gì)
var _last_day := -1.0
var _last_fog_y := INF


func _ready() -> void:
	if environment and environment.environment:
		var env := environment.environment
		_day = {
			"fog": env.fog_light_color, "fog_density": env.fog_density, "fog_end": env.fog_depth_end,
			"height_density": 0.0, "ambient": env.ambient_light_color, "ambient_energy": env.ambient_light_energy,
			"saturation": env.adjustment_saturation, "contrast": env.adjustment_contrast,
		}


func _process(_delta: float) -> void:
	var day := 1.0
	if sun and sun.get("current_time") != null:
		var t: float = sun.get("current_time")
		day = smoothstep(0.22, 0.32, t) * (1.0 - smoothstep(0.68, 0.78, t))
	var n := 1.0 - day
	if absf(dim - _last_dim) > 0.004 or (dim == 1.0 and _last_dim != 1.0):
		if _sun_base < 0.0 and sun:
			_sun_base = sun.light_energy
		_last_dim = dim
		_last_day = -1.0   # áp lại tông bên dưới
		if sun:
			sun.light_energy = _sun_base * dim
		if dim == 1.0:
			_sun_base = -1.0
	if absf(day - _last_day) > 0.0005:
		_last_day = day
		LightShafts.set_mood(shaft_color, shaft_strength * day)
		if not _day.is_empty():
			_apply_tone(n)
		_push_tree_light()
	if _day.is_empty():
		return
	var env := environment.environment
	if n > 0.0:
		if _player == null or not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player:
			var p := _player.global_position
			var fog_y := (terrain.height_at(p.x, p.z) if terrain else p.y) + haze_offset
			if absf(fog_y - _last_fog_y) > 0.02:
				_last_fog_y = fog_y
				env.fog_height = fog_y


func _apply_tone(n: float) -> void:
	var env := environment.environment
	var nt := ForestMood.NIGHT.merged(night_tone, true)
	env.fog_light_color = (_day["fog"] as Color).lerp(nt["fog"], n)
	env.fog_density = lerpf(_day["fog_density"], nt["fog_density"], n)
	env.fog_depth_end = lerpf(_day["fog_end"], nt["fog_end"], n)
	env.fog_height_density = lerpf(_day["height_density"], nt["height_density"], n)
	env.ambient_light_color = (_day["ambient"] as Color).lerp(nt["ambient"], n)
	env.ambient_light_energy = lerpf(_day["ambient_energy"], nt["ambient_energy"], n) * dim
	env.adjustment_saturation = lerpf(_day["saturation"], nt["saturation"], n)
	env.adjustment_contrast = lerpf(_day["contrast"], nt["contrast"], n)


## Tán lá bản điện thoại (tree_mobile.gdshader) không nhận đèn của renderer – đẩy nắng + sáng môi trường hiện tại vào
func _push_tree_light() -> void:
	if sun == null:
		return
	var col := sun.light_color * (sun.light_energy if sun.visible else 0.0)
	var amb := Color.BLACK
	if environment and environment.environment:
		var env := environment.environment
		amb = env.ambient_light_color * env.ambient_light_energy
	ForestTree.update_mobile_light(sun.global_transform.basis.z, col, amb)
