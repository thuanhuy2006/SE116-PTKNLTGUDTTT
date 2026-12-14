class_name ThornHedge
extends DayNightObject

## Bụi dây leo gai chắn lối (GDD 3.8 / 5.3): BAN NGÀY mọc dày chắn đường, chạm vào bị gai đâm (`damage`) và đẩy ra;
## BAN ĐÊM cuộn lại (mờ, đi qua được). Kiếm chém một nhát thì bụi gai rút xuống `regrow_time` giây rồi mọc lại.
## Tạo bằng ThornHedge.make(...) trong builder (hình + va chạm lưu sẵn trong scene).
## Gốc node ở tâm mép dưới, bụi gai trải theo trục X cục bộ.

@export var damage := 10
@export var regrow_time := 10.0
## Chém được (rút xuống `regrow_time` giây). false: chỉ đổi giờ mới qua được (cổng gai mê cung Rừng trăng)
@export var cuttable := true
## Nguồn mở (node có `is_on`, ví dụ EnemyClearSource). Gán thì bụi gai KHÔNG theo giờ: chắn cả ngày lẫn đêm,
## chém không rút, tới khi nguồn bật thì rút xuống hẳn (mở luôn) – cổng gai đầu cầu treo sau bãi sói.
@export var open_source: NodePath
@export_multiline var locked_text := "Bụi gai dày đặc – phải hạ hết bầy sói canh lối mới qua được."

var _source: Node
var _opened := false

var _hurt: Area3D
var _cut_left := 0.0
var _grow := 1.0
var _grow_tween: Tween


func _ready() -> void:
	active_time = ActiveTime.DAY
	# ~70 khối trụ thân + gai (mỗi khối 1 lần vẽ, ×2 khi có viền sáng tương tác) → 1 mesh, mỗi vật liệu 1 bề mặt.
	# Phải gộp trước super(): DayNightObject nhân bản vật liệu của các mesh trong Visual để làm mờ.
	var merged: Node = load("res://components/perf/mesh_merge.gd").call("merge", get_node_or_null("Visual"))
	if not open_source.is_empty():
		_source = get_node_or_null(open_source)
		cuttable = false
	_hurt = get_node_or_null("Hurt")
	if _hurt:
		_hurt.collision_layer = 0
		_hurt.collision_mask = 1 | 2
		_hurt.monitorable = false
	add_to_group("tail_hittable")
	super()
	if merged != null:
		# vật liệu DayNightObject luôn trong suốt (không ghi độ sâu) – gộp rồi thì các khối không còn được xếp xa → gần
		# nữa, gai phía trước bị thân phía sau vẽ đè → ghi độ sâu để tự che đúng
		for m in _materials:
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS


func _process(delta: float) -> void:
	if _source != null and not _opened and bool(_source.get("is_on")):
		_opened = true
		_apply(false, false)
		CameraFocus.show(self, global_position)
	if _cut_left > 0.0:
		_cut_left -= delta
		if _cut_left <= 0.0:
			_apply(_should_be_active(DayNight.is_night), false)
		return
	if not is_active or _grow < 0.8 or _hurt == null:
		return
	for b in _hurt.get_overlapping_bodies():
		if b.is_in_group("player"):
			var h := b.get_node_or_null("Health")
			if h:
				var away: Vector3 = b.global_position - global_position
				var n := global_basis.z
				away = n if away.dot(n) >= 0.0 else -n
				h.damage(damage, b.global_position - away)


func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	if not is_active:
		return
	if not cuttable:
		var msg := locked_text if _source != null else "Gai cứng như sắt, chém không đứt – đêm xuống gai mới cuộn lại."
		get_tree().call_group("hud", "flash_message", msg, 1.8)
		return
	if not WeaponGate.check(self, &"Sword", _from):
		return
	_cut_left = regrow_time
	_apply(false, false)
	get_tree().call_group("hud", "flash_message", "Chém dọn dây leo gai – %d giây nữa mọc lại" % int(regrow_time), 1.4)


## InteractHighlight (12/2026): chỉ đánh dấu bụi gai CHÉM ĐƯỢC đang chắn. Gai sắt (cổng mê cung Rừng trăng – chỉ đổi giờ
## mới qua) và bụi gai có nguồn mở (đầu cầu treo – phải hạ sói) không phải vật tương tác → không hiện biểu tượng.
func can_highlight() -> bool:
	return cuttable and _source == null and is_active and _cut_left <= 0.0


