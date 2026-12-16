// Shader sân đất bùn 3D gồ ghề có viền alpha hòa nhiễu tự nhiên (0 đường cắt đa giác cứng, có vũng nước phản chiếu & tro bếp củi!)
shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_rgh : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_bun_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_bun_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_nhieu : filter_linear_mipmap, repeat_enable;

uniform float uv_scale = 0.35;
uniform float normal_depth = 1.35;
uniform vec3 chuong_origin = vec3(0.0);
uniform float chuong_yaw = 0.0;

varying vec3 wp;
varying vec3 lp;
varying vec3 wn;
varying float v_roof_ao;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 rel = wp - chuong_origin;
	float cy = cos(chuong_yaw);
	float sy = sin(chuong_yaw);
	lp = vec3(rel.x * cy - rel.z * sy, rel.y, rel.x * sy + rel.z * cy);
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_roof_ao = (1.0 - smoothstep(4.6, 6.4, abs(lp.x))) * (1.0 - smoothstep(2.0, 3.6, abs(lp.z)));
}

void fragment() {
	vec2 tuv = lp.xz;
	float dist = length(CAMERA_POSITION_WORLD - wp);
	float det_k = smoothstep(130.0, 12.0, dist);

	vec3 nm1 = texture(tex_nhieu, wp.xz * 0.09 + vec2(0.13, 0.27)).rgb;
	vec3 nm2 = texture(tex_nhieu, tuv * 0.42 + vec2(nm1.r * 0.32, -nm1.g * 0.24)).rgb;
	float n_macro = nm1.r;
	float n_mid   = nm1.g;
	float n_patch = nm2.b;
	float n_fine  = nm2.r;

	// Biên mờ phá nhiễu hữu cơ -> hòa tan hoàn toàn vào nền đất xung quanh (0 bao giờ lộ cạnh đa giác!)
	float edge_alpha = smoothstep(0.04, 0.56, COLOR.a + (n_patch - 0.5) * 0.46) * smoothstep(0.01, 0.22, COLOR.a);
	if (edge_alpha < 0.01) {
		discard;
	}

	vec3 t_alb = texture(tex_alb, tuv * uv_scale).rgb;
	vec3 t_nor = (det_k > 0.001) ? (texture(tex_nor, tuv * uv_scale).rgb * 2.0 - 1.0) : vec3(0.0, 0.0, 1.0);
	float t_rgh = texture(tex_rgh, tuv * uv_scale).r;
	vec3 mud_alb = texture(tex_bun_alb, tuv * 0.48 + vec2(n_macro * 0.16)).rgb;
	vec3 mud_nor = (det_k > 0.001) ? (texture(tex_bun_nor, tuv * 0.48).rgb * 2.0 - 1.0) : vec3(0.0, 0.0, 1.0);

	float wet_w = clamp(COLOR.r, 0.0, 1.0);
	float churn_w = clamp(COLOR.g, 0.0, 1.0);
	float moss_w = clamp(COLOR.b, 0.0, 1.0);

	vec3 dry_earth = mix(vec3(0.42, 0.33, 0.22), vec3(0.32, 0.25, 0.16), n_macro) * (0.58 + 0.68 * t_alb);
	vec3 churn_mud = mud_alb * vec3(0.23, 0.165, 0.10) * (0.72 + 0.44 * n_fine);
	vec3 dark_puddle = mud_alb * vec3(0.14, 0.11, 0.075);
	vec3 weed_tint = vec3(0.11, 0.155, 0.055) * (0.65 + 0.55 * n_fine);

	float m_churn = clamp(churn_w * (0.62 + 0.56 * n_patch) + smoothstep(0.48, 0.84, n_mid) * 0.26, 0.0, 1.0);
	float m_puddle = smoothstep(0.38, 0.72, wet_w + (n_patch - 0.5) * 0.26);
	float m_moss = clamp(moss_w * (0.58 + 0.62 * n_patch), 0.0, 0.78);
	// Tro bếp củi xám đen loang mềm quanh lò 3 ông táo (6.65, 3.55) -> 0 mảng xám cắt cứng!
	float d_stove = length(lp.xz - vec2(6.65, 3.55));
	float ash_m = smoothstep(1.15, 0.28, d_stove + (n_patch - 0.5) * 0.42);

	vec3 col = mix(dry_earth, churn_mud, m_churn * 0.85);
	col = mix(col, weed_tint, m_moss * 0.70);
	col = mix(col, vec3(0.16, 0.15, 0.14) * (0.7 + 0.5 * n_fine), ash_m * 0.82);
	col = mix(col, dark_puddle, m_puddle * 0.84);

	col *= mix(1.0, 0.65, v_roof_ao * 0.68);

	vec3 nor_p = normalize(mix(t_nor, mud_nor, max(m_churn, 0.45)));
	nor_p = normalize(mix(nor_p, vec3(0.0, 0.0, 1.0), m_puddle * 0.74));
	if (det_k > 0.001) {
		vec3 nw = normalize(wn + vec3(nor_p.x, 0.0, nor_p.y) * (normal_depth * det_k));
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	} else {
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	}

	ALBEDO = col;
	ALPHA = edge_alpha;
	ROUGHNESS = mix(clamp(0.92 - 0.34 * m_churn + 0.08 * t_rgh, 0.46, 0.98), 0.15, m_puddle);
	SPECULAR = mix(0.22, 0.44, m_puddle);
}
