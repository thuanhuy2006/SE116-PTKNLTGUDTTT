@tool
class_name ForestEnemy
extends CharacterBody3D

## Lớp cha cho quái khu Rừng (GDD 5.1): sinh vật bị nhiễm – bị đánh bại thì được THANH TẨY (đổi màu, chạy đi)
## chứ không chết. Lớp con chỉ cần dựng hình (`_build_visual`) và viết đòn đánh (`_attack_*`).
##
## Vòng trạng thái chung (GDD 5.1.2): Tuần tra → Phát hiện (`detect_radius`) → Đuổi → Báo đòn (`windup_time`,
## nháy đỏ + vòng đỏ trên sàn) → Đánh → Hồi chiêu. Foxy ra xa nhà quá `leash_radius` trong `leash_time` giây
## thì quay về và hồi máu.
## Tối đa `MAX_ATTACKERS` quái cùng tấn công Foxy (token), những con khác đứng vây quanh chờ lượt.
##
## Báo đòn đọc được (chung cho mọi quái): lúc WINDUP hiện dấu "!" trên đầu (bật lên, nhấp nháy, sáng hẳn
## `ALERT_BRIGHT_TIME` giây cuối); `windup_aim_lock` giây cuối ngừng quay theo Foxy (khóa hướng). Đòn lao / húc
## dùng `show_lane()` vẽ vệt đỏ trên đất đúng hướng + quãng lao; đòn vùng dùng vòng đỏ `_ring` đúng tầm.
## Nhịp đánh chậm: `windup_scale` / `recover_scale` nhân vào thời gian báo đòn / hồi chiêu lúc chạy; sau mỗi
## lượt đánh quái phải chờ `attack_cooldown` giây mới được báo đòn tiếp (trong lúc chờ vẫn đuổi / vây quanh).
##
## Giao tiếp với Foxy:
## - Nhận đòn qua node con `HurtArea3D` (layer 5) – kiếm (`SwordHitbox`), ultimate của Foxy3D đều đi qua đây.
## - Gây sát thương bằng `hurt_player(damage)` → `HurtArea3D.take_damage` của Foxy (hoặc node `Health`).
## - Group `enemy`; `is_dead()` để ultimate bỏ qua quái đã thanh tẩy.

signal died(enemy: ForestEnemy)
signal purified(enemy: ForestEnemy)

enum State { IDLE, PATROL, CHASE, WINDUP, ATTACK, RECOVER, STUN, RETURN, DEAD }
enum SizeClass { SMALL, MEDIUM, LARGE, ELITE }

const MAX_ATTACKERS := 2
const HEALTH_PICKUP := preload("res://components/pickups/health_pickup.gd")

@export_group("Thông số")
@export var display_name := "Quái"
@export var size_class: SizeClass = SizeClass.SMALL
## Máu (1 nhát kiếm cơ bản = 1)
@export var max_hp := 20.0
## Sát thương lên Foxy mỗi đòn
@export var damage := 5
@export var move_speed := 3.5
## Tốc độ quay người (rad/s)
@export var turn_speed := 10.0
@export var gravity := 24.0

@export_group("AI")
@export var detect_radius := 7.0
## Đuổi theo tối đa xa nhà bao nhiêu (m) trước khi mất dấu
@export var leash_radius := 12.0
@export var leash_time := 4.0
@export var attack_range := 1.6
@export var windup_time := 0.5
@export var recover_time := 0.8
## Đi lang thang quanh nhà (m). 0 = đứng yên
@export var patrol_radius := 3.0
## Bị trúng đòn khi đang báo đòn thì bị ngắt (quái nhỏ) hay vẫn đánh (quái vừa / lớn)
@export var interruptible := true
## Miễn đẩy lùi (quái lớn, tinh anh)
@export var knockback_immune := false
## Thân "đặc" với Foxy (như boss Pharaoh): Foxy chạy vào không đẩy được quái, cũng không đi xuyên – bị giữ ở mép thân.
## Đòn vũ khí (kiếm, gió Quạt…) vẫn đẩy lùi theo `knockback_strength` / `knockback_immune`. Quái bay luôn cho đi bên dưới.
@export var solid_to_player := true
@export var knockback_strength := 6.0
## Chưa kích hoạt: ẩn, không xử lý (đợt quái của đấu trường, quái ban đêm)
@export var start_active := true
## Lực tách khỏi quái khác đứng chồng lên nhau (m/s ở mức chồng hoàn toàn); 0 = tắt
@export var separation_strength := 5.0
## Tối ưu: Foxy ở xa hơn bấy nhiêu mét và quái đang đứng / tuần tra thì quái "ngủ" (bỏ qua vật lý, AI).
## 0 = không bao giờ ngủ
@export var sleep_distance := 34.0

@export_group("Nhịp đánh")
## Thông số cân bằng của loại quái (máu, sát thương, tốc độ đánh…). Để trống → tự nạp
## `res://data/enemies/<vùng>/<tên script>.tres` (STATS_DIR; <vùng> = thư mục chứa script: forest, desert…). Có file thì các số trong file THẮNG số đặt trong scene
## và bỏ qua windup_scale / recover_scale bên dưới. Chỉnh tốc độ tấn công từng loại quái: mở file .tres đó.
@export var stats: EnemyStats
## Tắt để con quái này giữ số đặt tay trong scene (không lấy file thông số của loại)
@export var use_type_stats := true
## (Chỉ dùng khi KHÔNG có file thông số) Nhân thời gian báo đòn lúc chạy – báo đòn lâu, dễ đọc hơn
@export var windup_scale := 1.35
## Nhân thời gian hồi chiêu sau đòn lúc chạy
@export var recover_scale := 1.5
## Báo đòn tối thiểu (s) sau khi nhân (GDD: 0,4 – 1,0 s → lấy đầu chậm)
@export var min_windup := 0.6
## Sau mỗi lượt đánh (hết RECOVER / STUN) phải chờ bấy nhiêu giây mới báo đòn tiếp; trong lúc chờ vẫn đuổi / vây
@export var attack_cooldown := 0.8
## Giây cuối lúc báo đòn ngừng quay theo Foxy (khóa hướng) – lướt ngang lúc này là né
@export var windup_aim_lock := 0.15

@export_group("Model")
## Phóng to cả con quái (hình + va chạm + vùng nhận đòn + tầm đánh) – 12/2026 góp ý playtest "quái nhỏ, dễ thương quá".
## Lớp con đặt trong _init (quái rừng 1,2–1,4); 1 = giữ nguyên. File thông số của loại có `size_scale` > 0
## thì số đó THẮNG số này (xem `base_scale()`).
@export var visual_scale := 1.0
## Quái tinh anh (size_class ELITE) to thêm hệ số này (12/2026: tinh anh trông nhỏ so với quái thường / lớn).
## Hằng số – không lưu vào scene, nên mọi con tinh anh đã đặt trong map đều nhận. Boss ghi đè `size_boost()` = 1.
const ELITE_SIZE_BOOST := 1.8
## Dấu hiệu bị nhiễm (0..1): viền tím phát sáng + gân tím chạy trên thân (shader enemy_tint) và cụm tinh thể tím trên lưng
## (quái dùng model). Tan đi khi thanh tẩy.
@export_range(0.0, 1.0) var infection := 0.0
## Quầng sáng quanh mắt phát sáng của model (12/2026, phong cách hung tợn): mắt quái nhỏ vài px ở góc camera
## top-down, quầng sáng (billboard, bám xương Head) giữ "hai đốm mắt rực" đọc được từ xa. 0 = tắt.
@export var eye_glare := 1.0
## Model 3D (.glb có AnimationPlayer với các clip Idle, Move, Alert, Telegraph, Attack, Hurt, Stun, Faint, Flee…).
## Để trống → dựng hình bằng code (`_build_visual`). Lớp con đặt mặc định trong `_init`.
@export_file("*.glb", "*.tscn") var model_path := ""
@export var model_scale := 1.0
@export var model_offset := Vector3.ZERO

