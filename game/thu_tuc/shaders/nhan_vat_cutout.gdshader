// Shader cắt Alpha chuyên gọn (chỉ 4 bề mặt thật sự dùng discard: mõm bò 3, đuôi bò 4, mắt người 11, tóc 12).
// Tách khỏi nhan_vat.gdshader (660 dòng) -> giảm mạnh áp lực thanh ghi VGPR & thời gian biên dịch trên ARM Mali-G77,
// giữ 100% tương đương toán học từng pixel và chống tuyệt đối NaN từ pow(0.0, x) trên Mobile Vulkan!
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://thu_tuc/shaders/nhieu.gdshaderinc"

uniform int loai = 12;

uniform sampler2D tex_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D tex_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_bun_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D tex_bun_nr : filter_linear_mipmap, repeat_enable, hint_default_white;

uniform float bun_cao = 0.44;
uniform float alpha_cut = 0.24;

instance uniform vec3 mau_long : source_color = vec3(0.72, 0.49, 0.27);
instance uniform float do_bun = 1.0;

varying vec3 rest_p;
varying vec3 obj_nor;

void vertex() {
	rest_p = vec3(UV.x * 0.35, UV2.x, UV2.y);
	obj_nor = NORMAL;
}

void fragment() {
	vec3 alb = vec3(0.5);
	float rough = 0.60;
	float spec = 0.35;
	float ao = 1.0;
	float sss = 0.0;
	float cc = 0.0;
	float cc_r = 0.20;
	float rim_a = 0.16;
	float mud_scale = 0.0;
	vec3 nor_map = vec3(0.5, 0.5, 1.0);
	float nor_depth = 0.0;
	vec3 n_v = normalize(NORMAL);
	vec3 v_v = normalize(VIEW);
	float ndv = clamp(dot(n_v, v_v), 0.0, 1.0);

	if (loai == 3) {
		ao = clamp(COLOR.r, 0.08, 1.0);
		float not_nostril = clamp(COLOR.g, 0.0, 1.0);
		float skin_mask = clamp(COLOR.a, 0.0, 1.0);
		if (skin_mask < 0.08) discard;
		nor_map = texture(tex_nor, UV * 1.35).rgb;
		nor_depth = 0.62 * skin_mask * not_nostril;
		float m_var = fbm3(rest_p * 16.0);
		float coat_luma = dot(mau_long, vec3(0.299, 0.587, 0.114));
		float is_white_ox = smoothstep(0.52, 0.74, coat_luma);
		vec3 nose_leather = mix(vec3(0.044, 0.030, 0.025), vec3(0.030, 0.027, 0.026), is_white_ox) * (0.82 + 0.32 * m_var);
		vec3 rich_mid = mix(mau_long * vec3(0.92, 0.84, 0.74), mau_long, is_white_ox);
		vec3 halo_fur = rich_mid * (0.94 + 0.14 * m_var);
		float edge_blend = smoothstep(0.08, 0.52, skin_mask);
		vec3 muz_col = mix(halo_fur, nose_leather, edge_blend);
		alb = mix(vec3(0.008, 0.006, 0.005), muz_col, smoothstep(0.14, 0.62, not_nostril));
		rough = clamp(mix(0.66, 0.30 + 0.12 * m_var, edge_blend) * mix(1.4, 1.0, not_nostril), 0.26, 0.86);
		spec = mix(0.38, 0.50, edge_blend * not_nostril);
		cc = 0.58 * edge_blend * smoothstep(0.30, 0.78, not_nostril);
		cc_r = 0.14;
		sss = 0.26 * skin_mask;
		mud_scale = 0.08;
		rim_a = 0.10;
	} else if (loai == 4) {
		float edge = abs(UV.x - 0.5) * 2.0;
		float strands = 0.5 + 0.5 * sin(UV.x * 68.0 + noise2(UV * 18.0) * 4.2);
		float tip_fade = smoothstep(1.0, 0.76, UV.y);
		float alpha = (1.0 - smoothstep(0.36, 0.96, edge)) * mix(0.95, strands, smoothstep(0.32, 0.92, UV.y)) * tip_fade;
		if (alpha < 0.24) discard;
		alb = vec3(0.036, 0.026, 0.020) * (0.68 + 0.55 * strands) * COLOR.r;
		rough = 0.56;
		spec = 0.34;
		rim_a = 0.22;
		mud_scale = 0.78;
	} else if (loai == 11) {
		vec4 ec = texture(tex_alb, UV);
		if (ec.a < 0.25) discard;
		float luma_e = dot(ec.rgb, vec3(0.30, 0.59, 0.11));
		float is_iris = smoothstep(0.06, 0.16, luma_e) * (1.0 - smoothstep(0.46, 0.62, luma_e));
		float lower_caustic = smoothstep(0.18, -0.35, obj_nor.y) * smoothstep(-0.40, -0.82, obj_nor.z);
		vec3 eye_col = ec.rgb * vec3(0.98, 0.95, 0.92);
		eye_col += vec3(0.18, 0.095, 0.030) * is_iris * (0.28 + 0.72 * lower_caustic);
		float upper_lid_occ = smoothstep(0.08, 0.54, obj_nor.y);
		float corner_occ = smoothstep(0.48, 0.85, abs(obj_nor.x));
		float eye_ao = (1.0 - upper_lid_occ * 0.38) * (1.0 - corner_occ * 0.22);
		alb = eye_col * eye_ao;
		rough = 0.14;
		spec = 0.52;
		cc = 0.35;
		cc_r = 0.08;
		sss = 0.24;
		rim_a = 0.03;
	} else {
		vec4 hc = texture(tex_alb, UV);
		if (hc.a < max(alpha_cut, 0.24)) discard;
		float strand_var = 0.82 + 0.34 * noise2(UV * vec2(72.0, 18.0));
		float hb_base = clamp(1.0 - abs(obj_nor.y - 0.55) * 1.6, 0.0, 1.0);
		float hair_band = (hb_base > 0.001) ? (pow(hb_base, 2.5) * (0.45 + 0.55 * (1.0 - ndv))) : 0.0;
		alb = hc.rgb * strand_var + vec3(0.048, 0.034, 0.024) * hair_band;
		rough = 0.52;
		spec = 0.32;
		rim_a = 0.20;
	}

	float m = 0.0;
	if (mud_scale > 0.001 && do_bun > 0.002 && bun_cao > 0.001) {
		vec3 mud_rp = vec3(UV.x * 0.68, UV2.x, UV2.y);
		float m_norm = clamp(do_bun * mud_scale, 0.0, 1.0);
		float wade_h = bun_cao * mix(0.24, 1.14, m_norm);
		if (mud_rp.y <= wade_h + 0.45) {
			float mn = noise3(mud_rp * vec3(12.0, 8.0, 12.0)) - 0.5;
			m = clamp(smoothstep(wade_h + 0.16, wade_h - 0.18, mud_rp.y + mn * 0.16) * smoothstep(0.0, 0.35, do_bun * mud_scale), 0.0, 0.92);
			if (m > 0.002) {
				vec2 buv = vec2(mud_rp.z + mud_rp.x, mud_rp.y) * 1.85;
				vec3 mud_c = texture(tex_bun_alb, buv).rgb * vec3(0.45, 0.35, 0.23);
				vec4 b_nr = texture(tex_bun_nr, buv);
				alb = mix(alb, mud_c, m * 0.92);
				rough = mix(rough, clamp(b_nr.a * 0.46, 0.24, 0.44), m * 0.85);
				spec = mix(spec, 0.42, m);
				sss *= (1.0 - m);
				rim_a = mix(rim_a, 0.05, m);
			}
		}
	}

	ALBEDO = alb;
	ROUGHNESS = clamp(rough, 0.04, 0.98);
	SPECULAR = clamp(spec, 0.0, 1.0);
	CLEARCOAT = clamp(cc, 0.0, 0.90);
	CLEARCOAT_ROUGHNESS = clamp(cc_r, 0.04, 0.50);
	AO = ao;
	AO_LIGHT_AFFECT = 0.54;
	SSS_STRENGTH = clamp(sss * 0.85 * (1.0 - m), 0.0, 0.45);
	BACKLIGHT = vec3(0.48, 0.16, 0.065) * sss * (1.0 - m);
	RIM = rim_a;
	RIM_TINT = 0.70;
	if (nor_depth > 0.001) {
		NORMAL_MAP = nor_map;
		NORMAL_MAP_DEPTH = nor_depth;
	}
}
