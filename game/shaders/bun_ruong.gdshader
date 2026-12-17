// Bùn ruộng đua Tri Tôn PBR + nước sìn thủy động học + sóng mũi Kelvin thật từ 2 đôi bò & 2 bừa
// + màng nước bóng 2 thùy (Clearcoat + Schlick Fresnel F0=0.02) + vệt phù sa đục ngầu khi khuấy bùn!
// Dùng texture Poly Haven CC0 2K (RGB = albedo, A = height; RGB = normal OpenGL, A = roughness).
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_uot_ah : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_uot_nr : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_kho_ah : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_kho_nr : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D nhieu : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform sampler2D vet_lun : hint_default_black, repeat_disable, filter_linear;

uniform vec2 kich_san = vec2(154.0, 64.0);
uniform vec2 duong_nua = vec2(56.0, 20.0);
uniform float bo_goc = 13.0;
uniform float muc_nuoc = 0.012;           // cao độ mặt nước ngập trong sân (mét cục bộ)
uniform float do_lun = 0.24;              // độ lún tối đa của rãnh bừa / chân bò (m)
uniform float do_go_bun = 0.022;          // độ cao gờ bùn đùn nổi tinh tế hai bên rãnh
uniform vec3 mau_phu_sa : source_color = vec3(0.135, 0.108, 0.070);
uniform vec3 mau_sin_khuay : source_color = vec3(0.195, 0.146, 0.086); // nước sìn đục ngầu khi móng/bừa khuấy mạnh
uniform vec3 mau_bun_am : source_color = vec3(0.070, 0.052, 0.035);

// Vị trí, tốc độ & vector hướng đã chuẩn hóa sẵn trên CPU (triệt tiêu hàng triệu cos/sin trên GPU!)
uniform vec4 bo_0 = vec4(999.0, 999.0, 0.0, 0.0);
uniform vec4 bo_1 = vec4(999.0, 999.0, 0.0, 0.0);
uniform vec4 bua_0 = vec4(999.0, 999.0, 0.0, 0.0);
uniform vec4 bua_1 = vec4(999.0, 999.0, 0.0, 0.0);
uniform vec2 bo_0_dir = vec2(1.0, 0.0);
uniform vec2 bo_1_dir = vec2(1.0, 0.0);
uniform vec2 bua_0_dir = vec2(1.0, 0.0);
uniform vec2 bua_1_dir = vec2(1.0, 0.0);
uniform float co_bake_dinh = 0.0;

varying vec2 lp;
varying vec2 track_uv;
varying vec3 wp;
varying float v_h_base;
varying vec2 v_dh_base;
varying vec2 v_wake_base;
varying float v_n_macro;

