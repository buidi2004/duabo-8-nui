// Shader thân cây TĨNH (không TIME, không tan_la, không BACKLIGHT -> thoát khỏi Render Motion Pass sang Render Opaque Pass tĩnh!)
// Tương đương toán học 100% với vo_cay.gdshader khi tan_la == 0.0 (toàn bộ thân thốt nốt, phụ kiện thang tre, cây cổ thụ & gỗ mục).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float vong_thot_not = 1.0;
uniform float la_phu_kien = 0.0;
uniform sampler2D tex_vo_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_vo_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_vo_rgh : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_nhieu : filter_linear_mipmap, repeat_enable;

varying vec3 lp;
varying vec3 wp;
varying vec3 wn;
varying float v_seed;

void vertex() {
	vec2 wbase = MODEL_MATRIX[3].xz;
	float s1 = fract(sin(dot(wbase, vec2(12.9898, 78.233))) * 43758.5453);
	float s2 = fract(sin(dot(wbase, vec2(39.346, 11.135))) * 24634.6345);
	v_seed = s1;

	if (vong_thot_not > 0.5) {
		float t_h = clamp(VERTEX.y / 12.0, 0.0, 1.4);
		float ang_b = s1 * 6.2831853;
		vec2 dir_b = vec2(cos(ang_b), sin(ang_b));
		vec2 perp_b = vec2(-dir_b.y, dir_b.x);
		float amp = mix(0.45, 1.85, s2);
		float s_wave = sin(t_h * 3.1415926) * (s1 - 0.5) * 0.85;
		vec2 bend_xz = dir_b * (t_h * t_h * amp) + perp_b * (s_wave * amp * 0.45);
		float ang_v = atan(VERTEX.z, VERTEX.x);
		float root_flare = smoothstep(2.1, -0.2, VERTEX.y) * (0.42 + 0.24 * sin(ang_v * 5.0 + s1 * 6.28) + 0.14 * cos(ang_v * 3.0 - s2 * 6.28));
		float burl = max(0.0, sin(VERTEX.y * 1.15 + s1 * 12.0) * cos(ang_v * 2.0 + s2 * 9.0)) * 0.16 * smoothstep(0.4, 2.0, VERTEX.y);
		float scale_r = mix(1.08 + root_flare + burl, 1.08, la_phu_kien);
		VERTEX.xz *= scale_r;
		VERTEX.xz += bend_xz;
		VERTEX.y -= smoothstep(0.45, 0.0, VERTEX.y) * 0.55 * (1.0 - la_phu_kien);
	} else {
		float ang_v = atan(VERTEX.z, VERTEX.x);
		float trunk_mask = smoothstep(0.15, 0.85, VERTEX.y) * smoothstep(5.4, 2.2, VERTEX.y);
		float micro_burl = sin(VERTEX.y * 1.65 + s1 * 10.0) * cos(ang_v * 3.0 + s2 * 8.0) * 0.065;
		VERTEX.xz += NORMAL.xz * micro_burl * trunk_mask;
	}

	lp = VERTEX;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 buv = vec2(UV.x * 2.6, UV.y * 0.52);
	float d_nor = smoothstep(105.0, 18.0, length(CAMERA_POSITION_WORLD - wp));
	vec3 b_alb = texture(tex_vo_alb, buv).rgb;
	vec3 b_nor = (d_nor > 0.001) ? ((texture(tex_vo_nor, buv).rgb * 2.0 - 1.0) * d_nor) : vec3(0.0, 0.0, 1.0);
	float b_rgh = texture(tex_vo_rgh, buv).r;

	vec3 n_lo = texture(tex_nhieu, lp.xz * 0.58 + vec2(lp.y * 0.24, v_seed * 3.1)).rgb;
	vec3 n_hi = texture(tex_nhieu, vec2(UV.x * 6.2 + v_seed, UV.y * 0.38) + lp.xz * 0.35).rgb;
	float n = n_lo.g;
	float n_fissure = n_hi.r;
	float n_rot = n_lo.b;
	float n_pit = n_hi.b;
	float n_lichen = n_lo.r;

	float ring_groove = 0.0;
	float ring_nor_y = 0.0;
	if (vong_thot_not > 0.001) {
		float ring_p = lp.y * 22.0 + n * 3.1;
		ring_groove = smoothstep(0.56, 0.98, abs(sin(ring_p))) * vong_thot_not;
		ring_nor_y = cos(ring_p) * 0.58 * vong_thot_not;
	}

	float crack = smoothstep(0.60, 0.92, n_fissure);
	float rot_patch = smoothstep(0.58, 0.86, n_rot * 0.75 + n_fissure * 0.25) * mix(1.0, 0.65, vong_thot_not);
	float rot_pits = smoothstep(0.68, 0.94, n_pit) * rot_patch;
	float hollow_in = smoothstep(0.16, 0.08, COLOR.r);

	float goc_am = smoothstep(4.0, -0.2, lp.y);
	float bun_goc = smoothstep(1.3, -0.2, lp.y);
	float top_moss = smoothstep(0.28, 0.82, wn.y) * smoothstep(0.32, 0.72, n) * (1.0 - vong_thot_not * 0.65);

	vec3 c_vo_tn = mix(COLOR.rgb * (0.44 + 0.84 * b_alb), b_alb * 0.48, 0.50);
	vec3 c_vo_go = mix(COLOR.rgb * (0.38 + 0.78 * b_alb), b_alb * 0.30, 0.38);
	vec3 c_vo = mix(c_vo_go, c_vo_tn, vong_thot_not);

	c_vo *= (1.0 - ring_groove * 0.38) * (1.0 - crack * 0.36) * mix(1.0, 0.52, goc_am * 0.75);
	c_vo = mix(c_vo, vec3(0.06, 0.045, 0.032), rot_patch * 0.62 + rot_pits * 0.35);
	float bleached = smoothstep(0.44, 0.60, n_rot) * (1.0 - rot_patch) * (1.0 - goc_am * 0.6);
	c_vo = mix(c_vo, vec3(0.30, 0.26, 0.21), bleached * 0.34);
	c_vo = mix(c_vo, vec3(0.028, 0.020, 0.015), hollow_in * 0.92);
	float moss_m = clamp(goc_am * smoothstep(0.30, 0.74, n) * 0.64 + top_moss * 0.62, 0.0, 0.85);
	c_vo = mix(c_vo, vec3(0.09, 0.13, 0.045), moss_m * (1.0 - hollow_in));
	c_vo = mix(c_vo, vec3(0.27, 0.29, 0.22), smoothstep(0.60, 0.86, n_lichen) * 0.36 * (1.0 - hollow_in));
	c_vo = mix(c_vo, vec3(0.15, 0.11, 0.075), bun_goc * 0.56);

	float rgh_vo = clamp(b_rgh + 0.16 - hollow_in * 0.12, 0.78, 0.99);
	float ao_vo = 1.0 - crack * 0.28 - rot_pits * 0.35 - hollow_in * 0.55;
	vec3 nw_vo = wn + vec3(b_nor.x * 1.25 + (n_fissure - 0.5) * 0.45, b_nor.y * 0.62 + ring_nor_y, b_nor.x * 1.25 - (n_pit - 0.5) * 0.35) * 0.88;

	ALBEDO = c_vo;
	ROUGHNESS = rgh_vo;
	SPECULAR = 0.18;
	AO = ao_vo;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(nw_vo), 0.0)).xyz);
}
