class_name Foxy3D
extends BaseCharacter

## Foxy bản 3D: model `Foxy.glb` (Skeleton3D + AnimationPlayer) cầm kiếm `legendsword.glb`.
##
## Dùng lại kiến trúc của Foxy sprite:
## - `BaseCharacter`: trọng lực + `move_and_slide()`, coyote time, jump buffer, `jump()`, knockback.
## - `FSM` / `FSMState` (scripts/fsm/): node con `States`, tên state viết thường (`fsm.states.idle`).
## - `PlayerState`: `control_jump()`, `is_action_pressed()`... (state 3D kế thừa qua `Foxy3DState`).
## - Node `Health` (`PlayerHealth`) và `HurtArea3D` / `HitArea3D` như player sprite → dùng được với `Level`.
##
## Khác bản sprite:
## - Hướng nhìn là góc quay tự do 360° của `VisualRoot` (không dùng 4 hướng chuỗi + animation `_<hướng>`).
##   Collider là capsule nên thân không cần xoay; chỉ `VisualRoot` (model, kiếm, hitbox) xoay.
## - Di chuyển theo hướng camera đang dùng, có gia tốc / giảm tốc.
## - Animation phát qua `Foxy3DAnimator` (node `Animator`), không qua `change_animation` + hậu tố hướng.

## Phát khi nhát chém trúng một vật / quái (sau khi đã gây tác dụng)
signal attack_landed(target: Node)

const ULTIMATE_STATE := preload("res://entities/player_3d/states/ultimate.gd")
const SKILL_E_STATE := preload("res://entities/player_3d/states/skill_e.gd")

@export_group("Movement 3D")
## Gia tốc khi có input (m/s²)
@export var acceleration: float = 45.0
## Giảm tốc khi thả phím (m/s²)
@export var deceleration: float = 60.0
## Hệ số điều khiển trên không (0 = không đổi hướng được, 1 = như dưới đất)
@export_range(0.0, 1.0, 0.05) var air_control: float = 0.6
## Tốc độ xoay người về hướng di chuyển (càng lớn càng xoay nhanh)
@export var turn_speed: float = 14.0
@export_group("Combat 3D")
## Tâm và bán kính vùng quét vật thể giải đố (group `tail_hittable`) phía trước mặt, khi chém
@export var strike_distance: float = 1.0
@export var strike_height: float = 0.8
@export var strike_radius: float = 1.0
@export_group("Weapons 3D")
## Scene búa (kéo file .glb/.tscn của búa vào đây). Để trống → tự tìm file .tscn/.glb đầu tiên trong `hammer_folder`.
@export var hammer_scene: PackedScene
@export_dir var hammer_folder: String = "res://assets/models/weapon/hammer"
## Transform cục bộ của búa trong WeaponHolder (chỉnh để cán búa nằm đúng nắm tay).
## Bỏ qua nếu đã đặt sẵn node `Hammer` dưới WeaponHolder trong foxy_3d.tscn.
@export var hammer_transform: Transform3D = Transform3D(Basis.from_scale(Vector3.ONE * 0.42), Vector3(0.0, 0.315, 0.0))
@export_group("Ultimate 3D")
## Bán kính collision rộng quanh Foxy3D để tìm quái gần nhất khi bấm Q (m)
@export var ultimate_search_radius: float = 18.0
## Khoảng cách đặt tâm đòn đánh phía trước mặt nếu không có quái nào trong phạm vi (m)
@export var ultimate_fallback_distance: float = 5.0
## Nếu bật: chỉ cho phép bấm Q khi có ít nhất 1 quái trong phạm vi tìm kiếm
@export var ultimate_require_target: bool = false
@export_group("")
## In log mỗi lần đổi state
@export var debug_fsm: bool = false

var _target_yaw: float = 0.0
var _spawn_transform: Transform3D
var _last_ultimate_target_id: int = 0
## Quái mục tiêu gần nhất vừa được chọn khi kích hoạt Ultimate (lưu qua instance_id để an toàn khi quái bị xóa)
var last_ultimate_target: Node3D:
	get:
		if _last_ultimate_target_id != 0 and is_instance_id_valid(_last_ultimate_target_id):
			var obj := instance_from_id(_last_ultimate_target_id)
			if obj != null and is_instance_valid(obj):
				return obj as Node3D
		return null
	set(value):
		if value != null and is_instance_valid(value):
			_last_ultimate_target_id = value.get_instance_id()
		else:
			_last_ultimate_target_id = 0
