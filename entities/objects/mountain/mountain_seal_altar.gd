class_name MountainSealAltar
extends StaticBody3D

## Đài Phong Ấn: 3 trụ khắc ấn + vòng phong ấn, giữ bóng tối boss bị xích.
## `set_seal_lit` thắp từng ấn; đủ 3 ấn thì `break_chains` + `release_boss` cho
## boss bay đi. API an toàn khi cây đang pause (đạo diễn cắt cảnh đặt
## `process_mode = ALWAYS`): mọi tween tạo trên chính node này, đợi bằng `finished`.

const GLYPH_OFF_COLOR := Color(0.35, 0.2, 0.6)
const GLYPH_ON_COLOR := Color(0.3, 0.95, 1.0)
const GLYPH_OFF_ENERGY := 0.3
const GLYPH_ON_ENERGY := 3.0
const CHAIN_BASE_ENERGY := 0.0
const CHAIN_FLASH_ENERGY := 2.2
const CIRCLE_ENERGY := 1.5
const RISE_HEIGHT := 6.0
const RISE_TIME := 1.0
const DASH_TIME := 1.6
const DASH_SCALE := 0.3

## true sau khi gọi `release_boss`.
var boss_released: bool = false

var _lit: Array[bool] = [false, false, false]
var _glyph_mats: Array[StandardMaterial3D] = []
var _chain_mats: Array[StandardMaterial3D] = []
var _circle_mat: StandardMaterial3D
var _sparks: Array[CPUParticles3D] = []
var _chains_broken: bool = false


func _ready() -> void:
	for i in 3:
		_glyph_mats.append(_own_material("Model/SealGlyph_%d" % (i + 1), GLYPH_OFF_COLOR, GLYPH_OFF_ENERGY))
		_chain_mats.append(_own_material("Model/Chain_%d" % (i + 1), GLYPH_ON_COLOR, CHAIN_BASE_ENERGY))
	_circle_mat = _own_material("Model/SealCircle", Color(0.6, 0.25, 1.0), CIRCLE_ENERGY)
	for i in 3:
		var spark := _make_spark(i)
		if spark != null:
			_sparks.append(spark)


func lit_count() -> int:
	var n := 0
	for v in _lit:
		if v:
			n += 1
	return n


## Thắp ấn `index` (0..2): chữ ấn sáng xanh lơ, xích tương ứng nhá sáng rồi dịu.
func set_seal_lit(index: int, instant: bool) -> void:
	if index < 0 or index > 2 or _lit[index]:
		return
	_lit[index] = true
	var gm: StandardMaterial3D = _glyph_mats[index]
	var cm: StandardMaterial3D = _chain_mats[index]
	if gm != null:
		gm.emission = GLYPH_ON_COLOR
	if instant or not is_inside_tree():
		if gm != null:
			gm.emission_energy_multiplier = GLYPH_ON_ENERGY
		return
	if gm != null:
		var tw := create_tween()
		tw.tween_property(gm, "emission_energy_multiplier", GLYPH_ON_ENERGY * 1.8, 0.25)
		tw.tween_property(gm, "emission_energy_multiplier", GLYPH_ON_ENERGY, 0.5)
	if cm != null and not _chains_broken:
		var tc := create_tween()
		tc.tween_property(cm, "emission_energy_multiplier", CHAIN_FLASH_ENERGY, 0.2)
		tc.tween_property(cm, "emission_energy_multiplier", 0.4, 0.8)


## Xích đứt: ẩn xích + tinh thể giam + chùm hạt tím, vòng phong ấn tắt sáng.
func break_chains(instant: bool) -> void:
	if _chains_broken:
		return
	_chains_broken = true
	for i in 3:
		var chain := get_node_or_null("Model/Chain_%d" % (i + 1)) as Node3D
		if chain != null:
			chain.visible = false
	var crystals := get_node_or_null("Model/PrisonCrystals") as Node3D
	if crystals != null:
		crystals.visible = false
	for s in _sparks:
		s.emitting = false
		s.visible = false
		if not instant and is_inside_tree():
			_burst_at(s.position)
	if _circle_mat != null:
		_circle_mat.emission_energy_multiplier = 0.0
	var light := get_node_or_null("OmniLight3D") as OmniLight3D
	if light != null:
		light.light_energy = 0.4


