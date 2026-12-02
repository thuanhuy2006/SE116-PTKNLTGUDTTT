class_name BossVaultChestReward
extends StaticBody3D

## Rương Lớn phần thưởng trong Phòng Kho Báu Phía Bắc (Pharaoh):
## - Mặc định bị khóa cho tới khi hạ Boss (`unlock()`).
## - Người chơi lại gần nhấn phím tương tác (`interact` / T) hoặc đánh cận chiến → nắp rương bật mở,
##   vũ khí thưởng (`WeaponPickup`, không bệ rễ) trồi lên và bay vòng cung rơi xuống sàn phía trước + nguyên liệu.
## - Foxy nhặt vũ khí → phát `taken` để Controller kết thúc màn Sa mạc.

signal opened
signal taken

@export var open_range: float = 3.8
@export var reward_weapon: StringName = &"Gun"
@export var reward_name: String = "Súng"
@export var reward_hint: String = "Phím 3 – bắn xa, kích hoạt công tắc mắt và bia cơ quan."
@export_file("*.tscn") var reward_model: String = "res://assets/models/weapon/gun/gun.tscn"
@export var reward_save_key: String = "weapon_gun"
@export var material_amount: int = 40
## Điểm rơi vũ khí về phía trước rương (phía Nam +Z trên thảm đỏ)
@export var drop_offset: Vector3 = Vector3(0.0, 0.0, 3.4)
@export var prompt: String = "Nhấn T để mở Rương Kho Báu Pharaoh"

var is_unlocked: bool = false
var is_open: bool = false
var pickup: WeaponPickup = null
var _prompt_shown: bool = false

var _visual: Node3D
var _lid: Node3D
var _anim: AnimationPlayer
var _treasure_light: OmniLight3D
var _beacon_light: OmniLight3D


func _ready() -> void:
	add_to_group(&"no_gun_auto_aim")
	_visual = get_node_or_null("Visual") as Node3D
	if _visual != null:
		_lid = _visual.get_node_or_null("LidPivot") as Node3D
		if _lid == null:
			_lid = _visual.get_node_or_null("Lid") as Node3D
		_anim = _visual.get_node_or_null("AnimationPlayer") as AnimationPlayer
		_treasure_light = _visual.get_node_or_null("TreasureGlowLight") as OmniLight3D
	_beacon_light = get_node_or_null("BeaconLight") as OmniLight3D
	if _beacon_light != null:
		_beacon_light.visible = is_unlocked and not is_open


## Mở khóa rương sau khi hạ gục Boss Pharaoh Khafra
func unlock() -> void:
	if is_unlocked:
		return
	is_unlocked = true
	if not is_in_group(&"tail_hittable"):
		add_to_group(&"tail_hittable")
	if _beacon_light != null and is_instance_valid(_beacon_light):
		_beacon_light.visible = not is_open


func can_highlight() -> bool:
	return is_unlocked and not is_open


func _near_player() -> Node3D:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return null
	var d := p.global_position - global_position
	return p if Vector2(d.x, d.z).length() <= open_range and absf(d.y) <= 3.0 else null


func _physics_process(_delta: float) -> void:
	if not is_unlocked or is_open:
		return
	var p := _near_player()
	if p == null:
		return
	if not _prompt_shown:
		_prompt_shown = true
		get_tree().call_group("hud", "flash_message", prompt, 3.0)
	if InputMap.has_action("interact") and Input.is_action_just_pressed("interact"):
		open()


func on_tail_hit(from: Vector3 = Vector3.ZERO, _from_echo: bool = false) -> void:
	if not is_unlocked or is_open:
		return
	if from == Vector3.ZERO:
		open()
		return
	var d := from - global_position
	if Vector2(d.x, d.z).length() <= open_range + 0.6:
		open()


## Điểm sàn phía trước rương để vũ khí rơi xuống – dò sàn bằng tia vật lý
func _landing_point() -> Vector3:
	var guess := global_position + drop_offset
	if not is_inside_tree() or get_world_3d() == null:
		return guess
	var q := PhysicsRayQueryParameters3D.create(guess + Vector3.UP * 3.0, guess + Vector3.DOWN * 4.0, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if hit else guess


func open() -> void:
	if is_open or not is_unlocked:
		return
	is_open = true
	remove_from_group(&"tail_hittable")
	if _beacon_light != null and is_instance_valid(_beacon_light):
		_beacon_light.visible = false
	opened.emit()
	Sfx.play_3d(&"chest_open", global_position, 0.0, 0.03)

	if _treasure_light != null and is_instance_valid(_treasure_light):
		_treasure_light.visible = true
		_treasure_light.light_energy = 5.5
		var lt := create_tween()
		lt.tween_property(_treasure_light, "light_energy", 3.0, 0.8)

	if _visual != null and is_instance_valid(_visual):
		var base_s := _visual.scale
		var pop := create_tween()
		pop.tween_property(_visual, "scale", Vector3(base_s.x * 1.08, base_s.y * 0.90, base_s.z * 1.08), 0.07)
		pop.tween_property(_visual, "scale", Vector3(base_s.x * 0.97, base_s.y * 1.06, base_s.z * 0.97), 0.12).set_trans(Tween.TRANS_BACK)
		pop.tween_property(_visual, "scale", base_s, 0.12)

	if _anim != null and _anim.has_animation(&"open"):
		_anim.play(&"open")
	elif _lid != null and is_instance_valid(_lid):
		var ltw := create_tween()
		ltw.tween_property(_lid, "rotation:x", -1.90, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_spawn_open_sparkles()

	await get_tree().create_timer(0.65).timeout
	if not is_inside_tree():
		return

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
	pickup.monitoring = false
	pickup.global_position = global_position + Vector3.UP * 0.85

	var land := _landing_point()
	CameraFocus.show(pickup, pickup.global_position + Vector3.UP * 1.8, 1.6)
	if material_amount > 0:
		GameMaterials.spawn(get_parent(), land + Vector3(1.8, 0.6, 0.0), GameMaterials.kind_for_node(self), material_amount, true)

	await get_tree().create_timer(0.95).timeout
	if not is_inside_tree() or not is_instance_valid(pickup):
		return

	var from := pickup.global_position
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		if is_instance_valid(pickup):
			pickup.global_position = from.lerp(land, t) + Vector3.UP * (sin(t * PI) * 2.2), 0.0, 1.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if not is_inside_tree():
		return
	if is_instance_valid(pickup):
		Sfx.play_3d(&"chest_open", land, -6.0, 0.05)
		pickup.monitoring = true
		get_tree().call_group("hud", "flash_message", "Nhặt %s!" % reward_name, 2.5)
	await pickup.picked
	taken.emit()


func _spawn_open_sparkles() -> void:
	var host := get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if host == null:
		return
	var col := Color(1.0, 0.86, 0.28)
	for i in range(10):
		var sp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.075
		sm.height = 0.15
		sm.radial_segments = 6
		sm.rings = 3
		sp.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(col.r, col.g, col.b, 0.95)
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 2.8
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sp.material_override = mat
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(sp)
		var ang := TAU * float(i) / 10.0
		sp.global_position = global_position + Vector3(cos(ang) * 0.35, 0.95, sin(ang) * 0.35)
		var dst := sp.global_position + Vector3(cos(ang) * 0.95, 1.1, sin(ang) * 0.95)
		var tw := sp.create_tween().set_parallel(true)
		tw.tween_property(sp, "global_position", dst, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(sp, "scale", Vector3(0.15, 0.15, 0.15), 0.52)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.52)
		tw.chain().tween_callback(sp.queue_free)
