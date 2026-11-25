@tool
class_name ShootingGallery
extends Node3D

## Trường bắn (khu ẩn H2 – Súng, cao nguyên tháp canh). Gốc node = chân bệ gỗ (bệ cao `stand_height`, mặt bệ
## `stand_size`, bậc lên phía nam). Bia dựng sẵn quanh sân phía bắc, LUÔN đứng thẳng:
##   `spots[i]` = điểm thế giới (mặt đất) của bia i, `kinds[i]` = kiểu:
##   0 cọc · 1 trên gốc cây · 2 trên tảng đá · 3 cọc sau hàng rào thấp · 4 trượt trên dây giữa 2 cột (± `slide_span`)
##   · 5 treo đung đưa trên giá gỗ.
## Foxy đứng lên bệ → camera lùi xa (`zoom` – Foxy3D.set_camera_zoom) và bắt đầu đếm `duration` giây. Lúc chạy các
## bia **sập xuống** rồi **bật lên theo đợt**: mỗi `pop_interval` s dựng thêm 1 bia chưa trúng (tối đa `max_up` bia cùng
## lúc), mỗi bia đứng `pop_time` s (nháy 0,6 s cuối) rồi sập; để bia sập mà chưa bắn trúng → trừ `miss_penalty` s, bia
## đó sẽ bật lên lại sau. Bắn trúng → hồng tâm hóa vàng phát sáng, tia lửa, cờ nhỏ bật lên (bia xong, đạn bay xuyên).
## Trúng hết trước khi hết giờ → thắng: `is_on` = true, mở `reward_gates` (open(true)). Hết giờ → bia dựng lại như cũ,
## bước xuống rồi lên lại bệ để thử lại. Lúc không chạy, bia đứng sẵn (để thấy chỗ đặt bia).
## Bia đang dựng, chưa trúng thuộc group "gun_target" + `is_aimable()`; Súng chỉ tự nhắm bia nằm trong ±`aim_cone_deg`
## quanh hướng Foxy đang nhìn / giữ phím (Foxy3D._facing_gun_switch) – phải tự xoay về phía bia.

signal started
signal finished(win: bool)

enum { K_POST, K_STUMP, K_ROCK, K_FENCE, K_SLIDER, K_SWING }

@export var spots: PackedVector3Array = PackedVector3Array()
@export var kinds: PackedInt32Array = PackedInt32Array()
@export var duration := 35.0
@export var reward_gates: Array[NodePath] = []
@export var stand_size := Vector2(3.0, 2.4)
@export var stand_height := 1.0
@export var zoom := 1.4
@export var slide_span := 4.5
@export var max_up := 3
@export var pop_time := 2.6
@export var pop_interval := 0.8
@export var miss_penalty := 2.0
## nón tự nhắm của Súng với bia (độ, mỗi bên)
@export var aim_cone_deg := 12.0

var is_on := false
var running := false
var score := 0
var time_left := 0.0
var _targets: Array[GalleryTarget] = []
var _gem: MeshInstance3D
var _msg_t := 0.0
var _on_stand := false
var _pop_t := 0.0

var _wood: StandardMaterial3D
var _dark: StandardMaterial3D


func _ready() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_targets.clear()
	_wood = StandardMaterial3D.new()
	_wood.albedo_color = Color(0.55, 0.38, 0.22)
	_wood.albedo_texture = load("res://assets/textures/tree_bark_painted.png")
	_wood.uv1_triplanar = true
	_dark = StandardMaterial3D.new()
	_dark.albedo_color = Color(0.34, 0.24, 0.15)
	_build_stand()
	var props := StaticBody3D.new()
	props.name = "Props"
	props.add_to_group("bullet_pass_through")
	add_child(props)
	for i in spots.size():
		var k: int = kinds[i] if i < kinds.size() else K_POST
		var base := spots[i] - global_position if is_inside_tree() else spots[i] - position
		var t := GalleryTarget.new()
		t.gallery = self
		t.kind = k
		t.lift = 0.45 if k == K_STUMP else (0.55 if k == K_ROCK else 0.0)
		t.anchor = base
		t.phase = float(i) * 1.7
		t.span = slide_span
		add_child(t)
		t.position = base
		_targets.append(t)
		_build_prop(props, k, base)
	if not Engine.is_editor_hint() and SaveManager.is_cleared(self):
		is_on = true
		_restore_won.call_deferred()


