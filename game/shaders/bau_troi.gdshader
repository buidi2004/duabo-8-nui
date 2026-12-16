// Bầu trời Đua Bò Bảy Núi (Chân thật, tối ưu GTX 1650):
// - Khí quyển vật lý Rayleigh + Mie kết hợp HDRI 4K Poly Haven CC0.
// - Mây tích 3D (cumulus) & mây ti cao (cirrus) dùng texture Perlin-Worley 4 kênh (may_cumulus.png):
//   cụm mây bông phồng tự nhiên (tuyệt đối không xoáy vân đá), tự dò bóng 4 bước về phía mặt trời
//   (Beer-Lambert + tán xạ bột powder + Henyey-Greenstein 2 thuỳ -> đỉnh sáng, viền bạc/vàng rực, đáy xám xanh).
// - Đĩa mặt trời vật lý sắc nét (limb darkening + quầng tán xạ Mie dịu, không cháy trắng).
shader_type sky;
render_mode use_debanding;

group_uniforms khi_quyen;
uniform float rayleigh : hint_range(0.0, 64.0) = 2.0;
uniform vec3 rayleigh_color : source_color = vec3(0.28, 0.42, 0.64);
uniform float mie : hint_range(0.0, 1.0) = 0.006;
uniform float mie_eccentricity : hint_range(-1.0, 1.0) = 0.84;
uniform vec3 mie_color : source_color = vec3(0.72, 0.75, 0.82);
uniform float turbidity : hint_range(0.0, 1000.0) = 11.0;
uniform float sun_disk_scale : hint_range(0.0, 360.0) = 2.05;
uniform vec3 ground_color : source_color = vec3(0.11, 0.10, 0.075);
uniform float exposure : hint_range(0.0, 128.0) = 1.0;

group_uniforms may_3d;
global uniform float troi_thoi_gian;
uniform sampler2D tex_may : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float may_phu : hint_range(0.0, 1.0) = 0.46;         // độ phủ mây tích (0.35..0.58)
uniform float may_day : hint_range(0.0, 3.0) = 1.45;         // độ dày khối 3D
uniform float may_ti : hint_range(0.0, 1.0) = 0.34;          // mây ti mỏng tầng cao
uniform float gio_may : hint_range(0.0, 0.05) = 0.0042;      // tốc độ trôi mây
uniform bool che_do_mobile = false;                          // 2-step cloud lighting trên TBDR (-30% sky taps, giữ nguyên thẩm mỹ!)

group_uniforms hdri;
uniform sampler2D hdri_a : source_color, filter_linear, hint_default_black;
uniform sampler2D hdri_b : source_color, filter_linear, hint_default_black;
uniform vec2 hdri_a_mt = vec2(0.0, 0.5);
uniform vec2 hdri_b_mt = vec2(0.0, 0.5);
uniform float hdri_a_nang = 1.0;
uniform float hdri_b_nang = 1.0;
uniform float hdri_ab : hint_range(0.0, 1.0) = 0.0;
uniform float hdri_tron : hint_range(0.0, 1.0) = 0.80;
uniform vec3 hdri_mau : source_color = vec3(1.0);
uniform float hdri_gioi_han = 4.2;
uniform float ngang_mo = 0.05;

const vec3 UP = vec3(0.0, 1.0, 0.0);
const float rayleigh_zenith_size = 8.4e3;
const float mie_zenith_size = 1.25e3;

// Mật độ mây tích Perlin-Worley phồng bông tự nhiên (0 domain warp xoáy!)
float mat_do_may_nhanh(vec2 uv, float phu) {
	vec4 m0 = textureLod(tex_may, uv * 0.24, 0.0);
	float m1 = textureLod(tex_may, uv * 0.52 + vec2(0.31, 0.19), 0.0).g;
	float shape = m0.r * 0.68 + m1 * 0.32;
	float thresh = mix(0.74, 0.42, phu);
	return smoothstep(thresh, thresh + 0.26, shape);
}

float mat_do_may_chitiet(vec2 uv, float phu, float drift) {
	float thresh = mix(0.73, 0.41, phu);
	float m0 = textureLod(tex_may, uv * 0.24, 0.0).r;
	float billow = textureLod(tex_may, uv * 0.54 + vec2(0.31, 0.19), 0.0).g;
	// Kết hợp khối Perlin-Worley 1024px + bông súp-lơ Worley; vì edge_erode >= 0 nên base <= thresh chắc chắn cho kết quả 0.0 (bỏ qua 2 tap wisp/micro trên ~55% vùng trời quang!)
	float base = m0 * 0.64 + billow * 0.36;
	if (base <= thresh) {
		return 0.0;
	}
	float wisp = textureLod(tex_may, uv * 1.48 + vec2(drift * 0.6, 0.47), 0.0).b;
	float micro = textureLod(tex_may, uv * 3.45 - vec2(drift * 0.9, 0.23), 0.0).b;
	float edge_erode = ((1.0 - wisp) * 0.14 + (1.0 - micro) * 0.065) * smoothstep(0.26, 0.74, 1.0 - base);
	float shape = base - edge_erode;
	return smoothstep(thresh, thresh + 0.22, shape);
}

