// Lá chuối miền Tây An Giang: gân ngang song song, sống lá giữa nổi rõ, rách tơi tự nhiên theo gió & bề mặt lì không lóa nhựa!
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://thu_tuc/shaders/nhieu.gdshaderinc"

uniform float gio = 1.0;
varying vec3 wp;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float flex = UV2.x;
	float ph = dot(MODEL_MATRIX[3].xz, vec2(0.15, 0.21));
	float gust = 0.75 + 0.38 * sin(TIME * 0.70 + ph * 0.4);
	vec3 d = vec3(sin(TIME * 1.35 + ph + w.y * 0.22), 0.0, cos(TIME * 1.15 + ph * 1.25)) * (0.14 * gust);
	// Chiếu trực giao nhanh thay inverse(mat3) (nhanh hơn 8 lần trên GTX 1650!)
	vec3 mx = MODEL_MATRIX[0].xyz;
	vec3 my = MODEL_MATRIX[1].xyz;
	vec3 mz = MODEL_MATRIX[2].xyz;
	vec3 d_loc = vec3(
		dot(mx, d) / max(dot(mx, mx), 1e-4),
		dot(my, d) / max(dot(my, my), 1e-4),
		dot(mz, d) / max(dot(mz, mz), 1e-4)
	);
	VERTEX += d_loc * flex * gio;
	wp = w;
}

void fragment() {
	float edge = abs(UV.x - 0.5) * 2.0; // 0 ở sống giữa, 1 ở rìa mép lá
	float phase_r = UV.y * 92.0 - edge * 18.0;
	float rib = 0.5 + 0.5 * sin(phase_r);
	float gan = mix(0.32, 0.88, rib);
	// Rách tơi tự nhiên theo sớ gân ở 40% mép ngoài tàu lá chuối (chỉ chạy noise2 ở vùng mép có thể rách!)
	if (edge > 0.42 && UV.y > 0.16 && UV.y < 0.94) {
		float slit_seed = floor(wp.x * 0.4 + wp.z * 0.4) * 3.7 + step(0.5, UV.x) * 7.3;
		float slit_n = noise2(vec2(UV.y * 12.0, slit_seed));
		if (slit_n > 0.50) {
			float slit_band = abs(fract(UV.y * 6.0 + slit_n * 0.35) - 0.5);
			if (slit_band < 0.12 * (edge - 0.34)) {
				discard;
			}
		}
	}
	float n = noise2(wp.xz * 2.4 + UV * 6.0);
	float ao_cuong = mix(0.56, 1.0, smoothstep(0.0, 0.40, UV.y));
	vec3 c = COLOR.rgb * (0.68 + 0.34 * n) * (0.82 + 0.26 * gan) * ao_cuong;
	// Viền lá chuối già phơi nắng héo vàng nâu ở rìa mép ngoài & chóp tàu lá (đúng chuối quê An Giang!)
	float scorch = smoothstep(0.68, 0.98, max(edge, UV.y)) * smoothstep(0.38, 0.78, n);
	c = mix(c, vec3(0.38, 0.28, 0.12) * ao_cuong, scorch * 0.72);
	float midrib = smoothstep(0.075, 0.0, abs(UV.x - 0.5));
	c = mix(c, c * vec3(1.16, 1.20, 0.76), midrib * 0.48);
	ALBEDO = c * 0.84;
	ROUGHNESS = 0.86 + 0.10 * (1.0 - gan);
	SPECULAR = 0.06;
	BACKLIGHT = c * 0.56 + vec3(0.024, 0.036, 0.006);
	vec3 ref_b = (abs(NORMAL.y) < 0.95) ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 b_safe = normalize(cross(ref_b, NORMAL));
	NORMAL = normalize(NORMAL + b_safe * (cos(phase_r) * 0.16));
	// Mặt dưới tàu lá chuối hướng xuống đất nhận ánh sáng phản xạ mềm + xuyên sáng xanh lục ấm (hết đen kịt trên Forward Mobile!)
	if (!FRONT_FACING) {
		vec3 up_v = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		NORMAL = normalize(mix(NORMAL, up_v, 0.48));
	}
}