func _restore_won() -> void:
	for p in reward_gates:
		var g := get_node_or_null(p)
		if g and g.has_method("open"):
			g.call("open", false)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _gem:
		_gem.rotate_y(delta * 2.0)
		_gem.visible = not running and not is_on
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	var on := false
	if pl:
		var d := pl.global_position - global_position
		on = absf(d.x) < stand_size.x * 0.5 + 0.1 and absf(d.z) < stand_size.y * 0.5 + 0.1 and d.y > stand_height - 0.4 and d.y < stand_height + 1.5
	if on != _on_stand:
		_on_stand = on
		if pl and pl.has_method("set_camera_zoom"):
			pl.call("set_camera_zoom", zoom if on else 1.0, 0.7)
		if on and not running and not is_on:
			start()
	if not running:
		return
	_pop_t -= delta
	if _pop_t <= 0.0:
		_pop_t = pop_interval
		_pop_one()
	time_left -= delta
	_msg_t -= delta
	if _msg_t <= 0.0:
		_msg_t = 1.0
		_hud("Bia: %d / %d  –  còn %d giây" % [score, _targets.size(), ceili(time_left)], 1.1)
	if score >= _targets.size():
		_finish(true)
	elif time_left <= 0.0:
		_finish(false)


func start() -> void:
	running = true
	score = 0
	time_left = duration
	_msg_t = 0.0
	for t in _targets:
		t.reset()
		t.drop(false)
	_pop_t = 1.0
	started.emit()
	_hud("Trường bắn! Bia bật lên từng đợt – bắn trúng cả %d bia trong %d giây." % [_targets.size(), int(duration)], 2.5)
	_msg_t = 2.5


## Dựng 1 bia chưa trúng, đang sập (chọn ngẫu nhiên), nếu số bia đang đứng < max_up
func _pop_one() -> void:
	var up := 0
	var cand: Array[GalleryTarget] = []
	for t in _targets:
		if t.up and not t.hit:
			up += 1
		elif not t.up and not t.hit:
			cand.append(t)
	if up >= max_up or cand.is_empty():
		return
	cand.pick_random().raise(pop_time)


## Bia đứng hết giờ mà chưa trúng (GalleryTarget gọi)
func target_missed(_t: GalleryTarget) -> void:
	if not running:
		return
	time_left -= miss_penalty
	_hud("Hụt bia! −%d giây  (Bia: %d / %d – còn %d giây)" % [int(miss_penalty), score, _targets.size(), maxi(ceili(time_left), 0)], 1.0)
	_msg_t = 1.0


func target_hit(_t: GalleryTarget) -> void:
	score += 1
	_hud("Bia: %d / %d  –  còn %d giây" % [score, _targets.size(), ceili(time_left)], 1.0)
	_msg_t = 1.0


func _finish(win: bool) -> void:
	running = false
	finished.emit(win)
	if win:
		is_on = true
		SaveManager.mark_cleared(self)
		_hud("Trúng hết! Cửa song sắt chân tháp canh đã mở.", 2.5)
		for p in reward_gates:
			var g := get_node_or_null(p)
			if g and g.has_method("open"):
				g.call("open", true)
	else:
		for t in _targets:
			t.reset()
			t.raise(-1.0)
		_hud("Hết giờ – mới %d / %d bia. Bước xuống rồi lên lại bệ để thử lại." % [score, _targets.size()], 2.8)


func _hud(text: String, secs: float) -> void:
	get_tree().call_group("hud", "flash_message", text, secs)


# ---------------------------------------------------------------- hình

