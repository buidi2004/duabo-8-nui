// Shader 100% Opaque (không discard -> bật lại Hardware Early-Z & Vertex-Only Depth Prepass!)
// cho các bề mặt đặc của Bò (sừng/móng 1, mắt bò 2, thổ cẩm 5, đồng/dây 6) & Nài (da 10, áo 13, quần 14, khăn rằn 15, răng/lưỡi 16).
// Tương đương toán học 100% với nhan_vat.gdshader.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://thu_tuc/shaders/nhieu.gdshaderinc"

uniform int loai = 10;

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
		float sleeve_w = smoothstep(1.36, 1.24, UV2.x) * smoothstep(1.16, 1.24, UV2.x) * smoothstep(0.12, 0.24, abs(UV.x - 0.5));
		float cloth_m = clamp(hem_w + sleeve_w * 0.55, 0.0, 1.0);
		float wave = sin(TIME * (13.0 + 7.5 * wind_k) - UV2.y * 26.0 + UV2.x * 18.0)
				+ 0.45 * cos(TIME * (21.0 + 9.0 * wind_k) + UV.x * 19.0);
		VERTEX += NORMAL * ((wave * 0.0022 + 0.0014 * hem_w) * wind_k * cloth_m) + vec3(0.0, 0.0, 0.0032 * wind_k * hem_w);
	} else if (loai == 15 && nhip_tho > 0.05) {
		float wind_k = clamp(nhip_tho, 0.0, 1.4);
		float tail_m = smoothstep(1.32, 1.12, UV2.x) + smoothstep(0.11, 0.19, UV2.y);
		tail_m = clamp(tail_m, 0.0, 1.0);
		float ripple = sin(TIME * (18.0 + 8.0 * wind_k) - UV2.x * 32.0 + UV2.y * 22.0);
		VERTEX += NORMAL * (ripple * 0.0022 * wind_k * tail_m);
	}
}

vec2 tinh_bun(vec3 rp, float h_max, float muc, vec3 obj_n, float spatter_span_max) {
	if (muc <= 0.002 || h_max <= 0.001) return vec2(0.0);
	float m_in = clamp(muc, 0.0, 1.25);
	float m_norm = clamp(m_in, 0.0, 1.0);
	float wade_h = h_max * mix(0.24, 1.14, m_norm);
	float spatter_span = spatter_span_max * m_norm;
	if (rp.y > wade_h + spatter_span + 0.16) return vec2(0.0);

	float wade_str = smoothstep(0.0, 0.34, m_in) * mix(0.62, 1.0, m_norm);
	float wade = 0.0;
	if (rp.y < wade_h - 0.332) {
		wade = clamp(wade_str, 0.0, 1.0);
		if (wade >= 0.96) return vec2(wade, 1.0);
	} else if (rp.y <= wade_h + 0.220) {
		float n_lo = fbm3(rp * vec3(5.8, 5.4, 4.8)) - 0.5;
		float y_lo = rp.y + n_lo * 0.22;
		float w_raw;
		if (y_lo <= wade_h - 0.222) {
			w_raw = 1.0;
		} else if (y_lo >= wade_h + 0.110) {
			w_raw = 0.0;
		} else {
			float n_drip = fbm3(rp * vec3(16.0, 4.5, 15.0)) - 0.5;
			w_raw = smoothstep(wade_h + 0.048, wade_h - 0.16, y_lo + n_drip * 0.12);
		}
		wade = clamp(w_raw * wade_str, 0.0, 1.0);
		if (wade >= 0.96) return vec2(wade, 1.0);
	}

	float splash_str = smoothstep(0.18, 0.85, m_in);
	float spatter = 0.0;
	float droplets = 0.0;
	if (splash_str > 0.005) {
		float up_shield = 1.0 - smoothstep(0.32, 0.78, obj_n.y);
		if (up_shield > 0.001) {
			float under_boost = 1.0 + smoothstep(-0.08, -0.65, obj_n.y) * 0.34;
			float zone = smoothstep(wade_h + spatter_span, wade_h - 0.06, rp.y) * up_shield;
			if (zone > 0.005) {
				float breakup = noise3(rp * vec3(38.0, 36.0, 38.0) + vec3(4.2, 1.7, 6.3));
				float b_k = smoothstep(0.32, 0.68, breakup);
				if (b_k > 0.0001) {
					vec3 diag_p = vec3(rp.x, rp.y * 0.84 - rp.z * 0.54, rp.z * 0.84 + rp.y * 0.54);
					float streak = fbm3(diag_p * vec3(15.0, 13.5, 16.5) + vec3(2.1, 0.0, 1.3));
					spatter = smoothstep(0.49, 0.62, streak) * b_k * zone * splash_str * under_boost;
				}
			}
			if (max(wade, spatter) < 0.999) {
				float drop_zone = smoothstep(wade_h + spatter_span + 0.14, wade_h + 0.02, rp.y) * up_shield;
				if (drop_zone > 0.005) {
					float fine_sp = noise3(rp * vec3(56.0, 58.0, 52.0) + vec3(7.4, 3.1, 0.0));
					if (fine_sp > 0.214) {
						float clump_sp = noise3(rp * vec3(30.0, 32.0, 28.0) + vec3(1.7, 5.2, 3.8));
						droplets = smoothstep(0.56, 0.68, fine_sp * 0.56 + clump_sp * 0.44) * drop_zone * splash_str * under_boost;
					}
				}
			}
		}
	}

	float mask = clamp(max(wade, max(spatter, droplets)), 0.0, 1.0);
	float wet = clamp(smoothstep(wade_h + 0.24, wade_h - 0.02, rp.y) * 0.72 + 0.28 * m_norm, 0.22, 1.0);
	return vec2(mask, wet);
}

