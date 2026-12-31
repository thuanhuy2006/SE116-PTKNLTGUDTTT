@tool
class_name ForestBrambleWarden
extends ForestEnemy

## Gác Gai / Thầy Gai (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Vừa · THẾ THỦ PHẢN ĐÒN. Ba tư thế phải nhìn DÁNG là phân biệt được
## (map đêm: chỉ đổi màu thì chìm vào nền):
##   THỦ    cuộn thành quả cầu gai thép trắng xù to, KHÔNG có "!" – đòn cận chiến bị PHẢN (0 sát thương, Foxy bị quật `parry_damage` + hất
##          văng), đạn chỉ gây `guard_ranged_mult`;
##   QUẤT   (`whip_warn` giây cuối) quả cầu bung ra, hai roi giơ cao, "!" + vòng đỏ `whip_radius` → hai roi quét tròn một vòng, có vệt;
##   HỞ     `recover_time` giây: gục bẹp, roi rũ dưới đất, sao quay trên đầu, nhận `open_mult` sát thương.
## Dạy KIÊN NHẪN: đừng chém bừa – ra khỏi vòng roi, chờ nó gục rồi mới vào đánh.
## Búa (khi quay lại map) PHÁ thế thủ: đập vào lúc thủ → gãy gai, choáng `guard_break_stun` giây.

@export var whip_radius := 3.4
@export var whip_warn := 0.85
@export var parry_damage := 10
@export var parry_push := 9.0
@export var guard_ranged_mult := 0.15
@export var open_mult := 1.4
@export var guard_break_stun := 2.2

## Sáng màu thân gỗ tối (map đêm)
@export var body_gain := 1.7

const GUARD_COLOR := Color(0.92, 0.96, 1.0)
const WHIP_COLOR := Color(0.62, 0.95, 0.3)
const SPIN_TIME := 0.42

static var _quill_mesh: ArrayMesh
static var _whip_mesh: ArrayMesh
static var _arc_mesh: ArrayMesh

var _parry_cd := 0.0
var _broken := false
var _done := false
var _quills: MeshInstance3D
var _quill_k := 0.0
var _whips: Node3D
var _whip_arms: Array[Node3D] = []
var _whip_k := 0.0
var _open_mark := false
var _arc: MeshInstance3D
var _arc_mat: StandardMaterial3D


func _init() -> void:
	display_name = "Gác Gai"
	model_path = "res://assets/models/enemies/forest/bramble_warden/bramble_warden.glb"
	size_class = SizeClass.MEDIUM
	max_hp = 90.0
	damage = 15
	move_speed = 2.4
	turn_speed = 6.0
	attack_range = 3.6
	windup_time = 1.7
	recover_time = 1.2
	detect_radius = 9.0
	leash_radius = 14.0
	patrol_radius = 2.0
	knockback_immune = true
	interruptible = false


func body_radius() -> float:
	return 0.55

func body_height() -> float:
	return 1.1


func attack_anim_time() -> float:
	return 0.5


func _build_visual() -> void:
	add_part(sphere(0.6), Color(0.35, 0.25, 0.17), Vector3(0, 0.55, 0), Vector3(1.1, 1.0, 1.0))
	for i in 8:
		var a := TAU * i / 8.0
		add_part(cone(0.08, 0.4, 4), Color(0.85, 0.8, 0.65), Vector3(cos(a) * 0.4, 0.9, sin(a) * 0.4 - 0.1))


# ---------- Hình riêng cho ba tư thế ----------

func _build_fx() -> void:
	super()
	if Engine.is_editor_hint():
		return
	if _tint_mat:
		_tint_mat.set_shader_parameter("gain", body_gain)
	if _quill_mesh == null:
		_quill_mesh = _make_quills()
		_whip_mesh = _make_whip()
		_arc_mesh = _make_arc()
	var vm := StandardMaterial3D.new()
	vm.vertex_color_use_as_albedo = true
	vm.roughness = 0.45
	vm.emission_enabled = true
	vm.emission = Color(0.3, 0.33, 0.38)
	_quills = MeshInstance3D.new()
	_quills.mesh = _quill_mesh
	_quills.material_override = vm
	_quills.position.y = 0.55
	_quills.visible = false
	visual.add_child(_quills)
	_whips = Node3D.new()
	_whips.position.y = 0.62
	visual.add_child(_whips)
	var wm := StandardMaterial3D.new()
	wm.vertex_color_use_as_albedo = true
	wm.emission_enabled = true
	wm.emission = WHIP_COLOR * 0.35
	for sd: float in [0.0, PI]:
		var yaw := Node3D.new()
		yaw.rotation.y = sd
		var arm := MeshInstance3D.new()
		arm.mesh = _whip_mesh
		arm.material_override = wm
		yaw.add_child(arm)
		_whips.add_child(yaw)
		_whip_arms.append(arm)
	_whips.visible = false
	_arc_mat = StandardMaterial3D.new()
	_arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_arc_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_arc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_arc_mat.vertex_color_use_as_albedo = true
	_arc = MeshInstance3D.new()
	_arc.mesh = _arc_mesh
	_arc.material_override = _arc_mat
	_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arc.visible = false
	_whips.add_child(_arc)


