@tool
class_name ForestTree
extends StaticBody3D

## Cây rừng dùng chung: kéo scene `forest_tree.tscn` vào màn rồi chọn `size` trong Inspector.
## - Hình: model cây của nhóm (`assets/models/jungle/tree/tree.tscn`, node con "Visual"), thu nhỏ theo cỡ.
##   Sửa màu / chất liệu trong tree.tscn thì cả rừng đổi theo.
##   Cỡ BUSH dùng mesh bụi của nhóm (`assets/models/jungle/bush/tree.tres`, node con "Bush", ~2 × 1,3 m) thay cho cây.
## - Va chạm: hộp 2 × 16 × 2 m (đúng 1 ô bản đồ, cao để không nhảy qua được), KHÔNG đổi theo cỡ cây,
##   nên đặt cây sát nhau theo lưới 2 m là kín đường. Đặt node gốc ở TÂM ô, không xoay, không scale.
## - Độ lệch nhẹ và góc xoay của hình tính từ vị trí cây (cố định, mỗi lần mở scene đều giống nhau).
## Camera chéo 45° nhìn từ phía nam: cây ở mép nam lối đi nên dùng cỡ nhỏ / bụi để không che Foxy.

enum Size { BUSH, SMALL, MEDIUM, NORMAL, TALL }

## Chiều cao hình cây (m) theo cỡ
const HEIGHTS := {Size.BUSH: 1.3, Size.SMALL: 3.5, Size.MEDIUM: 4.6, Size.NORMAL: 5.8, Size.TALL: 6.7}
## Chiều cao của model gốc (Tree.glb: thân 9,6 m, tán tới ~23,7 m)
const MODEL_HEIGHT := 23.7
const MAX_OFFSET := 0.35
## Rừng dùng tán lá rút gọn (1/3 số lá, tạo bằng tools/build_tree_lite.gd) để nhẹ máy.
## Đặt false để dùng nguyên tán lá của model gốc (nặng gấp ~2,5 lần).
const USE_LITE_CANOPY := true
const LITE_CANOPY := preload("res://assets/models/jungle/tree/tree_canopy_lite.tres")
## Bù kích thước lá khi dùng tán rút gọn (ít lá hơn nên mỗi lá to hơn một chút)
const LITE_LEAF_SCALE := 1.3
## Mức đồ họa Thấp (mặc định trên điện thoại): tán chỉ giữ 1 / LOW_KEEP số lá của tán nhẹ, mỗi lá phóng LOW_GROW lần
## quanh tâm lá để tán vẫn kín. Đo trên điện thoại thật (12/2026): GPU nghẽn ở số ĐỈNH của lá (thay tán bằng 1 lá,
## giữ nguyên draw call → nhanh hơn ~7 ms / khung; giảm độ phân giải thì không đổi). Cây kiểu mới dùng tán đầy
## (`<kiểu>_canopy.res`, ~8.800 tam giác) cũng đổi sang tán nhẹ trước khi rút.
const LOW_KEEP := 3
const LOW_GROW := 1.45
## Điện thoại: còn 1/5 số lá, phóng lá ×1,45 (12/2026, đo máy thật: GPU nghẽn ở diện tích lá phải tô chồng – ×1,8 tán
## kín nhưng tô nhiều; ×1,45 bớt ~35% diện tích, tán thoáng hơn chút; ×1,25 thưa rõ)
const MOBILE_KEEP := 5
const MOBILE_GROW := 1.45
static var _low_canopies := {}   # Mesh nguồn → Mesh đã rút gọn (dùng chung cho mọi cây)
## Điện thoại: tán lá vẽ bằng shader không tính đèn từng điểm ảnh (ánh sáng cel tính ở đỉnh – xem tree_mobile.gdshader);
## ForestMood đẩy đèn mặt trời / sáng môi trường vào qua `update_mobile_light`
const MOBILE_LEAF_SHADER := preload("res://assets/shaders/tree_mobile.gdshader")
## Lõi đặc bên trong tán (điện thoại): vẽ trước để lá khuất sau nó khỏi phải tô (xem tree_core_mobile.gdshader)
const MOBILE_CORE_SHADER := preload("res://assets/shaders/tree_core_mobile.gdshader")
## Vỏ thân cây trên điện thoại (đọc ảnh 1 lần, ánh sáng ở đỉnh)
const MOBILE_BARK_SHADER := preload("res://assets/shaders/tree_bark_mobile.gdshader")
## Bán kính lõi so với tán (0..1)
const CORE_FILL := 0.74
static var _core_meshes := {}   # Mesh tán nguồn → Mesh lõi
static var _core_mats := {}     # vật liệu lá gốc → vật liệu lõi
static var _bark_mats := {}     # vật liệu vỏ thân gốc → bản điện thoại
static var _m_light: Array = []   # [hướng tới mặt trời, màu × năng lượng nắng (Vector3), sáng môi trường (Vector3)]