@export_group("Rơi đồ")
## Tỉ lệ rơi bình máu (GDD: 15% với quái thường)
@export_range(0.0, 1.0) var heal_drop_chance := 0.15
## Chết thì rơi nguyên liệu của loại quái này (`GameMaterials`); tắt cho quái không được tính (ví dụ quái gọi ra trong test)
@export var drops_material := true
## Số nguyên liệu rơi; −1 = theo bảng `GameMaterials.DROPS`
@export var material_drop := -1

var hp := 20.0
var state: State = State.IDLE
var home := Vector3.ZERO
var _asleep := false
var _sleep_check := 0.0
var active := true

var _state_time := 0.0
var _player: Node3D
var _has_token := false
var _facing := 0.0          # góc quay quanh Y (rad), model nhìn về +Z
var _target_facing := 0.0
var _patrol_target := Vector3.ZERO
var _away_time := 0.0
var _knock := Vector3.ZERO
var _ignored_player: Node3D     # Foxy đã được bỏ khỏi va chạm của quái này
var _freeze := 0.0          # hitstop
## Làm chậm (apply_slow) – CHỈ có tác dụng khi run Endless đang chạy (Mảnh Băng Giá, Búa Mốc 1);
## Cốt truyện bỏ qua để không đổi cân bằng. endless_slow_mult = hệ số tốc độ di chuyển còn lại (0,55 = chậm 45%).
var endless_slow_timer := 0.0
var endless_slow_mult := 1.0
var _stagger := 0.0

var visual: Node3D          # gốc hình (xoay theo hướng nhìn)
var body_pivot: Node3D      # phần thân (nhún, rung)
var _materials: Array[StandardMaterial3D] = []
var _base_colors: Array[Color] = []
var _flash := 0.0
var _flash_color := Color.WHITE
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _bar: Node3D
var _bar_fill: MeshInstance3D
var _hurt_area: HurtArea3D
## Model + AnimationPlayer (khi có model_path)
var model: Node3D
var anim: AnimationPlayer
var _anim_lock := 0.0
var _tint_mat: ShaderMaterial
var _dark_mat: ShaderMaterial
const TINT_SHADER := preload("res://assets/shaders/enemy_tint.gdshader")
const DARK_SHADER := preload("res://assets/shaders/enemy_infect_darken.gdshader")
## Dấu "!" sáng hẳn bấy nhiêu giây cuối trước khi ra đòn
const ALERT_BRIGHT_TIME := 0.2
const ALERT_COLOR := Color(1.0, 0.35, 0.1)
const ALERT_BRIGHT_COLOR := Color(1.0, 0.95, 0.35)
const LANE_COLOR := Color(1, 0.15, 0.1)
## Báo đòn: dấu "!" trên đầu, vệt đỏ đòn lao; hồi đòn
var _alert_sign: Label3D
var _alert_shown := false
var _warn_lane: MeshInstance3D
var _warn_lane_mat: StandardMaterial3D
var _attack_cd := 0.0
var _pace_applied := false
var _base_scale := -1.0

static var _attackers: Array[int] = []
static var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	var old_vis := get_node_or_null("Visual")
	if old_vis != null:
		remove_child(old_vis)
		old_vis.free()
	if Engine.is_editor_hint():
		# Trong editor chỉ dựng hình để nhìn thấy khi thiết kế màn
		set_physics_process(false)
		visual = Node3D.new()
		visual.name = "Visual"
		visual.scale = Vector3.ONE * total_scale()
		add_child(visual)
		body_pivot = Node3D.new()
		body_pivot.name = "Body"
		visual.add_child(body_pivot)
		if not _build_model():
			_build_visual()
		return
	add_to_group("enemy")
	add_to_group("forest_enemy")
	collision_layer = 4       # layer 3: Enemy
	collision_mask = 1        # va chạm với World
	floor_max_angle = deg_to_rad(50)
	_apply_pace()
	# thân to hơn → giữ khoảng hở giữa mép thân và Foxy như cũ
	attack_range += (total_scale() - 1.0) * body_radius()
	hp = max_hp
	home = global_position
	_patrol_target = home
	_facing = rotation.y
	rotation.y = 0.0
	_target_facing = _facing
	_build_body()
	visual = Node3D.new()
	visual.name = "Visual"
	visual.scale = Vector3.ONE * total_scale()
	add_child(visual)
	body_pivot = Node3D.new()
	body_pivot.name = "Body"
	visual.add_child(body_pivot)
	if not _build_model():
		_build_visual()
	else:
		if infection > 0.0:
			_add_model_crystals()
		if eye_glare > 0.0 and not Engine.is_editor_hint():
			_add_eye_glare()
	_build_fx()
	visual.rotation.y = _facing
	_collect_materials(visual)
	_build_ring()
	_build_bar()
	set_active(start_active)


# ---------- Dựng chung ----------

## Bán kính / chiều cao thân (lớp con ghi đè)
func body_radius() -> float:
	return 0.4

func body_height() -> float:
	return 0.8


## Hệ số to thêm theo loại: tinh anh ×ELITE_SIZE_BOOST, còn lại 1. Boss / quái đặc biệt ghi đè.
func size_boost() -> float:
	return ELITE_SIZE_BOOST if size_class == SizeClass.ELITE else 1.0


## Cỡ theo loại: `size_scale` trong file thông số (`data/enemies/...`) nếu > 0, không thì `visual_scale`.
## Chỉ đọc file (không gán `stats`) để mở màn trong editor không làm bẩn scene.
func base_scale() -> float:
	if _base_scale < 0.0:
		_base_scale = visual_scale
		if use_type_stats:
			var st: EnemyStats = stats
			if st == null:
				var sp := String(get_script().resource_path)
				var path := STATS_DIR + sp.get_base_dir().get_file() + "/" + sp.get_file().get_basename() + ".tres"
				if ResourceLoader.exists(path):
					st = load(path) as EnemyStats
			if st and st.size_scale > 0.0:
				_base_scale = st.size_scale
	return _base_scale


## Tổng hệ số phóng to = `base_scale()` × `size_boost()`.
func total_scale() -> float:
	return base_scale() * size_boost()


## Bán kính / chiều cao thật sau khi phóng to (`total_scale()`) – dùng cho va chạm, thanh máu, dấu "!", tách bầy…
func scaled_radius() -> float:
	return body_radius() * total_scale()

func scaled_height() -> float:
	return body_height() * total_scale()


func _build_body() -> void:
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = scaled_radius()
	cap.height = maxf(scaled_height(), scaled_radius() * 2.0)
	cs.shape = cap
	cs.position.y = cap.height / 2.0
	add_child(cs)
	_hurt_area = HurtArea3D.new()
	_hurt_area.name = "HurtArea3D"
	_hurt_area.collision_layer = 16   # layer 5: SwordHitbox của Foxy quét layer này
	_hurt_area.collision_mask = 0
	_hurt_area.monitoring = false
	var hs := CollisionShape3D.new()
	hs.name = "CollisionShape3D"
	var sph := SphereShape3D.new()
	sph.radius = scaled_radius() + 0.25
	hs.shape = sph
	hs.position.y = scaled_height() * 0.5 + hurt_offset_y()
	_hurt_area.add_child(hs)
	_hurt_area.hurt.connect(_on_hurt)
	add_child(_hurt_area)


## Độ cao thêm của vùng nhận đòn (quái bay ghi đè)
func hurt_offset_y() -> float:
	return 0.0