func _build_stand() -> void:
	var body := StaticBody3D.new()
	body.name = "Stand"
	body.add_to_group("bullet_pass_through")   # lan can / sàn bệ không chặn đạn bắn ra từ bệ
	add_child(body)
	var h := stand_height
	var sx := stand_size.x
	var sz := stand_size.y
	# mặt sàn ván + 4 chân
	_solid(body, Vector3(sx, 0.18, sz), Vector3(0, h - 0.09, 0), _wood)
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			_vis(body, Vector3(0.24, h, 0.24), Vector3(cx * (sx * 0.5 - 0.15), h * 0.5, cz * (sz * 0.5 - 0.15)), _dark)
	# bậc lên phía nam
	_solid(body, Vector3(sx * 0.7, h * 0.5, 0.7), Vector3(0, h * 0.25, sz * 0.5 + 0.35), _wood)
	# lan can hai bên (cao) + thanh chắn trước thấp (không chặn đạn)
	for s in [-1, 1]:
		for z in [-sz * 0.5 + 0.1, sz * 0.5 - 0.1]:
			_vis(body, Vector3(0.12, 0.9, 0.12), Vector3(s * (sx * 0.5 - 0.06), h + 0.45, z), _dark)
		_solid(body, Vector3(0.1, 0.1, sz), Vector3(s * (sx * 0.5 - 0.06), h + 0.88, 0), _dark)
	_solid(body, Vector3(sx, 0.1, 0.1), Vector3(0, h + 0.3, -sz * 0.5 + 0.06), _dark)
	# vòng vàng trên sàn = chỗ đứng
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.8, 0.3)
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.7, 0.2)
	gold.emission_energy_multiplier = 0.6
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.7
	tm.outer_radius = 0.82
	ring.mesh = tm
	ring.material_override = gold
	ring.position.y = h + 0.02
	ring.scale = Vector3(1, 0.25, 1)
	add_child(ring)
	_gem = MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.4, 0.5, 0.4)
	_gem.mesh = pm
	_gem.material_override = gold
	_gem.position.y = h + 1.6
	add_child(_gem)


func _build_prop(props: StaticBody3D, k: int, base: Vector3) -> void:
	match k:
		K_STUMP:
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.45
			cm.bottom_radius = 0.6
			cm.height = 0.45
			cm.radial_segments = 10
			mi.mesh = cm
			mi.material_override = _wood
			mi.position = base + Vector3(0, 0.225, 0)
			add_child(mi)
			_shape(props, Vector3(1.0, 0.45, 1.0), base + Vector3(0, 0.225, 0))
		K_ROCK:
			var rock := StandardMaterial3D.new()
			rock.albedo_color = Color(0.5, 0.5, 0.48)
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.8
			sm.height = 1.1
			sm.radial_segments = 7
			sm.rings = 3
			mi.mesh = sm
			mi.material_override = rock
			mi.position = base + Vector3(0, 0.0, 0)
			mi.rotation.y = base.x
			add_child(mi)
			_shape(props, Vector3(1.4, 0.55, 1.4), base + Vector3(0, 0.275, 0))
		K_FENCE:
			# hàng rào thấp phía trước (phía bệ – nam), che nửa dưới bia
			for x in [-1.0, 0.0, 1.0]:
				_vis(self, Vector3(0.14, 0.95, 0.14), base + Vector3(x, 0.47, 0.7), _dark)
			for y in [0.35, 0.75]:
				_vis(self, Vector3(2.3, 0.12, 0.08), base + Vector3(0, y, 0.7), _wood)
			_shape(props, Vector3(2.3, 0.9, 0.2), base + Vector3(0, 0.45, 0.7))
		K_SLIDER:
			for s in [-1, 1]:
				var p := base + Vector3(s * (slide_span + 0.5), 0, 0)
				_vis(self, Vector3(0.22, 2.9, 0.22), p + Vector3(0, 1.45, 0), _dark)
				_shape(props, Vector3(0.22, 2.9, 0.22), p + Vector3(0, 1.45, 0))
			_vis(self, Vector3(slide_span * 2 + 1.0, 0.05, 0.05), base + Vector3(0, 2.75, 0), _dark)
		K_SWING:
			for s in [-1, 1]:
				var p := base + Vector3(s * 1.4, 0, 0)
				_vis(self, Vector3(0.24, 3.6, 0.24), p + Vector3(0, 1.8, 0), _dark)
				_shape(props, Vector3(0.24, 3.6, 0.24), p + Vector3(0, 1.8, 0))
			_vis(self, Vector3(3.2, 0.26, 0.26), base + Vector3(0, 3.6, 0), _dark)


