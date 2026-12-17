// Shader Opaque Nhân vật bản Mobile TBDR (100% Opaque Early-Z, mediump FP16, 0 Clearcoat/SSS -> tối ưu Mali-G77!)
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
#include "res://thu_tuc/shaders/nhieu.gdshaderinc"

uniform int loai = 13;

uniform sampler2D tex_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D tex_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_detail : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D tex_bun_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D tex_bun_nr : filter_linear_mipmap, repeat_enable, hint_default_white;

uniform float bun_cao = 0.44;
uniform float normal_strength = 1.0;
uniform vec3 mau_bun : source_color = vec3(0.155, 0.112, 0.074);

instance uniform vec3 mau_long : source_color = vec3(0.72, 0.49, 0.27);
instance uniform float do_bun = 1.0;
instance uniform float do_mo_hoi = 0.25;
instance uniform float nhip_tho = 0.0;
instance uniform float sac_mat_do = 0.28;
instance uniform float bieu_cam_cang = 0.35;

varying vec3 rest_p;
varying vec3 obj_nor;

void vertex() {
	rest_p = vec3(UV.x * 0.35, UV2.x, UV2.y);
	obj_nor = NORMAL;
	if (loai == 13 && nhip_tho > 0.05) {
		float wind_k = clamp(nhip_tho, 0.0, 1.4);
		float hem_w = smoothstep(1.10, 0.90, UV2.x);
		float wave = sin(mod(TIME, 62.8318) * (13.0 + 7.0 * wind_k) - UV2.y * 26.0 + UV2.x * 18.0);
		VERTEX += NORMAL * ((wave * 0.0022 + 0.0014 * hem_w) * wind_k * hem_w) + vec3(0.0, 0.0, 0.0030 * wind_k * hem_w);
	} else if (loai == 15 && nhip_tho > 0.05) {
		float wind_k = clamp(nhip_tho, 0.0, 1.4);
		float tail_m = clamp(smoothstep(1.32, 1.12, UV2.x) + smoothstep(0.11, 0.19, UV2.y), 0.0, 1.0);
		float ripple = sin(mod(TIME, 62.8318) * (18.0 + 7.5 * wind_k) - UV2.x * 30.0);
		VERTEX += NORMAL * (ripple * 0.0022 * wind_k * tail_m);
	}
}

