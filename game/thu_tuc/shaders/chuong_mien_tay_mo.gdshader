// Shader chuyên biệt cho Đạo cụ mộc Chuồng Bò (loai == 6, có than hồng EMISSION & mặt nước bể):
// Đã bỏ sạch 4 nhánh chết loai 1..4 & 3 sampler tex_alb/nor/rgh thừa (100% tương đương toán học!).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform int loai = 6;
uniform sampler2D tex_bun_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_bun_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_nhieu : filter_linear_mipmap, repeat_enable;

uniform vec3 chuong_origin = vec3(0.0);
uniform float chuong_yaw = 0.0;

varying vec3 wp;
varying vec3 lp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 rel = wp - chuong_origin;
	float cy = cos(chuong_yaw);
	float sy = sin(chuong_yaw);
	lp = vec3(rel.x * cy - rel.z * sy, rel.y, rel.x * sy + rel.z * cy);
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 an = abs(wn);
	vec2 tuv = an.y > 0.50 ? lp.xz : (an.x > an.z ? lp.zy : lp.xy);
	float dist = length(CAMERA_POSITION_WORLD - wp);
	float det_k = smoothstep(140.0, 12.0, dist);

	vec3 nm1 = texture(tex_nhieu, wp.xz * 0.08 + vec2(0.13, 0.27)).rgb;
	vec3 nm2 = texture(tex_nhieu, tuv * 0.44 + vec2(nm1.r * 0.30, -nm1.g * 0.22)).rgb;
	float n_macro = nm1.r;
	float n_patch = nm2.b;
	float n_fine  = nm2.r;

	float in_x = 1.0 - smoothstep(4.6, 6.4, abs(lp.x));
	float in_z = 1.0 - smoothstep(2.0, 3.6, abs(lp.z));
	float in_y = 1.0 - smoothstep(2.2, 3.3, lp.y);
	float roof_ao = in_x * in_z * in_y;

	vec3 vc = COLOR.rgb;
	float luma = dot(vc, vec3(0.299, 0.587, 0.114));
	vc = mix(vec3(luma), vc, 0.86);
	vec3 col = vc * mix(0.68, 1.14, n_macro * 0.42 + n_patch * 0.36 + n_fine * 0.22);
	float gnd_dirt = smoothstep(0.34, 0.02, lp.y) * (0.50 + 0.50 * n_patch);
	float gnd_ao = smoothstep(0.22, 0.0, lp.y);
	if (gnd_dirt > 0.001) {
		vec3 mud_alb = texture(tex_bun_alb, tuv * 0.48 + vec2(n_macro * 0.18)).rgb;
		col = mix(col, mud_alb * vec3(0.32, 0.24, 0.15), gnd_dirt * 0.62);
	}
	col *= mix(1.0, 0.66, gnd_ao * 0.55);
	col *= mix(1.0, 0.74, roof_ao * 0.55);
	float is_ember = step(0.82, COLOR.r) * step(COLOR.b, 0.14) * step(0.22, COLOR.g) * step(COLOR.g, 0.55);
	float near_pot = smoothstep(0.95, 0.25, length(lp.xz - vec2(6.65, 3.55))) * smoothstep(0.68, 0.10, lp.y);
	col = mix(col, vec3(0.04, 0.035, 0.032), near_pot * (1.0 - is_ember) * 0.65);
	EMISSION = vec3(1.4, 0.32, 0.04) * is_ember * (0.75 + 0.25 * n_fine);
	float rough = clamp(mix(0.86 + 0.10 * n_fine, 0.96, gnd_dirt), 0.55, 0.99);
	float is_water = step(0.38, COLOR.a) * step(COLOR.a, 0.65);
	rough = mix(rough, 0.08, is_water);
	float spec = mix(0.18, 0.75, is_water);
	vec3 nor_p = vec3(0.0, 0.0, 1.0);
	if (det_k > 0.001 && is_water < 0.5) {
		vec3 mud_nor = texture(tex_bun_nor, tuv * 0.48).rgb * 2.0 - 1.0;
		nor_p = normalize(mix(vec3(0.0, 0.0, 1.0), mud_nor, 0.55));
	}

	vec3 n_base = FRONT_FACING ? wn : -wn;
	if (det_k > 0.001) {
		vec3 pert = an.y > 0.50 ? vec3(nor_p.x, 0.0, nor_p.y) : (an.x > an.z ? vec3(0.0, nor_p.y, nor_p.x) : vec3(nor_p.x, nor_p.y, 0.0));
		vec3 nw = normalize(n_base + pert * (0.75 * det_k));
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	} else {
		NORMAL = normalize((VIEW_MATRIX * vec4(n_base, 0.0)).xyz);
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
