class_name EndlessArenaBounds
extends Node3D

## Giữ Foxy, quái và boss trong sân tròn của Đấu trường Hộ Vệ (tâm = node này, sàn y = 0).
## - Vòng tường vô hình (layer 1): chặn đi bộ, lướt, bị đẩy lùi – quái vẫn "đập vách" như vách thật.
## - Bộ giữ biên: một số đòn đặt thẳng vị trí (Ong / Kền kền bay, Ảo Ảnh Sương hiện hình, Sói vồ) nên tường
##   không chặn được. Chạy SAU mọi quái ở mỗi bước vật lý, ai vượt biên / lọt dưới sàn thì đưa về mép trong.

@export var radius: float = 18.0
@export var wall_height: float = 10.0
@export var wall_thickness: float = 2.0
@export var segments: int = 32
## Thấp hơn mức này = đã lọt xuống dưới sàn.
@export var floor_min_y: float = -0.5
## Thân to (boss) lùi vào tối đa chừng này để không chìm hẳn qua mép.
@export var max_body_inset: float = 3.0

const GROUPS: Array[StringName] = [&"player", &"level_enemy", &"boss"]

## Riêng Foxy bị giữ gần hơn (Vua Đầm Lầy pha 2: đảo giữa sân, ngoài là nước). INF = như mọi con khác.
var player_radius: float = INF

## Số lần phải đưa về (autotest / dò lỗi).
var corrections: int = 0


func _ready() -> void:
	process_physics_priority = 1000
	_build_walls()


func _build_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "InvisibleWall"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var box := BoxShape3D.new()
	# đủ rộng để hai hộp kề nhau chồng mép ở mặt ngoài, không hở khe
	box.size = Vector3(2.0 * (radius + wall_thickness) * tan(PI / float(segments)), wall_height, wall_thickness)
	for i in segments:
		var a := TAU * float(i) / float(segments)
		var cs := CollisionShape3D.new()
		cs.shape = box
		cs.position = Vector3(sin(a), 0.0, cos(a)) * (radius + wall_thickness * 0.5) + Vector3.UP * wall_height * 0.5
		cs.rotation.y = a
		body.add_child(cs)


func _physics_process(_delta: float) -> void:
	for group in GROUPS:
		for n in get_tree().get_nodes_in_group(group):
			if n is Node3D and n.is_inside_tree() and not _in_ultimate(n):
				clamp_body(n)


## Foxy đang tung chiêu R: chiêu tự đặt vị trí (R Kiếm đứng trên tàu bay ngoài sân) và luôn trả Foxy về trong sân.
func _in_ultimate(body: Node) -> bool:
	if not body.is_in_group(&"player"):
		return false
	var fsm: Variant = body.get("fsm")
	return fsm != null and fsm.current_state != null and fsm.current_state == fsm.states.get("ultimate")


## Đưa `body` về trong sân nếu đã vượt biên / lọt dưới sàn. Trả về true nếu phải dời.
func clamp_body(body: Node3D) -> bool:
	if body.has_method("is_dead") and bool(body.call("is_dead")):
		return false   # quái đã hạ chạy đi rồi biến mất – để yên
	if bool(body.get_meta(&"ignore_bounds", false)):
		return false   # Boss đang bay từ ngoài vào (cảnh xuất hiện)
	var inset := 0.3
	if body.has_method("scaled_radius"):
		inset = clampf(float(body.call("scaled_radius")), 0.3, max_body_inset)
	var is_player := body.is_in_group(&"player")
	var limit := (minf(radius, player_radius) if is_player else radius) - inset
	var p := body.global_position - global_position
	var flat := Vector2(p.x, p.z)
	var moved := false
	if flat.length() > limit:
		var out := flat.normalized()
		p.x = out.x * limit
		p.z = out.y * limit
		_drop_velocity(body, Vector3(out.x, 0.0, out.y))
		moved = true
	if p.y < floor_min_y and not bool(body.get_meta(&"below_floor", false)):      # Boss đang bơi / lặn
		p.y = 0.1
		_drop_velocity(body, Vector3.DOWN)
		moved = true
	if moved:
		corrections += 1
		body.global_position = global_position + p
	return moved


## Bỏ phần vận tốc đang hướng theo `dir` (ra ngoài / xuống dưới).
func _drop_velocity(body: Node3D, dir: Vector3) -> void:
	if body is CharacterBody3D:
		var v := (body as CharacterBody3D).velocity
		(body as CharacterBody3D).velocity = v - dir * maxf(v.dot(dir), 0.0)
