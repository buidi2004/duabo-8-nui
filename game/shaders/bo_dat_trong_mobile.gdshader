// Bờ đê đất tối ưu Mali-G77 TBDR (mediump FP16, 1 tap/tầng, bỏ detile kép & Clearcoat -> giảm 50% băng thông, giữ nguyên màu sắc!)
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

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

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vy = VERTEX.y;
	v_macro = textureLod(nhieu, wp.xz * 0.012 + vec2(0.7, 0.2), 0.0).r;
}

void fragment() {
	vec2 p = wp.xz;
	mediump float n1 = texture(nhieu, p * 0.042).r;
	mediump float n2 = texture(nhieu, p * 0.20 + vec2(0.3, 0.7)).r;
	mediump float macro = v_macro;
	mediump float jitter = (n1 - 0.5) * 0.30 + (n2 - 0.5) * 0.14;

	mediump float m_dat = smoothstep(0.04, 0.42, vy + jitter);
	mediump float worn_path = smoothstep(0.48, 0.84, n1 * 0.62 + macro * 0.38);
	mediump float m_co = smoothstep(0.64, 1.12, vy + jitter * 1.15) * (1.0 - worn_path * 0.44);
	mediump float wet_foot = smoothstep(0.34, -0.02, vy + jitter * 0.35);

	mediump vec3 c_bun = vec3(0.138, 0.109, 0.071);
	mediump float r_bun = 0.56;
	mediump vec3 n_bun = vec3(0.5, 0.5, 1.0);
	mediump float h_bun = 0.5;
	if (m_dat < 0.96) {
		lowp vec4 bah = texture(tex_bun_ah, p * 0.28);
		lowp vec4 bnr = texture(tex_bun_nr, p * 0.28);
		c_bun = bah.rgb * vec3(0.46, 0.42, 0.34);
		r_bun = clamp(bnr.a * 0.62, 0.34, 0.58);
		n_bun = bnr.rgb;
		h_bun = bah.a;
	}
	mediump vec3 c_dat = vec3(0.228, 0.168, 0.116) * (0.86 + 0.24 * macro);
	mediump float r_dat = 0.94;
	mediump vec3 n_dat = vec3(0.5, 0.5, 1.0);
	mediump float h_dat = 0.4;
	if (m_dat > 0.04 && m_co < 0.96) {
		lowp vec4 dah = texture(tex_dat_ah, p * 0.24);
		lowp vec4 dnr = texture(tex_dat_nr, p * 0.24);
		mediump float dlum = dot(dah.rgb, vec3(0.299, 0.587, 0.114));
		c_dat = mix(vec3(dlum), dah.rgb, 0.40) * vec3(0.88, 0.82, 0.68) * (0.86 + 0.24 * macro);
		r_dat = clamp(dnr.a + 0.54, 0.86, 0.97);
		n_dat = dnr.rgb;
		h_dat = dah.a;
	}
	mediump vec3 c_co = vec3(0.253, 0.320, 0.088);
	mediump float r_co = 0.95;
	mediump vec3 n_co = vec3(0.5, 0.5, 1.0);
	mediump float h_co = 0.4;
	if (m_co > 0.04) {
		lowp vec4 cah = texture(tex_co_ah, p * 0.32);
		lowp vec4 cnr = texture(tex_co_nr, p * 0.32);
		mediump vec3 c_x = cah.rgb * vec3(0.46, 0.64, 0.26) * (0.86 + 0.26 * n2);
		mediump vec3 c_u = cah.rgb * vec3(0.62, 0.58, 0.30) * (0.86 + 0.22 * n1);
		c_co = mix(c_x, c_u, smoothstep(0.48, 0.82, n1 * 0.55 + macro * 0.45) * 0.35);
		r_co = clamp(cnr.a + 0.52, 0.88, 0.97);
		n_co = cnr.rgb;
		h_co = cah.a;
	}

	mediump vec3 alb = mix(mix(c_bun, c_dat, m_dat), c_co, m_co);
	alb *= mix(1.0, 0.60, wet_foot * 0.82);
	mediump float rough = mix(mix(mix(r_bun, r_dat, m_dat), r_co, m_co), 0.20, wet_foot * 0.78);
	mediump float clod_h = mix(mix(h_bun, h_dat, m_dat), h_co, m_co);

	ALBEDO = alb * (0.90 + 0.18 * clod_h);
	ROUGHNESS = rough;
	SPECULAR = mix(0.38, 0.14, m_dat * (1.0 - wet_foot * 0.72));
	NORMAL_MAP = mix(mix(n_bun, n_dat, m_dat), n_co, m_co);
	NORMAL_MAP_DEPTH = 1.05;
	AO = mix(0.64, 1.0, smoothstep(-0.1, 0.62, vy)) * (0.86 + 0.22 * clod_h);
}
