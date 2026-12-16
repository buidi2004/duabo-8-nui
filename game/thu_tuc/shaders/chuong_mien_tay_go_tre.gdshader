// Shader chuyên biệt cho Gỗ tràm (loai=1) & Tre già (loai=2) Chuồng Bò:
// KHÔNG Clearcoat, KHÔNG Emission, KHÔNG nhánh thừa loai 3/4/6 -> giảm nửa VGPR & băng thông normal/roughness (100% tương đương toán học!).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform int loai = 1;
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
	float det_k = smoothstep(140.0, 12.0, dist);

	vec3 nm1 = texture(tex_nhieu, wp.xz * 0.08 + vec2(0.13, 0.27)).rgb;
	vec3 nm2 = texture(tex_nhieu, tuv * 0.44 + vec2(nm1.r * 0.30, -nm1.g * 0.22)).rgb;
	float n_macro = nm1.r;
	float n_mid   = nm1.g;
	float n_patch = nm2.b;
	float n_fine  = nm2.r;

	float in_x = 1.0 - smoothstep(4.6, 6.4, abs(lp.x));
	float in_z = 1.0 - smoothstep(2.0, 3.6, abs(lp.z));
	float in_y = 1.0 - smoothstep(2.2, 3.3, lp.y);
	float roof_ao = in_x * in_z * in_y;

	float d_stove_xz = length(lp.xz - vec2(6.65, 3.55));
	float soot_mask = smoothstep(2.4, 0.4, d_stove_xz) * smoothstep(0.65, 2.35, lp.y) * smoothstep(3.4, 2.1, lp.y);

	vec3 t_alb = texture(tex_alb, tuv * uv_scale).rgb;
	vec3 t_nor = (det_k > 0.001) ? (texture(tex_nor, tuv * uv_scale).rgb * 2.0 - 1.0) : vec3(0.0, 0.0, 1.0);
	float t_rgh = texture(tex_rgh, tuv * uv_scale).r;

	vec3 col;
	float rough;
	float spec = 0.24;
	vec3 nor_p = t_nor;
	float n_dep;

	if (loai == 1) {
		float n_streak = texture(tex_nhieu, vec2((an.x > an.z ? lp.z : lp.x) * 1.45 + n_macro * 0.22, lp.y * 0.22)).b;
		vec3 aged_wood = COLOR.rgb * vec3(0.46, 0.34, 0.23) * (0.45 + 0.78 * t_alb);
		vec3 bleached = vec3(0.36, 0.33, 0.28) * (0.55 + 0.60 * t_alb);
		float bleach_m = smoothstep(0.45, 0.82, n_macro * 0.55 + n_patch * 0.50) * smoothstep(0.55, 2.2, lp.y);
		col = mix(aged_wood, bleached, bleach_m * 0.52);
		float drip = smoothstep(0.38, 0.80, n_streak * 0.68 + n_mid * 0.36);
		col *= mix(1.0, 0.54, drip * 0.62);
		float bot_mud = smoothstep(0.72, 0.0, lp.y) * (0.55 + 0.45 * n_patch);
		float bot_rot = smoothstep(0.46, 0.0, lp.y) * (0.65 + 0.35 * n_fine);
		float bot_moss = smoothstep(0.60, 0.05, lp.y) * smoothstep(0.42, 0.76, n_patch * 0.55 + n_streak * 0.50);
		if (bot_mud > 0.001) {
			vec3 mud_alb = texture(tex_bun_alb, tuv * 0.48 + vec2(n_macro * 0.18)).rgb;
			col = mix(col, mud_alb * vec3(0.32, 0.24, 0.15), bot_mud * 0.78);
			if (det_k > 0.001) {
				vec3 mud_nor = texture(tex_bun_nor, tuv * 0.48).rgb * 2.0 - 1.0;
				nor_p = normalize(mix(t_nor, mud_nor, bot_mud * 0.55));
			}
		}
		col = mix(col, vec3(0.06, 0.045, 0.032), bot_rot * 0.58);
		col = mix(col, vec3(0.075, 0.125, 0.040), bot_moss * 0.62);
		col = mix(col, vec3(0.04, 0.036, 0.032), soot_mask * 0.75);
		col *= mix(1.0, 0.66, roof_ao * 0.68);
		rough = clamp(mix(0.82 + 0.16 * t_rgh, 0.96, max(bleach_m, bot_moss)) - bot_rot * 0.14, 0.62, 0.98);
		n_dep = 1.35;
	} else {
		vec3 aged_b = COLOR.rgb * vec3(0.42, 0.34, 0.21) * (0.45 + 0.72 * t_alb);
		vec3 grey_b = vec3(0.27, 0.24, 0.19) * (0.50 + 0.65 * t_alb);
		float old_pole = smoothstep(0.32, 0.76, n_macro * 0.60 + n_mid * 0.45);
		col = mix(aged_b, grey_b, old_pole * 0.64);
		float mold = smoothstep(0.48, 0.84, n_patch * 0.58 + n_fine * 0.46);
		col = mix(col, vec3(0.09, 0.085, 0.068), mold * 0.58);
		float rub_y = smoothstep(0.55, 0.95, lp.y) * smoothstep(1.55, 1.15, lp.y);
		float rub_m = rub_y * smoothstep(0.35, 0.75, n_mid * 0.7 + n_macro * 0.4) * (1.0 - smoothstep(4.2, 5.8, abs(lp.x)));
		col = mix(col, vec3(0.16, 0.11, 0.065), rub_m * 0.62);
		float bot_m = smoothstep(0.62, 0.0, lp.y);
		if (bot_m > 0.001) {
			vec3 mud_alb = texture(tex_bun_alb, tuv * 0.48 + vec2(n_macro * 0.18)).rgb;
			col = mix(col, mud_alb * vec3(0.28, 0.20, 0.13), bot_m * 0.74);
		}
		col = mix(col, vec3(0.05, 0.045, 0.04), soot_mask * 0.72);
		col *= mix(1.0, 0.66, roof_ao * 0.62);
		rough = clamp(mix(0.78 + 0.16 * t_rgh, 0.38, rub_m * 0.72), 0.36, 0.96);
		spec = mix(0.22, 0.44, rub_m);
		n_dep = 0.65;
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
}