## Vật liệu lá theo cỡ (shader tán lá phóng to lá theo tỉ lệ của cây hai lần, nên phải bù leaves_scale)
static var _leaf_mats := {}

@export var size: Size = Size.NORMAL:
	set(v):
		size = v
		if is_node_ready():
			_apply()
## Kiểu cây khác (assets/models/jungle/tree_variants/*.tscn – cùng cấu trúc tree.tscn: "Cylinder" thân + "Icosphere"
## tán, cùng đơn vị model). Để trống = cây gốc. Hình kiểu khác được tạo lúc chạy (node "Variant", không lưu vào scene),
## va chạm và cỡ giữ nguyên.
@export var variant: PackedScene:
	set(v):
		variant = v
		if is_node_ready():
			_apply()


## Đổ bóng (tắt cho cây ở xa lối đi – builder đặt; tán lá đổ bóng rất nặng)
@export var cast_shadows := true:
	set(v):
		cast_shadows = v
		if is_node_ready():
			_apply_shadows()


func _ready() -> void:
	_apply()
	if not cast_shadows or _on_mobile():
		_apply_shadows()
	if not Engine.is_editor_hint():
		var sm := _settings()
		if sm != null and sm.has_signal(&"graphics_changed"):
			sm.connect(&"graphics_changed", _apply)   # đổi mức đồ họa giữa chừng → đổi tán ngay


func _apply_shadows() -> void:
	# điện thoại: cây không đổ bóng ở mọi mức (bóng vẽ lại cả tán lá – GPU điện thoại nghẽn ở số đỉnh)
	var on := cast_shadows and not _on_mobile()
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for g in find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = mode


func _notification(what: int) -> void:
	# Kéo cây trong editor thì cập nhật lại độ lệch / góc xoay của hình
	if what == NOTIFICATION_TRANSFORM_CHANGED and Engine.is_editor_hint() and is_node_ready():
		_apply()


func _enter_tree() -> void:
	if Engine.is_editor_hint():
		set_notify_transform(true)
	elif mobile_parts.is_empty() and get_node_or_null("Visual") != null and _strip_wanted():
		_strip_visuals()


## Cây vẽ gộp (TreeBatcher – điện thoại): bỏ hẳn node hình (Visual / Bush / Variant) ngay lúc vào cây, trước khi chúng
## vào cây – chỉ giữ dữ liệu các phần hình cho TreeBatcher. Map Rừng 2.610 cây: mỗi cây ~4 MeshInstance3D + 1 scene kiểu
## cây tạo lúc chạy; đăng ký từng node vào renderer / dựng scene kiểu cây tốn ~8–10 s lúc vào màn trên web điện thoại.
## [[mesh, vật liệu, Transform3D thế giới, tên phần ("Cylinder" thân, "Icosphere" tán, "Core" lõi, "Bush" bụi)]]
var mobile_parts: Array = []
## Test: bỏ node hình cả trên máy tính (tests/tree_batcher_autotest.gd)
static var strip_test := false
static var _templates := {}   # "kiểu|cỡ" → [[mesh, vật liệu, transform so với gốc hình, tên phần]]
const SCENE := "res://entities/objects/trees/forest_tree.tscn"


