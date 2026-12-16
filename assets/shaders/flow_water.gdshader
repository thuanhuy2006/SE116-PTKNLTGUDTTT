// Nước chảy (sông, suối) cho FlowWater (entities/objects/water/flow_water.gd) – cùng gốc với sea_water.gdshader
// (màu theo độ sâu thật đọc từ depth buffer, bọt trắng sát bờ) nhưng:
//   - có HƯỚNG CHẢY: mesh là dải chạy dọc đường cong, UV.x = mét ngang dòng, UV.y = mét xuôi dòng
//     → vệt sáng / bọt trôi theo dòng kể cả khi dòng uốn cong
//   - mịn (lọc tuyến tính, chuyển màu mềm) cho hợp địa hình và cây vẽ tay; muốn kiểu pixel thì đặt pixel_size > 0
//   - trong nhẹ sát bờ (thấy đáy), phản chiếu bầu trời khi nhìn xiên, gợn sóng nhỏ trôi theo dòng
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;
#include "res://assets/shaders/flow_water.gdshaderinc"