## Nạp model .glb vào `body_pivot` (nếu có `model_path`). Trả về false nếu không có model → dựng bằng code.
func _build_model() -> bool:
	if model_path == "" or not ResourceLoader.exists(model_path):
		return false
	var ps := load(model_path) as PackedScene
	if ps == null:
		return false
	model = ps.instantiate() as Node3D
	model.name = "Model"
	model.scale = Vector3.ONE * model_scale
	model.position = model_offset
	body_pivot.add_child(model)
	var aps := model.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		anim = aps[0] as AnimationPlayer
		anim.playback_default_blend_time = 0.12
		if anim.has_animation(&"Idle"):
			anim.play(&"Idle")
	_use_vertex_colors(model)
	if not Engine.is_editor_hint():
		# Lớp phủ màu riêng từng con (material của .glb dùng chung giữa các con cùng loại)
		_tint_mat = ShaderMaterial.new()
		_tint_mat.shader = TINT_SHADER
		_tint_mat.set_shader_parameter("infection", infection)
		_tint_mat.set_shader_parameter("seed", randf() * 10.0)
		var over: Material = _tint_mat
		if infection > 0.0:
			# nhiễm: nhuộm tối ngả tím trước (nhân màu), rồi cộng gân / viền sáng (next_pass) – bớt vẻ dễ thương
			_dark_mat = ShaderMaterial.new()
			_dark_mat.shader = DARK_SHADER
			_dark_mat.set_shader_parameter("amount", infection)
			_dark_mat.next_pass = _tint_mat
			over = _dark_mat
		for m in model.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).material_overlay = over
	return true


## Model quái (đại tu 11/2026) nướng bóng khe + loang sáng tối vào màu đỉnh (COLOR_0). Trình nhập glTF của
## Godot không tự nhân màu đỉnh vào albedo → bật cờ trên material (dùng chung giữa các con cùng loại – chỉ
## đổi một lần, cùng giá trị cho mọi con nên an toàn). Chạy cả trong editor để nhìn đúng khi dựng màn.
static func _use_vertex_colors(root: Node) -> void:
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (m as MeshInstance3D).mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as BaseMaterial3D
			if mat and not mat.vertex_color_use_as_albedo:
				mat.vertex_color_use_as_albedo = true


## Hiệu ứng riêng của lớp con không thuộc thân (vệt báo hướng lao…) – dựng cả khi dùng model
func _build_fx() -> void:
	pass


## Lớp con dựng hình vào `body_pivot` bằng add_part()
func _build_visual() -> void:
	add_part(SphereMesh.new(), Color(0.6, 0.4, 0.7), Vector3(0, 0.4, 0), Vector3.ONE * 0.8)


## Thêm một khối hình vào thân. `parent` mặc định là body_pivot.
func add_part(mesh: Mesh, color: Color, pos: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO,
		parent: Node3D = null, emissive := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emissive
	mi.material_override = m
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	(parent if parent else body_pivot).add_child(mi)
	return mi


static func sphere(r := 0.5, segs := 10) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = maxi(segs / 2, 3)
	return s


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func cone(r: float, h: float, segs := 6) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return c


## Quái dùng model: cụm 3 tinh thể tím mọc trên lưng (đỉnh khối bao của model, lệch về sau) – dấu hiệu bị nhiễm
func _add_model_crystals() -> void:
	var ab := AABB()
	var first := true
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var t := _rel_transform(mi, body_pivot)
		var b := t * mi.get_aabb()
		ab = b if first else ab.merge(b)
		first = false
	if first:
		return
	# mọc ra từ lưng (75% chiều cao, lệch hẳn về sau – model nhìn về +Z), không cắm trên đỉnh đầu như vương miện
	var y := ab.position.y + ab.size.y * 0.72
	var cz := ab.get_center().z - ab.size.z * 0.22
	var cx := ab.get_center().x
	var k := clampf(minf(ab.size.y, ab.size.z) * 0.3, 0.12, 0.36)
	var col := Color(0.42, 0.08, 0.78)
	add_part(cone(k * 0.32, k, 5), col, Vector3(cx, y, cz), Vector3.ONE, Vector3(-0.7, 0, 0), null, 1.6).add_to_group("infection")
	add_part(cone(k * 0.26, k * 0.75, 5), col, Vector3(cx - k * 0.3, y - k * 0.12, cz + k * 0.25), Vector3.ONE,
		Vector3(-0.55, 0, 0.5), null, 1.6).add_to_group("infection")
	add_part(cone(k * 0.22, k * 0.6, 5), col, Vector3(cx + k * 0.3, y - k * 0.15, cz - k * 0.2), Vector3.ONE,
		Vector3(-0.85, 0, -0.45), null, 1.6).add_to_group("infection")


## Biến đổi của `n` so với `root` (không cần ở trong cây – dựng lúc _ready trước khi tính global)
static func _rel_transform(n: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != root:
		if c is Node3D:
			t = (c as Node3D).transform * t
		c = c.get_parent()
	return t


## Vật liệu mắt phát sáng trong model (tên vật liệu của script sinh model `chibi_monsters.py`)
const EYE_GLARE_MATS := ["EyeGlow", "WolfEye", "LavaEye"]
static var _glare_tex: Texture2D


## Quầng sáng mắt: mỗi cụm đỉnh của vật liệu mắt (tách trái / phải theo dấu x) → 1 tấm billboard mờ dần ra mép
## đặt trước mắt, gắn BoneAttachment3D của xương "Head" (theo đầu khi chạy clip). Thuộc group "infection"
## → co lại khi thanh tẩy như tinh thể.
func _add_eye_glare() -> void:
	var sks := model.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return
	var sk := sks[0] as Skeleton3D
	var bone := sk.find_bone("Head")
	var att: Node3D = sk
	var bone_rest := Transform3D.IDENTITY
	if bone >= 0:
		var ba := BoneAttachment3D.new()
		ba.name = "EyeGlare"
		ba.bone_idx = bone
		sk.add_child(ba)
		att = ba
		bone_rest = sk.get_bone_global_rest(bone)
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.skeleton.is_empty():
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null or not EYE_GLARE_MATS.has(mat.resource_name):
				continue
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			var to_sk := _rel_transform(mi, sk)
			for side in [-1.0, 1.0]:
				var lo := Vector3.INF
				var hi := -Vector3.INF
				for v in verts:
					if (v.x >= 0.0) == (side > 0.0):
						lo = lo.min(v)
						hi = hi.max(v)
				if lo.x == INF:
					continue
				var r := maxf((hi - lo).x, (hi - lo).y) * 0.5
				var pos := (lo + hi) * 0.5 + Vector3(0, 0, r * 0.8)   # model nhìn +Z: nhô ra trước mặt mắt
				_make_glare(att, bone_rest.affine_inverse() * (to_sk * pos), r, mat.emission)


func _make_glare(parent: Node3D, pos: Vector3, r: float, col: Color) -> void:
	if _glare_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.25, Color(1, 1, 1, 0.55))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		_glare_tex = gt
	var q := QuadMesh.new()
	q.size = Vector2.ONE * r * 4.2 * eye_glare
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = _glare_tex
	m.albedo_color = Color(col.r, col.g, col.b, 0.9)   # trộn thường (không cộng): giữ đúng màu mắt trên nền sáng
	m.disable_receive_shadows = true
	m.disable_fog = true
	var g := MeshInstance3D.new()
	g.name = "Glare"
	g.mesh = q
	g.material_override = m
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.position = pos
	g.add_to_group("infection")
	parent.add_child(g)


## Tinh thể tím ngoài hành tinh bám trên lưng (dấu hiệu bị nhiễm, tắt khi thanh tẩy)
func add_crystal(pos: Vector3, size := 0.25, tilt := Vector3.ZERO) -> MeshInstance3D:
	var c := add_part(cone(size * 0.45, size, 5), Color(0.75, 0.25, 1.0), pos, Vector3.ONE, tilt, null, 1.2)
	c.add_to_group("infection")
	return c


func _collect_materials(n: Node) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).material_override is StandardMaterial3D:
		var m := (n as MeshInstance3D).material_override as StandardMaterial3D
		_materials.append(m)
		_base_colors.append(m.albedo_color)
	for c in n.get_children():
		_collect_materials(c)


func _build_ring() -> void:
	_ring = MeshInstance3D.new()
	_ring.name = "WarnRing"
	var t := TorusMesh.new()
	t.inner_radius = 0.85
	t.outer_radius = 1.0
	t.rings = 24
	t.ring_segments = 4
	_ring.mesh = t
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(1, 0.15, 0.1, 0.85)
	_ring_mat.no_depth_test = false
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = 0.05
	_ring.scale = Vector3(1, 0.05, 1) * 0.01
	_ring.visible = false
	add_child(_ring)


