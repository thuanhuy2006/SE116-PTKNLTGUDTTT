extends Node

## Foxy TỰ SÁNG NHẸ khi đứng chỗ tối (map Rừng đêm, 25/12/2026 – góp ý "nhân vật bị chìm trong ngoại cảnh"). Camera nhìn từ trên xuống nên thứ
## thấy nhiều nhất là cái mũ xanh đen, trùng tông rừng đêm.
## KHÔNG đo màn hình (đọc ngược ảnh từ GPU rất đắt trên điện thoại): dùng luôn thứ game đã biết – FireflySwarm.light_on_foxy() trả 0..1:
##   1 = đang trong vùng sáng đèn đã thắp / lồng đã mở, hoặc đàn đom đóm còn nhiều · 0 = hết sáng, đứng ngoài đèn.
## Tối dần thì `emission` trên chính màu của Foxy tăng dần và mũ xanh tươi hơn; vào chỗ sáng thì trở về đúng màu gốc (để sáng cố định thì dưới đèn
## mũ bị bạc). Đổi êm trong ~`fade_time` giây. Không thêm lần vẽ nào: chỉ thay vật liệu của mesh Foxy bằng bản sao (glb dùng chung, không sửa).
## Không dùng viền sáng (nhóm từng chê viền vật tương tác "trông như lỗi hiển thị") và không đặt vệt sáng dưới chân (ở map này vệt sáng quanh
## chân nghĩa là còn ánh sáng đom đóm).

## Điện thoại mức Thấp / Vừa TẮT đèn điểm: đất quanh đèn sáng mà người Foxy vẫn tối → ở đó Foxy luôn tự sáng, vào vùng đèn còn sáng hơn chút.

## Độ tự sáng khi tối hẳn · khi ở chỗ sáng · khi ở chỗ sáng mà đèn điểm đang tắt (điện thoại)
@export var dark_glow := 0.32
@export var lit_glow := 0.0
@export var lit_glow_no_lights := 0.46
@export var fade_time := 0.6
## Mũ khi tối hẳn (gốc 0,13 0,19 0,40)
@export var hat_dark := Color(0.2, 0.36, 0.85)

## 0 = màu gốc, 1 = sáng hết mức
var amount := 0.0
var _mats: Array[StandardMaterial3D] = []
var _hat: StandardMaterial3D
var _hat_base := Color.BLACK
var _shown := -1.0


## Thay vật liệu ngay lúc vào màn (trước khi ShaderWarmup vẽ trước) – bật emission giữa trận là biên dịch shader mới, điện thoại khựng
func setup(player: Node) -> void:
	if not _mats.is_empty() or player == null:
		return
	var root := player.get_node_or_null("VisualRoot/Model")
	if root == null:
		return
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.skin == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as StandardMaterial3D
			if src == null or src.emission_enabled:
				continue
			var m := src.duplicate() as StandardMaterial3D
			m.emission_enabled = true
			if m.albedo_texture:
				m.emission = Color.WHITE
				m.emission_texture = m.albedo_texture
				m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			else:
				m.emission = m.albedo_color
				if m.albedo_color.b > 0.3 and m.albedo_color.r < 0.2 and m.albedo_color.g < 0.3:
					_hat = m
					_hat_base = m.albedo_color
			mi.set_surface_override_material(i, m)
			_mats.append(m)
	_apply()


## `light` 0..1 = FireflySwarm.light_on_foxy()
func update(light: float, delta: float) -> void:
	amount = move_toward(amount, 1.0 - clampf(light, 0.0, 1.0), delta / maxf(fade_time, 0.01))
	if absf(amount - _shown) > 0.01 or (amount != _shown and (amount == 0.0 or amount == 1.0)):
		_apply()


func _apply() -> void:
	_shown = amount
	var k := smoothstep(0.0, 1.0, amount)
	var sm := get_node_or_null("/root/SettingsManager")
	var no_lights: bool = sm != null and bool(sm.call("point_lights_off"))
	if _hat:
		_hat.albedo_color = _hat_base.lerp(hat_dark, 1.0 if no_lights else k)
		_hat.emission = _hat.albedo_color
	for m in _mats:
		m.emission_energy_multiplier = lerpf(lit_glow_no_lights if no_lights else lit_glow, dark_glow, k)
