// Bản nhẹ cho điện thoại của mountain_terrain_fade.gdshader (vật che bị làm mờ) – xem mountain_terrain_lite.gdshaderinc
shader_type spatial;
render_mode depth_prepass_alpha, cull_disabled, specular_disabled;

#define TERRAIN_FADE
#include "res://assets/shaders/mountain_terrain_lite.gdshaderinc"
