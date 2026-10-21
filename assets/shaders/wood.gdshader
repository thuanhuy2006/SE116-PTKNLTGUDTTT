shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;

uniform sampler2D wood_texture : source_color, filter_nearest, repeat_enable;
uniform vec2 uv_scale = vec2(3.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);
uniform bool rotate_uv_90 = true;

// Mức độ làm mịn chi tiết (0.0 = giữ nguyên vân, 1.0 đến 3.0 = làm mịn và gộp vân lớn)
uniform float simplify_blur : hint_range(0.0, 5.0, 0.1) = 1.5;

// Tinh chỉnh màu nếu thấy chói
uniform float saturation : hint_range(0.0, 2.0) = 0.9;
uniform float brightness : hint_range(0.5, 1.5) = 1.0;

void fragment() {
    vec2 base_uv = UV;
    if (rotate_uv_90) {
        base_uv = vec2(base_uv.y, base_uv.x);
    }
    vec2 final_uv = base_uv * uv_scale + uv_offset;
    
    // Lấy mẫu nhiều điểm xung quanh để triệt tiêu các vệt nhỏ li ti mà không đổi màu
    vec2 tex_size = vec2(textureSize(wood_texture, 0));
    vec2 step_uv = (1.0 / tex_size) * simplify_blur;
    
    vec4 col = texture(wood_texture, final_uv) * 0.4;
    col += texture(wood_texture, final_uv + vec2(step_uv.x, 0.0)) * 0.15;
    col += texture(wood_texture, final_uv - vec2(step_uv.x, 0.0)) * 0.15;
    col += texture(wood_texture, final_uv + vec2(0.0, step_uv.y)) * 0.15;
    col += texture(wood_texture, final_uv - vec2(0.0, step_uv.y)) * 0.15;
    
    // Điều chỉnh độ bão hòa (Saturation) để màu gỗ dịu mắt, không bị cam gắt
    float gray = dot(col.rgb, vec3(0.299, 0.587, 0.114));
    vec3 final_color = mix(vec3(gray), col.rgb, saturation) * brightness;
    
    ALBEDO = final_color;
    ROUGHNESS = 1.0;
}