func _build_bar() -> void:
	_bar = Node3D.new()
	_bar.name = "HpBar"
	_bar.position.y = scaled_height() + hurt_offset_y() + 0.55
	add_child(_bar)
	var bg := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 0.12)
	bg.mesh = q
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(0.08, 0.05, 0.1)
	bm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bm.no_depth_test = true
	bm.render_priority = 30
	bg.material_override = bm
	_bar.add_child(bg)
	_bar_fill = MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(0.94, 0.07)
	_bar_fill.mesh = q2
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(0.95, 0.3, 0.55) if size_class != SizeClass.ELITE else Color(1.0, 0.6, 0.15)
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.no_depth_test = true
	fm.render_priority = 31
	_bar_fill.material_override = fm
	_bar.add_child(_bar_fill)
	_bar.scale = Vector3.ONE * (1.4 if size_class == SizeClass.ELITE else 1.0)
	_bar.visible = false


func _update_bar() -> void:
	var k := clampf(hp / max_hp, 0.0, 1.0)
	# Quái lớn / tinh anh luôn hiện thanh máu; quái nhỏ chỉ hiện khi đã bị thương
	_bar.visible = state != State.DEAD and active and (size_class >= SizeClass.LARGE or k < 0.999)
	(_bar_fill.mesh as QuadMesh).size.x = 0.94 * maxf(k, 0.001)
	_bar_fill.position.x = 0.0


## Nhân windup / recover theo `windup_scale` / `recover_scale` (một lần, chỉ lúc chạy)
func _apply_pace() -> void:
	if _pace_applied or Engine.is_editor_hint():
		return
	_pace_applied = true
	var st := type_stats()
	if st:
		max_hp = st.max_hp
		damage = st.damage
		move_speed = st.move_speed
		detect_radius = st.detect_radius
		windup_time = st.real_windup()
		recover_time = st.real_recover()
		attack_cooldown = st.real_cooldown()
		return
	windup_time = maxf(windup_time * windup_scale, min_windup)
	recover_time = recover_time * recover_scale


const STATS_DIR := "res://data/enemies/"


## File thông số của loại quái này: `stats` gán tay, không thì `data/enemies/<vùng>/<tên script>.tres` – <vùng> là
## thư mục chứa script (forest / desert / swamp / mountain). Null nếu không có hoặc con này tắt `use_type_stats`.
func type_stats() -> EnemyStats:
	if not use_type_stats:
		return null
	if stats:
		return stats
	var sp := String(get_script().resource_path)
	var path := STATS_DIR + sp.get_base_dir().get_file() + "/" + sp.get_file().get_basename() + ".tres"
	if ResourceLoader.exists(path):
		stats = load(path) as EnemyStats
	return stats


# ---------- Báo đòn: dấu "!" và vệt đỏ (lớp con gọi được) ----------

## Độ cao dấu "!" (trên thanh máu)
func alert_height() -> float:
	return scaled_height() + hurt_offset_y() + 0.9


func _ensure_alert() -> void:
	if _alert_sign != null or Engine.is_editor_hint():
		return
	_alert_sign = Label3D.new()
	_alert_sign.name = "AlertSign"
	_alert_sign.text = "!"
	_alert_sign.font_size = 128
	_alert_sign.pixel_size = 0.0055
	_alert_sign.outline_size = 30
	_alert_sign.outline_modulate = Color(0.15, 0.02, 0.0)
	_alert_sign.modulate = ALERT_COLOR
	_alert_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert_sign.no_depth_test = true
	_alert_sign.shaded = false
	_alert_sign.double_sided = true
	_alert_sign.render_priority = 40
	_alert_sign.outline_render_priority = 39
	_alert_sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_alert_sign.position.y = alert_height()
	_alert_sign.visible = false
	add_child(_alert_sign)


func _alert_base_scale() -> float:
	match size_class:
		SizeClass.LARGE:
			return 1.3
		SizeClass.ELITE:
			return 1.5
	return 1.0


## Hiện / cập nhật dấu "!" – `elapsed`: giây từ lúc bắt đầu báo đòn (bật lên), `remaining`: giây còn lại tới
## lúc ra đòn (≤ ALERT_BRIGHT_TIME thì sáng hẳn, to hơn). Lớp cha tự gọi mỗi frame trong WINDUP; lớp con gọi
## thêm khi báo đòn ngoài WINDUP (ví dụ khựng giữa 2 cú vồ của sói) rồi `hide_alert()` lúc ra đòn.
func show_alert(elapsed: float, remaining: float) -> void:
	_ensure_alert()
	if _alert_sign == null:
		return
	var newly_shown := not _alert_shown
	_alert_sign.visible = true
	_alert_shown = true
	if newly_shown:
		Sfx.play_3d(&"enemy_alert", global_position, -2.5, 0.06)
	var base := _alert_base_scale()
	var pop := clampf(elapsed / 0.12, 0.0, 1.0)
	var s := base * pop * 1.25
	var bright := remaining <= ALERT_BRIGHT_TIME
	if bright:
		_alert_sign.modulate = ALERT_BRIGHT_COLOR
		s = base * 1.3
	else:
		_alert_sign.modulate = ALERT_COLOR
		if pop >= 1.0:
			s = base * (1.0 + 0.1 * sin(elapsed * 18.0))
	_alert_sign.scale = Vector3.ONE * maxf(s, 0.01)
	_alert_sign.position.y = alert_height() + (0.08 if bright else 0.0)


func hide_alert() -> void:
	_alert_shown = false
	if _alert_sign:
		_alert_sign.visible = false


## Dấu "!" đang hiện (cho test / HUD)
func is_alert_visible() -> bool:
	return _alert_sign != null and _alert_sign.visible


## Đang trong `windup_aim_lock` giây cuối của báo đòn (đã khóa hướng)
func windup_locked() -> bool:
	return state == State.WINDUP and _state_time >= windup_time - windup_aim_lock


## Vệt đỏ trên đất phía trước quái (con của `visual` nên xoay theo hướng nhìn): dài `length` m tính từ `start` m
## trước tâm, rộng `width` m. `grow` 0..1: phần vệt đã hiện (dài dần khi gồng); `locked`: sáng hẳn.
## Dùng cho đòn lao / húc / mổ / bắn thẳng: gọi mỗi frame trong `_windup_update`; tự ẩn khi rời WINDUP
## (hoặc gọi `hide_lane()`).
func show_lane(length: float, width: float, grow := 1.0, locked := false, start := 0.0) -> void:
	if Engine.is_editor_hint() or visual == null:
		return
	if _warn_lane == null:
		_warn_lane = MeshInstance3D.new()
		_warn_lane.name = "WarnLane"
		_warn_lane.mesh = box(Vector3(1.0, 0.02, 1.0))
		_warn_lane_mat = StandardMaterial3D.new()
		_warn_lane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_warn_lane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_warn_lane_mat.albedo_color = Color(LANE_COLOR.r, LANE_COLOR.g, LANE_COLOR.b, 0.35)
		_warn_lane.material_override = _warn_lane_mat
		_warn_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.add_child(_warn_lane)
	var l := maxf(length * clampf(grow, 0.05, 1.0), 0.05)
	_warn_lane.visible = true
	_warn_lane.scale = Vector3(maxf(width, 0.05), 1.0, l)
	_warn_lane.position = Vector3(0, 0.06, start + l * 0.5)
	_warn_lane_mat.albedo_color.a = 0.7 if locked else 0.3 + 0.12 * sin(_state_time * 30.0)


func hide_lane() -> void:
	if _warn_lane:
		_warn_lane.visible = false


## Vòng đỏ rời trên đất (top_level, lớp con tự đặt global_position / scale) – cho đòn có nhiều điểm rơi
## (phun quạt…). Tạo ẩn sẵn, dùng chung material với `_ring`.
func make_ground_ring(radius := 1.0) -> MeshInstance3D:
	var r := MeshInstance3D.new()
	r.name = "GroundRing"
	var t := TorusMesh.new()
	t.inner_radius = 0.85
	t.outer_radius = 1.0
	t.rings = 24
	t.ring_segments = 4
	r.mesh = t
	r.material_override = _ring_mat
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.top_level = true
	r.scale = Vector3(radius, 0.05, radius)
	r.visible = false
	add_child(r)
	return r


