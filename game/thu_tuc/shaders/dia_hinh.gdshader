// Địa hình Tri Tôn + Bảy Núi thật (SRTM): PBR Poly Haven, dải bùn thấm nước dọc mép bờ, rừng núi sâu có bóng mây.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float la_nui = 0.0;
uniform float muc_nuoc = -0.14;
uniform sampler2D tex_nhieu : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_co_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_co_nr : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_dat_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_dat_nr : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_da_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_da_nr : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rung_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rung_nr : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 vc = COLOR.rgb;
	float ch_a = COLOR.a;
	float dist = length(CAMERA_POSITION_WORLD - wp);
	vec4 ns = texture(tex_nhieu, wp.xz * 0.009);

	if (la_nui < 0.5) {
		float lua = ch_a;
		vec2 uv_near = wp.xz * 0.22;
		vec2 uv_rot = vec2(wp.x * 0.11 + wp.z * 0.08, -wp.x * 0.08 + wp.z * 0.11) + vec2(0.37, 0.73);
		vec2 uv_far = wp.xz * 0.045 + vec2(0.31, 0.67);
		float far_f = smoothstep(25.0, 140.0, dist);
		float anti_tile = smoothstep(0.30, 0.72, ns.g);
		vec4 co_a = mix(texture(tex_co_alb, uv_near), texture(tex_co_alb, uv_far), far_f * 0.6);
		vec4 co_nr = mix(texture(tex_co_nr, uv_near), texture(tex_co_nr, uv_far), far_f * 0.6);
		vec4 dat_a = mix(mix(texture(tex_dat_alb, uv_near * 0.75), texture(tex_dat_alb, uv_rot), anti_tile * 0.55), texture(tex_dat_alb, uv_far), far_f * 0.55);
		vec4 dat_nr = mix(mix(texture(tex_dat_nr, uv_near * 0.75), texture(tex_dat_nr, uv_rot), anti_tile * 0.55), texture(tex_dat_nr, uv_far), far_f * 0.55);
		float greenness = clamp((vc.g - vc.r * 0.82) * 5.0 + lua * 0.65, 0.0, 1.0);
		vec3 detail_alb = mix(dat_a.rgb * 0.78, co_a.rgb, greenness);
		vec4 detail_nr = mix(dat_nr, co_nr, greenness);
		vec3 c = mix(vc * (0.64 + 0.68 * detail_alb), detail_alb * 0.78, (1.0 - lua) * 0.36 * (1.0 - far_f * 0.7));
		c *= 0.86 + 0.28 * ns.r;

		// Dải bùn thấm nước mao dẫn (shoreline wetness) cao 0..0.52m trên mực nước -0.14m
		float above_w = wp.y - muc_nuoc;
		float wet_rim = (1.0 - smoothstep(-0.02, 0.52, above_w + (ns.g - 0.5) * 0.16)) * (1.0 - lua * 0.85);
		c *= mix(1.0, 0.42, wet_rim);

		// Đồng ruộng Bảy Núi – Tri Tôn hữu cơ (Voronoi biến dạng miền 3x3 -> XÓA SẠCH lưới ô vuông bàn cờ,
		// bờ ruộng cong tự nhiên, mương thủy lợi ánh gương, đa mùa lúa chín/xanh/mạ ngập nước/cày ải & chặn tuyệt đối leo lên sườn núi!)
		float paddy_flat = smoothstep(3.8, 0.85, wp.y) * smoothstep(0.93, 0.985, wn.y);
		float paddy_mask = smoothstep(0.05, 0.35, lua) * paddy_flat;

		// Biến dạng miền hữu cơ đa tầng (thêm uốn lượn bờ ruộng mềm -> xóa cạnh đa giác thẳng của Voronoi!)
		vec2 warp_n = texture(tex_nhieu, wp.xz * 0.0026 + vec2(0.17, 0.43)).rg - 0.5;
		vec2 warp_f = texture(tex_nhieu, wp.xz * 0.011 + vec2(0.61, 0.19)).rg - 0.5;
		vec2 p_rot = vec2(wp.x * 0.866 + wp.z * 0.50, -wp.x * 0.50 + wp.z * 0.866);
		vec2 puv = (p_rot + warp_n * 34.0 + warp_f * 9.5) / vec2(54.0, 38.0);
		vec2 base_cell = floor(puv);
		vec2 local_f = fract(puv);

		// Tìm 2 tâm Voronoi gần nhất trong vùng 3x3 -> khoảng cách biên `edge_d = d2 - d1` luôn sắc nét & hữu cơ!
		float d1 = 8.0;
		float d2 = 8.0;
		vec2 best_id = base_cell;
		vec2 best_vec = vec2(0.0);
		vec2 second_vec = vec2(0.0);
		for (int jy = -1; jy <= 1; jy++) {
			for (int jx = -1; jx <= 1; jx++) {
				vec2 g = vec2(float(jx), float(jy));
				vec2 cid = base_cell + g;
				vec2 rnd = fract(sin(vec2(dot(cid, vec2(127.1, 311.7)), dot(cid, vec2(269.5, 183.3)))) * 43758.5453);
				vec2 pt = g + 0.16 + 0.68 * rnd - local_f;
				float dd = dot(pt, pt);
				if (dd < d1) {
					d2 = d1;
					second_vec = best_vec;
					d1 = dd;
					best_vec = pt;
					best_id = cid;
				} else if (dd < d2) {
					d2 = dd;
					second_vec = pt;
				}
			}
		}
		float edge_m = dot(0.5 * (best_vec + second_vec), normalize(second_vec - best_vec + vec2(1e-4))) * 45.0;
		vec2 bund_dir = normalize(second_vec - best_vec + vec2(1e-4));
		float plot_h = fract(sin(dot(best_id, vec2(127.1, 311.7))) * 43758.5453);
		float plot_h2 = fract(sin(dot(best_id, vec2(269.5, 183.3))) * 19237.4123);

		float bund_w = 1.15 + clamp(dist * 0.0028, 0.0, 1.4);
		float paddy_vis = smoothstep(14.0, 52.0, dist) * paddy_mask;
		float bund_m = (1.0 - smoothstep(bund_w * 0.35, bund_w * 1.15, edge_m)) * paddy_vis;
		// Mương thủy lợi uốn cong dọc theo một số bờ thửa lớn (ánh gương phản chiếu bầu trời chiều!)
		float ditch_m = (1.0 - smoothstep(0.0, 0.95 + clamp(dist * 0.002, 0.0, 1.0), abs(edge_m - (bund_w + 0.95)))) * paddy_vis * smoothstep(0.45, 0.78, plot_h2);

		// Phân loại mùa vụ từng thửa ruộng Tà Pạ / Tri Tôn:
		// 0.00..0.34: Lúa chín vàng óng | 0.34..0.72: Lúa xanh mướt | 0.72..0.88: Ruộng mạ ngập nước | 0.88..1.00: Ruộng cày ải ngập bùn
		float is_ripe = smoothstep(0.36, 0.28, plot_h);
		float is_young_wet = smoothstep(0.70, 0.76, plot_h) * smoothstep(0.90, 0.85, plot_h);
		float is_plowed = smoothstep(0.86, 0.92, plot_h);
		float row_ang = plot_h2 * 3.14159;
		float row_coord = wp.x * cos(row_ang) + wp.z * sin(row_ang);
		// Rất dịu (±8%) + loang tự nhiên theo nhiễu hữu cơ (XÓA SẠCH sọc corduroy sẫm-sáng đều tăm tắp!)
		float row_soft = 0.5 + 0.5 * sin(row_coord * 2.8 + ns.r * 6.5 + ns.b * 4.2);
		float patch_org = clamp(ns.g * 0.55 + ns.b * 0.35 + row_soft * 0.18, 0.0, 1.0);
		float wind_wave = 0.5 + 0.5 * sin(wp.x * 0.075 + wp.z * 0.052 - TIME * 1.75 + ns.r * 5.2);
		float rice_shimmer = mix(0.88, 1.16, wind_wave * (0.55 + 0.45 * ns.g));

		vec3 col_ripe = mix(vec3(0.42, 0.35, 0.10), vec3(0.66, 0.52, 0.16), 0.38 + 0.44 * plot_h2 + 0.18 * patch_org) * rice_shimmer;
		vec3 col_green = mix(vec3(0.10, 0.23, 0.042), vec3(0.24, 0.41, 0.082), 0.38 + 0.44 * plot_h2 + 0.18 * patch_org) * rice_shimmer;
		vec3 col_young = mix(vec3(0.085, 0.165, 0.048), vec3(0.19, 0.34, 0.072), smoothstep(0.24, 0.80, patch_org)) * rice_shimmer;
		vec3 col_plowed = mix(vec3(0.090, 0.068, 0.042), vec3(0.165, 0.125, 0.076), patch_org) * (0.82 + 0.36 * ns.g);

		vec3 paddy_col = mix(col_green, col_ripe, is_ripe);
		paddy_col = mix(paddy_col, col_young, is_young_wet);
		paddy_col = mix(paddy_col, col_plowed, is_plowed);
		// Chuyển tiếp cực êm từ lúa 3D gần (14..55m) ra khảm đồng ruộng hữu cơ (ghi đè 92% lưới vuông cũ trong vertex color!)
		float near_blend = smoothstep(14.0, 52.0, dist) * paddy_mask * (1.0 - bund_m);
		c = mix(c, paddy_col * (0.78 + 0.44 * ns.r), near_blend * 0.92);

		// Bờ ruộng cỏ xanh lẫn lối đất đắp & mương nước phản chiếu
		vec3 bund_col = mix(vec3(0.13, 0.22, 0.060), vec3(0.26, 0.20, 0.11), smoothstep(0.42, 0.84, ns.b));
		c = mix(c, bund_col, bund_m * 0.84);
		c = mix(c, vec3(0.052, 0.060, 0.042), ditch_m * 0.76);
		// Hạt bề mặt đẳng hướng mịn cho nền ruộng (xóa vec2(0.18, 0.05) kéo sọc corduroy!)
		c *= mix(1.0, 0.90 + 0.20 * texture(tex_nhieu, wp.xz * 0.075).b, lua * paddy_flat);

		// Sương nắng chiều vàng ấm dịu ở chân trời đồng bằng xa (>360m -> làm mềm hẳn đường cắt hàng cây chân trời!)
		float horizon_haze = smoothstep(340.0, 1850.0, dist) * paddy_flat * 0.42;
		c = mix(c, vec3(0.68, 0.64, 0.56), horizon_haze);

		// Độ ẩm phản chiếu nước trên ruộng mạ ngập nước, ruộng cày & mương dẫn nước!
		float paddy_water = clamp((is_young_wet * (1.0 - patch_org * 0.65) * 0.72 + is_plowed * (1.0 - patch_org * 0.55) * 0.54) * near_blend + ditch_m * 0.90, 0.0, 0.92);
		float total_wet = max(wet_rim, paddy_water);

		ALBEDO = c;
		float base_r = mix(clamp(detail_nr.a, 0.55, 0.94), 0.76, lua * paddy_flat);
		ROUGHNESS = mix(base_r, 0.10, total_wet * 0.88);
		SPECULAR = mix(0.35, 0.72, total_wet);
		CLEARCOAT = total_wet * 0.76;
		CLEARCOAT_ROUGHNESS = mix(0.14, 0.045, paddy_water);
		vec3 tn = normalize(detail_nr.rgb * 2.0 - 1.0);
		float n_str = 0.62 * smoothstep(125.0, 15.0, dist);
		// Gờ nổi 3D của bờ ruộng cong đón nắng xiên chiều
		vec3 bund_n = vec3(bund_dir.x * 0.866 - bund_dir.y * 0.50, 0.0, bund_dir.x * 0.50 + bund_dir.y * 0.866) * (bund_m * 0.30);
		vec3 nw = normalize(wn + vec3(tn.x, 0.0, tn.y) * n_str * (1.0 - paddy_water * 0.75) + bund_n);
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	} else {
		// Dãy Bảy Núi thật (Núi Cấm, Cô Tô, Dài, Tà Pạ): lấy mẫu macro chống mờ mipmap 4km + vách đá granite bắt nắng chiều + khe rừng già + sương phân tầng!
		float macro_rock = texture(tex_nhieu, wp.xz * 0.00085).r;
		float macro_gully = texture(tex_nhieu, wp.xz * 0.0021).g;
		float mid_canopy = texture(tex_nhieu, wp.xz * 0.0065).b;
		float ridge_crease = smoothstep(0.28, 0.76, macro_gully);
		float slope = 1.0 - wn.y;
		float rock = clamp(ch_a * 0.85 + smoothstep(0.18, 0.44, slope + (macro_rock - 0.5) * 0.22) * 0.92, 0.0, 1.0);
		vec2 uvm = wp.xz * 0.0032;
		vec2 uvr = wp.xz * 0.0065;
		vec3 rung_a = texture(tex_rung_alb, uvm).rgb;
		vec3 da_a = texture(tex_da_alb, uvr).rgb;
		vec3 da_n = texture(tex_da_nr, uvr).rgb * 2.0 - 1.0;
		float cloud_sh = 0.48 + 0.72 * texture(tex_nhieu, wp.xz * 0.00038).r;
		// Rừng Bảy Núi tách rõ khe suối sẫm vs tán rừng già đỉnh đón nắng chiều + vách đá granite nổi khối (bỏ sương chồng kép để núi sắc nét!)
		float alt_t = smoothstep(35.0, 480.0, wp.y);
		vec3 jungle_gully = vec3(0.012, 0.044, 0.018);
		vec3 jungle_crest = vec3(0.072, 0.135, 0.040);
		vec3 jungle = mix(jungle_gully, jungle_crest, ridge_crease * 0.78 + alt_t * 0.22) * (0.50 + 0.85 * rung_a.g) * (0.66 + 0.62 * mid_canopy) * cloud_sh;
		float strata = 0.66 + 0.50 * sin(wp.y * 0.16 + macro_rock * 6.0);
		vec3 granite = mix(vec3(0.16, 0.14, 0.12), da_a * vec3(1.02, 0.90, 0.72), 0.78) * strata * (0.68 + 0.58 * macro_rock) * cloud_sh;
		vec3 col_mt = mix(jungle, granite, rock);
		// Chỉ giữ dải sương thung lũng quấn chân núi (8..112m) — phần đỉnh cao nhô rõ nét khối đá & khe rừng qua nắng chiều!
		float mist_band = (1.0 - smoothstep(8.0, 112.0, wp.y)) * smoothstep(850.0, 2400.0, dist);
		float mist_wisp = 0.60 + 0.40 * texture(tex_nhieu, wp.xz * 0.00065).b;
		col_mt = mix(col_mt, vec3(0.46, 0.55, 0.64), mist_band * mist_wisp * 0.44);
		ALBEDO = col_mt;
		ROUGHNESS = mix(0.92, 0.72, rock);
		SPECULAR = mix(0.18, 0.42, rock);
		vec3 nw = normalize(wn + vec3(da_n.x + (macro_gully - 0.5) * 0.72, 0.0, da_n.y + (macro_rock - 0.5) * 0.72) * (0.72 * rock + 0.42));
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	}
}
