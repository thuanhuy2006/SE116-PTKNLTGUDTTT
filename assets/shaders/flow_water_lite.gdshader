// Nước chảy BẢN NHẸ cho điện thoại (FlowWater / LakeWaterMesh tự đổi sang khi SettingsManager.is_mobile()) – giống
// flow_water.gdshader nhưng KHÔNG đọc bộ đệm độ sâu / ảnh màn hình (`hint_depth_texture` / `hint_screen_texture` buộc
// renderer chép 2 bộ đệm + dựng mipmap mỗi khung – trên WebGL điện thoại ~12 ms / khung, đo 12/2026): độ sâu ước theo
// khoảng cách tới bờ, sát bờ trong dần bằng độ trong suốt.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;
#define WATER_LITE
#include "res://assets/shaders/flow_water.gdshaderinc"