## Chỉ khi chắc chắn có bộ gộp: cây nằm trong một màn `Level` (Level._ready gọi TreeBatcher.batch_level)
func _strip_wanted() -> bool:
	if not (strip_test or batching_wanted()):
		return false
	var st := Engine.get_main_loop() as SceneTree
	if st != null and st.has_meta(&"no_tree_strip"):   # công cụ đo: `nostrip=1`
		return false
	var p := get_parent()
	while p != null:
		if p.get(&"warmup_shaders") != null:
			return true
		p = p.get_parent()
	return false


## Phần hình của cây này (thế giới) tính từ mẫu – giống hệt các MeshInstance3D đang hiện sau `_apply` (test so khớp)
func strip_parts() -> Array:
	var gx := global_transform
	var pos := gx.origin
	var base: Transform3D
	if size == Size.BUSH:
		base = gx * Transform3D(Basis(Vector3.UP, _rand(pos, 73.1561) * TAU), Vector3.ZERO)
	else:
		base = gx * visual_transform(pos, size)
	var parts: Array = []
	for t: Array in _template(variant, size):
		parts.append([t[0], t[1], base * (t[2] as Transform3D), t[3]])
	return parts


func _strip_visuals() -> void:
	mobile_parts = strip_parts()
	for nm in ["Visual", "Bush", "Variant"]:
		var c := get_node_or_null(nm)
		if c != null:
			remove_child(c)
			graveyard.append(c)   # giải phóng dần sau khi vào màn (TreeBatcher) – không làm trong lúc màn tải


## Node hình đã gỡ, chờ giải phóng (TreeBatcher giải phóng dần mỗi khung khi màn tải đã đóng)
static var graveyard: Array[Node] = []


## Giải phóng tối đa `n` node trong `graveyard`; trả về số còn lại
static func drain_graveyard(n: int) -> int:
	var k := 0
	while k < n and not graveyard.is_empty():
		var c: Node = graveyard.pop_back()
		if is_instance_valid(c):
			c.free()
		k += 1
	return graveyard.size()


## Phần hình của một kiểu cây ở một cỡ – dựng 1 cây mẫu ngoài cây scene, chạy `_apply` như cây thật (cùng mesh / vật
## liệu dùng chung), rồi lấy transform từng phần so với gốc hình (bỏ độ lệch / góc xoay ngẫu nhiên theo vị trí).
static func _template(v: PackedScene, s: int) -> Array:
	var key := "%s|%d" % [v.resource_path if v != null else "", s]
	if _templates.has(key):
		return _templates[key]
	var proto := (load(SCENE) as PackedScene).instantiate() as Node3D
	proto.set(&"size", s)
	proto.set(&"variant", v)
	proto.call(&"_apply")   # ngoài cây scene: vị trí = gốc tọa độ
	var root_inv := Transform3D.IDENTITY
	if s == Size.BUSH:
		root_inv = Transform3D(Basis(Vector3.UP, _rand(Vector3.ZERO, 73.1561) * TAU), Vector3.ZERO).affine_inverse()
	else:
		root_inv = visual_transform(Vector3.ZERO, s).affine_inverse()
	var out: Array = []
	for m in proto.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() != 1:
			continue
		var rel := Transform3D.IDENTITY
		var cur: Node = mi
		var shown := true
		while cur != null and cur != proto:
			if cur is Node3D:
				if not (cur as Node3D).visible:
					shown = false
					break
				rel = (cur as Node3D).transform * rel
			cur = cur.get_parent()
		if not shown:
			continue
		var mat := mi.material_override
		if mat == null:
			mat = mi.get_surface_override_material(0)
		if mat == null:
			mat = mi.mesh.surface_get_material(0)
		out.append([mi.mesh, mat, root_inv * rel, String(mi.name)])
	proto.free()
	_templates[key] = out
	return out


