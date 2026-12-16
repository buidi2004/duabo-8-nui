// Nước phù sa An Giang chuẩn vật lý: Schlick Fresnel (nhìn thẳng thấy bùn đục sẫm, nhìn nghiêng phản chiếu gương SSR),
// sóng gió nhiều tầng, vòng sóng lan + bọt quanh 2 đôi bò, 2 bừa và mép bờ ruộng.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://thu_tuc/shaders/nhieu.gdshaderinc"

uniform vec3 mau_nuoc_sau : source_color = vec3(0.048, 0.039, 0.024);
uniform vec3 mau_nuoc_can : source_color = vec3(0.105, 0.084, 0.050);
uniform vec3 mau_bot : source_color = vec3(0.76, 0.68, 0.54);
uniform sampler2D tex_nhieu : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D vet_lun : hint_default_black, filter_linear;
uniform vec4 vet_lun_rect = vec4(-75.0, -35.0, 150.0, 70.0);
uniform vec4 bo_0 = vec4(999.0, 999.0, 0.0, 0.0);
uniform vec4 bo_1 = vec4(999.0, 999.0, 0.0, 0.0);
uniform vec4 bua_0 = vec4(999.0, 999.0, 0.0, 0.0);
uniform vec4 bua_1 = vec4(999.0, 999.0, 0.0, 0.0);

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Sóng rẽ chữ V Kelvin + vệt bọt phù sa kéo dài theo ĐÚNG hướng chạy (nguon.xy = pos, z = speed, w = heading yaw rad)!
vec3 vong_song(vec2 p, vec4 nguon, float t) {
	vec2 d = p - nguon.xy;
	float r = length(d);
	if (r > 15.0 || nguon.z < 0.2) return vec3(0.0);
	float spd_f = clamp(nguon.z / 7.5, 0.0, 1.35);
	vec2 fwd = vec2(cos(nguon.w), sin(nguon.w));
	vec2 side = vec2(-fwd.y, fwd.x);
	float along = dot(d, fwd);      // >0 phía trước mũi, <0 phía sau đuôi
	float lat = abs(dot(d, side));  // khoảng cách ngang tới trục chạy
	float back = max(-along, 0.0);

	// 1) Sóng rẽ chữ V Kelvin 2 cánh tỏa xiên ~20° ra sau + sóng nén nhẹ phía trước mũi
	float arm_lat = 0.52 + back * 0.38;
	float dist_arm = abs(lat - arm_lat);
	float v_mask = smoothstep(-0.85, 0.65, -along) * exp(-back * 0.18) * exp(-dist_arm * 0.95);
	vec2 arm_dir = normalize(side * sign(dot(d, side) + 1e-4) * 0.92 - fwd * 0.38);
	float v_wave = (cos(dist_arm * 6.4 - t * 12.0 + back * 1.2) * 0.165 + cos(dist_arm * 11.5 - t * 17.0) * 0.068) * v_mask * spd_f;

	// 2) Vòng sóng dập dềnh cục bộ ngay quanh 8 móng & giàn bừa
	vec2 rad_dir = d / max(r, 0.05);
	float near_env = exp(-r * 0.40) * smoothstep(9.5, 2.5, r) * spd_f;
	float near_wave = cos(r * 6.4 - t * 12.2) * 0.095 * near_env;

	// 3) Vệt bọt phù sa dạng ren tơ mảnh (tập trung ở mũi & 2 cánh sóng V -> KHÔNG che luống 10 răng bừa ở giữa!)
	float bow_foam = smoothstep(1.35, 0.20, r) * 0.82;
	float arm_foam = v_mask * smoothstep(0.42, 0.05, dist_arm) * 0.80;
	float edge_foam = smoothstep(-0.3, 0.4, -along) * smoothstep(9.0, 0.8, back) * smoothstep(0.55, 0.12, abs(lat - 0.92)) * 0.48;
	float n_lac = noise2(p * 5.2 - fwd * t * 1.8) * 0.58 + noise2(p * 12.0 - fwd * t * 2.6) * 0.42;
	float lacy = smoothstep(0.54, 0.88, n_lac);
	float foam = clamp((bow_foam * (0.35 + 0.65 * lacy) + arm_foam * (0.28 + 0.72 * lacy) + edge_foam * lacy) * spd_f, 0.0, 0.90);

	return vec3(arm_dir * v_wave + rad_dir * near_wave, foam);
}

