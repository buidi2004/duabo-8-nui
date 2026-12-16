// Thân cây thốt nốt cổ thụ, cây làng u cục & cây khô mục sâu Bảy Núi:
// - Biến dạng cong chữ S & u sần gốc riêng biệt từng cá thể theo toạ độ thế giới (không 2 cây nào thẳng đơ hay giống hệt nhau!).
// - Vỏ gỗ già nứt sâu, mảng mục đen thâm rữa theo thớ dọc, hốc mục sâu (COLOR.r thấp), rêu ẩm bám gốc & lưng cành, địa y xám cũ kỹ.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float tan_la = 0.0;
uniform float vong_thot_not = 1.0;
uniform float la_phu_kien = 0.0;
uniform sampler2D tex_vo_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_vo_nor : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_vo_rgh : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_nhieu : filter_linear_mipmap, repeat_enable;

varying vec3 lp;
varying vec3 wn;
varying float v_seed;

void vertex() {
	vec2 wbase = MODEL_MATRIX[3].xz;
	float s1 = fract(sin(dot(wbase, vec2(12.9898, 78.233))) * 43758.5453);
	float s2 = fract(sin(dot(wbase, vec2(39.346, 11.135))) * 24634.6345);
	v_seed = s1;

	// Biến dạng riêng từng cá thể cho thốt nốt (vong_thot_not > 0.5): cong chữ S mềm mại + phình gốc rễ u cục + gồ u dọc thân!
	if (vong_thot_not > 0.5) {
		float t_h = clamp(VERTEX.y / 12.0, 0.0, 1.4);
		float ang_b = s1 * 6.2831853;
		vec2 dir_b = vec2(cos(ang_b), sin(ang_b));
		vec2 perp_b = vec2(-dir_b.y, dir_b.x);
		float amp = mix(0.45, 1.85, s2);
		float s_wave = sin(t_h * 3.1415926) * (s1 - 0.5) * 0.85;
		vec2 bend_xz = dir_b * (t_h * t_h * amp) + perp_b * (s_wave * amp * 0.45);
		// Phình gốc rễ u cục (y < 2.2 m) + cục u sần bất đối xứng dọc thân già (tắt phình trên phụ kiện thang tre để bậc thang không bị méo!)
		float ang_v = atan(VERTEX.z, VERTEX.x);
		float root_flare = smoothstep(2.1, -0.2, VERTEX.y) * (0.42 + 0.24 * sin(ang_v * 5.0 + s1 * 6.28) + 0.14 * cos(ang_v * 3.0 - s2 * 6.28));
		float burl = max(0.0, sin(VERTEX.y * 1.15 + s1 * 12.0) * cos(ang_v * 2.0 + s2 * 9.0)) * 0.16 * smoothstep(0.4, 2.0, VERTEX.y);
		float scale_r = mix(1.08 + root_flare + burl, 1.08, la_phu_kien);
		VERTEX.xz *= scale_r;
		VERTEX.xz += bend_xz;
		// Kéo sâu vòng chân gốc thốt nốt xuống đất -0.55 m (0 tam giác thêm -> hết viền cắt ngang ở mọi sườn dốc!)
		VERTEX.y -= smoothstep(0.45, 0.0, VERTEX.y) * 0.55 * (1.0 - la_phu_kien);
	} else {
		// Cây cổ thụ / cây khô: thêm gồ u cục vi mô trên thân chính (giữ nguyên đỉnh cành để khớp 100% tán lá & nấm gỗ!)
		float ang_v = atan(VERTEX.z, VERTEX.x);
		float trunk_mask = smoothstep(0.15, 0.85, VERTEX.y) * smoothstep(5.4, 2.2, VERTEX.y);
		float micro_burl = sin(VERTEX.y * 1.65 + s1 * 10.0) * cos(ang_v * 3.0 + s2 * 8.0) * 0.065;
		VERTEX.xz += NORMAL.xz * micro_burl * trunk_mask;
	}

	lp = VERTEX;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (tan_la > 0.5) {
		float ph = dot(MODEL_MATRIX[3].xz, vec2(0.11, 0.07));
		VERTEX.x += sin(TIME * 1.2 + ph + VERTEX.y * 0.3) * 0.05 * COLOR.a * max(VERTEX.y - 2.0, 0.0) * 0.3;
	}
}

