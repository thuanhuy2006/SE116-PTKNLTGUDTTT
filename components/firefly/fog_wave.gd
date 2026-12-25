class_name FogWave
extends NightFog

## SÓNG SƯƠNG (map Rừng đêm – P5 Rừng già): sương dày THƯỜNG TRỰC như P3, P4 (đi bằng ánh sáng đom đóm); cứ một nhịp, một bức
## tường sương cao ~6 m lăn từ ĐÔNG sang TÂY (`speed` m/s) qua cả vùng `rect`. Trước mặt sóng, gió HÚT sương đi: `warn_time` giây
## cuối trước khi sóng chạm, chỗ đó quang hẳn (kèm đất rung, lá bay về phía sóng, rìa phải màn hình sáng lạnh) – lúc nhìn rõ nhất
## cũng là lúc nguy hiểm nhất. Sóng qua là sương phủ kín lại ngay.
## Trúng sóng ngoài chỗ trú: mất `hit_part` nửa vùng sáng + bị đẩy về tây; hết đom đóm thì mất `hit_damage` máu và mất tỉnh táo ngay.
## Chỗ trú: trong hốc cây chữ C (WaveShelter, group "wave_shelter") hoặc vùng sáng đèn đã thắp / lồng. Sóng không tác động lên quái.
## `segments` = [z_đầu, z_cuối, chu kỳ (s)]: chu kỳ theo hàng Foxy đang đứng.

const WALL_SHADER := preload("res://assets/shaders/fog_wave.gdshader")
const DAMAGE_NUMBERS := preload("res://ui/hud/damage_numbers.gd")
const MAX_FRONTS := 4
const FAR := 1.0e6
const COLD := Color(0.62, 0.85, 1.0)

@export var speed := 10.0
## Mép dải quang: sương tan / khép trong chừng này giây
@export var suck_edge := 0.5
@export var warn_time := 2.0
@export var wall_depth := 8.0
@export var wall_height := 6.0
## Trúng sóng mất chừng này phần ánh sáng (của lượng đầy)
@export var hit_part := 0.5
@export var hit_damage := 5
@export var segments: Array = []
## Đứng quanh vùng (trạm nghỉ phía nam) vẫn thấy sóng chạy – cách mép vùng tối đa chừng này
@export var watch_margin := 24.0

## Các mặt sóng đang chạy (đông → tây); mỗi phần tử {x, warned, done}
var fronts: Array = []
var hits := 0
var _until_next := 2.0
var _row_period := 10.0
var _walls: Array[Node3D] = []
var _leaves: CPUParticles3D
var _edge: ColorRect
var _edge_mat: ShaderMaterial


func _ready() -> void:
	super()
	for i in _mats.size():
		_mats[i].set_shader_parameter("wave_on", 1.0)
		_mats[i].set_shader_parameter("wave_base", 0.12 if i == 0 else 0.0)   # lúc bị hút: chỉ còn lớp mỏng sát đất
		_mats[i].set_shader_parameter("wave_speed", speed)
		_mats[i].set_shader_parameter("wave_suck", warn_time)
		_mats[i].set_shader_parameter("wave_edge", suck_edge)
	_build_walls()
	_build_leaves()
	_build_edge()
	_push_fronts()


# ---------- Hình ----------

