// Sóng lan ở chân thác – bản mịn (cùng bảng màu flow_water.gdshader), sao từ waterfall_pool.gdshader.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;

// Waves spreading out from the foot of a waterfall, same pixel-art look as sea_water.gdshader.
// A flat overlay sitting just above the river / sea surface: only the wave crests (and the foam
// right at the impact) are drawn, the rest is discarded so the water underneath shows through.
//   - crests are rings of constant distance to the impact LINE (the width of the falling sheet),
//     travelling outward, broken up by noise and thinning / fading as they spread
//   - the crests also bob the vertices up and down a little
//   - optional `pool_fill` paints a small ragged pool of water so the waterfall works on its own
// Distances are in WORLD metres (node scale included), so scaling keeps the same look.
//
// Local layout: origin = middle of the impact line, waves go toward +Z and sideways (±X).

uniform float sheet_width = 3.0;              // local width of the falling sheet (waterfall.gd)
uniform float spread = 2.0;                   // local reach of the waves in front of the impact
uniform float back = 0.4;                     // local reach behind the impact (under the sheet)

uniform float pixel_size = 0.0;
uniform vec4 color_deep : source_color = vec4(0.16, 0.38, 0.6, 1.0);
uniform vec4 color_mid : source_color = vec4(0.27, 0.56, 0.74, 1.0);
uniform vec4 color_light : source_color = vec4(0.72, 0.9, 0.96, 1.0);
uniform vec4 color_foam : source_color = vec4(0.97, 0.99, 1.0, 1.0);
uniform float emission_strength = 0.12;

uniform float wave_spacing = 0.55;            // m between two crests
uniform float wave_speed = 0.6;               // m/s outward
uniform float wave_thickness = 0.32;          // fraction of the spacing taken by a crest
uniform float wave_height = 0.035;            // vertex bob (m)
uniform float impact_foam = 0.45;             // m of solid foam right at the impact
uniform bool pool_fill = false;

uniform sampler2D noise_sampler : hint_default_black, filter_linear_mipmap, repeat_enable;

varying vec3 v_local;

vec2 pixellate(vec2 v) {
	if (pixel_size > 0.0) {
		v = floor(v / pixel_size) * pixel_size;
	}
	return v;
}

vec3 model_scale(mat4 m) {
	return vec3(length(m[0].xyz), length(m[1].xyz), length(m[2].xyz));
}

// Distance (m) from p (world-scaled xz) to the impact line; behind the sheet it falls off fast.
float impact_dist(vec2 p, float half_w) {
	float dx = max(abs(p.x) - half_w, 0.0);
	float dz = p.y > 0.0 ? p.y : -p.y * 2.5;
	return length(vec2(dx, dz));
}

void vertex() {
	v_local = VERTEX;
	vec3 sc = model_scale(MODEL_MATRIX);
	vec2 p = VERTEX.xz * sc.xz;
	float reach = spread * sc.z;
	float d = impact_dist(p, sheet_width * 0.5 * sc.x);
	float fade = 1.0 - smoothstep(0.0, reach, d);
	float phase = (d - TIME * wave_speed) / wave_spacing;
	VERTEX.y += sin(phase * 2.0 * PI) * wave_height * fade / max(sc.y, 0.001);
}

void fragment() {
	vec3 sc = model_scale(MODEL_MATRIX);
	vec2 p = pixellate(v_local.xz * sc.xz);
	float half_w = sheet_width * 0.5 * sc.x;
	float reach = spread * sc.z;

	float d = impact_dist(p, half_w);
	// wobble the rings so they are not perfect offsets of a rectangle
	float wob = texture(noise_sampler, p * 0.04 + vec2(TIME * 0.01, 0.3)).r - 0.5;
	float dw = d + wob * 0.5;
	float fade = 1.0 - smoothstep(0.0, reach, dw);

	float phase = (dw - TIME * wave_speed) / wave_spacing;
	float ring = fract(phase);
	float crest_id = floor(phase);

	// Each crest is broken into segments; the pattern changes per crest so they don't line up.
	float along = p.x * 0.08 + (p.y > 0.0 ? 0.0 : 0.5);
	float brk = texture(noise_sampler, vec2(along + crest_id * 0.137, 0.55 + crest_id * 0.071)).r;
	bool crest = ring < wave_thickness * fade && brk > 0.38 + 0.25 * (1.0 - fade);

	// Solid churning foam right at the impact.
	float churn = texture(noise_sampler, vec2(p.x * 0.15 + 0.2, d * 0.12 - TIME * 0.3)).r;
	float foam_r = impact_foam * clamp(sqrt(half_w / 1.5), 0.7, 2.0);

	vec3 col;
	if (d < foam_r * (0.4 + churn * 1.2)) {
		col = color_foam.rgb;
	} else if (crest) {
		col = (fade > 0.55 && ring < wave_thickness * fade * 0.5) ? color_foam.rgb : color_light.rgb;
	} else if (pool_fill && dw < reach * (0.75 + churn * 0.4)) {
		float n = texture(noise_sampler, p * 0.1 + vec2(0.0, -TIME * 0.02)).r;
		col = n > 0.52 ? color_mid.rgb : color_deep.rgb;
	} else {
		discard;
	}

	ROUGHNESS = 1.0;
	ALBEDO = col;
	EMISSION = col * emission_strength;
	ALPHA = fade_alpha;
}
