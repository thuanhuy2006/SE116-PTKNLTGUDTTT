@tool
class_name SwampBloatDrifter
extends ForestEnemy

## Túi Độc Trôi (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Nhỏ · Bom bay. Bọng thịt căng phồng lơ lửng, chùm
## xúc tu nhãn cầu lủng lẳng bên dưới, trôi lừ đừ về phía Foxy. Tới gần: phồng to (vòng đỏ `blast_radius`) rồi TỰ NỔ.
## KHẮC KIẾM + QUẠT (map Đầm lầy → cần Súng): chọc thủng bọng ở đâu nó cũng nổ sau `fuse` giây – vòng nổ to hơn tầm
## với của Kiếm / Quạt, chém xong phải lướt ra kịp, không thì ăn trọn vụ nổ + vũng độc. Bắn Súng từ xa là cách sạch
## nhất. Vụ nổ cũng làm mất máu quái khác đứng gần (`blast_enemy_damage`) – bắn nổ giữa bầy là có lời.

@export var blast_radius := 3.0
@export var blast_damage := 15
@export var blast_enemy_damage := 20.0
@export var fuse := 0.55
## Nâng thêm model (model vốn đã lơ lửng – 0 = giữ nguyên)
@export var hover := 0.0

const BILE := Color(0.62, 0.85, 0.3)

var _popped := false


func _init() -> void:
	display_name = "Túi Độc Trôi"
	model_path = "res://assets/models/enemies/swamp/bloat_drifter/bloat_drifter.glb"
	size_class = SizeClass.SMALL
	max_hp = 20.0
	damage = 15
	move_speed = 2.0
	turn_speed = 3.0
	attack_range = 1.8
	windup_time = 1.0
	recover_time = 0.5
	detect_radius = 10.0
	leash_radius = 15.0
	patrol_radius = 2.5
	knockback_strength = 7.0
	interruptible = false
	heal_drop_chance = 0.0
	eye_glare = 0.3        # chùm nhãn cầu lủng lẳng sát đất – quầng sáng to dễ nhầm với vòng báo đòn


func body_radius() -> float:
	return 0.5

func body_height() -> float:
	return 1.2


func attack_anim_time() -> float:
	return 0.2


func _ready() -> void:
	super()
	if not Engine.is_editor_hint() and hover > 0.0:
		model_offset.y += hover / maxf(total_scale(), 0.01)
		if model:
			model.position.y = model_offset.y
		refresh_hurt_height()


func hurt_offset_y() -> float:
	return hover


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.55, 0.42, 0.5), Vector3(0, 1.4, 0), Vector3.ONE * 1.0)
	add_part(sphere(0.5), BILE, Vector3(0, 1.4, 0.35), Vector3.ONE * 0.3, Vector3.ZERO, null, 1.2)
	add_part(cone(0.12, 0.9, 5), Color(0.45, 0.3, 0.38), Vector3(0, 0.7, 0), Vector3.ONE, Vector3(PI, 0, 0))


func _windup_start() -> void:
	super()
	_ring.visible = true


func _windup_update(delta: float) -> void:
	super(delta)
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	var r := scaled_blast()
	_ring.visible = true
	_ring.scale = Vector3(r, 0.05, r) * (0.35 + 0.65 * k)
	velocity.x = 0.0
	velocity.z = 0.0
	visual.scale = Vector3.ONE * total_scale() * (1.0 + 0.35 * k + 0.05 * sin(_state_time * 40.0))


func scaled_blast() -> float:
	return blast_radius + maxf(total_scale() - 1.0, 0.0) * body_radius()


func _attack_start() -> void:
	super()
	# tự nổ: chết luôn, không rơi đồ, nổ gần như ngay
	drops_material = false
	_pop(0.05)
	hp = 0.0
	_die(Vector3.ZERO)


func _attack_update(_delta: float) -> Vector3:
	return Vector3.ZERO


func _die(hit_dir: Vector3) -> void:
	_pop(fuse)
	super(hit_dir)