## Tường sương: các lớp nằm ngang chồng nhau, lớp trên ngả về trước; vật liệu dùng chung cho mọi mặt sóng
func _build_walls() -> void:
	var n := 6
	var mats: Array[ShaderMaterial] = []
	var tex: Texture2D = _mats[0].get_shader_parameter("noise_tex")
	for k in n:
		var h := lerpf(0.5, wall_height, float(k) / (n - 1))
		var m := ShaderMaterial.new()
		m.shader = WALL_SHADER
		m.set_shader_parameter("noise_tex", tex)
		m.set_shader_parameter("fog_color", fog_color.lerp(COLD, 0.25))
		m.set_shader_parameter("crest_color", COLD)
		m.set_shader_parameter("rect", rect)
		m.set_shader_parameter("layer", float(k) / (n - 1))
		m.set_shader_parameter("hole_shift_z", (h - 0.8) / tan(deg_to_rad(camera_pitch_deg)))
		m.set_shader_parameter("fade", _fade)
		m.render_priority = 13 + k
		mats.append(m)
		_mats.append(m)
	for i in MAX_FRONTS:
		var w := Node3D.new()
		w.name = "Wall%d" % i
		w.top_level = true
		w.visible = false
		add_child(w)
		for k in n:
			var u := float(k) / (n - 1)
			var pm := PlaneMesh.new()
			pm.size = Vector2(wall_depth * lerpf(1.25, 0.7, u), rect.w - rect.y)
			var mi := MeshInstance3D.new()
			mi.mesh = pm
			mi.material_override = mats[k]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = Vector3(pm.size.x * 0.5 - 1.4 * u, lerpf(0.5, wall_height, u), 0)
			w.add_child(mi)
		_walls.append(w)


func _build_leaves() -> void:
	_leaves = CPUParticles3D.new()
	_leaves.name = "WindLeaves"
	_leaves.top_level = true
	_leaves.emitting = false
	_leaves.amount = 36
	_leaves.lifetime = 1.6
	_leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_leaves.emission_box_extents = Vector3(9, 1.6, 7)
	_leaves.direction = Vector3(1, 0.12, 0)   # bị hút về phía sóng
	_leaves.spread = 12.0
	_leaves.gravity = Vector3(3, -0.6, 0)
	_leaves.initial_velocity_min = 9.0
	_leaves.initial_velocity_max = 14.0
	_leaves.angular_velocity_min = -360.0
	_leaves.angular_velocity_max = 360.0
	_leaves.scale_amount_min = 0.6
	_leaves.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(0.24, 0.12)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(0.62, 0.72, 0.42)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	_leaves.mesh = q
	_leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_leaves)


func _build_edge() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 0
	add_child(cl)
	_edge_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;
uniform float k = 0.0;
void fragment() {
	float e = smoothstep(0.72, 1.0, UV.x);
	COLOR = vec4(0.62, 0.85, 1.0, e * e * k * (0.75 + 0.25 * sin(TIME * 18.0)));
}"
	_edge_mat.shader = sh
	_edge = ColorRect.new()
	_edge.material = _edge_mat
	_edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.visible = false
	cl.add_child(_edge)


# ---------- Nhịp sóng ----------

## Sương còn lại (0..1) tại x: 1 = dày, 0 = đang bị hút quang ngay trước mặt sóng
func wave_env(x: float) -> float:
	var clear := 0.0
	for f: Dictionary in fronts:
		var tau: float = (f.x - x) / speed
		clear = maxf(clear, (1.0 - smoothstep(warn_time, warn_time + suck_edge, tau)) * smoothstep(-0.25, 0.0, tau))
	return 1.0 - clear


func thickness_at(p: Vector3) -> float:
	return super(p) * wave_env(p.x)


## Chu kỳ ở chỗ p
func period_at(p: Vector3) -> float:
	for s: Array in segments:
		if p.z >= s[0] and p.z < s[1]:
			return s[2]
	return segments[0][2] if not segments.is_empty() else 10.0


func _in_rect(p: Vector3, margin := 0.0) -> bool:
	return p.x >= rect.x - margin and p.x <= rect.z + margin and p.z >= rect.y - margin and p.z <= rect.w + margin


## Giây còn lại tới lúc mặt sóng kế tiếp chạm p (INF = chưa có sóng nào đang tới)
func eta(p: Vector3) -> float:
	var best := INF
	for f: Dictionary in fronts:
		if f.x > p.x:
			best = minf(best, (f.x - p.x) / speed)
	return best


