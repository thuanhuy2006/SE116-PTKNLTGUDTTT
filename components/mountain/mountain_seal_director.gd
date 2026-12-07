class_name MountainSealDirector
extends Node3D

## Bộ điều phối 3 Ấn Ký map Núi. Nghe `latched` của cọc đại diện mỗi cụm (`seals[i]`) → thắp đĩa i trên vách
## phong ấn của Cổng Đại Lò Rèn (`forge_gate.set_seal_lit`) và mở thứ ấn đó khóa (`reveals[i]`: Ấn 1 cổng đá lên
## Mỏ 1, Ấn 2 trụ bazan trồi; Ấn 3 không mở gì riêng). Đủ 3 ấn (bất kể thứ tự) → vách phong ấn hạ xuống đất,
## Cổng Đại Lò Rèn mở. Ấn 3 thắp sớm → chỉ thắp đĩa + nhắc `locked_hint`.
## Cắt cảnh (khi Foxy có `camera_focus_enabled` true – như `SealFace._run_queue`): cả màn dừng, camera riêng
## cắt cứng: Cảnh 1 trước cổng (đĩa sáng) → Cảnh 2 chỗ vừa mở (Ấn 1, 2) → Cảnh 3 quay lại cổng (khi đủ 3 ấn: vách
## hạ, cửa mở) → trả camera, Foxy bất tử thêm 0,8 s. Nhiều cụm khóa gần nhau thì chiếu lần lượt (hàng đợi),
## không chồng nhau. Autotest (`camera_focus_enabled` false): áp ngay, không dừng game.
## Vào lại màn: cọc đã khóa (SaveManager) → áp trạng thái tức thì, không cắt cảnh.

signal seal_done(index: int)

## Nạp script trực tiếp (không dùng tên lớp toàn cục) để chạy được cả khi autotest `--script`
## với bộ đệm lớp toàn cục chưa có các lớp mới.
const ForgeGateScript := preload("res://entities/objects/mountain/mountain_forge_gate.gd")

const HUD_SEAL := "Ấn Ký %d / 3 đã thắp sáng!"
const HUD_REVEAL: Array[String] = [
	"Cổng đá lên Mỏ 1 đã mở!",
	"Trụ bazan đã trồi lên khỏi sông dung nham!",
	"Phong ấn vỡ – Cổng Đại Lò Rèn đã mở!",
]
## Foxy bất tử thêm sau cắt cảnh (giây)
const AFTER_INVULN := 0.8

## Cọc đại diện của 3 cụm (mỗi cụm 1 cọc)
@export var seals: Array[NodePath] = []
## 2 node có `reveal(instant)`: [thứ Ấn 1 mở, thứ Ấn 2 mở]. Ấn 3 không có (cổng mở khi đủ 3 ấn).
@export var reveals: Array[NodePath] = []
@export var forge_gate: NodePath
## Thời gian giữ mỗi cảnh (giây)
@export var cut_hold := 1.4
## Camera cảnh cổng: lệch theo hướng cổng (mặt trước +Z cục bộ của cổng)
@export var gate_cam_offset := Vector3(0, 8.5, 18.0)
@export var reveal_cam_offset := Vector3(0, 9.0, 12.5)

var done: Array[bool] = [false, false, false]
## Đang xử lý hàng đợi ấn (kể cả lúc chiếu cắt cảnh)
var playing := false

var _queue: Array[int] = []
var _queued: Array[bool] = [false, false, false]
var _cam: Camera3D
## Camera đang dùng trước cắt cảnh (trả lại khi xong)
var _prev_cam: Camera3D
## Đang chiếu cắt cảnh (cây phải luôn dừng)
var _cutting := false
## Node bị đặt tạm `PROCESS_MODE_ALWAYS` → chế độ cũ
var _modes := {}
## Node đích đã tìm (theo NodePath) – dùng được cả khi director đang ở ngoài cây
var _refs := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Engine.is_editor_hint():
		return
	for i in mini(seals.size(), 3):
		var s := get_node_or_null(seals[i])
		if s != null and s.has_signal("latched"):
			s.connect("latched", _on_latched.bind(i))
	# nhớ sẵn node đích lúc còn trong cây (áp tức thì khi bị gỡ khỏi cây giữa cắt cảnh)
	_gate()
	for i in 2:
		_reveal_node(i)
	# chờ 1 khung: cọc / cổng đã `_ready` (cọc tự khôi phục trạng thái khóa từ SaveManager)
	await get_tree().process_frame
	_restore()


func _process(_delta: float) -> void:
	# Bên khác (túi đồ đóng…) bỏ dừng giữa cắt cảnh → dừng lại
	if _cutting and not get_tree().paused:
		get_tree().paused = true