var is_camera_locked: bool = false
var locked_camera_pos: Vector3 = Vector3.ZERO
## Tên vũ khí đang cầm: &"Sword" (phím 1, mặc định) hoặc &"Hammer" (phím 4)
var current_weapon: StringName = WEAPON_SWORD

const WEAPON_SWORD := &"Sword"
const WEAPON_HAMMER := &"Hammer"

@onready var visual_root: Node3D = $VisualRoot
@onready var animator: Foxy3DAnimator = $Animator
@onready var weapon_holder: WeaponHolder = $VisualRoot/RightHandAttachment/WeaponHolder
@onready var sword_hitbox: HitArea3D = $VisualRoot/SwordHitbox
@onready var sword_hitbox_shape: CollisionShape3D = $VisualRoot/SwordHitbox/CollisionShape3D
@onready var hurt_area: HurtArea3D = $HurtArea3D
@onready var health_node: PlayerHealth = $Health
@onready var ultimate_range_area: Area3D = get_node_or_null("UltimateRangeArea")
@onready var camera_pivot: Node3D = get_node_or_null("CameraPivot")


func _ready() -> void:
	if not is_in_group("player"):
		add_to_group("player")
	movement_speed = base_movement_speed
	_spawn_transform = global_transform
	_target_yaw = visual_root.rotation.y
	set_sword_active(false)
	_setup_weapons()
	_setup_ultimate_range_area()
	add_state_node("Ultimate", ULTIMATE_STATE)
	add_state_node("Skill_E", SKILL_E_STATE)

	health_node.max_hp = max_health
	health_node.changed.connect(_on_health_changed)
	health_node.died.connect(_on_died)
	hurt_area.hurt.connect(_on_hurt)
	sword_hitbox.hitted.connect(func(area: Area3D) -> void: attack_landed.emit(area))

	fsm = FSM.new(self, $States, $States/Idle, debug_fsm)
	super._ready()


func _exit_tree() -> void:
	if fsm != null and is_instance_valid(fsm) and fsm.get_parent() == null:
		fsm.free()


func _physics_process(delta: float) -> void:
	if is_on_floor():
		coyote_timer = coyote_time
	else:
		coyote_timer = maxf(coyote_timer - delta, 0.0)

	if is_action_just_pressed("jump"):
		jump_buffer_timer = jump_buffer_time
	else:
		jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)

	super._physics_process(delta)
	_update_facing(delta)


# --- Input (cùng tên hàm với player.gd để PlayerState dùng chung được) ---

func get_movement_input() -> Vector2:
	return Input.get_vector("left", "right", "up", "down")


func is_action_just_pressed(action_name: String) -> bool:
	if action_name == "ultimate":
		return (InputMap.has_action("ultimate") and Input.is_action_just_pressed("ultimate")) \
				or Input.is_action_just_pressed("echo")
	if action_name == "skill_e":
		return (InputMap.has_action("skill_e") and Input.is_action_just_pressed("skill_e")) \
				or (InputMap.has_action("interact") and Input.is_action_just_pressed("interact"))
	return Input.is_action_just_pressed(action_name)


## Hướng di chuyển trong thế giới (mặt phẳng XZ), tính theo camera đang dùng.
## "up" = hướng camera nhìn tới, "right" = bên phải màn hình. Độ dài = độ lớn input (0..1).
## Không có camera thì dùng quy ước của project: up = -Z, right = +X.
func get_move_direction() -> Vector3:
	var input := get_movement_input()
	if input.length_squared() < 0.01:
		return Vector3.ZERO
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var cam_forward := -cam.global_basis.z
		var cam_right := cam.global_basis.x
		cam_forward.y = 0.0
		cam_right.y = 0.0
		if cam_forward.length_squared() > 0.0001 and cam_right.length_squared() > 0.0001:
			var dir := cam_right.normalized() * input.x - cam_forward.normalized() * input.y
			return dir.limit_length(1.0)
	return Vector3(input.x, 0.0, input.y).limit_length(1.0)


