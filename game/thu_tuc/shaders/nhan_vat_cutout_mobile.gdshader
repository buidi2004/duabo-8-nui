// Shader Cutout Nhân vật bản Mobile TBDR (mõm bò 3, đuôi bò 4, mắt người 11, tóc 12 — mediump FP16, 0 SSS/Clearcoat!)
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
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
	mediump vec3 alb = vec3(0.5);
	mediump float rough = 0.60;
	mediump float spec = 0.35;
	lowp float ao = 1.0;
	mediump float rim_a = 0.14;
	mediump vec3 nor_map = vec3(0.5, 0.5, 1.0);
	mediump float nor_depth = 0.0;
	mediump float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);

	if (loai == 3) {
		ao = clamp(COLOR.r, 0.08, 1.0);
		lowp float not_nostril = clamp(COLOR.g, 0.0, 1.0);
		lowp float skin_mask = clamp(COLOR.a, 0.0, 1.0);
		if (skin_mask < 0.08) discard;
		nor_map = texture(tex_nor, UV * 1.35).rgb;
		nor_depth = 0.52 * skin_mask * not_nostril;
		mediump float coat_luma = dot(mau_long, vec3(0.299, 0.587, 0.114));
		mediump float is_white = smoothstep(0.52, 0.74, coat_luma);
		mediump vec3 nose_leather = mix(vec3(0.044, 0.030, 0.025), vec3(0.030, 0.027, 0.026), is_white);
		mediump vec3 halo_fur = mix(mau_long * vec3(0.92, 0.84, 0.74), mau_long, is_white);
		mediump float edge_blend = smoothstep(0.08, 0.52, skin_mask);
		alb = mix(vec3(0.008, 0.006, 0.005), mix(halo_fur, nose_leather, edge_blend), smoothstep(0.14, 0.62, not_nostril));
		rough = clamp(mix(0.66, 0.24, edge_blend) * mix(1.4, 1.0, not_nostril), 0.22, 0.86);
		spec = mix(0.38, 0.62, edge_blend * not_nostril);
		rim_a = 0.10;
	} else if (loai == 4) {
		mediump float edge = abs(UV.x - 0.5) * 2.0;
		mediump float strands = 0.5 + 0.5 * sin(UV.x * 64.0 + UV.y * 16.0);
		mediump float alpha = (1.0 - smoothstep(0.36, 0.96, edge)) * mix(0.95, strands, smoothstep(0.32, 0.92, UV.y)) * smoothstep(1.0, 0.76, UV.y);
		if (alpha < 0.24) discard;
		alb = vec3(0.036, 0.026, 0.020) * (0.68 + 0.55 * strands) * COLOR.r;
		rough = 0.56;
		spec = 0.34;
		rim_a = 0.20;
	} else if (loai == 11) {
		lowp vec4 ec = texture(tex_alb, UV);
		if (ec.a < 0.25) discard;
		mediump float luma_e = dot(ec.rgb, vec3(0.30, 0.59, 0.11));
		mediump float is_iris = smoothstep(0.06, 0.16, luma_e) * (1.0 - smoothstep(0.46, 0.62, luma_e));
		mediump vec3 eye_col = ec.rgb * vec3(0.98, 0.95, 0.92) + vec3(0.14, 0.075, 0.025) * is_iris;
		mediump float eye_ao = (1.0 - smoothstep(0.08, 0.54, obj_nor.y) * 0.36) * (1.0 - smoothstep(0.48, 0.85, abs(obj_nor.x)) * 0.20);
		alb = eye_col * eye_ao;
		rough = 0.12;
		spec = 0.62;
		rim_a = 0.03;
	} else {
		lowp vec4 hc = texture(tex_alb, UV);
		if (hc.a < max(alpha_cut, 0.24)) discard;
		mediump float hb = clamp(1.0 - abs(obj_nor.y - 0.55) * 1.6, 0.0, 1.0);
		alb = hc.rgb + vec3(0.048, 0.034, 0.024) * (hb * hb * (0.45 + 0.55 * (1.0 - ndv)));
		rough = 0.52;
		spec = 0.32;
		rim_a = 0.18;
	}

	ALBEDO = alb;
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = 0.52;
	RIM = rim_a;
	RIM_TINT = 0.70;
	if (nor_depth > 0.001) {
		NORMAL_MAP = nor_map;
		NORMAL_MAP_DEPTH = nor_depth;
	}
}
