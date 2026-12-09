class_name MountainCavePortal
extends RegionPortal

## Cổng vòm hang động chuyển cảnh hai chiều giữa Núi Đá (`mountain_region.tscn`) và Hang Động (`mountain_caves.tscn`).
## Hiển thị luồng sáng mời gọi thay vì xoáy rễ cây (`show_visual = false`).

@export var transition_message: String = ""
@export var glow_color: Color = Color(0.95, 0.88, 0.72, 1.0)
## Kiểu lòng cửa hang (`CaveMouth`): AUTO suy từ tên cổng ngoài trời (Mine / Secret → hầm mỏ, Crystal → pha lê,
## Magma / Volcano → dung nham, Waterfall / MidCliff → hang nước); cổng trong hang (`CavePortal_*`) → LEGACY
## (luồng sáng cũ của RegionPortal).
@export_enum("Auto", "Legacy", "Mine", "Crystal", "Magma", "Water") var mouth_theme := 0

const CAVE_MOUTH := preload("res://components/mountain/cave_mouth.gd")

var _mouth: Node3D


func _init() -> void:
	show_visual = false
	arrive_distance = 3.2
	radius = 1.8
	tunnel_size = Vector2(3.6, 4.4)


func _ready() -> void:
	super._ready()
	if _mouth:
		_mouth.call("set_power", enabled)
	for mat_v in [_glow_mat, _spill_mat]:
		if mat_v is ShaderMaterial:
			(mat_v as ShaderMaterial).set_shader_parameter(&"col", glow_color)
	if _light != null:
		_light.light_color = glow_color


func _build_tunnel_glow() -> void:
	var th := _resolve_theme()
	if th < 0:
		super._build_tunnel_glow()
		return
	_mouth = CAVE_MOUTH.new()
	_mouth.name = "CaveMouth"
	_mouth.set("style", th)
	_mouth.glow_color = glow_color
	_mouth.position = Vector3(0.0, 0.0, -0.9)
	add_child(_mouth)


## Kiểu `CaveMouth.Theme`, −1 = luồng sáng cũ
func _resolve_theme() -> int:
	match mouth_theme:
		1:
			return -1
		2, 3, 4, 5:
			return mouth_theme - 2
	var n := String(name)
	if not n.begins_with("Portal_"):
		return -1
	if n.contains("Crystal"):
		return CAVE_MOUTH.Style.CRYSTAL
	if n.contains("Magma") or n.contains("Volcano"):
		return CAVE_MOUTH.Style.MAGMA
	if n.contains("Waterfall") or n.contains("MidCliff"):
		return CAVE_MOUTH.Style.WATER
	return CAVE_MOUTH.Style.MINE


func set_enabled(on: bool) -> void:
	super.set_enabled(on)
	if _mouth:
		_mouth.call("set_power", on)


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
