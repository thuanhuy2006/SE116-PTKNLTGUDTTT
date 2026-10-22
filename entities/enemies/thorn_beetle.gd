class_name ThornBeetle
extends AnimatableBody3D

## Bọ giáp gai: bò qua lại giữa hai điểm. Chạm Foxy: mất 1 máu. Chạm Echo: Echo biến mất.
## Quật đuôi trúng: bọ lật ngửa `flip_time` giây, đứng yên, vô hại – Foxy có thể đứng lên làm bậc.
## Đòn của Echo cũng lật được bọ (lật không phải sát thương).
## Hình: sprite 2D pixel art (Sprite3D billboard) giống Foxy – sheet 4 cột (xuống / ngang / lên / trống)
## × 6 hàng (0–3 bò, 4–5 lật ngửa). Cột ngang vẽ quay phải, quay trái thì lật flip_h.

const SHEET := preload("res://assets/sprites/enemies/thorn_beetle/thorn_beetle_sheet.png")
const WALK_FPS := 8.0
const FLIP_FPS := 6.0

@export var point_a := Vector3.ZERO
@export var point_b := Vector3.ZERO
@export var speed := 2.5
@export var flip_time := 3.0

var _to_b := true
var _flip := 0.0
var _hit_cd := 0.0
var _vis: Node3D
var _sprite: Sprite3D
var _col := 1
var _face_left := false
var _anim := 0.0


func _ready() -> void:
	add_to_group("tail_hittable")
	add_to_group("enemy")
	_vis = get_node_or_null("Visual")
	_build_sprite()
	if point_a == point_b:
		point_a = global_position
		point_b = global_position
	sync_to_physics = true


func _physics_process(delta: float) -> void:
	_hit_cd = maxf(_hit_cd - delta, 0.0)
	_anim += delta
	if _flip > 0.0:
		_flip -= delta
		_set_frame(4 + int(_anim * FLIP_FPS) % 2)
		return
	_set_frame(int(_anim * WALK_FPS) % 4)
	var target := point_b if _to_b else point_a
	var to := target - global_position
	to.y = 0.0
	if to.length() < 0.1:
		_to_b = not _to_b
	else:
		global_position += to.normalized() * minf(speed * delta, to.length())
		# chọn cột theo hướng bò (camera nhìn từ phía nam)
		if absf(to.x) >= absf(to.z):
			_col = 1
			_face_left = to.x < 0.0
		else:
			_col = 0 if to.z > 0.0 else 2
			_face_left = false
	_check_touch()


func _check_touch() -> void:
	if _hit_cd > 0.0:
		return
	for e in get_tree().get_nodes_in_group("echo"):
		if _close(e.global_position):
			e.hit()
			_hit_cd = 0.6
			return
	for p in get_tree().get_nodes_in_group("player"):
		if _close(p.global_position):
			Vis.hurt_player(p, global_position)
			_hit_cd = 0.6


func _close(p: Vector3) -> bool:
	var d := p - global_position
	return Vector2(d.x, d.z).length() < 1.15 and d.y > -1.8 and d.y < 0.9


func _build_sprite() -> void:
	if _vis == null:
		_vis = Node3D.new()
		_vis.name = "Visual"
		add_child(_vis)
	# bản cũ dựng bọ bằng khối 3D: bỏ đi, thay bằng sprite
	for c in _vis.get_children():
		if c is MeshInstance3D:
			c.queue_free()
	_vis.position = Vector3.ZERO
	_vis.rotation = Vector3.ZERO
	_sprite = Sprite3D.new()
	_sprite.name = "Sprite3D"
	_sprite.texture = SHEET
	_sprite.hframes = 4
	_sprite.vframes = 6
	_sprite.pixel_size = 0.0625
	_sprite.offset = Vector2(0, 22)          # chân ở hàng 53 của ô, giống Foxy
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.shaded = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_vis.add_child(_sprite)
	_set_frame(0)


func _set_frame(row: int) -> void:
	if _sprite == null:
		return
	_sprite.frame = row * 4 + (1 if row >= 4 else _col)
	_sprite.flip_h = _face_left and row < 4


func is_flipped() -> bool:
	return _flip > 0.0


func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	_flip = flip_time


static func make(n: String, a: Vector3, b: Vector3) -> ThornBeetle:
	var t := ThornBeetle.new()
	t.name = n
	t.position = a
	t.point_a = a
	t.point_b = b
	t.collision_layer = 4
	t.collision_mask = 0
	Vis.shape(t, Vis.box_shape(Vector3(1.4, 0.8, 1.4)), Vector3(0, 0.4, 0))
	var v := Node3D.new()
	v.name = "Visual"   # sprite được tạo lúc chạy (_build_sprite)
	t.add_child(v)
	return t
