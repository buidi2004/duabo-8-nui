// Mặt nước ruộng lúa ngập, kênh rạch và ao vùng Tri Tôn - An Giang:
// Schlick Fresnel chuẩn vật lý (IOR 1.333), dải gió lùa Tây Nam (wind streaks),
// nước phù sa mùa nước nổi Sene Dolta & đám bèo tấm tự nhiên ven bờ.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D nhieu : repeat_enable, filter_linear_mipmap;
uniform sampler2D nhieu_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 mau_phu_sa : source_color = vec3(0.095, 0.092, 0.060);
uniform vec3 mau_sau : source_color = vec3(0.048, 0.068, 0.044);
uniform vec3 mau_beo : source_color = vec3(0.14, 0.27, 0.064);

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	float t = TIME;
	vec3 to_cam = CAMERA_POSITION_WORLD - wp;
	float dist = length(to_cam);
	float att = 1.0 / (1.0 + dist * 0.010);

	float n1 = texture(nhieu, p * 0.024).r;
	float n2 = texture(nhieu, p * 0.13 + vec2(0.23, 0.41)).r;
	// Dải gió lùa dọc chiều gió mùa Tây Nam (tái dùng p_wind cho cả wind_band & d_cap!)
	float p_wind = dot(p, vec2(0.84, 0.54));
	float wind_band = texture(nhieu, vec2(p_wind * 0.012 - t * 0.014, dot(p, vec2(-0.54, 0.84)) * 0.048)).r;
	float gust = smoothstep(0.32, 0.80, wind_band);
	float beo = smoothstep(0.70, 0.82, n1 * 0.52 + n2 * 0.56) * (1.0 - smoothstep(180.0, 460.0, dist));

	// Gợn sóng gió Tây Nam 2 tầng + vi gợn mao dẫn giải tích mịn (chống răng cưa xa!)
	vec2 g1 = texture(nhieu_n, p * vec2(0.065, 0.105) + vec2(t * 0.022, t * 0.011)).rg * 2.0 - 1.0;
	vec2 g2 = texture(nhieu_n, p * vec2(0.18, 0.24) - vec2(t * 0.013, -t * 0.019)).rg * 2.0 - 1.0;
	vec2 d_cap = vec2(0.84, 0.54) * cos(p_wind * 3.8 - t * 2.6) * 0.012;
	vec2 g = ((g1 * 0.62 + g2 * 0.38) * (0.032 + 0.028 * gust) + d_cap * gust) * (0.28 + 0.72 * att);
	vec3 nw = normalize(vec3(g.x, 1.0, g.y));

	vec3 v_world = to_cam / max(dist, 1e-5);
	float ndv = clamp(dot(nw, v_world), 0.0, 1.0);
	float om = 1.0 - ndv;
	float om2 = om * om;
	float fres = 0.02 + 0.98 * (om2 * om2 * om);

	vec3 nuoc = mix(mau_sau, mau_phu_sa, clamp(n1 * 0.72 + 0.24, 0.0, 1.0));
	float far_k = smoothstep(28.0, 175.0, dist);
	// Dịu độ chói gương từ trung cảnh ra xa để ao/ruộng ngập hòa êm vào bờ bùn cỏ, không tạo mảng gương xám gắt!
	ALBEDO = mix(nuoc, mau_beo * (0.78 + 0.42 * n2), beo * 0.82);
	float r_near = mix(0.056, 0.108, gust * att);
	float r_water = mix(mix(r_near, 0.030, fres), 0.28, far_k);
	ROUGHNESS = mix(r_water, 0.82, beo * 0.85);
	SPECULAR = mix(mix(0.44 + fres * 0.34, 0.22, far_k), 0.22, beo);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
}