func _apply() -> void:
	var v := get_node_or_null("Visual") as Node3D
	if v == null:
		return
	var alt := get_node_or_null("Variant") as Node3D
	if variant:
		if alt == null or alt.get_meta("src", "") != variant.resource_path:
			if alt:
				alt.free()
			alt = variant.instantiate() as Node3D
			alt.name = "Variant"
			alt.set_meta("src", variant.resource_path)
			add_child(alt)   # không gán owner → không lưu vào scene
		v.visible = false
		v = alt
	elif alt:
		alt.free()
	var pos := global_position if is_inside_tree() else position
	var is_bush := size == Size.BUSH
	var bush := get_node_or_null("Bush") as Node3D
	if bush:
		bush.visible = is_bush
		bush.transform = Transform3D(Basis(Vector3.UP, _rand(pos, 73.1561) * TAU), Vector3.ZERO)
	v.visible = not is_bush
	if is_bush:
		if variant:
			get_node("Visual").visible = false
		return
	v.transform = visual_transform(pos, size)
	var leaves := v.get_node_or_null("Icosphere") as MeshInstance3D
	if leaves == null:
		return
	# Vật liệu lá gốc (trong tree.tscn) – nhớ lại lần đầu vì sau đó ta thay bằng bản theo cỡ
	if not leaves.has_meta("orig_mat"):
		leaves.set_meta("orig_mat", leaves.get_surface_override_material(0))
	var base := leaves.get_meta("orig_mat") as ShaderMaterial
	if base == null:
		return
	if not leaves.has_meta("orig_mesh"):
		leaves.set_meta("orig_mesh", leaves.mesh)
	var canopy: Mesh = LITE_CANOPY if USE_LITE_CANOPY and variant == null else leaves.get_meta("orig_mesh") as Mesh
	leaves.mesh = low_canopy(canopy) if _low_quality() else canopy
	var key := "%d|%d" % [size, base.get_instance_id()]
	var m: ShaderMaterial = _leaf_mats.get(key)
	if m == null:
		m = base.duplicate() as ShaderMaterial
		var ls = base.get_shader_parameter("leaves_scale")
		m.set_shader_parameter("leaves_scale", leaf_scale_factor() * (float(ls) if ls != null else 1.0) / scale_of(size))
		if _mobile_leaves():
			m.shader = MOBILE_LEAF_SHADER
			_apply_mobile_light(m)
		_leaf_mats[key] = m
	leaves.set_surface_override_material(0, m)
	_apply_core(v, leaves, canopy, base)
	_apply_bark(v, leaves)


## Điện thoại: thân cây đổi vật liệu chiếu 3 mặt + tính đèn từng điểm ảnh sang tree_bark_mobile.gdshader
func _apply_bark(v: Node3D, leaves: MeshInstance3D) -> void:
	if not _mobile_bark():
		return
	for c in v.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi == leaves or mi.mesh == null or mi.mesh.get_surface_count() != 1 or mi.material_override != null:
			continue
		var src := mi.get_active_material(0) as StandardMaterial3D
		if src == null or src.albedo_texture == null or not (src.uv1_triplanar and src.uv1_world_triplanar):
			continue
		var m: ShaderMaterial = _bark_mats.get(src)
		if m == null:
			m = ShaderMaterial.new()
			m.shader = MOBILE_BARK_SHADER
			m.set_shader_parameter(&"albedo", src.albedo_color)
			m.set_shader_parameter(&"bark", src.albedo_texture)
			m.set_shader_parameter(&"uv_scale", src.uv1_scale)
			_apply_mobile_light(m)
			_bark_mats[src] = m
		mi.material_override = m