## Còn đang chờ hồi đòn sau lượt đánh trước → chưa được báo đòn
func attack_on_cooldown() -> bool:
	return _attack_cd > 0.0


# ---------- Kích hoạt ----------

func set_active(on: bool) -> void:
	active = on
	visible = on
	set_physics_process(on)
	collision_layer = 4 if on else 0
	_hurt_area.collision_layer = 16 if on else 0
	if not on:
		_release_token()
		state = State.IDLE
		if _ring:
			_ring.visible = false
		hide_alert()
		hide_lane()
	_update_bar()


## Hiện ra kèm hiệu ứng (đợt quái đấu trường, quái ban đêm)
func spawn_in() -> void:
	set_active(true)
	visual.scale = Vector3.ONE * 0.05
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
		.tween_property(visual, "scale", Vector3.ONE * total_scale(), 0.45)
	_burst(Color(0.75, 0.3, 1.0), 10)


func is_dead() -> bool:
	return state == State.DEAD


# ---------- Vòng xử lý ----------

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	# Ngủ khi Foxy ở xa (kiểm tra ~2,5 lần / giây cho nhẹ)
	_sleep_check -= delta
	if _sleep_check <= 0.0:
		_sleep_check = randf_range(0.3, 0.5)
		_asleep = false
		if sleep_distance > 0.0 and (state == State.IDLE or state == State.PATROL):
			var p := _find_player()
			_asleep = p != null and global_position.distance_squared_to(p.global_position) > sleep_distance * sleep_distance
	# Ngủ: dừng hẳn AnimationPlayer (không tính khung xương), bỏ qua AI + va chạm
	if anim and anim.active == _asleep:
		anim.active = not _asleep
	if _asleep:
		return
	_hold_player_outside(delta)
	if _freeze > 0.0:
		_freeze -= delta
		return
	if endless_slow_timer > 0.0:
		endless_slow_timer -= delta
		if endless_slow_timer <= 0.0:
			endless_slow_mult = 1.0
	_state_time += delta
	if _attack_cd > 0.0:
		_attack_cd -= delta
	if global_position.y < home.y - 12.0:
		# Rơi khỏi bản đồ (bị đẩy xuống vực): về chỗ cũ
		global_position = home
		velocity = Vector3.ZERO
		_knock = Vector3.ZERO
		_release_token()
		_set_state(State.IDLE)
	_player = _find_player()
	_flash_update(delta)
	if _stagger > 0.0:
		_stagger -= delta

	var want := Vector3.ZERO
	match state:
		State.IDLE, State.PATROL:
			want = _do_patrol(delta)
		State.CHASE:
			want = _do_chase(delta)
		State.WINDUP:
			want = Vector3.ZERO
			_windup_update(delta)
			show_alert(_state_time, windup_time - _state_time)
			if _state_time >= windup_time:
				_set_state(State.ATTACK)
				_attack_start()
		State.ATTACK:
			want = _attack_update(delta)
		State.RECOVER:
			want = Vector3.ZERO
			if _state_time >= recover_time:
				_release_token()
				_set_state(State.CHASE if _player_in_range(detect_radius * 1.5) else State.RETURN)
		State.STUN:
			want = Vector3.ZERO
			_stun_update(delta)
			if _state_time >= stun_duration():
				_release_token()
				_set_state(State.CHASE)
		State.RETURN:
			want = _do_return(delta)

	_move(want, delta)
	_update_facing(delta)
	if model:
		_anim_update(delta, Vector2(velocity.x, velocity.z).length())
	else:
		_animate(delta, Vector2(velocity.x, velocity.z).length())


func _set_state(s: State) -> void:
	if state == State.WINDUP and s != State.WINDUP:
		_ring.visible = false
	if s != State.WINDUP:
		if _alert_shown:
			hide_alert()
		hide_lane()
	# Hết một lượt đánh (hồi chiêu / choáng xong) → chờ hồi đòn mới được báo đòn tiếp
	if (state == State.RECOVER or state == State.STUN) and s != state:
		_attack_cd = attack_cooldown
	# choáng → vòng sao quay trên đầu (thay dòng chữ "… – choáng!"); quái tự có sao riêng (Lợn rừng: _stars) thì thôi
	if s == State.STUN and state != State.STUN and not ("_stars" in self):
		StunStars.attach(self, alert_height() - 0.35)
	state = s
	_state_time = 0.0


func _move(want: Vector3, delta: float) -> void:
	if uses_gravity():
		if not is_on_floor():
			velocity.y -= gravity * delta
		elif velocity.y < 0.0:
			velocity.y = 0.0
	if knockback_immune:
		_knock = Vector3.ZERO
	if _knock.length_squared() > 0.01:
		velocity.x = _knock.x
		velocity.z = _knock.z
		_knock = _knock.move_toward(Vector3.ZERO, 30.0 * delta)
	elif state != State.ATTACK or not attack_controls_velocity():
		var h := want
		if h.length_squared() > 0.0001 and not _ground_ahead(h.normalized()):
			h = Vector3.ZERO
		var cur := Vector3(velocity.x, 0, velocity.z).move_toward(h, 30.0 * delta)
		velocity.x = cur.x
		velocity.z = cur.z
		if h.length_squared() > 0.01:
			face(h)
	if separation_strength > 0.0:
		_apply_separation()
	_stop_at_player()
	# Đang bị làm chậm (Endless): chỉ thu nhỏ quãng đi khung này, giữ vận tốc gốc cho khung sau (không dồn hệ số)
	var slowed := endless_slow_timer > 0.0 and endless_slow_mult < 1.0 and _knock.length_squared() <= 0.01
	if slowed:
		velocity.x *= endless_slow_mult
		velocity.z *= endless_slow_mult
	move_and_slide()
	if slowed:
		velocity.x /= endless_slow_mult
		velocity.z /= endless_slow_mult


## Làm chậm `duration` giây, tốc độ còn `mult` (Foxy3D.apply_enemy_slow gọi). No-op ở Cốt truyện.
func apply_slow(duration: float, mult: float) -> void:
	if duration <= 0.0 or not _endless_active():
		return
	var m := clampf(mult, 0.1, 1.0)
	endless_slow_mult = minf(endless_slow_mult, m) if endless_slow_timer > 0.0 else m
	endless_slow_timer = maxf(endless_slow_timer, duration)


## Run Endless đang chạy? Tra autoload qua cây (không dùng định danh toàn cục – script này chạy được với --script).
func _endless_active() -> bool:
	if not is_inside_tree():
		return false
	var erm := get_tree().root.get_node_or_null("EndlessRunManager")
	return erm != null and bool(erm.get("is_active"))


static var _sep_frame := -1
static var _sep_list: Array = []


## Tách khỏi quái khác đang đứng chồng lên nhau (quái không va chạm nhau – tránh kẹt đội hình nhưng không để dính
## làm một): bỏ phần vận tốc đi vào con kia + đẩy ra, mạnh dần khi càng chồng sâu; quái khác tầng (bay / dưới vực) bỏ qua.
func _apply_separation() -> void:
	var fr := Engine.get_physics_frames()
	if fr != _sep_frame:
		_sep_frame = fr
		_sep_list = get_tree().get_nodes_in_group("enemy")
	var push := Vector3.ZERO
	var v := Vector3(velocity.x, 0, velocity.z)
	for o in _sep_list:
		if o == self or not is_instance_valid(o) or not (o is ForestEnemy):
			continue
		var e := o as ForestEnemy
		if not e.active or e.state == State.DEAD:
			continue
		var dv := global_position - e.global_position
		if absf(dv.y) > 1.5:
			continue
		dv.y = 0.0
		var r := scaled_radius() + e.scaled_radius() + 0.3
		var l := dv.length()
		if l >= r:
			continue
		if l < 0.01:
			dv = Vector3(cos(get_instance_id() % 628 * 0.01), 0, sin(get_instance_id() % 628 * 0.01))
			l = 0.01
		var n := dv / l
		var into := v.dot(n)
		if into < 0.0:
			v -= n * into
		push += n * sqrt((r - l) / r)
	v += push * separation_strength
	velocity.x = v.x
	velocity.z = v.z


