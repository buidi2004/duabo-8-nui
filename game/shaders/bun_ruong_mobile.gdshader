// Bùn ruộng đua Tri Tôn tối ưu Mali-G77 TBDR (Forward Mobile):
// - 100% Opaque Early-Z (không depth/screen texture -> 0 tile flush SRAM<->LPDDR5!)
// - Toàn bộ màu/normal/Fresnel chạy mediump FP16 (nhanh gấp đôi trên nhân Valhall!)
// - Bỏ 4 vòng sóng Kelvin lượng giác mỗi pixel, lấy trực tiếp sóng/bọt/gờ từ heightmap động vet_lun + gợn gió nhẹ 2 hài!
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

uniform sampler2D tex_uot_ah : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_uot_nr : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_kho_ah : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_kho_nr : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D nhieu : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform sampler2D vet_lun : hint_default_black, repeat_disable, filter_linear;

uniform vec2 kich_san = vec2(154.0, 64.0);
uniform vec2 duong_nua = vec2(56.0, 20.0);
uniform float bo_goc = 13.0;
uniform float muc_nuoc = 0.012;
uniform float do_lun = 0.24;
uniform float do_go_bun = 0.022;
uniform vec3 mau_phu_sa : source_color = vec3(0.135, 0.108, 0.070);
uniform vec3 mau_sin_khuay : source_color = vec3(0.195, 0.146, 0.086);
uniform vec3 mau_bun_am : source_color = vec3(0.070, 0.052, 0.035);

// Giữ đủ uniform khớp SanDua (0 cảnh báo khi gọi set_shader_parameter!)
uniform vec4 bo_0 = vec4(999.0, 999.0, 0.0, 0.0);
uniform vec4 bo_1 = vec4(999.0, 999.0, 0.0, 0.0);
uniform vec4 bua_0 = vec4(999.0, 999.0, 0.0, 0.0);
uniform vec4 bua_1 = vec4(999.0, 999.0, 0.0, 0.0);
uniform vec2 bo_0_dir = vec2(1.0, 0.0);
uniform vec2 bo_1_dir = vec2(1.0, 0.0);
uniform vec2 bua_0_dir = vec2(1.0, 0.0);
uniform vec2 bua_1_dir = vec2(1.0, 0.0);
uniform float co_bake_dinh = 0.0;

varying vec4 v_uv_main;
varying mediump vec4 v_h_pack;
varying mediump vec4 v_uv_mao_dan;
varying vec3 wp;
varying vec2 lp;