void fragment() {
	mediump vec3 alb = vec3(0.5);
	mediump float rough = 0.65;
	mediump float metal = 0.0;
	mediump float spec = 0.45;
	lowp float ao = 1.0;
	mediump float ao_affect = 0.52;
	mediump vec3 emit_col = vec3(0.0);
	mediump float rim_a = 0.16;
	mediump vec3 back_col = vec3(0.0);
	mediump float mud_scale = 0.0;
	mediump vec3 nor_map = vec3(0.5, 0.5, 1.0);
	mediump float nor_depth = normal_strength;
	mediump float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);

	if (loai == 1) {
		if (COLOR.a < 0.5) {
			alb = texture(tex_alb, UV).rgb;
			nor_map = texture(tex_nor, UV).rgb;
			nor_depth = 0.82;
			rough = mix(0.62, 0.22, smoothstep(0.18, 0.82, UV.y));
			spec = mix(0.42, 0.68, smoothstep(0.20, 0.85, UV.y));
		} else {
			nor_map = texture(tex_detail, UV * vec2(1.4, 1.0)).rgb;
			nor_depth = 0.68;
			mediump float coro = 1.0 - smoothstep(0.0, 0.22, UV.y);
			alb = mix(vec3(0.072, 0.062, 0.056), vec3(0.17, 0.145, 0.125), coro * 0.55);
			rough = mix(0.42, 0.18, smoothstep(0.15, 0.85, UV.y));
			spec = 0.64;
			mud_scale = 1.25;
		}
	} else if (loai == 2) {
		mediump vec2 d = UV - vec2(0.5);
		mediump float r = length(d);
		mediump float pupil = 1.0 - smoothstep(0.82, 1.12, length(abs(d) / vec2(0.168, 0.068)));
		mediump float limbal = smoothstep(0.27, 0.37, r);
		mediump vec3 iris_col = mix(vec3(0.155, 0.075, 0.025), vec3(0.028, 0.015, 0.008), limbal * 0.82);
		mediump float is_iris = 1.0 - smoothstep(0.34, 0.41, r);
		mediump vec3 sclera = vec3(0.36, 0.30, 0.24) * (1.0 - smoothstep(0.36, 0.56, r) * 0.55);
		alb = mix(sclera, mix(iris_col, vec3(0.005, 0.004, 0.004), pupil), is_iris);
		rough = 0.025;
		spec = 0.96;
		nor_depth = 0.0;
		rim_a = 0.04;
	} else if (loai == 5) {
		lowp vec3 tex_c = texture(tex_alb, UV).rgb;
		nor_map = texture(tex_nor, UV).rgb;
		nor_depth = 0.86;
		mediump float is_gold = smoothstep(0.30, 0.54, tex_c.g - tex_c.b * 0.5) * smoothstep(0.55, 0.80, tex_c.r);
		alb = tex_c;
		metal = is_gold * 0.78;
		rough = mix(0.80, 0.26, is_gold);
		spec = mix(0.34, 0.82, is_gold);
	} else if (loai == 6) {
		if (COLOR.a > 0.5) {
			alb = COLOR.rgb;
			metal = 0.92;
			rough = 0.28;
			spec = 0.86;
			nor_depth = 0.0;
		} else {
			lowp vec3 rope_t = texture(tex_alb, UV * vec2(1.0, 2.2)).rgb;
			nor_map = texture(tex_nor, UV * vec2(1.0, 2.2)).rgb;
			nor_depth = 1.0;
			mediump float is_red = step(0.35, COLOR.r) * step(COLOR.g, 0.20);
			alb = mix(rope_t * COLOR.rgb * 1.45, COLOR.rgb * (0.68 + 0.48 * dot(rope_t, vec3(0.333))), is_red);
			rough = 0.92;
			spec = 0.22;
		}
	} else if (loai == 13) {
		nor_map = texture(tex_nor, UV).rgb;
		lowp vec3 arm = texture(tex_detail, UV).rgb;
		ao = clamp(COLOR.r * arm.r, 0.24, 1.0);
		nor_depth = 1.08;
		mediump float om = max(1.0 - ndv, 0.0);
		mediump float fuzz = om * om * om;
		mediump vec3 base_c = mau_long * 0.90 * (0.85 + 0.24 * arm.r);
		alb = base_c + (base_c * 0.24 + vec3(0.036)) * fuzz;
		rough = clamp(arm.g * 0.95 + 0.04, 0.56, 0.96);
		spec = 0.22;
		rim_a = 0.20;
		mud_scale = 0.22;
	} else if (loai == 14) {
		nor_map = texture(tex_nor, UV).rgb;
		lowp vec3 arm = texture(tex_detail, UV).rgb;
		ao = clamp(COLOR.r * arm.r, 0.24, 1.0);
		nor_depth = 1.12;
		mediump float cuff_damp = smoothstep(0.56, 0.43, rest_p.y) * clamp(do_bun, 0.0, 1.0);
		mediump vec3 base_p = vec3(0.050, 0.062, 0.090) * (0.82 + 0.32 * arm.r);
		alb = base_p * (1.0 - cuff_damp * 0.34);
		rough = clamp(arm.g * 0.96 - cuff_damp * 0.24, 0.52, 0.97);
		spec = mix(0.20, 0.30, cuff_damp);
		mud_scale = 0.42;
	} else if (loai == 15) {
		ao = clamp(COLOR.r, 0.40, 1.0);
		alb = texture(tex_alb, UV).rgb;
		nor_map = texture(tex_nor, UV).rgb;
		nor_depth = 0.98;
		rough = 0.86;
		spec = 0.24;
		back_col = alb * 0.24;
		rim_a = 0.22;
	} else if (loai == 16) {
		mediump float front_z = 1.0 - smoothstep(-0.140, -0.092, rest_p.z);
		if (COLOR.a < 0.25) {
			alb = vec3(0.74, 0.65, 0.52) * (0.36 + 0.64 * front_z);
			rough = 0.52;
			spec = 0.16;
		} else if (COLOR.a < 0.75) {
			alb = vec3(0.44, 0.135, 0.130) * (0.32 + 0.68 * front_z);
			rough = 0.72;
			spec = 0.04;
		} else {
			alb = vec3(0.038, 0.011, 0.013);
			rough = 0.96;
			spec = 0.02;
		}
		nor_depth = 0.0;
		rim_a = 0.0;
	}

	mediump float m = 0.0;
	if (mud_scale > 0.01 && do_bun > 0.01) {
		mediump float h_lim = (loai == 14) ? 0.68 : ((loai == 13) ? 1.02 : bun_cao * 1.15);
		if (rest_p.y < h_lim) {
			mediump float mn = noise3(rest_p * vec3(28.0, 26.0, 28.0));
			mediump float z_m = smoothstep(h_lim, h_lim * 0.45, rest_p.y);
			m = clamp(smoothstep(0.50, 0.72, mn) * z_m * clamp(do_bun * mud_scale, 0.0, 1.0), 0.0, 0.85);
			if (m > 0.004) {
				alb = mix(alb, mau_bun * 1.15, m);
				rough = mix(rough, 0.38, m * 0.80);
				spec = mix(spec, 0.40, m);
			}
		}
	}

	ALBEDO = alb;
	EMISSION = emit_col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = ao_affect;
	BACKLIGHT = back_col * (1.0 - m);
	RIM = rim_a;
	RIM_TINT = 0.70;
	if (nor_depth > 0.001) {
		NORMAL_MAP = nor_map;
		NORMAL_MAP_DEPTH = nor_depth;
	}
}