## Quả cầu gai: vỏ thép xám + 46 gai nhọn chĩa mọi phía (nửa trên dày hơn)
static func _make_quills() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var core := SphereMesh.new()
	core.radius = 0.62
	core.height = 1.16
	core.radial_segments = 12
	core.rings = 7
	var arr := core.get_mesh_arrays()
	var cv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i: int in arr[Mesh.ARRAY_INDEX]:
		st.set_color(Color(0.36, 0.39, 0.46).lerp(Color(0.62, 0.66, 0.74), clampf(cv[i].y + 0.4, 0.0, 1.0)))
		st.add_vertex(cv[i])
	for i in 46:
		var y := 1.0 - 1.35 * (i + 0.5) / 46.0
		var a := i * 2.39996
		var q := sqrt(maxf(0.0, 1.0 - y * y))
		var d := Vector3(cos(a) * q, y, sin(a) * q)
		var x := d.cross(Vector3(0.3, 0.9, 0.2)).normalized() * 0.1
		var z := d.cross(x).normalized() * 0.1
		var base := d * 0.5
		var tip := d * rng.randf_range(1.0, 1.28)
		var ring := [base + x, base + z, base - x, base - z]
		for k in 4:
			for v: Array in [[ring[(k + 1) % 4], 0], [ring[k], 0], [tip, 1]]:
				st.set_color(Color(0.42, 0.44, 0.5) if v[1] == 0 else Color(1, 1, 1))
				st.add_vertex(v[0])
	st.generate_normals()
	return st.commit()


## Roi gai dài 1 m theo trục X (phóng theo tầm quất), hơi cong ra sau
static func _make_whip() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 14
	var pts: Array[Vector3] = []
	for i in N + 1:
		var u := float(i) / N
		pts.append(Vector3(u, 0.06 * sin(u * PI), 0.16 * u * u + 0.02 * sin(u * 14.0)))
	for i in N:
		var r0 := lerpf(0.13, 0.03, float(i) / N)
		var r1 := lerpf(0.13, 0.03, float(i + 1) / N)
		for s in 5:
			var a := TAU * s / 5.0
			var b := TAU * (s + 1) / 5.0
			var q := [pts[i] + Vector3(0, cos(a), sin(a)) * r0, pts[i] + Vector3(0, cos(b), sin(b)) * r0,
				pts[i + 1] + Vector3(0, cos(b), sin(b)) * r1, pts[i + 1] + Vector3(0, cos(a), sin(a)) * r1]
			for k: int in [0, 2, 1, 0, 3, 2]:
				st.set_color(Color(0.3, 0.5, 0.16).lerp(Color(0.8, 1.0, 0.45), float(i) / N))
				st.add_vertex(q[k])
		if i % 2 == 1:
			for sg: float in [-1.0, 1.0]:
				for v: Vector3 in [pts[i] + Vector3(-0.02, r0, 0), pts[i] + Vector3(0.02, -r0, 0), pts[i] + Vector3(0.03, 0.02, sg * (r0 + 0.12))]:
					st.set_color(Color(0.95, 0.95, 0.75))
					st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## Vệt roi: hai mảnh quạt 130° sau hai roi (bán kính 1)