func _apply_core(v: Node3D, leaves: MeshInstance3D, canopy: Mesh, base: ShaderMaterial) -> void:
	var core := v.get_node_or_null("Core") as MeshInstance3D
	var mesh: Mesh = core_mesh(canopy) if _mobile_core() else null
	if mesh == null:
		if core != null:
			core.visible = false
		return
	if core == null:
		core = MeshInstance3D.new()
		core.name = "Core"
		v.add_child(core)
	core.visible = true
	core.mesh = mesh
	core.transform = leaves.transform
	core.layers = leaves.layers
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m: ShaderMaterial = _core_mats.get(base)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = MOBILE_CORE_SHADER
		m.render_priority = -1   # vẽ trước lá
		for p: StringName in [&"color", &"shade_color", &"shade_bottom", &"shade_top", &"light_steps", &"tint_variation"]:
			var val: Variant = base.get_shader_parameter(p)
			if val != null:
				m.set_shader_parameter(p, val)
		_apply_mobile_light(m)
		_core_mats[base] = m
	core.material_override = m


static func _settings() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("SettingsManager") if tree != null else null


## Dùng tán rút gọn? Mức đồ họa Thấp / Vừa, hoặc điện thoại ở mọi mức (trong editor luôn coi là không – editor hiện tán
## bình thường). Vừa thêm từ 12/2026: máy tính GPU tích hợp (Intel UHD) ở mức Vừa – tán 1/3 bớt ~700k tam giác,
## GPU nhanh hơn ~5,6 ms; mức Cao giữ tán đầy.
static func _low_quality() -> bool:
	if Engine.is_editor_hint():
		return false
	var sm := _settings()
	return sm != null and (int(sm.get("graphics_quality")) <= 1 or bool(sm.call("is_mobile")))


## Gộp hình cây thành MultiMesh theo khung hình (components/perf/tree_batcher.gd – Level gọi lúc vào màn)?
## Chỉ trên điện thoại: cây gộp không đổ bóng từ ngoài khung hình, thân cây không mờ khi che Foxy.
static func batching_wanted() -> bool:
	return _on_mobile()


## Đèn cho tán lá bản điện thoại (ForestMood gọi khi trời đổi): `dir` hướng TỚI mặt trời (thế giới = trục +Z của đèn
## DirectionalLight3D), `sun` = màu × năng lượng nắng (0 khi đèn tắt), `ambient` = màu × năng lượng sáng môi trường
static func update_mobile_light(dir: Vector3, sun: Color, ambient: Color) -> void:
	_m_light = [dir.normalized(), Vector3(sun.r, sun.g, sun.b), Vector3(ambient.r, ambient.g, ambient.b)]
	for m in _leaf_mats.values():
		_apply_mobile_light(m)
	for m in _core_mats.values():
		_apply_mobile_light(m)
	for m in _bark_mats.values():
		_apply_mobile_light(m)


static func _apply_mobile_light(m: ShaderMaterial) -> void:
	if m == null or not (m.shader == MOBILE_LEAF_SHADER or m.shader == MOBILE_CORE_SHADER or m.shader == MOBILE_BARK_SHADER) or _m_light.is_empty():
		return
	m.set_shader_parameter(&"m_sun_dir", _m_light[0])
	m.set_shader_parameter(&"m_sun_color", _m_light[1])
	m.set_shader_parameter(&"m_ambient", _m_light[2])


static func _mobile_leaves() -> bool:
	if not _on_mobile():
		return false
	var tree := Engine.get_main_loop() as SceneTree
	return tree == null or not tree.has_meta(&"no_leaf_lite")   # công cụ đo: `nolite=1` giữ shader lá đầy đủ


static func _mobile_core() -> bool:
	if not _mobile_leaves():
		return false
	var tree := Engine.get_main_loop() as SceneTree
	return tree == null or not tree.has_meta(&"no_leaf_core")   # công cụ đo: `nocore=1`


