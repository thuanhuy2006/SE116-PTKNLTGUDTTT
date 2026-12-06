class_name ChasmCurtain
extends StaticBody3D

## Màn chắn khe nhìn thấy được (thay tường vô hình chặn nhảy tắt qua khe khi cầu chưa hạ / cột chưa đổ):
## - Va chạm hộp (layer 4, như tường vô hình cũ) + màn sáng rune / hơi nóng dựng đứng giữa khe (shader cộng sáng,
##   chân sáng, vệt bốc lên, dải rune trôi, mờ dần lên trên) – người chơi thấy rõ chỗ không qua được.
## - Foxy lao vào màn lúc đang ở trên không → bị hất ngược về bờ mình vừa nhảy (vận tốc + `knockback_timer`) thay
##   vì đập tường rồi rơi xuống dung nham / nước. Đứng trên mặt đất cạnh màn không bị đẩy.
## - `fade_out()` (cầu đã hạ / cột đã đổ): tắt va chạm + vùng đẩy, màn tan dần.
## Node cha có thể bị phóng to (cầu bản lề, cột đổ): `build()` nhận kích thước theo MÉT và tự chia theo scale cha.
## Màn cố định đặt sẵn trong scene (builder – khe chỉ bắn Súng qua, sông quá rộng…): đặt `auto_width` > 0 cùng các
## `auto_*` → tự `build()` lúc `_ready` (con không lưu trong scene). Không bao giờ tan nếu không ai gọi `fade_out`.

const PUSH_SPEED := 8.5
const PUSH_UP := 6.0
const PUSH_TIME := 0.5
## Vùng cảm nhận dày hơn tường mỗi bên (m): Foxy bị hất trước khi chạm tường
const SENSE_PAD := 0.9
const PUSH_COOLDOWN := 0.25
const HINT_COOLDOWN := 3.0
const FADE_TIME := 0.8

const CURTAIN_SHADER := """shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.55, 0.2, 1.0);
uniform float strength = 1.0;
uniform float flash = 0.0;
uniform vec2 size = vec2(10.0, 6.0);
// true = dải nằm ngang vắt qua khe (nhìn từ trên xuống thấy rõ khi màn đứng bị nhìn ngang mép)
uniform bool flat_band = false;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 m = UV * size;
	float h = 1.0 - UV.y;
	float lane = m.x * 2.0;
	float r = hash(vec2(floor(lane), 3.0));
	float streak = sin((m.y + TIME * (0.9 + r)) * 2.2 + r * 6.283) * 0.5 + 0.5;
	streak = smoothstep(0.6, 1.0, streak) * smoothstep(0.0, 0.3, fract(lane)) * smoothstep(1.0, 0.7, fract(lane));
	float row = m.y * 1.4 - TIME * 0.45;
	float glyph = step(0.55, hash(vec2(floor(m.x * 1.6), floor(row))));
	float rune = glyph * smoothstep(0.35, 0.5, fract(row)) * smoothstep(0.65, 0.5, fract(row))
		* smoothstep(0.1, 0.3, fract(m.x * 1.6)) * smoothstep(0.9, 0.7, fract(m.x * 1.6));
	float base = 0.08 + 0.45 * pow(clamp(1.0 - h * 1.6, 0.0, 1.0), 2.0);
	float fade_top = 1.0 - smoothstep(0.45, 1.0, h);
	float edge = smoothstep(0.0, 1.0, m.x) * smoothstep(0.0, 1.0, size.x - m.x);
	float a = (base + streak * 0.32 + rune * 0.45) * fade_top * edge;
	if (flat_band) {
		float across = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.65, UV.y);
		float core = 1.0 - smoothstep(0.0, 0.22, abs(UV.y - 0.5));
		a = (0.16 + core * 0.5 + rune * 0.55) * across * edge;
	}
	ALBEDO = tint.rgb * a * strength * (1.0 + flash * 2.2);
}
"""

## Màu màn: cam hơi nóng cho dung nham, xanh lơ rune cho nước / vực
@export var curtain_color := Color(1.0, 0.55, 0.2)
## Dòng HUD khi bị hất lại (để trống = không nhắc)
@export var hint_text := ""
@export_group("Tự dựng (màn cố định)")
## > 0: tự dựng lúc `_ready` với các số dưới (mét, tâm hộp = vị trí node; màn rộng theo trục X cục bộ, dày theo Z)
@export var auto_width := 0.0
@export var auto_thickness := 2.0
@export var auto_height := 16.0
## Chân / đỉnh màn sáng và độ cao dải ngang, tính từ tâm hộp (m)
@export var auto_vis_bottom := -5.5
@export var auto_vis_top := 0.5
@export var auto_band_y := -3.9
@export_group("")

var active := true
var _mat: ShaderMaterial
var _area: Area3D
var _visual: MeshInstance3D
var _band: MeshInstance3D
var _band_mat: ShaderMaterial
var _flash := 0.0
var _push_cd := 0.0
var _hint_cd := 0.0


func _ready() -> void:
	if auto_width > 0.0 and _area == null:
		build(auto_width, auto_thickness, auto_height, auto_vis_bottom, auto_vis_top, Vector3.ONE, auto_band_y)


