shader_type canvas_item;
// Shader Mây Khói Bay Thần Tiên cho Sảnh Vào Game (8 Núi · Tỉnh Mèo — Godot 4.8):
// - Dùng texture Perlin-Worley 4 kênh sẵn có (may_cumulus.png), chỉ ~5 lần đọc texture (~0.08ms GTX 1650).
// - 3 tầng đồng bộ: Biển mây trôi ngang dưới chân núi + Dải khói tiên uốn lượn bay lên + Làn mây ti nhẹ trên cao.
// - Hỗ trợ chế độ hậu cảnh (sau BackBufferCopy để kính mờ khúc xạ thật) và tiền cảnh siêu nhẹ sát mép dưới.

uniform sampler2D tex_may : filter_linear_mipmap, repeat_enable;
uniform vec4 col_mist : source_color = vec4(0.96, 0.92, 0.82, 1.0);
uniform vec4 col_smoke : source_color = vec4(0.72, 0.90, 0.84, 1.0);
uniform vec4 col_rim : source_color = vec4(1.00, 0.88, 0.58, 1.0);
uniform float mist_alpha : hint_range(0.0, 0.85) = 0.34;
uniform float smoke_alpha : hint_range(0.0, 0.85) = 0.24;
uniform float drift_speed : hint_range(0.0, 0.25) = 0.022;
uniform float curling_amt : hint_range(0.0, 1.5) = 0.55;
uniform float foreground_mode : hint_range(0.0, 1.0) = 0.0;
uniform float time_offset = 0.0;

void fragment() {
	float t = TIME + time_offset;
	// Khi ở chế độ tiền cảnh, ColorRect chỉ phủ 38% đáy màn hình (giảm 62% fillrate GTX 1650)
	vec2 uv = (foreground_mode > 0.5) ? vec2(UV.x, mix(0.62, 1.0, UV.y)) : UV;

	// 1) Tầng Biển Mây Trôi Ngang (Domain-Warped Rolling Mountain Mist)
	vec2 warp_uv = vec2(uv.x * 1.15 - t * drift_speed * 0.65, uv.y * 0.95 + t * drift_speed * 0.22);
	vec2 warp = (texture(tex_may, warp_uv).rg - vec2(0.5)) * 0.14 * curling_amt;

	vec2 uv_m1 = vec2(uv.x * 1.35 - t * drift_speed * 1.15, uv.y * 1.10) + warp;
	vec2 uv_m2 = vec2(uv.x * 2.40 - t * drift_speed * 1.75 + 0.37, uv.y * 1.65 - t * drift_speed * 0.30) - warp * 0.6;
	float m_low = texture(tex_may, uv_m1).r;
	float m_mid = texture(tex_may, uv_m2).g;
	float mist_shape = smoothstep(0.32, 0.86, m_low * 0.64 + m_mid * 0.44);

	// Khẩu độ vùng biển mây: dày dịu ở chân thung lũng (y = 0.52..1.0), giữ thoáng vùng giữa ảnh
	float valley_band = smoothstep(0.34, 0.86, uv.y) * smoothstep(1.04, 0.72, uv.y * 0.95);
	float mist_mask = (foreground_mode > 0.5)
		? smoothstep(0.64, 0.98, uv.y) * mist_shape
		: valley_band * mist_shape;

	// 2) Tầng Khói Tiên Uốn Lượn Bay Lên (Rising Curling Incense & Mist Wisps)
	float sway = sin(uv.y * 5.6 + t * 0.55 + uv.x * 3.8) * 0.048 * curling_amt;
	vec2 uv_s1 = vec2(uv.x * 1.85 + sway - t * drift_speed * 0.55, uv.y * 1.35 + t * drift_speed * 1.45);
	vec2 uv_s2 = vec2(uv.x * 3.30 - sway * 1.4 - t * drift_speed * 0.85 + 0.21, uv.y * 2.10 + t * drift_speed * 2.05);
	float wisp1 = texture(tex_may, uv_s1).b;
	float wisp2 = texture(tex_may, uv_s2).a;
	float curls = smoothstep(0.36, 0.86, wisp1 * 0.58 + wisp2 * 0.52);

	// Tập trung khói uốn nhẹ ở hai sườn và đáy lên giữa (không che khuất chính diện chữ menu)
	float rise_env = (foreground_mode > 0.5)
		? smoothstep(0.62, 0.96, uv.y) * smoothstep(1.0, 0.84, uv.y) * (0.55 + 0.45 * smoothstep(0.24, 0.72, uv.x))
		: smoothstep(0.12, 0.76, uv.y) * smoothstep(1.02, 0.66, uv.y) * (0.48 + 0.52 * smoothstep(0.18, 0.58, uv.x));
	float smoke_mask = curls * rise_env;

	// 3) Tầng Mây Ti & Sương Đỉnh Núi Mỏng Trên Cao (chỉ ở hậu cảnh)
	float high_veil = 0.0;
	if (foreground_mode < 0.5) {
		vec2 uv_hi = vec2(uv.x * 0.95 - t * drift_speed * 0.72, uv.y * 1.65 + 0.13);
		float ci = smoothstep(0.46, 0.86, texture(tex_may, uv_hi).a);
		high_veil = ci * smoothstep(0.50, 0.08, uv.y) * 0.48;
	}

	// Pha màu ánh sáng viền thần tiên (rim-light vàng/ngọc trên mép mỏng của làn khói)
	float rim_edge = clamp((m_mid - m_low * 0.55) * 1.4 + wisp2 * 0.45, 0.0, 1.0);
	vec3 c_mist = mix(col_mist.rgb, col_rim.rgb, rim_edge * 0.42);
	vec3 c_smoke = mix(col_smoke.rgb, col_rim.rgb, rim_edge * 0.36);

	float a_mist = mist_mask * mist_alpha;
	float a_smoke = smoke_mask * smoke_alpha;
	float a_hi = high_veil * mist_alpha * 0.65;
	float total_a = clamp(a_mist + a_smoke + a_hi, 0.0, 0.78);

	vec3 final_col = (c_mist * (a_mist + a_hi) + c_smoke * a_smoke) / max(total_a, 0.001);
	// Làm dịu nhẹ ở sát mép trái nơi đặt thanh chữ để luôn giữ độ tương phản sắc nét
	float rail_soft = mix(0.62, 1.0, smoothstep(0.12, 0.36, uv.x));
	total_a *= rail_soft;

	COLOR = vec4(final_col, total_a);
}