func _purify(_hit_dir: Vector3) -> void:
	# bọng phồng to rồi tan biến (vụ nổ do BloatBlast lo)
	var tw := create_tween()
	tw.tween_property(visual, "scale", Vector3.ONE * total_scale() * 1.5, maxf(fuse - 0.05, 0.05))
	tw.tween_property(visual, "scale", Vector3.ZERO, 0.06)
	tw.tween_callback(func() -> void:
		purified.emit(self)
		queue_free())


func _pop(delay: float) -> void:
	if _popped or not is_inside_tree():
		return
	_popped = true
	var b := BloatBlast.new()
	b.name = "BloatBlast"
	b.owner_enemy = self
	b.radius = scaled_blast()
	b.damage = blast_damage
	b.enemy_damage = blast_enemy_damage
	b.fuse = delay
	var parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
	parent.add_child(b)
	b.global_position = global_position + Vector3.UP * 0.05


## Vụ nổ bọng độc: vòng đỏ co lại trong `fuse` giây → nổ, Foxy trong `radius` mất máu, quái khác mất `enemy_damage`,
## để lại vũng độc. Tách khỏi quái (quái chết / bị xóa vẫn nổ).
class BloatBlast:
	extends Node3D

	var owner_enemy: Node
	var radius := 3.0
	var damage := 15
	var enemy_damage := 20.0
	var fuse := 0.55
	var _t := 0.0
	var _ring: MeshInstance3D
	var _mat: StandardMaterial3D
	var _done := false

	func _ready() -> void:
		_ring = MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.9
		t.outer_radius = 1.0
		t.rings = 28
		t.ring_segments = 4
		_ring.mesh = t
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.albedo_color = Color(1, 0.2, 0.1, 0.75)
		_ring.material_override = _mat
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring.scale = Vector3(radius, 0.4, radius)
		add_child(_ring)

	func _physics_process(delta: float) -> void:
		if _done:
			return
		_t += delta
		_mat.albedo_color.a = 0.5 + 0.4 * sin(_t * 40.0)
		if _t >= fuse:
			_explode()

	func _explode() -> void:
		_done = true
		var c := global_position
		for p in get_tree().get_nodes_in_group("player"):
			var pn := p as Node3D
			if pn == null:
				continue
			var d := pn.global_position - c
			if absf(d.y) > 2.2 or Vector2(d.x, d.z).length() > radius:
				continue
			var dir := Vector3(d.x, 0, d.z)
			dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
			var ha := pn.get_node_or_null("HurtArea3D")
			if ha and ha.has_method("take_damage"):
				ha.take_damage(dir, float(damage))
			else:
				var h := pn.get_node_or_null("Health")
				if h:
					h.damage(damage, c)
		for e in get_tree().get_nodes_in_group("enemy"):
			var en := e as ForestEnemy
			if en == null or en == owner_enemy or not en.active or en.is_dead():
				continue
			var d := en.global_position - c
			if absf(d.y) < 2.2 and Vector2(d.x, d.z).length() <= radius:
				en.take_hit(enemy_damage, Vector3(d.x, 0, d.z))
		Sfx.play_3d(&"armor_break", c, 0.0, 0.1)
		DesertAshAdder.PoisonPuddle.spawn(get_parent(), c, 5)
		# chớp nổ + mảnh văng
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.7, 0.95, 0.35, 0.7)
		var ball := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		ball.mesh = sm
		ball.material_override = m
		ball.position.y = 0.8
		ball.scale = Vector3.ONE * 0.4
		add_child(ball)
		_ring.visible = false
		var tw := create_tween().set_parallel()
		tw.tween_property(ball, "scale", Vector3.ONE * radius * 0.9, 0.22).set_ease(Tween.EASE_OUT)
		tw.tween_property(m, "albedo_color:a", 0.0, 0.3)
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * 0.16
		for i in 10:
			var mi := MeshInstance3D.new()
			mi.mesh = bm
			mi.material_override = m
			add_child(mi)
			mi.position = Vector3(0, 0.8, 0)
			var dir := Vector3(randf_range(-1, 1), randf_range(0.2, 1.0), randf_range(-1, 1)).normalized()
			tw.tween_property(mi, "position", mi.position + dir * radius * 0.8, 0.3)
		tw.chain().tween_callback(queue_free)