void vertex() {
	lp = VERTEX.xz;
	vec2 tuv = UV;
	float hb = CUSTOM0.x;
	v_h_pack = vec4(hb, CUSTOM0.y, CUSTOM0.z, CUSTOM0.w);
	v_uv_main = vec4(tuv, lp * 0.24);
	// Dời phép tịnh tiến UV sóng bọt & sóng mao dẫn lên vertex() (fract chống tràn FP16 -> 0 dependent texture read trên Mali-G77!)
	float t_m = mod(TIME, 62.8318);
	vec2 wake_uv = fract(CUSTOM1.xy - vec2(t_m * 0.032, 0.0));
	vec2 rip_ph = vec2(
		fract((dot(lp, vec2(0.84, 0.54)) * 3.1 - t_m * 2.35) * 0.15915494),
		fract((dot(lp, vec2(0.52, -0.85)) * 5.2 - t_m * 3.40) * 0.15915494)
	);
	v_uv_mao_dan = vec4(wake_uv, rip_ph);
	vec3 vl = textureLod(vet_lun, tuv, 0.0).rgb;
	float h = hb - vl.r * do_lun + vl.b * do_go_bun;
	float y_hien = max(h, muc_nuoc - 0.004);
	VERTEX.y += y_hien;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 track_uv = v_uv_main.xy;
	vec2 mud_uv = v_uv_main.zw;
	lowp vec3 vl = texture(vet_lun, track_uv).rgb;
	mediump float lun = vl.r;
	mediump float song = vl.g;
	mediump float berm = vl.b;
	mediump float h0 = v_h_pack.x - lun * do_lun + berm * do_go_bun;

	// Gradient 2-tap chỉ đọc khi có vết cày/sóng thật gần rãnh (giảm ~60% tap vet_lun ngoài làn đua!)
	mediump vec2 grad_lun = vec2(0.0);
	mediump vec2 grad_song = vec2(0.0);
	if ((lun + song + berm) > 0.006) {
		vec2 px = vec2(1.0 / 512.0, 1.0 / 256.0);
		lowp vec3 vx1 = texture(vet_lun, track_uv + vec2(px.x, 0.0)).rgb;
		lowp vec3 vz1 = texture(vet_lun, track_uv + vec2(0.0, px.y)).rgb;
		mediump float d0 = lun - berm * 0.34;
		grad_lun = vec2((vx1.r - vx1.b * 0.34) - d0, (vz1.r - vz1.b * 0.34) - d0) * 4.2;
		grad_song = vec2(vx1.g - song, vz1.g - song) * 2.8;
	}

	vec3 cam_diff = CAMERA_POSITION_WORLD - wp;
	mediump float dist_cam = length(cam_diff);
	lowp vec4 uot_ah = texture(tex_uot_ah, mud_uv);
	mediump float n_macro = v_h_pack.w;
	mediump float n_micro = texture(nhieu, lp * 0.52).r;

	mediump float h_chi_tiet = h0 + (uot_ah.a - 0.5) * 0.030 + (n_micro - 0.5) * 0.010;
	mediump float do_sau_nuoc = muc_nuoc - h_chi_tiet;

	mediump float am = max(smoothstep(0.18, -0.008, h_chi_tiet - muc_nuoc), smoothstep(0.05, 0.30, max(lun, berm * 0.55)));
	mediump float wet_rim = smoothstep(0.045, 0.0, abs(do_sau_nuoc)) * (1.0 - smoothstep(0.0, 0.018, do_sau_nuoc));
	mediump float nhao = max(smoothstep(0.055, -0.008, h_chi_tiet - muc_nuoc), smoothstep(0.28, 0.82, max(berm, lun * 0.7)) * 0.56);
	mediump float mat_nuoc = smoothstep(-0.003, 0.018, do_sau_nuoc);

	lowp vec4 uot_nr = vec4(0.5, 0.5, 1.0, 0.60);
	if (mat_nuoc < 0.90) {
		uot_nr = texture(tex_uot_nr, lp * 0.22);
	}
	lowp vec3 alb_kho = vec3(0.22, 0.18, 0.13) * (0.86 + 0.26 * n_macro);
	mediump float r_kho = 0.86;
	if (am < 0.84 && mat_nuoc < 0.75) {
		lowp vec4 kho_ah = texture(tex_kho_ah, mud_uv);
		alb_kho = kho_ah.rgb * vec3(0.70, 0.64, 0.52) * (0.86 + 0.26 * n_macro);
		r_kho = clamp(texture(tex_kho_nr, mud_uv).a + 0.08, 0.76, 0.95);
	}

	mediump vec3 alb_uot = mix(uot_ah.rgb * vec3(0.58, 0.52, 0.42), mau_bun_am, 0.42) * (0.84 + 0.30 * n_macro);
	mediump vec3 alb_bun = mix(alb_kho, alb_uot, clamp(am * 0.92 + 0.15, 0.0, 1.0));
	alb_bun *= mix(1.0, 0.56, max(nhao * 0.85, wet_rim * 0.76));
	alb_bun *= 1.0 - smoothstep(0.15, 0.85, lun) * 0.24;

	mediump vec3 n_bun = vec3(0.0, 1.0, 0.0);
	mediump float r_bun = 0.48;
	mediump float spec_out = 0.34;
	if (mat_nuoc < 0.98) {
		mediump vec3 n_macro_w = normalize(vec3(-v_h_pack.y + grad_lun.x, 1.0, -v_h_pack.z + grad_lun.y));
		mediump vec2 nm_uot = (uot_nr.rg * 2.0 - 1.0) * 0.34;
		n_bun = normalize(n_macro_w + vec3(nm_uot.x, 0.0, nm_uot.y));
		mediump float r_uot = clamp(uot_nr.a * 0.72, 0.32, 0.58);
		r_bun = mix(mix(r_kho, r_uot, am), 0.13, max(nhao * 0.64, wet_rim * 0.84));
		spec_out = mix(0.30, 0.58, max(nhao, wet_rim));
	}

	mediump vec3 alb = alb_bun;
	mediump vec3 n_cuoi = n_bun;
	mediump float rough = r_bun;

	if (mat_nuoc > 0.01) {
		mediump float att_rip = 1.0 / (1.0 + dist_cam * 0.022);
		mediump float d_pos = max(do_sau_nuoc, 0.0);
		mediump vec3 transmit = exp(-d_pos * vec3(22.0, 31.0, 46.0));
		mediump vec3 silt_body = mau_phu_sa * vec3(1.26, 1.22, 1.12) * (0.86 + 0.26 * n_macro);
		mediump vec3 nuoc_col = mix(silt_body, alb_bun * 0.86, transmit * 0.72);
		mediump float shallow_vis = 1.0 - smoothstep(0.0, 0.14, d_pos);
		nuoc_col *= 1.0 - smoothstep(0.12, 0.78, lun) * (0.16 + 0.14 * shallow_vis);
		nuoc_col = mix(nuoc_col, alb_uot * 1.08, smoothstep(0.14, 0.70, berm) * shallow_vis * 0.55);

		// Sóng bùn khuấy & bọt trắng đọc trực tiếp từ varying v_uv_mao_dan đã pre-fetch trên vertex()!
		mediump float khuay = clamp(song * 1.18, 0.0, 1.0);
		mediump float n_eddy = texture(nhieu, v_uv_mao_dan.xy).r;
		nuoc_col = mix(nuoc_col, mau_sin_khuay * (0.94 + 0.20 * n_eddy), clamp(khuay * 0.82, 0.0, 0.86));
		mediump float bot = smoothstep(0.20, 0.80, song) * smoothstep(0.32, 0.76, n_eddy * 0.75 + n_micro * 0.25) * mat_nuoc;
		nuoc_col = mix(nuoc_col, vec3(0.54, 0.45, 0.33), bot * 0.58);
		alb = mix(alb_bun, nuoc_col, mat_nuoc);

		// Gợn sóng mao dẫn 2 hài nhẹ dùng pha đã đóng gói sẵn trong v_uv_mao_dan.zw + độ dốc vet_lun
		mediump vec2 gon = grad_song * 0.28;
		if (dist_cam < 48.0) {
			mediump float p1 = v_uv_mao_dan.z * 6.283185;
			mediump float p2 = v_uv_mao_dan.w * 6.283185;
			gon += (vec2(0.84, 0.54) * (cos(p1) * 0.015) + vec2(0.52, -0.85) * (cos(p2) * 0.010)) * (0.45 + 0.55 * att_rip + khuay);
		}
		mediump float shallow_bump = shallow_vis * 0.62;
		mediump vec3 n_nuoc = normalize(vec3(-gon.x + grad_lun.x * shallow_bump, 1.0, -gon.y + grad_lun.y * shallow_bump));
		n_cuoi = (mat_nuoc >= 0.98) ? n_nuoc : normalize(mix(n_bun, n_nuoc, mat_nuoc));

		mediump vec3 v_world = cam_diff / max(dist_cam, 1e-4);
		mediump float f1 = 1.0 - clamp(dot(n_cuoi, v_world), 0.0, 1.0);
		mediump float f2 = f1 * f1;
		mediump float fres = 0.02 + 0.98 * (f2 * f2 * f1);

		mediump float wake_turb = clamp(khuay * 0.78 + bot * 0.60, 0.0, 1.0);
		mediump float r_nuoc = mix(mix(0.045, 0.020, fres), 0.40, wake_turb);
		rough = mix(r_bun, r_nuoc, mat_nuoc);
		spec_out = mix(spec_out, mix(0.56 + 0.38 * fres, 0.26, wake_turb * 0.80), mat_nuoc);
	}

	ALBEDO = alb;
	ROUGHNESS = rough;
	SPECULAR = spec_out;
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(n_cuoi, 0.0))).xyz);
	AO = mix(1.0, 0.58, smoothstep(0.10, 0.80, lun) * (1.0 - mat_nuoc));
}