// Luống 10 răng bừa song song (bước 13cm chuẩn răng bừa thật!) & 2 gờ bùn đẩy nổi bám đúng sau đuôi giàn bừa
vec4 ranh_bua_truc_tiep(vec2 p, vec4 bua, float t, out vec2 comb_grad) {
	comb_grad = vec2(0.0);
	vec2 d = p - bua.xy;
	float r = length(d);
	if (r > 13.5 || bua.z < 0.2) return vec4(0.0);
	vec2 fwd = vec2(cos(bua.w), sin(bua.w));
	vec2 side = vec2(-fwd.y, fwd.x);
	float along = dot(d, fwd);
	float s_lat = dot(d, side);
	float lat = abs(s_lat);
	float back = max(-along, 0.0);
	float spd_f = clamp(bua.z / 7.5, 0.0, 1.25);
	float wake_len = smoothstep(-0.15, 0.45, -along) * smoothstep(12.5, 1.2, back) * spd_f;
	if (wake_len < 0.005) return vec4(0.0);
	// 10 rãnh răng bừa song song (bước 13cm) có độ uốn lượn tự nhiên của bùn nhão (không kẻ thẳng như thước!)
	float in_comb = smoothstep(0.70, 0.55, lat) * wake_len;
	float org_wob = (noise2(p * 1.85) - 0.5) * 1.15 + sin(back * 1.35 - t * 0.7) * 0.32;
	float phase = s_lat * 48.3 + org_wob;
	float rib = 0.5 + 0.5 * cos(phase); // 1 = sống bùn cạo giữa 2 răng, 0 = khe rãnh nước sâu do răng cày!
	float berm_wob = 0.82 + (noise2(p * 1.4 + vec2(3.1, 1.7)) - 0.5) * 0.12;
	float berm = exp(-pow((lat - berm_wob) / 0.18, 2.0)) * wake_len;
	float berm_slope = -(lat - berm_wob) / 0.18 * sign(s_lat + 1e-4) * berm;
	comb_grad = side * (-sin(phase) * 0.095 * in_comb + berm_slope * 0.092);
	return vec4(in_comb, rib, berm, wake_len);
}

