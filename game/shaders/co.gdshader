// Cờ ngũ sắc Phật giáo Khmer & dây cờ đuôi nheo lễ hội Sene Dolta:
// gió mùa Tây-Nam đồng bộ hướng quét toàn sân, sóng vải 3 hài + nếp chéo căng góc + vẩy đuôi mạnh,
// pháp tuyến đỉnh tính giải tích theo sóng gió, mép vải cũ tưa sờn & đường may 5 dải màu chân thật.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_vai_nor : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_nhieu : repeat_enable, filter_linear_mipmap;
uniform vec2 huong_gio = vec2(0.84, 0.54);
uniform float cuong_do_gio = 1.15;

varying float f;
varying float u_across;
varying flat float is_pole_flag;
varying vec3 wp;
varying float song_deriv;
varying float song_cross;

void vertex() {
	f = UV.y;             // 0 = mép cột/dây treo (cố định), 1 = mép tự do bay trong gió
	u_across = UV.x;      // 0..1 dọc chiều cao lá cờ hoặc chiều ngang đuôi nheo
	is_pole_flag = step(0.5, COLOR.a); // 1 = cờ ngũ sắc trên cột, 0 = cờ đuôi nheo treo dây

	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 wd = normalize(huong_gio);

	// Cơn gió mùa Tây-Nam quét liên tục qua toàn sân đua (đồng bộ hướng với sóng lúa)
	float gust_wave = sin(dot(w.xz, wd) * 0.048 - TIME * 1.45) * 0.60
		+ sin(dot(w.xz, vec2(-wd.y, wd.x)) * 0.105 - TIME * 2.35 + w.y * 0.24) * 0.40;
	float gust = (0.76 + 0.44 * gust_wave) * cuong_do_gio;

	float ph_base = w.x * 0.48 + w.z * 0.39;

	// Trục dọc hướng bay của lá cờ trong không gian cục bộ (kiểm tra độ dài TRƯỚC normalize để tránh NaN trên Mali-G77!)
	vec3 fly_raw = cross(vec3(0.0, 1.0, 0.0), NORMAL);
	float fly_l2 = dot(fly_raw, fly_raw);
	vec3 fly_axis = (fly_l2 > 1e-4) ? (fly_raw * inversesqrt(fly_l2)) : vec3(1.0, 0.0, 0.0);

	vec3 disp;
	float d_df;
	float d_du;
	if (is_pole_flag > 0.5) {
		// --- 1. Cờ ngũ sắc trên cột tre: sóng S sâu + nếp chéo căng từ góc trên cột xuống góc dưới đuôi + vẩy đuôi cao tần ---
		float p1 = TIME * 8.6 + ph_base - f * 7.2 + u_across * 1.35;
		float p2 = TIME * 15.2 + ph_base * 1.72 - f * 13.6 - u_across * 1.85;
		float p3 = TIME * 24.5 + ph_base * 2.40 - f * 21.5 + u_across * 2.60;
		float f_pos = max(f, 0.0);
		float env = (f_pos > 1e-4) ? pow(f_pos, 1.06) : 0.0;
		float amp = (0.34 * gust) * env;
		float wave_n = sin(p1) * 0.62 + sin(p2) * 0.26 + sin(p3) * 0.14 * f;
		float diag_fold = sin((f * 4.2 - u_across * 2.8) + TIME * 4.8 + ph_base) * 0.09 * env;
		float sway_slow = sin(TIME * 2.1 + ph_base * 0.65) * 0.16 * gust * f;
		d_df = (cos(p1) * -7.2 * 0.62 + cos(p2) * -13.6 * 0.26 + cos(p3) * -21.5 * 0.14 * f) * amp;
		d_du = (cos(p1) * 1.35 * 0.62 - cos(p2) * 1.85 * 0.26) * amp;
		float droop = (0.28 - 0.16 * clamp(gust, 0.2, 1.35)) * f * f;
		float pull_in = (abs(wave_n) * amp * 0.42) + (1.0 - clamp(gust * 0.85, 0.35, 1.15)) * 0.14 * f * f;
		float f_whip = (f_pos > 1e-4) ? pow(f_pos, 1.35) : 0.0;
		float tail_whip_y = (sin(p1 - 0.90) * 0.62 + sin(p2 - 0.45) * 0.38) * (0.20 * gust) * f_whip
			+ (gust - 0.76) * 0.18 * f;
		disp = NORMAL * (wave_n * amp + diag_fold + sway_slow)
			- fly_axis * pull_in
			+ vec3(0.0, -droop + tail_whip_y, 0.0);
	} else {
		// --- 2. Dây cờ đuôi nheo treo: cả dây rung nhẹ + từng lá bị gió đẩy nghiêng mạnh, xoắn mũi & vẩy lệch pha ---
		float pb1 = TIME * 11.0 + w.x * 2.15 + w.z * 1.65 - f * 6.8;
		float pb2 = TIME * 19.0 + w.x * 3.45 - f * 12.6 + u_across * 2.8;
		float cord_sway = sin(TIME * 2.6 + w.x * 0.14 + w.z * 0.14) * 0.045 * gust;
		float swing = (0.26 + 0.32 * gust) * f + cord_sway;
		float flut = (sin(pb1) * 0.62 + sin(pb2) * 0.38 * f) * (0.18 * gust) * f;
		float out_b = swing + flut;
		float lift_b = min(abs(out_b) * 0.46 * f, 0.32 * f) + sin(pb1 - 0.55) * 0.08 * gust * f;
		float twist_b = (0.15 * gust + sin(pb1 * 0.8 + u_across * 1.5) * 0.17 * gust) * f;
		disp = NORMAL * out_b + fly_axis * twist_b + vec3(0.0, lift_b, 0.0);
		d_df = (cos(pb1) * -6.8 * 0.62 + cos(pb2) * -12.6 * 0.38 * f) * 0.18 * gust * f;
		d_du = cos(pb2) * 2.8 * 0.38 * f * 0.18 * gust * f;
	}

	VERTEX += disp;
	song_deriv = clamp(d_df, -1.25, 1.25);
	song_cross = clamp(d_du, -0.70, 0.70);
	// Nghiêng pháp tuyến đỉnh trực tiếp theo trục bay thực tế -> ánh nắng đổ khối sáng/tối cực rõ trên mọi hướng cờ!
	NORMAL = normalize(NORMAL - fly_axis * (song_deriv * 0.85) + vec3(0.0, -song_cross * 0.65, 0.0));
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Mép cờ cũ tưa/rách nhẹ ngoài trời: chỉ sample tex_nhieu khi fray_edge > 0.48 (tiết kiệm 1 tap trên >95% pixel cờ!)
	float fray_edge = is_pole_flag > 0.5 ? smoothstep(0.935, 0.995, f) : smoothstep(0.89, 0.99, f);
	if (fray_edge > 0.48) {
		float fray_n = texture(tex_nhieu, vec2(u_across * 6.5 + wp.x * 0.35, f * 3.8 + wp.z * 0.35)).g;
		if (fray_edge * fray_n > 0.48) discard;
	}

	// COLOR.rgb ở không gian tuyến tính -> dịu sắc thành vải cotton nhuộm phơi nắng mưa cũ kỹ
	vec3 raw = COLOR.rgb;
	float lum = dot(raw, vec3(0.2126, 0.7152, 0.0722));
	vec3 col = mix(vec3(lum), raw, 0.60);

	// Đường chỉ may nối 5 dải màu trên cờ ngũ sắc + viền gập mép cũ
	float seam = is_pole_flag * smoothstep(0.45, 0.495, abs(fract(u_across * 5.0) - 0.5));
	col *= (1.0 - seam * 0.24);

	// Phai nắng loang không đều + vết bụi đất/ẩm mưa sậm màu gần đuôi cờ và cạnh dưới
	float fade = texture(tex_nhieu, wp.xz * 0.18 + vec2(u_across * 0.42, f * 0.52)).r;
	float grime = texture(tex_nhieu, vec2(f * 2.1, u_across * 2.1) + wp.xz * 0.24).g;
	float bleach = smoothstep(0.30, 0.88, fade) * (0.18 + 0.18 * f);
	col = mix(col, vec3(0.24, 0.21, 0.16), bleach);

	float hem = smoothstep(0.0, 0.08, f) * smoothstep(1.0, 0.86, f);
	float edge_wear = smoothstep(0.58, 1.0, f) * smoothstep(0.36, 0.82, grime);
	float bot_dirt = is_pole_flag * smoothstep(0.28, 0.0, u_across) * smoothstep(0.35, 0.80, grime);
	float fold_shade = clamp(0.82 + song_deriv * 0.24, 0.56, 1.18);
	col *= mix(0.72, 1.04, fade) * mix(0.72, 1.0, hem) * fold_shade;
	col = mix(col, col * vec3(0.52, 0.48, 0.40), clamp(edge_wear * 0.65 + bot_dirt * 0.45, 0.0, 0.78));

	// Nếp sóng gió + vân dệt vải cotton (Godot tự lật NORMAL cho mặt sau khi cull_disabled)
	vec3 vn = texture(tex_vai_nor, vec2(u_across * 4.5, f * 6.5) + wp.xz * 0.22).rgb * 2.0 - 1.0;
	vec3 n_mod = normalize(NORMAL + vec3(vn.x * 0.30 + song_cross * 0.45, vn.y * 0.30 + song_deriv * 0.52, 0.0));

	ALBEDO = col;
	ROUGHNESS = 0.93;
	SPECULAR = 0.12;
	NORMAL = n_mod;
	BACKLIGHT = col * 0.45;
}
