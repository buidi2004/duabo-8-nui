// Shader PBR chuyên sâu cho Bò Đua Bảy Núi (Bos indicus) & Nài Bò (MakeHuman CC0):
// - Lông bò ngắn định hướng (anisotropic sheen, micro-fur normal, SDF AO, ear/dewlap warm SSS, mồ hôi)
// - Sừng keratin vòng tăng trưởng + móng chẻ ướt + mắt đồng tử ngang + mõm hạt Voronoi ướt
// - Da người MakeHuman châu Á rám nắng (pore normal, hemoglobin SSS, mồ hôi, AO)
// - Áo vải cotton, quần denim xắn gối, khăn rằn Nam Bộ dệt thoi sắc nét, thổ cẩm lễ hội Khmer, đồng lục lạc
// - Bùn ướt Poly Haven bám tự nhiên (lớp lội bùn chân/bụng + vệt văng kéo hướng chạy, KHÔNG đốm tròn giả!)
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://thu_tuc/shaders/nhieu.gdshaderinc"

// loai:
//   0 = lông bò | 1 = sừng & móng | 2 = mắt bò | 3 = mõm bò | 4 = chùm đuôi | 5 = thổ cẩm lễ | 6 = đồng & dây mũi
//  10 = da nài  | 11 = mắt người  | 12 = tóc/mày/mi | 13 = áo đội suit06 | 14 = quần xắn suit06 | 15 = khăn rằn | 16 = răng & lưỡi
uniform int loai = 0;

uniform sampler2D tex_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D tex_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_detail : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D tex_bun_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D tex_bun_nr : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;

uniform float bun_cao = 0.44;
uniform float normal_strength = 1.0;
uniform float alpha_cut = 0.0;
uniform vec3 mau_bun : source_color = vec3(0.155, 0.112, 0.074);

instance uniform vec3 mau_long : source_color = vec3(0.72, 0.49, 0.27);
instance uniform float do_bun = 1.0;
instance uniform float do_mo_hoi = 0.25;
instance uniform float nhip_tho = 0.0;
instance uniform float sac_mat_do = 0.28;
instance uniform float bieu_cam_cang = 0.35;

varying vec3 rest_p;
varying vec3 obj_nor;
varying float v_broad;

void vertex() {
	// UV2 = (rest_y, rest_z), rest_x ước lượng từ UV để không trượt bùn khi skinning
	rest_p = vec3(UV.x * 0.35, UV2.x, UV2.y);
	obj_nor = NORMAL;
	// Loang sắc lông vĩ mô (bước sóng ~42cm) tính MỘT LẦN ở vertex (30k đỉnh dày gấp 10x bước sóng -> bỏ fbm3 mỗi pixel!)
	v_broad = (loai == 0) ? fbm3(rest_p * 2.4) : 0.5;
	// Phập phồng lồng ngực & mạn sườn theo nhịp thở thực trên GPU (thân bò loai == 0)
	if (loai == 0 && abs(nhip_tho) > 0.0001) {
		float rib_z = smoothstep(-0.36, -0.10, UV2.y) * smoothstep(0.34, 0.08, UV2.y);
		float rib_y = smoothstep(0.68, 0.88, UV2.x) * smoothstep(1.22, 1.02, UV2.x);
		VERTEX += NORMAL * (nhip_tho * 0.0085 * rib_z * rib_y);
	} else if (loai == 13 && nhip_tho > 0.05) {
		// Sóng vải khí động trên gấu áo (y < 1.08m) & viền tay áo thun cotton khi nài phi 10m/s (hơi đẩy dương ngoài cạp quần -> 0 xuyên quần!)
		float wind_k = clamp(nhip_tho, 0.0, 1.4);
		float hem_w = smoothstep(1.10, 0.90, UV2.x);
		float sleeve_w = smoothstep(1.36, 1.24, UV2.x) * smoothstep(1.16, 1.24, UV2.x) * smoothstep(0.12, 0.24, abs(UV.x - 0.5));
		float cloth_m = clamp(hem_w + sleeve_w * 0.55, 0.0, 1.0);
		float wave = sin(TIME * (13.0 + 7.5 * wind_k) - UV2.y * 26.0 + UV2.x * 18.0)
				+ 0.45 * cos(TIME * (21.0 + 9.0 * wind_k) + UV.x * 19.0);
		VERTEX += NORMAL * ((wave * 0.0022 + 0.0014 * hem_w) * wind_k * cloth_m) + vec3(0.0, 0.0, 0.0032 * wind_k * hem_w);
	} else if (loai == 15 && nhip_tho > 0.05) {
		// Rung mép vải khí động tần số cao CHỈ trên phần vạt/đuôi tự do (ghim tuyệt đối vòng cổ & băng trán -> 0 xuyên áo!)
		float wind_k = clamp(nhip_tho, 0.0, 1.4);
		float tail_m = smoothstep(1.32, 1.12, UV2.x) + smoothstep(0.11, 0.19, UV2.y);
		tail_m = clamp(tail_m, 0.0, 1.0);
		float ripple = sin(TIME * (18.0 + 8.0 * wind_k) - UV2.x * 32.0 + UV2.y * 22.0);
		VERTEX += NORMAL * (ripple * 0.0022 * wind_k * tail_m);
	}
}