void fragment() {
	vec3 alb = vec3(0.5);
	float rough = 0.65;
	float metal = 0.0;
	float spec = 0.50;
	float ao = 1.0;
	float ao_affect = 0.56;
	float sss = 0.0;
	vec3 emit_col = vec3(0.0);
	float cc = 0.0;
	float cc_r = 0.20;
	float rim_a = 0.18;
	vec3 back_col = vec3(0.0);
	float mud_scale = 1.0;
	vec3 nor_map = vec3(0.5, 0.5, 1.0);
	float nor_depth = normal_strength;
	vec3 n_v = normalize(NORMAL);
	vec3 v_v = normalize(VIEW);
	float ndv = clamp(dot(n_v, v_v), 0.0, 1.0);

	if (loai == 1) {
		if (COLOR.a < 0.5) {
			vec3 h_alb = texture(tex_alb, UV).rgb;
			nor_map = texture(tex_nor, UV).rgb;
			nor_depth = 0.85;
			alb = h_alb;
			rough = mix(0.64, 0.22, smoothstep(0.18, 0.82, UV.y));
			spec = mix(0.42, 0.68, smoothstep(0.20, 0.85, UV.y));
			cc = smoothstep(0.45, 0.90, UV.y) * 0.25;
			cc_r = 0.22;
			mud_scale = 0.0;
			rim_a = 0.16;
		} else {
			nor_map = texture(tex_detail, UV * vec2(1.4, 1.0)).rgb;
			nor_depth = 0.72;
			float v_grain = noise3(rest_p * vec3(45.0, 14.0, 45.0));
			float coro = 1.0 - smoothstep(0.0, 0.22, UV.y);
			vec3 hoof_dark = vec3(0.068, 0.060, 0.054) * (0.84 + 0.32 * v_grain);
			vec3 hoof_coro = vec3(0.17, 0.145, 0.125);
			alb = mix(hoof_dark, hoof_coro, coro * 0.55);
			rough = mix(0.46, 0.22, smoothstep(0.15, 0.85, UV.y));
			spec = 0.58;
			cc = 0.42;
			cc_r = 0.16;
			mud_scale = 1.35;
		}
	} else if (loai == 2) {
		vec2 d = UV - vec2(0.5);
		float r = length(d);
		vec2 pd = abs(d) / vec2(0.168, 0.068);
		float pupil = 1.0 - smoothstep(0.82, 1.12, length(pd));
		float ang = atan(d.y, d.x);
		float iris_fib = 0.80 + 0.36 * sin(ang * 28.0 + r * 32.0) * (0.6 + 0.4 * cos(ang * 11.0));
		float limbal = smoothstep(0.27, 0.37, r);
		float ox_caustic = smoothstep(0.18, -0.32, obj_nor.y);
		vec3 iris_col = mix(vec3(0.145, 0.068, 0.022) * iris_fib + vec3(0.11, 0.055, 0.018) * ox_caustic, vec3(0.028, 0.015, 0.008), limbal * 0.82);
		float is_iris = 1.0 - smoothstep(0.34, 0.41, r);
		vec3 sclera = vec3(0.36, 0.30, 0.24) * (1.0 - smoothstep(0.36, 0.56, r) * 0.55);
		alb = mix(sclera, mix(iris_col, vec3(0.005, 0.004, 0.004), pupil), is_iris);
		rough = 0.025;
		spec = 0.94;
		cc = 1.0;
		cc_r = 0.015;
		mud_scale = 0.0;
		nor_depth = 0.0;
		rim_a = 0.04;
	} else if (loai == 5) {
		vec3 tex_c = texture(tex_alb, UV).rgb;
		nor_map = texture(tex_nor, UV).rgb;
		nor_depth = 0.90;
		float is_gold = smoothstep(0.30, 0.54, tex_c.g - tex_c.b * 0.5) * smoothstep(0.55, 0.80, tex_c.r);
		alb = tex_c;
		metal = is_gold * 0.78;
		rough = mix(0.80, 0.26, is_gold);
		spec = mix(0.34, 0.82, is_gold);
		rim_a = 0.20;
		mud_scale = 0.30;
	} else if (loai == 6) {
		if (COLOR.a > 0.5) {
			float pat = noise3(rest_p * 42.0);
			alb = COLOR.rgb * (0.86 + 0.22 * pat);
			metal = 0.92;
			rough = 0.24 + 0.14 * (1.0 - pat);
			spec = 0.86;
			nor_depth = 0.0;
			mud_scale = 0.18;
		} else {
			vec3 rope_t = texture(tex_alb, UV * vec2(1.0, 2.2)).rgb;
			nor_map = texture(tex_nor, UV * vec2(1.0, 2.2)).rgb;
			nor_depth = 1.05;
			float is_red_cord = step(0.35, COLOR.r) * step(COLOR.g, 0.20);
			vec3 jute_col = rope_t * COLOR.rgb * 1.45;
			vec3 red_col = COLOR.rgb * (0.68 + 0.48 * dot(rope_t, vec3(0.333)));
			alb = mix(jute_col, red_col, is_red_cord);
			rough = 0.92;
			spec = 0.22;
			rim_a = 0.14;
			mud_scale = 0.25;
		}
	} else if (loai == 10) {
		vec3 s_alb = texture(tex_alb, UV).rgb;
		nor_map = texture(tex_nor, UV).rgb;
		vec4 sm = texture(tex_detail, UV);
		float has_sm = step(0.05, sm.g) * step(sm.g, 0.95);
		float flush_m = sm.r * has_sm;
		float base_rough = mix(0.64, sm.g, has_sm);
		float wr_m = sm.b * has_sm;
		float sss_m = mix(0.50, sm.a, has_sm);

		float flush_k = flush_m * clamp(sac_mat_do, 0.0, 1.05);
		alb = mix(s_alb, s_alb * vec3(1.05, 0.94, 0.91), flush_k * 0.18);

		float wr_k = wr_m * clamp(bieu_cam_cang, 0.0, 1.10);
		ao = clamp(COLOR.r * (1.0 - wr_k * 0.16), 0.36, 1.0);
		vec2 wr_grad = vec2(dFdx(wr_m), dFdy(wr_m)) * clamp(bieu_cam_cang, 0.0, 1.05) * 4.2;
		nor_map.xy = clamp(nor_map.xy + clamp(wr_grad, vec2(-0.045), vec2(0.045)), vec2(0.08), vec2(0.92));
		nor_depth = 0.68 + 0.12 * wr_k;

		float is_nail = smoothstep(0.42, 0.30, base_rough);
		float effort_sweat = smoothstep(0.46, 0.92, clamp(sac_mat_do, 0.0, 1.05));
		float sweat_n = 0.0;
		float sweat_beads = 0.0;
		if (effort_sweat > 0.001) {
			sweat_n = smoothstep(0.48, 0.82, fbm3(rest_p * 11.0)) * effort_sweat;
			if (flush_m > 0.001) {
				sweat_beads = smoothstep(0.80, 0.92, noise3(rest_p * 74.0)) * flush_m * effort_sweat;
			}
		}
		rough = clamp(base_rough - sweat_n * 0.06 - sweat_beads * 0.10, mix(0.50, 0.22, is_nail), 0.74);
		spec = mix(0.28, 0.56, is_nail);
		cc = max(clamp(sweat_n * 0.06 + sweat_beads * 0.14, 0.0, 0.16), is_nail * 0.45);
		cc_r = mix(0.38, 0.16, is_nail);
		sss = 0.38 + 0.44 * sss_m;
		back_col = vec3(0.82, 0.26, 0.12) * (0.14 + 0.52 * sss_m);
		rim_a = 0.10;
	} else if (loai == 13) {
		nor_map = texture(tex_nor, UV).rgb;
		vec3 arm = texture(tex_detail, UV).rgb;
		ao = clamp(COLOR.r * arm.r, 0.24, 1.0);
		nor_depth = 1.15;
		float knit_u = sin(UV.x * 270.0) * 0.5 + 0.5;
		float knit_v = sin(UV.y * 320.0) * 0.5 + 0.5;
		float knit_weave = (knit_u * 0.55 + knit_v * 0.45) - 0.5;
		float sweat_lvl = clamp(do_mo_hoi * 0.52 + sac_mat_do * 0.32, 0.0, 1.0);
		float sweat_c = 0.0;
		if (sweat_lvl > 0.001) {
			float chest_back_z = smoothstep(1.00, 1.18, rest_p.y) * smoothstep(1.42, 1.24, rest_p.y);
			float sweat_n = fbm3(vec3(UV.x * 3.0, rest_p.y * 4.8, rest_p.z * 4.8) + vec3(1.3, 0.0, 0.7));
			sweat_c = smoothstep(0.48, 0.78, sweat_n) * (0.20 + 0.80 * chest_back_z) * sweat_lvl * 0.34;
		}
		float om_c = max(1.0 - ndv, 0.0);
		float cotton_fuzz = ((om_c > 1e-4) ? pow(om_c, 3.1) : 0.0) * (1.0 - sweat_c * 0.75);
		vec3 base_cotton = mau_long * 0.90 * (0.85 + 0.24 * arm.r + knit_weave * 0.045);
		// Sợi tơ cotton mép viền ăn theo màu áo thật (không bị ám đỏ trên áo xanh/nâu/trắng!)
		alb = base_cotton * (1.0 - sweat_c * 0.36) + (base_cotton * 0.24 + vec3(0.036, 0.034, 0.032)) * cotton_fuzz;
		rough = clamp(arm.g * 0.95 + 0.04 + knit_weave * 0.05 - sweat_c * 0.22, 0.56, 0.96);
		spec = mix(0.20, 0.28, sweat_c);
		rim_a = 0.22;
		mud_scale = 0.24;
	} else if (loai == 14) {
		nor_map = texture(tex_nor, UV).rgb;
		vec3 arm = texture(tex_detail, UV).rgb;
		ao = clamp(COLOR.r * arm.r, 0.24, 1.0);
		nor_depth = 1.18;
		float twill = sin((UV.x * 1.15 + UV.y * 0.85) * 290.0) * 0.5 + 0.5;
		float knee_wear = smoothstep(0.45, 0.58, rest_p.y) * smoothstep(0.75, 0.61, rest_p.y)
				* smoothstep(0.02, -0.08, rest_p.z);
		float cuff_damp = smoothstep(0.56, 0.43, rest_p.y) * clamp(do_bun, 0.0, 1.0);
		float om_p = 1.0 - ndv;
		float denim_fuzz = (om_p * om_p * om_p) * (1.0 - cuff_damp * 0.8);
		vec3 base_pants = vec3(0.050, 0.062, 0.090) * (0.82 + 0.32 * arm.r + (twill - 0.5) * 0.07);
		base_pants = mix(base_pants, base_pants * 1.24 + vec3(0.010, 0.012, 0.016), knee_wear * 0.34);
		alb = base_pants * (1.0 - cuff_damp * 0.34) + vec3(0.045, 0.052, 0.068) * denim_fuzz;
		rough = clamp(arm.g * 0.96 + (twill - 0.5) * 0.04 - cuff_damp * 0.24, 0.52, 0.97);
		spec = mix(0.20, 0.30, cuff_damp);
		rim_a = 0.18;
		mud_scale = 0.40;
	} else if (loai == 15) {
		ao = clamp(COLOR.r, 0.40, 1.0);
		float loom_u = sin(UV.x * 320.0);
		float loom_v = sin(UV.y * 320.0);
		float loom_grain = (loom_u * loom_v) * 0.032;
		float om_s = 1.0 - ndv;
		float scarf_fuzz = om_s * om_s * om_s;
		float neck_damp = smoothstep(1.30, 1.44, rest_p.y) * clamp(do_mo_hoi, 0.0, 1.0) * 0.25;
		alb = texture(tex_alb, UV).rgb * (1.0 + loom_grain) * (1.0 - neck_damp * 0.28) + vec3(0.055, 0.052, 0.048) * scarf_fuzz;
		nor_map = texture(tex_nor, UV).rgb;
		nor_depth = 1.02;
		rough = clamp(0.87 - neck_damp * 0.24 + loom_grain, 0.62, 0.96);
		spec = 0.24;
		back_col = alb * 0.26;
		rim_a = 0.24;
		mud_scale = 0.28;
	} else if (loai == 16) {
		float front_z = 1.0 - smoothstep(-0.140, -0.092, rest_p.z);
		if (COLOR.a < 0.25) {
			float not_sky_facing = 1.0 - smoothstep(0.04, 0.40, obj_nor.y);
			float front_facing = smoothstep(-0.22, -0.72, obj_nor.z) * not_sky_facing;
			float tooth_sep = 0.84 + 0.16 * smoothstep(0.0, 0.26, abs(sin(UV.x * 84.0)));
			alb = vec3(0.74, 0.65, 0.52) * tooth_sep * (0.36 + 0.64 * front_z) * (0.32 + 0.68 * front_facing);
			ao = mix(0.06, 0.78, front_z * front_facing);
			ao_affect = mix(0.98, 0.42, front_z * front_facing);
			rough = mix(0.96, 0.48, front_facing);
			spec = mix(0.0, 0.18, front_facing);
			cc = 0.0;
			sss = 0.12;
			emit_col = alb * vec3(0.095, 0.075, 0.055) * front_z * front_facing;
		} else if (COLOR.a < 0.75) {
			alb = vec3(0.44, 0.135, 0.130) * (0.32 + 0.68 * front_z);
			ao = mix(0.08, 0.40, front_z);
			ao_affect = 0.94;
			rough = 0.72;
			spec = 0.04;
			cc = 0.0;
			sss = 0.24;
			emit_col = alb * vec3(0.085, 0.036, 0.032) * front_z;
		} else {
			alb = vec3(0.038, 0.011, 0.013);
			ao = 0.04;
			ao_affect = 0.95;
			rough = 0.96;
			spec = 0.02;
			cc = 0.0;
			sss = 0.0;
		}
		mud_scale = 0.0;
		nor_depth = 0.0;
		rim_a = 0.0;
	}

	vec3 mud_rp = (loai >= 10) ? vec3(UV.x * 1.28, UV2.x, UV2.y) : vec3(UV.x * 0.68, UV2.x, UV2.y);
	float m = 0.0;
	float mud_wet = 0.0;
	if (loai >= 13 && loai <= 15) {
		float cloth_splash = smoothstep(0.22, 0.85, do_bun);
		float specks = 0.0;
		float cuff_mud = 0.0;
		if (cloth_splash > 0.001) {
			if (loai == 14) {
				float h_shorts = smoothstep(0.84, 0.42, rest_p.y);
				float h_cuff = smoothstep(0.475, 0.415, rest_p.y);
				if (h_shorts > 0.001) {
					float fine_c = noise3(mud_rp * vec3(92.0, 108.0, 92.0) + vec3(3.7, 1.9, 5.1)) * 0.56
							+ noise3(mud_rp * vec3(172.0, 196.0, 172.0) + vec3(8.1, 2.3, 1.4)) * 0.44;
					if (fine_c > 0.58) {
						float cluster_c = smoothstep(0.32, 0.68, noise3(mud_rp * vec3(24.0, 26.0, 24.0) + vec3(5.3, 1.2, 7.6)));
						specks = smoothstep(0.58, 0.75, fine_c) * (0.28 + 0.72 * cluster_c) * h_shorts * cloth_splash * 0.86;
					}
				}
				if (h_cuff > 0.001) {
					float cuff_n = noise3(mud_rp * vec3(42.0, 48.0, 42.0) + vec3(1.5, 4.1, 2.8));
					cuff_mud = h_cuff * smoothstep(0.38, 0.68, cuff_n) * cloth_splash * 0.78;
				}
			} else if (loai == 13) {
				float h_shirt = smoothstep(1.08, 0.84, rest_p.y);
				if (h_shirt > 0.001) {
					float fine_c = noise3(mud_rp * vec3(92.0, 108.0, 92.0) + vec3(3.7, 1.9, 5.1)) * 0.56
							+ noise3(mud_rp * vec3(172.0, 196.0, 172.0) + vec3(8.1, 2.3, 1.4)) * 0.44;
					if (fine_c > 0.61) {
						float cluster_c = smoothstep(0.32, 0.68, noise3(mud_rp * vec3(24.0, 26.0, 24.0) + vec3(5.3, 1.2, 7.6)));
						float back_bias = 0.62 + 0.38 * smoothstep(-0.14, 0.22, rest_p.z);
						specks = smoothstep(0.61, 0.77, fine_c) * (0.22 + 0.78 * cluster_c) * h_shirt * back_bias * cloth_splash * 0.84;
					}
				}
			} else {
				float h_scarf = smoothstep(1.23, 1.14, rest_p.y);
				if (h_scarf > 0.001) {
					float fine_c = noise3(mud_rp * vec3(92.0, 108.0, 92.0) + vec3(3.7, 1.9, 5.1)) * 0.56
							+ noise3(mud_rp * vec3(172.0, 196.0, 172.0) + vec3(8.1, 2.3, 1.4)) * 0.44;
					specks = smoothstep(0.63, 0.78, fine_c) * h_scarf * cloth_splash * 0.36;
				}
			}
		}
		m = clamp(max(specks, cuff_mud), 0.0, 0.88);
		float base_cloth_wet = (loai == 13) ? 0.56 : 0.30;
		mud_wet = mix(base_cloth_wet, 0.82, clamp(cuff_mud * 1.15, 0.0, 1.0));
	} else if (do_bun * mud_scale > 0.001) {
		float eff_bun_h = (loai >= 10) ? min(bun_cao, 0.15) : bun_cao;
		float spatter_span_max = (loai >= 10) ? 0.42 : 0.60;
		vec2 mud_res = tinh_bun(mud_rp, eff_bun_h, do_bun * mud_scale, normalize(obj_nor), spatter_span_max);
		m = mud_res.x;
		mud_wet = mud_res.y;
		if (loai == 10 && m > 0.002) {
			float ankle_n = (noise3(mud_rp * vec3(13.0, 11.0, 13.0) + vec3(1.4, 0.8, 3.2)) - 0.5) * 0.085;
			float calf_hi = smoothstep(0.09, 0.24, rest_p.y + ankle_n);
			if (calf_hi > 0.001) {
				float fine_skin_sp = noise3(mud_rp * vec3(82.0, 96.0, 82.0) + vec3(2.9, 1.3, 4.7)) * 0.56
						+ noise3(mud_rp * vec3(148.0, 168.0, 148.0) + vec3(7.1, 5.4, 2.2)) * 0.44;
				float calf_spray = smoothstep(0.56, 0.78, fine_skin_sp) * 0.72;
				m *= mix(1.0, calf_spray, calf_hi);
			}
		}
	}
	if (m > 0.002) {
		vec2 buv = vec2(mud_rp.z + mud_rp.x, mud_rp.y) * 1.85;
		vec3 mud_wet_c = texture(tex_bun_alb, buv).rgb * ((loai >= 10) ? vec3(0.36, 0.28, 0.19) : vec3(0.45, 0.35, 0.23));
		vec3 mud_dry_c = mud_wet_c * vec3(1.50, 1.44, 1.32);
		vec3 mud_c = mix(mud_dry_c, mud_wet_c, mud_wet);
		vec4 b_nr = texture(tex_bun_nr, buv);
		float r_wet = (loai >= 10) ? clamp(b_nr.a * 0.54, 0.34, 0.52) : clamp(b_nr.a * 0.44, 0.24, 0.42);
		float r_dry = (loai >= 10) ? clamp(b_nr.a * 0.84, 0.58, 0.80) : clamp(b_nr.a * 0.78, 0.48, 0.72);
		float mud_r = mix(r_dry, r_wet, mud_wet);

		float wet_rim = smoothstep(0.01, 0.22, m) * (1.0 - smoothstep(0.28, 0.62, m)) * (0.45 + 0.55 * mud_wet);
		alb *= (1.0 - wet_rim * 0.30);
		alb = mix(alb, mud_c, clamp(m * ((loai >= 10) ? 0.88 : 0.94), 0.0, 0.95));
		rough = mix(rough, mud_r, m * 0.86);
		spec = mix(spec, mix(0.24, (loai >= 10) ? 0.34 : 0.44, mud_wet), m);
		cc = max(cc, m * mix(0.08, (loai >= 10) ? 0.22 : 0.48, mud_wet) * step(0.15, mud_scale));
		cc_r = mix(cc_r, mix(0.38, (loai >= 10) ? 0.28 : 0.18, mud_wet), m);
		sss *= (1.0 - m);
		metal *= (1.0 - m);
		rim_a = mix(rim_a, 0.05, m);
		nor_map = mix(nor_map, vec3(b_nr.rg, 1.0), m * 0.52);
		nor_depth = mix(nor_depth, 0.84, m * 0.46);
	}

	ALBEDO = alb;
	EMISSION = emit_col;
	ROUGHNESS = clamp(rough, 0.025, 0.98);
	METALLIC = metal;
	SPECULAR = clamp(spec, 0.0, 1.0);
	CLEARCOAT = clamp(cc, 0.0, 1.0);
	CLEARCOAT_ROUGHNESS = clamp(cc_r, 0.015, 0.55);
	AO = ao;
	AO_LIGHT_AFFECT = ao_affect;
	BACKLIGHT = max(back_col, vec3(0.48, 0.16, 0.065) * sss) * (1.0 - m);
	RIM = rim_a;
	RIM_TINT = 0.70;
	if (nor_depth > 0.001) {
		NORMAL_MAP = nor_map;
		NORMAL_MAP_DEPTH = nor_depth;
	}
}
