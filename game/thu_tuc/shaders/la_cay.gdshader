// Lá thốt nốt (quạt xẻ thuỳ) + tán cây: cắt alpha sắc nét, gân lá rõ, xuyên sáng rực khi ngược nắng chiều/sáng.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://thu_tuc/shaders/nhieu.gdshaderinc"

uniform float cat_thuy = 1.0;
uniform float gio = 1.0;
varying vec3 wp;
varying float v_age;

void vertex() {
	// Khớp chính xác độ cong chữ S theo từng cá thể với vo_cay.gdshader -> tán thốt nốt luôn dính khít 100% đầu thân cong!
	if (cat_thuy > 0.5) {
		float t_h = clamp(VERTEX.y / 12.0, 0.0, 1.4);
		if (t_h > 0.0001) {
			vec2 wbase = MODEL_MATRIX[3].xz;
			float s1 = fract(sin(dot(wbase, vec2(12.9898, 78.233))) * 43758.5453);
			float s2 = fract(sin(dot(wbase, vec2(39.346, 11.135))) * 24634.6345);
			float ang_b = s1 * 6.2831853;
			vec2 dir_b = vec2(cos(ang_b), sin(ang_b));
			vec2 perp_b = vec2(-dir_b.y, dir_b.x);
			float amp = mix(0.45, 1.85, s2);
			float s_wave = sin(t_h * 3.1415926) * (s1 - 0.5) * 0.85;
			VERTEX.xz += dir_b * (t_h * t_h * amp) + perp_b * (s_wave * amp * 0.45);
		}
	}
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wf = UV2.x * gio;
	if (wf > 0.0001) {
		float ph = dot(MODEL_MATRIX[3].xz, vec2(0.11, 0.16));
		// Gió mùa Tây Nam thổi từng đợt (đồng bộ hướng gió cờ & lúa Bảy Núi) + rung đầu tàu lá
		float gust = 0.72 + 0.42 * sin(TIME * 0.65 + ph * 0.35);
		vec3 d = vec3(sin(TIME * 1.45 + ph + w.y * 0.18) * 0.85 + 0.35, 0.0, cos(TIME * 1.20 + ph * 1.3) * 0.65 - 0.25) * (0.20 * gust);
		d += vec3(sin(TIME * 4.5 + w.x * 1.8), sin(TIME * 5.2 + w.z * 1.8), 0.0) * 0.042;
		// Đổi sang không gian cục bộ bằng tích vô hướng trực giao (thay inverse(mat3) tốn kém gấp 8 lần!)
		vec3 mx = MODEL_MATRIX[0].xyz;
		vec3 my = MODEL_MATRIX[1].xyz;
		vec3 mz = MODEL_MATRIX[2].xyz;
		vec3 d_loc = vec3(
			dot(mx, d) / max(dot(mx, mx), 1e-4),
			dot(my, d) / max(dot(my, my), 1e-4),
			dot(mz, d) / max(dot(mz, mz), 1e-4)
		);
		VERTEX += d_loc * wf;
	}
	wp = w;
	v_age = noise2(w.xz * 0.32 + vec2(w.y * 0.22, 1.7));
}

void fragment() {
	float gan = 0.5;
	float f_signed = 0.0;
	if (cat_thuy > 0.5) {
		f_signed = fract(UV.x * 18.0) - 0.5;
		float f = abs(f_signed);
		gan = smoothstep(0.0, 0.5, f);
		if (UV.y > 0.52) {
			float base_lim = 0.5 - (UV.y - 0.52) * 1.05;
			if (f > base_lim + 0.05) discard;
			if (f > base_lim - 0.05 && f > base_lim + (noise2(UV * vec2(64.0, 9.0)) - 0.5) * 0.10) discard;
		}
	}
	float n = noise2(wp.xz * 2.5 + UV * 7.0);
	float n_age = v_age;
	// Sắc xanh ô-liu phơi nắng già cỗi + cháy khô đầu lá & tàu lá úa nâu tự nhiên của thốt nốt Bảy Núi
	float ao_cuong = mix(0.58, 1.0, smoothstep(0.0, 0.42, UV.y));
	vec3 c = COLOR.rgb * (0.68 + 0.34 * n) * (0.80 + 0.28 * gan) * ao_cuong;
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(lum), c, 0.82);
	float tip_scorch = smoothstep(0.56, 0.96, UV.y) * smoothstep(0.26, 0.74, n_age);
	float dry_frond = smoothstep(0.54, 0.86, n_age) * 0.76;
	vec3 dry_col = vec3(0.35, 0.25, 0.11) * (0.68 + 0.38 * n) * ao_cuong;
	c = mix(c, dry_col, clamp(tip_scorch * 0.82 + dry_frond * 0.60, 0.0, 0.92));
	ALBEDO = c;
	ROUGHNESS = clamp(0.62 + 0.26 * (1.0 - gan) + tip_scorch * 0.14, 0.56, 0.96);
	SPECULAR = 0.28;
	// Xuyên sáng vật lý dịu: giữ bóng tán đậm rõ khối, chỉ ánh vàng ấm qua mép lá mỏng khi ngược nắng
	BACKLIGHT = c * 0.34 + vec3(0.018, 0.022, 0.004);
	// Nếp gân quạt giải tích độc lập buffer tangent (thot_not_0/1/2 không có ARRAY_TANGENT -> tạo trục vuông góc an toàn 100%!)
	vec3 ref_ax = (abs(NORMAL.y) < 0.95) ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 t_safe = normalize(cross(ref_ax, NORMAL));
	NORMAL = normalize(NORMAL + t_safe * (f_signed * 0.36 + (n - 0.5) * 0.08));
}