# --- Di chuyển & hướng nhìn ---

## Tiến vận tốc ngang về `target` với gia tốc / giảm tốc. Không ghi đè khi đang bị đẩy lùi.
func apply_horizontal_velocity(target: Vector3, delta: float, control: float = 1.0) -> void:
	if knockback_timer > 0.0:
		return
	var rate := acceleration if target.length_squared() > 0.0001 else deceleration
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, rate * control * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## Quay mặt về hướng `dir` (mặt phẳng XZ). `instant` = quay ngay, không nội suy.
func face_direction(dir: Vector3, instant: bool = false) -> void:
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return
	# Model Foxy.glb nhìn về +Z (Vector3.MODEL_FRONT) → yaw = atan2(x, z)
	_target_yaw = atan2(dir.x, dir.z)
	if instant:
		visual_root.rotation.y = _target_yaw


func _update_facing(delta: float) -> void:
	visual_root.rotation.y = lerp_angle(visual_root.rotation.y, _target_yaw, 1.0 - exp(-turn_speed * delta))


## Hướng nhìn hiện tại trên mặt phẳng XZ (ghi đè bản 4 hướng của BaseCharacter)
func forward() -> Vector3:
	return Vector3.MODEL_FRONT.rotated(Vector3.UP, visual_root.rotation.y)


## Foxy3D không dùng hệ animation "<tên>_<hướng>": chuyển thẳng sang Animator.
## Giữ hàm này để code gọi theo kiểu cũ (`obj.change_animation("run")`) vẫn chạy.
func change_animation(new_animation: String) -> void:
	animator.play(StringName(new_animation))


func _check_changed_animation() -> void:
	pass


# --- Chiến đấu ---

## Bật / tắt vùng gây sát thương của kiếm (HitArea3D → HurtArea3D của quái)
func set_sword_active(active: bool) -> void:
	if sword_hitbox_shape != null:
		sword_hitbox_shape.set_deferred("disabled", not active)


## Nhát chém tác động lên vật giải đố / quái của màn Rừng (group `tail_hittable`,
## hàm `on_tail_hit(vị_trí_người_đánh, từ_Echo)`) – cùng giao tiếp với state Attack của Foxy sprite.
func strike_objects() -> void:
	var center := global_position + Vector3.UP * strike_height + forward() * strike_distance
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = strike_radius
	query.shape = sphere
	query.transform = Transform3D(Basis(), center)
	query.exclude = [get_rid()]
	query.collide_with_areas = true
	var done := {}
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 16):
		var n: Node = hit.collider
		while n != null and not n.is_in_group("tail_hittable"):
			n = n.get_parent()
		if n != null and not done.has(n) and n.has_method("on_tail_hit"):
			done[n] = true
			n.on_tail_hit(global_position, false)
			attack_landed.emit(n)


## Đổi vũ khí đang cầm (ví dụ thay kiếm khác). Xem WeaponHolder.equip().
func equip_weapon(weapon_scene: PackedScene, local_transform: Transform3D = Transform3D.IDENTITY) -> Node3D:
	return weapon_holder.equip(weapon_scene, local_transform)


# --- Đổi vũ khí: phím 1 = kiếm (mặc định), phím 4 = búa ---

func _setup_weapons() -> void:
	# Búa được tạo sẵn và cất (ẩn) trong WeaponHolder; nếu đã đặt node `Hammer` trong scene thì dùng luôn node đó
	var hammer := weapon_holder.get_node_or_null(NodePath(WEAPON_HAMMER)) as Node3D
	if hammer == null:
		var scene := hammer_scene if hammer_scene != null else _find_scene_in(hammer_folder)
		if scene == null:
			push_warning("Foxy3D: chưa có model búa (đặt hammer_scene hoặc thêm .glb/.tscn vào %s)" % hammer_folder)
		else:
			weapon_holder.add_stored(WEAPON_HAMMER, scene, hammer_transform)
	switch_weapon(WEAPON_SWORD)