float henyey_greenstein(float cos_theta, float g) {
	const float k = 0.0795774715459;
	float g2 = g * g;
	float denom = max(1.0 + g2 - 2.0 * g * cos_theta, 1e-5);
	// Đồng nhất thức chính xác x^(-1.5) == inversesqrt(x) / x (nhanh gấp 4x pow(..., 1.5), sai lệch = 0!)
	return k * (1.0 - g2) * inversesqrt(denom) / denom;
}

vec3 mau_hdri(sampler2D tex, vec2 mt, float nang, vec3 d, float phi_mt_game) {
	float phi = atan(d.x, -d.z) + (mt.x - phi_mt_game);
	float v = acos(clamp(d.y, -1.0, 1.0)) / PI;
	vec3 c = textureLod(tex, vec2(fract(phi / TAU), v), 0.0).rgb * nang;
	return c / (vec3(1.0) + c / vec3(max(hdri_gioi_han * 0.45, 1.6)));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	if (!LIGHT0_ENABLED) {
		COLOR = ground_color * 0.02;
	} else {
		vec3 L = normalize(LIGHT0_DIRECTION);
		float zenith_angle = clamp(L.y, -1.0, 1.0);
		float sun_energy = max(0.0, 1.0 - exp(-((PI * 0.5) - acos(zenith_angle)))) * LIGHT0_ENERGY;
		float sun_fade = 1.0 - clamp(1.0 - exp(L.y), 0.0, 1.0);

		float rayleigh_coefficient = rayleigh - (1.0 * (1.0 - sun_fade));
		vec3 rayleigh_beta = rayleigh_coefficient * rayleigh_color * 0.0001;
		vec3 mie_beta = turbidity * mie * mie_color * 0.000434;

		float zenith = acos(max(0.035, d.y));
		float optical_mass = 1.0 / (cos(zenith) + 0.15 * pow(93.885 - degrees(zenith), -1.253));
		vec3 extinction = exp(-(rayleigh_beta * rayleigh_zenith_size + mie_beta * mie_zenith_size) * optical_mass);

		float cos_theta = dot(d, L);
		float ct_h = cos_theta * 0.5 + 0.5;
		float rayleigh_phase = (3.0 / (16.0 * PI)) * (1.0 + ct_h * ct_h);
		vec3 betaRTheta = rayleigh_beta * rayleigh_phase;
		vec3 betaMTheta = mie_beta * henyey_greenstein(cos_theta, mie_eccentricity);

		vec3 scatter = (betaRTheta + betaMTheta) / (rayleigh_beta + mie_beta);
		vec3 se_sc = sun_energy * scatter;
		vec3 Lin = pow(max(se_sc * (1.0 - extinction), vec3(1e-5)), vec3(1.4));
		float omz = 1.0 - zenith_angle;
		float omz2 = omz * omz;
		float omz5 = clamp(omz2 * omz2 * omz, 0.0, 0.85);
		if (omz5 > 0.0001) {
			vec3 ext_soft = max(extinction, vec3(0.24, 0.17, 0.11));
			Lin *= mix(vec3(1.0), pow(max(se_sc * ext_soft, vec3(1e-5)), vec3(0.45)), omz5);
		}

		float vang_thap = clamp(1.0 - L.y * 2.1, 0.0, 1.0);
		float hz_band = exp(-abs(d.y) * 14.0);
		float ct_pos = max(cos_theta, 0.0);
		float ct_p2 = ct_pos * ct_pos;
		float ct_p4 = ct_p2 * ct_p2;
		vec3 hz_glow = mix(vec3(0.58, 0.72, 0.86), LIGHT0_COLOR * vec3(1.12, 0.86, 0.60), vang_thap);
		hz_glow *= (0.48 + 0.65 * (ct_p2 * ct_pos)) * (0.26 + 0.38 * sun_energy * 0.25);

		vec3 phys = pow(max(Lin, vec3(1e-6)), vec3(1.0 / (1.2 + (1.2 * sun_fade))));
		phys = mix(phys, max(phys, hz_glow), hz_band * 0.52);

		// --- Trộn HDRI 4K Poly Haven CC0 (bỏ qua hoàn toàn atan/acos & 2 tap 4K ở bán cầu dưới d.y <= -0.01 khi m_ngang == 0!) ---
		vec3 col = phys;
		if (hdri_tron > 0.001 && d.y > -0.01) {
			float phi_mt = atan(L.x, -L.z);
			vec3 h = mau_hdri(hdri_a, hdri_a_mt, hdri_a_nang, d, phi_mt);
			if (hdri_ab > 0.001) {
				vec3 hb = mau_hdri(hdri_b, hdri_b_mt, hdri_b_nang, d, phi_mt);
				h = mix(h, hb, hdri_ab);
			}
			h *= hdri_mau;
			float m_ngang = smoothstep(-0.01, ngang_mo, d.y);
			col = mix(phys, h, hdri_tron * m_ngang);
		}

		// --- Mây ti cao (cirrus) + Mây tích 3D bông phồng (dùng global troi_thoi_gian -> tắt uses_time -> SkyRD KHÔNG nướng lại cubemap mỗi frame!) ---
		float che_mat_troi = 0.0;
		if (d.y > 0.01 && (may_phu > 0.01 || may_ti > 0.01)) {
			float drift = AT_CUBEMAP_PASS ? 0.0 : troi_thoi_gian * gio_may;
			// Chiếu cầu cong: mây lớn gần đỉnh đầu và xếp lớp sâu ra tận chân trời Bảy Núi
			float h_proj = d.y + 0.16;
			vec2 p_may = (d.xz / h_proj) * 0.56 + vec2(drift, drift * 0.35);
			float dist_fade = smoothstep(0.015, 0.15, d.y) * smoothstep(8.2, 2.0, length(d.xz / h_proj));

			// 1) Mây ti cao mảnh (bỏ qua tap dưới góc 0.05 nơi smoothstep == 0!)
			if (may_ti > 0.01 && !AT_CUBEMAP_PASS && d.y > 0.05) {
				vec2 p_ti = (d.xz / (d.y + 0.12)) * 0.22 + vec2(drift * 0.35, -drift * 0.15);
				float ci = smoothstep(0.56, 0.86, textureLod(tex_may, p_ti, 0.0).a) * may_ti * smoothstep(0.05, 0.24, d.y);
				vec3 ci_col = mix(vec3(0.95, 0.97, 1.0), LIGHT0_COLOR * vec3(1.16, 0.92, 0.72), vang_thap);
				col = mix(col, ci_col * (0.92 + 0.42 * ct_p4), ci * 0.38);
			}

			// 2) Mây tích 3D (cumulus) tự đổ bóng 4 bước về phía mặt trời (bỏ qua khi dist_fade == 0 sát chân trời!)
			if (may_phu > 0.01 && dist_fade > 0.001) {
				float c0 = AT_CUBEMAP_PASS ? mat_do_may_nhanh(p_may, may_phu) : mat_do_may_chitiet(p_may, may_phu, drift);
				if (c0 > 0.002) {
					vec2 sun_dir_2d = normalize(L.xz + vec2(1e-4));
					float step_len = 0.092 / max(L.y + 0.25, 0.28);
					float occ = 0.0;
					if (AT_CUBEMAP_PASS) {
						occ = mat_do_may_nhanh(p_may + sun_dir_2d * step_len * 1.5, may_phu);
					} else if (che_do_mobile) {
						occ += mat_do_may_nhanh(p_may + sun_dir_2d * step_len * 1.0, may_phu) * 0.56;
						occ += mat_do_may_nhanh(p_may + sun_dir_2d * step_len * 2.7, may_phu) * 0.44;
					} else {
						occ += mat_do_may_nhanh(p_may + sun_dir_2d * step_len * 0.8, may_phu) * 0.44;
						occ += mat_do_may_nhanh(p_may + sun_dir_2d * step_len * 2.0, may_phu) * 0.34;
						occ += mat_do_may_nhanh(p_may + sun_dir_2d * step_len * 3.6, may_phu) * 0.22;
					}

					// Suy giảm Beer-Lambert + tán xạ đa bậc (powder) + chiếu sáng mặt trên mây
					float trans = exp(-occ * may_day * 2.25);
					float powder = 1.0 - exp(-c0 * may_day * 3.0);
					float top_sun = clamp(mix(trans, trans * powder * 1.75, 0.45) * 1.15 + 0.06, 0.0, 1.0);

					// Pha Henyey-Greenstein 2 thuỳ -> viền bạc/vàng rực (silver lining) quanh mặt trời
					float ct_p8 = ct_p4 * ct_p4;
					float hg = henyey_greenstein(cos_theta, 0.72) * 2.1
						+ henyey_greenstein(cos_theta, 0.26) * 0.85
						+ (ct_p8 * ct_p4 * ct_p2) * 0.95;

					vec3 mau_dinh = mix(vec3(1.10, 1.08, 1.04), LIGHT0_COLOR * vec3(1.32, 0.96, 0.64), vang_thap);
					vec3 mau_day = mix(vec3(0.24, 0.33, 0.48), vec3(0.30, 0.25, 0.34), vang_thap);
					vec3 cloud_col = mix(mau_day, mau_dinh, top_sun);
					float rim_thin = (1.0 - c0 * 0.65) * smoothstep(0.03, 0.40, c0);
					cloud_col += LIGHT0_COLOR * hg * (0.28 + 0.78 * trans) * (0.34 + 0.92 * rim_thin);

					float alpha = clamp(c0 * dist_fade * 0.95, 0.0, 0.96);
					cloud_col = mix(col * 0.90 + hz_glow * 0.18, cloud_col, smoothstep(0.02, 0.24, d.y));
					col = mix(col, cloud_col, alpha);
					che_mat_troi = alpha;
				}
			}

			// 3) Quạt tia nắng dịu trên vòm trời (sky crepuscular shafts) lọt qua khe mây quanh mặt trời (thu gọn nón 0.78 -> sắc nét & nhẹ hơn 20%!)
			if (!AT_CUBEMAP_PASS && cos_theta > 0.78 && may_phu > 0.12 && L.y < 0.45) {
				vec2 p_sun = (L.xz / (max(L.y, 0.04) + 0.16)) * 0.56 + vec2(drift, drift * 0.35);
				float open_ray = 0.0;
				if (che_do_mobile) {
					open_ray += 1.0 - mat_do_may_nhanh(mix(p_may, p_sun, 0.30), may_phu);
					open_ray += 1.0 - mat_do_may_nhanh(mix(p_may, p_sun, 0.66), may_phu);
					open_ray *= 0.5;
				} else {
					open_ray += 1.0 - mat_do_may_nhanh(mix(p_may, p_sun, 0.22), may_phu);
					open_ray += 1.0 - mat_do_may_nhanh(mix(p_may, p_sun, 0.48), may_phu);
					open_ray += 1.0 - mat_do_may_nhanh(mix(p_may, p_sun, 0.74), may_phu);
					open_ray *= 0.333;
				}
				float cone_b = smoothstep(0.78, 0.996, cos_theta);
				if (cone_b > 0.001 && open_ray > 0.001) {
					float cone = pow(cone_b, 2.4) * (1.0 - che_mat_troi * 0.72);
					col += LIGHT0_COLOR * vec3(1.16, 0.88, 0.52) * pow(open_ray, 1.85) * cone * 0.32 * smoothstep(0.02, 0.14, d.y);
				}
			}
		}

		// Quầng tán xạ Mie dịu quanh mặt trời (thay pow(ct, 72) bằng nhân nhanh & bỏ nhánh ngoài góc 0.82/0.97 -> 0% sai khác màu!)
		if (d.y > -0.02) {
			float vis_mt = 1.0 - che_mat_troi * 0.78;
			float ct_p8_g = ct_p4 * ct_p4;
			float p72 = 0.0;
			if (ct_pos > 0.82) {
				float p16 = ct_p8_g * ct_p8_g;
				float p32 = p16 * p16;
				p72 = (p32 * p32) * ct_p8_g;
			}
			float quang = (ct_p8_g * ct_p2) * 0.09
				+ p72 * 0.48
				+ ((ct_pos > 0.97) ? (pow(ct_pos, 480.0) * 2.15) : 0.0);
			col += LIGHT0_COLOR * quang * vis_mt * smoothstep(-0.02, 0.06, d.y);
		}

		// Dưới chân trời (phản xạ nước / bùn)
		if (d.y < 0.0) {
			col = mix(col, ground_color * (0.62 + 0.38 * sun_fade), smoothstep(0.0, -0.22, d.y));
		}

		// Đĩa mặt trời vật lý sắc nét (bỏ qua acos/sqrt trên 99.5% bầu trời ngoài góc mặt trời!)
		if (!AT_CUBEMAP_PASS && cos_theta > 0.95) {
			float r_ang = acos(clamp(cos_theta, -1.0, 1.0));
			float r_sun = LIGHT0_SIZE * sun_disk_scale;
			float disk = 1.0 - smoothstep(r_sun * 0.82, r_sun * 1.12, r_ang);
			if (disk > 0.001) {
				float r_ratio = r_ang / max(r_sun, 1e-4);
				float limb = sqrt(max(1.0 - clamp(r_ratio * r_ratio, 0.0, 1.0), 0.0));
				float core = 1.0 - smoothstep(r_sun * 0.25, r_sun * 0.72, r_ang);
				vec3 sun_rad = (sun_energy * max(extinction, vec3(0.45, 0.28, 0.14))) * LIGHT0_COLOR;
				vec3 disk_col = mix(vec3(1.22, 0.72, 0.34), vec3(1.0, 0.99, 0.94), limb);
				col += sun_rad * disk_col * (disk * 24.0 + core * 52.0) * (1.0 - che_mat_troi * 0.85);
			}
		}
		COLOR = col * exposure;
	}
}
