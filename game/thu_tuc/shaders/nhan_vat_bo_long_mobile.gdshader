// Shader Lông Bò bản Mobile TBDR (100% Opaque Early-Z, mediump FP16, 0 SSS/Clearcoat tránh lỗi biên dịch Forward Mobile Godot 4.8!)
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
#include "res://thu_tuc/shaders/nhieu.gdshaderinc"

uniform sampler2D tex_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_detail : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D tex_bun_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D tex_bun_nr : filter_linear_mipmap, repeat_enable, hint_default_white;

uniform float bun_cao = 0.44;
uniform vec3 mau_bun : source_color = vec3(0.155, 0.112, 0.074);

instance uniform vec3 mau_long : source_color = vec3(0.72, 0.49, 0.27);
instance uniform float do_bun = 1.0;
instance uniform float do_mo_hoi = 0.25;
instance uniform float nhip_tho = 0.0;

varying vec3 rest_p;
varying vec3 obj_nor;
varying vec4 v_noise_pack;

void vertex() {
	rest_p = vec3(UV.x * 0.35, UV2.x, UV2.y);
	vec3 mud_rp_v = vec3(UV.x * 0.68, UV2.x, UV2.y);
	obj_nor = NORMAL;
	float vb = noise3(rest_p * 2.8);
	float vn = (do_bun > 0.001 && UV2.x <= bun_cao * 1.14 + 0.24) ? (noise3(mud_rp_v * vec3(5.8, 5.4, 4.8)) - 0.5) : 0.0;
	float vs = (do_mo_hoi > 0.20 && UV2.x >= 0.68 && UV2.y <= 0.60) ? smoothstep(0.34, 0.74, noise3(rest_p * 5.6 + vec3(1.2, 0.4, 2.5))) : 0.0;
	float vd = noise3(rest_p * 7.8 + vec3(4.1, 1.3, 2.7));
	v_noise_pack = vec4(vb, vn, vs, vd);
	if (abs(nhip_tho) > 0.0001) {
		float rib_z = smoothstep(-0.36, -0.10, UV2.y) * smoothstep(0.34, 0.08, UV2.y);
		float rib_y = smoothstep(0.68, 0.88, UV2.x) * smoothstep(1.22, 1.02, UV2.x);
		VERTEX += NORMAL * (nhip_tho * 0.0095 * rib_z * rib_y);
	}
}

vec2 tinh_bun_bo_mob(vec3 rp, float h_max, float muc, vec3 obj_n, float n_lo_v) {
	if (muc <= 0.002 || h_max <= 0.001) return vec2(0.0);
	float m_in = clamp(muc, 0.0, 1.25);
	float m_norm = clamp(m_in, 0.0, 1.0);
	float wade_h = h_max * mix(0.24, 1.14, m_norm);
	float spatter_span = 0.55 * m_norm;
	if (rp.y > wade_h + spatter_span + 0.14) return vec2(0.0);

	float wade_str = smoothstep(0.0, 0.34, m_in) * mix(0.62, 1.0, m_norm);
	float wade = clamp(smoothstep(wade_h + 0.06, wade_h - 0.16, rp.y + n_lo_v * 0.24) * wade_str, 0.0, 1.0);
	if (wade >= 0.94) return vec2(wade, 1.0);

	float splash_str = smoothstep(0.18, 0.85, m_in);
	float spatter = 0.0;
	if (splash_str > 0.01) {
		float up_shield = 1.0 - smoothstep(0.32, 0.78, obj_n.y);
		float zone = smoothstep(wade_h + spatter_span, wade_h - 0.05, rp.y) * up_shield;
		if (zone > 0.01) {
			float sp_n = noise3(rp * vec3(24.0, 22.0, 24.0) + vec3(2.1, 0.0, 1.3));
			spatter = smoothstep(0.50, 0.66, sp_n) * zone * splash_str;
		}
	}
	float mask = clamp(max(wade, spatter), 0.0, 1.0);
	float wet = clamp(smoothstep(wade_h + 0.24, wade_h - 0.02, rp.y) * 0.72 + 0.28 * m_norm, 0.22, 1.0);
	return vec2(mask, wet);
}

