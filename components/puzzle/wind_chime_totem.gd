class_name WindChimeTotem
extends StaticBody3D

## Trụ Phong Linh Cổ Đại (`WindChimeTotem`):
## Kích hoạt bằng đòn quất đuôi (J - group "tail_hittable") hoặc đạn bắn (K).
## Khi kích hoạt, `is_on = true` trong `active_duration` giây (hoặc vĩnh viễn nếu `stay_on = true`).

signal rung(totem: WindChimeTotem)

@export var chime_id: int = 1
@export var active_duration: float = 10.0
@export var stay_on: bool = false

var is_on: bool = false
var _timer: float = 0.0
var _chimes: Node3D
var _glow: MeshInstance3D
var _mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("tail_hittable")
	add_to_group("wind_chime_totem")
	_chimes = get_node_or_null("Visual/ChimeTubes") as Node3D
	_glow = get_node_or_null("Visual/AuraOrb") as MeshInstance3D
	if _glow != null:
		_mat = StandardMaterial3D.new()
		_glow.material_override = _mat
	var hit_area := get_node_or_null("BulletCatchArea") as Area3D
	if hit_area != null:
		hit_area.area_entered.connect(_on_bullet_entered)
		hit_area.body_entered.connect(_on_bullet_entered)
	if stay_on and SaveManager.is_cleared(self):
		is_on = true
	_update_visual()


func on_tail_hit(_attacker_pos: Vector3, _from_echo: bool) -> void:
	trigger()


func _on_bullet_entered(n: Node) -> void:
	if n == null:
		return
	if "Bullet" in n.name or n.is_in_group("player_bullet"):
		trigger()


func trigger() -> void:
	_timer = active_duration
	var changed := not is_on
	is_on = true
	if stay_on:
		SaveManager.mark_cleared(self)
	_update_visual()
	Sfx.play_3d(&"pickup_material", global_position, 0.0, 0.05, 1.15)
	rung.emit(self)
	if changed and _chimes != null:
		var tw := create_tween().set_trans(Tween.TRANS_SINE)
		tw.tween_property(_chimes, "rotation:z", 0.28, 0.12)
		tw.tween_property(_chimes, "rotation:z", -0.22, 0.15)
		tw.tween_property(_chimes, "rotation:z", 0.0, 0.18)


func _physics_process(delta: float) -> void:
	if is_on and not stay_on:
		_timer = maxf(_timer - delta, 0.0)
		if _timer <= 0.0:
			is_on = false
			_update_visual()
	if is_on and _chimes != null:
		_chimes.rotation.y += delta * 2.2


func _update_visual() -> void:
	if _mat != null:
		var col := Color(0.35, 0.95, 0.82) if is_on else Color(0.48, 0.42, 0.32)
		_mat.albedo_color = col
		_mat.emission_enabled = is_on
		_mat.emission = col
		_mat.emission_energy_multiplier = 1.9 if is_on else 0.0