## Tìm file scene (.tscn / .glb / .gltf) đầu tiên trong thư mục (chạy được cả bản export nhờ bỏ đuôi .import/.remap)
func _find_scene_in(folder: String) -> PackedScene:
	if folder.is_empty() or not DirAccess.dir_exists_absolute(folder):
		return null
	var files := Array(DirAccess.get_files_at(folder))
	files.sort()
	# Ưu tiên .tscn (đã chỉnh scale/transform) rồi mới tới model gốc
	for ext in ["tscn", "glb", "gltf"]:
		for f: String in files:
			var file := f.trim_suffix(".remap").trim_suffix(".import")
			if file.get_extension().to_lower() == ext:
				var res := load(folder.path_join(file))
				if res is PackedScene:
					return res
	return null


func _unhandled_input(event: InputEvent) -> void:
	if _is_weapon_key(event, &"weapon_sword", [KEY_1, KEY_KP_1]):
		switch_weapon(WEAPON_SWORD)
	elif _is_weapon_key(event, &"weapon_hammer", [KEY_4, KEY_KP_4]):
		switch_weapon(WEAPON_HAMMER)
	else:
		return
	get_viewport().set_input_as_handled()


## Dùng action trong Input Map (tools/init_input_map.gd) nếu có, không thì dùng phím mặc định
func _is_weapon_key(event: InputEvent, action: StringName, fallback_keys: Array) -> bool:
	if InputMap.has_action(action):
		return event.is_action_pressed(action, false, true)
	var key := event as InputEventKey
	return key != null and key.pressed and not key.echo and key.physical_keycode in fallback_keys


## Đổi sang vũ khí `weapon_name` (WEAPON_SWORD / WEAPON_HAMMER). Trả về false nếu không có vũ khí đó hoặc đã chết.
func switch_weapon(weapon_name: StringName) -> bool:
	if health_node != null and is_dead():
		return false
	if weapon_holder.switch_to(weapon_name) == null:
		return false
	current_weapon = weapon_name
	if animator != null:
		animator.set_weapon(weapon_name)
	return true


func is_dead() -> bool:
	return health_node.hp <= 0


## Nhận đòn từ HurtArea3D → Health xử lý (trừ máu, bất tử, đẩy lùi), giống player.gd
func _on_hurt(hit_direction: Vector3, damage: float) -> void:
	health_node.damage(int(damage), global_position - hit_direction)


func _on_health_changed(hp: int, _max_hp: int) -> void:
	var lost := hp < health
	health = hp
	if fsm == null:
		return
	if hp > 0 and fsm.current_state == fsm.states.dead:
		# Được hồi máu (Level hồi sinh / revive()) → đứng dậy
		fsm.change_state(fsm.states.idle)
	elif lost and hp > 0:
		fsm.change_state(fsm.states.hurt)


func _on_died() -> void:
	if fsm != null:
		fsm.change_state(fsm.states.dead)


## Hồi sinh tại vị trí xuất phát (dùng khi không có Level quản lý)
func revive() -> void:
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	health_node.heal_full()


# --- Ultimate (Phím Q) & Camera Lock ---

func _setup_ultimate_range_area() -> void:
	if ultimate_range_area == null:
		ultimate_range_area = Area3D.new()
		ultimate_range_area.name = "UltimateRangeArea"
		ultimate_range_area.collision_layer = 0
		# Quét cả body thế giới / quái (layer 1, 4) và HurtArea3D của quái (layer 5 = mask 16)
		ultimate_range_area.collision_mask = 25
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var sph := SphereShape3D.new()
		sph.radius = ultimate_search_radius
		cs.shape = sph
		ultimate_range_area.add_child(cs)
		add_child(ultimate_range_area)
	else:
		var cs := ultimate_range_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if cs != null and cs.shape is SphereShape3D:
			(cs.shape as SphereShape3D).radius = ultimate_search_radius


func can_cast_ultimate() -> bool:
	if ultimate_require_target:
		return find_nearest_ultimate_target() != null
	return true


## Tìm quái gần nhất trong vùng collision rộng `UltimateRangeArea` của Foxy3D.
func find_nearest_ultimate_target() -> Node3D:
	var candidates := find_enemies_in_sphere(global_position, ultimate_search_radius)
	if candidates.is_empty():
		return null
	return candidates[0]


