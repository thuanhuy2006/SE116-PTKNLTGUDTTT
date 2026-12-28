@tool
class_name TreasureChest
extends StaticBody3D

## Rương kho báu 3D phân 3 hạng (Gỗ - Thường, Bạc - Quý, Vàng - Hiếm):
## - Tái chế qua 5 scene sẵn trong `res://entities/objects/chests/`:
##   `wood_chest.tscn` (mặc định không khóa), `silver_chest.tscn`, `silver_chest_locked.tscn`,
##   `gold_chest.tscn`, `gold_chest_locked.tscn`.
## - Đánh bằng BẤT KỲ vũ khí nào (Kiếm, Quạt, Búa, Súng) ở cự ly gần (`<= open_range`) để mở nắp.
## - Vũ khí đánh xa (Súng / kiếm khí / sóng gió) không thể mở rương từ ngoài `open_range`.
## - Rương bị khóa (`is_locked`): hiển thị vòng phong ấn cổ ngữ; khi dọn Arena hoặc giải đố xong
##   (`unlock()`), hiệu ứng phong ấn tan biến hoàn toàn để lộ rương sẵn sàng mở.

signal opened
signal unlocked

const MOBILE_BREATH_RANGE := 18.0
const SAVE_MANAGER_SCRIPT := preload("res://autoload/save_manager.gd")
const CHEST_VISUAL_PATH := "res://assets/models/desert/desert_treasure_chest/desert_treasure_chest_visual.tscn"
const TIER_VISUAL_PATHS := {
	"wood": "res://assets/models/chests/wood_chest_visual.tscn",
	"silver": "res://assets/models/chests/silver_chest_visual.tscn",
	"gold": "res://assets/models/chests/gold_chest_visual.tscn",
}
const TIER_COLLIDER_SIZES := {
	"wood": Vector3(1.44, 0.98, 0.94),
	"silver": Vector3(1.56, 1.06, 1.02),
	"gold": Vector3(1.70, 1.16, 1.11),
}

@export_enum("wood", "silver", "gold") var chest_tier: String = "wood"
## Số nguyên liệu trong rương – loại theo MAP chứa rương (`GameMaterials.kind_for_node`: Rừng Hổ phách rừng, Sa mạc Ngọc
## sa thạch, Đầm lầy Vảy đầm); `material_kind` khác "auto" thì dùng loại đó
@export var amber := 10
@export_enum("auto", "amber", "sand_gem", "swamp_scale") var material_kind := "auto"
## Viên rơi ra tự bay về Foxy (rương học chiêu – thiếu một viên là không đủ mở chiêu; rương trong bão, cạnh hố – khỏi
## phải đứng lại nhặt)
@export var magnet := false
## Thêm một bình máu khi mở
@export var heal := false
@export var label_text := ""
## Phong ấn trực tiếp lên rương (không cho mở khi chưa dọn Arena / giải cơ quan)
@export var start_locked := false
@export var unlock_sources: Array[NodePath] = []
@export var require_all := true
@export var locked_hint := "Rương đang bị phong ấn — hãy hoàn thành thử thách tại đây!"
## Tầm ngang tối đa (m) cho phép người chơi đánh/bắn mở rương (chặn bắn súng mở khóa từ xa)
@export var open_range: float = 3.2

var is_open := false
var is_locked := false
var _lid: Node3D
var _lid_pivot: Node3D
var _visual: Node3D
var _anim: AnimationPlayer
var _treasure_light: OmniLight3D
var _seal: Node3D
var _seal_rings: Array[Node3D] = []
var _seal_mats: Array[StandardMaterial3D] = []
var _last_far_hint_ms := -10000
static var _visual_cache := {}
# Nắp "thở" (12/2026 – rương mở được: vài giây nắp hé lên rồi đóng, ánh vàng hắt ra từ khe; Foxy lại gần → rương nhún)
const BREATH_ANGLE := 0.17
const BREATH_TIME := 1.0
const HOP_RANGE := 3.4
var _breath_t := 0.0
var _breath_period := 3.4
var _hop_cd := 0.0
var _player_near := false
var _is_mobile := false
var _far_check_t := 0.0
var _leak: MeshInstance3D
var _leak_mat: StandardMaterial3D
var _leak_halo: MeshInstance3D
var _halo_mat: StandardMaterial3D
var _leak_sparks: CPUParticles3D
var _breath_rng := RandomNumberGenerator.new()