static func _mobile_bark() -> bool:
	if not _mobile_leaves():
		return false
	var tree := Engine.get_main_loop() as SceneTree
	return tree == null or not tree.has_meta(&"no_bark_lite")   # công cụ đo: `nobark=1`


## Công cụ dựng sẵn tán điện thoại (tools/build_mobile_canopies.gd) – coi như đang chạy trên điện thoại
static var force_mobile := false


## File tán / lõi tán điện thoại dựng sẵn cạnh mesh tán gốc (tools/build_mobile_canopies.gd). Tính lúc chạy thì phải đọc
## ngược mesh tán từ GPU rồi duyệt từng lá bằng GDScript – web điện thoại ~150–320 ms mỗi kiểu cây lúc vào màn.
static func baked_path(mesh: Mesh, what: String) -> String:
	var p := mesh.resource_path if mesh != null else ""
	if p == "" or p.contains("::"):
		return ""
	return "%s_mobile_%s.res" % [p.get_basename(), what]


static func _baked(mesh: Mesh, what: String) -> Mesh:
	if force_mobile:
		return null
	var bp := baked_path(mesh, what)
	return load(bp) as Mesh if bp != "" and ResourceLoader.exists(bp) else null


static func _on_mobile() -> bool:
	if force_mobile:
		return true
	if Engine.is_editor_hint():
		return false
	var sm := _settings()
	return sm != null and bool(sm.call("is_mobile"))


## Tán dùng ở mức Thấp cho tán `mesh`: tán đầy của cây kiểu mới → tán nhẹ cùng kiểu, rồi giữ 1 / LOW_KEEP số lá
static func low_canopy(mesh: Mesh) -> Mesh:
	if mesh == null:
		return null
	if _low_canopies.has(mesh):
		return _low_canopies[mesh]
	var src := mesh
	var path := mesh.resource_path
	if path.ends_with("_canopy.res") and not path.ends_with("_lite_canopy.res"):
		var lite_path := path.replace("_canopy.res", "_lite_canopy.res")
		if ResourceLoader.exists(lite_path):
			src = load(lite_path) as Mesh
	var mobile := _on_mobile()
	var keep := MOBILE_KEEP if mobile else LOW_KEEP
	var grow := MOBILE_GROW if mobile else LOW_GROW
	var tree := Engine.get_main_loop() as SceneTree
	if mobile and _mobile_core() and not (tree != null and (tree.has_meta(&"leaf_keep") or tree.has_meta(&"leaf_grow"))):
		var baked := _baked(mesh, "leaves")
		if baked != null:
			_low_canopies[mesh] = baked
			return baked
	if mobile and tree != null:   # công cụ đo (`leafkeep=` / `leafgrow=`) thử số lá / cỡ lá khác mà không phải xuất lại
		keep = int(tree.get_meta(&"leaf_keep", keep))
		grow = float(tree.get_meta(&"leaf_grow", grow))
	var out := decimate_canopy(src, keep, grow, _canopy_shape(mesh) if _mobile_core() else {}, mobile)
	_low_canopies[mesh] = out
	return out


