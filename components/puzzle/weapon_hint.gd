@tool
class_name WeaponHint
extends Node3D

## Biểu tượng "cần vũ khí map sau" (không chữ) đặt cạnh chướng ngại khu ẩn: bệ đá thấp + bóng mờ phát sáng xanh lơ
## của vũ khí (`weapon_scene`, xoay `model_rotation` – nên quay nghiêng về phía camera cho dễ nhận) lơ lửng + ổ khóa nhỏ.
## Khi `source` (node có `is_on`, ví dụ đối trọng cầu kéo) bật → bóng mờ tan đi. Người chơi chưa có vũ khí đó
## đứng ở đây là hiểu "quay lại sau với vũ khí này". Hình dựng lúc `_ready` (không lưu vào scene).

@export var weapon_scene: PackedScene
@export var source: NodePath
## Xoay thêm model vũ khí (độ)
@export var model_rotation := Vector3.ZERO
@export var model_scale := 1.0
## Dời model cho bóng vũ khí nằm giữa trên bệ (model vũ khí có gốc ở tay cầm)
@export var model_offset := Vector3.ZERO
@export var height := 1.7

var _ghost: Node3D
var _lock: Node3D
var _mat: StandardMaterial3D
var _src: Node
var _t := 0.0
var _gone := false


func _ready() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.5, 0.5, 0.48)
	var moss := StandardMaterial3D.new()
	moss.albedo_color = Color(0.3, 0.45, 0.22)
	var ped := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.45
	cm.bottom_radius = 0.6
	cm.height = 0.7
	cm.radial_segments = 8
	ped.mesh = cm
	ped.material_override = stone
	ped.position.y = 0.35
	add_child(ped)
	var cap := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 0.5
	cc.bottom_radius = 0.5
	cc.height = 0.08
	cc.radial_segments = 8
	cap.mesh = cc
	cap.material_override = moss
	cap.position.y = 0.72
	add_child(cap)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.45, 0.85, 1.0, 0.55)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.emission_enabled = true
	_mat.emission = Color(0.35, 0.8, 1.0)
	_mat.emission_energy_multiplier = 1.6
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ghost = Node3D.new()
	_ghost.position.y = height
	add_child(_ghost)
	if weapon_scene:
		var m := weapon_scene.instantiate() as Node3D
		if m:
			m.rotation_degrees = model_rotation
			m.scale = Vector3.ONE * model_scale
			m.position = model_offset
			_ghost.add_child(m)
			_paint(m)
	# ổ khóa nhỏ dưới vũ khí (thân + quai)
	_lock = Node3D.new()
	_lock.position.y = height - 0.55
	add_child(_lock)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.3, 0.24, 0.1)
	body.mesh = bm
	body.material_override = _mat
	_lock.add_child(body)
	var shackle := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.07
	tm.outer_radius = 0.11
	shackle.mesh = tm
	shackle.material_override = _mat
	shackle.rotation.x = PI * 0.5
	shackle.position.y = 0.14
	_lock.add_child(shackle)
	var light := OmniLight3D.new()
	light.light_color = Color(0.4, 0.8, 1.0)
	light.light_energy = 0.6
	light.omni_range = 3.0
	light.position.y = height
	add_child(light)
	if not Engine.is_editor_hint():
		_src = get_node_or_null(source) if not source.is_empty() else null


func _paint(n: Node) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = _mat
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_paint(c)


## Lời nhắc của Sylph khi Foxy tới gần bệ lần đầu (12/2026): id `<map>.weapon_need_<vũ khí>` (chưa có vũ khí) hoặc
## `<map>.weapon_have_<vũ khí>` (đã có – quay lại mở đường). Lời thoại khai báo trong data/dialogue/<map>.json; chưa khai báo
## thì im lặng. Vũ khí suy từ `source` (WeaponObstacle: kind → NEEDS) hoặc đặt tay `weapon_key` ("fan" | "gun" | "hammer").
@export var weapon_key := ""
@export var talk_radius := 8.0
## Lần đầu nhắc thì lia camera tới chỗ này (ví dụ quả đối trọng có bia ở bên kia vực – camera trên cao không thấy tới)
@export var focus_node: NodePath
const WEAPON_WORDS := {"Quạt": "fan", "Súng": "gun", "Búa": "hammer"}
var _talk_t := 0.0
var _said := ""


func _weapon() -> String:
	if weapon_key != "":
		return weapon_key
	if _src != null and _src.get_script() != null:
		var consts: Dictionary = (_src.get_script() as Script).get_script_constant_map()
		if consts.has("NEEDS") and _src.get("kind") != null:
			return str(WEAPON_WORDS.get(str((consts["NEEDS"] as Dictionary).get(_src.get("kind"), "")), ""))
	return ""


func _maybe_talk() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var dm := get_node_or_null("/root/DialogueManager")
	if p == null or dm == null or not bool(dm.call("is_active")):
		return
	var d := p.global_position - global_position
	d.y = 0.0
	if d.length() > talk_radius:
		return
	var w := _weapon()
	if w == "":
		return
	var have := WeaponPickup.has_weapon("weapon_" + w)
	var id := "%s.weapon_%s_%s" % [str(dm.get("map_key")), "have" if have else "need", w]
	if id == _said:
		return
	var first := _said == ""
	_said = id
	if bool(dm.call("start", id)) and first and not focus_node.is_empty():
		var fnode := get_node_or_null(focus_node) as Node3D
		if fnode:
			CameraFocus.show(self, fnode.global_position + Vector3(0, 1.0, 0), 2.2)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _gone:
		return
	_t += delta
	_talk_t -= delta
	if _talk_t <= 0.0:
		_talk_t = 0.3
		_maybe_talk()
	_ghost.position.y = height + sin(_t * 1.8) * 0.08
	_mat.albedo_color.a = 0.45 + 0.15 * sin(_t * 2.6)
	if _src and bool(_src.get("is_on")):
		_gone = true
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_ghost, "scale", Vector3.ONE * 1.6, 0.6)
		tw.tween_property(_mat, "albedo_color:a", 0.0, 0.6)
		tw.tween_property(_lock, "scale", Vector3.ONE * 0.01, 0.4)
		tw.chain().tween_callback(func() -> void:
			_ghost.visible = false
			_lock.visible = false)
