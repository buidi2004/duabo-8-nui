// Shader Lông Bò tầm xa (>16m) riêng cho Mobile TBDR (1 tap ASTC, 0 noise3/fbm3, mediump FP16 -> chống lấp lánh & siêu nhẹ!)
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform sampler2D tex_detail : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float bun_cao = 0.44;
uniform vec3 mau_bun : source_color = vec3(0.155, 0.112, 0.074);

instance uniform vec3 mau_long : source_color = vec3(0.72, 0.49, 0.27);
instance uniform float do_bun = 1.0;
instance uniform float do_mo_hoi = 0.25;
instance uniform float nhip_tho = 0.0;

varying mediump float v_y;

void vertex() {
	v_y = UV2.x;
}

void fragment() {
	lowp float ao = clamp(COLOR.r, 0.28, 1.0);
	lowp float pig = clamp(COLOR.g, 0.0, 1.0);
	lowp float curv = clamp(COLOR.a, 0.0, 1.0);
	lowp float det_r = texture(tex_detail, UV * 2.2).r;

	mediump float coat_luma = dot(mau_long, vec3(0.299, 0.587, 0.114));
	mediump float is_white = smoothstep(0.52, 0.74, coat_luma);
	mediump vec3 rich_mid = mix(mau_long * vec3(0.92, 0.84, 0.74), mau_long, is_white);
	mediump vec3 light_t = mix(rich_mid * vec3(1.32, 1.28, 1.20), vec3(0.92, 0.88, 0.82), 0.32);
	mediump vec3 dark_t = mix(rich_mid * vec3(0.38, 0.25, 0.16), rich_mid * vec3(0.42, 0.42, 0.43), is_white);
	mediump vec3 col = mix(rich_mid, light_t, clamp((0.46 - pig) * 2.2, 0.0, 1.0) * 0.85);
	col = mix(col, dark_t, clamp((pig - 0.46) * 1.9, 0.0, 1.0) * 0.85);
	col *= mix(0.84, 1.10, curv) * (0.86 + 0.28 * det_r);

	mediump float m = clamp(smoothstep(bun_cao * 1.15, bun_cao * 0.40, v_y) * clamp(do_bun, 0.0, 1.0), 0.0, 0.90);
	ALBEDO = mix(col, mau_bun, m);
	ROUGHNESS = mix(0.64 - do_mo_hoi * 0.12, 0.36, m);
	SPECULAR = mix(0.38, 0.44, m);
	AO = ao;
}
