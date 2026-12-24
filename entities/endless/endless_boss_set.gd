class_name EndlessBossSet
extends Node3D

## Cảnh riêng của một Boss Vô Tận, dựng ngay trên Đấu trường Hộ Vệ (không đổi scene): trồi lên lúc vào trận, rút xuống
## lúc Boss đã hạ. Mỗi Boss một file `levels/endless/bosses/<loại>_set.tscn` + một lớp con (pharaoh_set.gd…); file dựng
## bằng tools/build_endless_boss_sets.gd từ màn cốt truyện – đổi số của Boss ở màn thì chạy lại công cụ.
## Luật của sân: mặt sàn phẳng, mọi thứ trong bán kính 18 m, vật cao chừa chỗ cho Foxy đi vòng phía sau.

const FlashLight := preload("res://components/perf/flash_light.gd")
const DIR := "res://levels/endless/bosses/%s_set.tscn"
const RISE_TIME := 1.1
const SINK_TIME := 1.2

## Vật trồi lên / rút xuống: node → độ sâu lúc chìm hẳn (m)
var _risers: Dictionary = {}
var arena: Node = null
var player: Node3D = null


## Cảnh của Boss `kind`; null nếu Boss đó không có cảnh riêng (Vệ Thần Sa Thạch).
static func make(kind: StringName) -> EndlessBossSet:
	var path := DIR % kind
	if not ResourceLoader.exists(path):
		return null
	var busy := ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
	var ps: PackedScene = ResourceLoader.load_threaded_get(path) if busy else load(path)
	var s := ps.instantiate() as EndlessBossSet
	s.name = "BossSet"
	return s


## Nạp trước cảnh của Boss sẽ gặp (gọi ngay khi biết Boss) để lúc "Ra sân!" không khựng. Máy có luồng phụ: nạp ngầm, trả về
## null; web: nạp liền, trả về cảnh – người gọi giữ lại.
static func preload_set(kind: StringName) -> PackedScene:
	var path := DIR % kind
	if not ResourceLoader.exists(path) or ResourceLoader.has_cached(path):
		return null
	if LoadingScreen.can_load_in_background(Engine.get_main_loop() as SceneTree):
		ResourceLoader.load_threaded_request(path)
		return null
	return load(path)


func _enter_tree() -> void:
	arena = get_parent()
	player = arena.get_node_or_null("Player") as Node3D
	FlashLight.mark_under(self)


## Tông ánh sáng của trận (như THEME_* của sân, thêm "floor" = sắc sàn). Lớp con ghi đè.
func look() -> Dictionary:
	return {}


## Lớp con khai vật sẽ trồi lên (gọi trong _ready, vật đang ở đúng chỗ cuối cùng) → chìm sẵn dưới sàn.
func add_riser(n: Node3D, depth: float) -> void:
	_risers[n] = depth
	n.position.y -= depth
	n.visible = false


## Mở màn: mọi vật trồi lên khỏi sàn trong bụi, xong thì `_risen()`. Foxy đứng im lúc đó (không kẹt trong cột).
func rise() -> void:
	if player != null:
		player.set("cinematic_lock", true)
	Sfx.play(&"hammer_shockwave", 0.0, 0.0)
	var tw := create_tween().set_parallel()
	var i := 0
	for n: Node3D in _risers:
		n.visible = true
		var late := minf(0.08, 0.6 / _risers.size()) * float(i)
		tw.tween_property(n, "position:y", n.position.y + float(_risers[n]), RISE_TIME).set_delay(late).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		if i % _dust_every() == 0:
			_dust(n.global_position * Vector3(1, 0, 1), RISE_TIME + late)
		i += 1
	tw.chain().tween_callback(_risen)


## Lớp con: cho Boss xuất hiện.
func _risen() -> void:
	pass


## Boss vừa hạ: vật rút xuống sàn. Cả cảnh (và Boss) biến mất khi trận chốt thưởng (EndlessArena.on_boss_round_finished).
func sink() -> void:
	for c: CollisionShape3D in find_children("*", "CollisionShape3D", true, false):
		c.set_deferred("disabled", true)
	Sfx.play(&"lever_gate", -4.0)
	var tw := create_tween().set_parallel()
	tw.tween_interval(0.05)
	var i := 0
	for n: Node3D in _risers:
		if is_instance_valid(n) and n.visible:
			tw.tween_property(n, "position:y", n.position.y - float(_risers[n]), SINK_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			if i % _dust_every() == 0:
				_dust(n.global_position * Vector3(1, 0, 1), SINK_TIME)
			i += 1
			tw.tween_callback(n.hide).set_delay(SINK_TIME)


## Trận đã chốt (EndlessArena.on_boss_round_finished): trả lại mọi thứ của sân (camera, trời, vũ khí…) rồi biến mất.
func close() -> void:
	reset_player()
	queue_free()


func reset_player() -> void:
	Engine.time_scale = 1.0
	if player != null and player.has_method("set_camera_zoom"):
		player.call("set_camera_zoom", 1.0, 0.6)


## Nhiều vật trồi cùng lúc thì chỉ bụi ở vài chỗ.
func _dust_every() -> int:
	return maxi(1, ceili(_risers.size() / 8.0))


func _dust(at: Vector3, seconds: float) -> void:
	var p := CPUParticles3D.new()
	var m := SphereMesh.new()
	m.radius = 0.32
	m.height = 0.64
	m.radial_segments = 6
	m.rings = 3
	m.material = dust_material(look().get("dust", Color(0.72, 0.62, 0.46)))
	p.mesh = m
	p.amount = 22
	p.lifetime = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 1.9
	p.emission_ring_inner_radius = 1.3
	p.emission_ring_height = 0.1
	p.direction = Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, -2.2, 0)
	var c := Curve.new()
	c.add_point(Vector2(0, 0.4))
	c.add_point(Vector2(0.35, 1.0))
	c.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = c
	add_child(p)
	p.global_position = at + Vector3(0, 0.15, 0)
	var tw := p.create_tween()
	tw.tween_interval(maxf(seconds - 0.2, 0.1))
	tw.tween_callback(p.set.bind("emitting", false))
	tw.tween_interval(1.0)
	tw.tween_callback(p.queue_free)


static func dust_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(c, 0.55)
	return m


static func warm_instanced_materials() -> Array[Material]:
	return [dust_material(Color.WHITE)]
