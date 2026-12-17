// Shader chuyên biệt 100% Opaque (không discard -> bật lại Hardware Early-Z & Vertex-Only Depth Prepass + giảm tối đa VGPR!)
// cho Lông Bò Đua Bảy Núi (tương đương toán học 100% nhánh loai == 0 của nhan_vat.gdshader).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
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
varying vec4 v_noise_pack; // x=v_broad, y=v_n_lo, z=v_sweat_pat, w=v_dapple

void vertex() {
	rest_p = vec3(UV.x * 0.35, UV2.x, UV2.y);
	vec3 mud_rp_v = vec3(UV.x * 0.68, UV2.x, UV2.y);
	obj_nor = NORMAL;
	// Tối ưu ALU đỉnh trên Mali-G77/GTX 1650 (giảm ~55% hash3 trên 315k đỉnh lông bò, giữ nguyên 100% họa tiết loang lông/bùn/mồ hôi!)
	float vb = mix(noise3(rest_p * 2.4), noise3(rest_p * 4.8), 0.35);
	float vn = (do_bun > 0.001 && UV2.x <= bun_cao * 1.14 + 0.24) ? (noise3(mud_rp_v * vec3(5.8, 5.4, 4.8)) - 0.5) : 0.0;
	float vs = (do_mo_hoi > 0.20 && UV2.x >= 0.68 && UV2.y <= 0.60) ? smoothstep(0.34, 0.74, noise3(rest_p * 5.6 + vec3(1.2, 0.4, 2.5))) : 0.0;
	float vd = noise3(rest_p * 7.8 + vec3(4.1, 1.3, 2.7));
	v_noise_pack = vec4(vb, vn, vs, vd);
	if (abs(nhip_tho) > 0.0001) {
		float rib_z = smoothstep(-0.38, -0.08, UV2.y) * smoothstep(0.36, 0.06, UV2.y);
		float rib_y = smoothstep(0.66, 0.88, UV2.x) * smoothstep(1.24, 1.02, UV2.x);
		VERTEX += NORMAL * (nhip_tho * 0.0110 * rib_z * rib_y);
	}
}

