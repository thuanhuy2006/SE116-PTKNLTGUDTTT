@tool
class_name DesertBattleRemains
extends Node3D

## Phế tích chiến trường sa mạc cổ: Giáo sắt rỉ sét, khiên tròn đồng gãy móp cắm trên đụn cát.
## Tạo điểm nhấn storytelling về ngôi làng từng là chiến địa trước khi bị bỏ hoang.

enum Style {
	SPEAR_AND_SHIELD, ## Ngọn giáo cắm nghiêng + Khiên tròn tựa vào cát
	TWIN_SPEARS,      ## 2 ngọn giáo cắm chéo nhau
	FALLEN_SHIELD,    ## Khiên tròn và mảnh vũ khí vỡ cắm nửa vành trên cát
}

@export var style: Style = Style.SPEAR_AND_SHIELD:
	set(v):
		style = v
		_queue_rebuild()

@export_range(0.7, 1.8, 0.05) var model_scale: float = 1.0:
	set(v):
		model_scale = v
		_queue_rebuild()

@export var random_seed: int = 101:
	set(v):
		random_seed = v
		_queue_rebuild()

const C_BRONZE := Color(0.58, 0.42, 0.22)
const C_BRONZE_DARK := Color(0.38, 0.26, 0.14)
const C_RUST_IRON := Color(0.42, 0.32, 0.28)
const C_WOOD_SHAFT := Color(0.46, 0.32, 0.18)

var _rebuild_queued := false
var _visual: Node3D


func _ready() -> void:
	_rebuild()


func _queue_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	if _visual and is_instance_valid(_visual):
		remove_child(_visual)
		_visual.queue_free()

	_visual = Node3D.new()
	_visual.name = "_Visual"
	add_child(_visual)

	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	var st := LowPolyKit.begin()

	match style:
		Style.SPEAR_AND_SHIELD:
			_build_spear(st, Vector3(-0.25, 0.0, 0.1), deg_to_rad(-18.0), deg_to_rad(15.0), rng)
			_build_shield(st, Vector3(0.28, 0.0, -0.05), deg_to_rad(28.0), deg_to_rad(-25.0), rng)
			# Vài viên đá sa thạch nhỏ chèn chân
			LowPolyKit.rock(st, Vector3(0.05, 0.05, 0.15), Vector3(0.2, 0.15, 0.18) * model_scale, rng, LowPolyKit.C_ROCK_MID)
		Style.TWIN_SPEARS:
			_build_spear(st, Vector3(-0.35, 0.0, 0.0), deg_to_rad(-22.0), deg_to_rad(20.0), rng)
			_build_spear(st, Vector3(0.25, 0.0, 0.1), deg_to_rad(19.0), deg_to_rad(-15.0), rng)
			LowPolyKit.rock(st, Vector3(0.0, 0.08, 0.0), Vector3(0.28, 0.2, 0.25) * model_scale, rng, LowPolyKit.C_ROCK_MAIN)
		Style.FALLEN_SHIELD:
			_build_shield(st, Vector3(0.0, 0.0, 0.0), deg_to_rad(65.0), deg_to_rad(rng.randf_range(-15.0, 15.0)), rng)
			_build_broken_blade(st, Vector3(0.35, 0.0, 0.2), rng)
			LowPolyKit.rock(st, Vector3(-0.3, 0.08, -0.1), Vector3(0.22, 0.16, 0.2) * model_scale, rng, LowPolyKit.C_ROCK_MID)

	var mi := MeshInstance3D.new()
	mi.name = "RemainsMesh"
	mi.mesh = LowPolyKit.commit(st)
	_visual.add_child(mi)


