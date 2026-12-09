class_name RegionTravel
extends Node

## Chuyển giữa các màn của cùng một vùng (ví dụ map Rừng rậm → màn boss Elderroot) qua `RegionPortal`.
## Đường hai chiều: màn đang rời KHÔNG bị xóa – tách khỏi cây scene và giữ trong bộ nhớ (`_kept`, theo đường dẫn .tscn)
## → quay lại thì mọi thứ còn y nguyên. Đường một chiều (`one_way`, hốc Cổ thụ Mẹ): màn đang rời được giải phóng.
## `restart(level, scene)`: chết trong màn boss → màn tối → nạp mới `scene` (map rừng) từ đầu.
## Máu, nội tại, vũ khí đang cầm của Foxy được chép sang Foxy của màn tới (mỗi màn có node Player riêng);
## Hổ phách dùng biến tĩnh `AmberPickup.total` nên tự đồng bộ.
## Màn chuyển: màn đen mờ dần 0,35 s → đổi màn → hiện lại 0,4 s.

const FADE_OUT := 0.35
const FADE_IN := 0.4

static var _kept := {}
static var _chain := {}   # instance id các màn thuộc chuyến đi hiện tại
static var busy := false

var _from: Node
var _target_scene := ""
var _target_portal := ""
var _rect: ColorRect
var _one_way := false
var _restart := false


## Bắt đầu chuyến đi từ `portal` (nằm trong current_scene) tới cổng tên `target_portal` của `target_scene`
static func go(portal: Node, target_scene: String, target_portal: String, one_way := false) -> void:
	if busy or portal == null or not portal.is_inside_tree():
		return
	var tree := portal.get_tree()
	var from := tree.current_scene
	if from == null or not (from == portal or from.is_ancestor_of(portal)):
		return
	# màn hiện tại không thuộc chuỗi đang đi qua lại (vừa vào màn từ menu / chơi lại) → bỏ các màn cũ đang giữ
	if not _chain.has(from.get_instance_id()):
		clear_kept()
		_chain = {from.get_instance_id(): true}
	busy = true
	var t := RegionTravel.new()
	t.name = "RegionTravel"
	t._from = from
	t._target_scene = target_scene
	t._target_portal = target_portal
	t._one_way = one_way
	tree.root.add_child.call_deferred(t)


## Thua màn: màn tối → giải phóng `level` (current_scene) → nạp mới `scene` (trống = chính `level`) từ đầu
## (Foxy đầy máu ở SpawnPoint của màn đó)
static func restart(level: Node, scene := "") -> void:
	if busy or level == null or not level.is_inside_tree():
		return
	if scene == "":
		scene = level.scene_file_path
	if scene == "":
		return
	clear_kept()
	busy = true
	var t := RegionTravel.new()
	t.name = "RegionTravel"
	t._from = level
	t._target_scene = scene
	t._restart = true
	level.get_tree().root.add_child.call_deferred(t)


## Màn đã ghé (đang giữ trong bộ nhớ) – dùng cho test
static func kept_scene(path: String) -> Node:
	var n: Node = _kept.get(path)
	return n if is_instance_valid(n) else null


## Bỏ các màn đang giữ (gọi khi về menu / đổi vùng hẳn)
static func clear_kept() -> void:
	for k in _kept:
		var n: Node = _kept[k]
		if is_instance_valid(n) and not n.is_inside_tree():
			n.queue_free()
	_kept.clear()
	_chain.clear()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	_rect = ColorRect.new()
	_rect.color = Color(0.02, 0.04, 0.03, 0.0)
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_rect)
	_run()


func _run() -> void:
	var old_player := _player_of(_from)
	if old_player:
		old_player.set_physics_process(false)
		old_player.velocity = Vector3.ZERO
	var tw := create_tween()
	tw.tween_property(_rect, "color:a", 1.0, FADE_OUT)
	await tw.finished
	var state := _grab(old_player)
	if old_player:
		old_player.set_physics_process(true)
	var tree := get_tree()
	tree.root.remove_child(_from)
	if _one_way:
		clear_kept()   # không quay lại được nữa → bỏ cả các màn phụ đang giữ (hang động của map Núi)
	if _one_way or _restart:
		_chain.erase(_from.get_instance_id())
		_from.queue_free()
	elif _from.scene_file_path != "":
		# giữ màn cũ (tách khỏi cây – không chạy, không vẽ)
		_kept[_from.scene_file_path] = _from
	var to: Node = null if _restart else kept_scene(_target_scene)
	_kept.erase(_target_scene)
	if to == null:
		to = (load(_target_scene) as PackedScene).instantiate()
		_chain[to.get_instance_id()] = true
	tree.root.add_child(to)
	tree.current_scene = to
	# đặt Foxy trước cổng đích, chép trạng thái
	var pl := _player_of(to)
	var dest := to.find_child(_target_portal, true, false) as Node3D if _target_portal != "" else null
	if pl and _restart:
		var cam0 := pl.find_child("Camera3D", true, false) as Camera3D
		if cam0:
			cam0.make_current()
	elif pl:
		if dest and dest.has_method("arrive_transform"):
			var at: Transform3D = dest.call("arrive_transform")
			pl.global_position = at.origin
			if pl.has_method("face_direction"):
				pl.call("face_direction", at.basis.z, true)
		elif dest:
			# Marker3D (ví dụ SpawnPoint): đứng đúng chỗ, quay theo -Z của marker
			pl.global_position = dest.global_position
			if pl.has_method("face_direction"):
				pl.call("face_direction", -dest.global_basis.z, true)
		pl.velocity = Vector3.ZERO
		_apply(pl, state)
		var cam := pl.find_child("Camera3D", true, false) as Camera3D
		if cam:
			cam.make_current()
	if dest and dest.has_method("on_arrived"):
		dest.call("on_arrived")
	tree.call_group("hud", "add_amber", 0, AmberPickup.total)
	await tree.process_frame
	var tw2 := create_tween()
	tw2.tween_property(_rect, "color:a", 0.0, FADE_IN)
	await tw2.finished
	busy = false
	queue_free()


static func _player_of(level: Node) -> CharacterBody3D:
	if level == null:
		return null
	var p: Variant = level.get("player")
	if p is CharacterBody3D:
		return p
	return level.find_child("Player", false, false) as CharacterBody3D


static func _grab(p: Node) -> Dictionary:
	var d := {}
	if p == null:
		return d
	var h := p.get_node_or_null("Health")
	if h:
		d["hp"] = int(h.get("hp"))
	if p.has_method("get_passive"):
		d["passive"] = int(p.call("get_passive"))
	if "current_weapon" in p:
		d["weapon"] = p.get("current_weapon")
	return d


static func _apply(p: Node, d: Dictionary) -> void:
	var h := p.get_node_or_null("Health")
	if h and d.has("hp"):
		h.set("hp", clampi(int(d["hp"]), 1, int(h.get("max_hp"))))
		h.emit_signal("changed", h.get("hp"), h.get("max_hp"))
	if d.has("passive") and p.has_method("set_passive"):
		p.call("set_passive", d["passive"])
	if d.has("weapon") and p.has_method("switch_weapon") and p.get("current_weapon") != d["weapon"]:
		p.call("switch_weapon", d["weapon"])
