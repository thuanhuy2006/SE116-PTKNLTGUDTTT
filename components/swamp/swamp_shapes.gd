class_name SwampShapes
extends RefCounted
## Hằng số hình dạng của các đạo cụ Đầm lầy mà CODE LÚC CHẠY cần đọc (12/2026).
## Builder trong tools/ (SwampCulvertBuilder, SwampSealFaceBuilder, SwampWaterPillarBuilder) lấy giá trị từ đây,
## còn component trong components/swamp/ chỉ được tham chiếu file này – KHÔNG tham chiếu class trong tools/,
## vì thư mục tools/ bị loại khỏi bản export (export_presets.cfg → exclude_filter).

# --- Miệng cống đá (SwampCulvertBuilder → DrainDebris)
const CULVERT_R := 1.05            ## bán kính lòng vòm
const CULVERT_WALL_TOP := 2.35
const CULVERT_RING := 0.42         ## bề dày đá nêm vòm cuốn
const CULVERT_PAVE_W := 2.35       ## nửa bề rộng sàn đá lát trên nóc cống
const CULVERT_PAVE_LEN := 3.1      ## sàn đá lát kéo từ sau tường đầu tới đây (z)

# --- Mặt tượng đá (SwampSealFaceBuilder → SealFace)
const SEAL_W := 3.1                ## nửa bề ngang tấm đá
const SEAL_H := 4.8                ## cao tấm đá
const SEAL_MOUTH_W := 1.25         ## nửa bề ngang miệng
const SEAL_MOUTH_Y0 := 1.05        ## chân vòm miệng
const SEAL_MOUTH_RISE := 1.05      ## vòm miệng cao thêm
const SEAL_GLOW := Color(0.7, 0.5, 1.0)

# --- Trụ điều thủy (SwampWaterPillarBuilder → WaterPillar / WaterLever)
const PILLAR_MARKS := [1.22, 1.78, 2.34]   ## vạch Thấp / Vừa / Cao
const PILLAR_PULL := 0.95                  ## góc đổ cần gạt (rad)
const PILLAR_LEVEL_COLORS := [Color(0.62, 0.42, 0.24), Color(0.42, 0.66, 0.3), Color(0.3, 0.62, 0.95)]