## Cùng dạng khóa với SaveManager.node_key (màn = tổ tiên ngay dưới root, không dùng
## current_scene – màn vừa nạp qua RegionTravel chưa là current_scene lúc `_ready`).
func _chest_save_id() -> String:
	return "%s::%s" % [SAVE_MANAGER_SCRIPT.scene_path_of(self), String(get_path())]

func _ready() -> void:
	is_locked = start_locked or (not unlock_sources.is_empty())
	if Engine.is_editor_hint():
		_build_visuals()
		_sync_seal_visual()
		return
	add_to_group("tail_hittable")
	add_to_group("chest")
	_build_visuals()
	var sm := get_tree().root.get_node_or_null("SaveManager")
	if sm and not SAVE_MANAGER_SCRIPT._not_saved(self):      # màn tắt lưu tiến trình thì rương cũng không nhớ
		var opened_list: Array = sm.call("get_value", "progress_chests", "opened", [])
		if opened_list.has(_chest_save_id()):
			is_locked = false
			is_open = true
			remove_from_group("tail_hittable")
			if _lid != null:
				_lid.rotation.x = -1.90
	_sync_seal_visual()
	_breath_rng.randomize()
	_breath_t = _breath_rng.randf_range(0.0, 2.5)
	_breath_period = _breath_rng.randf_range(3.0, 4.2)
	var cfg := get_tree().root.get_node_or_null("SettingsManager")
	_is_mobile = cfg != null and bool(cfg.call("is_mobile"))
	set_physics_process(is_locked)
	set_process(not is_open and not is_locked)


func can_highlight() -> bool:
	return (not is_open) and (not is_locked)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_update_breath(delta)


## Nắp "thở" + ánh vàng từ khe khi rương MỞ ĐƯỢC (không khóa, chưa mở). Rương khóa / đã mở: nắp yên, tắt ánh sáng.
func _update_breath(delta: float) -> void:
	var active := not is_open and not is_locked and _lid != null and is_instance_valid(_lid) \
		and not (_anim != null and _anim.is_playing())
	if not active:
		if _leak != null and _leak.visible:
			_leak.visible = false
			_leak_halo.visible = false
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	# Trên mobile: rương ngoài 18m chỉ kiểm tra thưa mỗi 0.25s và không tạo/vẽ leak FX ở xa
	if _is_mobile:
		_far_check_t -= delta
		if _far_check_t > 0.0:
			return
		if p == null or p.global_position.distance_squared_to(global_position) > MOBILE_BREATH_RANGE * MOBILE_BREATH_RANGE:
			_far_check_t = 0.25
			if _leak != null and _leak.visible:
				_leak.visible = false
				_leak_halo.visible = false
			return
		_far_check_t = 0.0
	_ensure_leak_fx()
	_hop_cd = maxf(0.0, _hop_cd - delta)
	# Foxy vừa lại gần → nhún một nhịp + hé nắp cao hơn
	var near := false
	if p != null:
		var d := p.global_position - global_position
		near = Vector2(d.x, d.z).length() <= HOP_RANGE and absf(d.y) < 3.0
	if near and not _player_near and _hop_cd <= 0.0:
		_hop_cd = 4.0
		_hop()
	_player_near = near
	_breath_t += delta
	if _breath_t >= _breath_period:
		_breath_t = 0.0
		_breath_period = _breath_rng.randf_range(3.0, 4.2)
		if _leak_sparks != null:
			_leak_sparks.restart()
			_leak_sparks.emitting = true
	var u := clampf(_breath_t / BREATH_TIME, 0.0, 1.0)
	var open_k := sin(u * PI) if _breath_t < BREATH_TIME else 0.0
	open_k = ease(open_k, 0.7)
	# rung nhẹ lúc nắp đóng xuống (như có gì bên trong đẩy)
	var wobble := 0.0
	if _breath_t >= BREATH_TIME and _breath_t < BREATH_TIME + 0.25:
		wobble = sin((_breath_t - BREATH_TIME) * 50.0) * 0.012 * (1.0 - (_breath_t - BREATH_TIME) / 0.25)
	_lid.rotation.x = -BREATH_ANGLE * open_k * (1.6 if _player_near else 1.0) + wobble
	var glow := 0.18 + 0.82 * open_k
	_leak_mat.albedo_color.a = glow
	_halo_mat.albedo_color.a = 0.75 * open_k
	_leak.visible = true
	_leak_halo.visible = open_k > 0.02