func done_count() -> int:
	return done.count(true)


## Cọc đã khóa từ trước (SaveManager khôi phục, không phát `latched`) → áp tức thì.
func _restore() -> void:
	if not is_inside_tree():
		return
	for i in mini(seals.size(), 3):
		if done[i] or _queued[i]:
			continue
		var s := get_node_or_null(seals[i])
		if s == null or not bool(s.get("is_latched")):
			continue
		_apply_instant(i)


## Áp tức thì kết quả của ấn i (thắp đĩa, mở thứ ấn đó khóa; đủ 3 ấn → vách chìm, cổng mở).
## Các hàm đích đều bỏ qua lệnh lặp – gọi lại sau một lần chạy hiệu ứng dở dang thì chỉ chốt trạng thái cuối.
func _apply_instant(i: int) -> void:
	done[i] = true
	_queued[i] = false
	var g := _gate()
	if g != null:
		g.set_seal_lit(i, true)
	var r := _seal_reveal(i)
	if r != null:
		r.call("reveal", true)
	if done_count() >= 3 and g != null:
		g.reveal(true)


## Cắt cảnh bị cắt ngang: director rời cây, hoặc vào lại cây nhưng `_exit_tree` đã kết thúc cắt cảnh.
func _aborted(cut: bool) -> bool:
	return not is_inside_tree() or (cut and not _cutting)


func _on_latched(i: int) -> void:
	if i < 0 or i >= 3 or done[i] or _queued[i]:
		return
	_queued[i] = true
	_queue.append(i)
	if not playing:
		playing = true
		# chờ cả cụm khóa xong (các cọc bạn khóa sau cọc đại diện) rồi mới chiếu
		_run_queue.call_deferred()


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


## Chiếu lần lượt các ấn đang chờ (như `SealFace._run_queue`)
func _run_queue() -> void:
	if not is_inside_tree():
		# rời cây trước khi kịp chiếu: vẫn áp kết quả các ấn đang chờ
		while not _queue.is_empty():
			_apply_instant(_queue.pop_front())
		playing = false
		return
	var p := _player()
	var cut := p != null and (not ("camera_focus_enabled" in p) or bool(p.get("camera_focus_enabled")))
	if cut:
		_cutting = true
		_prev_cam = get_viewport().get_camera_3d()
		get_tree().paused = true
		_ensure_cam()
		# HUD vẫn chạy trong lúc màn dừng (dòng thông báo hiện / tắt đúng giờ)
		for h in get_tree().get_nodes_in_group("hud"):
			# HudHost (group "hud") + GameHud nó điều khiển (dòng thông báo hiện trên GameHud)
			for n: Variant in [h, h.get("hud") if "hud" in h else null]:
				if n is Node:
					_set_always(n as Node)
	while not _queue.is_empty():
		var i: int = _queue.pop_front()
		await _play_one(i, cut)
		if _aborted(cut):
			# bị gỡ khỏi cây giữa chừng (`_exit_tree` đã dọn cắt cảnh): ấn đang chiếu và các ấn còn chờ
			# vẫn phải có hiệu lực → áp tức thì, không chiếu nữa
			_apply_instant(i)
			while not _queue.is_empty():
				_apply_instant(_queue.pop_front())
			playing = false
			return
		_queued[i] = false
	if cut:
		_end_cut()
		if is_instance_valid(p):
			var hp := p.get_node_or_null("Health")
			if hp != null and "_invuln" in hp:
				hp.set("_invuln", maxf(float(hp.get("_invuln")), AFTER_INVULN))
	playing = false


## Trả camera trước đó, khôi phục process_mode, bỏ dừng.
func _end_cut() -> void:
	if not _cutting:
		return
	_cutting = false
	if _cam != null:
		_cam.current = false
	if _prev_cam != null and is_instance_valid(_prev_cam) and _prev_cam.is_inside_tree():
		_prev_cam.make_current()
	_prev_cam = null
	_restore_modes()
	if is_inside_tree():
		get_tree().paused = false


func _exit_tree() -> void:
	# Gỡ khỏi cây giữa cắt cảnh (đổi màn…) → không để màn bị dừng / kẹt camera
	if _cutting:
		_end_cut()
		get_tree().paused = false