## Bán kính thân Foxy (m) và tốc độ tối đa đẩy Foxy ra khỏi thân quái (m/s)
const PLAYER_RADIUS := 0.45
const PLAYER_PUSH_SPEED := 14.0


## Foxy có đang chạm thân quái không (tính thêm `margin` m)
func touching_player(margin := 0.0) -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	var d := _player.global_position - global_position
	return d.y < scaled_height() and d.y > -1.9 		and Vector2(d.x, d.z).length() < scaled_radius() + PLAYER_RADIUS + margin


## Giống boss Pharaoh: quái không va chạm với Foxy (nếu có thì Foxy lấn vào là quái bị hất lùi), thay vào đó Foxy bị
## giữ ở ngoài thân. Đang lướt / chiêu cuối thì cho xuyên qua (né đòn, thoát khi bị vây) rồi trượt ra mép.
func _hold_player_outside(delta: float) -> void:
	_player = _find_player()
	if _player == null:
		return
	if _player != _ignored_player and _player is PhysicsBody3D:
		add_collision_exception_with(_player)
		_ignored_player = _player
	# Chui dưới đất / lặn (không đánh trúng được) thì cũng không chắn
	if not solid_to_player or not uses_gravity() or not active or _hurt_area.collision_layer == 0 or not touching_player():
		return
	if not (_player is CharacterBody3D) or _player_passes_through():
		return
	var d := _player.global_position - global_position
	d.y = 0.0
	var l := d.length()
	var n := d / l if l > 0.01 else forward()
	var depth := scaled_radius() + PLAYER_RADIUS - l
	var body := _player as CharacterBody3D
	# Đẩy bằng move_and_collide để không ép Foxy xuyên vách; gặp dốc thì trượt theo mặt dốc
	var hit := body.move_and_collide(n * minf(depth, PLAYER_PUSH_SPEED * delta))
	if hit:
		body.move_and_collide(hit.get_remainder().slide(hit.get_normal()))


func _player_passes_through() -> bool:
	if bool(_player.get("cinematic_lock")):
		return true
	var f: Variant = _player.get("fsm")
	if f == null or f.current_state == null:
		return false
	return String(f.current_state.name).to_lower() in ["dash", "attack_dash", "ultimate", "dead"]


## Quái không lấn vào Foxy: bỏ phần vận tốc hướng vào người khi đã chạm (thay cho va chạm vật lý)
func _stop_at_player() -> void:
	if not solid_to_player or not uses_gravity() or not touching_player():
		return
	var n := global_position - _player.global_position
	n.y = 0.0
	if n.length_squared() < 0.0001:
		return
	n = n.normalized()
	var into := velocity.x * n.x + velocity.z * n.z
	if into < 0.0:
		velocity.x -= n.x * into
		velocity.z -= n.z * into


## Quái đi bộ có trọng lực; quái bay ghi đè = false
func uses_gravity() -> bool:
	return true


## Trong lúc ATTACK, lớp con tự đặt velocity (lao, nhảy) thay vì đi theo `want`
func attack_controls_velocity() -> bool:
	return true


## Không bước ra mép vực
func _ground_ahead(dir: Vector3) -> bool:
	if not uses_gravity():
		return true
	var from := global_position + dir * (scaled_radius() + 0.5) + Vector3.UP * 0.5
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.6, 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func face(dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length_squared() > 0.0001:
		_target_facing = atan2(dir.x, dir.z)


func _update_facing(delta: float) -> void:
	_facing = rotate_toward(_facing, _target_facing, turn_speed * delta)
	visual.rotation.y = _facing


func forward() -> Vector3:
	return Vector3(sin(_facing), 0, cos(_facing))


# ---------- Tuần tra / đuổi / về nhà ----------

func _do_patrol(_delta: float) -> Vector3:
	if _player_in_range(detect_radius) and _player_reachable():
		_set_state(State.CHASE)
		_on_detect()
		return Vector3.ZERO
	if patrol_radius <= 0.0:
		return Vector3.ZERO
	if state == State.IDLE:
		if _state_time > _rng.randf_range(1.0, 2.5):
			var a := _rng.randf() * TAU
			_patrol_target = home + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.5, patrol_radius)
			_set_state(State.PATROL)
		return Vector3.ZERO
	var to := _patrol_target - global_position
	to.y = 0.0
	if to.length() < 0.4 or _state_time > 4.0:
		_set_state(State.IDLE)
		return Vector3.ZERO
	return to.normalized() * move_speed * 0.45


func _do_chase(delta: float) -> Vector3:
	if _player == null:
		_set_state(State.RETURN)
		return Vector3.ZERO
	var from_home := _player.global_position - home
	from_home.y = 0.0
	if from_home.length() > leash_radius or not _player_reachable():
		_away_time += delta
		if _away_time > leash_time:
			_away_time = 0.0
			_set_state(State.RETURN)
			return Vector3.ZERO
	else:
		_away_time = 0.0
	var to := _to_player()
	var dist := to.length()
	face(to)
	if dist <= attack_range and not attack_on_cooldown() and _can_start_attack():
		if _take_token():
			_set_state(State.WINDUP)
			_windup_start()
			return Vector3.ZERO
	# Không có lượt đánh: đứng vây quanh ở khoảng cách an toàn
	var keep := attack_range * 0.9 if _has_token or _attackers.size() < MAX_ATTACKERS else attack_range + 1.8
	var dir := to.normalized()
	var v := Vector3.ZERO
	if dist > keep:
		v = dir * move_speed
	elif dist < keep - 0.6:
		v = -dir * move_speed * 0.5
	else:
		v = dir.cross(Vector3.UP) * move_speed * 0.35 * (1.0 if (get_instance_id() % 2) == 0 else -1.0)
	return v + _separation() * move_speed * 0.6


func _do_return(_delta: float) -> Vector3:
	var to := home - global_position
	to.y = 0.0
	if _player_in_range(detect_radius * 0.8) and _player_reachable() and (_player.global_position - home).length() < leash_radius:
		_set_state(State.CHASE)
		return Vector3.ZERO
	if to.length() < 0.5:
		hp = max_hp
		_update_bar()
		_set_state(State.IDLE)
		return Vector3.ZERO
	return to.normalized() * move_speed


func _separation() -> Vector3:
	var push := Vector3.ZERO
	for e in get_tree().get_nodes_in_group("forest_enemy"):
		if e == self or not (e as ForestEnemy).active:
			continue
		var d: Vector3 = global_position - (e as Node3D).global_position
		d.y = 0.0
		var l := d.length()
		if l < 1.4 and l > 0.001:
			push += d / l * (1.4 - l)
	return push


## Lớp con có thể chặn tấn công (ví dụ: chỉ lao khi đủ xa)
func _can_start_attack() -> bool:
	return true


func _on_detect() -> void:
	play_once(&"Alert", 0.35)


# ---------- Báo đòn / đánh (lớp con ghi đè) ----------

func _windup_start() -> void:
	_ring.visible = true
	_ring.scale = Vector3(0.2, 0.05, 0.2)
	_ring_mat.albedo_color.a = 0.85


func _windup_update(_delta: float) -> void:
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	var r := attack_range * 0.9 * k + 0.2
	_ring.scale = Vector3(r, 0.05, r)
	set_tint(Color(1, 0.15, 0.1), 0.45 + 0.4 * sin(_state_time * 30.0))
	if windup_locked():
		_target_facing = _facing   # khóa hướng: không quay theo Foxy nữa
	elif _player:
		face(_to_player())


func _attack_start() -> void:
	_ring.visible = false
	set_tint(Color.WHITE, 0.0)