// Bùn vật lý 2 tầng (bùn lội ướt bóng phía dưới + vệt bắn se ẩm định hướng phía trên, liên tục 0->1 không nhảy bậc & bảo vệ mặt/lưng!):
// Trả về vec2(do_phu_bun, do_uot_bun). Cắt nhánh sớm tiết kiệm ~70% ALU ở vùng sạch!
vec2 tinh_bun(vec3 rp, float h_max, float muc, vec3 obj_n, float spatter_span_max) {
	if (muc <= 0.002 || h_max <= 0.001) return vec2(0.0);
	float m_in = clamp(muc, 0.0, 1.25);
	float m_norm = clamp(m_in, 0.0, 1.0);
	float wade_h = h_max * mix(0.24, 1.14, m_norm);
	float spatter_span = spatter_span_max * m_norm;
	if (rp.y > wade_h + spatter_span + 0.16) return vec2(0.0);

	// 1) Lớp bùn lội ngập chân/móng/cổ chân (mượt liên tục từ muc = 0 -> 1, biên cao lượn hữu cơ không tạo vòng cắt cứng!)
	float wade_str = smoothstep(0.0, 0.34, m_in) * mix(0.62, 1.0, m_norm);
	float wade = 0.0;
	if (rp.y <= wade_h + 0.26) {
		float n_lo = fbm3(rp * vec3(5.8, 5.4, 4.8)) - 0.5;
		float n_drip = fbm3(rp * vec3(16.0, 4.5, 15.0)) - 0.5;
		float w_raw = smoothstep(wade_h + 0.048, wade_h - 0.16, rp.y + n_lo * 0.22 + n_drip * 0.12);
		wade = clamp(w_raw * wade_str, 0.0, 1.0);
		if (wade >= 0.96) {
			return vec2(wade, 1.0);
		}
	}

	// 2) Vệt bùn văng xiên hướng lên-sau & hạt giọt li ti (KHÔNG kéo sọc ngang kiểu vằn hổ, KHÔNG bắn lên lưng/mặt!)
	float splash_str = smoothstep(0.18, 0.85, m_in);
	float spatter = 0.0;
	float droplets = 0.0;
	if (splash_str > 0.005) {
		float up_shield = 1.0 - smoothstep(0.32, 0.78, obj_n.y);
		float under_boost = 1.0 + smoothstep(-0.08, -0.65, obj_n.y) * 0.34;
		// Xoay chéo tọa độ theo quỹ đạo văng lên-sau của móng bò + phá vỡ thành cụm giọt lỏng hữu cơ
		vec3 diag_p = vec3(rp.x, rp.y * 0.84 - rp.z * 0.54, rp.z * 0.84 + rp.y * 0.54);
		float zone = smoothstep(wade_h + spatter_span, wade_h - 0.06, rp.y) * up_shield;
		if (zone > 0.005) {
			float streak = fbm3(diag_p * vec3(15.0, 13.5, 16.5) + vec3(2.1, 0.0, 1.3));
			float breakup = noise3(rp * vec3(38.0, 36.0, 38.0) + vec3(4.2, 1.7, 6.3));
			spatter = smoothstep(0.49, 0.62, streak) * smoothstep(0.32, 0.68, breakup) * zone * splash_str * under_boost;
		}
		float drop_zone = smoothstep(wade_h + spatter_span + 0.14, wade_h + 0.02, rp.y) * up_shield;
		if (drop_zone > 0.005) {
			float fine_sp = noise3(rp * vec3(56.0, 58.0, 52.0) + vec3(7.4, 3.1, 0.0));
			float clump_sp = noise3(rp * vec3(30.0, 32.0, 28.0) + vec3(1.7, 5.2, 3.8));
			droplets = smoothstep(0.56, 0.68, fine_sp * 0.56 + clump_sp * 0.44) * drop_zone * splash_str * under_boost;
		}
	}

	float mask = clamp(max(wade, max(spatter, droplets)), 0.0, 1.0);
	// Độ ẩm bùn: bóng ướt sẫm ở vùng lội thấp -> se ẩm/hơi khô hơn ở các vệt bùn bắn cao!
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

	if (loai == 0) {
		// ================= BÒ ĐUA BẢY NÚI v3: LÔNG NGẮN 2 TẦNG (MACRO CỤM + MICRO SỢI) + SẮC TỐ ZEBU + VELVET SHEEN =================
		ao = clamp(COLOR.r, 0.26, 1.0);
		float pig = clamp(COLOR.g, 0.0, 1.0);
		float thin_sss = clamp(COLOR.b, 0.0, 1.0);
		float curv = clamp(COLOR.a, 0.0, 1.0);

		// 2 tầng UV lông: tầng trung (2.3x) hiện rõ cụm lông & thớ da + tầng vi sợi (8.2x) cực nét khi soi cận (<12m); tự giản lược khi xa để tăng FPS GTX 1650!
		float cam_d = -VERTEX.z;
		float micro_w = smoothstep(13.0, 6.5, cam_d);
		vec2 fuv_macro = UV * 2.35;
		vec4 det_m = texture(tex_detail, fuv_macro);
		vec4 det = det_m;
		vec3 n_m = texture(tex_nor, fuv_macro).rgb * 2.0 - 1.0;
		vec3 n_mix = n_m;
		if (micro_w > 0.01) {
			vec2 fuv_micro = UV * 8.2;
			vec4 det_f = texture(tex_detail, fuv_micro);
			det = mix(det_m, det_f, 0.56 * micro_w);
			vec3 n_f = texture(tex_nor, fuv_micro).rgb * 2.0 - 1.0;
			n_mix = normalize(vec3(n_m.xy * mix(1.0, 0.58, micro_w) + n_f.xy * (0.65 * micro_w), max(n_m.z, 0.35)));
		}
		nor_map = n_mix * 0.5 + 0.5;
		nor_depth = 0.82;

		// Phổ sắc tố sinh học giàu chiều sâu cho CẢ bò vàng/nâu đỏ Bảy Núi lẫn bò trắng/xám Khmer!
		float coat_luma = dot(mau_long, vec3(0.299, 0.587, 0.114));
		float is_white_ox = smoothstep(0.52, 0.74, coat_luma);
		// Đậm hóa sắc ấm trung tính của bò vàng (khử vẻ cam-đào nhợt của đất sét!)
		vec3 rich_mid = mix(mau_long * vec3(0.92, 0.84, 0.74), mau_long, is_white_ox);
		vec3 light_tint = mix(rich_mid * vec3(1.36, 1.32, 1.24), vec3(0.94, 0.90, 0.83), 0.34);
		vec3 dark_brown = rich_mid * vec3(0.38, 0.25, 0.16);
		vec3 dark_slate = rich_mid * vec3(0.42, 0.42, 0.43);
		vec3 dark_tint = mix(dark_brown, dark_slate, is_white_ox);

		float t_hi = clamp((0.46 - pig) / 0.44, 0.0, 1.0);
		float t_lo = clamp((pig - 0.46) / 0.52, 0.0, 1.0);
		vec3 base_coat = mix(rich_mid, light_tint, t_hi * 0.90);
		base_coat = mix(base_coat, dark_tint, pow(t_lo, 0.95) * 0.88);

		// Loang sắc lông tự nhiên 2 tầng + vi sợi lông rõ + tương phản gờ/rãnh cơ hài hòa
		float broad = v_broad;
		float dapple = (cam_d < 15.0) ? noise3(rest_p * 7.8 + vec3(4.1, 1.3, 2.7)) : 0.5;
		float coat_var = (0.88 + 0.24 * broad) * (0.92 + 0.16 * dapple) * (0.83 + 0.34 * det.r);
		float cavity = mix(0.84, 1.09, curv);
		vec3 coat_col = base_coat * coat_var * cavity * (0.88 + 0.16 * det.b);

		// Lòng tai hữu cơ (hòa sắc hồng ấm dịu vào hốc sụn tai, giữ rõ vi sợi & gờ sụn, HẾT trơn như sáp!)
		float inner_ear = smoothstep(0.60, 0.88, thin_sss) * (1.0 - smoothstep(0.14, 0.34, pig));
		vec3 ear_skin = mix(vec3(0.56, 0.33, 0.25), vec3(0.64, 0.46, 0.39), is_white_ox);
		coat_col = mix(coat_col, ear_skin * (0.76 + 0.34 * det.r) * (0.82 + 0.30 * curv), inner_ear * 0.48);

		// Ánh lụa lông ngắn dị hướng (Kajiya-Kay-inspired tangential sheen theo hướng sợi lông BINORMAL!)
		float hair_t = abs(dot(normalize(BINORMAL), v_v));
		float aniso_band = sqrt(max(1.0 - hair_t * hair_t, 0.0));
		float fur_fresnel = pow(1.0 - ndv, 2.8) * (0.55 + 0.45 * aniso_band) * (0.65 + 0.35 * det.a) * (0.52 + 0.48 * curv);
		vec3 sheen_col = mix(light_tint * 1.15, vec3(0.96, 0.93, 0.87), is_white_ox * 0.5);
		coat_col = mix(coat_col, sheen_col, fur_fresnel * 0.22);

		// Mồ hôi vận động tích tụ theo gắng sức (cắt nhánh fbm3 khi đứng yên hoặc ngoài vùng thân!)
		float sweat_drive = smoothstep(0.20, 0.92, clamp(do_mo_hoi, 0.0, 1.2));
		float sweat_zone = smoothstep(0.70, 1.24, rest_p.y) * smoothstep(0.58, -0.58, rest_p.z);
		float sweat = 0.0;
		if (sweat_drive > 0.001 && sweat_zone > 0.001) {
			float sweat_pat = smoothstep(0.34, 0.74, fbm3(rest_p * 5.6 + vec3(1.2, 0.4, 2.5)));
			sweat = clamp(sweat_zone * sweat_pat * sweat_drive, 0.0, 1.0);
		}
		coat_col *= (1.0 - sweat * 0.14);

		alb = coat_col;
		rough = clamp(0.58 + 0.24 * det.g - 0.06 * (curv - 0.5) + 0.06 * (1.0 - broad) - sweat * 0.18, 0.40, 0.88);
		spec = 0.38 + 0.06 * curv + sweat * 0.10;
		cc = sweat * (0.22 + 0.12 * curv);
		cc_r = mix(0.46, 0.28, sweat);
		sss = 0.24 + 0.48 * thin_sss;
		back_col = vec3(0.76, 0.28, 0.12) * (0.08 + 0.55 * thin_sss);
		rim_a = 0.24 * (0.7 + 0.3 * det.a) * (1.0 - sweat * 0.35);

	} else if (loai == 1) {
		// ================= SỪNG KERATIN HỮU CƠ & MÓNG CHẺ ĐÔI DỌC THỚ =================
		if (COLOR.a < 0.5) {
			vec3 h_alb = texture(tex_alb, UV).rgb;
			nor_map = texture(tex_nor, UV).rgb;
			nor_depth = 0.85;
			alb = h_alb;
			// Gốc sừng sần lì -> ngọn sừng đen bóng mịn
			rough = mix(0.64, 0.22, smoothstep(0.18, 0.82, UV.y));
			spec = mix(0.42, 0.68, smoothstep(0.20, 0.85, UV.y));
			cc = smoothstep(0.45, 0.90, UV.y) * 0.25;
			cc_r = 0.22;
			mud_scale = 0.0;
			rim_a = 0.16;
		} else {
			// Móng chẻ dùng tex_detail (bo_mong_nor.png dọc thớ — KHÔNG dùng vòng sừng ngang!)
			nor_map = texture(tex_detail, UV * vec2(1.4, 1.0)).rgb;
			nor_depth = 0.72;
			float v_grain = noise3(rest_p * vec3(45.0, 14.0, 45.0));
			float coro = 1.0 - smoothstep(0.0, 0.22, UV.y); // viền vành móng hơi sáng màu sừng non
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
		// ================= MẮT BÒ ƯỚT CÓ THẦN THÁI & ĐỒNG TỬ NGANG LOÀI NHAI LẠI =================
		vec2 d = UV - vec2(0.5);
		float r = length(d);
		// Đồng tử hình chữ nhật bo ngang (ruminant horizontal pupil)
		vec2 pd = abs(d) / vec2(0.168, 0.068);
		float pupil = 1.0 - smoothstep(0.82, 1.12, length(pd));
		// Mống mắt nâu hổ phách đậm có sợi tia + viền tối limbal ring
		float ang = atan(d.y, d.x);
		float iris_fib = 0.80 + 0.36 * sin(ang * 28.0 + r * 32.0) * (0.6 + 0.4 * cos(ang * 11.0));
		float limbal = smoothstep(0.27, 0.37, r);
		vec3 iris_col = mix(vec3(0.145, 0.068, 0.022) * iris_fib, vec3(0.028, 0.015, 0.008), limbal * 0.82);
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

	} else if (loai == 3) {
		// ================= MÕM BÒ ƯỚT HẠT MỀM LIỀN MẠCH LÔNG-DA (NÂU THAN ẨM TỰ NHIÊN, HẾT ÁNH XANH!) =================
		ao = clamp(COLOR.r, 0.08, 1.0);
		float not_nostril = clamp(COLOR.g, 0.0, 1.0);
		float skin_mask = clamp(COLOR.a, 0.0, 1.0);
		nor_map = texture(tex_nor, UV * 1.35).rgb;
		nor_depth = 0.48 * skin_mask * not_nostril;
		float m_var = fbm3(rest_p * 16.0);
		float coat_luma = dot(mau_long, vec3(0.299, 0.587, 0.114));
		float is_white_ox = smoothstep(0.52, 0.74, coat_luma);
		vec3 nose_leather = mix(vec3(0.044, 0.030, 0.025), vec3(0.030, 0.027, 0.026), is_white_ox);
		nose_leather *= (0.82 + 0.32 * m_var);
		vec3 rich_mid = mix(mau_long * vec3(0.92, 0.84, 0.74), mau_long, is_white_ox);
		vec3 halo_fur = rich_mid * (0.94 + 0.14 * m_var);
		if (skin_mask < 0.08) discard;
		float edge_blend = smoothstep(0.08, 0.52, skin_mask);
		vec3 muz_col = mix(halo_fur, nose_leather, edge_blend);
		alb = mix(vec3(0.008, 0.006, 0.005), muz_col, smoothstep(0.14, 0.62, not_nostril));
		rough = mix(0.66, 0.32 + 0.11 * m_var, edge_blend) * mix(1.4, 1.0, not_nostril);
		rough = clamp(rough, 0.30, 0.86);
		spec = mix(0.38, 0.44, edge_blend * not_nostril);
		cc = 0.32 * edge_blend * smoothstep(0.35, 0.78, not_nostril);
		cc_r = 0.22;
		sss = 0.22 * skin_mask;
		mud_scale = 0.08;
		rim_a = 0.10;

	} else if (loai == 4) {
		// ================= CHÙM LÔNG ĐUÔI 28 THẺ SỢI MỀM BẮT NẮNG =================
		float edge = abs(UV.x - 0.5) * 2.0;
		float strands = 0.5 + 0.5 * sin(UV.x * 68.0 + noise2(UV * 18.0) * 4.2);
		float tip_fade = smoothstep(1.0, 0.76, UV.y);
		float alpha = (1.0 - smoothstep(0.36, 0.96, edge)) * mix(0.95, strands, smoothstep(0.32, 0.92, UV.y)) * tip_fade;
		if (alpha < 0.24) discard;
		// Sắc lông đuôi đen ánh nâu espresso có sợi bắt sáng tự nhiên (không cục đen chết!)
		alb = vec3(0.036, 0.026, 0.020) * (0.68 + 0.55 * strands) * COLOR.r;
		rough = 0.56;
		spec = 0.34;
		rim_a = 0.22;
		nor_depth = 0.0;
		mud_scale = 0.78;

	} else if (loai == 5) {
		// ================= THỔ CẨM LỄ HỘI SENE DOLTA KHMER (ĐỎ SON + CHỈ VÀNG KIM KHÔNG BỊ ÁM MÀU BÒ!) =================
		vec3 tex_c = texture(tex_alb, UV).rgb;
		nor_map = texture(tex_nor, UV).rgb;
		nor_depth = 0.90;
		// Nhận diện chỉ vàng kim trên nền gấm đỏ son / xanh ngọc để bật ánh kim loại rực dưới nắng!
		float is_gold = smoothstep(0.30, 0.54, tex_c.g - tex_c.b * 0.5) * smoothstep(0.55, 0.80, tex_c.r);
		alb = tex_c;
		metal = is_gold * 0.78;
		rough = mix(0.80, 0.26, is_gold);
		spec = mix(0.34, 0.82, is_gold);
		rim_a = 0.20;
		mud_scale = 0.30;

	} else if (loai == 6) {
		// ================= 3 LỤC LẠC ĐỒNG GÒ & DÂY CƯƠNG / DÂY MŨI THỪNG ĐAY BỆN XOẮN =================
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
			// Phân biệt dây mũi đỏ sẫm Khmer (COLOR.r > 0.35 & g < 0.20) vs dây thừng đay tự nhiên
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
		// ================= DA NGƯỜI 2048px (BIỂU BÌ MỊN LÌ + SSS DA THẬT sss_mode_skin + SẮC MẶT & NẾP NHĂN ĐỘNG) =================
		vec3 s_alb = texture(tex_alb, UV).rgb;
		nor_map = texture(tex_nor, UV).rgb;
		vec4 sm = texture(tex_detail, UV); // R=vùng sắc mặt đỏ mượt, G=nhám dầu vùng da (0.54..0.72), B=nếp nhăn động, A=SSS tai/mũi/má
		float has_sm = step(0.05, sm.g) * step(sm.g, 0.95);
		float flush_m = sm.r * has_sm;
		float base_rough = mix(0.64, sm.g, has_sm);
		float wr_m = sm.b * has_sm;
		float sss_m = mix(0.50, sm.a, has_sm);

		// 1) Sắc mặt động điện ảnh mượt sạch (gò má, vành tai, mũi ấm hồng tự nhiên khi gắng sức — KHÔNG sáp cam!)
		float flush_k = flush_m * clamp(sac_mat_do, 0.0, 1.05);
		alb = mix(s_alb, s_alb * vec3(1.05, 0.94, 0.91), flush_k * 0.18);

		// 2) Rãnh biểu cảm động mảnh tinh tế (thuần AO & vi dốc normal, KHÔNG làm sạm bẩn màu da má!)
		float wr_k = wr_m * clamp(bieu_cam_cang, 0.0, 1.10);
		ao = clamp(COLOR.r * (1.0 - wr_k * 0.16), 0.36, 1.0);
		vec2 wr_grad = vec2(dFdx(wr_m), dFdy(wr_m)) * clamp(bieu_cam_cang, 0.0, 1.05) * 4.2;
		nor_map.xy = clamp(nor_map.xy + clamp(wr_grad, vec2(-0.045), vec2(0.045)), vec2(0.08), vec2(0.92));
		nor_depth = 0.68 + 0.12 * wr_k;

		// 3) Biểu bì người thật mịn lì (0.50..0.74), riêng móng tay & móng chân giữ độ bóng sừng keratin tự nhiên (0.24..0.30)!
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
		// Tán xạ dưới bề mặt (SSS + warm backlight) êm mượt không lỗi sọc trên mọi GPU Vulkan!
		sss = 0.38 + 0.44 * sss_m;
		back_col = vec3(0.82, 0.26, 0.12) * (0.14 + 0.52 * sss_m);
		rim_a = 0.10;

	} else if (loai == 11) {
		// ================= MẮT NGƯỜI LỚP TRONG 1024px (CỦNG MẠC ẤM + MỐNG MẮT NÂU HỔ PHÁCH KHÚC XẠ CÓ HỒN + BÓNG MÍ) =================
		vec4 ec = texture(tex_alb, UV);
		if (ec.a < 0.25) discard;
		float luma_e = dot(ec.rgb, vec3(0.30, 0.59, 0.11));
		// Nhận diện vùng mống mắt (tối hơn tròng trắng & sáng hơn đồng tử đen) để bật ánh khúc xạ hổ phách ấm ở bán cầu dưới mống mắt!
		float is_iris = smoothstep(0.06, 0.16, luma_e) * (1.0 - smoothstep(0.46, 0.62, luma_e));
		float lower_caustic = smoothstep(0.18, -0.35, obj_nor.y) * smoothstep(-0.40, -0.82, obj_nor.z);
		vec3 eye_col = ec.rgb * vec3(0.98, 0.95, 0.92);
		eye_col += vec3(0.18, 0.095, 0.030) * is_iris * (0.28 + 0.72 * lower_caustic);
		// Bóng mí trên mềm tạo chiều sâu hốc mắt (giữ sáng sắc nét cho nửa dưới mống mắt & tròng trắng!)
		float upper_lid_occ = smoothstep(0.08, 0.54, obj_nor.y);
		float corner_occ = smoothstep(0.48, 0.85, abs(obj_nor.x));
		float eye_ao = (1.0 - upper_lid_occ * 0.38) * (1.0 - corner_occ * 0.22);
		alb = eye_col * eye_ao;
		rough = 0.14;
		spec = 0.52;
		cc = 0.35;
		cc_r = 0.08;
		sss = 0.24;
		mud_scale = 0.0;
		nor_depth = 0.0;
		rim_a = 0.03;

	} else if (loai == 12) {
		// ================= TÓC NAM TỈA TẦNG 2048px (ÁNH LỤA SỢI TÓC CHÂU Á TỰ NHIÊN DƯỚI NẮNG CHIỀU!) =================
		vec4 hc = texture(tex_alb, UV);
		if (hc.a < max(alpha_cut, 0.24)) discard;
		float strand_var = 0.82 + 0.34 * noise2(UV * vec2(72.0, 18.0));
		// Ánh lụa tóc nâu đen ấm chạy ngang vòm đầu (Kajiya-Kay-like grazing band — không còn khối đen chết!)
		float hair_band = pow(clamp(1.0 - abs(obj_nor.y - 0.55) * 1.6, 0.0, 1.0), 2.5) * (0.45 + 0.55 * (1.0 - ndv));
		alb = hc.rgb * strand_var + vec3(0.048, 0.034, 0.024) * hair_band;
		rough = 0.52;
		spec = 0.32;
		rim_a = 0.20;
		mud_scale = 0.0;
		nor_depth = 0.0;

	} else if (loai == 13) {
		// ================= ÁO ĐỘI SUIT06 (VẢI THUN COTTON DỆT KIM, LÔNG VẢI GRAZING & VỆT MỒ HÔI GIẢI PHẪU) =================
		nor_map = texture(tex_nor, UV).rgb;
		vec3 arm = texture(tex_detail, UV).rgb;
		ao = clamp(COLOR.r * arm.r, 0.24, 1.0);
		nor_depth = 1.15;
		// Sợi dệt kim cotton vi mô (knit rib + cross yarn) tạo độ sần vải thật khi quay cận cảnh
		float knit_u = sin(UV.x * 270.0) * 0.5 + 0.5;
		float knit_v = sin(UV.y * 320.0) * 0.5 + 0.5;
		float knit_weave = (knit_u * 0.55 + knit_v * 0.45) - 0.5;
		// Vệt mồ hôi tự nhiên mượt đẳng hướng (0 vệt sọc ngang giả!) — bỏ qua fbm3 khi chưa đổ mồ hôi!
		float sweat_lvl = clamp(do_mo_hoi * 0.52 + sac_mat_do * 0.32, 0.0, 1.0);
		float sweat_c = 0.0;
		if (sweat_lvl > 0.001) {
			float chest_back_z = smoothstep(1.00, 1.18, rest_p.y) * smoothstep(1.42, 1.24, rest_p.y);
			float sweat_n = fbm3(vec3(UV.x * 3.0, rest_p.y * 4.8, rest_p.z * 4.8) + vec3(1.3, 0.0, 0.7));
			sweat_c = smoothstep(0.48, 0.78, sweat_n) * (0.20 + 0.80 * chest_back_z) * sweat_lvl * 0.34;
		}
		// Tơ lông vải cotton nhung nhẹ ở góc nhìn lướt (tái dùng ndv đã chuẩn hóa!)
		float cotton_fuzz = pow(1.0 - ndv, 3.1) * (1.0 - sweat_c * 0.75);
		vec3 base_cotton = mau_long * 0.90 * (0.85 + 0.24 * arm.r + knit_weave * 0.045);
		alb = base_cotton * (1.0 - sweat_c * 0.36) + vec3(0.095, 0.036, 0.032) * cotton_fuzz;
		rough = clamp(arm.g * 0.95 + 0.04 + knit_weave * 0.05 - sweat_c * 0.22, 0.56, 0.96);
		spec = mix(0.20, 0.28, sweat_c);
		rim_a = 0.22;
		mud_scale = 0.24;

	} else if (loai == 14) {
		// ================= QUẦN XẮN GỐI SUIT06 (VẢI TWILL CHÉO NÔNG DÂN, SỜN GỐI MƯỢT & THẤM BÙN MAO DẪN GẤU QUẦN) =================
		nor_map = texture(tex_nor, UV).rgb;
		vec3 arm = texture(tex_detail, UV).rgb;
		ao = clamp(COLOR.r * arm.r, 0.24, 1.0);
		nor_depth = 1.18;
		// Vân chéo vải kaki/denim thô (diagonal twill) + độ sờn gối mượt tự nhiên (KHÔNG đốm loang rằn ri!)
		float twill = sin((UV.x * 1.15 + UV.y * 0.85) * 290.0) * 0.5 + 0.5;
		float knee_wear = smoothstep(0.45, 0.58, rest_p.y) * smoothstep(0.75, 0.61, rest_p.y)
				* smoothstep(0.02, -0.08, rest_p.z);
		// Nước ruộng thấm mao dẫn dâng lên 6-9cm trên vành gấu quần xắn -> sẫm màu & ẩm nhẹ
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
		// ================= KHĂN RẰN NAM BỘ DỆT THOI THỦ CÔNG (VÂN SỢI ĐAN + TƠ VẢI GRAZING + ẨM MỒ HÔI CỔ) =================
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
		rim_a = 0.24;
		mud_scale = 0.28;

	} else if (loai == 16) {
		// ================= RĂNG NGÀ TỰ NHIÊN, LƯỠI ẨM & VÒM KHOANG MIỆNG KÍN NƯỚC (SỬA ĐÚNG CHIỀU smoothstep -> RĂNG RÕ SẮC NÉT!) =================
		// rest_p.z: -0.138 (răng cửa trước) -> -0.092 (răng hàm sâu bên trong): edge0 < edge1 chuẩn GLSL!
		float front_z = 1.0 - smoothstep(-0.140, -0.092, rest_p.z);
		if (COLOR.a < 0.25) {
			// Men răng ngà ấm tự nhiên, TRIỆT TIÊU 100% ánh xanh trời & độ bóng kim loại trên mặt nhai hàm dưới (obj_nor.y > 0)!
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
			// Lưỡi đỏ hồng ấm mịn sâu dưới sàn miệng (KHÔNG bóng gương bầu trời xanh!)
			alb = vec3(0.44, 0.135, 0.130) * (0.32 + 0.68 * front_z);
			ao = mix(0.08, 0.40, front_z);
			ao_affect = 0.94;
			rough = 0.72;
			spec = 0.04;
			cc = 0.0;
			sss = 0.24;
			emit_col = alb * vec3(0.085, 0.036, 0.032) * front_z;
		} else {
			// Tường vòm khoang miệng tối sâu kín nước (chặn 100% lọt nền trời qua miệng mở!)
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

	// ================= PHỦ BÙN PHÙ SA 2 TẦNG (BÙN LỘI ƯỚT BÓNG PHÍA DƯỚI -> VẾT BẮN SE ẨM PHÍA TRÊN) =================
	// Giữ tọa độ đẳng hướng quanh ống chân/thân cho cả người (loai >= 10) lẫn bò (loai < 10); bỏ tinh_bun thừa trên vải (loai 13..15) & lọc sớm theo chiều cao!
	vec3 mud_rp = (loai >= 10) ? vec3(UV.x * 1.28, UV2.x, UV2.y) : vec3(UV.x * 0.68, UV2.x, UV2.y);
	float m = 0.0;
	float mud_wet = 0.0;
	if (loai >= 13 && loai <= 15) {
		// Quần đùi xắn (loai 14) & gấu áo thun (loai 13): lọc sớm theo chiều cao trước khi gọi 3D noise -> bỏ qua ~75% pixel áo/khăn!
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
					float cluster_c = smoothstep(0.32, 0.68, noise3(mud_rp * vec3(24.0, 26.0, 24.0) + vec3(5.3, 1.2, 7.6)));
					float micro_specks = smoothstep(0.58, 0.75, fine_c) * (0.28 + 0.72 * cluster_c);
					specks = micro_specks * h_shorts * cloth_splash * 0.86;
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
					float cluster_c = smoothstep(0.32, 0.68, noise3(mud_rp * vec3(24.0, 26.0, 24.0) + vec3(5.3, 1.2, 7.6)));
					float back_bias = 0.62 + 0.38 * smoothstep(-0.14, 0.22, rest_p.z);
					specks = smoothstep(0.61, 0.77, fine_c) * (0.22 + 0.78 * cluster_c) * h_shirt * back_bias * cloth_splash * 0.84;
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
		if (loai == 0 && m > 0.001) {
			// Giữ sạch má, hàm dưới & phần cổ trên của bò phía trước vòng cổ thổ cẩm (chỉ bám bùn chân trước & ức dưới!)
			float head_neck_shield = 1.0 - smoothstep(-0.70, -0.92, rest_p.z) * smoothstep(0.66, 0.88, rest_p.y);
			m *= head_neck_shield;
		} else if (loai == 10 && m > 0.002) {
			// Bàn chân & mắt cá (y < 0.15m) giữ lớp bùn mềm tự nhiên; chỉ tính 2x noise3 hạt văng khi calf_hi > 0!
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
		vec3 b_raw = texture(tex_bun_alb, buv).rgb;
		float has_tex = step(0.01, b_raw.r + b_raw.g + b_raw.b);
		// Tông bùn phù sa 2 tầng ấm tự nhiên (nâu đất sô-cô-la ẩm, KHÔNG đen kịt như mực và nổi rõ hạt đất trên quần tối!)
		vec3 mud_wet_c = (has_tex > 0.5)
				? (b_raw * ((loai >= 10) ? vec3(0.36, 0.28, 0.19) : vec3(0.45, 0.35, 0.23)))
				: (mau_bun * vec3(0.76, 0.64, 0.48) * (0.82 + 0.36 * fbm3(mud_rp * 11.0)));
		vec3 mud_dry_c = mud_wet_c * vec3(1.50, 1.44, 1.32);
		vec3 mud_c = mix(mud_dry_c, mud_wet_c, mud_wet);
		vec4 b_nr = texture(tex_bun_nr, buv);
		float r_wet = (loai >= 10)
				? mix(0.42, clamp(b_nr.a * 0.54, 0.34, 0.52), has_tex)
				: mix(0.28, clamp(b_nr.a * 0.44, 0.24, 0.42), has_tex);
		float r_dry = (loai >= 10)
				? mix(0.68, clamp(b_nr.a * 0.84, 0.58, 0.80), has_tex)
				: mix(0.56, clamp(b_nr.a * 0.78, 0.48, 0.72), has_tex);
		float mud_r = mix(r_dry, r_wet, mud_wet);

		// Viền ẩm mao dẫn tối màu quanh mép bùn ướt giúp bùn bám liền da, vải & lông bò tự nhiên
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
		if (has_tex > 0.5) {
			nor_map = mix(nor_map, vec3(b_nr.rg, 1.0), m * 0.52);
			nor_depth = mix(nor_depth, 0.84, m * 0.46);
		}
	}

	ALBEDO = alb;
	EMISSION = emit_col;
	// Gộp ánh bóng ướt/mồ hôi/móng vào thùy GGX chính -> bỏ pass Clearcoat kép trên toàn bộ 17 surface bò & nài!
	ROUGHNESS = clamp(mix(rough, min(rough, cc_r), cc * 0.52), 0.025, 0.98);
	METALLIC = metal;
	SPECULAR = clamp(spec + cc * 0.18, 0.0, 1.0);
	AO = ao;
	AO_LIGHT_AFFECT = ao_affect;
	// Pre-Integrated Skin Wrap Shading qua BACKLIGHT (thay Screen-Space SSS blur nặng trên GTX 1650 -> da ửng đỏ tự nhiên dưới nắng chiều mà tiết kiệm pass SSS!)
	BACKLIGHT = max(back_col, vec3(0.48, 0.16, 0.065) * sss) * (1.0 - m);
	RIM = rim_a;
	RIM_TINT = 0.70;
	if (nor_depth > 0.001) {
		NORMAL_MAP = nor_map;
		NORMAL_MAP_DEPTH = nor_depth;
	}
}
