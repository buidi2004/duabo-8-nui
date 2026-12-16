// Da lông bò đua Bảy Núi PBR (UV-mapped): bo_long_detail + bo_long_nor + AO/sắc độ theo vùng (COLOR.r/g/b) + bùn ướt văng thật.
// UV2.x = độ cao ở dáng nghỉ (0..1.51 m), UV2.y = trục Z nghỉ (-1.31..0.91 m).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

instance uniform vec3 mau_long : source_color = vec3(0.72, 0.50, 0.28);
instance uniform float do_bun = 1.0;

uniform sampler2D tex_detail : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_nor : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_bun_alb : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_bun_nr : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_nhieu : repeat_enable, filter_linear_mipmap;
uniform float bun_cao = 0.62;

varying float rest_y;
varying vec2 rest_uv;

void vertex() {
	rest_y = UV2.x;
	rest_uv = vec2(UV2.y, UV2.x);
}

void fragment() {
	float ao_v = clamp(COLOR.r, 0.28, 1.0);
	float tone = clamp(COLOR.g, 0.65, 1.18);
	float sss_m = clamp(COLOR.b, 0.15, 0.95);

	vec3 det = texture(tex_detail, UV * 2.2).rgb;
	vec4 ns = texture(tex_nhieu, rest_uv * 1.4);

	// Lông bò vàng / bò trắng Khmer với loang màu tự nhiên & thớ lông mịn
	vec3 det_l = mix(vec3(1.0), det * 1.45, 0.32);
	vec3 alb = mau_long * tone * det_l * (0.92 + 0.18 * ns.r);
	float rough = clamp(0.54 + 0.16 * (1.0 - det.r) + 0.08 * ns.g, 0.46, 0.82);
	float mo_hoi = smoothstep(0.68, 1.25, rest_y) * smoothstep(0.50, 0.82, ns.g) * 0.22;

	// Bùn ướt bám dày ở móng, cẳng chân & văng lấm tấm lên bụng/hông (bỏ sample bùn ở phần lưng/đầu sạch bùn -> 0% đổi hình!)
	vec3 bun_alb = vec3(0.0);
	vec4 bun_nr = vec4(0.5, 0.5, 1.0, 0.5);
	float m = 0.0;
	if (do_bun > 0.01 && rest_y < bun_cao + 0.52) {
		vec2 buv = rest_uv * 1.8;
		bun_alb = texture(tex_bun_alb, buv).rgb * 0.40;
		bun_nr = texture(tex_bun_nr, buv);
		float n = ns.g - 0.5;
		float lop_bun = smoothstep(bun_cao * 0.90, bun_cao * 0.38, rest_y + n * 0.24) * do_bun;
		float tia = smoothstep(0.66, 0.78, texture(tex_nhieu, rest_uv * 5.8).b)
			* smoothstep(0.42, 0.72, ns.r) * smoothstep(bun_cao + 0.42, bun_cao * 0.40, rest_y) * do_bun;
		m = clamp(max(lop_bun, tia * 0.88), 0.0, 1.0);
	}

	ALBEDO = mix(alb, bun_alb, m * 0.92);
	AO = mix(ao_v, ao_v * 0.82, m);
	ROUGHNESS = mix(rough - mo_hoi * 0.08, clamp(bun_nr.a * 0.32, 0.18, 0.34), m * 0.9);
	SPECULAR = mix(0.40 + mo_hoi * 0.10, 0.52, m);
	NORMAL_MAP = mix(texture(tex_nor, UV * 2.2).rgb, bun_nr.rgb, m * 0.82);
	NORMAL_MAP_DEPTH = mix(0.42, 0.78, m);
	// Pre-Integrated Skin/Hide Wrap Shading qua BACKLIGHT (thay pass Screen-Space SSS 11-tap tốn GPU trên GTX 1650 -> da/lông ửng ấm dưới nắng mà 0 blur pass!)
	BACKLIGHT = vec3(0.32, 0.14, 0.05) * sss_m * (1.0 - m);
	RIM = 0.22 * (1.0 - m);
	RIM_TINT = 0.55;
}
