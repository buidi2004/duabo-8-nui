// Bùn sân đua PBR tối ưu cho GTX 1650: thay 25 vòng lặp fbm2/pixel bằng 1 texture nhiễu prebake (nhieu_bake.png)
// + Poly Haven brown_mud_02 / brown_mud_dry / muddy_tracks + vết lún động SubViewport.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_nhieu : filter_linear_mipmap, repeat_enable; // R=fbm thấp, G=fbm trung, B=hạt mịn
uniform sampler2D tex_bun_uot_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_bun_uot_nr : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_bun_kho_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_bun_kho_nr : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_vet_xe_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_vet_xe_nr : filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D vet_lun : hint_default_black, filter_linear;
uniform vec4 vet_lun_rect = vec4(-75.0, -35.0, 150.0, 70.0);

uniform vec2 duong_nua = vec2(56.0, 20.0);
uniform float duong_bo_goc = 13.0;
uniform float bien_do = 0.042;
uniform float do_lun_dong = 0.20;
uniform float do_go_bun = 0.135;

varying vec3 wp;

float sd_round_rect(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float cao_tinh(vec2 p) {
	vec3 ns = textureLod(tex_nhieu, p * 0.016, 0.0).rgb;
	float h = (ns.r - 0.5) * 2.0 * bien_do + (ns.g - 0.5) * 0.045;
	float sd = sd_round_rect(p, duong_nua, duong_bo_goc);
	float lane = 1.0 - smoothstep(1.4, 4.2, abs(sd));
	float ranh = sin(sd * 22.0) * 0.015 * lane;
	float coc = (ns.b - 0.5) * 0.04 * lane;
	// Lòng chảo giữa sân hạ êm -4cm dưới mặt nước -> tuyệt đối không lộ mảng vuông bùn nhô giữa sân!
	float inner_dip = smoothstep(-2.0, -7.5, sd) * 0.040;
	return h - lane * 0.115 + ranh + coc - inner_dip;
}

vec2 lay_lun(vec2 xz) {
	vec2 uv = (xz - vet_lun_rect.xy) / vet_lun_rect.zw;
	if (uv.x <= 0.005 || uv.x >= 0.995 || uv.y <= 0.005 || uv.y >= 0.995) return vec2(0.0);
	return textureLod(vet_lun, uv, 0.0).rg;
}

float cao_tong(vec2 p, out vec2 lv_out) {
	lv_out = lay_lun(p);
	return cao_tinh(p) - lv_out.x * do_lun_dong + lv_out.y * do_go_bun;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 lv;
	float h = cao_tong(wp.xz, lv);
	VERTEX.y += h;
	wp.y += h;
}

void fragment() {
	vec2 p = wp.xz;
	float dist = length(CAMERA_POSITION_WORLD - wp);
	vec4 ns = texture(tex_nhieu, p * 0.016);
	vec2 uv1 = p * 0.26;

	// Pháp tuyến hình học 3-tap forward-difference sắc nét (e=0.09m) TÍNH ĐỦ cả rãnh lún (-lv.x) lẫn gờ bùn đẩy nổi (+lv.y)!
	vec2 lvC;
	float h0 = cao_tong(p, lvC);
	vec3 nw_geo = vec3(0.0, 1.0, 0.0);
	if (dist < 38.0) {
		float e = 0.09;
		vec2 _lvR, _lvU;
		float hR = cao_tong(p + vec2(e, 0.0), _lvR);
		float hU = cao_tong(p + vec2(0.0, e), _lvU);
		nw_geo = normalize(vec3((h0 - hR) * 1.45, e, (h0 - hU) * 1.45));
	}

	float sd = sd_round_rect(p, duong_nua, duong_bo_goc);
	float lane = 1.0 - smoothstep(1.5, 6.0, abs(sd));
	// Bùn lún trong rãnh sẫm bóng ướt (đọng nước), đỉnh gờ bùn nổi lên đón nắng chiều ấm & cục đất thô!
	float berm_crest = smoothstep(0.14, 0.65, lvC.y);
	float cut_groove = smoothstep(0.12, 0.72, lvC.x);
	float uot = clamp(smoothstep(0.14, -0.02, h0) + lvC.x * 0.92 + lane * 0.36 + 0.54 - berm_crest * 0.14, 0.68, 1.0);
	float bong_nuoc = smoothstep(0.035, -0.055, h0) * (0.72 + 0.28 * cut_groove) * (1.0 - berm_crest * 0.55);

	vec4 uot_a = texture(tex_bun_uot_alb, uv1);
	vec4 uot_nr = texture(tex_bun_uot_nr, uv1);
	vec4 kho_a = (uot < 0.96 && dist < 38.0) ? texture(tex_bun_kho_alb, uv1 * 0.85) : uot_a * 1.15;
	vec4 trk_a = (lane > 0.02 && dist < 54.0) ? texture(tex_vet_xe_alb, uv1 * 0.7) : uot_a;
	vec4 trk_nr = (lane > 0.02 && dist < 38.0) ? texture(tex_vet_xe_nr, uv1 * 0.7) : uot_nr;

	vec3 alb = mix(kho_a.rgb, uot_a.rgb, uot);
	alb = mix(alb, trk_a.rgb * 0.72, lane * 0.45);
	alb *= mix(0.64, 0.28, uot);
	alb *= 0.80 + 0.40 * ns.g;
	// Lõi đất sét yếm khí mới bị răng bừa/móng bò xới sâu (nâu sẫm lạnh) vs gờ bùn đẩy nổi (nâu đất phù sa ấm!)
	vec3 subsoil_clay = vec3(0.052, 0.044, 0.034) * (0.75 + 0.50 * ns.b);
	vec3 berm_warm = alb * vec3(1.38, 1.24, 1.06);
	alb = mix(alb, subsoil_clay, cut_groove * 0.52);
	alb = mix(alb, berm_warm, berm_crest * 0.55);
	float rom = smoothstep(0.80, 0.90, ns.b) * (1.0 - uot);
	alb = mix(alb, vec3(0.32, 0.27, 0.14), rom * 0.35);

	// Vi gân cào răng bừa chạy dọc theo rãnh mới xới
	float tine_rib = sin(sd * 36.0 + ns.b * 4.5) * cut_groove * smoothstep(26.0, 5.0, dist);
	vec3 n_pbr = mix(uot_nr.rgb, trk_nr.rgb, lane * 0.4);
	vec3 tn = normalize(n_pbr * 2.0 - 1.0);
	float detail_fade = smoothstep(68.0, 10.0, dist);
	vec3 nw = normalize(nw_geo + vec3(tn.x + tine_rib * 0.16, 0.0, tn.y + tine_rib * 0.12) * (0.54 * detail_fade * (1.0 - bong_nuoc * 0.80)));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	float rough_pbr = uot_nr.a;
	float rough = mix(clamp(rough_pbr * 0.78, 0.42, 0.84), clamp(rough_pbr * 0.28, 0.13, 0.26), uot);
	rough = mix(rough, clamp(rough_pbr * 0.52, 0.28, 0.54), berm_crest * 0.48);
	rough = mix(rough, 0.055, bong_nuoc);

	ALBEDO = alb;
	ROUGHNESS = rough;
	SPECULAR = mix(0.45, 0.66, uot);
	CLEARCOAT = clamp(uot * 0.68 + cut_groove * 0.22 - berm_crest * 0.18, 0.25, 0.92);
	CLEARCOAT_ROUGHNESS = mix(0.26, 0.09, max(bong_nuoc, cut_groove));
}
