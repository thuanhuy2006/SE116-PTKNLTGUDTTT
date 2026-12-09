class_name HangingLog
extends Node3D

## Khúc gỗ treo trên giá (màn Rừng – dùng Kiếm): giá 2 cột + xà, khúc gỗ treo lơ lửng bằng dây,
## dây kéo chéo xuống buộc vào một cọc dưới đất. Chém cọc buộc dây (hoặc Lợn rừng đâm vào cột giá) → dây tuột,
## khúc gỗ rơi thẳng xuống, đè lên vật bên dưới (công tắc chỉ nhận vật nặng) và gây sát thương quái đứng dưới.
## Khúc gỗ là AnimatableBody3D trong group "switch_weight" (PressureSwitch heavy_only nhận được).
## Gốc node ở mặt đất ngay dưới khúc gỗ; xà chạy theo trục X cục bộ, cọc buộc dây ở phía −X.

signal dropped

const BARK := "res://assets/models/jungle/stump/stump_bark_material.tres"

@export var hang_height := 3.4
@export var log_length := 2.6
@export var log_radius := 0.38
## Cọc buộc dây cách cột giá trái (theo −X)
@export var stake_offset := 1.6
@export var crush_damage := 60.0
@export_multiline var drop_text := "Khúc gỗ rơi xuống!"

var is_dropped := false
var _log: AnimatableBody3D
var _rope: MeshInstance3D
var _anchor: MeshInstance3D
var _stake: StaticBody3D


func _ready() -> void:
	var wood := Vis.mat(Color(0.4, 0.27, 0.15))
	var rope := Vis.mat(Color(0.78, 0.68, 0.45))
	var half := log_length / 2.0 + 0.5
	# Giá: 2 cột (StaticBody – Lợn rừng đâm vào thì giá rung, dây tuột) + xà
	for s in [-1.0, 1.0]:
		var post := StaticBody3D.new()
		post.name = "Post%d" % int(s)
		post.position = Vector3(s * half, 0, 0)
		add_child(post)
		Vis.node(post, "Mesh", Vis.cyl(0.14, 0.18, hang_height + 0.9, 6), wood, Vector3(0, (hang_height + 0.9) / 2.0, 0), Vector3(0, 0, s * 0.06))
		Vis.shape(post, Vis.cyl_shape(0.2, hang_height + 0.9), Vector3(0, (hang_height + 0.9) / 2.0, 0))
	Vis.node(self, "Beam", Vis.cyl(0.13, 0.13, half * 2.0 + 0.4, 6), wood, Vector3(0, hang_height + 0.8, 0), Vector3(0, 0, PI / 2))
	# Khúc gỗ
	_log = AnimatableBody3D.new()
	_log.name = "Log"
	_log.sync_to_physics = false
	_log.position = Vector3(0, hang_height, 0)
	_log.add_to_group("switch_weight")
	add_child(_log)
	var bark := (load(BARK) as ShaderMaterial).duplicate() as ShaderMaterial
	bark.set_shader_parameter("uv_scale", Vector2(2.0, 1.0))
	Vis.node(_log, "Mesh", Vis.cyl(log_radius, log_radius * 1.05, log_length, 10), bark, Vector3.ZERO, Vector3(0, 0, PI / 2))
	var cap := Vis.mat(Color(0.78, 0.62, 0.4))
	for s in [-1.0, 1.0]:
		Vis.node(_log, "Cap%d" % int(s), Vis.cyl(log_radius * 0.9, log_radius * 0.9, 0.04, 10), cap, Vector3(s * log_length / 2.0, 0, 0), Vector3(0, 0, PI / 2))
	Vis.shape(_log, Vis.cyl_shape(log_radius, log_length), Vector3.ZERO, Vector3(0, 0, PI / 2))
	# Dây treo: từ xà xuống giữa khúc gỗ; dây neo: từ đầu xà chéo xuống cọc
	_rope = Vis.node(self, "Rope", Vis.cyl(0.035, 0.035, 0.8, 4), rope, Vector3(0, hang_height + 0.4, 0))
	var a := Vector3(-half, hang_height + 0.8, 0)
	var b := Vector3(-(half + stake_offset), 0.7, 0)
	_anchor = _rope_between(a, b, rope)
	# Cọc buộc dây (chém được)
	_stake = StaticBody3D.new()
	_stake.name = "Stake"
	_stake.position = Vector3(b.x, 0, 0)
	add_child(_stake)
	Vis.node(_stake, "Mesh", Vis.cyl(0.08, 0.13, 0.9, 6), wood, Vector3(0, 0.45, 0))
	Vis.node(_stake, "Knot", Vis.sphere(0.13), rope, Vector3(0, 0.7, 0))
	Vis.shape(_stake, Vis.box_shape(Vector3(0.6, 1.4, 0.6)), Vector3(0, 0.7, 0))
	_stake.set_script(load("res://components/puzzle/hanging_log_stake.gd"))
	_stake.set("log_node", self)
	_stake.add_to_group("tail_hittable")
	if SaveManager.is_cleared(self):
		is_dropped = true
		_anchor.visible = false
		_rope.visible = false
		_log.position.y = log_radius
		dropped.emit.call_deferred()


func _rope_between(a: Vector3, b: Vector3, m: Material) -> MeshInstance3D:
	var d := b - a
	var mi := Vis.node(self, "Anchor", Vis.cyl(0.03, 0.03, d.length(), 4), m, (a + b) / 2.0)
	mi.basis = Basis(Quaternion(Vector3.UP, d.normalized()))
	return mi


## Lợn rừng đâm vào cột giá
func on_boar_crash(_boar: Node) -> void:
	release()


func release() -> void:
	if is_dropped:
		return
	is_dropped = true
	SaveManager.mark_cleared(self)
	_anchor.visible = false
	_rope.visible = false
	var t := create_tween()
	t.tween_property(_log, "position:y", log_radius, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(_on_land)
	t.tween_property(_log, "position:y", log_radius + 0.25, 0.1).set_ease(Tween.EASE_OUT)
	t.tween_property(_log, "position:y", log_radius, 0.12).set_ease(Tween.EASE_IN)


func _on_land() -> void:
	# Đè quái đứng dưới
	for e in get_tree().get_nodes_in_group("enemy"):
		var n := e as Node3D
		if n and n.global_position.distance_to(_log.global_position) < log_length * 0.6 and n.has_method("trap_hit"):
			n.call("trap_hit", crush_damage, _log.global_position)
	for p in get_tree().get_nodes_in_group("player"):
		if p is Node3D and (p as Node3D).global_position.distance_to(_log.global_position) < 1.3:
			Vis.hurt_player(p, _log.global_position, 10)
	get_tree().call_group("hud", "flash_message", drop_text, 2.0)
	dropped.emit()

