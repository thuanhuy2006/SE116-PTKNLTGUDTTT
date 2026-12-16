class_name BounceMushroom
extends DayNightObject

## Nấm nhún: chỉ hoạt động BAN ĐÊM (phát sáng). Foxy rơi xuống mũ nấm thì bị bật cao `bounce_speed`
## (khoảng 2 bậc + tầm nhảy). Ban ngày nấm cụp, chỉ là bục thấp bình thường.

@export var bounce_speed := 17.0

var _area: Area3D
## Đom đóm nhún nhảy trên mũ nấm khi nấm hoạt động – gợi ý "nấm này nhún được" (không cần chữ)
var _flies: Array[MeshInstance3D] = []
var _fly_t := 0.0


func _ready() -> void:
	_area = get_node_or_null("BounceArea")
	if _area:
		_area.collision_layer = 0
		_area.collision_mask = 0xFFFF
		_area.body_entered.connect(_on_body)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(0.85, 1.0, 0.55)
	for i in 3:
		var f := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.07
		sm.height = 0.14
		sm.radial_segments = 6
		sm.rings = 3
		f.mesh = sm
		f.material_override = fm
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.visible = false
		add_child(f)
		_flies.append(f)
	super()


func _process(delta: float) -> void:
	_fly_t += delta
	for i in _flies.size():
		var f := _flies[i]
		f.visible = is_active
		if not is_active:
			continue
		# Mỗi con đom đóm nảy lên nảy xuống trên mũ nấm theo nhịp riêng (như đang nhún)
		var ph := _fly_t * 2.4 + i * 2.1
		var a := i * TAU / 3.0 + _fly_t * 0.6
		f.position = Vector3(cos(a) * 0.45, 1.45 + absf(sin(ph)) * 1.1, sin(a) * 0.45)


func _on_body(b: Node3D) -> void:
	if not is_active or not b.is_in_group("player"):
		return
	if b is CharacterBody3D and b.velocity.y <= 0.5:
		b.velocity.y = bounce_speed
		Sfx.play_3d(&"jump", global_position, 0.5, 0.06, 1.25)
		if b.has_method("jump"):
			b.set("coyote_timer", 0.0)
		var t := create_tween()
		t.tween_property(_visual, "scale", Vector3(1.25, 0.6, 1.25), 0.08)
		t.tween_property(_visual, "scale", Vector3.ONE, 0.2)


func _on_state_changed(active: bool, instant: bool) -> void:
	var target := Vector3.ONE if active else Vector3(0.8, 0.5, 0.8)
	if instant:
		_visual.scale = target
	else:
		create_tween().tween_property(_visual, "scale", target, transition_time)
	for m in _materials:
		m.emission_enabled = active
		m.emission = Color(0.3, 0.6, 1.0)
		m.emission_energy_multiplier = 1.2


static func make(n: String, pos: Vector3) -> BounceMushroom:
	var m := BounceMushroom.new()
	m.name = n
	m.position = pos
	m.active_time = ActiveTime.NIGHT
	m.ghost_alpha = 0.7
	var vis := Node3D.new()
	vis.name = "Visual"
	m.add_child(vis)
	Vis.node(vis, "Stem", Vis.cyl(0.25, 0.35, 0.9), Vis.mat_unique(Color(0.85, 0.85, 0.95)), Vector3(0, 0.45, 0))
	Vis.node(vis, "Cap", Vis.sphere(0.95, 0.8), Vis.mat_unique(Color(0.35, 0.55, 1.0)), Vector3(0, 0.95, 0))
	var body := StaticBody3D.new()
	body.name = "Body"
	m.add_child(body)
	Vis.shape(body, Vis.cyl_shape(0.35, 0.9), Vector3(0, 0.45, 0))
	var a := Area3D.new()
	a.name = "BounceArea"
	m.add_child(a)
	Vis.shape(a, Vis.cyl_shape(1.0, 0.6), Vector3(0, 1.3, 0))
	return m
