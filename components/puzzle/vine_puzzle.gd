class_name VinePuzzle
extends Node3D

## Câu đố cọc dây leo hoa: chém đứt dây leo của các cọc `posts` (FlowerVinePost) theo đúng thứ tự.
## Chém sai thứ tự → sau `regrow_delay` giây mọi dây đã đứt mọc lại, làm lại từ đầu.
## Đứt đủ theo thứ tự → `is_on = true` mãi (dùng làm nguồn cho RootGate), phát `solved`.

signal solved

@export var posts: Array[NodePath] = []
@export var regrow_delay := 0.8
@export_multiline var wrong_text := "Sai thứ tự – dây leo mọc lại! Xem thứ tự bụi hoa."

var is_on := false
var _progress := 0
var _posts: Array[FlowerVinePost] = []


func _ready() -> void:
	for p in posts:
		var n := get_node(p) as FlowerVinePost
		_posts.append(n)
		n.cut.connect(_on_cut)
	if SaveManager.is_cleared(self):
		is_on = true
		_progress = _posts.size()
		_restore_solved_posts.call_deferred()
		solved.emit.call_deferred()


func _restore_solved_posts() -> void:
	for x in _posts:
		if x != null:
			x.is_cut = true
			if x._vine_root != null:
				x._vine_root.visible = false


func _on_cut(post: FlowerVinePost) -> void:
	if is_on:
		return
	if _posts.find(post) == _progress:
		_progress += 1
		if _progress == _posts.size():
			is_on = true
			SaveManager.mark_cleared(self)
			get_tree().call_group("hud", "flash_message", "Dây leo đứt hết – lối đi đã mở!", 2.5)
			solved.emit()
		return
	_progress = 0
	get_tree().call_group("hud", "flash_message", wrong_text, 2.0)
	var t := create_tween()
	t.tween_interval(regrow_delay)
	t.tween_callback(func() -> void:
		for x in _posts:
			x.regrow())
