// Shader màn nước 3D uốn cong (Bow-Wave Curtain · Godot 4.8 Forward+ · ~188 tris / 1 DC · unshaded cực nhẹ!):
// - Dùng kết cấu bọt sóng tuần hoàn liền mạch 100% (0 sọc lặp, 0 đường nối mipmap!)
// - Quang học nước thật tính trực tiếp từ hướng MatTroi: gốc bùn sìn đậm -> ngọn sóng mỏng xuyên nắng vàng Mie
//   + phản xạ Fresnel ánh trời + hạt nắng lấp lánh s^48 trên gợn sóng, bỏ qua toàn bộ Forward+ PBR/Shadow/VolFog!
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform sampler2D tex_curtain : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 mau_nuoc_sin : source_color = vec3(0.52, 0.45, 0.35);
uniform vec3 mau_bot_sang : source_color = vec3(1.0, 0.99, 0.95);
uniform vec3 mau_troi_fresnel : source_color = vec3(0.95, 0.87, 0.74);
uniform vec3 mat_troi_dir = vec3(-0.68, 0.34, 0.65);
uniform vec3 mat_troi_mau = vec3(2.25, 1.84, 1.32);

instance uniform float cuong_do = 0.0;      // 0..1.45 tỉ lệ theo v^2 * độ sâu nước
instance uniform float truot = 0.0;         // -1..+1 lệch cánh ngoài cua theo bua_slip_angle
instance uniform float toc_do_cuon = 1.0;   // tốc độ cuộn dòng nước chảy lên ngọn
instance uniform float ty_le_bun = 0.35;    // 0 = vũng nước sâu bọt sáng, 1 = rãnh bùn đặc nâu sẫm!

varying float v_arc;
varying float v_edge;
varying float v_cam_dist;
varying flat float v_vis;
varying float v_side;
varying vec3 v_world_pos;
varying vec3 v_world_norm;

void vertex() {
	float v = COLOR.g; // 0 = sát mặt nước cạnh bừa, 1 = ngọn sóng đang uốn cong & xé tơi
	float wing_sign = (COLOR.r < 0.5) ? -1.0 : 1.0;
	float is_wing = COLOR.b;
	float power = clamp(cuong_do, 0.0, 1.45);
	v_vis = smoothstep(0.06, 0.26, power);
	v_arc = v;
	v_edge = UV.x;
	v_side = COLOR.r;

	if (v_vis < 0.005) {
		VERTEX = vec3(0.0);
		v_cam_dist = 99.0;
		v_world_pos = vec3(0.0);
		v_world_norm = vec3(0.0, 1.0, 0.0);
	} else {
		// Cánh ngoài cua bùng cao & mở rộng hơn rõ rệt theo lực ly tâm khi bừa trượt ngang
		float outer_k = 1.0 + max(wing_sign * truot * is_wing, 0.0) * 0.48 - max(-wing_sign * truot * is_wing, 0.0) * 0.16;
		float h_scale = (0.36 + 0.56 * power) * outer_k;
		float w_scale = (0.64 + 0.42 * power) * (0.90 + 0.20 * outer_k);

		// Sóng nhiễu thủy động lực dâng liên tục từ gốc lên ngọn để dải sóng sống động như nước thật
		float wave_ph = v * 10.5 - TIME * (11.5 + 8.0 * toc_do_cuon) + UV.x * 6.2 + COLOR.r * 2.7;
		float rip = sin(wave_ph) * 0.048 * v * power;
		float rip2 = cos(wave_ph * 1.62 - UV.x * 9.0) * 0.025 * v * power;

		vec3 pos = VERTEX;
		pos.x = mix(pos.x, pos.x * w_scale, v) + wing_sign * rip * is_wing + truot * 0.38 * v * v * (1.0 - is_wing);
		pos.y = max(pos.y * h_scale + rip2, 0.006);
		pos.z = pos.z * (0.76 + 0.30 * power) + rip * 0.48;
		VERTEX = pos;

		vec3 wp = (MODEL_MATRIX * vec4(pos, 1.0)).xyz;
		v_world_pos = wp;
		v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
		v_cam_dist = length(CAMERA_POSITION_WORLD - wp);
	}
}

