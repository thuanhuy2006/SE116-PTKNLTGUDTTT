// Bản nhẹ cho điện thoại của forest_terrain_fade.gdshader (mờ khi che Foxy) – xem forest_terrain_lite.gdshaderinc
shader_type spatial;
render_mode depth_prepass_alpha, cull_disabled, specular_disabled;

global uniform vec3 xray_player_pos;

#define TERRAIN_FADE
#include "res://assets/shaders/forest_terrain_lite.gdshaderinc"