static func _make_arc() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 16
	for side in 2:
		for i in N:
			var a0 := PI * side + deg_to_rad(130.0) * i / N
			var a1 := PI * side + deg_to_rad(130.0) * (i + 1) / N
			var c0 := Color(WHIP_COLOR.r, WHIP_COLOR.g, WHIP_COLOR.b, 0.75 * pow(1.0 - float(i) / N, 1.5))
			var c1 := Color(WHIP_COLOR.r, WHIP_COLOR.g, WHIP_COLOR.b, 0.75 * pow(1.0 - float(i + 1) / N, 1.5))
			var in0 := Color(c0, 0.0)
			var in1 := Color(c1, 0.0)
			var p := func(a: float, r: float) -> Vector3: return Vector3(cos(a) * r, 0, -sin(a) * r)
			for v: Array in [[p.call(a0, 0.35), in0], [p.call(a0, 1.0), c0], [p.call(a1, 1.0), c1], [p.call(a0, 0.35), in0], [p.call(a1, 1.0), c1], [p.call(a1, 0.35), in1]]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	return st.commit()


func _process(delta: float) -> void:
	if _quills == null or _asleep:
		return
	var guard := is_guarding() and not is_dead()
	_quill_k = move_toward(_quill_k, 1.0 if guard else 0.0, delta * (6.0 if guard else 9.0))
	_quills.visible = _quill_k > 0.02
	if _quills.visible:
		# bật ra quá đà rồi về, sau đó thở nhẹ
		var e := _quill_k + 0.35 * sin(_quill_k * PI) + (0.04 * sin(_state_time * 7.0) if guard else 0.0)
		_quills.scale = Vector3.ONE * maxf(e, 0.02) * 1.12
	# hở: vàng nhạt nhịp chậm + sao quay trên đầu
	if state == State.RECOVER:
		if not _open_mark:
			_open_mark = true
			StunStars.attach(self, alert_height() * 0.72).scale = Vector3.ONE * 2.0
		set_tint(Color(1.0, 0.85, 0.35), 0.22 + 0.14 * sin(_state_time * 6.0))
	elif _open_mark:
		_open_mark = false
		set_tint(Color.WHITE, 0.0)
	var warn := state == State.WINDUP and not guard and not _broken
	var hit := state == State.ATTACK
	var limp := state == State.RECOVER
	_whips.visible = (warn or hit or limp) and not is_dead()
	if not _whips.visible:
		_whip_k = 0.0
		return
	var reach := (whip_radius + maxf(total_scale() - 1.0, 0.0) * body_radius()) / maxf(total_scale(), 0.1)
	_whip_k = move_toward(_whip_k, 1.0, delta * 5.0)
	var lift := 0.0
	var ln := reach
	if warn:
		var left := windup_time - _state_time
		lift = 1.15 * _whip_k + 0.08 * sin(_state_time * 22.0)
		ln = reach * 0.62 * _whip_k
		if left < 0.14:
			lift *= left / 0.14
		_whips.rotation.y = 0.0
	elif hit:
		var k := clampf(_state_time / SPIN_TIME, 0.0, 1.0)
		_whips.rotation.y = -TAU * 1.1 * (1.0 - pow(1.0 - k, 1.7))
		_arc.scale = Vector3(reach, 1, reach)
		_arc_mat.albedo_color = Color(1, 1, 1, 1.0 - smoothstep(0.75, 1.0, k))
	else:
		# roi tuột xuống nằm bẹp trên đất
		lift = -0.1
		ln = reach * 0.55
		_whips.rotation.y = lerp_angle(_whips.rotation.y, 0.5, delta * 4.0)
	_whips.position.y = lerpf(_whips.position.y, 0.16 if limp else 0.62, minf(delta * (9.0 if limp else 20.0), 1.0))
	_arc.visible = hit
	for a in _whip_arms:
		a.rotation.z = lift
		a.scale = Vector3(maxf(ln, 0.05), 1, 1)


## "!" chỉ dành cho cú quất: thế thủ không phải sắp đánh
func show_alert(elapsed: float, remaining: float) -> void:
	if is_guarding():
		hide_alert()
		return
	super(elapsed - (windup_time - whip_warn), remaining)


func _pose_update(delta: float) -> void:
	if _pose == null:
		return
	var t := minf(delta * 12.0, 1.0)
	if state == State.RECOVER:
		# gục bẹp, thở dốc
		var up := smoothstep(recover_time - 0.35, recover_time, _state_time)
		_pose.scale = _pose.scale.lerp(Vector3(1.2, 0.6 + 0.05 * sin(_state_time * 9.0), 1.2).lerp(Vector3.ONE, up), t)
		_pose.rotation = _pose.rotation.lerp(Vector3(0.3 * (1.0 - up), 0, 0.06 * sin(_state_time * 5.0)), t)
		_pose.position = _pose.position.lerp(Vector3.ZERO, t)
		return
	if state == State.WINDUP and not is_guarding():
		# bung người, rướn cao
		_pose.scale = _pose.scale.lerp(Vector3(0.9, 1.22, 0.9), t)
		_pose.rotation = _pose.rotation.lerp(Vector3(-0.2, 0, 0.0 if windup_locked() else sin(_state_time * 40.0) * 0.04), t)
		return
	if is_guarding():
		_pose.scale = _pose.scale.lerp(Vector3(0.95, 0.75, 0.95), t)
		_pose.rotation = _pose.rotation.lerp(Vector3.ZERO, t)
		return
	super(delta)