void fragment() {
	float leaf = COLOR.a * tan_la;
	vec3 c_vo = vec3(0.0);
	float rgh_vo = 0.85;
	float ao_vo = 1.0;
	vec3 nw_vo = wn;
	if (leaf < 0.999) {
		vec2 buv = vec2(UV.x * 2.6, UV.y * 0.52);
		vec3 b_alb = texture(tex_vo_alb, buv).rgb;
		vec3 b_nor = texture(tex_vo_nor, buv).rgb * 2.0 - 1.0;
		float b_rgh = texture(tex_vo_rgh, buv).r;

		// Gộp 5 lần đọc tex_nhieu thành 2 lần đọc đa kênh RGB (tiết kiệm 37.5% texture fetch trên toàn bộ thân cây, giữ 100% chi tiết mục/rêu/nứt!)
		vec3 n_lo = texture(tex_nhieu, lp.xz * 0.58 + vec2(lp.y * 0.24, v_seed * 3.1)).rgb;
		vec3 n_hi = texture(tex_nhieu, vec2(UV.x * 6.2 + v_seed, UV.y * 0.38) + lp.xz * 0.35).rgb;
		float n = n_lo.g;
		float n_fissure = n_hi.r;
		float n_rot = n_lo.b;
		float n_pit = n_hi.b;
		float n_lichen = n_lo.r;

		// Ngấn vòng bẹ lá thốt nốt già sâu gồ ghề (chỉ chạy sin/cos cho thốt nốt vong_thot_not > 0.001)
		float ring_groove = 0.0;
		float ring_nor_y = 0.0;
		if (vong_thot_not > 0.001) {
			float ring_p = lp.y * 22.0 + n * 3.1;
			ring_groove = smoothstep(0.56, 0.98, abs(sin(ring_p))) * vong_thot_not;
			ring_nor_y = cos(ring_p) * 0.58 * vong_thot_not;
		}

		// Vết nứt dọc vỏ cổ thụ & mảng mục sâu rỗng thâm đen theo thớ gỗ
		float crack = smoothstep(0.60, 0.92, n_fissure);
		float rot_patch = smoothstep(0.58, 0.86, n_rot * 0.75 + n_fissure * 0.25) * mix(1.0, 0.65, vong_thot_not);
		float rot_pits = smoothstep(0.68, 0.94, n_pit) * rot_patch;
		// Hốc mục 3D bên trong thân (được đánh dấu bằng vertex color rất tối COLOR.r < 0.14)
		float hollow_in = smoothstep(0.16, 0.08, COLOR.r);

		// Rêu ẩm xanh đậm gần gốc (0..4.0 m) + rêu mọc dọc lưng trên các cành/thân cong (wn.y > 0.28)
		float goc_am = smoothstep(4.0, -0.2, lp.y);
		float bun_goc = smoothstep(1.3, -0.2, lp.y);
		float top_moss = smoothstep(0.28, 0.82, wn.y) * smoothstep(0.32, 0.72, n) * (1.0 - vong_thot_not * 0.65);

		vec3 c_vo_tn = mix(COLOR.rgb * (0.44 + 0.84 * b_alb), b_alb * 0.48, 0.50);
		vec3 c_vo_go = mix(COLOR.rgb * (0.38 + 0.78 * b_alb), b_alb * 0.30, 0.38);
		c_vo = mix(c_vo_go, c_vo_tn, vong_thot_not);

		// Nứt vỏ sâu tối khe + ngấn vòng sâu + sẫm gốc ẩm
		c_vo *= (1.0 - ring_groove * 0.38) * (1.0 - crack * 0.36) * mix(1.0, 0.52, goc_am * 0.75);
		// Mảng gỗ mục sâu đen nâu rữa & lỗ mọt mục
		c_vo = mix(c_vo, vec3(0.06, 0.045, 0.032), rot_patch * 0.62 + rot_pits * 0.35);
		// Gờ gỗ khô bạc nắng phai màu bên rìa mảng mục
		float bleached = smoothstep(0.44, 0.60, n_rot) * (1.0 - rot_patch) * (1.0 - goc_am * 0.6);
		c_vo = mix(c_vo, vec3(0.30, 0.26, 0.21), bleached * 0.34);
		// Hốc rỗng mục sâu đen kịt bên trong thân cổ thụ
		c_vo = mix(c_vo, vec3(0.028, 0.020, 0.015), hollow_in * 0.92);
		// Rêu xanh đậm bám gốc + bám dày trên lưng thân cong/cành già + địa y xám bạc + bùn đất bám chân gốc
		float moss_m = clamp(goc_am * smoothstep(0.30, 0.74, n) * 0.64 + top_moss * 0.62, 0.0, 0.85);
		c_vo = mix(c_vo, vec3(0.09, 0.13, 0.045), moss_m * (1.0 - hollow_in));
		c_vo = mix(c_vo, vec3(0.27, 0.29, 0.22), smoothstep(0.60, 0.86, n_lichen) * 0.36 * (1.0 - hollow_in));
		c_vo = mix(c_vo, vec3(0.15, 0.11, 0.075), bun_goc * 0.56);

		rgh_vo = clamp(b_rgh + 0.16 - hollow_in * 0.12, 0.78, 0.99);
		ao_vo = 1.0 - crack * 0.28 - rot_pits * 0.35 - hollow_in * 0.55;
		nw_vo = wn + vec3(b_nor.x * 1.25 + (n_fissure - 0.5) * 0.45, b_nor.y * 0.62 + ring_nor_y, b_nor.x * 1.25 - (n_pit - 0.5) * 0.35) * 0.88;
	}

	// Hạt tán lá đa tầng cây làng già: chỉ lấy mẫu & tính trên pixel tán lá (bỏ qua 100% trên thân thốt nốt & gỗ mục!)
	vec3 c_la = vec3(0.0);
	float rgh_la = 0.86;
	vec3 nw_la = wn;
	vec3 back_la = vec3(0.0);
	if (leaf > 0.001) {
		float leaf_hi = texture(tex_nhieu, lp.xz * 1.45 + vec2(lp.y * 1.15, -lp.z * 0.85)).b;
		float leaf_mid = texture(tex_nhieu, lp.xz * 0.62 + vec2(-lp.y * 0.48, lp.x * 0.35)).r;
		float sun_crown = smoothstep(-0.35, 0.85, wn.y);
		c_la = COLOR.rgb * (0.48 + 0.52 * leaf_mid + 0.28 * leaf_hi) * mix(0.58, 1.16, sun_crown);
		float la_ua = smoothstep(0.54, 0.84, leaf_mid * 0.6 + leaf_hi * 0.5);
		c_la = mix(c_la, vec3(0.38, 0.29, 0.12) * mix(0.65, 1.18, sun_crown), la_ua * 0.44);
		rgh_la = 0.78 + 0.18 * (1.0 - leaf_hi);
		vec3 leaf_bump = vec3(leaf_hi - 0.5, leaf_mid - 0.5, (leaf_hi - leaf_mid) * 0.8) * 0.78;
		nw_la = wn + leaf_bump;
		back_la = c_la * leaf * (0.55 + 0.38 * sun_crown);
	}

	ALBEDO = mix(c_vo, c_la, leaf);
	ROUGHNESS = mix(rgh_vo, rgh_la, leaf);
	SPECULAR = mix(0.18, 0.28, leaf);
	AO = mix(ao_vo, 1.0, leaf);
	vec3 nw = normalize(mix(nw_vo, nw_la, leaf));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	BACKLIGHT = back_la;
}