## Trả về vận tốc mong muốn (nếu attack_controls_velocity() == false). Hết đòn thì gọi end_attack().
func _attack_update(_delta: float) -> Vector3:
	end_attack()
	return Vector3.ZERO


func end_attack() -> void:
	_set_state(State.RECOVER)


func stun_duration() -> float:
	return 2.0


func _stun_update(_delta: float) -> void:
	if model:
		return   # model có clip Stun (sao choáng)
	body_pivot.rotation.z = sin(_state_time * 12.0) * 0.15


## Gây sát thương cho Foxy nếu ở trong `reach` m tính từ `from` (mặc định thân quái)
func try_hit_player(reach: float, dmg := -1, from := Vector3.INF) -> bool:
	if _player == null:
		return false
	var o := global_position if from == Vector3.INF else from
	if from == Vector3.INF:
		# thân to hơn → tầm với tính từ tâm cũng dài ra (như attack_range)
		reach += maxf(total_scale() - 1.0, 0.0) * body_radius()
	var d := _player.global_position - o
	if absf(d.y) > 1.8:
		return false
	d.y = 0.0
	if d.length() > reach:
		return false
	hurt_player(damage if dmg < 0 else dmg)
	return true


func hurt_player(amount: int) -> void:
	if _player == null:
		return
	var ha := _player.get_node_or_null("HurtArea3D")
	if ha == null:
		ha = _player.get_node_or_null("Direction/HurtArea3D")
	var dir := _player.global_position - global_position
	dir.y = 0.0
	if ha and ha.has_method("take_damage"):
		ha.take_damage(dir.normalized() if dir.length() > 0.01 else forward(), float(amount))
	else:
		var h := _player.get_node_or_null("Health")
		if h:
			h.damage(amount, global_position)


# ---------- Nhận đòn ----------

func _on_hurt(direction: Vector3, amount: float) -> void:
	take_hit(amount, direction)


## Hệ số sát thương theo hướng đòn (giáp phía trước của bọ giáp ghi đè)
func damage_multiplier(_hit_dir: Vector3) -> float:
	return 1.0


func take_hit(amount: float, hit_dir: Vector3) -> void:
	if state == State.DEAD or not active:
		return
	var mult := damage_multiplier(hit_dir)
	hp -= amount * mult
	_update_bar()
	var heavy := mult >= 0.99
	Sfx.play_3d(&"hit_enemy" if heavy else &"hit_armor", global_position, 0.0, 0.08)
	flash(Color.WHITE if heavy else Color(0.6, 0.8, 1.0), 0.12)
	_freeze = 0.07 if heavy else 0.04
	shake_camera(0.12 if heavy else 0.06)
	_burst(Color(1.0, 0.95, 0.8) if heavy else Color(0.7, 0.85, 1.0), 6 if heavy else 4)
	if hp <= 0.0:
		_die(hit_dir)
		return
	if not knockback_immune and heavy:
		var d := hit_dir
		d.y = 0.0
		if d.length_squared() > 0.0001:
			_knock = d.normalized() * knockback_strength
	if interruptible and heavy and (state == State.WINDUP or state == State.ATTACK) and size_class == SizeClass.SMALL:
		_release_token()
		_set_state(State.RECOVER)
		_state_time = recover_time * 0.4
	if state in [State.IDLE, State.PATROL, State.RETURN]:
		_set_state(State.CHASE)
	if state not in [State.WINDUP, State.ATTACK, State.STUN]:
		play_once(&"Hurt", 0.3)
	_on_hit_reaction(heavy)


func _on_hit_reaction(_heavy: bool) -> void:
	pass


## Sát thương từ bẫy môi trường (gai ngày đêm…): trừ máu như trúng đòn rồi choáng `stun_duration()` giây
func trap_hit(amount: float, from_pos: Vector3) -> void:
	if state == State.DEAD or not active:
		return
	var d := global_position - from_pos
	d.y = 0.0
	take_hit(amount, d)
	if state != State.DEAD:
		_release_token()
		_set_state(State.STUN)


func _die(hit_dir: Vector3) -> void:
	_release_token()
	_set_state(State.DEAD)
	_ring.visible = false
	_bar.visible = false
	collision_layer = 0
	collision_mask = 1
	_hurt_area.collision_layer = 0
	remove_from_group("enemy")
	died.emit(self)
	_burst(Color(0.75, 0.3, 1.0), 14)
	shake_camera(0.18)
	Sfx.play_3d(&"enemy_purify", global_position, -1.0, 0.06)
	if _rng.randf() < heal_drop_chance:
		_drop_heal()
	_drop_material()
	_grant_ultimate_charge()
	_purify(hit_dir)


## Hạ quái tích Nộ cho Foxy (chiêu R): theo độ khó quái (số nguyên liệu rơi) – quái thường ~9, khỏe ~18,
## tinh anh ~30, boss tối đa 35; quái do quái khác gọi ra 4.
func _grant_ultimate_charge() -> void:
	if not is_inside_tree():
		return
	var p := get_tree().get_first_node_in_group("player")
	if p == null or not p.has_method("add_ultimate_charge"):
		return
	var n := int(GameMaterials.enemy_drop(self)[1])
	p.call("add_ultimate_charge", 4.0 if n <= 0 else minf(6.0 + 3.0 * float(n), 35.0))


## Thanh tẩy: tinh thể tan, màu trở lại tự nhiên, chạy đi rồi biến mất
func _purify(hit_dir: Vector3) -> void:
	if model:
		_purify_model(hit_dir)
		return
	for c in find_children("*", "MeshInstance3D", true, false):
		if c.is_in_group("infection"):
			var t := create_tween()
			t.tween_property(c, "scale", Vector3.ZERO, 0.3)
	for i in _materials.size():
		var m := _materials[i]
		var natural := _base_colors[i].lerp(Color(0.95, 0.9, 0.8), 0.35)
		m.emission_enabled = true
		m.emission = Color(1, 1, 0.9)
		m.emission_energy_multiplier = 0.0
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var t := create_tween()
		t.tween_property(m, "emission_energy_multiplier", 1.2, 0.15)
		t.tween_property(m, "albedo_color", natural, 0.25)
		t.parallel().tween_property(m, "emission_energy_multiplier", 0.0, 0.4)
		t.tween_interval(0.6)
		t.tween_property(m, "albedo_color:a", 0.0, 0.5)
	var away := hit_dir
	away.y = 0.0
	if away.length_squared() < 0.001:
		away = -forward()
	away = away.normalized()
	face(away)
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_method(func(t: float) -> void:
		global_position += away * 0.06 * t
		_facing = rotate_toward(_facing, _target_facing, 0.3)
		visual.rotation.y = _facing
		body_pivot.position.y = absf(sin(t * 20.0)) * 0.15, 0.0, 1.0, 1.4)
	tw.tween_callback(func() -> void:
		purified.emit(self)
		queue_free())


## Quái dùng model: ngất (Faint, sáng trắng) → tỉnh dậy chạy đi (Flee) → thu nhỏ biến mất
func _purify_model(hit_dir: Vector3) -> void:
	# dấu hiệu nhiễm tan đi: gân / viền tím tắt dần, tinh thể co lại
	if _tint_mat and infection > 0.0:
		var ti := create_tween()
		ti.tween_method(func(v: float) -> void:
			_tint_mat.set_shader_parameter("infection", v)
			if _dark_mat:
				_dark_mat.set_shader_parameter("amount", v), infection, 0.0, 0.5)
	for c in find_children("*", "MeshInstance3D", true, false):
		if c.is_in_group("infection"):
			create_tween().tween_property(c, "scale", Vector3.ZERO, 0.3)
	var away := hit_dir
	away.y = 0.0
	if away.length_squared() < 0.001:
		away = -forward()
	away = away.normalized()
	var faint := 0.9
	if anim and anim.has_animation(&"Faint"):
		anim.speed_scale = 1.0
		anim.play(&"Faint", 0.08)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: set_tint(Color(1, 1, 0.9), sin(v * PI) * 1.3), 0.0, 1.0, faint)
	tw.tween_callback(func() -> void:
		set_tint(Color.WHITE, 0.0)
		face(away)
		if anim and anim.has_animation(&"Flee"):
			anim.play(&"Flee", 0.1)
			anim.speed_scale = 1.3)
	tw.tween_method(func(t: float) -> void:
		global_position += away * 0.09
		_facing = rotate_toward(_facing, _target_facing, 0.3)
		visual.rotation.y = _facing, 0.0, 1.0, 1.1)
	tw.tween_property(visual, "scale", Vector3.ZERO, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		purified.emit(self)
		queue_free())