## Có nguồn mở: chắn tới khi nguồn bật, không theo giờ
func _should_be_active(night: bool) -> bool:
	if not open_source.is_empty():
		return not _opened
	return super(night)


func _on_time_changed(night: bool) -> void:
	if _cut_left > 0.0 and not night:
		return   # đang bị chém: chờ hết thời gian mới mọc lại
	_cut_left = 0.0
	super(night)


func _on_state_changed(active: bool, instant: bool) -> void:
	var target := 1.0 if active else 0.0
	if _grow_tween:
		_grow_tween.kill()
	if instant:
		_set_grow(target)
		return
	_grow_tween = create_tween().set_trans(Tween.TRANS_BACK)
	_grow_tween.tween_method(_set_grow, _grow, target, 0.45)


func _set_grow(v: float) -> void:
	_grow = v
	if _visual:
		_visual.scale = Vector3(lerpf(0.85, 1.0, v), lerpf(0.12, 1.0, v), lerpf(0.6, 1.0, v))


## Dựng bụi gai rộng `width` (trục X), cao `height`, dày `depth`, gốc ở `pos`, quay `yaw` (rad)
static func make(n: String, pos: Vector3, width: float, yaw := 0.0, height := 2.4, depth := 1.4) -> ThornHedge:
	var h := ThornHedge.new()
	h.name = n
	h.position = pos
	h.rotation.y = yaw
	var vis := Node3D.new()
	vis.name = "Visual"
	h.add_child(vis)
	var stem := StandardMaterial3D.new()
	stem.albedo_color = Color(0.32, 0.12, 0.3)
	var spike := StandardMaterial3D.new()
	spike.albedo_color = Color(0.9, 0.3, 0.75)
	spike.emission_enabled = true
	spike.emission = Color(0.8, 0.2, 0.7)
	spike.emission_energy_multiplier = 0.4
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 13.0 + pos.z * 7.0)
	var count := maxi(4, int(width / 0.5))
	for i in count:
		var x := -width / 2.0 + (i + 0.5) * width / count
		for layer in 2:
			var mi := MeshInstance3D.new()
			mi.name = "Stem%d_%d" % [i, layer]
			var c := CylinderMesh.new()
			c.top_radius = 0.05
			c.bottom_radius = 0.11
			c.height = height * rng.randf_range(0.75, 1.15)
			c.radial_segments = 5
			mi.mesh = c
			mi.set_surface_override_material(0, stem)
			mi.position = Vector3(x, c.height * 0.45, (layer - 0.5) * depth * 0.5)
			mi.rotation = Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.55, 0.55))
			vis.add_child(mi)
			for k in 3:
				var sp := MeshInstance3D.new()
				sp.name = "Spike%d_%d_%d" % [i, layer, k]
				var cm := CylinderMesh.new()
				cm.top_radius = 0.0
				cm.bottom_radius = 0.07
				cm.height = 0.32
				cm.radial_segments = 4
				cm.rings = 1
				sp.mesh = cm
				sp.set_surface_override_material(0, spike)
				var y := rng.randf_range(0.3, height * 0.95)
				var side := -1.0 if (k + layer) % 2 == 0 else 1.0
				sp.position = Vector3(x + rng.randf_range(-0.15, 0.15), y, mi.position.z + side * 0.15)
				sp.rotation = Vector3(side * PI / 2 + rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.5, 0.5))
				vis.add_child(sp)
	var body := StaticBody3D.new()
	body.name = "Body"
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, height + 1.5, depth)
	cs.shape = bs
	cs.position.y = (height + 1.5) / 2.0
	body.add_child(cs)
	h.add_child(body)
	var hurt := Area3D.new()
	hurt.name = "Hurt"
	var hs := CollisionShape3D.new()
	hs.name = "Shape"
	var hb := BoxShape3D.new()
	hb.size = Vector3(width + 0.3, height, depth + 0.7)
	hs.shape = hb
	hs.position.y = height / 2.0
	hurt.add_child(hs)
	h.add_child(hurt)
	return h


## "Vũ khí là chìa khóa" (12/2026): chỉ Kiếm tác dụng – huy hiệu InteractHighlight hiện icon Kiếm, vũ khí khác nảy lại
func interact_weapon() -> StringName:
	return &"Sword"
