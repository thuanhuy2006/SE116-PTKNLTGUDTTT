shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_disabled;

group_uniforms Mau_Sac_Da_Sang;
// 1. Đỉnh vỡ trắng phấn (Chalk White)
uniform vec4 top_color : source_color = vec4(0.88, 0.92, 0.93, 1.0);
// 2. Thân đá sáng ngả xám lục nhạt (Pale Sage Slate)
uniform vec4 stone_main_color : source_color = vec4(0.68, 0.73, 0.71, 1.0);
// 3. Vùng chuyển tối vừa (Muted Blue-Gray)
uniform vec4 stone_dark_tone : source_color = vec4(0.52, 0.55, 0.60, 1.0);
// 4. Đế chân cột (Tím xám lạnh vẽ tay)
uniform vec4 base_dark_color : source_color = vec4(0.38, 0.40, 0.48, 1.0);
// 5. Đốm rêu xanh rêu nhạt dịu mắt
uniform vec4 moss_tint : source_color = vec4(0.58, 0.66, 0.58, 1.0);

group_uniforms Phan_Bo_Do_Cao;
uniform float pillar_height : hint_range(0.5, 15.0) = 3.0;
uniform float top_fade_start : hint_range(0.5, 1.0) = 0.82; // Chỉ cho đỉnh nứt trắng sáng
uniform float base_fade_end : hint_range(0.0, 0.5) = 0.20;

group_uniforms Van_So_Da;
uniform sampler2D noise_tex : hint_default_white;
uniform float noise_scale : hint_range(0.1, 5.0) = 0.8;
uniform float vertical_stretch : hint_range(0.1, 1.0) = 0.35; // Kéo sớ đá dài theo chiều dọc
uniform float grain_strength : hint_range(0.0, 0.5) = 0.16;   // Độ đậm nhạt của vân đá
uniform float moss_amount : hint_range(0.0, 1.0) = 0.3;

group_uniforms Bong_Toon;
uniform vec4 shadow_tint : source_color = vec4(0.42, 0.44, 0.54, 1.0);
uniform float shadow_threshold : hint_range(0.0, 1.0) = 0.45;
uniform float shadow_softness : hint_range(0.001, 0.2) = 0.08;

varying vec3 v_model_pos;
varying vec3 v_normal;

void vertex() {
    v_model_pos = VERTEX;
    v_normal = abs(NORMAL);
}

float get_triplanar_grain(sampler2D tex, vec3 pos, vec3 normal) {
    // Kéo giãn tọa độ Y để tạo sớ nứt dọc thay vì đốm mây tròn
    vec3 stretched_pos = vec3(pos.x, pos.y * vertical_stretch, pos.z) * noise_scale;
    
    vec3 blend = pow(normal, vec3(4.0));
    blend /= (blend.x + blend.y + blend.z);

    float nx = texture(tex, stretched_pos.zy).r;
    float ny = texture(tex, stretched_pos.xz).r;
    float nz = texture(tex, stretched_pos.xy).r;

    return nx * blend.x + ny * blend.y + nz * blend.z;
}

void fragment() {
    // 1. Tính độ cao chuẩn hóa
    float norm_y = clamp(v_model_pos.y / pillar_height, 0.0, 1.0);

    // 2. Chuyển màu nền: Đáy tối -> Thân đá sáng dịu -> Đỉnh trắng gãy
    vec3 base_gradient;
    if (norm_y > top_fade_start) {
        float t = smoothstep(top_fade_start, 1.0, norm_y);
        base_gradient = mix(stone_main_color.rgb, top_color.rgb, t);
    } else {
        float t = smoothstep(0.0, base_fade_end, norm_y);
        vec3 lower_tone = mix(base_dark_color.rgb, stone_dark_tone.rgb, norm_y / base_fade_end);
        base_gradient = mix(lower_tone, stone_main_color.rgb, t);
    }

    // 3. Lấy sớ đá tự nhiên
    float grain = get_triplanar_grain(noise_tex, v_model_pos, v_normal);

    // Hòa trộn nhẹ nhàng, tránh tạo mảng sáng chói mắt
    vec3 final_color = base_gradient + (grain - 0.5) * grain_strength;

    // Phủ nhẹ lớp rêu xanh ở các vệt lõm
    float moss_mask = smoothstep(0.55, 0.75, grain) * moss_amount;
    final_color = mix(final_color, moss_tint.rgb, moss_mask);

    ALBEDO = final_color;
    ROUGHNESS = 0.95;
    METALLIC = 0.0;
}

void light() {
    // Cel-shading ánh sáng dịu, mảng tối màu tím xám phong cách tranh vẽ
    float NdotL = dot(NORMAL, LIGHT);
    float light_band = smoothstep(shadow_threshold - shadow_softness, shadow_threshold + shadow_softness, NdotL);

    vec3 lit_color = ALBEDO * LIGHT_COLOR * ATTENUATION;
    vec3 shadowed_color = ALBEDO * shadow_tint.rgb;

    DIFFUSE_LIGHT += mix(shadowed_color, lit_color, light_band);
}