class_name VineWall
extends StaticBody3D

## Bức mành dây leo chắn lối (màn Rừng – dùng Kiếm): khung 2 cọc gỗ + xà ngang, treo kín các mành dây leo
## (model vine_curtain_large_<màu>). Chém 1 nhát → dây leo đứt lần lượt từ chỗ chém ra hai bên, rơi xuống,
## mất va chạm, lối đi mở hẳn (phát `cut`, `is_on = true` – dùng được làm nguồn cho RootGate).
## Gốc node ở chân giữa bức mành; mành chạy theo trục X cục bộ, mặt trước quay +Z.

signal cut

const VINE_SCENES := {
	"green": preload("res://assets/models/jungle/vine/vine_curtain_large_green.tscn"),
	"pink": preload("res://assets/models/jungle/vine/vine_curtain_large_pink.tscn"),
	"yellow": preload("res://assets/models/jungle/vine/vine_curtain_large_yellow.tscn"),
	"blue": preload("res://assets/models/jungle/vine/vine_curtain_large_blue.tscn"),
}
## Kích thước model vine_curtain_large (rộng × cao)
const CURTAIN_W := 2.6
const CURTAIN_H := 3.0

@export var width := 12.0
@export var height := 3.2
## Màu từng mành từ trái sang phải (lặp lại nếu thiếu): green / pink / yellow / blue
@export var flowers: PackedStringArray = PackedStringArray(["green", "pink", "green", "yellow", "green"])
@export_multiline var cut_text := "Dây leo đứt – lối đi đã mở!"

var is_cut := false
var is_on := false
var _strands: Array[Node3D] = []
var _shape: CollisionShape3D
var _area: Area3D


func _ready() -> void:
	add_to_group("tail_hittable")
	var wood := Vis.mat(Color(0.4, 0.27, 0.15))
	var half := width / 2.0
	for s in [-1.0, 1.0]:
		Vis.node(self, "Post%d" % int(s), Vis.cyl(0.22, 0.28, height + 0.4, 7), wood, Vector3(s * (half + 0.15), (height + 0.4) / 2.0, -0.15))
	Vis.node(self, "Beam", Vis.cyl(0.2, 0.2, width + 0.9, 7), wood, Vector3(0, height + 0.05, -0.15), Vector3(0, 0, PI / 2))
	# Mành dây leo: chia đều bề rộng, gối lên nhau một chút cho kín
	var n := maxi(int(ceil(width / (CURTAIN_W * 0.9))), 1)
	var step := width / n
	for i in n:
		var root := Node3D.new()
		root.name = "Strand%d" % i
		root.position = Vector3(-half + step * (i + 0.5), height - 0.05, 0.05 if i % 2 == 0 else -0.05)
		add_child(root)
		var color: String = flowers[i % flowers.size()] if flowers.size() > 0 else "green"
		var pck: PackedScene = VINE_SCENES.get(color, VINE_SCENES["green"])
		var v: Node3D = pck.instantiate()
		v.scale = Vector3(step / CURTAIN_W * 1.15, (height - 0.1) / CURTAIN_H, 1.0)
		root.add_child(v)
		_strands.append(root)
	# Va chạm: cao hơn tầm nhảy của Foxy
	_shape = Vis.shape(self, Vis.box_shape(Vector3(width, 5.0, 0.6)), Vector3(0, 2.5, 0))
	# Vùng chém: cả hai mặt, ngang tầm chém đứng
	_area = Area3D.new()
	_area.name = "HitArea"
	_area.collision_layer = 1
	_area.collision_mask = 0
	_area.monitoring = false
	add_child(_area)
	Vis.shape(_area, Vis.box_shape(Vector3(width, 2.4, 1.8)), Vector3(0, 1.3, 0))
	if SaveManager.is_cleared(self):
		is_cut = true
		is_on = true
		_shape.set_deferred("disabled", true)
		_area.set_deferred("monitorable", false)
		for s in _strands:
			s.visible = false
		cut.emit.call_deferred()


func on_tail_hit(from: Vector3, _from_echo: bool) -> void:
	if is_cut:
		return
	if not WeaponGate.check(self, &"Sword", from):
		return
	is_cut = true
	is_on = true
	Sfx.play_3d(&"object_cut", global_position, -0.5, 0.08)
	SaveManager.mark_cleared(self)
	_shape.set_deferred("disabled", true)
	_area.set_deferred("monitorable", false)
	var hx := to_local(from).x
	for s in _strands:
		var delay := absf(s.position.x - hx) * 0.04
		var t := create_tween()
		t.tween_interval(delay)
		# Giật nhẹ rồi đứt rơi xuống, co lại
		t.tween_property(s, "rotation:z", randf_range(-0.15, 0.15), 0.06)
		t.set_parallel()
		t.tween_property(s, "position:y", 0.6, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_property(s, "scale", Vector3(1.0, 0.06, 1.0), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.set_parallel(false)
		t.tween_callback(func() -> void: s.visible = false)
	get_tree().call_group("hud", "flash_message", cut_text, 2.0)
	cut.emit()


## Dùng cho InteractHighlight: còn chém được không
func can_highlight() -> bool:
	return not is_cut


## Dùng cho InteractHighlight: điểm gần Foxy nhất trên bức mành (mành rộng – đo từ tâm thì đứng ở mép không sáng)
func highlight_point(from: Vector3) -> Vector3:
	var l := to_local(from)
	return to_global(Vector3(clampf(l.x, -width / 2.0, width / 2.0), 1.0, 0.0))


## "Vũ khí là chìa khóa" (12/2026): chỉ Kiếm tác dụng – huy hiệu InteractHighlight hiện icon Kiếm, vũ khí khác nảy lại
func interact_weapon() -> StringName:
	return &"Sword"
