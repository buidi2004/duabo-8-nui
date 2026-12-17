// Shader Mái lá & Rơm (loai=3) + Mái tôn gỉ (loai=4) Chuồng Bò bản Mobile TBDR:
// - 100% Opaque Early-ZS/FPK (0 discard), diffuse_lambert + specular_disabled cho mái lá mờ (0 lấy mẫu Radiance Cubemap!), mediump FP16!
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform int loai = 3;
uniform sampler2D tex_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_rgh : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_nhieu : filter_linear_mipmap, repeat_enable;

uniform float uv_scale = 0.52;
uniform float normal_depth = 1.45;
uniform float base_metal = 0.0;
uniform vec3 chuong_origin = vec3(0.0);
uniform float chuong_yaw = 0.0;

varying vec3 wp;
varying vec3 lp;
varying mediump vec3 wn;
varying mediump float v_roof_ao;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 rel = wp - chuong_origin;
	float cy = cos(chuong_yaw);
	float sy = sin(chuong_yaw);
	lp = vec3(rel.x * cy - rel.z * sy, rel.y, rel.x * sy + rel.z * cy);
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float in_x = 1.0 - smoothstep(4.6, 6.4, abs(lp.x));
	float in_z = 1.0 - smoothstep(2.0, 3.6, abs(lp.z));
	float in_y = 1.0 - smoothstep(2.2, 3.3, lp.y);
	v_roof_ao = in_x * in_z * in_y;
}

