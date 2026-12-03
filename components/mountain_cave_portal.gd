class_name MountainCavePortal
extends RegionPortal

## Cổng vòm hang động chuyển cảnh hai chiều giữa Núi Đá (`mountain_region.tscn`) và Hang Động (`mountain_caves.tscn`).
## Hiển thị luồng sáng mời gọi thay vì xoáy rễ cây (`show_visual = false`).

@export var transition_message: String = ""
@export var glow_color: Color = Color(0.95, 0.88, 0.72, 1.0)


func _init() -> void:
	show_visual = false
	arrive_distance = 3.2
	radius = 1.8
	tunnel_size = Vector2(3.6, 4.4)


func _ready() -> void:
	super._ready()
	for mat_v in [_glow_mat, _spill_mat]:
		if mat_v is ShaderMaterial:
			(mat_v as ShaderMaterial).set_shader_parameter(&"col", glow_color)
	if _light != null:
		_light.light_color = glow_color


func _on_body_entered(b: Node3D) -> void:
	if not enabled or _cool > 0.0 or not b.is_in_group("player") or target_scene == "":
		return
	if transition_message != "":
		get_tree().call_group("hud", "flash_message", transition_message, 2.0)
	super._on_body_entered(b)


func on_arrived() -> void:
	super.on_arrived()
	var cs := get_tree().current_scene if is_inside_tree() else null
	if cs != null and "respawn_position" in cs:
		cs.set("respawn_position", arrive_transform().origin)
	if get_tree() != null:
		for p in get_tree().get_nodes_in_group("player"):
			if "cinematic_lock" in p:
				p.set("cinematic_lock", false)
