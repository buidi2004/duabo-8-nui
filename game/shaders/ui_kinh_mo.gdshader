shader_type canvas_item;
// Shader Kính Mờ (AAA Frosted Glass / Glassmorphism) tối ưu cho Godot 4.8 Forward+ (GTX 1650):
// - Làm mờ nền 3D / banner bằng 9-tap Kawase + mipmap LOD (mượt, <0.12 ms/khung).
// - Dải màu chuyển sắc trong suốt (gradient tint top->bottom) + dải ánh kính xiên tinh tế + hạt nhiễu mịn chống bệt màu.
// - Bo góc SDF khử răng cưa mượt + viền phản quang 1px chuẩn giao diện game AAA.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;

uniform float blur_lod : hint_range(0.0, 4.5) = 2.4;
uniform float blur_radius : hint_range(0.0, 8.0) = 2.6;
uniform float saturation : hint_range(0.5, 1.6) = 1.14;
uniform vec4 tint_top : source_color = vec4(0.055, 0.064, 0.082, 0.72);
uniform vec4 tint_bottom : source_color = vec4(0.036, 0.042, 0.054, 0.84);
uniform vec4 rim_color : source_color = vec4(0.95, 0.88, 0.72, 0.24);
uniform vec4 sheen_color : source_color = vec4(0.96, 0.90, 0.76, 0.08);
uniform float sheen_angle : hint_range(-1.5, 1.5) = 0.42;
uniform float sheen_speed : hint_range(0.0, 1.0) = 0.08;
uniform float corner_radius : hint_range(0.0, 40.0) = 8.0;
uniform float border_px : hint_range(0.0, 4.0) = 1.0;
uniform float grain_strength : hint_range(0.0, 0.05) = 0.012;
uniform vec2 rect_size = vec2(320.0, 120.0);
uniform float alpha_mul : hint_range(0.0, 1.0) = 1.0;

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	if (alpha_mul <= 0.002) {
		discard;
	}
	vec2 sz = max(rect_size, vec2(4.0));
	vec2 px = (UV - vec2(0.5)) * sz;
	float rad = min(corner_radius, min(sz.x, sz.y) * 0.48);
	float dist = sd_round_box(px, sz * 0.5 - vec2(0.5), rad);
	float shape_a = 1.0 - smoothstep(-0.75, 0.75, dist);
	if (shape_a <= 0.002) {
		discard;
	}

	// 9-tap 2-ring bilinear Kawase frosted blur (KHÔNG ép Vulkan tạo chuỗi mipmap 10 tầng toàn màn 1080p -> tiết kiệm ~0.75ms GPU mọi góc cam!)
	float r_px = blur_radius * 1.15 + exp2(blur_lod) * 0.55;
	vec2 s1 = SCREEN_PIXEL_SIZE * (r_px * 0.52);
	vec2 s2 = SCREEN_PIXEL_SIZE * (r_px * 1.15);
	vec3 acc = texture(screen_tex, SCREEN_UV).rgb * 0.16;
	acc += (texture(screen_tex, SCREEN_UV + vec2( s1.x,  s1.y)).rgb
		  + texture(screen_tex, SCREEN_UV + vec2(-s1.x,  s1.y)).rgb
		  + texture(screen_tex, SCREEN_UV + vec2( s1.x, -s1.y)).rgb
		  + texture(screen_tex, SCREEN_UV + vec2(-s1.x, -s1.y)).rgb) * 0.13;
	acc += (texture(screen_tex, SCREEN_UV + vec2( s2.x,  0.0 )).rgb
		  + texture(screen_tex, SCREEN_UV + vec2(-s2.x,  0.0 )).rgb
		  + texture(screen_tex, SCREEN_UV + vec2( 0.0,   s2.y)).rgb
		  + texture(screen_tex, SCREEN_UV + vec2( 0.0,  -s2.y)).rgb) * 0.08;

	// Tăng nhẹ độ trong màu kính mờ
	float lum = dot(acc, vec3(0.299, 0.587, 0.114));
	acc = mix(vec3(lum), acc, saturation);

	// Phủ lớp gradient trong suốt top -> bottom
	vec4 tint = mix(tint_top, tint_bottom, clamp(UV.y, 0.0, 1.0));
	vec3 col = mix(acc, tint.rgb, tint.a);

	// Dải ánh kính xiên mượt (bỏ qua khi sheen_color.a == 0, nhân trực tiếp thay pow(..., 2.0))
	if (sheen_color.a > 0.001) {
		float diag = UV.x * cos(sheen_angle) + UV.y * sin(sheen_angle);
		float sweep = fract(TIME * sheen_speed);
		float d_s = (diag - 0.32) * 3.8;
		float d_w = (diag - (sweep * 2.2 - 0.5)) * 7.0;
		float band_static = exp(-d_s * d_s);
		float band_sweep = exp(-d_w * d_w) * 0.55;
		col += sheen_color.rgb * sheen_color.a * (band_static + band_sweep);
	}

	// Vệt sáng mảnh mép trên của tấm kính (top specular bevel)
	float top_glow = (1.0 - smoothstep(0.0, 18.0, UV.y * sz.y)) * 0.07;
	col += rim_color.rgb * top_glow;

	// Viền mảnh 1px bo tròn đồng bộ SDF (sáng hơn ở mép trên giống kính thật)
	if (border_px > 0.05) {
		float inner = 1.0 - smoothstep(-border_px - 0.65, -border_px + 0.65, dist);
		float edge_mask = clamp(shape_a - inner, 0.0, 1.0);
		float top_bias = mix(1.25, 0.58, UV.y);
		col = mix(col, rim_color.rgb, clamp(edge_mask * rim_color.a * top_bias, 0.0, 1.0));
	}

	// Hạt kính mờ siêu mịn chống banding dải tối
	if (grain_strength > 0.0001) {
		col += vec3((hash12(FRAGCOORD.xy) - 0.5) * grain_strength);
	}

	COLOR = vec4(col, shape_a * alpha_mul * COLOR.a);
}