## Thả bóng tối boss: bay lên 6 m rồi lao tới `fly_to` (toạ độ thế giới), thu nhỏ rồi ẩn.
## Coroutine – dùng `await`. `instant` = ẩn boss ngay.
func release_boss(fly_to: Vector3, instant: bool) -> void:
	var boss := get_node_or_null("Boss") as Node3D
	if boss_released:
		# Đã thả rồi: không chạy tween lần nữa, nhưng lệnh instant vẫn ép ẩn boss
		if instant and boss != null:
			_hide_boss(boss)
		return
	boss_released = true
	if boss == null:
		return
	if instant or not is_inside_tree():
		_hide_boss(boss)
		return
	if boss.has_method("set_flying"):
		boss.call("set_flying", true)
	var rise := create_tween()
	rise.tween_property(boss, "position:y", boss.position.y + RISE_HEIGHT, RISE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await rise.finished
	var dash := create_tween().set_parallel(true)
	dash.tween_property(boss, "position", to_local(fly_to), DASH_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	dash.tween_property(boss, "scale", Vector3.ONE * DASH_SCALE, DASH_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await dash.finished
	_hide_boss(boss)


## Ẩn boss và dừng vỗ cánh / _process của nó.
func _hide_boss(boss: Node3D) -> void:
	boss.visible = false
	if boss.has_method("set_flying"):
		boss.call("set_flying", false)
	boss.set_process(false)


## Nhân bản material của mesh để đổi emission không ảnh hưởng resource dùng chung.
func _own_material(path: String, emit_color: Color, energy: float) -> StandardMaterial3D:
	var mi := get_node_or_null(path) as MeshInstance3D
	if mi == null or mi.mesh == null:
		return null
	var src := mi.mesh.surface_get_material(0) as StandardMaterial3D
	var mat := (src.duplicate() as StandardMaterial3D) if src != null else StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.emission = emit_color
	mat.emission_energy_multiplier = energy
	mi.material_override = mat
	return mat


## Chùm hạt tím ở điểm neo xích (tâm xích, trong khung của Model).
func _make_spark(i: int) -> CPUParticles3D:
	var chain := get_node_or_null("Model/Chain_%d" % (i + 1)) as MeshInstance3D
	var model := get_node_or_null("Model") as Node3D
	if chain == null or model == null:
		return null
	var fx := CPUParticles3D.new()
	fx.name = "ChainSparks_%d" % (i + 1)
	fx.amount = 12
	fx.lifetime = 1.2
	fx.direction = Vector3.UP
	fx.spread = 60.0
	fx.initial_velocity_min = 0.3
	fx.initial_velocity_max = 0.9
	fx.gravity = Vector3(0, 0.4, 0)
	fx.mesh = _spark_quad()
	add_child(fx)
	fx.position = model.transform * (chain.transform * chain.get_aabb().get_center())
	return fx


func _spark_quad() -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.14, 0.14)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.7, 0.35, 1.0)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = mat
	return quad


## Chùm hạt nổ một lần khi xích đứt; tự giải phóng.
func _burst_at(pos: Vector3) -> void:
	var fx := CPUParticles3D.new()
	fx.one_shot = true
	fx.amount = 30
	fx.lifetime = 0.9
	fx.explosiveness = 1.0
	fx.direction = Vector3.UP
	fx.spread = 180.0
	fx.initial_velocity_min = 2.0
	fx.initial_velocity_max = 5.0
	fx.gravity = Vector3(0, -6.0, 0)
	fx.mesh = _spark_quad()
	fx.finished.connect(fx.queue_free)
	add_child(fx)
	fx.position = pos
	fx.emitting = true