func telegraph_time() -> float:
	return whip_warn


func is_guarding() -> bool:
	return state == State.WINDUP and _state_time < windup_time - whip_warn and not _broken


func anim_for_state(speed: float) -> StringName:
	if state == State.WINDUP:
		return &"Guard" if is_guarding() else &"Telegraph"
	if state == State.RECOVER:
		return &"Stun"
	return super(speed)


func _physics_process(delta: float) -> void:
	if _parry_cd > 0.0:
		_parry_cd -= delta
	super(delta)


func _windup_start() -> void:
	super()
	_broken = false
	_ring.visible = false


func _windup_update(delta: float) -> void:
	# không gọi super: thế thủ phủ xanh lơ, chỉ hiện vòng đỏ ở `whip_warn` giây cuối
	if _player and not windup_locked():
		face(_to_player())
	if is_guarding():
		set_tint(GUARD_COLOR, 0.12)
		_ring.visible = false
		return
	var k := clampf((_state_time - (windup_time - whip_warn)) / maxf(whip_warn - windup_aim_lock, 0.01), 0.0, 1.0)
	warn_tint(Color(1, 0.3, 0.1), 0.25 + 0.2 * sin(_state_time * 30.0))
	_ring.visible = true
	var r := whip_radius + maxf(total_scale() - 1.0, 0.0) * body_radius()
	_ring.scale = Vector3(r, 0.05, r) * (0.4 + 0.6 * k)


func _attack_start() -> void:
	super()
	_done = false


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if not _done and _state_time >= 0.15:
		_done = true
		_burst(Color(0.4, 0.55, 0.2), 14)
		shake_camera(0.15)
		Sfx.play_3d(&"fan_swing", global_position, -1.0, 0.1)
		try_hit_player(whip_radius)
	if _state_time >= 0.5:
		end_attack()
	return Vector3.ZERO


func damage_multiplier(hit_dir: Vector3) -> float:
	if state == State.RECOVER:
		return open_mult
	if not is_guarding():
		return 1.0
	if player_weapon() == W_HAMMER:
		_break_guard()
		return 1.0
	if melee_weapon():
		_parry(hit_dir)
		return 0.0
	_burst(GUARD_COLOR, 4)
	return guard_ranged_mult


var _parrying := false

## Quái cỡ vừa nên roi quất chỉ là đòn nhẹ; riêng PHẢN ĐÒN của giáp gai vẫn hất văng – phạt người chơi chém vào thế thủ
func knocks_player() -> bool:
	return _parrying or super()


## Phản đòn: gai bắn tia xanh lơ, Foxy bị quật + hất văng ra xa
func _parry(_hit_dir: Vector3) -> void:
	_burst(GUARD_COLOR, 12)
	flash(GUARD_COLOR, 0.2)
	_quill_k = 0.45   # gai giật xù lên khi đỡ
	if _parry_cd > 0.0 or _player == null:
		return
	_parry_cd = 0.6
	Sfx.play_3d(&"armor_break", global_position, -2.0, 0.08)
	var h := _player.get_node_or_null("Health")
	var hp0: int = h.get("hp") if h else 0
	_parrying = true
	hurt_player(parry_damage)
	_parrying = false
	if h and int(h.get("hp")) >= hp0:
		return   # Foxy đang bất tử: không trúng thì không văng
	var away := _player.global_position - global_position
	away.y = 0.0
	if away.length() > 0.01 and _player is CharacterBody3D:
		var cb := _player as CharacterBody3D
		cb.velocity = away.normalized() * parry_push + Vector3.UP * 5.0
		cb.set("knockback_timer", 0.35)


func _break_guard() -> void:
	_broken = true
	_burst(Color(0.85, 0.8, 0.65), 16)
	shake_camera(0.2)
	Sfx.play_3d(&"armor_break", global_position, 0.0, 0.05)
	_release_token()
	_set_state(State.STUN)


func stun_duration() -> float:
	return guard_break_stun if _broken else 2.0
