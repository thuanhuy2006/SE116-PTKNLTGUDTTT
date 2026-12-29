class_name FloodRun
extends Node3D

## Chạy thoát lũ (đảo ③ – hố lòng hồ cạn sâu 14 m): trước đó thác trên vách bắc bị đập rễ chặn – chỉ vài dòng nước rỉ
## qua kẽ rễ (`fall_top` / `fall_width`). Nguồn `source` bật (nhổ Ấn 2 khỏi ụ rễ) → ụ rễ héo (`mound`), đập rễ
## (`dam_visual`) vỡ rơi, thác đổ ầm xuống hố, rung mạnh làm khe sườn đá (lối xuống cũ) sạt lở (`rockfall`: đá rơi lấp
## khe, bật va chạm), đá thờ đáy hố (`floor_stage`) thành điểm hồi sinh, lia camera tới thác, rồi nước dâng.
## `started` = đập đã vỡ (nguồn mở rễ chắn chỗ thoát). Tùy chọn khác (bản lòng suối): `torrent`, `entry_block` /
## `exit_block`, `push_rect` – để trống thì bỏ.
## Đọc rõ nước ↔ đất: viền bọt quanh vách ở mặt nước, vệt ướt sẫm trên vách tới mực cao nhất từng ngập, rác gỗ / lá
## nổi trên mặt nước, đèn bổ sung trong hố (dựng lúc chạy).
## **Nước bám gót** (`route` có ≥ 2 điểm): nước bám theo TIẾN ĐỘ của Foxy trên đường chạy (`route` – tim tuyến các gờ),
## không theo độ cao – chạy ngang (cầu) vẫn được tính là đang chạy. Nước đuổi tới cách chân `gap` m dưới độ cao tuyến
## ở chỗ xa nhất Foxy đã tới; đứng lại (tiến độ không tăng) quá `idle_after` s thì nước bò lên `creep` m/s → khoảng 8 s
## là ngập. Mở đầu nước loang dần từ chân thác `rush_speed` (0,28 m/s – từ dưới mặt đáy lên tới gối `rush_to` mất ~3 s, không ngập tức thì). Đợt trào (`surges`: [nút có `is_on`, m, chữ HUD])
## khi chém dây leo / bước lên cầu / gờ cuối: nước dâng nhanh nhưng không vượt quá `surge_floor` m dưới chân.
## Không có `route` → nước dâng đều `speed` m/s như bản cũ.
## Ngập sâu hơn `flood_kill_depth` (SwampWaterLevel) thì chết. Đá thờ (`stages`: [checkpoint, mực nước khi hồi sinh ở
## đó]) – chết sau khi chạm → hồi sinh ở đó, nước lùi, chờ `resume_delay` s; chết trước đá thờ → nước rút về đáy, ván
## mục dựng lại, chờ Foxy xuống lại hố (`pit`) mới chạy tiếp. Foxy lên khỏi hố (ra ngoài hồ `ctrl`, cao hơn `safe_y`)
## → xong (`is_on`), nước dâng nốt. `chasing` = đang chạy (nguồn cho đợt quái bay quấy rối).

