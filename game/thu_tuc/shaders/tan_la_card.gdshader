// Tán lá cổ thụ (Đa/Bồ đề/Xoài/Me) & lũy tre Bảy Núi tối ưu GTX 1650:
// - Bỏ inverse(mat3) bằng phép chiếu trực giao nhanh gấp 8 lần.
// - Gió mùa Tây Nam lay tán sống động + chiều sâu bóng lõi tán (AO) + sắc lá già phơi nắng An Giang.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_la : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_nor : hint_normal, filter_linear_mipmap, repeat_disable;
uniform vec3 mau_tan = vec3(0.58, 0.64, 0.40);
uniform float nguong_cat = 0.45;
uniform float gio = 1.0;

varying vec3 wp;
varying vec3 wn;
varying float v_height;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float flex = clamp((VERTEX.y - 1.2) * 0.14, 0.0, 1.0) * (1.0 - UV.y * 0.65);
	float sw_k = 0.15 * flex * gio;
	if (sw_k > 0.0001) {
		float ph = dot(MODEL_MATRIX[3].xz, vec2(0.11, 0.17)) + VERTEX.y * 0.42;
		float gust = 0.72 + 0.40 * sin(TIME * 0.68 + ph * 0.35);
		vec3 sway = vec3(
			sin(TIME * 1.55 + ph) * 0.85 + sin(TIME * 3.8 + w.x * 1.5) * 0.20,
			cos(TIME * 2.1 + ph * 1.3) * 0.12,
			cos(TIME * 1.30 + ph * 1.2) * 0.72
		) * (sw_k * gust);
		vec3 mx = MODEL_MATRIX[0].xyz;
		vec3 my = MODEL_MATRIX[1].xyz;
		vec3 mz = MODEL_MATRIX[2].xyz;
		VERTEX += vec3(
			dot(mx, sway) / max(dot(mx, mx), 1e-4),
			dot(my, sway) / max(dot(my, my), 1e-4),
			dot(mz, sway) / max(dot(mz, mz), 1e-4)
		);
	}
	wp = w;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_height = VERTEX.y;
}

void fragment() {
	vec4 tx = texture(tex_la, UV);
	if (tx.a < nguong_cat) discard;
	float micro = fract(sin(dot(floor(wp.xz * 1.8), vec2(12.9898, 78.233))) * 43758.5453);
	float sun_top = smoothstep(-0.25, 0.82, wn.y);
	// Lõi tán tối dịu, mặt ngoài tán sáng nắng ấm + lốm đốm lá già cháy nắng vàng nâu
	float canopy_ao = mix(0.62, 1.12, sun_top) * smoothstep(1.2, 6.2, v_height + 2.5);
	vec3 col = tx.rgb * mau_tan * COLOR.rgb * (0.94 + 0.26 * micro) * canopy_ao;
	float aged = smoothstep(0.62, 0.94, micro) * (0.45 + 0.55 * sun_top);
	col = mix(col, vec3(0.42, 0.34, 0.14) * canopy_ao, aged * 0.36);
	ALBEDO = col;
	ROUGHNESS = 0.84;
	SPECULAR = 0.16;
	NORMAL_MAP = texture(tex_nor, UV).rgb;
	NORMAL_MAP_DEPTH = FRONT_FACING ? 0.82 : 0.0;
	AO = mix(0.66, 1.0, sun_top);
	BACKLIGHT = col * 0.48 + vec3(0.025, 0.032, 0.008);
	// Thẻ lá tre/tán cổ thụ dùng pháp tuyến cầu hướng lên (wn); khi nhìn mặt sau (!FRONT_FACING), Godot lật NORMAL cắm xuống đất (-Y) gây tối đen kịt -> khôi phục về pháp tuyến cầu wn!
	if (!FRONT_FACING) {
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	}
}
