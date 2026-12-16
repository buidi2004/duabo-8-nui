// Kiến trúc An Giang PBR (Poly Haven CC0): ngói chùa Khmer, vữa tường miền Tây, gỗ nhà sàn/bừa/ách,
// mái tôn sóng xanh/đỏ đặc trưng Nam Bộ (COLOR.a ~ 0.25) và nhũ vàng chùa (COLOR.a = 1.0).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_ngoi_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_ngoi_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_ngoi_rgh : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_vua_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_vua_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_go_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_go_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_nhieu : filter_linear_mipmap, repeat_enable;

varying vec3 wp;
varying vec3 lp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lp = VERTEX;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Quy ước COLOR.a: 0.0 = vữa/ngói chùa, 0.25 = mái tôn sóng miền Tây, 0.50 = gỗ ván, 1.0 = nhũ vàng
	float gold = smoothstep(0.78, 0.96, COLOR.a);
	float is_wood = smoothstep(0.38, 0.54, COLOR.a) * (1.0 - gold);
	float is_tin = smoothstep(0.14, 0.24, COLOR.a) * (1.0 - smoothstep(0.30, 0.42, COLOR.a));

	vec3 an = abs(wn);
	vec2 uv = an.y > 0.52 ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
	float dist = length(CAMERA_POSITION_WORLD - wp);
	float detail_fade = smoothstep(115.0, 18.0, dist);

	float is_roof = smoothstep(0.28, 0.58, wn.y) * smoothstep(0.08, 0.25, COLOR.r - COLOR.b) * (1.0 - gold) * (1.0 - is_wood) * (1.0 - is_tin);

	// Tối ưu băng thông GTX 1650 (0% giảm chất lượng): chỉ lấy mẫu & tính nhánh vật liệu đúng loại pixel hiện tại!
	vec3 n_alb = vec3(0.5);
	vec3 n_nor = vec3(0.0, 0.0, 1.0);
	float n_rgh = 0.85;
	if (is_roof > 0.01) {
		n_alb = texture(tex_ngoi_alb, uv * 0.52).rgb;
		if (detail_fade > 0.001) {
			n_nor = texture(tex_ngoi_nor, uv * 0.52).rgb * 2.0 - 1.0;
		}
		n_rgh = texture(tex_ngoi_rgh, uv * 0.52).r;
	}

	bool need_vua = (is_roof < 0.99 && is_wood < 0.99 && is_tin < 0.99 && gold < 0.99);
	vec3 v_alb = vec3(0.72);
	vec3 v_nor = vec3(0.0, 0.0, 1.0);
	if (need_vua) {
		v_alb = texture(tex_vua_alb, uv * 0.35).rgb;
		if (detail_fade > 0.001) {
			v_nor = texture(tex_vua_nor, uv * 0.35).rgb * 2.0 - 1.0;
		}
	}

	vec3 g_alb = vec3(0.42);
	vec3 g_nor = vec3(0.0, 0.0, 1.0);
	if (is_wood > 0.01) {
		g_alb = texture(tex_go_alb, uv * 0.65).rgb;
		if (detail_fade > 0.001) {
			g_nor = texture(tex_go_nor, uv * 0.65).rgb * 2.0 - 1.0;
		}
	}

	float macro = texture(tex_nhieu, wp.xz * 0.055).r;
	float weather = texture(tex_nhieu, uv * 0.18).g;
	float fine = texture(tex_nhieu, uv * 1.15).r;
	float rain_streak = texture(tex_nhieu, vec2((an.x > an.z ? wp.z : wp.x) * 1.25, wp.y * 0.14)).b;
	float vert_face = 1.0 - smoothstep(0.45, 0.82, an.y);
	float streak_v = (need_vua || is_wood > 0.01) ? (vert_face * smoothstep(0.30, 0.78, rain_streak * 0.72 + weather * 0.36)) : 0.0;

	// Tường vôi/cột gạch cũ miền Tây: chỉ tính khi pixel thuộc lớp vữa/tường (và chỉ tính lưới gạch khi brick_peel > 0!)
	vec3 c_vua = vec3(0.0);
	if (need_vua) {
		c_vua = COLOR.rgb * (0.44 + 0.56 * v_alb) * mix(0.70, 1.00, macro);
		float peel = smoothstep(0.50, 0.78, weather * 0.62 + fine * 0.46);
		c_vua = mix(c_vua, vec3(0.080, 0.072, 0.058) * (0.65 + 0.5 * v_alb), peel * 0.54);
		float brick_field = weather * 0.58 + fine * 0.46 + smoothstep(2.4, 0.3, lp.y) * 0.16;
		float brick_peel = vert_face * smoothstep(0.71, 0.76, brick_field);
		float brick_rim = vert_face * smoothstep(0.67, 0.71, brick_field) * (1.0 - brick_peel);
		c_vua = mix(c_vua, c_vua * 0.50, brick_rim * 0.78);
		if (brick_peel > 0.001 && detail_fade > 0.001) {
			vec2 buv = vec2((an.x > an.z ? wp.z : wp.x) * 4.4, wp.y * 10.8);
			float brow = floor(buv.y);
			vec2 bcell = vec2(buv.x + mod(brow, 2.0) * 0.5, buv.y);
			vec2 bf = fract(bcell);
			float b_mortar = step(0.08, bf.x) * step(bf.x, 0.92) * step(0.14, bf.y) * step(bf.y, 0.86);
			float b_rnd = fract(sin(dot(floor(bcell), vec2(12.9898, 78.233))) * 43758.5453);
			vec3 b_col = mix(vec3(0.08, 0.074, 0.062), mix(vec3(0.14, 0.042, 0.017), vec3(0.24, 0.072, 0.028), b_rnd), b_mortar);
			c_vua = mix(c_vua, b_col * (0.72 + 0.45 * v_alb), brick_peel * 0.86);
		}
		c_vua *= mix(1.0, 0.46, streak_v * 0.76);
	}

	// Mái ngói chùa Khmer & mái ngói cổ
	vec3 c_ngoi = vec3(0.0);
	float roof_moss = 0.0;
	if (is_roof > 0.01) {
		c_ngoi = mix(COLOR.rgb * (0.48 + 0.72 * n_alb), n_alb * 0.76, 0.35) * mix(0.72, 1.06, macro);
		roof_moss = smoothstep(0.38, 0.78, weather * 0.70 + (1.0 - macro) * 0.34);
		c_ngoi = mix(c_ngoi, c_ngoi * vec3(0.36, 0.33, 0.28), smoothstep(0.30, 0.76, weather) * 0.62);
		c_ngoi = mix(c_ngoi, vec3(0.022, 0.034, 0.008), roof_moss * 0.58);
	}

	// Gỗ nhà sàn/cột hiên cũ kỹ
	vec3 c_go = vec3(0.0);
	if (is_wood > 0.01) {
		c_go = mix(COLOR.rgb * (0.42 + 0.72 * g_alb), g_alb * 0.52, 0.48) * mix(0.70, 1.02, macro);
		float wood_silver = smoothstep(0.48, 0.84, weather * 0.6 + fine * 0.45);
		c_go = mix(c_go, vec3(0.072, 0.066, 0.056), wood_silver * 0.44);
		c_go *= mix(1.0, 0.56, streak_v * 0.52);
	}

	// Mái tôn sóng miền Tây cũ (chỉ chạy sin/cos khi thuộc mái tôn!)
	vec3 c_ton = vec3(0.0);
	float tin_rust = 0.0;
	vec3 tin_nor = vec3(0.0, 0.0, 1.0);
	if (is_tin > 0.01) {
		float song_ton = sin(uv.x * 46.0);
		c_ton = COLOR.rgb * (0.68 + 0.16 * song_ton + 0.20 * (weather - 0.5));
		tin_rust = smoothstep(0.48, 0.80, weather * 0.70 + rain_streak * 0.38);
		c_ton = mix(c_ton, vec3(0.11, 0.030, 0.008), tin_rust * 0.78);
		if (detail_fade > 0.001) {
			tin_nor = vec3(cos(uv.x * 46.0) * 0.45, 0.0, 0.89);
		}
	}

	vec3 alb = mix(mix(mix(c_vua, c_ton, is_tin), c_go, is_wood), c_ngoi, is_roof);

	// Vết ố mưa ngập lũ + rêu xanh đen leo từ chân tường/chân cột lên 0..2.8 m + bóng ẩm dưới diềm mái
	float bot_zone = smoothstep(2.85, 0.0, lp.y);
	float grime = bot_zone * (0.44 + 0.28 * macro) * (1.0 - gold) * (1.0 - is_tin);
	float bot_moss = smoothstep(2.45, 0.0, lp.y) * smoothstep(0.30, 0.72, weather * 0.62 + rain_streak * 0.45) * (1.0 - gold) * (1.0 - is_tin) * (1.0 - is_roof);
	float mud_base = smoothstep(0.75, 0.0, lp.y) * (1.0 - gold) * (1.0 - is_roof);
	float eave_ao = smoothstep(2.4, 3.65, lp.y) * (1.0 - smoothstep(3.85, 4.6, lp.y)) * (0.34 + 0.22 * weather) * (1.0 - gold) * (1.0 - is_tin) * (1.0 - is_roof);
	float plaster_damp = (1.0 - is_roof) * (1.0 - is_wood) * (1.0 - is_tin) * (1.0 - gold);

	alb *= (1.0 - grime) * (1.0 - eave_ao) * mix(1.0, 0.80, plaster_damp);
	alb = mix(alb, vec3(0.020, 0.034, 0.007) * (0.68 + 0.55 * fine), bot_moss * 0.72);
	alb = mix(alb, vec3(0.042, 0.030, 0.018), mud_base * 0.55);
	// Nhũ vàng chùa cổ hơi xỉn phong hóa thời gian thay vì vàng mới chói
	if (gold > 0.001) {
		vec3 aged_gold = COLOR.rgb * (0.68 + 0.26 * macro) * mix(1.0, 0.62, smoothstep(0.50, 0.85, weather));
		alb = mix(alb, aged_gold, gold);
	}

	vec3 nw = wn;
	if (detail_fade > 0.001) {
		vec3 tn = mix(mix(mix(v_nor, tin_nor, is_tin), g_nor, is_wood), n_nor, is_roof);
		vec3 pert = an.y > 0.52 ? vec3(tn.x, 0.0, tn.y) : (an.x > an.z ? vec3(0.0, tn.y, tn.x) : vec3(tn.x, tn.y, 0.0));
		nw = normalize(wn + pert * (0.58 * detail_fade * (1.0 - gold * 0.65)));
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	ALBEDO = alb;
	METALLIC = max(gold * 0.76, is_tin * 0.36 * (1.0 - tin_rust * 0.8));
	float base_r = mix(mix(0.89, clamp(n_rgh * 0.88 + roof_moss * 0.15, 0.54, 0.94), is_roof), 0.48 + 0.36 * max(weather, tin_rust), is_tin);
	base_r = mix(base_r, 0.92, is_wood);
	ROUGHNESS = clamp(mix(base_r, 0.34 + 0.18 * weather, gold) + bot_moss * 0.06, 0.32, 0.97);
	SPECULAR = mix(0.32, 0.58, max(gold, is_tin * (1.0 - tin_rust) * 0.5));
}
