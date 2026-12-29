class_name StunStars
extends Node3D

## Vòng sao vàng quay trên đầu quái đang choáng (12/2026 – thay các dòng chữ "… – choáng!" trên HUD).
## ForestEnemy._set_state gắn khi vào State.STUN; tự xóa khi quái hết choáng / chết.
## Dùng ở chỗ khác: `StunStars.attach(node, chiều_cao)` – node cần thuộc tính `state` (hết choáng = state đổi).

const COLOR := Color(1.0, 0.92, 0.35)

var _host: Node3D
var _stun_state: Variant
var _t := 0.0
var size := 1.0      # > 1: choáng do đập vào vật (dấu hiệu rõ hơn)


static func attach(host: Node3D, height: float) -> StunStars:
	var old := host.get_node_or_null("StunStars") as StunStars
	if old != null:
		old._t = 0.0
		return old
	var s := StunStars.new()
	s.name = "StunStars"
	s._host = host
	s.position.y = height
	host.add_child(s)
	return s


func _ready() -> void:
	# state lúc gắn chưa đổi (_set_state gán sau) → ghi nhận khung sau
	_stun_state = null
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = COLOR
	mat.emission_enabled = true
	mat.emission = COLOR
	for i in 3:
		var st := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius = 0.09
		m.height = 0.18
		m.radial_segments = 8
		m.rings = 4
		st.mesh = m
		st.material_override = mat
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		st.position = Vector3(cos(i * TAU / 3.0) * 0.42, 0, sin(i * TAU / 3.0) * 0.42)
		add_child(st)


func _process(delta: float) -> void:
	_t += delta
	if _host == null or not is_instance_valid(_host):
		queue_free()
		return
	var st: Variant = _host.get("state")
	if _stun_state == null:
		_stun_state = st
	elif st != _stun_state or _t > 8.0:
		queue_free()
		return
	rotation.y += delta * 6.0
	scale = Vector3.ONE * size
	var k := 1.0 + 0.15 * sin(_t * 10.0)
	for c in get_children():
		(c as Node3D).scale = Vector3.ONE * k
