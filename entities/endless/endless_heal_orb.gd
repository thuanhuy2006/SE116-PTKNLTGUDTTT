extends Node3D

## Cục Hồi Máu cuối trận của Chế độ Vô Tận (TICKET-03).
## Rơi ở giữa sân khi dọn sạch quái: Foxy chạm vào → hồi `heal_ratio` Max HP (30% trận thường, 50% sau Boss);
## sau `auto_attract_delay` (1,5 s) tự bay về Foxy. Lõi Sinh Lực Dồi Dào: hồi gấp đôi và +5 Max HP vĩnh viễn
## mỗi lần nhặt (người tạo đặt `heal_ratio` / `max_hp_bonus`). Nhặt xong phát `collected` rồi tự hủy.

signal collected(orb: Node3D, healed: int)

@export var heal_ratio: float = 0.30
## Max HP cộng vĩnh viễn vào run khi nhặt (Sinh Lực Dồi Dào: 5).
@export var max_hp_bonus: int = 0
@export var auto_attract_delay: float = 1.5
@export var pickup_radius: float = 1.2
@export var attract_speed: float = 14.0

var is_collected: bool = false
var healed_amount: int = 0
var _t: float = 0.0
var _visual: Node3D


func _ready() -> void:
	_build_visual()


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	var core := MeshInstance3D.new()
	core.name = "Core"
	var sphere := SphereMesh.new()
	sphere.radius = 0.35
	sphere.height = 0.7
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 1.0, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(0.35, 1.0, 0.45)
	mat.emission_energy_multiplier = 2.2
	sphere.material = mat
	core.mesh = sphere
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(core)
	var light := OmniLight3D.new()
	light.name = "Glow"
	light.light_color = Color(0.45, 1.0, 0.55)
	light.light_energy = 1.4
	light.omni_range = 3.5
	_visual.add_child(light)
	_visual.position.y = 0.7


func _physics_process(delta: float) -> void:
	if is_collected:
		return
	_t += delta
	if _visual != null:
		_visual.position.y = 0.7 + sin(_t * 3.0) * 0.12
		_visual.rotation.y += delta * 1.5
	var player := _player()
	if player == null:
		return
	var target := player.global_position + Vector3.UP * 0.6
	if _t >= auto_attract_delay:
		var to := target - global_position
		var step := attract_speed * delta * (1.0 + (_t - auto_attract_delay) * 2.0)
		global_position = global_position + to.normalized() * minf(step, to.length()) if to.length() > 0.001 else target
	var flat := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z)
	if flat.length() <= pickup_radius:
		collect(player)


## Nhặt: hồi máu, cộng Max HP vĩnh viễn (nếu có), phát `collected`, tự hủy.
func collect(player: Node) -> void:
	if is_collected:
		return
	is_collected = true
	var health = player.get("health_node") if player != null else null
	var erm := _erm()
	if max_hp_bonus > 0 and erm != null and bool(erm.get("is_active")):
		erm.call("add_stat_bonus", "max_hp", max_hp_bonus)
		var mod = player.get("combat_modifier") if player != null else null
		if mod != null:
			mod.call("refresh_stats")
		elif health != null:
			health.call("set_max_hp", int(health.max_hp) + max_hp_bonus, true)
	if health != null:
		var before := int(health.hp)
		health.call("heal", ceili(float(health.max_hp) * heal_ratio))
		healed_amount = int(health.hp) - before
	Sfx.play(&"pickup_heal", -1.5, 0.05)
	collected.emit(self, healed_amount)
	queue_free()


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null


func _erm() -> Node:
	return get_tree().root.get_node_or_null("EndlessRunManager") if is_inside_tree() else null