void fragment() {
	mediump vec3 an = abs(wn);
	vec2 tuv = an.y > 0.50 ? lp.xz : (an.x > an.z ? lp.zy : lp.xy);
	mediump float dist = length(CAMERA_POSITION_WORLD - wp);
	mediump float det_k = smoothstep(55.0, 10.0, dist);

	lowp vec3 nm1 = texture(tex_nhieu, wp.xz * 0.08 + vec2(0.13, 0.27)).rgb;
	lowp vec3 nm2 = texture(tex_nhieu, tuv * 0.44 + vec2(nm1.r * 0.30, -nm1.g * 0.22)).rgb;
	mediump float n_macro = nm1.r;
	mediump float n_mid   = nm1.g;
	mediump float n_patch = nm2.b;
	mediump float n_fine  = nm2.r;

	mediump float d_stove_xz = length(lp.xz - vec2(6.65, 3.55));
	mediump float soot_mask = smoothstep(2.4, 0.4, d_stove_xz) * smoothstep(0.65, 2.35, lp.y) * smoothstep(3.4, 2.1, lp.y);

	mediump vec3 col;
	mediump float rough = 0.94;
	mediump vec3 nor_p = vec3(0.0, 0.0, 1.0);
	mediump float n_dep = normal_depth;

	if (loai == 3) {
		bool is_hay = (lp.y < 1.95) || (lp.x < -6.95);
		if (is_hay) {
			vec2 huv = (an.y > 0.65) ? (lp.xz * 0.95) : vec2((lp.x + lp.z) * 1.15, lp.y * 0.72);
			lowp vec3 h_alb = texture(tex_alb, huv).rgb;
			if (det_k > 0.05) nor_p = texture(tex_nor, huv).rgb * 2.0 - 1.0;
			mediump float straw_strands = sin((lp.x * 26.0 + lp.z * 21.0) + n_fine * 5.0) * 0.5 + 0.5;
			col = COLOR.rgb * vec3(0.70, 0.55, 0.25) * (0.44 + 0.85 * h_alb);
			col *= (0.78 + 0.36 * straw_strands) * mix(0.76, 1.12, n_patch * 0.6 + n_mid * 0.4);
			mediump float crown_rot = smoothstep(1.65, 2.55, lp.y) * (0.55 + 0.45 * n_patch);
			mediump float base_damp = smoothstep(0.55, 0.04, lp.y) * (0.55 + 0.45 * n_patch);
			col = mix(col, vec3(0.22, 0.18, 0.13) * (0.6 + 0.6 * h_alb), crown_rot * 0.78);
			col = mix(col, vec3(0.20, 0.145, 0.085), base_damp * 0.72);
			col *= mix(1.0, 0.64, v_roof_ao * 0.68);
			n_dep = 1.45;
		} else {
			lowp vec3 t_alb = texture(tex_alb, tuv * uv_scale).rgb;
			if (det_k > 0.05) nor_p = texture(tex_nor, tuv * uv_scale).rgb * 2.0 - 1.0;
			mediump float tier_phase = fract(lp.y * 2.55 + n_macro * 0.35 + n_mid * 0.18);
			mediump float tier_crease = smoothstep(0.24, 0.0, tier_phase) * 0.62;
			mediump float stalk_grain = sin((lp.x * 16.0 + n_fine * 4.5)) * 0.5 + 0.5;
			mediump vec3 base_th = COLOR.rgb * vec3(0.54, 0.44, 0.30) * (0.44 + 0.78 * t_alb);
			mediump vec3 sun_bleach = vec3(0.56, 0.51, 0.40) * (0.55 + 0.55 * t_alb);
			mediump vec3 new_patch = vec3(0.62, 0.48, 0.25) * (0.55 + 0.60 * t_alb);
			mediump float bleach_k = smoothstep(0.42, 0.80, n_macro * 0.60 + n_patch * 0.40) * smoothstep(2.6, 3.9, lp.y);
			mediump float new_k = smoothstep(0.74, 0.88, n_mid * 0.65 + n_macro * 0.35);
			col = mix(mix(base_th, sun_bleach, bleach_k * 0.56), new_patch, new_k * 0.42);
			mediump float top_f = smoothstep(0.05, 0.45, wn.y);
			mediump float rain_rot = top_f * smoothstep(0.28, 0.76, n_patch * 0.65 + n_mid * 0.35);
			mediump float eave_damp = smoothstep(3.6, 2.3, lp.y);
			mediump float moss_th = top_f * smoothstep(0.46, 0.80, n_patch * 0.55 + n_mid * 0.45 + eave_damp * 0.28);
			col = mix(col, col * vec3(0.28, 0.24, 0.19), rain_rot * 0.78);
			col = mix(col, vec3(0.065, 0.105, 0.032) * (0.65 + 0.55 * n_fine), moss_th * 0.74);
			col *= (1.0 - tier_crease * 0.52) * (0.86 + 0.24 * stalk_grain);
			col *= mix(1.0, 0.34, smoothstep(0.08, -0.35, wn.y));
			col = mix(col, vec3(0.035, 0.032, 0.028), soot_mask * 0.70);
			n_dep = 1.35;
		}
	} else {
		lowp vec3 t_alb = texture(tex_alb, tuv * uv_scale).rgb;
		if (det_k > 0.05) nor_p = texture(tex_nor, tuv * uv_scale).rgb * 2.0 - 1.0;
		mediump vec3 paint_old = COLOR.rgb * vec3(0.24, 0.38, 0.41) * (0.48 + 0.70 * t_alb);
		mediump vec3 paint_fade = vec3(0.36, 0.42, 0.42) * (0.55 + 0.55 * t_alb);
		col = mix(paint_old, paint_fade, smoothstep(0.35, 0.78, n_macro * 0.65 + n_mid * 0.35) * 0.58);
		mediump float rust_m = smoothstep(0.34, 0.72, n_patch * 0.65 + n_mid * 0.35);
		col = mix(col, mix(vec3(0.24, 0.075, 0.024), vec3(0.11, 0.042, 0.018), n_fine), rust_m * 0.88);
		col = mix(col, vec3(0.06, 0.095, 0.03), smoothstep(0.58, 0.86, n_patch * 0.6 + n_fine * 0.4) * smoothstep(2.45, 2.05, lp.y) * 0.65);
		col = mix(col, vec3(0.04, 0.036, 0.032), soot_mask * 0.78);
		col *= mix(1.0, 0.38, smoothstep(0.05, -0.35, wn.y));
		n_dep = 1.10;
	}

	mediump vec3 n_base = FRONT_FACING ? wn : -wn;
	if (det_k > 0.05) {
		mediump vec3 pert = an.y > 0.50 ? vec3(nor_p.x, 0.0, nor_p.y) : (an.x > an.z ? vec3(0.0, nor_p.y, nor_p.x) : vec3(nor_p.x, nor_p.y, 0.0));
		mediump vec3 nw = normalize(n_base + pert * (n_dep * det_k));
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	} else {
		NORMAL = normalize((VIEW_MATRIX * vec4(n_base, 0.0)).xyz);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
}
