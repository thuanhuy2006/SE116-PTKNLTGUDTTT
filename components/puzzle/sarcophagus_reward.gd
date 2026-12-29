class_name SarcophagusReward
extends StaticBody3D

## Phần thưởng trong quan tài (Pharaoh): đánh vào quan tài (vũ khí bất kỳ, cự ly gần) hoặc đứng gần bấm T → nắp trượt
## ra, vũ khí thưởng (`WeaponPickup`, không bệ rễ) trồi lên từ lòng quan tài + nguyên liệu. Foxy nhặt vũ khí → `taken`.
## Controller tạo node này sau khi hạ boss, đặt trùng vị trí đế quan tài (`lid` = node nắp để trượt ra).

signal opened
signal taken

@export var open_range := 3.6
@export var reward_weapon: StringName = &"Gun"
@export var reward_name := "Súng"
@export var reward_hint := "Phím 3 – bắn xa, kích hoạt công tắc mắt và bia cơ quan."
@export_file("*.tscn") var reward_model := "res://assets/models/weapon/gun/gun.tscn"
@export var reward_save_key := "weapon_gun"
@export var material_amount := 40
## Súng bay ra rơi xuống sàn tại đây (so với tâm quan tài)
@export var drop_offset := Vector3(-3.6, 0.0, 0.0)
@export var prompt := "Đánh vào quan tài hoặc nhấn T để mở nắp"

var lid: Node3D
var glow_light: OmniLight3D
var is_open := false
var pickup: WeaponPickup
var _prompt_shown := false


func _ready() -> void:
	add_to_group(&"tail_hittable")
	add_to_group(&"no_gun_auto_aim")
	collision_layer = 1
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.6, 1.6, 1.6)
	cs.shape = bs
	cs.position.y = 0.6
	add_child(cs)


func _near_player() -> Node3D:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return null
	var d := p.global_position - global_position
	return p if Vector2(d.x, d.z).length() <= open_range and absf(d.y) <= 3.0 else null


func _physics_process(_delta: float) -> void:
	if is_open:
		return
	var p := _near_player()
	if p == null:
		return
	if not _prompt_shown:
		_prompt_shown = true
		get_tree().call_group("hud", "flash_message", prompt, 3.0)
	if InputMap.has_action("interact") and Input.is_action_just_pressed("interact"):
		open()


## Điểm sàn trước quan tài (phía `drop_offset`) để súng rơi xuống – dò sàn bằng tia
func _landing_point() -> Vector3:
	var guess := global_position + drop_offset
	var q := PhysicsRayQueryParameters3D.create(guess + Vector3.UP * 3.0, guess + Vector3.DOWN * 4.0, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if hit else guess


func on_tail_hit(from: Vector3 = Vector3.ZERO, _from_echo: bool = false) -> void:
	var d := from - global_position
	if Vector2(d.x, d.z).length() <= open_range + 0.6:
		open()


func open() -> void:
	if is_open:
		return
	is_open = true
	collision_layer = 0
	remove_from_group(&"tail_hittable")
	opened.emit()
	Sfx.play_3d(&"stone_door", global_position, -2.0, 0.03, 1.1)
	if lid != null:
		var rest := lid.position
		var tw := create_tween()
		tw.tween_property(lid, "position", rest + Vector3(0.0, 0.35, 0.0), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(lid, "position", rest + Vector3(0.0, -0.4, -2.3), 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(lid, "rotation", lid.rotation + Vector3(0.35, 0.0, 0.0), 0.55)
	if glow_light != null:
		var gt := create_tween()
		gt.tween_property(glow_light, "light_energy", 6.0, 0.4)
		gt.tween_property(glow_light, "light_energy", 2.5, 0.8)
	await get_tree().create_timer(0.7).timeout
	pickup = WeaponPickup.new()
	pickup.name = "PharaohWeaponReward"
	pickup.weapon = reward_weapon
	pickup.display_name = reward_name
	pickup.hint = reward_hint
	pickup.model_scene = reward_model
	pickup.save_key = reward_save_key
	pickup.show_pedestal = false
	pickup.model_size = 2.2
	pickup.glow = Color(1.0, 0.82, 0.35)
	get_parent().add_child(pickup)
	pickup.monitoring = false   # còn trong lòng quan tài – chưa nhặt được
	pickup.global_position = global_position + Vector3.UP * 0.2
	var land := _landing_point()
	CameraFocus.show(pickup, pickup.global_position + Vector3.UP * 2.0, 1.6)
	if material_amount > 0:
		GameMaterials.spawn(get_parent(), land + Vector3(0.0, 0.6, 2.2), GameMaterials.kind_for_node(self), material_amount, true)
	# Súng trồi khỏi quan tài rồi bay vòng cung rơi xuống sàn trước quan tài
	await get_tree().create_timer(1.0).timeout
	var from := pickup.global_position
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		if is_instance_valid(pickup):
			pickup.global_position = from.lerp(land, t) + Vector3.UP * (sin(t * PI) * 2.2), 0.0, 1.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if is_instance_valid(pickup):
		Sfx.play_3d(&"chest_open", land, -6.0, 0.05)
		pickup.monitoring = true
		get_tree().call_group("hud", "flash_message", "Nhặt %s!" % reward_name, 2.5)
	await pickup.picked
	taken.emit()