func _hop() -> void:
	if _visual == null or not is_instance_valid(_visual):
		return
	var base_p := _visual.position
	var base_s := _visual.scale
	var tw := create_tween()
	tw.tween_property(_visual, "position:y", base_p.y + 0.14, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_visual, "scale", Vector3(base_s.x * 0.95, base_s.y * 1.06, base_s.z * 0.95), 0.12)
	tw.tween_property(_visual, "position:y", base_p.y, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_visual, "scale", base_s, 0.14)
	tw.tween_property(_visual, "scale", Vector3(base_s.x * 1.06, base_s.y * 0.93, base_s.z * 1.06), 0.06)
	tw.tween_property(_visual, "scale", base_s, 0.12).set_trans(Tween.TRANS_BACK)
	_breath_t = 0.0
	if _leak_sparks != null:
		_leak_sparks.restart()
		_leak_sparks.emitting = true


## Ánh vàng trong lòng rương (tấm phát sáng ngay dưới nắp – chỉ lộ ra khi nắp hé) + quầng sáng trên khe + hạt lấp lánh
func _ensure_leak_fx() -> void:
	if _leak != null:
		return
	var host: Node3D = _visual if _visual != null else self
	var top_y := 0.5
	var size := Vector3(1.2, 0.0, 0.75)
	var base_mi := host.get_node_or_null("ChestBase") as MeshInstance3D
	if base_mi == null:
		base_mi = host.get_node_or_null("Box") as MeshInstance3D
	if base_mi != null and base_mi.mesh != null:
		var ab := base_mi.transform * base_mi.get_aabb()
		top_y = ab.end.y
		size = Vector3(ab.size.x, 0.0, ab.size.z)
	var center_z := 0.0
	if base_mi != null and base_mi.mesh != null:
		center_z = (base_mi.transform * base_mi.get_aabb()).get_center().z
	var col := Color(1.0, 0.8, 0.35)
	_leak_mat = StandardMaterial3D.new()
	_leak_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_leak_mat.albedo_color = Color(col.r, col.g, col.b, 0.2)
	_leak_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_leak_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_leak_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_leak = MeshInstance3D.new()
	_leak.name = "Halo_BreathLeak"
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x * 0.82, 0.04, size.z * 0.78)
	_leak.mesh = bm
	_leak.material_override = _leak_mat
	_leak.position = Vector3(0, top_y - 0.03, center_z)
	_leak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(_leak)
	# quầng sáng mềm (billboard) ngay trên khe nắp
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 0.9, 0.6, 1))
	grad.set_color(1, Color(1, 0.7, 0.2, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 64
	gt.height = 64
	_halo_mat = StandardMaterial3D.new()
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.albedo_texture = gt
	_halo_mat.albedo_color = Color(1, 0.85, 0.45, 0.0)
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo_mat.no_depth_test = false
	_leak_halo = MeshInstance3D.new()
	_leak_halo.name = "Halo_BreathGlow"
	var qm := QuadMesh.new()
	qm.size = Vector2(size.x * 1.5, size.x * 1.0)
	_leak_halo.mesh = qm
	_leak_halo.material_override = _halo_mat
	_leak_halo.position = Vector3(0, top_y + 0.15, center_z + size.z * 0.2)
	_leak_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(_leak_halo)
	# vài hạt lấp lánh bay lên mỗi lần nắp hé
	_leak_sparks = CPUParticles3D.new()
	_leak_sparks.name = "BreathSparks"
	var sq := QuadMesh.new()
	sq.size = Vector2(0.09, 0.09)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(1, 0.9, 0.5)
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.vertex_color_use_as_albedo = true
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sq.material = smat
	_leak_sparks.mesh = sq
	_leak_sparks.one_shot = true
	_leak_sparks.emitting = false
	_leak_sparks.amount = 4
	_leak_sparks.lifetime = 1.1
	_leak_sparks.explosiveness = 0.6
	_leak_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_leak_sparks.emission_box_extents = Vector3(size.x * 0.35, 0.02, size.z * 0.3)
	_leak_sparks.direction = Vector3.UP
	_leak_sparks.spread = 18.0
	_leak_sparks.gravity = Vector3(0, 0.4, 0)
	_leak_sparks.initial_velocity_min = 0.6
	_leak_sparks.initial_velocity_max = 1.1
	var sg := Gradient.new()
	sg.set_color(0, Color(1, 0.95, 0.6, 1))
	sg.set_color(1, Color(1, 0.7, 0.2, 0))
	_leak_sparks.color_ramp = sg
	_leak_sparks.position = Vector3(0, top_y, center_z)
	_leak_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(_leak_sparks)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not is_locked:
		if _seal != null and is_instance_valid(_seal) and not _seal.has_meta("dissolving"):
			_seal.visible = false
			_seal.queue_free()
			_seal = null
			_seal_rings.clear()
			_seal_mats.clear()
		return
	for i in range(_seal_rings.size()):
		var ring := _seal_rings[i]
		if ring != null and is_instance_valid(ring):
			ring.rotate_y((0.55 if i % 2 == 0 else -0.7) * delta)
	if _seal != null and is_instance_valid(_seal):
		var gem := _seal.get_node_or_null("Halo_SealGem") as Node3D
		if gem == null:
			gem = _seal.get_node_or_null("SealGem") as Node3D
		if gem != null:
			gem.rotate_y(1.0 * delta)
			gem.position.y = 1.48 + sin(Time.get_ticks_msec() * 0.004) * 0.07
	if not unlock_sources.is_empty():
		var states: Array[bool] = []
		for p in unlock_sources:
			var n := get_node_or_null(p)
			states.append(n != null and n.get("is_on") == true)
		var ok := states.all(func(s): return s) if require_all else states.any(func(s): return s)
		if ok:
			unlock()


func _build_visuals() -> void:
	_visual = get_node_or_null("Visual") as Node3D
	if _visual == null and get_node_or_null("LidPivot") == null:
		_build()
		_visual = get_node_or_null("Visual") as Node3D
	_bind_visual_refs()
	_ensure_seal_visual()


func _bind_visual_refs() -> void:
	if _visual != null:
		_lid_pivot = _visual.get_node_or_null("LidPivot") as Node3D
		if _lid_pivot == null:
			_lid_pivot = _visual.get_node_or_null("Lid") as Node3D
		_lid = _lid_pivot
		_anim = _visual.get_node_or_null("AnimationPlayer") as AnimationPlayer
		_treasure_light = _visual.get_node_or_null("TreasureGlowLight") as OmniLight3D
	elif get_node_or_null("LidPivot") != null:
		_lid_pivot = get_node_or_null("LidPivot") as Node3D
		_lid = _lid_pivot


func _ensure_seal_visual() -> void:
	if not (start_locked or is_locked or not unlock_sources.is_empty()):
		return
	_seal = get_node_or_null("SealVisual") as Node3D
	_seal_rings.clear()
	_seal_mats.clear()
	if _seal == null:
		_seal = Node3D.new()
		_seal.name = "SealVisual"
		add_child(_seal)

		for idx in range(2):
			var seal_mat := _make_seal_material(idx == 0)
			_seal_mats.append(seal_mat)

			var holder := Node3D.new()
			holder.name = "SealRing_%d" % idx
			holder.position = Vector3(0.0, 0.56 + float(idx) * 0.08, 0.0)
			holder.rotation.x = 0.20 if idx == 0 else -0.22
			holder.rotation.z = 0.14 if idx == 0 else -0.14
			_seal.add_child(holder)

			var tor := TorusMesh.new()
			tor.inner_radius = 0.96 + float(idx) * 0.11
			tor.outer_radius = 1.03 + float(idx) * 0.11
			tor.rings = 32
			tor.ring_segments = 8
			var mi := MeshInstance3D.new()
			# Tên bắt đầu bằng Halo_ để InteractHighlight không phủ viền xanh đè lên vòng phong ấn
			mi.name = "Halo_RingMesh"
			mi.mesh = tor
			mi.material_override = seal_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(mi)
			_seal_rings.append(holder)

		var gem_mat := _make_seal_material(true)
		_seal_mats.append(gem_mat)
		var gem := MeshInstance3D.new()
		gem.name = "Halo_SealGem"
		var sp := SphereMesh.new()
		sp.radius = 0.14
		sp.height = 0.34
		sp.radial_segments = 6
		sp.rings = 2
		gem.mesh = sp
		gem.position = Vector3(0.0, 1.48, 0.0)
		gem.material_override = gem_mat
		gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_seal.add_child(gem)
	else:
		# Scene đã pack sẵn từ builder: tách riêng material cho từng mesh để fade/dissolve độc lập
		for c in _seal.get_children():
			if c.name.begins_with("SealRing_"):
				_seal_rings.append(c as Node3D)
			for sub in [c] + c.get_children():
				if sub is MeshInstance3D:
					var mi := sub as MeshInstance3D
					if not mi.name.begins_with("Halo_"):
						mi.name = "Halo_%s" % mi.name
					if mi.material_override is StandardMaterial3D:
						var dup := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
						# phong ấn màu lạnh (12/2026)
						dup.albedo_color = Color(0.55, 0.68, 0.85, dup.albedo_color.a)
						if dup.emission_enabled:
							dup.emission = Color(0.42, 0.6, 0.9)
						mi.material_override = dup
						_seal_mats.append(dup)


func _make_seal_material(primary: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	# 12/2026: phong ấn màu lạnh (xám xanh) – khác hẳn ánh vàng ấm của rương MỞ ĐƯỢC
	m.albedo_color = Color(0.55, 0.68, 0.85, 0.7) if primary else Color(0.62, 0.72, 0.84, 0.55)
	m.emission = Color(0.42, 0.6, 0.9) if primary else Color(0.5, 0.62, 0.82)
	m.emission_enabled = true
	m.emission_energy_multiplier = 1.15 if primary else 0.9
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.22
	return m


func _sync_seal_visual() -> void:
	if _seal != null and is_instance_valid(_seal):
		_seal.visible = is_locked


## `silent`: mở khóa mà không báo (vào lại màn, khóa đã được giải từ lượt trước)
func unlock(silent := false) -> void:
	if not is_locked:
		return
	is_locked = false
	set_physics_process(false)
	set_process(not is_open)
	unlocked.emit()
	if _seal != null and is_instance_valid(_seal):
		_seal.set_meta("dissolving", true)
		if is_inside_tree():
			var tw := create_tween()
			tw.set_parallel(true)
			tw.tween_property(_seal, "scale", Vector3(1.42, 1.42, 1.42), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			for mat in _seal_mats:
				if is_instance_valid(mat):
					tw.tween_property(mat, "albedo_color:a", 0.0, 0.24)
					tw.tween_property(mat, "emission_energy_multiplier", 0.0, 0.24)
			var seal_ref := _seal
			tw.chain().tween_callback(func() -> void:
				if is_instance_valid(seal_ref):
					seal_ref.visible = false
					seal_ref.queue_free()
			)
			_seal = null
			_seal_rings.clear()
			_seal_mats.clear()
		else:
			_seal.visible = false
			_seal.queue_free()
			_seal = null
			_seal_rings.clear()
			_seal_mats.clear()
	if is_inside_tree() and not silent:
		get_tree().call_group("hud", "flash_message", "Phong ấn %s đã vỡ — có thể mở rương!" % (label_text if label_text != "" else "kho báu"), 2.2)


func _resolve_visual_path() -> String:
	var p := String(TIER_VISUAL_PATHS.get(chest_tier, ""))
	if p != "" and ResourceLoader.exists(p):
		return p
	return CHEST_VISUAL_PATH


func _tier_label_name() -> String:
	match chest_tier:
		"gold":
			return "Rương Vàng (Hiếm)"
		"silver":
			return "Rương Bạc (Quý)"
		_:
			return "Rương Gỗ"


func _build() -> void:
	if get_node_or_null("LidPivot") != null or get_node_or_null("Visual") != null:
		return
	var v_path := _resolve_visual_path()
	var sc := 1.0
	if v_path == CHEST_VISUAL_PATH and amber >= 25:
		sc = 1.12
	if ResourceLoader.exists(v_path):
		var v_pck: PackedScene = _visual_cache.get(v_path)
		if v_pck == null:
			v_pck = load(v_path) as PackedScene
			if v_pck != null:
				_visual_cache[v_path] = v_pck
		if v_pck != null:
			var inst := v_pck.instantiate() as Node3D
			inst.name = "Visual"
			inst.scale = Vector3.ONE * sc
			add_child(inst)
			_visual = inst
			_bind_visual_refs()
	else:
		var v := Node3D.new()
		v.name = "Visual"
		add_child(v)
		_visual = v
		var big := amber >= 25
		var wood := Vis.mat(Color(0.55, 0.36, 0.2))
		var gold := Vis.mat(Color(0.95, 0.78, 0.3), big)
		var w := 1.6 if big else 1.3
		Vis.node(v, "Box", Vis.box(Vector3(w, 0.75, 0.85)), wood, Vector3(0, 0.375, 0))
		var lid := Node3D.new()
		lid.name = "Lid"
		lid.position = Vector3(0, 0.75, -0.43)
		v.add_child(lid)
		Vis.node(lid, "Top", Vis.box(Vector3(w + 0.05, 0.25, 0.9)), Vis.mat(Color(0.48, 0.3, 0.17)), Vector3(0, 0.12, 0.43))
		Vis.node(lid, "BandTop", Vis.box(Vector3(0.18, 0.27, 0.92)), gold, Vector3(0, 0.12, 0.43))
		Vis.node(v, "Band", Vis.box(Vector3(0.18, 0.77, 0.87)), gold, Vector3(0, 0.375, 0))
		Vis.node(v, "Lock", Vis.box(Vector3(0.22, 0.22, 0.08)), gold, Vector3(0, 0.62, 0.45))

	if get_node_or_null("CollisionShape3D") == null:
		var col_sz: Vector3 = (TIER_COLLIDER_SIZES.get(chest_tier, Vector3(1.56, 1.06, 1.02)) as Vector3) * sc
		Vis.shape(self, Vis.box_shape(col_sz), Vector3(0, col_sz.y * 0.5, 0))


func is_within_open_range(from: Vector3) -> bool:
	if from == Vector3.ZERO:
		return true
	var horiz := Vector2(global_position.x - from.x, global_position.z - from.z).length()
	var dy := absf(global_position.y - from.y)
	return horiz <= open_range and dy <= 3.0


func on_tail_hit(from: Vector3 = Vector3.ZERO, _from_echo: bool = false) -> void:
	if not is_within_open_range(from):
		if not is_open and is_inside_tree():
			var now := Time.get_ticks_msec()
			if now - _last_far_hint_ms >= 900:
				_last_far_hint_ms = now
				get_tree().call_group("hud", "flash_message", "Hãy lại gần rương hơn để mở!", 1.5)
		return
	open()


func open() -> void:
	if is_open:
		return
	if is_locked:
		if _seal != null and is_instance_valid(_seal) and is_inside_tree():
			var tw := create_tween()
			tw.tween_property(_seal, "scale", Vector3(1.16, 1.16, 1.16), 0.08)
			tw.tween_property(_seal, "scale", Vector3.ONE, 0.14)
		if is_inside_tree():
			get_tree().call_group("hud", "flash_message", locked_hint, 2.0)
		return
	is_open = true
	set_process(false)
	if _leak != null:
		_leak.visible = false
	if _leak_halo != null:
		_leak_halo.visible = false
	remove_from_group("tail_hittable")
	var sm := get_tree().root.get_node_or_null("SaveManager")
	if sm and not SAVE_MANAGER_SCRIPT._not_saved(self):      # màn tắt lưu tiến trình thì rương cũng không nhớ
		var opened_list: Array = (sm.call("get_value", "progress_chests", "opened", []) as Array).duplicate()
		var cid := _chest_save_id()
		if not opened_list.has(cid):
			opened_list.append(cid)
			sm.call("set_value", "progress_chests", "opened", opened_list)
	opened.emit()
	Sfx.play_3d(&"chest_open", global_position, -0.5, 0.04)
	_play_open_animation()
	var scene_root := get_tree().current_scene if get_tree().current_scene else get_parent()
	var kind := material_kind if material_kind != "auto" else GameMaterials.kind_for_node(self)
	GameMaterials.spawn(scene_root, global_position + Vector3(0, 0.85, 0.65), kind, amber, magnet)
	if heal:
		var h := HealthPickup.new()
		h.top_level = true
		h.position = global_position + Vector3(0.9, 0.3, 0.9)
		scene_root.add_child.call_deferred(h)
	get_tree().call_group("hud", "flash_message", "Mở %s: %d %s!" % [_tier_label_name(), amber, GameMaterials.display_name(kind)], 2.0)


func _play_open_animation() -> void:
	if _treasure_light != null and is_instance_valid(_treasure_light):
		_treasure_light.visible = true
	if _visual != null and is_instance_valid(_visual) and is_inside_tree():
		var base_s := _visual.scale
		var pop := create_tween()
		pop.tween_property(_visual, "scale", Vector3(base_s.x * 1.10, base_s.y * 0.88, base_s.z * 1.10), 0.06)
		pop.tween_property(_visual, "scale", Vector3(base_s.x * 0.96, base_s.y * 1.08, base_s.z * 0.96), 0.12).set_trans(Tween.TRANS_BACK)
		pop.tween_property(_visual, "scale", base_s, 0.12)
	if _anim != null and _anim.has_animation("open"):
		_anim.play("open")
	elif _lid != null and is_instance_valid(_lid) and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(_lid, "rotation:x", -2.02, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_lid, "rotation:x", -1.90, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_inside_tree():
		_spawn_open_sparkles()


func _spawn_open_sparkles() -> void:
	var host := get_tree().current_scene if get_tree().current_scene else get_parent()
	if host == null:
		return
	var count := 8 if chest_tier == "gold" else (7 if chest_tier == "silver" else 5)
	var col := Color(1.0, 0.85, 0.25)
	if chest_tier == "silver":
		col = Color(0.45, 0.90, 1.0)
	elif chest_tier == "wood":
		col = Color(1.0, 0.82, 0.36)
	for i in range(count):
		var sp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		sm.radial_segments = 6
		sm.rings = 3
		sp.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(col.r, col.g, col.b, 0.95)
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 2.8 if chest_tier == "gold" else 2.3
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sp.material_override = mat
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(sp)
		var ang := TAU * float(i) / float(count)
		sp.global_position = global_position + Vector3(cos(ang) * 0.22, 0.65, sin(ang) * 0.22)
		var dst := sp.global_position + Vector3(cos(ang) * 0.72, 0.85, sin(ang) * 0.72)
		var tw := sp.create_tween()
		tw.set_parallel(true)
		tw.tween_property(sp, "global_position", dst, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(sp, "scale", Vector3(0.15, 0.15, 0.15), 0.48)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.48)
		tw.chain().tween_callback(sp.queue_free)
