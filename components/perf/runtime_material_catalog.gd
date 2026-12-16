extends Resource

## Danh mục vật liệu tạo bằng code lúc chạy (`StandardMaterial3D.new()`…) – B1 trong PROCESS.md.
##
## ShaderWarmup chỉ thấy vật liệu gắn trên node / nằm trong hằng số script; vật liệu tạo lúc chạy (bụi tiếp đất, khúc gỗ
## lăn, vòng báo đòn của quái…) biên dịch shader lúc hiện ra lần đầu → giật 100–460 ms trên điện thoại. Shader của
## StandardMaterial3D chỉ phụ thuộc tổ hợp TÍNH NĂNG (không màu, không số) → mỗi tổ hợp một vật liệu mẫu là đủ.
##
## Dựng bằng `tools/build_runtime_material_catalog.gd` (đọc mã nguồn mọi script, gom tổ hợp tính năng ở mỗi chỗ tạo vật
## liệu). ShaderWarmup gặp script nào trong màn thì vẽ trước các mẫu của script đó (+ thư viện hàm tĩnh nó gọi qua
## class_name, vd `Vis.mat`). Thêm / sửa chỗ tạo vật liệu trong code → chạy lại công cụ.

## Vật liệu mẫu, mỗi tổ hợp tính năng một cái
@export var materials: Array[Material] = []
## Mẫu dùng cho hạt / MultiMesh (biến thể instancing)
@export var instanced: PackedByteArray = PackedByteArray()
## Đường dẫn script → chỉ số trong `materials`
@export var by_script: Dictionary = {}
## Chỉ số trong `materials` → {thuộc tính: giá trị} mà Godot KHÔNG ghi ra file: thuộc tính bị ẩn theo chế độ, vd
## `emission_enabled` khi `shading_mode` = UNSHADED. Vẫn đổi shader → thiếu thì vẽ trước nhầm bản.
@export var hidden_props: Dictionary = {}


## Đặt lại các thuộc tính ẩn – gọi 1 lần sau khi nạp
func restore() -> void:
	for i: int in hidden_props:
		for prop: String in hidden_props[i]:
			materials[i].set(prop, hidden_props[i][prop])
