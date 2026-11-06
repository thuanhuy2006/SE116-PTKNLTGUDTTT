class_name PlatePopupTarget
extends Node3D

## Cơ chế giải đố Súng (Gun):
## Gồm 1 tấm bệ dẫm (Pressure Plate) và 1 bia ngắm nổi (Popup Target Pillar).
## Khi người chơi dẫm lên bệ: bệ lún xuống, bia ngắm trồi lên khỏi trụ đá.
## Rời khỏi bệ: bia ngắm lập tức tụt xuống để chống chém cận chiến.
## Khi đang đứng trên bệ và bắn Súng (on_shot) trúng bia ngắm:
## -> Kích hoạt vĩnh viễn (is_on = true), bia phát sáng, mở cổng VillageNorthGate!

signal activated
signal deactivated

@export var stay_active: bool = true
@export var popup_height: float = 2.4
@export var plate_depth: float = 0.12

var is_on: bool = false
var _player_on_plate: bool = false
var _tween: Tween

@onready var plate_visual: Node3D = get_node_or_null("PlateArea/Visual")
@onready var target_body: AnimatableBody3D = get_node_or_null("TargetPillar/TargetBody")
@onready var target_mesh: MeshInstance3D = get_node_or_null("TargetPillar/TargetBody/Visual/TargetHead")


func _ready() -> void:
	var plate_area := get_node_or_null("PlateArea") as Area3D
	if plate_area:
		plate_area.body_entered.connect(_on_plate_body_entered)
		plate_area.body_exited.connect(_on_plate_body_exited)
	_update_target_visual()


func _on_plate_body_entered(body: Node3D) -> void:
	if not _is_player(body):
		return
	_player_on_plate = true
	if is_on:
		return
	_animate_plate(true)
	_animate_target(true)


func _on_plate_body_exited(body: Node3D) -> void:
	if not _is_player(body):
		return
	_player_on_plate = false
	if is_on:
		return
	_animate_plate(false)
	_animate_target(false)


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group(&"player") or body.name == "Player")


func _animate_plate(pressed: bool) -> void:
	if plate_visual == null:
		return
	var tw := create_tween()
	var target_y := -plate_depth if pressed else 0.0
	tw.tween_property(plate_visual, "position:y", target_y, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _animate_target(popped: bool) -> void:
	if target_body == null:
		return
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	var target_y := popup_height if popped else 0.0
	_tween.tween_property(target_body, "position:y", target_y, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT if popped else Tween.EASE_IN)


## Được gọi khi đạn súng (GunBullet) bắn trúng TargetBody
func on_shot(_bullet_or_pos = null) -> void:
	if is_on:
		return
	# Chỉ kích hoạt khi người chơi đang đứng trên bệ dẫm hoặc bia ngắm đang trồi lên
	if not _player_on_plate and (target_body == null or target_body.position.y < popup_height * 0.5):
		return

	is_on = true
	_update_target_visual()
	activated.emit()

	# Hiệu ứng nảy nhẹ khi trúng đạn
	if target_body:
		if _tween and _tween.is_valid():
			_tween.kill()
		target_body.position.y = popup_height
		var punch := create_tween()
		punch.tween_property(target_body, "scale", Vector3(1.25, 0.8, 1.25), 0.08)
		punch.tween_property(target_body, "scale", Vector3.ONE, 0.15)


## Bị chém đuôi cận chiến -> chặn và báo hiệu cần dùng Súng
func on_tail_hit(_dir: Vector3 = Vector3.ZERO) -> void:
	if is_on:
		return
	var tree := get_tree()
	if tree:
		var hud = tree.get_first_node_in_group(&"hud")
		if hud and hud.has_method("show_subtitles"):
			hud.show_subtitles("Bia ngắm quá xa hoặc cần vũ khí tầm xa (Súng) để kích hoạt!", 2.5)


func _update_target_visual() -> void:
	if target_mesh == null:
		return
	var mat := target_mesh.get_surface_override_material(0)
	if mat is StandardMaterial3D:
		var dup: StandardMaterial3D = mat.duplicate()
		if is_on:
			dup.albedo_color = Color(0.2, 0.9, 1.0, 1.0)
			dup.emission_enabled = true
			dup.emission = Color(0.3, 0.95, 1.0, 1.0)
			dup.emission_energy_multiplier = 2.5
		else:
			dup.albedo_color = Color(0.85, 0.35, 0.15, 1.0)
			dup.emission_enabled = false
		target_mesh.set_surface_override_material(0, dup)