## Ấn thứ i: thắp đĩa i trên vách → mở thứ ấn đó khóa (Ấn 1, 2). Ấn thứ ba hoàn thành (bất kể chỉ số) →
## vách hạ, Cổng Đại Lò Rèn mở – giống đường khôi phục.
func _play_one(i: int, cut: bool) -> void:
	done[i] = true
	var final := done_count() >= 3
	var r := _seal_reveal(i)
	var g := _gate()
	if not cut:
		if g != null:
			g.set_seal_lit(i, false)
		_announce_seal(i, final)
		if r != null:
			r.call("reveal", false)
			_announce_reveal(i)
		if final:
			if g != null:
				g.reveal(false)
			_announce_reveal(2)
		seal_done.emit(i)
		return
	# Cảnh 1: trước Cổng Đại Lò Rèn – đĩa i sáng
	if g != null:
		_set_always(g)
		_shot_gate(g)
		g.set_seal_lit(i, false)
	_announce_seal(i, final)
	await get_tree().create_timer(cut_hold, true).timeout
	if _aborted(cut):
		return
	# Cảnh 2: thứ vừa mở (Ấn 1, 2)
	if r != null and is_instance_valid(r):
		_set_always(r)
		var rp := _focus_of(r)
		_cam.look_at_from_position(rp + reveal_cam_offset, rp, Vector3.UP)
		if _cutting:
			_cam.make_current()
		r.call("reveal", false)
		_announce_reveal(i)
		var hold := cut_hold + 0.6
		if r.has_method("reveal_duration"):
			hold = maxf(hold, float(r.call("reveal_duration")) + 0.3)
		await get_tree().create_timer(hold, true).timeout
		if _aborted(cut):
			return
	# Cảnh 3: đủ 3 ấn → quay lại cổng: vách hạ, cửa mở
	if final and g != null and is_instance_valid(g):
		_shot_gate(g)
		g.reveal(false)
		_announce_reveal(2)
		await get_tree().create_timer(g.reveal_duration() + 0.3, true).timeout
		if _aborted(cut):
			return
	seal_done.emit(i)


## Đặt camera cắt cảnh trước cổng (`gate_cam_offset` theo hướng cổng), nhìn vào vách phong ấn.
func _shot_gate(g: ForgeGateScript) -> void:
	var rot := g.global_transform.basis.orthonormalized()
	var look := g.to_global(Vector3(0.0, 4.4, g.slab_offset.z))
	_cam.look_at_from_position(g.global_position + rot * gate_cam_offset, look, Vector3.UP)
	if _cutting:
		_cam.make_current()


## HUD lúc đĩa sáng: đếm ấn; Ấn 3 thắp khi chưa đủ → nhắc cần đủ 3 ấn.
func _announce_seal(i: int, final: bool) -> void:
	get_tree().call_group("hud", "flash_message", HUD_SEAL % done_count(), 2.2)
	if i == 2 and not final:
		var g := _gate()
		if g != null and g.locked_hint != "":
			get_tree().call_group("hud", "flash_message", g.locked_hint, 2.6)


## HUD lúc thứ k mở (0: cổng Mỏ 1, 1: trụ bazan, 2: Cổng Đại Lò Rèn).
func _announce_reveal(k: int) -> void:
	get_tree().call_group("hud", "flash_message", HUD_REVEAL[k], 2.6)


func _ensure_cam() -> void:
	if _cam != null:
		return
	# Tạo lúc cắt cảnh đầu tiên: camera thêm vào cây khi chưa có camera nào sẽ tự thành camera chính
	_cam = Camera3D.new()
	_cam.name = "SealCutCamera"
	_cam.fov = 45.0
	add_child(_cam)


func _set_always(n: Node) -> void:
	if not _modes.has(n):
		_modes[n] = n.process_mode
	n.process_mode = Node.PROCESS_MODE_ALWAYS


func _restore_modes() -> void:
	for n: Variant in _modes:
		if is_instance_valid(n):
			(n as Node).process_mode = _modes[n]
	_modes.clear()


## Tìm node theo NodePath, nhớ lại để vẫn dùng được khi director ở ngoài cây.
func _resolve(path: NodePath) -> Node:
	if path.is_empty():
		return null
	var key := String(path)
	var cached: Variant = _refs.get(key)
	if cached != null and is_instance_valid(cached):
		return cached as Node
	if path.is_absolute() and not is_inside_tree():
		return null
	var n := get_node_or_null(path)
	if n != null:
		_refs[key] = n
	return n


func _gate() -> ForgeGateScript:
	return _resolve(forge_gate) as ForgeGateScript


func _reveal_node(i: int) -> Node3D:
	if i < 0 or i >= reveals.size():
		return null
	var n := _resolve(reveals[i]) as Node3D
	return n if n != null and n.has_method("reveal") else null


## Thứ ấn i mở riêng: Ấn 1, 2 = `reveals[0..1]`; Ấn 3 không có (Cổng Đại Lò Rèn mở khi đủ 3 ấn).
func _seal_reveal(i: int) -> Node3D:
	return _reveal_node(i) if i < 2 else null


func _focus_of(n: Node3D) -> Vector3:
	return n.call("focus_point") if n.has_method("focus_point") else n.global_position
