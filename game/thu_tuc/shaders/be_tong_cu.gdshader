// Bê tông, cột hiên, móng nhà & bậc khán đài cũ kỹ miền Nam:
// dùng ambientCG Concrete034 kết hợp vết ố nước mưa chảy dọc, mảng vữa bong tróc và rêu bùn ẩm bò từ chân cột lên.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_rgh : filter_linear_mipmap, repeat_enable;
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
	vec3 an = abs(wn);
	vec2 uv = an.y > 0.52 ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
	float dist = length(CAMERA_POSITION_WORLD - wp);
	float detail_fade = smoothstep(115.0, 18.0, dist);

	vec3 c_alb = texture(tex_alb, uv * 0.34).rgb;
	vec3 c_nor = (detail_fade > 0.001) ? (texture(tex_nor, uv * 0.34).rgb * 2.0 - 1.0) : vec3(0.0, 0.0, 1.0);
	float c_rgh = texture(tex_rgh, uv * 0.34).r;

	float macro = texture(tex_nhieu, wp.xz * 0.07).r;
	float patch_n = texture(tex_nhieu, uv * 0.24).g;
	float rain_streak = texture(tex_nhieu, vec2((an.x > an.z ? wp.z : wp.x) * 1.15, wp.y * 0.16)).b;
	float fine = texture(tex_nhieu, uv * 1.3).r;

	// Cũ kỹ, xỉn màu xi măng phơi mưa nắng hàng chục năm (tránh trắng sáng mới tinh!)
	vec3 col = COLOR.rgb * (0.34 + 0.62 * c_alb) * mix(0.66, 0.98, macro);

	// Vết nước mưa chảy đen dọc TOÀN THÂN cột và mặt dựng bậc ngồi (kể cả phần cột cao 2..5.6m phía trên đám đông!)
	float vert_face = 1.0 - smoothstep(0.45, 0.80, an.y);
	float brick_peel = 0.0;
	if (vert_face > 0.001) {
		float streak_mask = vert_face * smoothstep(0.28, 0.76, rain_streak * 0.70 + patch_n * 0.38);
		float top_drip = vert_face * smoothstep(3.0, 5.6, lp.y) * (0.44 + 0.38 * rain_streak);
		col *= mix(1.0, 0.42, clamp(streak_mask * 0.80 + top_drip * 0.58, 0.0, 0.86));

		// Vữa xi măng tróc mảng lộ gạch thẻ đỏ cũ / cốt bê tông sứt mẻ trên thân cột & chân bệ!
		float peel_field = patch_n * 0.60 + fine * 0.45 + smoothstep(2.6, 0.2, lp.y) * 0.18;
		brick_peel = vert_face * smoothstep(0.69, 0.75, peel_field);
		float peel_rim = vert_face * smoothstep(0.65, 0.69, peel_field) * (1.0 - brick_peel);
		col = mix(col, col * 0.52, peel_rim * 0.75);
		if (brick_peel > 0.001 && detail_fade > 0.001) {
			vec2 b_uv = vec2((an.x > an.z ? wp.z : wp.x) * 4.2, wp.y * 10.5);
			float b_row = floor(b_uv.y);
			vec2 b_cell = vec2(b_uv.x + mod(b_row, 2.0) * 0.5, b_uv.y);
			vec2 b_f = fract(b_cell);
			float mortar = step(0.08, b_f.x) * step(b_f.x, 0.92) * step(0.14, b_f.y) * step(b_f.y, 0.86);
			float b_var = fract(sin(dot(floor(b_cell), vec2(12.9898, 78.233))) * 43758.5453);
			vec3 brick_col = mix(vec3(0.08, 0.075, 0.065), mix(vec3(0.14, 0.042, 0.018), vec3(0.22, 0.068, 0.028), b_var), mortar);
			col = mix(col, brick_col * (0.72 + 0.45 * c_alb), brick_peel * 0.86);
		}
	}

	// Mảng xi măng loang lổ/sứt vữa lở lộ cốt xám đen (màu tuyến tính chuẩn)
	float spall = smoothstep(0.54, 0.82, patch_n * 0.62 + fine * 0.48) * (1.0 - brick_peel);
	col = mix(col, vec3(0.062, 0.058, 0.050), spall * 0.58);

	// Vết nứt dọc mảnh trên thân cột cũ (chỉ tính trên mặt đứng trong cự ly nhìn thấy!)
	if (vert_face > 0.001 && detail_fade > 0.001) {
		float crack = vert_face * smoothstep(0.955, 0.985, abs(sin((an.x > an.z ? wp.z : wp.x) * 19.0 + fine * 5.0))) * smoothstep(0.40, 0.78, patch_n);
		col *= (1.0 - crack * 0.55);
	}

	// Chân cột/chân móng ngấm bùn mùa lũ & đóng rêu xanh đen leo cao tới 3.2 m (rõ nét trên cột khán đài & hiên nhà!)
	float bot = smoothstep(3.2, 0.0, lp.y);
	float moss = 0.0;
	if (bot > 0.001) {
		float mud_line = smoothstep(0.95, 0.0, lp.y);
		moss = bot * smoothstep(0.28, 0.72, patch_n * 0.62 + rain_streak * 0.48);
		col = mix(col, col * vec3(0.40, 0.36, 0.29), bot * (0.50 + 0.30 * macro));
		col = mix(col, vec3(0.016, 0.030, 0.007) * (0.65 + 0.60 * fine), moss * 0.78);
		col = mix(col, vec3(0.038, 0.028, 0.016), mud_line * (0.50 + 0.36 * fine));
	}

	// Mặt nằm ngang (bậc ngồi, mặt sân chùa) có mảng rêu đen ố và bụi đất
	float top_wear = smoothstep(0.55, 0.85, wn.y) * smoothstep(0.38, 0.78, patch_n);
	col = mix(col, vec3(0.035, 0.040, 0.020), top_wear * 0.54);

	vec3 nw = wn;
	if (detail_fade > 0.001) {
		vec3 pert = an.y > 0.52 ? vec3(c_nor.x, 0.0, c_nor.y) : (an.x > an.z ? vec3(0.0, c_nor.y, c_nor.x) : vec3(c_nor.x, c_nor.y, 0.0));
		nw = normalize(wn + pert * ((0.82 + brick_peel * 0.35) * detail_fade));
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	ALBEDO = col;
	ROUGHNESS = clamp(0.76 + 0.22 * c_rgh + moss * 0.08, 0.72, 0.98);
	SPECULAR = 0.24;
}
