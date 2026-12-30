@tool
class_name MountainCrystalGolem
extends DesertSandstoneGolem

## Golem pha lê (map Núi, 12/2026 – chưa có trong GDD) – Lớn · HỘ VỆ. Kế thừa Golem sa thạch (giáp mài mòn chia ô trên
## thanh máu, Búa mài ×3, đấm đất tạo sóng – ở đây là VÒNG GAI PHA LÊ).
## - GIÁP PHẢN XẠ: còn giáp thì đạn Súng KHÔNG gây sát thương mà dội ngược thành mảnh tinh thể bắn về Foxy (chữ
##   "PHẢN XẠ!"; mảnh này Quạt phản lại được). Trúng ĐIỂM YẾU sau lưng thì vẫn ăn ×2.
## - Hết giáp: ĐỔ QUỴ `collapse_time` s (nhận ×1,5 – Kiếm ×2), đứng dậy đánh nhanh hơn (báo đòn ×`enraged_windup`).

@export var collapse_time := 3.0
@export var enraged_windup := 0.7
@export var reflect_damage := 6

const CRYSTAL := Color(0.55, 0.85, 1.0)

var _reflect_cd := 0.0
var _broken := false


func _init() -> void:
	super()
	display_name = "Golem pha lê"
	model_path = "res://assets/models/enemies/mountain/crystal_golem/crystal_golem.glb"
	model_scale = 1.1
	max_hp = 340.0
	damage = 20
	armor_max = 90.0
	wave_radius = 4.8
	weak_point_radius = 0.5
	weak_point_offset = Vector3(0.0, 1.5, -0.8)
	boulder_throw = false
	weak_point_color = CRYSTAL


func _build_fx() -> void:
	super()
	_wave_mat.albedo_color = Color(CRYSTAL.r, CRYSTAL.g, CRYSTAL.b, 0.9)


func _physics_process(delta: float) -> void:
	_reflect_cd = maxf(_reflect_cd - delta, 0.0)
	super(delta)


func take_hit(amount: float, hit_dir: Vector3) -> void:
	if state == State.DEAD or not active:
		return
	if armor > 0.0 and _hit_weapon() == &"Gun" and not _weak_point_struck():
		_reflect_shard(hit_dir)
		return
	super(amount, hit_dir)


func slam_pitch() -> float:
	return 1.15

func slam_db() -> float:
	return -1.0


func _reflect_shard(hit_dir: Vector3) -> void:
	flash(CRYSTAL, 0.08)
	if _reflect_cd > 0.0:
		return
	_reflect_cd = 0.35
	ENEMY_SFX.act(self, ENEMY_SFX.CRYSTAL, 1.35, -4.0)
	float_text("PHẢN XẠ!", CRYSTAL, global_position + Vector3.UP * 2.4)
	var p := _player if _player else _find_player()
	if p == null:
		return
	var from := global_position + Vector3.UP * 1.3 - hit_dir.normalized() * scaled_radius()
	var to := p.global_position + Vector3.UP * 0.6
	var s := MountainCrystalBeast.CrystalShard.new()
	s.name = "CrystalShard"
	s.owner_enemy = self
	s.damage = reflect_damage
	s.velocity = (to - from).normalized() * 15.0
	s.max_dist = 16.0
	var parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
	parent.add_child(s)
	s.global_position = from


## Hết giáp → đổ quỵ rồi đứng dậy hung hơn
func _break_armor() -> void:
	super()
	if _broken:
		return
	_broken = true
	windup_time *= enraged_windup
	float_text("ĐỔ QUỴ!", CRYSTAL, global_position + Vector3.UP * 2.4)
	_release_token()
	reveal_stun(collapse_time)


func _windup_update(delta: float) -> void:
	super(delta)
	set_tint(CRYSTAL, 0.25 + 0.25 * sin(_state_time * 20.0))
