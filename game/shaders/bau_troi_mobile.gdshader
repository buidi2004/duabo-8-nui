// Bầu trời Đua Bò Bảy Núi bản Mobile TBDR (mediump FP16 + HDRI ASTC + mây tích 1 bước nhẹ -> 0ms tích chập lại Radiance!)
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
uniform float may_phu : hint_range(0.0, 1.0) = 0.46;
uniform float may_day : hint_range(0.0, 3.0) = 1.45;
uniform float may_ti : hint_range(0.0, 1.0) = 0.34;
uniform float gio_may : hint_range(0.0, 0.05) = 0.0042;
uniform bool che_do_mobile = true;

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

mediump float mat_do_may_mob(vec2 uv, mediump float phu) {
	lowp vec2 m01 = textureLod(tex_may, uv * 0.24, 0.0).rg;
	mediump float shape = m01.r * 0.72 + textureLod(tex_may, uv * 0.52 + vec2(0.31, 0.19), 0.0).g * 0.28;
	mediump float thresh = mix(0.74, 0.42, phu);
	return smoothstep(thresh, thresh + 0.25, shape);
}

mediump vec3 mau_hdri_mob(sampler2D tex, vec2 mt, mediump float nang, vec3 d, float phi_mt_game) {
	float phi = atan(d.x, -d.z) + (mt.x - phi_mt_game);
	float v = acos(clamp(d.y, -1.0, 1.0)) * 0.31830988;
	mediump vec3 c = textureLod(tex, vec2(fract(phi * 0.15915494), v), 0.0).rgb * nang;
	return c / (vec3(1.0) + c / vec3(max(hdri_gioi_han * 0.45, 1.6)));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	if (!LIGHT0_ENABLED) {
		COLOR = ground_color * 0.02;
	} else {
		vec3 L = normalize(LIGHT0_DIRECTION);
		mediump float cos_theta = dot(d, L);
		mediump float ct_pos = max(cos_theta, 0.0);
		mediump float ct_p2 = ct_pos * ct_pos;
		mediump float ct_p4 = ct_p2 * ct_p2;
		mediump float vang_thap = clamp(1.0 - L.y * 2.1, 0.0, 1.0);
		mediump float sun_fade = 1.0 - clamp(1.0 - exp(L.y), 0.0, 1.0);

		// Nền khí quyển nhẹ nhàng khớp tông chiều vàng / sáng / trưa An Giang
		mediump vec3 zenith_col = mix(vec3(0.24, 0.44, 0.76), vec3(0.20, 0.32, 0.54), vang_thap);
		mediump vec3 hz_col = mix(vec3(0.68, 0.78, 0.88), LIGHT0_COLOR * vec3(1.12, 0.84, 0.56), vang_thap);
		mediump vec3 col = mix(hz_col, zenith_col, pow(clamp(max(d.y, 0.0), 0.0, 1.0), 0.52));
		col += hz_col * exp(-abs(d.y) * 12.0) * (0.28 + 0.42 * ct_p2);

		// Trộn HDRI ASTC sắc nét ở nửa trên chân trời
		if (hdri_tron > 0.001 && d.y > -0.01) {
			float phi_mt = atan(L.x, -L.z);
			mediump vec3 h = mau_hdri_mob(hdri_a, hdri_a_mt, hdri_a_nang, d, phi_mt);
			if (hdri_ab > 0.001) {
				h = mix(h, mau_hdri_mob(hdri_b, hdri_b_mt, hdri_b_nang, d, phi_mt), hdri_ab);
			}
			col = mix(col, h * hdri_mau, hdri_tron * smoothstep(-0.01, ngang_mo, d.y));
		}

		// Mây tích nhẹ 1 bước tự đổ bóng (chỉ chạy ở bán cầu trên khi hiển thị, bỏ qua raymarch nặng!)
		mediump float che_mt = 0.0;
		if (d.y > 0.02 && may_phu > 0.01 && !AT_CUBEMAP_PASS) {
			float drift = mod(troi_thoi_gian * gio_may, 64.0);
			float h_proj = d.y + 0.16;
			vec2 p_may = (d.xz / h_proj) * 0.56 + vec2(drift, drift * 0.35);
			mediump float dist_fade = smoothstep(0.02, 0.16, d.y) * smoothstep(7.8, 2.0, length(d.xz / h_proj));
			if (dist_fade > 0.01) {
				mediump float c0 = mat_do_may_mob(p_may, may_phu);
				if (c0 > 0.01) {
					vec2 sun_dir_2d = normalize(L.xz + vec2(1e-4));
					mediump float occ = mat_do_may_mob(p_may + sun_dir_2d * (0.11 / max(L.y + 0.25, 0.28)), may_phu);
					mediump float trans = exp(-occ * may_day * 2.0);
					mediump vec3 mau_dinh = mix(vec3(1.08, 1.06, 1.02), LIGHT0_COLOR * vec3(1.28, 0.94, 0.62), vang_thap);
					mediump vec3 mau_day = mix(vec3(0.26, 0.34, 0.48), vec3(0.32, 0.26, 0.34), vang_thap);
					mediump vec3 cloud_col = mix(mau_day, mau_dinh, clamp(trans * 1.15 + 0.08, 0.0, 1.0));
					cloud_col += LIGHT0_COLOR * (ct_p4 * ct_p2) * (0.45 + 0.75 * trans);
					mediump float alpha = clamp(c0 * dist_fade * 0.90, 0.0, 0.94);
					col = mix(col, mix(col * 0.92 + hz_col * 0.14, cloud_col, smoothstep(0.02, 0.24, d.y)), alpha);
					che_mt = alpha;
				}
			}
		}

		// Quầng nắng Mie ấm rực (bù trọn hào quang nắng chiều ngay trong Sky pass -> không cần Kawase Glow phá Subpass Tonemap!)
		if (d.y > -0.02) {
			mediump float ct_p8 = ct_p4 * ct_p4;
			mediump float quang = (ct_p8 * ct_p2) * 0.14 + ((ct_pos > 0.82) ? (ct_p8 * ct_p8 * ct_p8 * 0.72) : 0.0);
			col += LIGHT0_COLOR * quang * (1.0 - che_mt * 0.76) * smoothstep(-0.02, 0.06, d.y);
		}
		if (d.y < 0.0) {
			col = mix(col, ground_color * (0.62 + 0.38 * sun_fade), smoothstep(0.0, -0.22, d.y));
		}
		if (!AT_CUBEMAP_PASS && cos_theta > 0.95) {
			mediump float r_ang = acos(clamp(cos_theta, -1.0, 1.0));
			mediump float r_sun = LIGHT0_SIZE * sun_disk_scale;
			mediump float disk = 1.0 - smoothstep(r_sun * 0.82, r_sun * 1.12, r_ang);
			if (disk > 0.001) {
				mediump float core = 1.0 - smoothstep(r_sun * 0.25, r_sun * 0.72, r_ang);
				col += LIGHT0_COLOR * vec3(1.12, 0.92, 0.72) * (disk * 18.0 + core * 42.0) * (1.0 - che_mt * 0.85);
			}
		}
		COLOR = col * exposure;
	}
}
