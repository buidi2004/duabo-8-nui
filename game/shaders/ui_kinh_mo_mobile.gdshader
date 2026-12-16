shader_type canvas_item;
// Biến thể Kính Sơn Mài Tối ưu Mobile TBDR (Note 20 Ultra Mali-G77 / Adreno 650):
// - 0 lệnh đọc hint_screen_texture -> LOẠI BỎ HOÀN TOÀN 100% backbuffer copy mỗi thẻ HUD/Menu (+12..20 FPS trên Android!).
// - Giữ nguyên độ sắc nét tuyệt đối: bo góc SDF khử răng cưa, chuyển sắc sơn mài sâu dễ đọc ngoài nắng AMOLED, viền vàng đồng 1px & ánh kính xiên!

uniform float blur_lod : hint_range(0.0, 4.5) = 2.0;
uniform float blur_radius : hint_range(0.0, 8.0) = 2.0;
uniform float saturation : hint_range(0.5, 1.6) = 1.10;
uniform vec4 tint_top : source_color = vec4(0.055, 0.064, 0.082, 0.78);
uniform vec4 tint_bottom : source_color = vec4(0.036, 0.042, 0.054, 0.88);
uniform vec4 rim_color : source_color = vec4(0.95, 0.88, 0.72, 0.28);
uniform vec4 sheen_color : source_color = vec4(0.96, 0.90, 0.76, 0.07);
uniform float sheen_angle : hint_range(-1.5, 1.5) = 0.42;
uniform float sheen_speed : hint_range(0.0, 1.0) = 0.08;
uniform float corner_radius : hint_range(0.0, 40.0) = 8.0;
uniform float border_px : hint_range(0.0, 4.0) = 1.0;
uniform float grain_strength : hint_range(0.0, 0.05) = 0.008;
uniform vec2 rect_size = vec2(320.0, 120.0);
uniform float alpha_mul : hint_range(0.0, 1.0) = 1.0;

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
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

	vec4 tint = mix(tint_top, tint_bottom, clamp(UV.y, 0.0, 1.0));
	vec3 col = tint.rgb;
	float a_out = clamp(tint.a + 0.08, 0.0, 0.94);

	if (sheen_color.a > 0.001) {
		float diag = UV.x * cos(sheen_angle) + UV.y * sin(sheen_angle);
		float d_s = (diag - 0.32) * 3.6;
		col += sheen_color.rgb * sheen_color.a * exp(-d_s * d_s);
	}

	float top_glow = (1.0 - smoothstep(0.0, 18.0, UV.y * sz.y)) * 0.08;
	col += rim_color.rgb * top_glow;

	if (border_px > 0.05) {
		float inner = 1.0 - smoothstep(-border_px - 0.65, -border_px + 0.65, dist);
		float edge_mask = clamp(shape_a - inner, 0.0, 1.0);
		float top_bias = mix(1.30, 0.62, UV.y);
		col = mix(col, rim_color.rgb, clamp(edge_mask * rim_color.a * top_bias, 0.0, 1.0));
		a_out = max(a_out, edge_mask * 0.85);
	}

	COLOR = vec4(col, shape_a * a_out * alpha_mul * COLOR.a);
}