void fragment() {
	mediump vec3 n_v = normalize(NORMAL);
	mediump vec3 v_v = normalize(VIEW);
	mediump float ndv = clamp(dot(n_v, v_v), 0.0, 1.0);

	lowp float ao = clamp(COLOR.r, 0.26, 1.0);
	lowp float pig = clamp(COLOR.g, 0.0, 1.0);
	lowp float thin_sss = clamp(COLOR.b, 0.0, 1.0);
	lowp float curv = clamp(COLOR.a, 0.0, 1.0);

	mediump float cam_d = -VERTEX.z;
	mediump float micro_w = smoothstep(10.0, 4.5, cam_d);
	vec2 fuv_macro = UV * 2.35;
	lowp vec4 det = texture(tex_detail, fuv_macro);
	mediump vec3 n_mix = texture(tex_nor, fuv_macro).rgb * 2.0 - 1.0;
	if (micro_w > 0.05) {
		vec2 fuv_micro = UV * 7.8;
		det = mix(det, texture(tex_detail, fuv_micro), 0.48 * micro_w);
		mediump vec3 n_f = texture(tex_nor, fuv_micro).rgb * 2.0 - 1.0;
		n_mix = normalize(vec3(n_mix.xy * mix(1.0, 0.62, micro_w) + n_f.xy * (0.58 * micro_w), max(n_mix.z, 0.35)));
	}
	mediump vec3 nor_map = n_mix * 0.5 + 0.5;
	mediump float nor_depth = 0.80;

	mediump float coat_luma = dot(mau_long, vec3(0.299, 0.587, 0.114));
	mediump float is_white_ox = smoothstep(0.52, 0.74, coat_luma);
	mediump vec3 rich_mid = mix(mau_long * vec3(0.92, 0.84, 0.74), mau_long, is_white_ox);
	mediump vec3 light_tint = mix(rich_mid * vec3(1.36, 1.32, 1.24), vec3(0.94, 0.90, 0.83), 0.34);
	mediump vec3 dark_tint = mix(rich_mid * vec3(0.38, 0.25, 0.16), rich_mid * vec3(0.42, 0.42, 0.43), is_white_ox);

	mediump float t_hi = clamp((0.46 - pig) * 2.27, 0.0, 1.0);
	mediump float t_lo = clamp((pig - 0.46) * 1.92, 0.0, 1.0);
	mediump vec3 base_coat = mix(mix(rich_mid, light_tint, t_hi * 0.90), dark_tint, t_lo * 0.88);

	mediump float broad = v_noise_pack.x;
	mediump float dapple = (cam_d < 12.0) ? v_noise_pack.w : 0.5;
	mediump vec3 coat_col = base_coat * (0.88 + 0.24 * broad) * (0.92 + 0.16 * dapple) * (0.83 + 0.34 * det.r) * mix(0.82, 1.10, curv);

	mediump float inner_ear = smoothstep(0.60, 0.88, thin_sss) * (1.0 - smoothstep(0.14, 0.34, pig));
	mediump vec3 ear_skin = mix(vec3(0.56, 0.33, 0.25), vec3(0.64, 0.46, 0.39), is_white_ox);
	coat_col = mix(coat_col, ear_skin * (0.76 + 0.34 * det.r), inner_ear * 0.48);

	mediump float om_ndv = max(1.0 - ndv, 0.0);
	mediump float fur_fresnel = (om_ndv * om_ndv * om_ndv) * (0.65 + 0.35 * det.a) * (0.55 + 0.45 * curv);
	mediump vec3 sheen_col = mix(light_tint * 1.15, vec3(0.96, 0.93, 0.87), is_white_ox * 0.5);
	coat_col = mix(coat_col, sheen_col, fur_fresnel * 0.22);

	mediump float sweat_drive = smoothstep(0.20, 0.92, clamp(do_mo_hoi, 0.0, 1.2));
	mediump float sweat_zone = smoothstep(0.70, 1.24, rest_p.y) * smoothstep(0.58, -0.58, rest_p.z);
	mediump float sweat = clamp(sweat_zone * v_noise_pack.z * sweat_drive, 0.0, 1.0);
	coat_col *= (1.0 - sweat * 0.14);

	mediump vec3 alb = coat_col;
	mediump float rough = clamp(0.58 + 0.24 * det.g - 0.07 * (curv - 0.5) - sweat * 0.22, 0.34, 0.88);
	mediump float spec = 0.38 + 0.08 * curv + sweat * 0.16;
	mediump float sss = 0.22 + 0.50 * thin_sss;
	mediump vec3 back_col = vec3(0.78, 0.28, 0.12) * (0.08 + 0.58 * thin_sss);
	mediump float rim_a = 0.22 * (0.7 + 0.3 * det.a) * (1.0 - sweat * 0.35);

	vec3 mud_rp = vec3(UV.x * 0.68, UV2.x, UV2.y);
	mediump float m = 0.0;
	mediump float mud_wet = 0.0;
	if (do_bun > 0.001) {
		vec2 mud_res = tinh_bun_bo_mob(mud_rp, bun_cao, do_bun, normalize(obj_nor), v_noise_pack.y);
		m = mud_res.x;
		mud_wet = mud_res.y;
		if (m > 0.001) {
			m *= 1.0 - smoothstep(-0.70, -0.92, rest_p.z) * smoothstep(0.66, 0.88, rest_p.y);
		}
	}
	if (m > 0.004) {
		vec2 buv = vec2(mud_rp.z + mud_rp.x, mud_rp.y) * 1.85;
		mediump vec3 mud_wet_c = texture(tex_bun_alb, buv).rgb * vec3(0.45, 0.35, 0.23);
		mediump vec3 mud_c = mix(mud_wet_c * vec3(1.50, 1.44, 1.32), mud_wet_c, mud_wet);
		lowp vec4 b_nr = texture(tex_bun_nr, buv);
		mediump float mud_r = mix(clamp(b_nr.a * 0.78, 0.48, 0.72), clamp(b_nr.a * 0.40, 0.20, 0.38), mud_wet);
		alb = mix(alb, mud_c, clamp(m * 0.94, 0.0, 0.95));
		rough = mix(rough, mud_r, m * 0.88);
		spec = mix(spec, mix(0.26, 0.52, mud_wet), m);
		rim_a = mix(rim_a, 0.05, m);
		nor_map = mix(nor_map, vec3(b_nr.rg, 1.0), m * 0.50);
	}

	ALBEDO = alb;
	ROUGHNESS = clamp(rough, 0.04, 0.98);
	SPECULAR = clamp(spec, 0.0, 1.0);
	AO = ao;
	AO_LIGHT_AFFECT = 0.50;
	BACKLIGHT = max(back_col, vec3(0.48, 0.16, 0.065) * sss) * (1.0 - m);
	RIM = rim_a;
	RIM_TINT = 0.70;
	NORMAL_MAP = nor_map;
	NORMAL_MAP_DEPTH = nor_depth;
}
