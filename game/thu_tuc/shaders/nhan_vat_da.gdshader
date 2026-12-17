// Shader chuyên biệt 100% Opaque cho Da Nài Bò (surface 0 = 87k tam giác, loai == 10):
// Tách khỏi mega-shader 11 nhánh -> KHÔNG EMISSION, KHÔNG METALLIC, KHÔNG nhánh quần áo/bò, giảm mạnh VGPR & bỏ aniso trên normal/mud-nr!
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://thu_tuc/shaders/nhieu.gdshaderinc"

uniform sampler2D tex_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D tex_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_detail : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D tex_bun_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D tex_bun_nr : filter_linear_mipmap, repeat_enable, hint_default_white;

uniform float bun_cao = 0.48;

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
}

vec2 tinh_bun_da(vec3 rp, float h_max, float muc, vec3 obj_n) {
	if (muc <= 0.002 || h_max <= 0.001) return vec2(0.0);
	float m_in = clamp(muc, 0.0, 1.25);
	float m_norm = clamp(m_in, 0.0, 1.0);
	float wade_h = h_max * mix(0.24, 1.14, m_norm);
	float spatter_span = 0.42 * m_norm;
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
	vec3 s_alb = texture(tex_alb, UV).rgb;
	vec3 nor_map = texture(tex_nor, UV).rgb;
	vec4 sm = texture(tex_detail, UV);
	float has_sm = step(0.05, sm.g) * step(sm.g, 0.95);
	float flush_m = sm.r * has_sm;
	float base_rough = mix(0.64, sm.g, has_sm);
	float wr_m = sm.b * has_sm;
	float sss_m = mix(0.50, sm.a, has_sm);

	float flush_k = flush_m * clamp(sac_mat_do, 0.0, 1.05);
	vec3 alb = mix(s_alb, s_alb * vec3(1.05, 0.94, 0.91), flush_k * 0.18);

	float wr_k = wr_m * clamp(bieu_cam_cang, 0.0, 1.10);
	float ao = clamp(COLOR.r * (1.0 - wr_k * 0.14), 0.38, 1.0);
	vec2 wr_grad = vec2(dFdx(wr_m), dFdy(wr_m)) * clamp(bieu_cam_cang, 0.0, 1.05) * 4.2;
	// Vi cấu trúc lỗ chân lông & vân da cận cảnh (<8.5m) -> mặt, cổ, cánh tay, bắp chân thật như da người chứ không trơn như sáp!
	float cam_d = -VERTEX.z;
	float pore_w = smoothstep(8.5, 2.2, cam_d) * (1.0 - smoothstep(0.42, 0.30, base_rough));
	vec2 pore_off = vec2(0.0);
	if (pore_w > 0.01) {
		float p1 = noise3(rest_p * 118.0) - 0.5;
		float p2 = noise3(rest_p * 215.0 + vec3(3.1, 1.7, 5.4)) - 0.5;
		pore_off = vec2(p1 * 0.65 + p2 * 0.35, (p2 - p1) * 0.55) * (0.026 * pore_w);
	}
	nor_map.xy = clamp(nor_map.xy + clamp(wr_grad, vec2(-0.045), vec2(0.045)) + pore_off, vec2(0.08), vec2(0.92));
	float nor_depth = 0.72 + 0.12 * wr_k;

	float is_nail = smoothstep(0.42, 0.30, base_rough);
	float effort_sweat = smoothstep(0.42, 0.92, clamp(sac_mat_do, 0.0, 1.05));
	float sweat_n = 0.0;
	float sweat_beads = 0.0;
	if (effort_sweat > 0.001) {
		sweat_n = smoothstep(0.46, 0.80, fbm3(rest_p * 11.0)) * effort_sweat;
		if (flush_m > 0.001) {
			sweat_beads = smoothstep(0.78, 0.92, noise3(rest_p * 74.0)) * flush_m * effort_sweat;
		}
	}
	float rough = clamp(base_rough - sweat_n * 0.05 - sweat_beads * 0.08, mix(0.50, 0.22, is_nail), 0.74);
	float spec = mix(0.32, 0.56, is_nail);
	// Lớp dầu ẩm sinh học tự nhiên + giọt mồ hôi thật qua Clearcoat 2 thùy (không làm bóng nhựa vùng khuếch tán!)
	float sebum_cc = 0.10 + 0.08 * flush_m;
	float cc = max(clamp(sebum_cc + sweat_n * 0.14 + sweat_beads * 0.26, 0.0, 0.44), is_nail * 0.52);
	float cc_r = mix(mix(0.38, 0.18, clamp(sweat_n * 0.6 + sweat_beads, 0.0, 1.0)), 0.15, is_nail);
	float sss = 0.38 + 0.46 * sss_m;
	vec3 back_col = vec3(0.84, 0.28, 0.13) * (0.14 + 0.50 * sss_m);
	float rim_a = 0.11;

	vec3 mud_rp = vec3(UV.x * 1.28, UV2.x, UV2.y);
	float m = 0.0;
	float mud_wet = 0.0;
	if (do_bun > 0.001) {
		vec2 mud_res = tinh_bun_da(mud_rp, min(bun_cao, 0.15), do_bun, normalize(obj_nor));
		m = mud_res.x;
		mud_wet = mud_res.y;
		if (m > 0.002) {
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
		vec3 mud_wet_c = texture(tex_bun_alb, buv).rgb * vec3(0.36, 0.28, 0.19);
		vec3 mud_dry_c = mud_wet_c * vec3(1.50, 1.44, 1.32);
		vec3 mud_c = mix(mud_dry_c, mud_wet_c, mud_wet);
		vec4 b_nr = texture(tex_bun_nr, buv);
		float r_wet = clamp(b_nr.a * 0.54, 0.34, 0.52);
		float r_dry = clamp(b_nr.a * 0.84, 0.58, 0.80);
		float mud_r = mix(r_dry, r_wet, mud_wet);

		float wet_rim = smoothstep(0.01, 0.22, m) * (1.0 - smoothstep(0.28, 0.62, m)) * (0.45 + 0.55 * mud_wet);
		alb *= (1.0 - wet_rim * 0.30);
		alb = mix(alb, mud_c, clamp(m * 0.88, 0.0, 0.95));
		rough = mix(rough, mud_r, m * 0.86);
		spec = mix(spec, mix(0.24, 0.34, mud_wet), m);
		cc = max(cc, m * mix(0.08, 0.22, mud_wet));
		cc_r = mix(cc_r, mix(0.38, 0.28, mud_wet), m);
		sss *= (1.0 - m);
		rim_a = mix(rim_a, 0.05, m);
		nor_map = mix(nor_map, vec3(b_nr.rg, 1.0), m * 0.52);
		nor_depth = mix(nor_depth, 0.84, m * 0.46);
	}

	ALBEDO = alb;
	ROUGHNESS = clamp(rough, 0.06, 0.98);
	SPECULAR = clamp(spec, 0.0, 1.0);
	CLEARCOAT = clamp(cc, 0.0, 0.65);
	CLEARCOAT_ROUGHNESS = clamp(cc_r, 0.12, 0.48);
	AO = ao;
	AO_LIGHT_AFFECT = 0.44;
	// Tán xạ dưới da thực (Screen-Space SSS) từ mặt nạ độ dày da_nai_sacmat.png -> tai, mũi, má, bàn tay ấm sắc máu thật!
	SSS_STRENGTH = clamp((0.36 + 0.54 * sss_m) * (1.0 - m) * (1.0 - is_nail), 0.0, 0.90);
	SSS_TRANSMITTANCE_COLOR = vec4(0.88, 0.28, 0.14, 1.0);
	SSS_TRANSMITTANCE_DEPTH = 0.22;
	SSS_TRANSMITTANCE_BOOST = 0.34;
	BACKLIGHT = max(back_col, vec3(0.48, 0.16, 0.065) * sss) * (1.0 - m);
	RIM = rim_a;
	RIM_TINT = 0.65;
	NORMAL_MAP = nor_map;
	NORMAL_MAP_DEPTH = nor_depth;
}