float sd_round_rect(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float cao_nen_co_ban(vec2 p) {
	float n_lon = textureLod(nhieu, p * 0.011 + vec2(0.17, 0.43), 0.0).r - 0.5;
	float n_vua = textureLod(nhieu, p * 0.042 + vec2(0.61, 0.29), 0.0).r - 0.5;
	float sd = sd_round_rect(p, duong_nua, bo_goc);
	float long_lan = 1.0 - smoothstep(1.5, 5.2, abs(sd));
	float go_ben = smoothstep(2.5, 4.8, abs(sd)) * (1.0 - smoothstep(5.0, 8.0, abs(sd)));
	vec2 m = max(abs(p) - vec2(68.0, 24.5), vec2(0.0));
	float mep_bo = smoothstep(0.0, 6.5, length(m)) * 0.24;
	return n_lon * 0.14 + n_vua * 0.065 - long_lan * 0.075 + go_ben * 0.04 + mep_bo;
}

// Tách sóng Kelvin thành 2 hàm chuyên biệt (100% tương đương toán học):
// - song_kelvin_vert: chỉ tính nhấp nhô đỉnh (heave + v_wave*0.35), bỏ toàn bộ vòng sóng tròn/foam thừa ở vertex!
// - song_kelvin_frag: chỉ tính độ dốc sóng + bọt (xy, z), bỏ toàn bộ 8 hàm exp() bow/trough thừa + tái dùng exp(-r*0.34)^2!
float song_kelvin_vert(vec2 p, vec4 src, vec2 fwd, float t, float width_k) {
	vec2 d = p - src.xy;
	float r2 = dot(d, d);
	if (r2 > 64.0 || src.z < 0.35) {
		return 0.0;
	}
	float spd_k = clamp(src.z / 8.5, 0.0, 1.35);
	vec2 right = vec2(-fwd.y, fwd.x);
	float along = dot(d, fwd);
	float across = dot(d, right);

	float ba = (along - 0.55) * 0.95;
	float bc = across / (0.85 * width_k);
	float ta = (along + 0.85) * 0.72;
	float tc = across / (0.90 * width_k);
	float bow_d2 = ba * ba + bc * bc;
	float tr_d2 = ta * ta + tc * tc;
	float bow_env = (bow_d2 < 7.0) ? exp(-bow_d2) : 0.0;
	float trough_env = (tr_d2 < 7.0) ? exp(-tr_d2) : 0.0;
	float heave = (bow_env * 0.95 - trough_env * 0.65) * spd_k;

	float behind = clamp(-along, 0.0, 8.0);
	float arm_d = abs(across) - (behind * 0.41 + 0.52 * width_k);
	float v_wave = 0.0;
	if (along < 0.5 && arm_d * arm_d < 6.5) {
		float v_mask = smoothstep(0.5, -0.35, along) * exp(-behind * 0.19) * exp(-arm_d * arm_d * 0.85);
		if (v_mask > 0.003) {
			v_wave = sin(arm_d * 5.8 - t * 11.2) * v_mask * spd_k * 0.24;
		}
	}
	return heave + v_wave * 0.35;
}

vec3 song_kelvin_frag(vec2 d, float r2, float spd_raw, vec2 fwd, float t, float width_k) {
	float inv_r = inversesqrt(max(r2, 0.0064));
	float r = r2 * inv_r;
	float spd_k = clamp(spd_raw / 8.5, 0.0, 1.35);
	vec2 right = vec2(-fwd.y, fwd.x);
	float along = dot(d, fwd);
	float across = dot(d, right);

	float behind = clamp(-along, 0.0, 8.0);
	float arm_d = abs(across) - (behind * 0.41 + 0.52 * width_k);
	float v_mask = 0.0;
	vec2 slope = vec2(0.0);
	if (along < 0.5 && arm_d * arm_d < 6.5) {
		v_mask = smoothstep(0.5, -0.35, along) * exp(-behind * 0.19 - arm_d * arm_d * 0.85);
		if (v_mask > 0.003) {
			float v_wave = sin(arm_d * 5.8 - t * 11.2) * v_mask * spd_k * 0.24;
			vec2 v_dir = (right * sign(across + 1e-4) - fwd * 0.41) * 0.9250746;
			slope += v_dir * v_wave;
		}
	}

	float exp_r = exp(-r * 0.34);
	float r_env = exp_r * smoothstep(8.0, 2.8, r) * spd_k;
	if (r_env > 0.003) {
		float r_wave = (cos(r * 5.6 - t * 10.6) * 0.092 + cos(r * 10.2 - t * 15.6) * 0.032) * r_env;
		slope += (d * inv_r) * r_wave;
	}

	float foam = clamp(v_mask * 0.76 + (exp_r * exp_r) * 0.72, 0.0, 1.0) * spd_k;
	return vec3(slope.x, slope.y, foam);
}

// Gợn sóng mao dẫn hướng gió Tây Nam (3 tần số giải tích mịn, tự tắt xa -> 0 gợn đất giả & 0 texture tap thêm!)
vec2 gon_mao_dan_nuoc(vec2 p, float t, float att) {
	vec2 d1 = vec2(0.84, 0.54);
	vec2 d2 = vec2(0.52, -0.85);
	vec2 d3 = vec2(0.96, -0.28);
	float p1 = dot(p, d1) * 3.1 - t * 2.35;
	float p2 = dot(p, d2) * 5.4 - t * 3.45;
	float p3 = dot(p, d3) * 9.8 - t * 5.10;
	vec2 g = d1 * (cos(p1) * 0.014) + d2 * (cos(p2) * 0.009) + d3 * (cos(p3) * 0.006 * att);
	return g * (0.38 + 0.62 * att);
}

void vertex() {
	lp = VERTEX.xz;
	track_uv = UV;
	float hb;
	if (co_bake_dinh > 0.5) {
		hb = CUSTOM0.x;
		v_h_base = hb;
		v_dh_base = CUSTOM0.yz;
		v_n_macro = CUSTOM0.w;
		v_wake_base = CUSTOM1.xy;
	} else {
		hb = cao_nen_co_ban(lp);
		float e = 0.55;
		v_h_base = hb;
		v_dh_base = vec2((cao_nen_co_ban(lp + vec2(e, 0.0)) - hb) / e, (cao_nen_co_ban(lp + vec2(0.0, e)) - hb) / e);
		v_n_macro = textureLod(nhieu, lp * 0.025, 0.0).r;
		vec2 c_box = duong_nua - vec2(bo_goc);
		vec2 alp = abs(lp);
		vec2 q_c = alp - c_box;
		float sd_tr = length(max(q_c, vec2(0.0))) + min(max(q_c.x, q_c.y), 0.0) - bo_goc;
		float s_perim;
		if (q_c.x > 0.0 && q_c.y > 0.0) {
			s_perim = c_box.x + bo_goc * (1.5707963 - atan(q_c.y, q_c.x));
		} else {
			float bx = smoothstep(-2.4, 2.4, q_c.x - q_c.y);
			float s_h = alp.x;
			float s_v = c_box.x + bo_goc * 1.5707963 + (c_box.y - alp.y);
			s_perim = mix(s_h, s_v, bx);
		}
		v_wake_base = vec2(s_perim * 0.14, sd_tr * 0.68);
	}
	vec3 vl = textureLod(vet_lun, track_uv, 0.0).rgb;
	float h = hb - vl.r * do_lun + vl.b * do_go_bun;

	// Sóng mũi dồn nước lên & rãnh nước lõm xuống ngay quanh bò/bừa trên phần ngập nước!
	float in_water = smoothstep(0.015, -0.015, h - muc_nuoc);
	float heave = 0.0;
	if (in_water > 0.01) {
		if (bo_0.z >= 0.35) heave += song_kelvin_vert(lp, bo_0, bo_0_dir, TIME, 1.0) * 0.014;
		if (bua_0.z >= 0.35) heave += song_kelvin_vert(lp, bua_0, bua_0_dir, TIME, 1.25) * 0.018;
		if (bo_1.z >= 0.35) heave += song_kelvin_vert(lp, bo_1, bo_1_dir, TIME, 1.0) * 0.014;
		if (bua_1.z >= 0.35) heave += song_kelvin_vert(lp, bua_1, bua_1_dir, TIME, 1.25) * 0.018;
		heave = clamp(heave, -0.018, 0.024) * in_water;
	}
	float y_hien = max(h, muc_nuoc - 0.004 + heave);
	VERTEX.y += y_hien;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Dữ liệu vết lún động 3 kênh (R = rãnh lún, G = sóng nước/bùn khuấy tan dần, B = gờ bùn nổi)
	// Đọc đúng textureSize(vet_lun, 0) để độ sâu rãnh bùn sắc nét 100% ở cả 1024x512 (PC) lẫn 512x256 (Mobile)!
	vec2 px = 1.0 / max(vec2(textureSize(vet_lun, 0)), vec2(64.0));
	vec3 vl = texture(vet_lun, track_uv).rgb;
	float lun = vl.r;
	float song = vl.g;
	float berm = vl.b;
	float h0 = v_h_base - lun * do_lun + berm * do_go_bun;

	// Gradient phân giải cao 3-tap forward-diff: bỏ qua 2 tap láng giềng khi nằm ngoài vành đai vết cày!
	vec2 grad_lun = vec2(0.0);
	vec2 grad_song = vec2(0.0);
	if (abs(v_wake_base.y) < 6.4 || (lun + song + berm) > 0.004) {
		vec3 vx1 = texture(vet_lun, track_uv + vec2(px.x, 0.0)).rgb;
		vec3 vz1 = texture(vet_lun, track_uv + vec2(0.0, px.y)).rgb;
		float d_0 = lun - berm * 0.34;
		float d_x1 = vx1.r - vx1.b * 0.34;
		float d_z1 = vz1.r - vz1.b * 0.34;
		grad_lun = vec2(d_x1 - d_0, d_z1 - d_0) * 4.55;
		grad_song = vec2(vx1.g - song, vz1.g - song) * 2.9;
	}

	// Tối ưu băng thông GTX 1650: n_macro lấy từ vertex, chỉ đọc tex_uot_nr / uot_ah2 / tex_kho_* khi cần!
	vec3 cam_diff = CAMERA_POSITION_WORLD - wp;
	float dist_cam = length(cam_diff);
	vec4 uot_ah = texture(tex_uot_ah, lp * 0.24);
	float n_macro = v_n_macro;
	float n_micro = texture(nhieu, lp * 0.55).r;

	// Micro-height giúp mép nước tự nhiên bám quanh từng mô bùn mềm
	float h_chi_tiet = h0 + (uot_ah.a - 0.5) * 0.032 + (n_micro - 0.5) * 0.012;
	float do_sau_nuoc = muc_nuoc - h_chi_tiet;

	// Chuyển trạng thái vật lý: đất sét ẩm -> viền mao dẫn ướt -> bùn sìn mịn -> mặt nước phù sa đục
	float am = smoothstep(0.18, -0.008, h_chi_tiet - muc_nuoc);
	am = max(am, smoothstep(0.05, 0.30, max(lun, berm * 0.55)));
	float wet_rim = smoothstep(0.048, 0.0, abs(do_sau_nuoc)) * (1.0 - smoothstep(0.0, 0.018, do_sau_nuoc));
	float nhao = max(smoothstep(0.055, -0.008, h_chi_tiet - muc_nuoc), smoothstep(0.28, 0.82, max(berm, lun * 0.7)) * 0.58);
	float mat_nuoc = smoothstep(-0.003, 0.018, do_sau_nuoc);

	// Anti-tiling & normal bùn ướt: bỏ qua tap 2K dưới mặt nước sâu & anti-tiling ở tiền cảnh gần <15m!
	vec4 uot_nr = vec4(0.5, 0.5, 1.0, 0.62);
	if (mat_nuoc < 0.94) {
		uot_nr = texture(tex_uot_nr, lp * 0.20);
		if (mat_nuoc < 0.72 && dist_cam > 15.0) {
			vec2 lp_rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80)) * lp * 0.13 + vec2(0.37, 0.71);
			vec4 uot_ah2 = texture(tex_uot_ah, lp_rot);
			uot_ah = mix(uot_ah, uot_ah2, 0.34);
		}
	}

	vec4 kho_ah = vec4(0.32, 0.27, 0.21, 0.5);
	vec4 kho_nr = vec4(0.5, 0.5, 1.0, 0.86);
	if (am < 0.88 && mat_nuoc < 0.82) {
		kho_ah = texture(tex_kho_ah, lp * 0.24);
		kho_nr = texture(tex_kho_nr, lp * 0.24);
	}

	// Màu bùn PBR (đất sét phù sa nâu-xám mềm An Giang, không vảy bạc) + tối ẩm viền thấm mao dẫn quanh vũng nước
	vec3 alb_kho = kho_ah.rgb * vec3(0.70, 0.64, 0.52) * (0.86 + 0.26 * n_macro);
	vec3 alb_uot = mix(uot_ah.rgb * vec3(0.58, 0.52, 0.42), mau_bun_am, 0.42) * (0.84 + 0.30 * n_macro);
	vec3 alb_bun = mix(alb_kho, alb_uot, clamp(am * 0.92 + 0.15, 0.0, 1.0));
	alb_bun *= mix(1.0, 0.56, max(nhao * 0.85, wet_rim * 0.76));
	alb_bun *= 1.0 - smoothstep(0.15, 0.85, lun) * 0.24;

	// Vụn rơm rạ & cỏ lún lấm tấm chìm nhẹ trên gò bùn nhô cao / mép bờ ruộng lúa vừa gặt
	float rom_mask = smoothstep(0.78, 0.91, n_micro) * (1.0 - nhao * 0.90) * (1.0 - mat_nuoc);
	alb_bun = mix(alb_bun, vec3(0.26, 0.21, 0.12), rom_mask * 0.38);

	// Pháp tuyến & nhám bùn lộ thiên: bỏ qua hoàn toàn khi mặt nước sâu phủ kín (mat_nuoc >= 0.999 -> mix(..., 1.0) bỏ qua n_bun/r_bun!)
	vec3 n_bun = vec3(0.0, 1.0, 0.0);
	float r_bun = 0.5;
	float spec_out = 0.3;
	if (mat_nuoc < 0.999) {
		vec3 n_macro_w = normalize(vec3(-v_dh_base.x + grad_lun.x, 1.0, -v_dh_base.y + grad_lun.y));
		vec2 nm_kho = (kho_nr.rg * 2.0 - 1.0) * 0.34;
		vec2 nm_uot = (uot_nr.rg * 2.0 - 1.0) * 0.36;
		vec2 nm_bun = mix(nm_kho, nm_uot, am);
		n_bun = normalize(n_macro_w + vec3(nm_bun.x, 0.0, nm_bun.y));

		float r_kho = clamp(kho_nr.a * 1.08, 0.76, 0.96);
		float r_uot = clamp(uot_nr.a * 0.74, 0.34, 0.60);
		r_bun = mix(r_kho, r_uot, am);
		float wet_sheen = max(nhao * 0.64, wet_rim * 0.82);
		r_bun = mix(r_bun, 0.14, wet_sheen);
		spec_out = mix(0.30, 0.56, max(nhao, wet_rim));
	}

	vec3 alb = alb_bun;
	vec3 n_cuoi = n_bun;
	float rough = r_bun;

	// Nhánh thủy động học + Beer-Lambert + sóng Kelvin + Fresnel nước: bỏ qua 100% trên bờ/mô bùn khô (mat_nuoc == 0)!
	if (mat_nuoc > 0.001) {
		float t = TIME;
		float att_rip = 1.0 / (1.0 + dist_cam * 0.018);

		vec2 wake_uv = v_wake_base - vec2(t * 0.032, 0.0);
		float n_eddy = texture(nhieu, wake_uv).r;

		vec3 wk = vec3(0.0);
		if (mat_nuoc > 0.02) {
			vec2 d_k; float r2_k;
			d_k = lp - bo_0.xy;  r2_k = dot(d_k, d_k); if (bo_0.z >= 0.35 && r2_k < 64.0) wk += song_kelvin_frag(d_k, r2_k, bo_0.z, bo_0_dir, t, 1.0);
			d_k = lp - bua_0.xy; r2_k = dot(d_k, d_k); if (bua_0.z >= 0.35 && r2_k < 64.0) wk += song_kelvin_frag(d_k, r2_k, bua_0.z, bua_0_dir, t, 1.25) * 1.15;
			d_k = lp - bo_1.xy;  r2_k = dot(d_k, d_k); if (bo_1.z >= 0.35 && r2_k < 64.0) wk += song_kelvin_frag(d_k, r2_k, bo_1.z, bo_1_dir, t, 1.0);
			d_k = lp - bua_1.xy; r2_k = dot(d_k, d_k); if (bua_1.z >= 0.35 && r2_k < 64.0) wk += song_kelvin_frag(d_k, r2_k, bua_1.z, bua_1_dir, t, 1.25) * 1.15;
		}

		float d_pos = max(do_sau_nuoc, 0.0);
		vec3 transmit = exp(-d_pos * vec3(22.0, 31.0, 46.0));
		vec3 silt_body = mau_phu_sa * vec3(1.26, 1.22, 1.12) * (0.86 + 0.26 * n_macro);
		vec3 nuoc_col = mix(silt_body, alb_bun * 0.86, transmit * 0.72);
		// Làm nổi bật rãnh cày sẫm và gờ bùn đùn nổi xuyên qua lớp nước nông sau 10 răng bừa
		float shallow_vis = 1.0 - smoothstep(0.0, 0.14, d_pos);
		nuoc_col *= 1.0 - smoothstep(0.12, 0.78, lun) * (0.16 + 0.16 * shallow_vis);
		nuoc_col = mix(nuoc_col, alb_uot * 1.08, smoothstep(0.14, 0.70, berm) * shallow_vis * 0.60);
		float khuay = clamp(song * 0.98 + wk.z * 0.68, 0.0, 1.0);
		float xoan_sin = smoothstep(0.14, 0.86, n_eddy * 0.78 + n_micro * 0.22);
		float silt_streak = 0.74 + 0.26 * xoan_sin;
		nuoc_col = mix(nuoc_col, mau_sin_khuay * (0.94 + 0.22 * xoan_sin), clamp(khuay * 0.84 * silt_streak, 0.0, 0.88));
		float bot = clamp(smoothstep(0.22, 0.82, song) * 0.72 + wk.z * 0.78, 0.0, 1.0)
			* smoothstep(0.32, 0.76, n_eddy * 0.76 + n_micro * 0.24) * mat_nuoc;
		nuoc_col = mix(nuoc_col, vec3(0.54, 0.45, 0.33), bot * 0.56);
		alb = mix(alb_bun, nuoc_col, mat_nuoc);

		float wind_streak = 0.5;
		if (mat_nuoc > 0.02) {
			wind_streak = smoothstep(0.25, 0.82, n_macro * 0.55 + n_eddy * 0.45);
			vec2 gon_gio = gon_mao_dan_nuoc(lp, t, att_rip) * (0.72 + 0.88 * wind_streak + khuay * 1.25);
			vec2 gon = gon_gio + wk.xy + grad_song * 0.24;
			float shallow_bump = (1.0 - smoothstep(0.0, 0.15, d_pos)) * 0.68;
			vec3 n_nuoc = normalize(vec3(-gon.x + grad_lun.x * shallow_bump, 1.0, -gon.y + grad_lun.y * shallow_bump));
			n_cuoi = (mat_nuoc >= 0.999) ? n_nuoc : normalize(mix(n_bun, n_nuoc, mat_nuoc));
		}

		// Schlick Fresnel chuẩn vật lý nước (IOR 1.333 -> F0 = 0.02, tính lũy thừa 5 bằng nhân chính xác!)
		vec3 v_world = cam_diff / max(dist_cam, 1e-4);
		float ndv = clamp(dot(n_cuoi, v_world), 0.0, 1.0);
		float f1 = 1.0 - ndv;
		float f2 = f1 * f1;
		float fres = 0.02 + 0.98 * (f2 * f2 * f1);

		float r_calm = mix(0.032, 0.068, wind_streak * att_rip);
		float wake_turb = clamp(khuay * 0.84 * (0.78 + 0.22 * xoan_sin) + bot * 0.60, 0.0, 1.0);
		float r_nuoc = mix(mix(r_calm, 0.018, fres), 0.42, wake_turb);
		rough = mix(r_bun, r_nuoc, mat_nuoc);
		spec_out = mix(spec_out, mix(0.56 + 0.40 * fres, 0.26, wake_turb * 0.80), mat_nuoc);
	}

	// Lớp tráng nước 2 thùy vật lý (Clearcoat) phủ trên mặt bùn sìn nhám & viền thấm mao dẫn -> độ bóng sâu như bùn thật Tri Tôn!
	float cc_mud = clamp(max(nhao * 0.62, wet_rim * 0.88), 0.0, 0.90);
	float cc_water = mix(0.85, 0.20, clamp(song * 0.85, 0.0, 1.0));
	ALBEDO = alb;
	ROUGHNESS = rough;
	SPECULAR = spec_out;
	CLEARCOAT = mix(cc_mud, cc_water, mat_nuoc);
	CLEARCOAT_ROUGHNESS = mix(mix(0.24, 0.09, wet_rim), 0.028, mat_nuoc);
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(n_cuoi, 0.0))).xyz);
	AO = mix(1.0, 0.54, smoothstep(0.08, 0.78, lun) * (1.0 - mat_nuoc));
	AO_LIGHT_AFFECT = 0.42;
}