## Dựng va chạm, màn sáng và vùng đẩy. `width` / `thickness` / `box_h` theo mét; tâm hộp đặt ở `position` (do node
## cha đặt). `vis_bottom` / `vis_top`: chân / đỉnh màn sáng tính theo mét so với tâm hộp (âm = thấp hơn).
## `parent_scale`: scale của node cha (để chia kích thước). `band_y`: độ cao dải rune nằm ngang vắt qua khe (mét so
## với tâm hộp – thường ngang mặt bờ), để camera nhìn từ trên vẫn thấy màn khi màn đứng song song hướng nhìn.
func build(width: float, thickness: float, box_h: float, vis_bottom: float, vis_top: float, parent_scale: Vector3, band_y: float = -3.9) -> void:
	var s := Vector3(maxf(absf(parent_scale.x), 0.01), maxf(absf(parent_scale.y), 0.01), maxf(absf(parent_scale.z), 0.01))
	collision_layer = 8
	collision_mask = 0
	add_to_group("bullet_pass_through")
	add_to_group("xray_ignore")
	var cs := CollisionShape3D.new()
	cs.name = "Col"
	var box := BoxShape3D.new()
	box.size = Vector3(width / s.x, box_h / s.y, thickness / s.z)
	cs.shape = box
	add_child(cs)

	_area = Area3D.new()
	_area.name = "PushZone"
	_area.collision_layer = 0
	_area.collision_mask = 1
	_area.monitorable = false
	var acs := CollisionShape3D.new()
	acs.name = "Col"
	var abox := BoxShape3D.new()
	abox.size = Vector3(width / s.x, box_h / s.y, (thickness + SENSE_PAD * 2.0) / s.z)
	acs.shape = abox
	_area.add_child(acs)
	add_child(_area)

	var vis_h := vis_top - vis_bottom
	_visual = MeshInstance3D.new()
	_visual.name = "Curtain"
	var quad := QuadMesh.new()
	quad.size = Vector2(width, vis_h)
	_visual.mesh = quad
	_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.scale = Vector3(1.0 / s.x, 1.0 / s.y, 1.0 / s.z)
	_visual.position = Vector3(0.0, (vis_bottom + vis_h * 0.5) / s.y, 0.0)
	var sh := Shader.new()
	sh.code = CURTAIN_SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.render_priority = 3
	_mat.set_shader_parameter(&"tint", curtain_color)
	_mat.set_shader_parameter(&"size", Vector2(width, vis_h))
	_visual.material_override = _mat
	add_child(_visual)

	_band = MeshInstance3D.new()
	_band.name = "Band"
	var plane := PlaneMesh.new()
	var band_d := thickness + 0.8
	plane.size = Vector2(width, band_d)
	_band.mesh = plane
	_band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_band.scale = _visual.scale
	_band.position = Vector3(0.0, band_y / s.y, 0.0)
	_band_mat = _mat.duplicate() as ShaderMaterial
	_band_mat.set_shader_parameter(&"flat_band", true)
	_band_mat.set_shader_parameter(&"size", Vector2(width, band_d))
	_band.material_override = _band_mat
	add_child(_band)


## Đổi màu màn sau khi đã dựng.
func set_color(c: Color) -> void:
	curtain_color = c
	for m in [_mat, _band_mat]:
		if m != null:
			(m as ShaderMaterial).set_shader_parameter(&"tint", c)


## Tắt va chạm + vùng đẩy, màn tan dần (`instant` = ẩn ngay).
func fade_out(instant: bool = false) -> void:
	if not active:
		return
	active = false
	var col := get_node_or_null("Col") as CollisionShape3D
	if col != null:
		col.set_deferred("disabled", true)
	if _area != null:
		_area.set_deferred("monitoring", false)
	if _visual == null:
		return
	if instant or not is_inside_tree() or _mat == null:
		_hide_visuals()
		return
	var tw := create_tween()
	tw.tween_method(_set_strength, 1.0, 0.0, FADE_TIME)
	tw.tween_callback(_hide_visuals)


func _hide_visuals() -> void:
	_visual.visible = false
	if _band != null:
		_band.visible = false


func _set_strength(v: float) -> void:
	_mat.set_shader_parameter(&"strength", v)
	if _band_mat != null:
		_band_mat.set_shader_parameter(&"strength", v)


func _physics_process(delta: float) -> void:
	_push_cd = maxf(_push_cd - delta, 0.0)
	_hint_cd = maxf(_hint_cd - delta, 0.0)
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 2.5, 0.0)
		if _mat != null:
			_mat.set_shader_parameter(&"flash", _flash)
		if _band_mat != null:
			_band_mat.set_shader_parameter(&"flash", _flash)
	if not active or _area == null or _push_cd > 0.0:
		return
	for b in _area.get_overlapping_bodies():
		if b is CharacterBody3D and (b as Node).is_in_group("player"):
			_push(b as CharacterBody3D)
			return


## Hất Foxy (đang trên không) ngược về phía bờ nó đang đứng: theo pháp tuyến màn (trục Z cục bộ).
func _push(p: CharacterBody3D) -> void:
	if p.is_on_floor():
		return
	var n := global_basis.z
	n.y = 0.0
	if n.length_squared() < 0.0001:
		return
	n = n.normalized()
	var side := signf((p.global_position - global_position).dot(n))
	if side == 0.0:
		side = 1.0
	var v := n * side * PUSH_SPEED
	p.velocity = Vector3(v.x, maxf(p.velocity.y, PUSH_UP), v.z)
	if "knockback_timer" in p:
		p.set("knockback_timer", maxf(float(p.get("knockback_timer")), PUSH_TIME))
	_push_cd = PUSH_COOLDOWN
	_flash = 1.0
	if hint_text != "" and _hint_cd <= 0.0 and is_inside_tree():
		_hint_cd = HINT_COOLDOWN
		get_tree().call_group("hud", "flash_message", hint_text, 2.2)
