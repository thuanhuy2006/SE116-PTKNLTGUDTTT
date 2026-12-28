class_name RegionPortal
extends Area3D

## Cổng dịch chuyển giữa 2 màn của cùng một vùng (map Rừng rậm ↔ màn boss): vòng rễ cổ trên bệ đá, giữa là xoáy
## ánh sáng xanh lục (màu Lõi Sự sống) + đốm sáng bay lên. Foxy bước vào xoáy → `RegionTravel.go` sang
## `target_scene`, đứng trước cổng `target_portal` bên đó. Hướng +Z của cổng = phía Foxy bước ra khi tới
## (`arrive_distance` m trước cổng). Đá dựng chỉ ở nửa sau (-Z) để không che Foxy khi cổng quay mặt về camera.
## `enabled = false` → xoáy tắt, đi qua không có tác dụng (`set_enabled`).

@export_file("*.tscn") var target_scene := ""
@export var target_portal := ""
@export var arrive_distance := 3.2
@export var enabled := true
## Một chiều: màn đang rời được giải phóng (không quay lại được, ví dụ hốc Cổ thụ Mẹ → màn boss)
@export var one_way := false
@export var radius := 1.5
## hệ số chiều cao đá dựng (cổng nằm ở phía nam khung hình – đá ở phía camera – thì để thấp, ví dụ 0,5)
@export var stone_scale := 1.0
## false: không dựng bệ / đá / xoáy – thay bằng luồng sáng tràn ra từ hốc (đường hầm trong hốc cây, `tunnel_size`)
@export var show_visual := true
@export var tunnel_size := Vector2(3.4, 6.0)
## true: không dựng hình gì – cổng nằm giữa một lối đi, Foxy cứ đi tiếp là sang màn kế (lối mòn cánh hoa sau Cây Trăng)
@export var plain := false
## > 0: lần đầu Foxy tới gần trong bán kính này thì camera lia tới cổng một lần (báo đường đi tiếp)
@export var announce_distance := 0.0
## Bật cổng khi nút nguồn phát tín hiệu `activate_signal` / có thuộc tính `activate_property` đúng (ví dụ miệng tượng
## đá Đầm lầy mở → lối hầm sang màn boss). `activate_message`: thông báo HUD lúc cổng bật.
@export var activate_source: NodePath
@export var activate_signal: StringName = &""
@export var activate_property: StringName = &""
@export var activate_message := ""

var _cool := 0.0
var _swirl: MeshInstance3D
var _swirl_mat: ShaderMaterial
var _light: OmniLight3D
var _motes: CPUParticles3D
var _glow_mat: ShaderMaterial
var _spill_mat: ShaderMaterial
var _announced := false

const TUNNEL_GLOW_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform bool ground = false;
uniform vec4 col : source_color = vec4(0.9, 1.0, 0.92, 1.0);
uniform float power = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float k;
	if (ground) {
		// vệt sáng hình quạt: sáng nhất sát miệng hốc (UV.y = 0), nhạt dần ra xa và ra hai bên
		float along = UV.y;
		float w = mix(0.55, 1.0, along);
		k = (1.0 - smoothstep(0.0, 1.0, along)) * (1.0 - smoothstep(0.2, 1.0, abs(p.x) / w));
		k *= 0.85;
	} else {
		// lòng hốc: elip mềm, sáng hơn ở nửa dưới
		vec2 q = vec2(p.x, p.y * 0.85 + 0.1);
		k = 1.0 - smoothstep(0.15, 1.0, length(q));
		k *= mix(1.0, 0.65, UV.y < 0.5 ? (0.5 - UV.y) * 2.0 : 0.0);
	}
	float pulse = 0.85 + 0.15 * sin(TIME * 1.6);
	ALBEDO = col.rgb;
	ALPHA = clamp(k * pulse * power * 1.3, 0.0, 1.0);
}
"""

const SWIRL_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 col_a : source_color = vec4(0.25, 1.0, 0.55, 1.0);
uniform vec4 col_b : source_color = vec4(0.4, 0.85, 1.0, 1.0);
uniform float power = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float sw = sin(a * 3.0 + r * 9.0 - TIME * 3.2) * 0.5 + 0.5;
	float sw2 = sin(a * 5.0 - r * 6.0 + TIME * 2.1) * 0.5 + 0.5;
	float edge = smoothstep(1.0, 0.82, r);
	float core = smoothstep(0.55, 0.0, r);
	float k = (sw * 0.55 + sw2 * 0.25 + core * 0.8) * edge;
	ALBEDO = mix(col_b.rgb, col_a.rgb, sw) * (0.6 + core);
	ALPHA = clamp(k * 0.85 * power, 0.0, 1.0);
}
"""


