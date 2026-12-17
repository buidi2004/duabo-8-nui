// Shader Da Nài Bò bản Mobile TBDR (100% Opaque Early-Z, mediump FP16, 0 SSS/Clearcoat tránh lỗi biên dịch Forward Mobile Godot 4.8!)
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
#include "res://thu_tuc/shaders/nhieu.gdshaderinc"

uniform sampler2D tex_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D tex_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_detail : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D tex_bun_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D tex_bun_nr : filter_linear_mipmap, repeat_enable, hint_default_white;

uniform float bun_cao = 0.48;

instance uniform vec3 mau_long : source_color = vec3(0.72, 0.49, 0.27);
instance uniform float do_bun = 1.0;
instance uniform float do_mo_hoi = 0.25;
instance uniform float nhip_tho = 0.0;
instance uniform float sac_mat_do = 0.28;
instance uniform float bieu_cam_cang = 0.35;

varying vec3 rest_p;

void vertex() {
	rest_p = vec3(UV.x * 0.35, UV2.x, UV2.y);
}

void fragment() {
	lowp vec3 s_alb = texture(tex_alb, UV).rgb;
	mediump vec3 nor_map = texture(tex_nor, UV).rgb;
	lowp vec4 sm = texture(tex_detail, UV);
	mediump float has_sm = step(0.05, sm.g) * step(sm.g, 0.95);
	mediump float flush_m = sm.r * has_sm;
	mediump float base_rough = mix(0.64, sm.g, has_sm);
	mediump float wr_m = sm.b * has_sm;
	mediump float sss_m = mix(0.50, sm.a, has_sm);

	mediump float flush_k = flush_m * clamp(sac_mat_do, 0.0, 1.05);
	mediump vec3 alb = mix(s_alb, s_alb * vec3(1.06, 0.94, 0.90), flush_k * 0.20);
	mediump float wr_k = wr_m * clamp(bieu_cam_cang, 0.0, 1.10);
	lowp float ao = clamp(COLOR.r * (1.0 - wr_k * 0.14), 0.38, 1.0);

	mediump float is_nail = smoothstep(0.42, 0.30, base_rough);
	mediump float effort_sweat = smoothstep(0.44, 0.92, clamp(sac_mat_do, 0.0, 1.05));
	mediump float rough = clamp(base_rough - effort_sweat * 0.10, mix(0.46, 0.22, is_nail), 0.74);
	mediump float spec = mix(0.32 + effort_sweat * 0.10, 0.56, is_nail);
	mediump vec3 back_col = vec3(0.84, 0.28, 0.13) * (0.18 + 0.52 * sss_m);
	mediump float rim_a = 0.11;

	mediump float m = 0.0;
	if (do_bun > 0.004 && rest_p.y < 0.28) {
		vec3 mud_rp = vec3(UV.x * 1.28, UV2.x, UV2.y);
		mediump float mn = (noise3(mud_rp * vec3(14.0, 12.0, 14.0)) - 0.5) * 0.08;
		mediump float wade_h = min(bun_cao, 0.15) * mix(0.28, 1.12, clamp(do_bun, 0.0, 1.0));
		m = clamp(smoothstep(wade_h + 0.08, wade_h - 0.10, rest_p.y + mn) * smoothstep(0.0, 0.35, do_bun), 0.0, 0.88);
		if (m > 0.004) {
			vec2 buv = vec2(mud_rp.z + mud_rp.x, mud_rp.y) * 1.85;
			mediump vec3 mud_c = texture(tex_bun_alb, buv).rgb * vec3(0.38, 0.30, 0.20);
			lowp vec4 b_nr = texture(tex_bun_nr, buv);
			alb = mix(alb, mud_c, m * 0.88);
			rough = mix(rough, clamp(b_nr.a * 0.54, 0.32, 0.52), m * 0.85);
			spec = mix(spec, 0.36, m);
			rim_a = mix(rim_a, 0.05, m);
			nor_map = mix(nor_map, vec3(b_nr.rg, 1.0), m * 0.48);
		}
	}

	ALBEDO = alb;
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = 0.46;
	BACKLIGHT = back_col * (1.0 - m);
	RIM = rim_a;
	RIM_TINT = 0.68;
	NORMAL_MAP = nor_map;
	NORMAL_MAP_DEPTH = 0.70 + 0.10 * wr_k;
}