## Rơi nguyên liệu: mỗi loại quái cố định 1 loại theo vùng gốc (`GameMaterials.enemy_drop` – Thỏ / Ong… Hổ phách rừng,
## quái Sa mạc Ngọc sa thạch, quái Đầm lầy Vảy đầm – ở map nào cũng vậy). `material_drop` ≥ 0 ghi đè số lượng.
func _drop_material() -> void:
	if not drops_material:
		return
	var d := GameMaterials.enemy_drop(self)
	var n := material_drop if material_drop >= 0 else int(d[1])
	var root := get_tree().current_scene if get_tree().current_scene else get_parent()
	GameMaterials.spawn(root, global_position + Vector3.UP * 0.4, str(d[0]), n, true)


func _drop_heal() -> void:
	var p := Area3D.new()
	p.set_script(HEALTH_PICKUP)
	p.top_level = true
	p.position = global_position + Vector3.UP * 0.4
	# Thêm trễ: hàm này có thể chạy trong callback va chạm (không được đổi Area3D lúc đó)
	(get_tree().current_scene if get_tree().current_scene else get_parent()).add_child.call_deferred(p)


# ---------- Hiệu ứng ----------

func flash(color: Color, seconds: float) -> void:
	_flash = seconds
	_flash_color = color
	set_tint(color, 1.0)


func _flash_update(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0 and state != State.WINDUP:
			set_tint(Color.WHITE, 0.0)


func set_tint(color: Color, amount: float) -> void:
	if _tint_mat:
		_tint_mat.set_shader_parameter("tint", Color(color.r, color.g, color.b, clampf(amount * 0.75, 0.0, 1.0)))
		return
	for m in _materials:
		if amount <= 0.001:
			if not m.has_meta("glow"):
				m.emission_enabled = false
			else:
				m.emission = m.get_meta("glow")
				m.emission_energy_multiplier = m.get_meta("glow_e")
		else:
			if m.emission_enabled and not m.has_meta("glow"):
				m.set_meta("glow", m.emission)
				m.set_meta("glow_e", m.emission_energy_multiplier)
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = amount


func shake_camera(strength: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var settings := get_node_or_null("/root/SettingsManager")
	if settings:
		strength *= settings.screen_shake  # Cài đặt → Độ rung màn hình
	if cam == null or strength <= 0.0:
		return
	var t := cam.create_tween()
	for i in 4:
		t.tween_property(cam, "h_offset", _rng.randf_range(-1, 1) * strength, 0.025)
		t.parallel().tween_property(cam, "v_offset", _rng.randf_range(-1, 1) * strength, 0.025)
	t.tween_property(cam, "h_offset", 0.0, 0.04)
	t.parallel().tween_property(cam, "v_offset", 0.0, 0.04)


## Vài mảnh nhỏ bắn ra (không dùng GPUParticles cho nhẹ và chạy được headless)
func _burst(color: Color, count: int) -> void:
	if not is_inside_tree():
		return
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	var mesh := box(Vector3.ONE * 0.12)
	var parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
	var origin := global_position + Vector3.UP * (scaled_height() * 0.6 + hurt_offset_y())
	for i in count:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		mi.global_position = origin
		var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.3, 1.2), _rng.randf_range(-1, 1)).normalized()
		var t := mi.create_tween().set_parallel()
		t.tween_property(mi, "global_position", origin + dir * _rng.randf_range(0.6, 1.2), 0.3).set_ease(Tween.EASE_OUT)
		t.tween_property(mi, "scale", Vector3.ZERO, 0.3).set_delay(0.05)
		t.chain().tween_callback(mi.queue_free)


## Hoạt ảnh thủ tục: nhún khi đi (lớp con ghi đè để thêm)
func _animate(delta: float, speed: float) -> void:
	if state == State.STUN or state == State.DEAD:
		return
	var t := Time.get_ticks_msec() / 1000.0
	if speed > 0.3:
		body_pivot.position.y = absf(sin(t * 10.0)) * 0.08
	else:
		body_pivot.position.y = lerpf(body_pivot.position.y, sin(t * 2.0) * 0.02, minf(delta * 8.0, 1.0))
	body_pivot.rotation.z = lerpf(body_pivot.rotation.z, 0.0, minf(delta * 8.0, 1.0))


# ---------- Animation (quái dùng model) ----------

## Clip phát theo trạng thái (lớp con ghi đè để đổi clip)
func anim_for_state(speed: float) -> StringName:
	match state:
		State.WINDUP:
			return &"Telegraph"
		State.ATTACK:
			return &"Attack"
		State.STUN:
			return &"Stun"
		State.RECOVER:
			return &"Idle"
	return &"Move" if speed > 0.4 else &"Idle"


## Thời gian (giây) muốn clip Attack kéo dài (lớp con ghi đè theo đòn của nó)
func attack_anim_time() -> float:
	return 0.5


## Phát một clip một lần (Alert, Hurt, Howl…), khóa clip theo trạng thái trong `lock` giây
func play_once(clip: StringName, lock: float, speed := 1.0) -> void:
	if anim == null or not anim.has_animation(clip):
		return
	anim.speed_scale = speed
	anim.play(clip, 0.06)
	anim.seek(0.0, true)
	_anim_lock = lock


func _anim_update(delta: float, speed: float) -> void:
	# Rung / nghiêng thân do code (báo đòn, choáng) trả về 0 khi hết
	if state != State.WINDUP:
		var k := minf(delta * 10.0, 1.0)
		body_pivot.position = body_pivot.position.lerp(Vector3.ZERO, k)
		body_pivot.rotation = body_pivot.rotation.lerp(Vector3.ZERO, k)
	if anim == null:
		return
	if _anim_lock > 0.0:
		_anim_lock -= delta
		return
	var clip := anim_for_state(speed)
	if not anim.has_animation(clip):
		clip = &"Idle"
	var length := anim.get_animation(clip).length
	var spd := 1.0
	match clip:
		&"Move":
			spd = clampf(speed / maxf(move_speed * 0.8, 0.1), 0.6, 1.8)
		&"Telegraph":
			spd = length / maxf(windup_time, 0.1)
		&"Attack":
			spd = length / maxf(attack_anim_time(), 0.1)
	anim.speed_scale = spd
	if anim.current_animation != clip:
		anim.play(clip)


# ---------- Hỗ trợ ----------

func _find_player() -> Node3D:
	if _player and is_instance_valid(_player) and _player.is_inside_tree():
		return _player
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] as Node3D if ps.size() > 0 else null


func _to_player() -> Vector3:
	if _player == null:
		return Vector3.ZERO
	var d := _player.global_position - global_position
	d.y = 0.0
	return d


func _player_in_range(r: float) -> bool:
	if _player == null or not _player.visible:
		return false
	return _to_player().length() <= r


## Foxy đứng ở tầng khác quá cao / thấp thì không đuổi
func _player_reachable() -> bool:
	return _player != null and absf(_player.global_position.y - global_position.y) < 2.5


func _take_token() -> bool:
	if _has_token:
		return true
	_attackers = _attackers.filter(func(id: int) -> bool: return is_instance_id_valid(id))
	if _attackers.size() >= MAX_ATTACKERS:
		return false
	_attackers.append(get_instance_id())
	_has_token = true
	return true


func _release_token() -> void:
	if _has_token:
		_attackers.erase(get_instance_id())
		_has_token = false


func _exit_tree() -> void:
	if not Engine.is_editor_hint():
		_release_token()