func _build_spear(st: SurfaceTool, foot: Vector3, pitch: float, yaw: float, rng: RandomNumberGenerator) -> void:
	var s := model_scale
	var len_shaft := rng.randf_range(2.0, 2.6) * s
	var b := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var dir := b * Vector3.UP
	var base_pt := foot - dir * (0.35 * s) # Cắm sâu vào cát
	var top_pt := base_pt + dir * len_shaft

	# Cán giáo gỗ sa mạc
	LowPolyKit.cylinder(st, base_pt, top_pt, 0.035 * s, 0.03 * s, 6, C_WOOD_SHAFT)

	# Mũi giáo sắt rỉ dạng lá liễu nhọn
	var head_len := 0.45 * s
	var head_tip := top_pt + dir * head_len
	var head_w := 0.08 * s
	var head_t := 0.02 * s
	var right := b * Vector3.RIGHT
	var fwd := b * Vector3.FORWARD

	var p_base := top_pt
	var p_mid_l := top_pt + dir * (head_len * 0.45) - right * head_w
	var p_mid_r := top_pt + dir * (head_len * 0.45) + right * head_w
	var p_mid_f := top_pt + dir * (head_len * 0.45) + fwd * head_t
	var p_mid_b := top_pt + dir * (head_len * 0.45) - fwd * head_t

	LowPolyKit.tri(st, p_base, p_mid_r, p_mid_f, C_RUST_IRON)
	LowPolyKit.tri(st, p_base, p_mid_f, p_mid_l, C_RUST_IRON.lightened(0.05))
	LowPolyKit.tri(st, p_base, p_mid_l, p_mid_b, C_RUST_IRON.darkened(0.08))
	LowPolyKit.tri(st, p_base, p_mid_b, p_mid_r, C_RUST_IRON.darkened(0.05))

	LowPolyKit.tri(st, head_tip, p_mid_f, p_mid_r, C_RUST_IRON.lightened(0.08))
	LowPolyKit.tri(st, head_tip, p_mid_l, p_mid_f, C_RUST_IRON)
	LowPolyKit.tri(st, head_tip, p_mid_b, p_mid_l, C_RUST_IRON.darkened(0.06))
	LowPolyKit.tri(st, head_tip, p_mid_r, p_mid_b, C_RUST_IRON.darkened(0.04))

	# Dải vải cờ hiệu cũ rách treo dưới mũi giáo
	var cloth_pt := top_pt - dir * (0.25 * s)
	var flag_dir := (Vector3.DOWN + Vector3.RIGHT * 0.6).normalized()
	LowPolyKit.quad(st, cloth_pt, cloth_pt + right * (0.04 * s),
			cloth_pt + flag_dir * (0.35 * s) + right * (0.08 * s),
			cloth_pt + flag_dir * (0.42 * s), Color(0.72, 0.22, 0.15, 1.0))


func _build_shield(st: SurfaceTool, center: Vector3, tilt_x: float, tilt_y: float, _rng: RandomNumberGenerator) -> void:
	var s := model_scale
	var r := 0.48 * s
	var segs := 10
	var b := Basis.from_euler(Vector3(tilt_x, tilt_y, 0.0))
	var up := b * Vector3.UP
	var right := b * Vector3.RIGHT
	var norm := b * Vector3.FORWARD
	var c := center + up * (r * 0.75) # Nửa vành cắm cát

	# Mặt khiên tròn đồng cổ
	var pts: Array[Vector3] = []
	for i in segs:
		var a := TAU * float(i) / float(segs)
		pts.append(c + (right * cos(a) + up * sin(a)) * r)

	var boss := c + norm * (0.08 * s) # Núm khiên ở tâm
	for i in segs:
		var j := (i + 1) % segs
		var col := C_BRONZE if i % 2 == 0 else C_BRONZE.darkened(0.08)
		LowPolyKit.tri(st, boss, pts[i], pts[j], col)

	# Vành khiên ngoài
	for i in segs:
		var j := (i + 1) % segs
		var p0 := pts[i]
		var p1 := pts[j]
		var p0_b := p0 - norm * (0.04 * s)
		var p1_b := p1 - norm * (0.04 * s)
		LowPolyKit.quad(st, p0, p1, p1_b, p0_b, C_BRONZE_DARK)


func _build_broken_blade(st: SurfaceTool, foot: Vector3, _rng: RandomNumberGenerator) -> void:
	var s := model_scale
	var b := Basis.from_euler(Vector3(deg_to_rad(30.0), deg_to_rad(-45.0), 0.0))
	var dir := b * Vector3.UP
	var right := b * Vector3.RIGHT
	var base_pt := foot
	var tip_pt := base_pt + dir * (0.65 * s)
	var w := 0.06 * s

	LowPolyKit.quad(st, base_pt - right * w, base_pt + right * w, tip_pt + right * (w * 0.8), tip_pt - right * (w * 0.8), C_RUST_IRON)
	# Mũi gãy nham nhở
	LowPolyKit.spike(st, tip_pt, tip_pt + dir * (0.12 * s) + right * 0.02, w * 0.6, 3, C_RUST_IRON.lightened(0.1))
