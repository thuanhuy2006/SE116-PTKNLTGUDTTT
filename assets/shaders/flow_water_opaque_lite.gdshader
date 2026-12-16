// Nước BẢN NHẸ KHÔNG TRONG SUỐT cho điện thoại – như flow_water_lite.gdshader nhưng không ghi ALPHA: vẽ ở lượt đặc,
// che luôn đáy hồ / cỏ dưới nước (Samsung A17, Bãi Bùn Đầm lầy: 32 → 34,7 FPS khi bỏ khóa, đo 12/2026). Sát bờ pha về
// `lite_bed_color` thay cho trong dần. Dùng khi dòng / hồ không cần mờ đầu – cuối (`FlowWater.lite_swap(m, opaque)`).
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;
#define WATER_LITE
#define WATER_OPAQUE
#include "res://assets/shaders/flow_water.gdshaderinc"