@export var ctrl: NodePath
@export var source: NodePath
@export var dam_visual: NodePath
@export var start_y := -9.8
@export var top_y := 4.4
@export var speed := 0.2
@export var safe_y := 4.2
@export var resume_delay := 1.8
## [NodePath checkpoint, float mực nước khi hồi sinh ở đó] …
@export var stages: Array = []
@export var route := PackedVector3Array()
@export var gap := 2.2
@export var creep := 0.45
@export var idle_after := 1.2
@export var catchup := 1.1
@export var max_speed := 3.2
@export var rush_to := -8.9
@export var rush_speed := 0.28
## [NodePath nút (is_on), float mét trào, String chữ HUD] …
@export var surges: Array = []
@export var surge_floor := 0.7
## Hố chạy (x0, z0, x1, z1) – chết trước đá thờ thì chờ Foxy vào lại đây mới dâng tiếp
@export var pit := Rect2()
## Thác nước từ chỗ đập vỡ: đỉnh thác (thế giới) và bề rộng; hướng mặt thác theo `rotation.y` của đập
@export var fall_top := Vector3.INF
@export var fall_width := 5.0
@export var wade_slow := 0.55
## Nước chờ trước khi tràn (camera đang lia tới đập vỡ – Foxy bị khóa điều khiển)
@export var start_delay := 2.6
@export var rockfall: NodePath
@export var torrent: NodePath
@export var mound: NodePath
@export var entry_block: NodePath
@export var exit_block: NodePath
@export var floor_stage: NodePath
@export var focus_at := Vector3.INF
## Dốc lòng suối (x0, z0, rộng, sâu) – mặt dốc cao `push_y0` ở x0 → `push_y1` ở x0 + rộng; lũ đẩy về −x
@export var push_rect := Rect2()
@export var push_y0 := -9.5
@export var push_y1 := 4.2
@export var push_speed := 12.0
## Đèn bổ sung trong hố (0 = tắt)
@export var pit_light := 0.9

var escaping := false
var done := false
var chasing := false
var is_on: bool:
	get:
		return done
var started: bool:
	get:
		return _started
var _started := false
var _resume_t := 0.0
var _y := 0.0
var _best := 0.0
var _idle := 0.0
var _surge := 0.0
var _surged := {}
var _armed := false
var _cum := PackedFloat32Array()
## Thác lũ + dòng rỉ: thác nước map Rừng (`flow_waterfall.tscn` – script `Waterfall`), tô màu nước lũ đầm
const FALL_SCENE := "res://entities/objects/water/flow_waterfall.tscn"
const FALL_COLORS := {"color_deep": Color(0.31, 0.28, 0.18), "color_mid": Color(0.45, 0.4, 0.26),
	"color_light": Color(0.82, 0.78, 0.6), "color_foam": Color(0.94, 0.92, 0.84)}
var _fall: Node3D
var _fall_h := -1.0
var _fx: Node3D
var _foam: Array[MeshInstance3D] = []
var _stain: Array[MeshInstance3D] = []
var _debris: Array = []
var _max_y := -INF
var _trickles: Array[Node3D] = []

