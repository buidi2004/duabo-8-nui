// Bờ đê đất bao quanh lòng ruộng đua (khớp 100% bảng màu đất ẩm & cỏ xanh mùa mưa với Terrain3D):
// Chuyển mượt từ bùn ướt chân bờ -> đất phù sa ẩm sườn dốc -> cỏ bờ đê xanh rì trên đỉnh (không còn viền be sáng khi nhìn trên cao!).
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_bun_ah : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_bun_nr : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_dat_ah : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_dat_nr : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_co_ah : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_co_nr : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D nhieu : repeat_enable, filter_linear_mipmap;

varying vec3 wp;
varying float vy;
varying float v_macro;

const mat2 DETILE_ROT = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));

vec4 detile(sampler2D t, vec2 p, float s) {
	vec2 u1 = p * s;
	vec2 u2 = (DETILE_ROT * p) * (s * 0.41) + vec2(0.31, 0.67);
	return mix(texture(t, u1), texture(t, u2), 0.36);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vy = VERTEX.y;
	v_macro = textureLod(nhieu, wp.xz * 0.012 + vec2(0.7, 0.2), 0.0).r;
}

void fragment() {
	vec2 p = wp.xz;
	float n1 = texture(nhieu, p * 0.042).r;
	float n2 = texture(nhieu, p * 0.20 + vec2(0.3, 0.7)).r;
	float macro = v_macro;
	float jitter = (n1 - 0.5) * 0.30 + (n2 - 0.5) * 0.14;

	float m_dat = smoothstep(0.04, 0.42, vy + jitter);
	// Phủ cỏ bờ đê xanh mướt mùa mưa Sene Dolta khớp bảng màu Terrain3D (ID 2) & lối mòn đất phù sa (ID 1)
	float worn_path = smoothstep(0.48, 0.84, n1 * 0.62 + macro * 0.38);
	float m_co = smoothstep(0.64, 1.12, vy + jitter * 1.15) * (1.0 - worn_path * 0.44);
	// Viền thấm ẩm mao dẫn chân bờ đê (vy < 0.34 m) nối liền mặt bùn nước không vết cắt!
	float wet_foot = smoothstep(0.34, -0.02, vy + jitter * 0.35);

	// Tối ưu nhánh băng thông texture & ALU (chỉ tính màu & roughness của tầng đang góp trọng số!)
	vec4 bun_ah = vec4(0.30, 0.26, 0.21, 0.5);
	vec4 bun_nr = vec4(0.5, 0.5, 1.0, 0.90);
	vec3 c_bun = vec3(0.138, 0.1092, 0.0714);
	float r_bun = 0.558;
	if (m_dat < 0.98) {
		bun_ah = detile(tex_bun_ah, p, 0.28);
		bun_nr = texture(tex_bun_nr, p * 0.28);
		c_bun = bun_ah.rgb * vec3(0.46, 0.42, 0.34);
		r_bun = clamp(bun_nr.a * 0.62, 0.34, 0.58);
	}
	vec4 dat_ah = vec4(0.31, 0.19, 0.11, 0.3);
	vec4 dat_nr = vec4(0.5, 0.5, 1.0, 0.82);
	vec3 c_dat = vec3(0.2279, 0.1684, 0.1157) * (0.86 + 0.24 * macro);
	float r_dat = 0.97;
	if (m_dat > 0.02 && m_co < 0.98) {
		dat_ah = detile(tex_dat_ah, p, 0.24);
		dat_nr = texture(tex_dat_nr, p * 0.24);
		float dat_lum = dot(dat_ah.rgb, vec3(0.299, 0.587, 0.114));
		c_dat = mix(vec3(dat_lum), dat_ah.rgb, 0.40) * vec3(0.88, 0.82, 0.68) * (0.86 + 0.24 * macro);
		r_dat = clamp(dat_nr.a + 0.54, 0.86, 0.97);
	}
	vec4 co_ah = vec4(0.55, 0.50, 0.34, 0.36);
	vec4 co_nr = vec4(0.5, 0.5, 1.0, 0.72);
	vec3 c_co = vec3(0.253, 0.320, 0.0884);
	float r_co = 0.97;
	if (m_co > 0.02) {
		co_ah = detile(tex_co_ah, p, 0.32);
		co_nr = texture(tex_co_nr, p * 0.32);
		vec3 c_co_xanh = co_ah.rgb * vec3(0.46, 0.64, 0.26) * (0.86 + 0.26 * n2);
		vec3 c_co_ua = co_ah.rgb * vec3(0.62, 0.58, 0.30) * (0.86 + 0.22 * n1);
		float ua_mask = smoothstep(0.48, 0.82, n1 * 0.55 + macro * 0.45);
		c_co = mix(c_co_xanh, c_co_ua, ua_mask * 0.35);
		r_co = clamp(co_nr.a + 0.52, 0.88, 0.97);
	}

	vec3 alb = mix(mix(c_bun, c_dat, m_dat), c_co, m_co);
	// Thấm nước sẫm màu chân bờ đê (nối mượt với bùn ướt sân đua, gộp bóng ướt vào GGX chính bỏ Clearcoat kép!)
	alb *= mix(1.0, 0.60, wet_foot * 0.82);
	float rough = mix(mix(r_bun, r_dat, m_dat), r_co, m_co);
	rough = mix(rough, 0.22, wet_foot * 0.76);

	vec3 nor_m = mix(mix(bun_nr.rgb, dat_nr.rgb, m_dat), co_nr.rgb, m_co);
	float clod_h = mix(mix(bun_ah.a, dat_ah.a, m_dat), co_ah.a, m_co);
	ALBEDO = alb * (0.90 + 0.18 * clod_h);
	ROUGHNESS = rough;
	SPECULAR = mix(0.36, 0.12, m_dat * (1.0 - wet_foot * 0.68));
	CLEARCOAT = wet_foot * 0.58;
	CLEARCOAT_ROUGHNESS = 0.16;
	NORMAL_MAP = nor_m;
	NORMAL_MAP_DEPTH = 1.15;
	AO = mix(0.62, 1.0, smoothstep(-0.1, 0.62, vy)) * (0.86 + 0.22 * clod_h);
	AO_LIGHT_AFFECT = 0.40;
}