func _solid(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	_vis(parent, size, pos, mat)
	_shape(parent, size, pos)


func _vis(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


func _shape(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	parent.add_child(cs)


## Một tấm bia gỗ luôn dựng thẳng (mặt quay về phía nam – phía bệ). Gốc node = chân bia (đi theo khi trượt / đung đưa).
class GalleryTarget extends StaticBody3D:
	var gallery: ShootingGallery
	var kind := 0
	var lift := 0.0
	var anchor := Vector3.ZERO
	var phase := 0.0
	var span := 4.5
	var hit := false
	var up := true             # đang dựng (bắn được)
	var _up_left := -1.0       # còn đứng bao lâu (-1 = đứng mãi, lúc trường bắn không chạy)
	var _face: Node3D
	var _face_mat: StandardMaterial3D
	var _ring_mat: StandardMaterial3D
	var _flag: Node3D
	var _rope: MeshInstance3D
	var _shape: CollisionShape3D
	var _t := 0.0
	const FACE_Y := 1.65
	const SWING_TOP := 3.5

	func _ready() -> void:
		collision_layer = 1
		collision_mask = 0
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color(0.4, 0.28, 0.16)
		var face_y := FACE_Y + lift
		if kind == ShootingGallery.K_POST or kind == ShootingGallery.K_STUMP or kind == ShootingGallery.K_ROCK or kind == ShootingGallery.K_FENCE:
			var post := MeshInstance3D.new()
			var pb := BoxMesh.new()
			pb.size = Vector3(0.16, face_y - 0.4, 0.16)
			post.mesh = pb
			post.material_override = wood
			post.position.y = lift + (face_y - 0.4 - lift) * 0.5
			post.scale.y = (face_y - 0.4 - lift) / (face_y - 0.4)
			add_child(post)
		else:
			# bia treo: dây lên dây ngang / xà giá
			_rope = MeshInstance3D.new()
			var rb := BoxMesh.new()
			rb.size = Vector3(0.05, 1.0, 0.05)
			_rope.mesh = rb
			_rope.material_override = wood
			add_child(_rope)
		_face = Node3D.new()
		_face.position.y = face_y
		add_child(_face)
		_face_mat = StandardMaterial3D.new()
		_ring_mat = StandardMaterial3D.new()
		_disc(0.6, 0.12, _face_mat, 0.0)
		_disc(0.42, 0.13, _ring_mat, 0.0)
		var inner := StandardMaterial3D.new()
		inner.albedo_color = Color(0.95, 0.9, 0.78)
		_disc(0.26, 0.14, inner, 0.0)
		_disc(0.11, 0.15, _ring_mat, 0.0)
		# cờ nhỏ (ẩn tới khi trúng)
		_flag = Node3D.new()
		_flag.position = Vector3(0.0, 0.55, 0.0)
		_flag.scale = Vector3.ONE * 0.01
		_flag.visible = false
		_face.add_child(_flag)
		var pole := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.05, 0.7, 0.05)
		pole.mesh = pm
		pole.material_override = wood
		pole.position.y = 0.35
		_flag.add_child(pole)
		var cloth := MeshInstance3D.new()
		var cm := PrismMesh.new()
		cm.size = Vector3(0.36, 0.42, 0.03)
		cloth.mesh = cm
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color(1.0, 0.82, 0.25)
		fm.emission_enabled = true
		fm.emission = Color(1.0, 0.7, 0.2)
		fm.emission_energy_multiplier = 0.8
		cloth.material_override = fm
		cloth.rotation.z = -PI * 0.5
		cloth.position = Vector3(0.2, 0.55, 0)
		_flag.add_child(cloth)
		_shape = CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.62
		_shape.shape = sh
		_shape.position.y = face_y
		add_child(_shape)
		reset()
		_move(0.0)

	func _disc(r: float, h: float, mat: Material, _z: float) -> void:
		var d := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = r
		m.bottom_radius = r
		m.height = h
		m.radial_segments = 20
		d.mesh = m
		d.material_override = mat
		d.rotation.x = PI * 0.5
		_face.add_child(d)

	func _process(delta: float) -> void:
		if Engine.is_editor_hint():
			return
		_t += delta
		_move(_t)
		if up and not hit and _up_left > 0.0:
			_up_left -= delta
			# nháy 0,6 s cuối trước khi sập
			_face.visible = _up_left > 0.6 or int(_up_left * 12.0) % 2 == 0
			if _up_left <= 0.0:
				_face.visible = true
				drop(true)

	## Dựng bia lên (`secs` < 0: đứng mãi)
	func raise(secs: float) -> void:
		up = true
		_up_left = secs
		_set_active(not hit)
		var tw := create_tween()
		tw.tween_property(_face, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	## Sập bia xuống (mặt bia thu lại, không bắn được); `missed` = đứng hết giờ mà chưa trúng
	func drop(missed: bool) -> void:
		up = false
		_up_left = -1.0
		_set_active(false)
		var tw := create_tween()
		tw.tween_property(_face, "scale", Vector3(1, 0.02, 1), 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if missed and gallery:
			gallery.target_missed(self)

	func _set_active(on: bool) -> void:
		collision_layer = 1 if on else 0
		_shape.set_deferred("disabled", not on)
		if on:
			if not is_in_group("tail_hittable"):
				add_to_group("tail_hittable")
			if not is_in_group("gun_target"):
				add_to_group("gun_target")
		else:
			remove_from_group("gun_target")
			remove_from_group("tail_hittable")

	func _move(t: float) -> void:
		if kind == ShootingGallery.K_SLIDER:
			position = anchor + Vector3(sin(t * 0.9 + phase) * span, 0, 0)
			_rope.position = Vector3(0, (2.75 + FACE_Y + 0.6) * 0.5, 0)
			_rope.scale = Vector3(1, 2.75 - FACE_Y - 0.6, 1)
		elif kind == ShootingGallery.K_SWING:
			var a := sin(t * 1.6 + phase) * 0.5
			var l := SWING_TOP - FACE_Y
			position = anchor + Vector3(sin(a) * l, SWING_TOP - cos(a) * l - FACE_Y, 0)
			# dây từ mép trên mặt bia tới điểm treo
			var top := Vector3(-sin(a) * l, FACE_Y + cos(a) * l, 0) - Vector3(0, 0, 0)
			var from := Vector3(0, FACE_Y + 0.6, 0)
			var d := top - from
			_rope.position = (top + from) * 0.5
			_rope.basis = Basis(Quaternion(Vector3.UP, d.normalized())).scaled(Vector3(1, d.length(), 1))

	func reset() -> void:
		hit = false
		collision_layer = 1
		_shape.set_deferred("disabled", false)
		if not is_in_group("tail_hittable"):
			add_to_group("tail_hittable")
		if not is_in_group("gun_target"):
			add_to_group("gun_target")
		_flag.visible = false
		_flag.scale = Vector3.ONE * 0.01
		_paint()

	func is_aimable() -> bool:
		return up and not hit and gallery != null and gallery.running

	## Nón tự nhắm của Súng với bia này (độ, mỗi bên) – hẹp: phải tự xoay về phía bia
	func aim_cone() -> float:
		return gallery.aim_cone_deg if gallery else 12.0

	func can_highlight() -> bool:
		return false

	func on_shot(_from: Vector3) -> void:
		if hit or gallery == null or not up:
			return
		if not gallery.running:
			get_tree().call_group("hud", "flash_message", "Đứng lên bệ gỗ để bắt đầu bắn bia!", 1.4)
			return
		hit = true
		_up_left = -1.0
		_face.visible = true
		_set_active(false)
		_paint()
		_burst()
		_flag.visible = true
		var tw := create_tween()
		tw.tween_property(_flag, "scale", Vector3.ONE * 1.25, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_flag, "scale", Vector3.ONE, 0.12)
		var fw := create_tween()
		fw.tween_property(_face, "scale", Vector3.ONE * 1.25, 0.08)
		fw.tween_property(_face, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		gallery.target_hit(self)

	func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
		get_tree().call_group("hud", "flash_message", "Bia ở xa – dùng Súng từ bệ gỗ!", 1.0)

	func _paint() -> void:
		if hit:
			_face_mat.albedo_color = Color(1.0, 0.85, 0.35)
			_face_mat.emission_enabled = true
			_face_mat.emission = Color(1.0, 0.72, 0.2)
			_face_mat.emission_energy_multiplier = 1.4
			_ring_mat.albedo_color = Color(1.0, 0.95, 0.7)
			_ring_mat.emission_enabled = true
			_ring_mat.emission = Color(1.0, 0.9, 0.5)
			_ring_mat.emission_energy_multiplier = 1.8
		else:
			_face_mat.albedo_color = Color(0.95, 0.9, 0.78)
			_face_mat.emission_enabled = false
			_ring_mat.albedo_color = Color(0.82, 0.22, 0.2)
			_ring_mat.emission_enabled = false

	func _burst() -> void:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 1.0
		p.amount = 26
		p.lifetime = 0.6
		p.direction = Vector3(0, 0.4, 1)
		p.spread = 70.0
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 6.0
		p.gravity = Vector3(0, -9, 0)
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.2
		var m := BoxMesh.new()
		m.size = Vector3.ONE * 0.08
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.85, 0.3)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.75, 0.25)
		mat.emission_energy_multiplier = 2.5
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.material = mat
		p.mesh = m
		p.position = _face.position
		add_child(p)
		p.emitting = true
		get_tree().create_timer(1.2).timeout.connect(p.queue_free)