## Giữ 1 / keep số lá của tán (mỗi lá = 4 đỉnh liền nhau, như Tree.glb và tools/tree_variant_builder.gd), phóng lá giữ
## lại quanh tâm `grow` lần. Mesh không theo bố cục 4 đỉnh / lá thì trả về nguyên mesh.
## `shape` (từ `_canopy_shape`): bỏ lá nằm lọt trong lõi đặc; `top_first`: xếp lá trên cao trước – camera nhìn từ trên xuống
## nên lá trên che lá dưới, vẽ trước thì lá dưới bị loại ở bước thử độ sâu.
static func decimate_canopy(mesh: Mesh, keep: int, grow: float, shape := {}, top_first := false) -> Mesh:
	if mesh == null or mesh.get_surface_count() != 1:
		return mesh
	var src: Array = mesh.surface_get_arrays(0)
	var v: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	if v.size() == 0 or v.size() % 4 != 0:
		return mesh
	var n: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var col: Variant = src[Mesh.ARRAY_COLOR]
	var src_idx: Variant = src[Mesh.ARRAY_INDEX]
	var nv := PackedVector3Array()
	var nn := PackedVector3Array()
	var nuv := PackedVector2Array()
	var ncol := PackedColorArray()
	var idx := PackedInt32Array()
	var picked := []   # [độ cao, chỉ số lá]
	for q in v.size() / 4:
		if (q * 7919) % keep != 0:
			continue
		var c0 := (v[q * 4] + v[q * 4 + 1] + v[q * 4 + 2] + v[q * 4 + 3]) / 4.0
		if not shape.is_empty() and _in_core(shape, c0, 0.85):
			continue
		picked.append([c0.y, q])
	if top_first:
		picked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for e: Array in picked:
		var q: int = e[1]
		var c := (v[q * 4] + v[q * 4 + 1] + v[q * 4 + 2] + v[q * 4 + 3]) / 4.0
		var base := nv.size()
		for k in 4:
			var i := q * 4 + k
			nv.append(c + (v[i] - c) * grow)
			nn.append(n[i] if n.size() > i else Vector3.UP)
			nuv.append(uv[i] if uv.size() > i else Vector2.ZERO)
			if col != null and (col as PackedColorArray).size() > i:
				ncol.append((col as PackedColorArray)[i])
		# thứ tự tam giác của lá gốc (6 chỉ số / lá) nếu đúng bố cục, không thì (0,1,2) (0,3,1) như Tree.glb
		var tri := PackedInt32Array([base, base + 1, base + 2, base, base + 3, base + 1])
		if src_idx != null and (src_idx as PackedInt32Array).size() >= (q + 1) * 6:
			var own := PackedInt32Array()
			for k in 6:
				var j: int = (src_idx as PackedInt32Array)[q * 6 + k] - q * 4
				if j < 0 or j > 3:
					own.clear()
					break
				own.append(base + j)
			if own.size() == 6:
				tri = own
		idx.append_array(tri)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = nv
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_TEX_UV] = nuv
	if ncol.size() == nv.size():
		arr[Mesh.ARRAY_COLOR] = ncol
	arr[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.surface_set_material(0, mesh.surface_get_material(0))
	return out


const CORE_RINGS := 5      # vòng ngang (không kể 2 đỉnh)
const CORE_SIDES := 8


## Dáng tán nhìn từ tâm: {"c" tâm, "h" nửa khung bao, "r" bán kính theo hướng (trong không gian khung bao = hình cầu 1)}
static func _canopy_shape(mesh: Mesh) -> Dictionary:
	if mesh == null or mesh.get_surface_count() != 1:
		return {}
	var v: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if v.size() < 160 or v.size() % 4 != 0:
		return {}
	var pts := PackedVector3Array()
	var box := AABB((v[0] + v[1] + v[2] + v[3]) / 4.0, Vector3.ZERO)
	for q in v.size() / 4:
		var p := (v[q * 4] + v[q * 4 + 1] + v[q * 4 + 2] + v[q * 4 + 3]) / 4.0
		pts.append(p)
		box = box.expand(p)
	var h := (box.size * 0.5).max(Vector3.ONE * 0.1)
	var c := box.get_center()
	var r := PackedFloat32Array()
	for d in _core_dirs():
		var along := []
		for p in pts:
			var u := (p - c) / h
			var l := u.length()
			if l > 0.01 and u.dot(d) > l * 0.86:
				along.append(l)
		along.sort()
		r.append(float(along[int(along.size() * 0.85)]) * CORE_FILL if along.size() > 2 else 0.12)
		if d.y < -0.2:
			r[-1] *= 0.72   # đáy tán thưa lá: lõi thò ra thành khối sẫm (rõ nhất ở cây thông)
	return {"c": c, "h": h, "r": r}


static func _core_dirs() -> PackedVector3Array:
	var out := PackedVector3Array([Vector3.UP])
	for i in CORE_RINGS:
		var th := PI * float(i + 1) / float(CORE_RINGS + 1)
		for k in CORE_SIDES:
			var ph := TAU * (float(k) + 0.5 * float(i % 2)) / float(CORE_SIDES)
			out.append(Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph)))
	out.append(Vector3.DOWN)
	return out


