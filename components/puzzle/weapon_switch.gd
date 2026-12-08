@tool
class_name WeaponSwitch
extends StaticBody3D

## Công tắc chỉ nhận đúng một loại vũ khí (câu đố khu ẩn – GDD 5.4). Là nguồn `is_on` cho RootGate / LiftPlatform / RootStep.
## - WINDMILL (cối gió): Quạt quạt vào thì cánh quay `on_time` giây.
## - STAKE (cọc gỗ): Búa đập thì cọc lún xuống, giữ mãi.
## - TARGET (bia mắt đá): Súng bắn trúng (`on_shot`) – vũ khí cận chiến không với tới / không có tác dụng.
## Đánh bằng vũ khí khác: rung + HUD gợi ý vũ khí cần dùng.

enum Style { WINDMILL, STAKE, TARGET }

@export var style: Style = Style.WINDMILL
## Tên vũ khí của Foxy3D (&"Fan", &"Hammer", &"Gun"…)
@export var weapon: StringName = &"Fan"
## Bật trong bấy nhiêu giây rồi tắt; 0 = bật mãi
@export var on_time := 0.0

var is_on := false
var _left := 0.0
var _vis: Node3D
var _spin: Node3D
var _hint_cd := 0.0

const NAMES := {&"Fan": "Quạt", &"Hammer": "Búa", &"Gun": "Súng", &"Sword": "Kiếm"}


func _ready() -> void:
	if Engine.is_editor_hint():
		if get_node_or_null("Visual") == null:
			_build()
		return
	add_to_group("tail_hittable")
	add_to_group("weapon_switch")
	if get_node_or_null("Visual") == null:
		_build()
	_vis = get_node_or_null("Visual")
	_spin = get_node_or_null("Visual/Spin")
	if on_time <= 0.0 and SaveManager.is_cleared(self):
		is_on = true
		if style == Style.TARGET or weapon == &"Gun":
			if not is_in_group("no_gun_auto_aim"):
				add_to_group("no_gun_auto_aim")
			if is_in_group("weapon_switch"):
				remove_from_group("weapon_switch")
			var cs_done := get_node_or_null("CollisionShape3D") as CollisionShape3D
			if cs_done != null:
				cs_done.set_deferred("disabled", true)
		if _vis != null:
			match style:
				Style.STAKE:
					_vis.position.y = -0.9
				Style.TARGET:
					_vis.rotation.x = -PI / 2


func is_aimable() -> bool:
	return not is_on or on_time > 0.0


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _hint_cd > 0.0:
		_hint_cd -= delta
	if is_on and on_time > 0.0:
		_left -= delta
		if _left <= 0.0:
			is_on = false
	if _spin and style == Style.WINDMILL:
		_spin.rotation.z += delta * (9.0 if is_on else 0.3)


func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	var p := _find_player()
	if p and p.get("current_weapon") == weapon:
		activate()
	else:
		_wrong()


## Súng bắn trúng (đạn gọi hàm này)
func on_shot(_from: Vector3) -> void:
	if weapon == &"Gun":
		activate()


func activate() -> void:
	if on_time <= 0.0 and is_on:
		return
	is_on = true
	_left = on_time
	Sfx.play_3d(&"lever_gate", global_position, 0.0, 0.05, 1.10)
	if on_time <= 0.0:
		SaveManager.mark_cleared(self)
		if style == Style.TARGET or weapon == &"Gun":
			if not is_in_group("no_gun_auto_aim"):
				add_to_group("no_gun_auto_aim")
			if is_in_group("weapon_switch"):
				remove_from_group("weapon_switch")
			var cs := get_node_or_null("CollisionShape3D") as CollisionShape3D
			if cs != null:
				cs.set_deferred("disabled", true)
	match style:
		Style.STAKE:
			create_tween().set_trans(Tween.TRANS_BACK).tween_property(_vis, "position:y", -0.9, 0.25)
		Style.TARGET:
			create_tween().tween_property(_vis, "rotation:x", -PI / 2, 0.3)


func _wrong() -> void:
	Sfx.play_3d(&"hit_armor", global_position, -1.5, 0.05, 0.85)
	var t := create_tween()
	t.tween_property(_vis, "position:x", 0.07, 0.04)
	t.tween_property(_vis, "position:x", -0.07, 0.04)
	t.tween_property(_vis, "position:x", 0.0, 0.04)
	if _hint_cd <= 0.0:
		_hint_cd = 2.5
		get_tree().call_group("hud", "flash_message", "Cần %s cho cơ quan này." % NAMES.get(weapon, str(weapon)), 2.0)


func _build() -> void:
	for c in get_children():
		if c.name in ["Pedestal", "Core", "OmniLight3D", "CollisionShape3D", "Visual"] or c is CollisionShape3D or c is MeshInstance3D:
			remove_child(c)
			c.free()
	var v := Node3D.new()
	v.name = "Visual"
	add_child(v)
	var wood := Vis.mat(Color(0.45, 0.3, 0.18))
	match style:
		Style.WINDMILL:
			Vis.node(v, "Post", Vis.box(Vector3(0.4, 3.2, 0.4)), wood, Vector3(0, 1.6, 0))
			var spin := Node3D.new()
			spin.name = "Spin"
			spin.position = Vector3(0, 3.0, 0.3)
			v.add_child(spin)
			var sail := Vis.mat(Color(0.92, 0.85, 0.6))
			for i in 4:
				var arm := Node3D.new()
				arm.rotation.z = i * PI / 2
				spin.add_child(arm)
				Vis.node(arm, "Sail", Vis.box(Vector3(0.5, 1.5, 0.06)), sail, Vector3(0, 0.95, 0))
			Vis.node(spin, "Hub", Vis.cyl(0.18, 0.18, 0.3), Vis.mat(Color(0.95, 0.75, 0.3), true), Vector3.ZERO, Vector3(PI / 2, 0, 0))
			Vis.shape(self, Vis.box_shape(Vector3(1.2, 3.6, 1.2)), Vector3(0, 1.8, 0))
		Style.STAKE:
			Vis.node(v, "Stake", Vis.cyl(0.35, 0.4, 1.6), wood, Vector3(0, 0.8, 0))
			Vis.node(v, "Cap", Vis.cyl(0.42, 0.42, 0.15), Vis.mat(Color(0.75, 0.3, 0.2), true), Vector3(0, 1.6, 0))
			Vis.shape(self, Vis.cyl_shape(0.45, 1.8), Vector3(0, 0.9, 0))
		Style.TARGET:
			Vis.node(v, "Stone", Vis.cyl(0.7, 0.7, 0.25), Vis.mat(Color(0.55, 0.55, 0.6)), Vector3(0, 1.6, 0), Vector3(PI / 2, 0, 0))
			Vis.node(v, "Eye", Vis.cyl(0.3, 0.3, 0.3), Vis.mat(Color(0.3, 0.8, 1.0), true), Vector3(0, 1.6, 0.05), Vector3(PI / 2, 0, 0))
			Vis.node(v, "Pole", Vis.box(Vector3(0.2, 1.4, 0.2)), wood, Vector3(0, 0.7, 0))
			Vis.shape(self, Vis.box_shape(Vector3(1.5, 2.4, 0.5)), Vector3(0, 1.2, 0))


func _find_player() -> Node3D:
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] if ps.size() > 0 else null