func is_sheltered(p: Vector3) -> bool:
	for s in get_tree().get_nodes_in_group("wave_shelter"):
		if s.call("shelters", p):
			return true
	for n in get_tree().get_nodes_in_group("firefly_light"):
		if n.has_method("lights_point") and n.lights_point(p):
			return true
	return false


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		return
	if _fade <= 0.5:
		return
	var p := _player.global_position
	var watching := _in_rect(p, watch_margin)
	if watching:
		# đổi hàng giữa chừng: nhịp đang đếm theo ngay chu kỳ của hàng mới (không bị sóng tới sớm hơn nhịp của hàng đang đứng)
		var per := period_at(p)
		if not is_equal_approx(per, _row_period):
			_until_next += per - _row_period
			_row_period = per
		_until_next -= delta
		if _until_next <= 0.0 and fronts.size() < MAX_FRONTS:
			_until_next = period_at(p)
			_row_period = _until_next
			fronts.append({"x": rect.z + speed * (warn_time + suck_edge + 0.3), "warned": false, "done": false})
	var inside := _in_rect(p)
	var glow := 0.0
	for f: Dictionary in fronts.duplicate():
		f.x -= speed * delta
		if f.x < rect.x - wall_depth:
			fronts.erase(f)
			continue
		var left: float = (f.x - p.x) / speed
		if watching and not f.warned and left <= warn_time and left > 0.0:
			f.warned = true
			_warn(inside)
		if inside and left > 0.0 and left <= warn_time:
			glow = maxf(glow, 1.0 - left / warn_time)
		# thân sóng ~0,6 s: hở ra lúc nào trong đó là trúng
		if inside and not f.done and left <= -0.05:
			if left < -0.6:
				f.done = true
			elif not is_sheltered(p):
				f.done = true
				_hit(p)
		elif not inside and left < 0.0:
			f.done = true
	_leaves.global_position = p + Vector3(-6, 1.6, 0)
	_leaves.emitting = glow > 0.0
	_edge.visible = glow > 0.01
	_edge_mat.set_shader_parameter("k", glow * 0.55)
	_push_fronts()


func _push_fronts() -> void:
	var arr := PackedFloat32Array()
	for i in MAX_FRONTS:
		var x: float = fronts[i].x if i < fronts.size() else FAR
		arr.append(x)
		var w := _walls[i]
		w.visible = i < fronts.size() and x > rect.x - wall_depth and _fade > 0.001
		if w.visible:
			w.global_position = Vector3(x, floor_y, (rect.y + rect.w) * 0.5)
	for m in _mats:
		m.set_shader_parameter("fronts", arr)


func _warn(inside: bool) -> void:
	Sfx.play(&"fan_wind_wave", -4.0 if inside else -14.0, 0.03, 0.55)
	if inside:
		_shake(0.09, 14)


func _hit(p: Vector3) -> void:
	var h := _player.get_node_or_null("Health")
	if _player.get("cinematic_lock") == true or (h and int(h.get("hp")) <= 0):
		return
	hits += 1
	Sfx.play(&"fan_tornado", -3.0, 0.03, 0.8)
	_shake(0.2, 6)
	var swarm := get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm
	if swarm and swarm.dim(hit_part, p + Vector3(-5, 2.2, 0)):
		var dn := DAMAGE_NUMBERS.of(get_tree())
		if dn:
			dn.call("text", p + Vector3.UP * 2.6, "Mất nửa ánh sáng!", COLD, 20)
	else:
		if h:
			h.call("damage", hit_damage, p + Vector3(2, 0, 0))
		if swarm:
			swarm.dark_shock()
	_player.set("velocity", Vector3(-9.0, 2.0, 0.0))
	_player.set("knockback_timer", 0.28)
	get_tree().call_group("hud", "show_hint", "Sóng sương tới thì nấp vào hốc cây, hoặc cạnh đèn sáng!")


func _shake(strength: float, times: int) -> void:
	var cam := get_viewport().get_camera_3d()
	var st := get_node_or_null("/root/SettingsManager")
	if st:
		strength *= float(st.get("screen_shake"))
	if cam == null or strength <= 0.0:
		return
	var t := cam.create_tween()
	for i in times:
		t.tween_property(cam, "h_offset", randf_range(-1, 1) * strength, 0.05)
		t.parallel().tween_property(cam, "v_offset", randf_range(-1, 1) * strength, 0.05)
	t.tween_property(cam, "h_offset", 0.0, 0.06)
	t.parallel().tween_property(cam, "v_offset", 0.0, 0.06)
