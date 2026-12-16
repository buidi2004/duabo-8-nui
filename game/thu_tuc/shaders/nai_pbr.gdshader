// Nài bò Bảy Núi PBR (MakeHuman rig 25 xương, 7 surface): da SSS, áo vải cotton nhuộm màu đội,
// quần vải, khăn rằn Nam Bộ caro thật, cộng bùn ướt văng tự nhiên theo cao độ UV2.x.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

instance uniform vec3 mau_nhuom : source_color = vec3(1.0);
instance uniform float do_bun = 1.0;

uniform sampler2D tex_alb : source_color, hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_nor : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_arm : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_bun_alb : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_bun_nr : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_nhieu : repeat_enable, filter_linear_mipmap;

uniform float uv_scale = 1.0;
uniform float sss_cuong_do = 0.0;
uniform float rough_goc = 0.78;
uniform float co_arm = 0.0;
uniform float bun_cao = 0.56;
uniform float nor_depth = 0.85;

varying float rest_y;
varying vec2 rest_uv;

void vertex() {
	rest_y = UV2.x;
	rest_uv = vec2(UV2.y, UV2.x);
}

void fragment() {
	float ao_v = clamp(COLOR.r, 0.38, 1.0);
	vec2 u = UV * uv_scale;
	vec3 alb = texture(tex_alb, u).rgb * mau_nhuom;
	float rough = rough_goc;
	float ao_t = 1.0;
	if (co_arm > 0.5) {
		vec3 arm = texture(tex_arm, u).rgb;
		rough = clamp(arm.g * rough_goc, 0.28, 0.96);
		ao_t = arm.r;
	}

	vec3 bun_alb = vec3(0.0);
	vec4 bun_nr = vec4(0.5, 0.5, 1.0, 0.5);
	float m = 0.0;
	if (do_bun > 0.01 && rest_y < bun_cao + 0.56) {
		vec4 ns = texture(tex_nhieu, rest_uv * 1.6);
		vec2 buv = rest_uv * 2.0;
		bun_alb = texture(tex_bun_alb, buv).rgb * 0.40;
		bun_nr = texture(tex_bun_nr, buv);
		float n = ns.g - 0.5;
		float lop_bun = smoothstep(bun_cao * 0.92, bun_cao * 0.35, rest_y + n * 0.24) * do_bun;
		float tia = smoothstep(0.66, 0.77, texture(tex_nhieu, rest_uv * 6.2).b)
			* smoothstep(0.42, 0.72, ns.r) * smoothstep(bun_cao + 0.52, bun_cao * 0.35, rest_y) * do_bun;
		m = clamp(max(lop_bun, tia * 0.85), 0.0, 1.0);
	}

	ALBEDO = mix(alb, bun_alb, m * 0.92);
	AO = ao_v * ao_t;
	ROUGHNESS = mix(rough, clamp(bun_nr.a * 0.26, 0.14, 0.28), m * 0.88);
	SPECULAR = mix(0.42, 0.56, m);
	NORMAL_MAP = mix(texture(tex_nor, u).rgb, bun_nr.rgb, m * 0.80);
	NORMAL_MAP_DEPTH = mix(nor_depth, 1.1, m);
	// Pre-Integrated Skin Shading ấm qua BACKLIGHT (triệt tiêu pass Screen-Space SSS separable blur tốn GPU trên GTX 1650!)
	BACKLIGHT = vec3(0.46, 0.16, 0.06) * sss_cuong_do * (1.0 - m);
}