func _ready() -> void:
	add_to_group("region_portal")
	collision_layer = 0
	collision_mask = 1 | 2   # Foxy3D ở layer 1 (Foxy sprite cũ ở layer 2) – lọc theo group "player"
	monitorable = false
	if get_node_or_null("Shape") == null:
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		var cyl := CylinderShape3D.new()
		cyl.radius = radius
		cyl.height = 3.0
		cs.shape = cyl
		cs.position.y = 1.5
		add_child(cs)
	_build_visual()
	body_entered.connect(_on_body_entered)
	set_enabled(enabled)
	if not activate_source.is_empty():
		_hook_source.call_deferred()


func _hook_source() -> void:
	var src := get_node_or_null(activate_source)
	if src == null:
		return
	if activate_signal != &"" and src.has_signal(activate_signal):
		src.connect(activate_signal, func(_a = null, _b = null) -> void:
			if enabled:
				return
			set_enabled(true)
			if activate_message != "":
				get_tree().call_group("hud", "flash_message", activate_message, 3.5))
	if activate_property != &"" and bool(src.get(activate_property)):
		set_enabled(true)


func _process(delta: float) -> void:
	if _cool > 0.0:
		_cool -= delta
	if announce_distance > 0.0 and not _announced and enabled:
		var pl := get_tree().get_first_node_in_group("player") as Node3D
		if pl and pl.global_position.distance_to(global_position) < announce_distance:
			_announced = true
			CameraFocus.show(self, global_position + Vector3.UP * 2.0, 1.6)
	if _swirl:
		_swirl.rotation.y += delta * 0.6
	if _light:
		_light.light_energy = (1.6 + 0.35 * sin(Time.get_ticks_msec() * 0.003)) * (1.0 if enabled else 0.15)


func set_enabled(on: bool) -> void:
	enabled = on
	if _swirl_mat:
		_swirl_mat.set_shader_parameter("power", 1.0 if on else 0.0)
	for m in [_glow_mat, _spill_mat]:
		if m:
			(m as ShaderMaterial).set_shader_parameter("power", 1.0 if on else 0.0)
	if _motes:
		_motes.emitting = on


## Chỗ Foxy đứng khi tới qua cổng này (trước mặt cổng, quay lưng lại cổng)
func arrive_transform() -> Transform3D:
	var fwd := global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.BACK
	return Transform3D(Basis.looking_at(-fwd), global_position + fwd * arrive_distance + Vector3.UP * 0.3)