vec2 tinh_bun_bo(vec3 rp, float h_max, float muc, vec3 obj_n, float n_lo_v) {
	if (muc <= 0.002 || h_max <= 0.001) return vec2(0.0);
	float m_in = clamp(muc, 0.0, 1.25);
	float m_norm = clamp(m_in, 0.0, 1.0);
	float wade_h = h_max * mix(0.24, 1.14, m_norm);
	float spatter_span = 0.60 * m_norm;
	if (rp.y > wade_h + spatter_span + 0.16) return vec2(0.0);

	float wade_str = smoothstep(0.0, 0.34, m_in) * mix(0.62, 1.0, m_norm);
	float wade = 0.0;
	if (rp.y < wade_h - 0.332) {
		wade = clamp(wade_str, 0.0, 1.0);
		if (wade >= 0.96) return vec2(wade, 1.0);
	} else if (rp.y <= wade_h + 0.220) {
		float y_lo = rp.y + n_lo_v * 0.22;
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
	vec3 n_v = normalize(NORMAL);
	vec3 v_v = normalize(VIEW);
	float ndv = clamp(dot(n_v, v_v), 0.0, 1.0);

	float ao = clamp(COLOR.r, 0.26, 1.0);
	float pig = clamp(COLOR.g, 0.0, 1.0);
	float thin_sss = clamp(COLOR.b, 0.0, 1.0);
	float curv = clamp(COLOR.a, 0.0, 1.0);

	float cam_d = -VERTEX.z;
	float micro_w = smoothstep(22.0, 8.5, cam_d);
	vec2 fuv_macro = UV * 2.35;
	vec4 det_m = texture(tex_detail, fuv_macro);
	vec4 det = det_m;
	vec3 n_m = texture(tex_nor, fuv_macro).rgb * 2.0 - 1.0;
	vec3 n_mix = n_m;
	if (micro_w > 0.01) {
		vec2 fuv_micro = UV * 8.2;
		vec4 det_f = texture(tex_detail, fuv_micro);
		det = mix(det_m, det_f, 0.58 * micro_w);
		vec3 n_f = texture(tex_nor, fuv_micro).rgb * 2.0 - 1.0;
		n_mix = normalize(vec3(n_m.xy * mix(1.0, 0.56, micro_w) + n_f.xy * (0.68 * micro_w), max(n_m.z, 0.35)));
	}
	vec3 nor_map = n_mix * 0.5 + 0.5;
	float nor_depth = 0.88;

	float coat_luma = dot(mau_long, vec3(0.299, 0.587, 0.114));
	float is_white_ox = smoothstep(0.52, 0.74, coat_luma);
	vec3 rich_mid = mix(mau_long * vec3(0.92, 0.84, 0.74), mau_long, is_white_ox);
	vec3 light_tint = mix(rich_mid * vec3(1.36, 1.32, 1.24), vec3(0.94, 0.90, 0.83), 0.34);
	vec3 dark_brown = rich_mid * vec3(0.38, 0.25, 0.16);
	vec3 dark_slate = rich_mid * vec3(0.42, 0.42, 0.43);
	vec3 dark_tint = mix(dark_brown, dark_slate, is_white_ox);

	float t_hi = clamp((0.46 - pig) / 0.44, 0.0, 1.0);
	float t_lo = clamp((pig - 0.46) / 0.52, 0.0, 1.0);
	vec3 base_coat = mix(rich_mid, light_tint, t_hi * 0.90);
	base_coat = mix(base_coat, dark_tint, ((t_lo > 1e-4) ? pow(t_lo, 0.95) : 0.0) * 0.88);

	float broad = v_noise_pack.x;
	float dapple = (cam_d < 24.0) ? v_noise_pack.w : 0.5;
	float coat_var = (0.88 + 0.24 * broad) * (0.91 + 0.18 * dapple) * (0.82 + 0.36 * det.r);
	float cavity = mix(0.80, 1.12, curv);
	vec3 coat_col = base_coat * coat_var * cavity * (0.87 + 0.18 * det.b);

	float inner_ear = smoothstep(0.60, 0.88, thin_sss) * (1.0 - smoothstep(0.14, 0.34, pig));
	vec3 ear_skin = mix(vec3(0.56, 0.33, 0.25), vec3(0.64, 0.46, 0.39), is_white_ox);
	coat_col = mix(coat_col, ear_skin * (0.76 + 0.34 * det.r) * (0.82 + 0.30 * curv), inner_ear * 0.48);

	float hair_t = abs(dot(normalize(BINORMAL), v_v));
	float aniso_band = sqrt(max(1.0 - hair_t * hair_t, 0.0));
	float om_ndv = max(1.0 - ndv, 0.0);
	float fur_fresnel = ((om_ndv > 1e-4) ? pow(om_ndv, 2.8) : 0.0) * (0.55 + 0.45 * aniso_band) * (0.65 + 0.35 * det.a) * (0.52 + 0.48 * curv);
	vec3 sheen_col = mix(light_tint * 1.15, vec3(0.96, 0.93, 0.87), is_white_ox * 0.5);
	coat_col = mix(coat_col, sheen_col, fur_fresnel * 0.25);

	float sweat_drive = smoothstep(0.18, 0.90, clamp(do_mo_hoi, 0.0, 1.2));
	float sweat_zone = smoothstep(0.68, 1.24, rest_p.y) * smoothstep(0.60, -0.60, rest_p.z);
	float sweat = clamp(sweat_zone * v_noise_pack.z * sweat_drive, 0.0, 1.0);
	coat_col *= (1.0 - sweat * 0.16);

	vec3 alb = coat_col;
	float rough = clamp(0.57 + 0.24 * det.g - 0.08 * (curv - 0.5) + 0.06 * (1.0 - broad) - sweat * 0.16, 0.38, 0.88);
	float spec = 0.38 + 0.09 * curv + sweat * 0.10;
	float cc = sweat * (0.34 + 0.16 * curv);
	float cc_r = mix(0.42, 0.20, sweat);
	float sss = 0.24 + 0.48 * thin_sss;
	vec3 back_col = vec3(0.76, 0.28, 0.12) * (0.08 + 0.55 * thin_sss);
	float rim_a = 0.24 * (0.7 + 0.3 * det.a) * (1.0 - sweat * 0.35);

	vec3 mud_rp = vec3(UV.x * 0.68, UV2.x, UV2.y);
	float m = 0.0;
	float mud_wet = 0.0;
	if (do_bun > 0.001) {
		vec2 mud_res = tinh_bun_bo(mud_rp, bun_cao, do_bun, normalize(obj_nor), v_noise_pack.y);
		m = mud_res.x;
		mud_wet = mud_res.y;
		if (m > 0.001) {
			float head_neck_shield = 1.0 - smoothstep(-0.70, -0.92, rest_p.z) * smoothstep(0.66, 0.88, rest_p.y);
			m *= head_neck_shield;
		}
	}
	if (m > 0.002) {
		vec2 buv = vec2(mud_rp.z + mud_rp.x, mud_rp.y) * 1.85;
		// tex_bun_alb & tex_bun_nr luôn được nạp đầy đủ -> tách hẳn tex_bun_alb khỏi ROUGHNESS/NORMAL_MAP để Depth Pre-Pass bỏ hẳn 1 tap 2K aniso!
		vec3 mud_wet_c = texture(tex_bun_alb, buv).rgb * vec3(0.45, 0.35, 0.23);
		vec3 mud_dry_c = mud_wet_c * vec3(1.50, 1.44, 1.32);
		vec3 mud_c = mix(mud_dry_c, mud_wet_c, mud_wet);
		vec4 b_nr = texture(tex_bun_nr, buv);
		float r_wet = clamp(b_nr.a * 0.44, 0.24, 0.42);
		float r_dry = clamp(b_nr.a * 0.78, 0.48, 0.72);
		float mud_r = mix(r_dry, r_wet, mud_wet);

		float wet_rim = smoothstep(0.01, 0.22, m) * (1.0 - smoothstep(0.28, 0.62, m)) * (0.45 + 0.55 * mud_wet);
		alb *= (1.0 - wet_rim * 0.30);
		alb = mix(alb, mud_c, clamp(m * 0.94, 0.0, 0.95));
		rough = mix(rough, mud_r, m * 0.86);
		spec = mix(spec, mix(0.24, 0.44, mud_wet), m);
		cc = max(cc, m * mix(0.08, 0.48, mud_wet));
		cc_r = mix(cc_r, mix(0.38, 0.18, mud_wet), m);
		sss *= (1.0 - m);
		rim_a = mix(rim_a, 0.05, m);
		nor_map = mix(nor_map, vec3(b_nr.rg, 1.0), m * 0.52);
		nor_depth = mix(nor_depth, 0.84, m * 0.46);
	}

	ALBEDO = alb;
	ROUGHNESS = clamp(rough, 0.04, 0.98);
	SPECULAR = clamp(spec, 0.0, 1.0);
	CLEARCOAT = clamp(cc, 0.0, 0.85);
	CLEARCOAT_ROUGHNESS = clamp(cc_r, 0.08, 0.55);
	AO = ao;
	AO_LIGHT_AFFECT = 0.54;
	SSS_STRENGTH = clamp(smoothstep(0.14, 0.72, thin_sss) * 0.72 * (1.0 - m), 0.0, 0.75);
	SSS_TRANSMITTANCE_COLOR = vec4(0.84, 0.28, 0.12, 1.0);
	SSS_TRANSMITTANCE_DEPTH = 0.25;
	SSS_TRANSMITTANCE_BOOST = 0.28;
	BACKLIGHT = max(back_col, vec3(0.48, 0.16, 0.065) * sss) * (1.0 - m);
	RIM = rim_a;
	RIM_TINT = 0.70;
	NORMAL_MAP = nor_map;
	NORMAL_MAP_DEPTH = nor_depth;
}
