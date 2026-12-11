class_name WeaponGate
extends RefCounted

## "Vũ khí là chìa khóa" (12/2026 – chốt hướng (a)): vật tương tác hiện icon vũ khí nào (InteractHighlight) thì CHỈ
## vũ khí đó tác dụng. Vật gọi ở đầu `on_tail_hit`:
##   if not WeaponGate.check(self, &"Sword", from): return
## Vũ khí khác đánh trúng → nảy lại: tóe tia lửa + tiếng "keng" + gợi ý ngắn (giãn cách để không lặp liên tục).
## Vật cũng khai báo `interact_weapon() -> StringName` (cùng vũ khí) để huy hiệu trên đầu hiện đúng icon.

const NAMES := {&"Sword": "Kiếm", &"Fan": "Quạt", &"Gun": "Súng", &"Hammer": "Búa"}
const HINT_GAP_MS := 2500
const SFX_ID := &"weapon_block"

static var _hint_ms := -100000
static var _spark_mat: StandardMaterial3D


## true = vũ khí Foxy đang cầm đúng `need` (hoặc không xác định được) → vật xử lý đòn như bình thường
static func check(obj: Node3D, need: StringName, from: Vector3) -> bool:
	if need == &"" or obj == null or not obj.is_inside_tree():
		return true
	var p := obj.get_tree().get_first_node_in_group("player")
	if p == null:
		return true
	var w: Variant = p.get("current_weapon")
	if w == null or StringName(w) == need:
		return true
	bounce(obj, need, from, p)
	return false


static func bounce(obj: Node3D, need: StringName, from: Vector3, player: Node = null) -> void:
	var tree := obj.get_tree()
	var pos := obj.global_position + Vector3.UP * 1.0
	var d := from - pos
	d.y = 0.0
	if d.length() > 0.01:
		pos += d.normalized() * minf(0.7, d.length() * 0.5)
	_sparks(tree.current_scene if tree.current_scene else obj, pos, d.normalized() if d.length() > 0.01 else Vector3.UP)
	var am := tree.root.get_node_or_null("AudioManager")
	if am != null and am.has_method("play_sfx_3d"):
		var id := SFX_ID if ResourceLoader.exists("res://assets/audio/SFX/sfx_weapon_block.wav") else &"stone_break"
		am.call("play_sfx_3d", id, pos, 0.0, 0.08, 1.15)
	if player != null and player.has_method("trigger_screen_shake"):
		player.call("trigger_screen_shake", 0.06, 0.12)
	var now := Time.get_ticks_msec()
	if now - _hint_ms < HINT_GAP_MS:
		return
	_hint_ms = now
	var nm: String = NAMES.get(need, String(need))
	var hl := player.get_node_or_null("InteractHighlight") if player != null else null
	var owned := hl == null or not hl.has_method("has_weapon") or bool(hl.call("has_weapon", need))
	var msg := ("Chỉ %s mới tác dụng – đổi sang %s" % [nm, nm]) if owned else ("Cần %s – quay lại sau!" % nm)
	tree.call_group("hud", "flash_message", msg, 1.8)


static func _sparks(parent: Node, pos: Vector3, dir: Vector3) -> void:
	if parent == null:
		return
	if _spark_mat == null:
		_spark_mat = StandardMaterial3D.new()
		_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_spark_mat.albedo_color = Color(1.0, 0.85, 0.4)
		_spark_mat.emission_enabled = true
		_spark_mat.emission = Color(1.0, 0.7, 0.25)
		_spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_spark_mat.vertex_color_use_as_albedo = true
	var ps := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	q.material = _spark_mat
	ps.mesh = q
	ps.one_shot = true
	ps.amount = 18
	ps.lifetime = 0.35
	ps.explosiveness = 1.0
	ps.direction = dir if dir != Vector3.ZERO else Vector3.UP
	ps.spread = 70.0
	ps.initial_velocity_min = 4.0
	ps.initial_velocity_max = 8.0
	ps.gravity = Vector3(0, -14, 0)
	ps.scale_amount_min = 0.6
	ps.scale_amount_max = 1.3
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 0.95, 0.7, 1))
	grad.set_color(1, Color(1, 0.45, 0.1, 0))
	ps.color_ramp = grad
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ps)
	ps.global_position = pos
	ps.emitting = true
	ps.finished.connect(ps.queue_free)