void fragment() {
	float cam_fade = smoothstep(0.85, 1.75, v_cam_dist);
	if (v_vis < 0.01 || cam_fade < 0.01) {
		discard;
	}

	// Hai lớp bọt sóng tuần hoàn liền mạch trượt lệch tốc độ & lệch hướng chéo -> tuyệt đối không sọc, không seam mipmap!
	float flow_t = TIME * (2.3 + 2.2 * toc_do_cuon);
	vec2 uv1 = vec2(v_edge * 1.35 + v_arc * 0.18 + v_side * 0.31, v_arc * 1.15 - flow_t);
	vec2 uv2 = vec2(v_edge * 2.10 - v_arc * 0.24 + 0.43, v_arc * 1.65 - flow_t * 1.38 + 0.50);
	vec4 s1 = texture(tex_curtain, uv1);
	vec4 s2 = texture(tex_curtain, uv2);

	float sheet = clamp(s1.r * 0.72 + s2.r * 0.56 + s1.r * s2.r * 0.42, 0.0, 1.2);
	float drops = max(s1.g, s2.g * 0.92);
	float foam_lace = clamp(s1.b * 0.78 + s2.b * 0.65, 0.0, 1.0);

	vec3 n_geom = normalize(v_world_norm);
	if (!FRONT_FACING) {
		n_geom = -n_geom;
	}
	vec3 view_w = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	// Làm mờ mượt khi nhìn nghiêng song song mặt lưới (|N·V| -> 0) để triệt tiêu 100% cạnh giấy mỏng dạng dải ruy-băng!
	float view_edge_fade = smoothstep(0.08, 0.36, abs(dot(n_geom, view_w)));

	// Gốc sát mặt nước hòa mềm bằng nhiễu sóng (khử viền chân lưới thẳng!) -> viền xé răng cưa -> ngọn vỡ giọt!
	float root_in = smoothstep(0.02, 0.20, v_arc + (s1.r - 0.5) * 0.10);
	float edge_n = (s1.r - 0.5) * 0.30 + (s2.b - 0.5) * 0.16;
	float side_soft = smoothstep(0.04, 0.32, v_edge + edge_n) * smoothstep(0.96, 0.68, v_edge - edge_n);
	float tear_lo = mix(0.18, 0.76, v_arc * v_arc);
	float tear_hi = tear_lo + mix(0.28, 0.36, v_arc);
	float body_mask = smoothstep(tear_lo, tear_hi, sheet + drops * 0.38);
	float tip_fade = smoothstep(1.0, 0.66, v_arc);
	float mask = max(body_mask * tip_fade, drops * smoothstep(0.99, 0.54, v_arc) * 0.95);
	float alpha = mask * root_in * side_soft * view_edge_fade * v_vis * cam_fade * 0.82;
	if (alpha < 0.018) {
		discard;
	}

	// Pháp tuyến vi mô từ 2 lớp sóng để ánh nắng vỡ thành hàng trăm tia lấp lánh chạy trên mặt nước cong!
	float rip_x = (s1.a - 0.5) * 0.65 + (s1.r - s2.r) * 0.45;
	float rip_y = (s2.a - 0.5) * 0.55 + (s1.b - s2.b) * 0.35;
	vec3 n_w = normalize(n_geom + vec3(rip_x, rip_y, -rip_x * 0.45));

	vec3 sun_d = normalize(mat_troi_dir);

	// Quang học nước sục bọt khí thật: gốc sát mặt bùn đặc nâu đục nặng -> lên cao xé thành bọt phù sa vàng-trắng sáng rực!
	float mud_k = clamp(ty_le_bun, 0.0, 1.0);
	float root_mud = smoothstep(0.38, 0.02, v_arc);
	float thinness = smoothstep(0.10, 0.76, v_arc);
	float foam_k = clamp((foam_lace * (0.55 + 0.55 * thinness) + drops * 0.50 + smoothstep(0.36, 0.88, v_arc) * 0.44) * mix(1.04, 0.60, mud_k) * (1.0 - root_mud * 0.72), 0.0, 1.0);
	vec3 dark_mud_core = mau_nuoc_sin * vec3(0.50, 0.44, 0.36);
	vec3 silt_col = mix(mau_nuoc_sin, dark_mud_core, clamp(mud_k * 0.68 + root_mud * 0.65, 0.0, 1.0));
	vec3 crest_col = mix(mau_bot_sang, vec3(0.76, 0.66, 0.50), mud_k * 0.48);
	vec3 base_col = mix(silt_col, crest_col, foam_k);

	float ndl = dot(n_w, sun_d);
	float wrap_diff = clamp(ndl * 0.42 + 0.58, 0.0, 1.0);
	float bm = clamp(dot(-view_w, sun_d), 0.0, 1.0);
	float bm2 = bm * bm;
	float back_mie = bm2 * bm2;

	float ndv = clamp(abs(dot(n_w, view_w)), 0.0, 1.0);
	float f1 = 1.0 - ndv;
	float fres = f1 * f1 * f1;

	vec3 h_w = normalize(sun_d + view_w);
	float sp1 = clamp(abs(dot(n_w, h_w)), 0.0, 1.0);
	float sp2 = sp1 * sp1;
	float sp4 = sp2 * sp2;
	float sp16 = sp4 * sp4 * sp4 * sp4;
	float glint = sp16 * sp16 * sp16;

	// Tán xạ đa hướng bọt khí (sáng ngang/hơn vòm trời) + xuyên nắng vàng Mie + lóe giọt nắng s^48!
	vec3 backlit_tint = mix(vec3(1.0, 0.92, 0.76), vec3(1.0, 0.99, 0.95), foam_k);
	vec3 lit = base_col * (mau_troi_fresnel * (0.88 + 0.56 * fres) + mat_troi_mau * (0.68 * wrap_diff))
			+ backlit_tint * mat_troi_mau * (back_mie * (0.38 + 1.15 * thinness) * (0.55 + 0.45 * foam_k))
			+ mat_troi_mau * (sp16 * 0.28 + glint * 1.45 * (0.45 + 0.55 * max(foam_k, drops)));

	ALBEDO = lit;
	ALPHA = clamp(alpha, 0.0, 0.86);
}