static func _in_core(shape: Dictionary, p: Vector3, k: float) -> bool:
	var u: Vector3 = (p - (shape["c"] as Vector3)) / (shape["h"] as Vector3)
	var l := u.length()
	if l < 0.01:
		return true
	var best := -2.0
	var rad := 0.0
	var dirs := _core_dirs()
	for i in dirs.size():
		var d := dirs[i].dot(u) / l
		if d > best:
			best = d
			rad = (shape["r"] as PackedFloat32Array)[i]
	return l < rad * k


## Khối đặc bên trong tán `canopy` (~80 tam giác, dùng chung mọi cây cùng kiểu)
static func core_mesh(canopy: Mesh) -> Mesh:
	if canopy == null:
		return null
	if _core_meshes.has(canopy):
		return _core_meshes[canopy]
	var baked := _baked(canopy, "core")
	if baked != null:
		_core_meshes[canopy] = baked
		return baked
	var shape := _canopy_shape(canopy)
	var out: ArrayMesh = null
	if not shape.is_empty():
		var dirs := _core_dirs()
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		for i in dirs.size():
			var h: Vector3 = shape["h"]
			v.append((shape["c"] as Vector3) + dirs[i] * (shape["r"] as PackedFloat32Array)[i] * h)
			n.append((dirs[i] / h).normalized())
		var idx := PackedInt32Array()
		var last := dirs.size() - 1
		for k in CORE_SIDES:
			var k2 := (k + 1) % CORE_SIDES
			idx.append_array([0, 1 + k, 1 + k2])
			for i in CORE_RINGS - 1:
				var a := 1 + i * CORE_SIDES
				var b := a + CORE_SIDES
				if i % 2 == 0:   # vòng dưới lệch nửa bước tới
					idx.append_array([a + k, b + k, a + k2, a + k2, b + k, b + k2])
				else:
					idx.append_array([a + k, b + k2, a + k2, a + k, b + k, b + k2])
			var e := 1 + (CORE_RINGS - 1) * CORE_SIDES
			idx.append_array([last, e + k2, e + k])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_INDEX] = idx
		out = ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_core_meshes[canopy] = out
	return out


static func leaf_scale_factor() -> float:
	return LITE_LEAF_SCALE if USE_LITE_CANOPY else 1.0


static func scale_of(s: int) -> float:
	return HEIGHTS[s] / MODEL_HEIGHT


## Transform cục bộ của hình (dùng chung với công cụ tính cỡ cây chống che khuất)
static func visual_transform(world_pos: Vector3, s: int) -> Transform3D:
	var r1 := _rand(world_pos, 12.9898)
	var r2 := _rand(world_pos, 39.3468)
	var r3 := _rand(world_pos, 73.1561)
	var off := Vector3((r1 * 2.0 - 1.0) * MAX_OFFSET, 0.0, (r2 * 2.0 - 1.0) * MAX_OFFSET)
	var k := scale_of(s)
	return Transform3D(Basis(Vector3.UP, r3 * TAU).scaled(Vector3(k, k, k)), off)


static func _rand(p: Vector3, salt: float) -> float:
	var v := sin(p.x * salt + p.z * 78.233 + salt) * 43758.5453
	return v - floorf(v)