const FOAM_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform float t;
uniform sampler2D foam_tex : filter_linear_mipmap, repeat_enable;
// radial = true: đám bọt tròn (chân thác) – mép tấm tròn; false: dải bọt dọc vách (UV.y = 0 sát vách)
uniform bool radial = false;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float edge = radial ? 1.0 - length(UV - 0.5) * 2.0 : 1.0 - UV.y;
	float f1 = texture(foam_tex, wp.xz * 0.26 + vec2(t * 0.05, -t * 0.035)).r;
	float f2 = texture(foam_tex, wp.xz * 0.15 - vec2(t * 0.02, t * 0.045)).r;
	float f = max(f1, f2 * 0.85);
	float a = smoothstep(0.2, 0.62, f * (0.35 + edge * 1.15)) * smoothstep(0.0, 0.3, edge + f * 0.25);
	ALBEDO = vec3(0.94, 0.93, 0.85);
	ALPHA = a * 0.92;
}
"""




func _ready() -> void:
	add_to_group("arena")
	_cum.resize(route.size())
	for i in route.size():
		_cum[i] = 0.0 if i == 0 else _cum[i - 1] + route[i].distance_to(route[i - 1])
	var tn := get_node_or_null(torrent) as Node3D
	if tn:
		tn.visible = false
	if pit.has_area() and pit_light > 0.0:
		var l := OmniLight3D.new()
		l.name = "PitLight"
		l.top_level = true
		l.light_color = Color(1.0, 0.95, 0.84)
		l.light_energy = pit_light
		l.omni_range = maxf(pit.size.x, pit.size.y) * 0.75
		l.omni_attenuation = 0.6
		l.shadow_enabled = false
		add_child(l)
		l.global_position = Vector3(pit.get_center().x, start_y + 7.0, pit.get_center().y - 2.0)
	_build_trickles()


var _roaring := false


## Tiếng nước lũ: từ lúc đập vỡ tới lúc thoát lên bờ (chết, chờ xuống lại hố thì ngừng)
func _flood_sfx(on: bool) -> void:
	if on == _roaring:
		return
	_roaring = on
	if on:
		Sfx.start_loop(&"flood_rush", 0.0, 1.0)
	else:
		Sfx.stop_loop(&"flood_rush", 1.2)


func _exit_tree() -> void:
	_flood_sfx(false)


func _physics_process(delta: float) -> void:
	_flood_sfx(_started and not done and not _armed)
	if done:
		if _fx:
			var c0 := get_node_or_null(ctrl)
			if c0:
				_y = float(c0.call("water_y"))
			_update_fx(delta)
		return
	var c := get_node_or_null(ctrl)
	if c == null:
		return
	if not _started:
		var s := get_node_or_null(source)
		if s == null or bool(s.get("is_on")):
			_start(c)
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	_update_fall()
	_update_fx(delta)
	_push_player(p, delta)
	if _armed:
		# chết trước đá thờ: chờ Foxy xuống lại hố
		if p and p.visible and pit.has_point(Vector2(p.global_position.x, p.global_position.z)) and p.global_position.y < safe_y - 1.5:
			_armed = false
			chasing = true
			_best = 0.0
			_idle = 0.0
		return
	if p and p.visible and p.global_position.y > safe_y and not bool(c.call("owns", p.global_position)):
		done = true
		escaping = false
		chasing = false
		c.call("flood", top_y, speed * 3.0)
		get_tree().call_group("hud", "flash_message", "Thoát lũ!", 2.0)
		set_physics_process(true)
		return
	if _resume_t > 0.0:
		_resume_t -= delta
		if _resume_t <= 0.0:
			chasing = true
		return
	if route.size() < 2:
		return   # bản cũ: SwampWaterLevel.flood tự dâng đều
	_step_chase(c, p, delta)


func _step_chase(c: Node, p: Node3D, delta: float) -> void:
	var v := 0.0
	if _y < rush_to:
		v = rush_speed
	elif p:
		var sv := route_s(p.global_position)
		if sv > _best + 0.4:
			_best = sv
			_idle = 0.0
		else:
			_idle += delta
		var target := route_y(_best) - gap
		v = maxf(0.0, target - _y) * catchup + (creep if _idle > idle_after else 0.12)
	v = minf(v, max_speed)
	# đợt trào theo mốc
	for i in surges.size():
		if _surged.has(i):
			continue
		var n := get_node_or_null(surges[i][0])
		if n and bool(n.get("is_on")):
			_surged[i] = true
			_surge += float(surges[i][1])
			get_tree().call_group("hud", "flash_message", str(surges[i][2]), 2.0)
			if p and p.has_method("trigger_screen_shake"):
				p.call("trigger_screen_shake", 0.22, 0.6)
	var y := _y + v * delta
	if _surge > 0.0 and p:
		var step := minf(_surge, 1.6 * delta)
		_surge -= step
		y += clampf((p.global_position.y - surge_floor) - y, 0.0, step)
	_set_y(c, minf(y, top_y))
	# lội nước tới gối thì chậm lại
	if p and p.global_position.y < _y - 0.1 and p.has_method("apply_player_slow"):
		p.call("apply_player_slow", wade_slow, 0.2)


func _set_y(c: Node, y: float) -> void:
	_y = y
	c.call("flood_set", y)


func _start(c: Node) -> void:
	_started = true
	escaping = true
	chasing = true
	# ván mục bị giẫm lúc khám phá trước đó: dựng lại, chưa tính đợt trào
	for pl in get_tree().get_nodes_in_group("flood_plank"):
		pl.call("reset_all")
	var fs := get_node_or_null(floor_stage)
	var pl0 := get_tree().get_first_node_in_group("player") as Node3D
	if fs and pl0 and fs.has_method("is_current") and not bool(fs.call("is_current")) and fs.has_method("_on_body_entered"):
		fs.call("_on_body_entered", pl0)
	_apply_blocks()
	_drop_rocks(true)
	for t in _trickles:
		t.queue_free()
	_trickles.clear()
	_build_fx()
	_y = start_y
	c.call("flood_set", start_y)
	c.call("flood", top_y, 0.0 if route.size() >= 2 else speed)
	if route.size() >= 2:
		_resume_t = start_delay
		chasing = false
	get_tree().call_group("hud", "flash_message", "ĐẬP VỠ! Khe đá sạt lở bịt lối cũ – leo lên bờ bắc trước khi nước ngập đầu!", 3.0)
	var p := get_tree().get_first_node_in_group("player")
	if p and p.has_method("trigger_screen_shake"):
		p.call("trigger_screen_shake", 0.3, 1.4)
	var dv := get_node_or_null(dam_visual) as Node3D
	if dv:
		var tw := create_tween()
		tw.tween_property(dv, "rotation:z", 1.2, 0.8).set_trans(Tween.TRANS_BACK)
		tw.parallel().tween_property(dv, "position:y", dv.position.y - 16.0, 1.6).set_ease(Tween.EASE_IN)
		tw.tween_callback(dv.hide)   # rễ đập rơi hẳn xuống nước – không nằm vắt ngang gờ / khe
		for ch in dv.get_children():
			if ch is CollisionShape3D:
				(ch as CollisionShape3D).set_deferred("disabled", true)
		if fall_top != Vector3.INF:
			CameraFocus.show(self, fall_top + Vector3(0, -4, 3), 0.6)
		elif focus_at != Vector3.INF:
			CameraFocus.show(self, focus_at, 0.9)
	if fall_top != Vector3.INF:
		_fall = _make_fall(fall_width, fall_top.y - start_y, 0.9, 2.2)
		_fall.global_position = fall_top
		if dv:
			_fall.rotation.y = dv.global_rotation.y
		_update_fall()


func _update_fall() -> void:
	if _fall == null:
		return
	# chân thác bám mặt nước lũ (đổi chiều cao khi lệch > 0,15 m – Waterfall dựng lại mesh)
	var h := maxf(fall_top.y - minf(_y, fall_top.y - 0.2), 0.2)
	if absf(h - _fall_h) > 0.15:
		_fall_h = h
		_fall.set("height", h)


## Tiến độ (m) dọc `route` của điểm gần nhất với `p` (chỉ xét đoạn trong 4,5 m ngang / 2,2 m đứng); −1 nếu lệch xa
func route_s(p: Vector3) -> float:
	var best := -1.0
	var bd := 1e9
	for i in range(1, route.size()):
		var a := route[i - 1]
		var ab := route[i] - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var q := a + ab * t
		var dh := Vector2(p.x - q.x, p.z - q.z).length()
		var dv := absf(p.y - q.y)
		if dh < 4.5 and dv < 2.2 and dh + dv < bd:
			bd = dh + dv
			best = _cum[i - 1] + t * ab.length()
	return best


func route_y(s: float) -> float:
	for i in range(1, route.size()):
		if s <= _cum[i]:
			var t := (s - _cum[i - 1]) / maxf(_cum[i] - _cum[i - 1], 0.0001)
			return lerpf(route[i - 1].y, route[i].y, t)
	return route[route.size() - 1].y if route.size() > 0 else top_y


## Tiến độ tại điểm gần nhất (cho đá thờ)
func progress_at(p: Vector3) -> float:
	return maxf(route_s(p), 0.0)


## Level: Foxy vừa hồi sinh → về đá thờ (nước lùi, chờ rồi dâng tiếp) hoặc chưa chạm đá thờ thì chạy lại từ đáy
func on_player_respawned() -> void:
	if not escaping or done:
		return
	var c := get_node_or_null(ctrl)
	if c == null:
		return
	var at_stage := false
	var y := start_y
	var stage_pos := Vector3.INF
	for st in stages:
		var cp := get_node_or_null(st[0]) as Node3D
		if cp and cp.has_method("is_current") and bool(cp.call("is_current")):
			y = float(st[1])
			at_stage = true
			stage_pos = cp.global_position
	for pl in get_tree().get_nodes_in_group("flood_plank"):
		pl.call("reset")
	_surge = 0.0
	_idle = 0.0
	if route.size() < 2:
		c.call("flood_set", y)
		c.set("flood_paused", true)
		_resume_t = resume_delay
		get_tree().create_timer(resume_delay).timeout.connect(func() -> void: c.set("flood_paused", false))
		return
	_set_y(c, y)
	if at_stage:
		_best = progress_at(stage_pos)
		_resume_t = resume_delay
		chasing = false   # quái bay chờ nước dâng lại mới ra tiếp
	else:
		_armed = true
		chasing = false
		_surged.clear()
		for pl in get_tree().get_nodes_in_group("flood_plank"):
			pl.call("reset_all")


## Lối cũ bị lũ bịt, chỗ thoát mở, dòng lũ hiện, ụ rễ héo (cả khi debug bắt đầu sau đoạn này – `apply_done_state`)
func _apply_blocks() -> void:
	_set_block(entry_block, true)
	_set_block(exit_block, false)
	var tn := get_node_or_null(torrent) as Node3D
	if tn:
		tn.visible = true
	var mn := get_node_or_null(mound) as Node3D
	if mn and mn.visible:
		var tw := mn.create_tween()
		tw.tween_property(mn, "scale", Vector3(1.1, 0.35, 1.1), 1.4).set_trans(Tween.TRANS_QUAD)
		for mi in mn.find_children("*", "MeshInstance3D", true, false):
			var m := (mi as MeshInstance3D).material_override as StandardMaterial3D
			if m:
				tw.parallel().tween_property(m, "albedo_color", Color(0.5, 0.44, 0.34), 1.4)


func _set_block(path: NodePath, on: bool) -> void:
	var b := get_node_or_null(path)
	if b == null:
		return
	for ch in b.get_children():
		if ch is CollisionShape3D:
			(ch as CollisionShape3D).set_deferred("disabled", not on)


## Debug (SwampDebugStart): coi như đã thoát lũ
func apply_done_state() -> void:
	_started = true
	done = true
	escaping = false
	chasing = false
	_apply_blocks()
	_drop_rocks(false)
	for t in _trickles:
		t.queue_free()
	_trickles.clear()
	var dv := get_node_or_null(dam_visual) as Node3D
	if dv:
		dv.visible = false
		for ch in dv.get_children():
			if ch is CollisionShape3D:
				(ch as CollisionShape3D).set_deferred("disabled", true)


## Đang đứng trên dốc lòng suối lúc lũ ào xuống → bị đẩy xuống (không leo ngược lên đường cũ được)
func _push_player(p: Node3D, delta: float) -> void:
	if p == null or not p.visible or not push_rect.has_area():
		return
	var q := p.global_position
	if not push_rect.has_point(Vector2(q.x, q.z)):
		return
	var sy := lerpf(push_y0, push_y1, clampf((q.x - push_rect.position.x) / push_rect.size.x, 0.0, 1.0))
	if q.y < sy - 1.0 or q.y > sy + 1.6:
		return
	p.global_position.x -= push_speed * delta
	if p.has_method("apply_player_slow"):
		p.call("apply_player_slow", 0.6, 0.2)


## Viền bọt quanh vách ở mặt nước + vệt ướt trên vách + rác nổi (đọc rõ đâu là nước đang dâng)
func _build_fx() -> void:
	if _fx or not pit.has_area():
		return
	_fx = Node3D.new()
	_fx.name = "FloodFx"
	_fx.top_level = true
	add_child(_fx)
	_fx.global_transform = Transform3D.IDENTITY
	var fm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = FOAM_SHADER
	fm.shader = sh
	var foam_tex := load("res://assets/textures/swamp/water_foam.png") as Texture2D
	fm.set_shader_parameter("foam_tex", foam_tex)
	# đám bọt cuộn ở chân thác (tròn, rộng) – cùng ảnh bọt
	if fall_top != Vector3.INF:
		var fm2 := fm.duplicate() as ShaderMaterial
		fm2.set_shader_parameter("radial", true)
		var cf := MeshInstance3D.new()
		var cpm := PlaneMesh.new()
		cpm.size = Vector2(fall_width * 2.4, 9.0)
		cf.mesh = cpm
		cf.material_override = fm2
		cf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fx.add_child(cf)
		cf.global_position = Vector3(fall_top.x, start_y, fall_top.z + 3.6)
		_foam.append(cf)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.13, 0.12, 0.08, 0.55)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var r := pit
	var fw := 1.8
	# [tâm x, tâm z, dài, góc y, pháp tuyến vào trong (x, z)]
	var sides := [
		[r.position.x, r.get_center().y, r.size.y, PI * 0.5, Vector2(1, 0)],
		[r.end.x, r.get_center().y, r.size.y, PI * 0.5, Vector2(-1, 0)],
		[r.get_center().x, r.position.y, r.size.x, 0.0, Vector2(0, 1)],
		[r.get_center().x, r.end.y, r.size.x, 0.0, Vector2(0, -1)],
	]
	for sd in sides:
		var nrm: Vector2 = sd[4]
		var f := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(float(sd[2]), fw)
		pm.subdivide_width = 0
		f.mesh = pm
		f.material_override = fm
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fx.add_child(f)
		# UV.y = 0 ở mép −z cục bộ của PlaneMesh → xoay sao cho −z cục bộ hướng ra vách
		var basis := Basis(Vector3.UP, float(sd[3]))
		var out := Vector3(-nrm.x, 0, -nrm.y)
		if basis * Vector3(0, 0, -1) != out and (basis * Vector3(0, 0, -1)).dot(out) < 0.0:
			basis = Basis(Vector3.UP, float(sd[3]) + PI)
		f.transform = Transform3D(basis, Vector3(float(sd[0]) + nrm.x * fw * 0.5, start_y, float(sd[1]) + nrm.y * fw * 0.5))
		_foam.append(f)
		var st := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(float(sd[2]), 1.0)
		st.mesh = qm
		st.material_override = sm
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		st.visible = false
		_fx.add_child(st)
		st.transform = Transform3D(Basis(Vector3.UP, float(sd[3])), Vector3(float(sd[0]) + nrm.x * 0.12, start_y, float(sd[1]) + nrm.y * 0.12))
		_stain.append(st)
	# rác nổi: khúc gỗ, lá súng, ván gãy (đồ map Rừng + gói ván)
	var rng := RandomNumberGenerator.new()
	rng.seed = 314
	var log_ps := load("res://assets/models/swamp/props/drift_log.tscn") as PackedScene
	var lily_ps := load("res://assets/models/jungle/flora/lily.tscn") as PackedScene
	for i in 16:
		var mi: Node3D
		if i % 3 == 0:
			mi = log_ps.instantiate()
			mi.scale = Vector3.ONE * rng.randf_range(0.6, 0.9)
			mi.rotation = Vector3(0, rng.randf() * TAU, rng.randf_range(-0.1, 0.1))
		elif i % 3 == 1:
			mi = lily_ps.instantiate()
			mi.scale = Vector3.ONE * rng.randf_range(0.8, 1.3)
			mi.rotation.y = rng.randf() * TAU
		else:
			mi = Node3D.new()
			SwampPlankKit.deck(mi, Vector3(0.9, 0.1, rng.randf_range(1.2, 1.9)), false, rng, true)
			mi.rotation = Vector3(rng.randf_range(-0.1, 0.1), rng.randf() * TAU, rng.randf_range(-0.1, 0.1))
		_fx.add_child(mi)
		var pos := Vector2(rng.randf_range(r.position.x + 2.0, r.end.x - 2.0), rng.randf_range(r.position.y + 2.0, r.end.y - 2.0))
		_debris.append([mi, pos, rng.randf() * TAU, Vector2(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.25, 0.25))])
	_update_fx(0.0)


func _update_fx(delta: float) -> void:
	if _fx == null:
		return
	var wet := _y > start_y + 0.15
	_max_y = maxf(_max_y, _y)
	var tt := Time.get_ticks_msec() * 0.001
	for f in _foam:
		f.visible = wet
		f.global_position.y = _y + 0.1
		((f.material_override) as ShaderMaterial).set_shader_parameter("t", tt)
	var sh := _max_y - _y
	for st in _stain:
		st.visible = wet or sh > 0.2
		var lo := maxf(_y, start_y)
		var hh := maxf(_max_y + 0.25 - lo, 0.05)
		st.scale = Vector3(1, hh, 1)
		st.global_position.y = lo + hh * 0.5
	for d in _debris:
		var mi := d[0] as Node3D
		mi.visible = wet
		var pos: Vector2 = d[1]
		var v: Vector2 = d[3]
		pos += v * delta
		if not pit.grow(-1.5).has_point(pos):
			v = -v
			d[3] = v
		d[1] = pos
		mi.global_position = Vector3(pos.x, _y + 0.05 + sin(tt * 1.7 + float(d[2])) * 0.04, pos.y)


## Khe sườn đá sạt lở: bật va chạm, đá rơi từ trên xuống lấp khe (`animate` false: hiện ngay)
func _drop_rocks(animate: bool) -> void:
	var rf := get_node_or_null(rockfall)
	if rf == null:
		return
	for ch in rf.get_children():
		if ch is CollisionShape3D:
			(ch as CollisionShape3D).set_deferred("disabled", false)
	var rocks := rf.get_node_or_null("Rocks")
	if rocks == null:
		return
	var i := 0
	for r in rocks.get_children():
		var n := r as Node3D
		n.visible = true
		if animate:
			var rest := n.position
			n.position = rest + Vector3(randf_range(-1.0, 1.0), 14.0 + i * 0.6, randf_range(-1.0, 1.0))
			var tw := n.create_tween()
			tw.tween_interval(0.35 + i * 0.07)
			tw.tween_property(n, "position", rest, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		i += 1


## Nước rỉ qua kẽ đập rễ (trước khi vỡ): vài dòng thác mảnh từ đập xuống đáy hố – báo trước "chỗ này sẽ vỡ"
func _build_trickles() -> void:
	if fall_top == Vector3.INF:
		return
	var dv := get_node_or_null(dam_visual) as Node3D
	for k in 3:
		var top := (dv.global_position.y + 1.2 + k * 0.6) if dv else fall_top.y - 2.0
		var wf := _make_fall(0.3 + k * 0.08, top - start_y, 0.15, 0.5)
		wf.set("splash_enabled", false)
		var off := (k - 1) * fall_width * 0.3
		wf.global_position = Vector3(fall_top.x + off, top, fall_top.z + 0.15)
		_trickles.append(wf)


## Thác nước (scene thác map Rừng) rộng `w`, cao `h`, đặt top_level; tô màu nước lũ
func _make_fall(w: float, h: float, lip: float, spread: float) -> Node3D:
	var wf: Node3D = (load(FALL_SCENE) as PackedScene).instantiate()
	wf.top_level = true
	add_child(wf)
	wf.set("width", w)
	wf.set("height", maxf(h, 0.5))
	wf.set("lip_length", lip)
	wf.set("bend_radius", 0.3)
	wf.set("flow_speed", 2.0)
	wf.set("pool_spread", spread)
	for mi in wf.find_children("*", "MeshInstance3D", true, false):
		var mm := (mi as MeshInstance3D).mesh
		var sm := (mm.surface_get_material(0) if mm else null) as ShaderMaterial
		if sm:
			for key in FALL_COLORS:
				sm.set_shader_parameter(key, FALL_COLORS[key])
			sm.set_shader_parameter("emission_strength", 0.3)
	return wf
