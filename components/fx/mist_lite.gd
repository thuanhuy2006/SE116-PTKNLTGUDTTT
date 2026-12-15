extends RefCounted

## Sương bản nhẹ cho điện thoại (12/2026): `swamp_mist.gdshader` đọc bộ đệm độ sâu để mép sương chạm đất mờ mềm – trên
## WebGL điện thoại việc đó bắt CPU chờ GPU mỗi khung (Bãi Bùn Đầm lầy: phần vẽ 20 → 6 ms khi ẩn trang trí).
## Bản nhẹ `swamp_mist_lite.gdshader` lấy độ cao mặt đất ghi sẵn ở UV2.x của từng đỉnh → tấm sương phải là lưới đỉnh
## (`sheet_mesh`) hoặc mesh tự dựng gọi `ground_uv2`. Dùng: MangroveAtmosphere (Đầm lầy), GorgeMist (hố sương Núi).
## Nạp bằng preload (không class_name).

const FULL_SHADER := "res://assets/shaders/swamp_mist.gdshader"
const LITE_SHADER := "res://assets/shaders/swamp_mist_lite.gdshader"
const NOISE_TEX := "res://assets/textures/wind_noise_16_6.png"
## Không có địa hình dưới đỉnh (ngoài lưới / lỗ) → coi như mặt đất rất thấp: không mờ
const NO_GROUND := -1000.0

## Công cụ đo / test: 1 = luôn bản nhẹ, 0 = luôn bản đầy đủ, −1 = theo thiết bị
static var force := -1


static func wanted() -> bool:
	if force >= 0:
		return force == 1
	if Engine.is_editor_hint():
		return false
	var tree := Engine.get_main_loop() as SceneTree
	var settings := tree.root.get_node_or_null(^"SettingsManager") if tree != null else null
	return settings != null and bool(settings.call(&"is_mobile"))


## Shader sương theo thiết bị (vật liệu mới gán `shader` = cái này). Bản nhẹ tự gắn ảnh nhiễu khi gọi `setup`.
static func shader() -> Shader:
	return load(LITE_SHADER if wanted() else FULL_SHADER)


static func setup(mat: ShaderMaterial) -> void:
	if wanted():
		mat.set_shader_parameter(&"noise_tex", load(NOISE_TEX))


## Độ cao mặt đất (UV2.x) tại điểm thế giới.
static func ground_uv2(world: Vector3) -> Vector2:
	var h: float = load("res://components/terrain/forest_terrain.gd").call("height_any", world.x, world.z)
	return Vector2(NO_GROUND if is_nan(h) else h, 0.0)


## Tấm sương nằm ngang cỡ `size` (tâm gốc), chia lưới ~`step` m, UV 0..1 như PlaneMesh; UV2.x = độ cao mặt đất dưới
## từng đỉnh theo biến đổi thế giới `xf` của MeshInstance3D sẽ giữ tấm (lúc dựng).
static func sheet_mesh(size: Vector2, xf: Transform3D, step := 1.0) -> ArrayMesh:
	var nx := clampi(ceili(size.x / step), 2, 24)
	var nz := clampi(ceili(size.y / step), 2, 24)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for j in nz + 1:
		for i in nx + 1:
			var u := float(i) / nx
			var v := float(j) / nz
			var p := Vector3((u - 0.5) * size.x, 0.0, (v - 0.5) * size.y)
			st.set_uv(Vector2(u, v))
			st.set_uv2(ground_uv2(xf * p))
			st.add_vertex(p)
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			var b := a + 1
			var c := a + nx + 1
			var d := c + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(d)
			st.add_index(a)
			st.add_index(d)
			st.add_index(c)
	return st.commit()