void fragment() {
	vec2 p = wp.xz;
	float t = TIME;
	float dist = length(CAMERA_POSITION_WORLD - wp);
	// Suy giảm sóng theo khoảng cách + hướng sóng chéo đa góc -> XÓA SẠCH lỗi ô vuông mosaic khi nhìn từ trên cao!
	float att = 1.0 / (1.0 + dist * 0.036);
	float att_far = smoothstep(145.0, 18.0, dist);
	vec2 g = vec2(0.0);
	g += vec2(cos(dot(p, vec2(1.12, 0.68)) + t * 1.15), sin(dot(p, vec2(-0.74, 1.08)) + t * 0.95)) * (0.011 * att_far);
	g += vec2(cos(dot(p, vec2(2.65, -1.85)) + t * 1.95), cos(dot(p, vec2(1.75, 2.55)) + t * 1.75)) * (0.0075 * att);
	if (dist < 56.0) {
		g += vec2(cos(dot(p, vec2(7.3, -5.1)) + t * 3.2), cos(dot(p, vec2(4.7, 6.3)) + t * 2.8)) * 0.0042 * att;
		g += vec2(cos(dot(p, vec2(15.1, 11.7)) + t * 4.8), cos(dot(p, vec2(-13.3, 14.9)) + t * 4.2)) * 0.0020 * att;
	}

	float foam = 0.0;
	float comb_mask = 0.0;
	float comb_rib = 0.0;
	float wake_berm = 0.0;
	if (dist < 78.0) {
		vec3 w0 = vong_song(p, bo_0, t);
		vec3 w1 = vong_song(p, bo_1, t);
		vec3 w2 = vong_song(p, bua_0, t);
		vec3 w3 = vong_song(p, bua_1, t);
		g += w0.xy + w1.xy + w2.xy * 1.12 + w3.xy * 1.12;
		foam = w0.z + w1.z + w2.z * 1.05 + w3.z * 1.05;
		if (dist < 38.0) {
			vec2 cg0, cg1;
			vec4 rb0 = ranh_bua_truc_tiep(p, bua_0, t, cg0);
			vec4 rb1 = ranh_bua_truc_tiep(p, bua_1, t, cg1);
			g += (cg0 + cg1) * att;
			if (rb0.x >= rb1.x) {
				comb_mask = rb0.x;
				comb_rib = rb0.y;
			} else {
				comb_mask = rb1.x;
				comb_rib = rb1.y;
			}
			wake_berm = clamp(rb0.z + rb1.z, 0.0, 1.0);
		}
	}

	// Bọt lăn tăn mềm dọc mép bờ oval bo góc (R=21m — chỉ tính noise2 trong tầm < 65m để giữ >60 FPS 1080p!)
	float shore_foam = 0.0;
	if (dist < 65.0) {
		vec2 q_ov = abs(p) - vec2(54.0, 14.0);
		float sd_ov = length(max(q_ov, 0.0)) + min(max(q_ov.x, q_ov.y), 0.0) - 21.0;
		shore_foam = (1.0 - smoothstep(0.0, 1.8, abs(sd_ov))) * smoothstep(-3.0, 0.5, sd_ov) * smoothstep(0.38, 0.78, noise2(p * 2.8 + t * 0.18)) * 0.32;
	}
	foam = clamp(foam + shore_foam, 0.0, 0.88);

	// Đọc độ sâu rãnh lún & gờ bùn 1024x512 ngay dưới mặt nước + pháp tuyến nổi khối 3-tap cho gờ bùn/luống cày (giữ 100% SSR gương!)
	vec2 vuv = (p - vet_lun_rect.xy) / vet_lun_rect.zw;
	bool in_vl = (vuv.x > 0.005 && vuv.x < 0.995 && vuv.y > 0.005 && vuv.y < 0.995);
	vec2 lv = in_vl ? textureLod(vet_lun, vuv, 0.0).rg : vec2(0.0);
	vec3 ns_w = texture(tex_nhieu, p * 0.016).rgb;
	vec2 q_ln = abs(p) - vec2(43.0, 7.0);
	float sd_ln = length(max(q_ln, 0.0)) + min(max(q_ln.x, q_ln.y), 0.0) - 13.0;
	float lane_w = 1.0 - smoothstep(1.4, 4.2, abs(sd_ln));
	float inner_dip = smoothstep(-2.0, -7.5, sd_ln) * 0.040;
	float y_mud = -0.180 + (ns_w.r - 0.5) * 0.084 + (ns_w.g - 0.5) * 0.045 - lane_w * 0.115 - inner_dip - lv.x * 0.20 + lv.y * 0.135;
	float w_depth = max(-0.14 - y_mud, 0.0);
	float beer_trans = exp(-w_depth * 6.8);
	// Vector pháp tuyến vuông góc với trục đường đua oval (tạo luống 10 răng bừa song song 13cm cực sắc nét, 0 vết đốm dầu!)
	vec2 s_sgn = vec2(p.x >= 0.0 ? 1.0 : -1.0, p.y >= 0.0 ? 1.0 : -1.0);
	vec2 q_pos = max(q_ln, vec2(0.0));
	vec2 grad_sd = (length(q_pos) > 0.001) ? (normalize(q_pos) * s_sgn) : ((q_ln.x > q_ln.y) ? vec2(s_sgn.x, 0.0) : vec2(0.0, s_sgn.y));
	float rut_dark = smoothstep(0.06, 0.50, lv.x);
	float berm_hi = smoothstep(0.08, 0.48, lv.y);
	float close_rut = smoothstep(30.0, 3.5, dist);
	// Pháp tuyến rãnh cày & gờ bùn dùng bước lấy mẫu mượt 0.38m + giới hạn nghiêm ngặt (±0.13 -> XÓA SẠCH vòng cầu vồng 8-bit!)
	if (in_vl && dist < 40.0 && (lv.x > 0.03 || lv.y > 0.03)) {
		vec2 du = vec2(0.38 / vet_lun_rect.z, 0.0);
		vec2 dv = vec2(0.0, 0.38 / vet_lun_rect.w);
		vec2 lvR = textureLod(vet_lun, vuv + du, 0.0).rg;
		vec2 lvU = textureLod(vet_lun, vuv + dv, 0.0).rg;
		float r0 = lv.y * 0.12 - lv.x * 0.15;
		float rR = lvR.y * 0.12 - lvR.x * 0.15;
		float rU = lvU.y * 0.12 - lvU.x * 0.15;
		vec2 g_vl = clamp(vec2(rR - r0, rU - r0) * 1.15, vec2(-0.13), vec2(0.13));
		g += g_vl * att * (0.45 + 0.55 * beer_trans);
		// Luống cào song song 10 răng bừa (bước 13cm = sin(sd_ln * 48.0)) đổ bóng & bắt nắng xiên trực tiếp trên bề mặt!
		float tine_slope = cos(sd_ln * 48.0) * 0.072 * rut_dark * close_rut;
		g += grad_sd * tine_slope;
	}
	// Chặn biên độ tổng độ dốc pháp tuyến (tránh lật phản chiếu cầu vồng ở mọi góc nhìn!)
	g = clamp(g, vec2(-0.34), vec2(0.34));

	vec3 nw = normalize(vec3(-g.x, 1.0, -g.y));
	vec3 nv = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	NORMAL = nv;

	// Schlick Fresnel chuẩn vật lý (nước n=1.333 -> F0=0.02)
	float ndv = clamp(dot(nv, VIEW), 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);

	// Tầng quang học phù sa sắc nét: luống 10 răng bừa đếm được từng rãnh + 2 sống gờ bùn ướt nâu đất nổi phá bóng gương!
	float silt = ns_w.g * 0.60 + ns_w.b * 0.40;
	float tine_stripe = (0.5 + 0.5 * sin(sd_ln * 48.0)) * rut_dark * close_rut;
	float berm_tot = clamp(max(berm_hi * 0.85, wake_berm), 0.0, 1.0);
	vec3 wet_clay_ridge = vec3(0.22, 0.152, 0.082) * (0.85 + 0.30 * ns_w.b);
	vec3 deep_groove_col = vec3(0.014, 0.011, 0.008);
	vec3 bed_mud = mix(vec3(0.058, 0.044, 0.026), wet_clay_ridge, clamp(berm_tot * 1.25 + silt * 0.20, 0.0, 1.0));
	// Kẽ rãnh 10 răng bừa tối sâu xen kẽ sống bùn cạo ấm sáng rõ nét cả trên vết lưu lẫn ngay sau đuôi bừa!
	vec3 rut_col = mix(deep_groove_col, vec3(0.145, 0.102, 0.054), tine_stripe * 0.90);
	bed_mud = mix(bed_mud, rut_col, rut_dark * 0.85);
	vec3 deep_col = mix(mau_nuoc_sau, mau_nuoc_can, silt * 0.45 + shore_foam * 0.70);
	float vis_mud = clamp(max(beer_trans, berm_tot * 0.85) * (1.0 - fresnel * 0.52), 0.0, 0.94);
	vec3 col = mix(deep_col, bed_mud, vis_mud);
	// Áp trực tiếp 10 luống cào song song & 2 gờ bùn đẩy nổi sau đuôi bừa (phá phản chiếu gương quá gắt để đọc rõ luống!)
	float comb_k = comb_mask * close_rut;
	vec3 comb_col = mix(deep_groove_col, wet_clay_ridge * 0.88, smoothstep(0.28, 0.78, comb_rib));
	col = mix(col, comb_col, comb_k * 0.76);
	col = mix(col, wet_clay_ridge, wake_berm * close_rut * 0.82);

	float far_rough = mix(0.022, 0.095, smoothstep(28.0, 130.0, dist));
	float shallow_meniscus = smoothstep(0.022, 0.002, w_depth);
	// Gờ bùn & sống bùn cạo giữa các răng bừa có độ nhám bùn ướt thực (0.28..0.36), kẽ rãnh đọng nước giữ bóng 0.04!
	float mud_rough_break = max(berm_tot * 0.85, comb_k * smoothstep(0.38, 0.82, comb_rib) * 0.75) * close_rut;
	ALBEDO = mix(col, mau_bot, foam * 0.76);
	ROUGHNESS = mix(mix(mix(far_rough, 0.014, fresnel), 0.34, max(shallow_meniscus * 0.30, mud_rough_break)), 0.36, foam);
	SPECULAR = mix(0.58 + 0.36 * fresnel, 0.34, max(foam, mud_rough_break * 0.65));
	CLEARCOAT = (1.0 - max(foam * 0.80, mud_rough_break * 0.68)) * (0.48 + 0.42 * fresnel);
	CLEARCOAT_ROUGHNESS = mix(0.022, 0.14, max(shallow_meniscus, mud_rough_break));
}
