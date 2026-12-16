// Shader Clearcoat chuyên biệt cho Nền xi măng ẩm (loai=0) & Lu gốm men bóng (loai=5) Chuồng Bò:
// Đã bỏ sạch 6 nhánh chết loai 1/2/3/4/6/7 + EMISSION thừa + aniso trên normal/roughness (100% tương đương toán học!).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform int loai = 0;
uniform sampler2D tex_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_rgh : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_bun_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_bun_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_nhieu : filter_linear_mipmap, repeat_enable;

uniform float uv_scale = 0.45;
uniform float normal_depth = 1.15;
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
	float det_k = smoothstep(72.0, 10.0, dist);

	vec3 nm1 = texture(tex_nhieu, wp.xz * 0.08 + vec2(0.13, 0.27)).rgb;
	vec3 nm2 = texture(tex_nhieu, tuv * 0.44 + vec2(nm1.r * 0.30, -nm1.g * 0.22)).rgb;
	float n_macro = nm1.r;
	float n_mid   = nm1.g;
	float n_patch = nm2.b;
	float n_fine  = nm2.r;

	vec3 t_nor = (det_k > 0.001) ? (texture(tex_nor, tuv * uv_scale).rgb * 2.0 - 1.0) : vec3(0.0, 0.0, 1.0);

	vec3 col;
	float rough;
	float spec;
	float cc;
	float cc_r;
	vec3 nor_p = t_nor;
	float n_dep;

	if (loai == 0) {
		float in_x = 1.0 - smoothstep(4.6, 6.4, abs(lp.x));
		float in_z = 1.0 - smoothstep(2.0, 3.6, abs(lp.z));
		float in_y = 1.0 - smoothstep(2.2, 3.3, lp.y);
		float roof_ao = in_x * in_z * in_y;

		vec3 t_alb = texture(tex_alb, tuv * uv_scale).rgb;
		float t_rgh = texture(tex_rgh, tuv * uv_scale).r;
		vec3 mud_alb = texture(tex_bun_alb, tuv * 0.48 + vec2(n_macro * 0.18)).rgb;
		vec3 mud_nor = (det_k > 0.001) ? (texture(tex_bun_nor, tuv * 0.48).rgb * 2.0 - 1.0) : vec3(0.0, 0.0, 1.0);

		col = COLOR.rgb * vec3(0.56, 0.51, 0.44) * (0.42 + 0.72 * t_alb);
		col *= mix(0.62, 1.08, n_macro * 0.55 + n_mid * 0.45);
		float edge_mud = smoothstep(2.1, 3.35, abs(lp.z)) + smoothstep(4.8, 6.1, abs(lp.x));
		float mud_m = clamp((edge_mud * 0.85 + smoothstep(0.32, 0.76, n_patch * 0.62 + n_mid * 0.45) * 0.82) * (0.65 + 0.55 * n_fine), 0.0, 0.95);
		vec3 dry_mud = mud_alb * vec3(0.52, 0.40, 0.26);
		vec3 wet_manure = mud_alb * vec3(0.19, 0.13, 0.075);
		float manure_zone = (1.0 - smoothstep(1.2, 3.0, abs(lp.z + 0.4))) * (1.0 - smoothstep(4.2, 5.8, abs(lp.x)));
		float manure_m = smoothstep(0.46, 0.78, n_mid * 0.52 + n_patch * 0.56 - n_macro * 0.16) * (0.35 + 0.65 * manure_zone);
		float near_trough = smoothstep(2.4, 0.5, length(lp.xz - vec2(3.4, -1.8)));
		float moss_m = smoothstep(0.44, 0.78, n_patch * 0.6 + n_fine * 0.4 + near_trough * 0.45) * clamp(near_trough + edge_mud * 0.55 + (1.0 - smoothstep(0.25, 0.55, lp.y)) * 0.25, 0.0, 1.0);
		float crack = smoothstep(0.955, 0.985, abs(sin(lp.x * 3.1 + n_mid * 7.5) * cos(lp.z * 2.8 - n_patch * 6.0))) * smoothstep(0.25, 0.70, n_macro);
		float puddle = smoothstep(0.68, 0.84, n_mid * 0.55 + n_patch * 0.50 + near_trough * 0.28) * smoothstep(0.65, 0.90, wn.y);

		col = mix(col, dry_mud, mud_m * 0.78);
		col = mix(col, wet_manure, manure_m * 0.84);
		col = mix(col, vec3(0.08, 0.13, 0.045) * (0.6 + 0.6 * n_fine), moss_m * 0.72);
		col *= (1.0 - crack * 0.52);
		col = mix(col, col * vec3(0.46, 0.44, 0.40), puddle * 0.72);
		col *= mix(1.0, 0.60, roof_ao * 0.75);

		if (det_k > 0.001) {
			nor_p = normalize(mix(t_nor, mud_nor, max(mud_m, manure_m) * 0.72));
			nor_p = normalize(mix(nor_p, vec3(0.0, 0.0, 1.0), puddle * 0.88));
		}
		rough = mix(clamp(0.84 + 0.14 * t_rgh, 0.76, 0.98), 0.12, puddle);
		rough = mix(rough, 0.42, manure_m * 0.45 * (1.0 - puddle));
		spec = mix(0.22, 0.62, puddle);
		cc = puddle * 0.72;
		cc_r = 0.08;
		n_dep = 1.30;
	} else {
		float n_streak = texture(tex_nhieu, vec2((an.x > an.z ? lp.z : lp.x) * 1.45 + n_macro * 0.22, lp.y * 0.22)).b;
		vec3 glaze_warm = vec3(0.38, 0.18, 0.075);
		vec3 glaze_dark = vec3(0.16, 0.072, 0.028);
		vec3 glaze_ochre = vec3(0.52, 0.30, 0.12);
		float mottle = n_mid * 0.55 + n_patch * 0.45;
		col = mix(glaze_dark, glaze_warm, smoothstep(0.22, 0.72, mottle));
		col = mix(col, glaze_ochre, smoothstep(0.62, 0.88, n_macro * 0.5 + n_fine * 0.5) * 0.42);
		float lime = smoothstep(0.55, 0.86, n_streak * 0.68 + n_fine * 0.36) * smoothstep(0.32, 0.82, lp.y);
		col = mix(col, vec3(0.58, 0.55, 0.48), lime * 0.38);
		float bot_g = smoothstep(0.36, 0.04, lp.y);
		float moss_j = bot_g * smoothstep(0.30, 0.72, n_patch * 0.6 + n_fine * 0.4);
		if (bot_g > 0.001) {
			vec3 mud_alb = texture(tex_bun_alb, tuv * 0.48 + vec2(n_macro * 0.18)).rgb;
			col = mix(col, mud_alb * vec3(0.24, 0.18, 0.11), bot_g * 0.72);
			if (det_k > 0.001) {
				vec3 mud_nor = texture(tex_bun_nor, tuv * 0.48).rgb * 2.0 - 1.0;
				nor_p = normalize(mix(t_nor, mud_nor, bot_g * 0.75));
			}
		}
		col = mix(col, vec3(0.07, 0.12, 0.038), moss_j * 0.70);
		rough = clamp(mix(0.24 + 0.18 * n_fine, 0.90, clamp(bot_g + lime * 0.7, 0.0, 1.0)), 0.20, 0.96);
		spec = mix(0.62, 0.18, bot_g);
		cc = (1.0 - bot_g) * (1.0 - lime * 0.8) * 0.55;
		cc_r = 0.22;
		n_dep = 0.85;
	}

	vec3 n_base = FRONT_FACING ? wn : -wn;
	if (det_k > 0.001) {
		vec3 pert = an.y > 0.50 ? vec3(nor_p.x, 0.0, nor_p.y) : (an.x > an.z ? vec3(0.0, nor_p.y, nor_p.x) : vec3(nor_p.x, nor_p.y, 0.0));
		vec3 nw = normalize(n_base + pert * (n_dep * det_k));
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	} else {
		NORMAL = normalize((VIEW_MATRIX * vec4(n_base, 0.0)).xyz);
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	CLEARCOAT = cc;
	CLEARCOAT_ROUGHNESS = cc_r;
}
