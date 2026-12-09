@tool
class_name EnemyHazard
extends Node3D

## Bẫy môi trường cho quái (12/2026): quái bị vũ khí ĐẨY / HẤT văng (Quạt đẩy, Búa hất, Súng cường hóa, đập vách nảy…)
## vào trong `radius` m → mất `damage` máu (đi qua thưởng cơ chế của quái) + choáng `stun` s. Quái tự đi vào thì không
## sao (ForestEnemy._check_hazards chỉ gọi lúc đang bị đẩy / đang bay). Mỗi con chỉ dính 1 lần mỗi `cooldown` s.
## `style`: 0 bụi gai (Rừng), 1 cụm xương rồng (Sa mạc), 2 cọc nhọn gỗ (Đầm lầy). `hurt_player` = Foxy chạm cũng bị
## (mất `player_damage`, đẩy ra) – mặc định tắt.

@export var radius := 1.1:
	set(v):
		radius = v
		if is_inside_tree():
			_rebuild()
@export var damage := 35.0
@export var stun := 1.6
@export var cooldown := 1.0
@export_range(0, 2) var style := 0:
	set(v):
		style = v
		if is_inside_tree():
			_rebuild()
@export var hurt_player := false
@export var player_damage := 8

var _cd := {}
var _root: Node3D
var _player_cd := 0.0


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	add_to_group("enemy_hazard")


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_player_cd = maxf(_player_cd - delta, 0.0)
	if hurt_player and _player_cd <= 0.0:
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p != null and _flat_dist(p.global_position) < radius * 0.8 and absf(p.global_position.y - global_position.y) < 1.5:
			var h := p.get_node_or_null("Health")
			if h != null and h.has_method("damage"):
				h.call("damage", player_damage, global_position)
				_player_cd = 1.0


func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


## ForestEnemy._check_hazards gọi mỗi khung lúc quái đang bị đẩy / bay
func touch_enemy(e: Node3D) -> bool:
	if e == null or not is_instance_valid(e) or not e.is_inside_tree():
		return false
	var er := float(e.call("scaled_radius")) if e.has_method("scaled_radius") else 0.4
	if _flat_dist(e.global_position) > radius + er or absf(e.global_position.y - global_position.y) > 2.0:
		return false
	var now := Time.get_ticks_msec()
	var id := e.get_instance_id()
	if now - int(_cd.get(id, -100000)) < int(cooldown * 1000.0):
		return false
	_cd[id] = now
	var dir := e.global_position - global_position
	dir.y = 0.0
	if e.has_method("take_hit"):
		e.call("take_hit", damage, dir)
	if e.has_method("is_dead") and not bool(e.call("is_dead")) and e.has_method("_react_stun"):
		e.call("_react_stun", stun)
	if e.has_method("float_text"):
		e.call("float_text", "DÍNH BẪY!", Color(1.0, 0.45, 0.3), e.global_position + Vector3.UP * 1.8)
	_shake_fx()
	Sfx.play_3d(&"hit_enemy", global_position, 2.0, 0.08, 0.8)
	return true


func _shake_fx() -> void:
	if _root == null:
		return
	var tw := create_tween()
	tw.tween_property(_root, "scale", Vector3(1.15, 0.85, 1.15), 0.06)
	tw.tween_property(_root, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK)


func _rebuild() -> void:
	if _root != null:
		_root.queue_free()
	_root = Node3D.new()
	_root.name = "Look"
	add_child(_root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + style
	var cols := [Color(0.22, 0.36, 0.16), Color(0.35, 0.55, 0.3), Color(0.42, 0.3, 0.18)]
	var tip := [Color(0.75, 0.2, 0.2), Color(0.95, 0.85, 0.6), Color(0.85, 0.78, 0.6)]
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = cols[style]
	base_mat.roughness = 0.9
	var tip_mat := StandardMaterial3D.new()
	tip_mat.albedo_color = tip[style]
	# nền
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = radius * 0.9
	bm.bottom_radius = radius
	bm.height = 0.25
	base.mesh = bm
	base.material_override = base_mat
	base.position.y = 0.12
	_root.add_child(base)
	# gai / xương rồng / cọc
	var n := 7 if style != 1 else 4
	for i in n:
		var a := TAU * i / n + rng.randf_range(-0.3, 0.3)
		var r := radius * rng.randf_range(0.25, 0.75)
		var h := rng.randf_range(0.7, 1.2) * (1.4 if style == 1 else 1.0)
		var m := MeshInstance3D.new()
		if style == 1:
			var c := CapsuleMesh.new()
			c.radius = 0.16
			c.height = h
			m.mesh = c
			m.material_override = base_mat
			m.position = Vector3(cos(a) * r, h * 0.5 + 0.1, sin(a) * r)
		else:
			var c2 := CylinderMesh.new()
			c2.top_radius = 0.0
			c2.bottom_radius = 0.09 if style == 0 else 0.12
			c2.height = h
			c2.radial_segments = 6
			m.mesh = c2
			m.material_override = tip_mat if style == 0 else base_mat
			m.position = Vector3(cos(a) * r, h * 0.5 + 0.15, sin(a) * r)
			m.rotation = Vector3(rng.randf_range(-0.35, 0.35), 0.0, rng.randf_range(-0.35, 0.35))
		_root.add_child(m)
		if style == 1:
			# gai trắng nhỏ trên xương rồng
			for j in 3:
				var sp := MeshInstance3D.new()
				var sc := CylinderMesh.new()
				sc.top_radius = 0.0
				sc.bottom_radius = 0.03
				sc.height = 0.18
				sp.mesh = sc
				sp.material_override = tip_mat
				sp.position = m.position + Vector3(cos(a + j) * 0.17, (j - 1) * h * 0.25, sin(a + j) * 0.17)
				sp.rotation = Vector3(0, 0, PI * 0.5)
				sp.rotation.y = a + j
				_root.add_child(sp)