func on_arrived() -> void:
	_cool = 1.0
	if _swirl:
		var tw := create_tween()
		tw.tween_property(_swirl, "scale", Vector3(1.25, 1, 1.25), 0.12)
		tw.tween_property(_swirl, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _on_body_entered(b: Node3D) -> void:
	if not enabled or _cool > 0.0 or not b.is_in_group("player") or target_scene == "":
		return
	Sfx.play(&"day_night_switch", -0.5, 0.04, 1.10)
	RegionTravel.go(self, target_scene, target_portal, one_way)


# ------------------------------------------------------------------ hình

func _build_visual() -> void:
	if plain:
		return
	if not show_visual:
		_build_tunnel_glow()
		return
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.42, 0.44, 0.4)
	stone.roughness = 0.95
	var moss := StandardMaterial3D.new()
	moss.albedo_color = Color(0.28, 0.42, 0.2)
	moss.roughness = 1.0
	var bark := StandardMaterial3D.new()
	var tex := load("res://assets/textures/tree_bark_painted.png") as Texture2D
	if tex:
		bark.albedo_texture = tex
		bark.uv1_triplanar = true
		bark.uv1_scale = Vector3.ONE * 0.6
	bark.albedo_color = Color(0.62, 0.5, 0.42)
	# bệ đá tròn 2 bậc
	for i in 2:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius + 0.9 - i * 0.45
		cm.bottom_radius = cm.top_radius + 0.15
		cm.height = 0.22
		cm.radial_segments = 18
		mi.mesh = cm
		mi.material_override = stone if i == 0 else moss
		mi.position.y = 0.06 + i * 0.2
		add_child(mi)
	# đá dựng nửa sau (-Z), cao dần về giữa
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 5:
		var a := PI + deg_to_rad(-70.0 + 35.0 * i)
		var h := (1.4 + (1.0 - absf(float(i) - 2.0) / 2.0) * 1.0) * stone_scale
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.55, h, 0.4)
		mi.mesh = bm
		mi.material_override = stone
		mi.position = Vector3(sin(a), 0, cos(a)) * (radius + 0.55) + Vector3.UP * (h * 0.5 + 0.2)
		mi.rotation = Vector3(rng.randf_range(-0.08, 0.08), a, rng.randf_range(-0.1, 0.1))
		add_child(mi)
		# mũ rêu
		var cap := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(0.6, 0.12, 0.45)
		cap.mesh = cbm
		cap.material_override = moss
		cap.position = Vector3(0, h * 0.5 + 0.03, 0)
		mi.add_child(cap)
	# vòng rễ cổ uốn quanh xoáy
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.05
	tm.outer_radius = radius + 0.2
	tm.rings = 28
	tm.ring_segments = 8
	ring.mesh = tm
	ring.material_override = bark
	ring.position.y = 0.42
	ring.scale = Vector3(1, 0.7, 1)
	add_child(ring)
	# xoáy sáng
	_swirl = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * radius * 2.0
	_swirl.mesh = pm
	_swirl_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SWIRL_SHADER
	_swirl_mat.shader = sh
	_swirl.material_override = _swirl_mat
	_swirl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_swirl.position.y = 0.46
	add_child(_swirl)
	# cột sáng mờ + đốm sáng bay lên
	_motes = CPUParticles3D.new()
	_motes.amount = 28
	_motes.lifetime = 2.2
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_motes.emission_sphere_radius = radius * 0.8
	_motes.direction = Vector3.UP
	_motes.spread = 12.0
	_motes.gravity = Vector3.ZERO
	_motes.initial_velocity_min = 0.6
	_motes.initial_velocity_max = 1.4
	_motes.scale_amount_min = 0.5
	_motes.scale_amount_max = 1.0
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.radial_segments = 4
	sm.rings = 2
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.55, 1.0, 0.7)
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.emission_enabled = true
	mm.emission = Color(0.4, 1.0, 0.6)
	sm.material = mm
	_motes.mesh = sm
	_motes.position.y = 0.6
	add_child(_motes)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.45, 1.0, 0.65)
	_light.omni_range = 6.0
	_light.position.y = 1.2
	add_child(_light)


## Đường hầm (hốc cây): luồng sáng trắng xanh dịu tràn ra từ trong hốc (như lối ra phía trước bừng sáng) – tấm sáng
## đứng lấp lòng hốc + vệt sáng loang trên mặt đất trước miệng hốc + đốm sáng bay ra + đèn
func _build_tunnel_glow() -> void:
	var sh := Shader.new()
	sh.code = TUNNEL_GLOW_SHADER
	# tấm sáng đứng trong lòng hốc (quay ra +Z)
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = sh
	_glow_mat.set_shader_parameter("ground", false)
	var card := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = tunnel_size
	card.mesh = qm
	card.material_override = _glow_mat
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.position = Vector3(0, tunnel_size.y * 0.5 - 0.2, -0.9)
	add_child(card)
	# vệt sáng loang trên đất trước miệng hốc
	_spill_mat = ShaderMaterial.new()
	_spill_mat.shader = sh
	_spill_mat.set_shader_parameter("ground", true)
	var spill := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(tunnel_size.x * 1.7, 6.5)
	spill.mesh = pm
	spill.material_override = _spill_mat
	spill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spill.position = Vector3(0, 0.06, 2.4)
	add_child(spill)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.85, 1.0, 0.9)
	_light.omni_range = 9.0
	_light.position = Vector3(0, 1.8, 0.6)
	add_child(_light)
	_motes = CPUParticles3D.new()
	_motes.amount = 30
	_motes.lifetime = 2.6
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(tunnel_size.x * 0.4, tunnel_size.y * 0.35, 0.3)
	_motes.direction = Vector3(0, 0.25, 1)
	_motes.spread = 30.0
	_motes.gravity = Vector3.ZERO
	_motes.initial_velocity_min = 0.6
	_motes.initial_velocity_max = 1.4
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.radial_segments = 4
	sm.rings = 2
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.9, 1.0, 0.92)
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.emission_enabled = true
	mm.emission = Color(0.8, 1.0, 0.85)
	sm.material = mm
	_motes.mesh = sm
	_motes.position = Vector3(0, tunnel_size.y * 0.4, -0.6)
	add_child(_motes)