## Chọn tâm đòn đánh Ultimate: lấy vị trí mặt đất của quái gần nhất trong phạm vi;
## nếu không có quái thì đặt tâm ở phía trước mặt Foxy.
func select_ultimate_target_center() -> Vector3:
	var target := find_nearest_ultimate_target()
	last_ultimate_target = target
	if target != null and is_instance_valid(target):
		return project_to_ground(target.global_position)
	return project_to_ground(global_position + forward() * ultimate_fallback_distance)


## Tìm toàn bộ quái trong hình cầu tâm `center`, bán kính `radius`, sắp xếp từ gần đến xa `center`.
func find_enemies_in_sphere(center: Vector3, radius: float) -> Array[Node3D]:
	var found_map: Dictionary = {}

	# 1. Lấy từ UltimateRangeArea nếu vùng đang active
	if ultimate_range_area != null and is_inside_tree():
		for body in ultimate_range_area.get_overlapping_bodies():
			_try_collect_enemy(body, center, radius, found_map)
		for area in ultimate_range_area.get_overlapping_areas():
			_try_collect_enemy(area, center, radius, found_map)

	# 2. Quét hình cầu vật lý trực tiếp tại `center` với bán kính `radius`
	if is_inside_tree() and get_world_3d() != null:
		var query := PhysicsShapeQueryParameters3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = radius
		query.shape = sphere
		query.transform = Transform3D(Basis.IDENTITY, center)
		query.exclude = [get_rid()]
		query.collide_with_bodies = true
		query.collide_with_areas = true
		for hit in get_world_3d().direct_space_state.intersect_shape(query, 32):
			if hit.has("collider"):
				_try_collect_enemy(hit["collider"] as Node, center, radius, found_map)

	# 3. Quét thêm theo group "enemy" và "tail_hittable" (cho các quái Node3D / AnimatableBody3D)
	if get_tree() != null:
		for g in ["enemy", "tail_hittable"]:
			for n in get_tree().get_nodes_in_group(g):
				_try_collect_enemy(n, center, radius, found_map)

	var result: Array[Node3D] = []
	for enemy: Node3D in found_map.values():
		result.append(enemy)
	result.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(center) < b.global_position.distance_squared_to(center)
	)
	return result


func _try_collect_enemy(node: Node, center: Vector3, radius: float, out_map: Dictionary) -> void:
	var enemy := _resolve_enemy_node(node)
	if enemy == null or out_map.has(enemy.get_instance_id()):
		return
	if enemy.global_position.distance_to(center) <= radius:
		out_map[enemy.get_instance_id()] = enemy


func _resolve_enemy_node(node: Node) -> Node3D:
	var cur := node
	while cur != null:
		if not is_instance_valid(cur) or cur.is_queued_for_deletion():
			return null
		if cur == self or cur.is_in_group("player") or cur.is_in_group("echo"):
			return null
		if cur.has_method("is_dead") and cur.is_dead():
			return null
		if cur is Node3D and (cur.is_in_group("enemy") or cur.is_in_group("tail_hittable") or cur.get_node_or_null("HurtArea3D") != null):
			return cur as Node3D
		cur = cur.get_parent()
	return null


## Chiếu một vị trí xuống mặt đất gần nhất bên dưới (để đặt tàu và tâm vụ nổ trên mặt đất).
func project_to_ground(pos: Vector3) -> Vector3:
	if is_inside_tree() and get_world_3d() != null:
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 3.0, 0.0), pos + Vector3(0.0, -12.0, 0.0), 1)
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and hit.has("position"):
			var hit_pos: Vector3 = hit["position"]
			return Vector3(pos.x, hit_pos.y, pos.z)
	return Vector3(pos.x, global_position.y, pos.z)


## Khóa tạm CameraPivot vào vị trí tâm đòn đánh trong suốt thời gian Ultimate
func lock_camera_to(world_pos: Vector3) -> void:
	is_camera_locked = true
	locked_camera_pos = world_pos
	if camera_pivot != null:
		camera_pivot.top_level = true
		camera_pivot.global_position = world_pos


## Mở khóa CameraPivot để camera đi theo Foxy3D như bình thường
func unlock_camera() -> void:
	is_camera_locked = false
	if camera_pivot != null:
		camera_pivot.top_level = false
		camera_pivot.position = Vector3.ZERO
		camera_pivot.rotation = Vector3.ZERO
