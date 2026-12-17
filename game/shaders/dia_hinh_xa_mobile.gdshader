// Địa hình nền xa Bảy Núi bản Mobile TBDR (mediump FP16 + specular_disabled -> 0 lấy mẫu Radiance Cubemap ở chân trời 2-15km!)
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

uniform sampler2D albedo_xa : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_xa : filter_linear_mipmap, repeat_disable;
uniform sampler2D nhieu : filter_linear_mipmap, repeat_enable;
uniform vec2 goc_xa = vec2(0.0);
uniform vec2 kich_thuoc_xa = vec2(1.0);
uniform vec2 pixel_xa = vec2(1.0);
uniform float do_rung = 1.0;

varying vec2 v_uv_xa;
varying mediump vec2 v_uv_n;
varying mediump float v_wy;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_uv_xa = (wp.xz - goc_xa) / kich_thuoc_xa;
	v_uv_n = mod(wp.xz * 0.014, 16.0);
	v_wy = wp.y;
}

void fragment() {
	lowp vec4 a = texture(albedo_xa, v_uv_xa + pixel_xa * 0.25);
	mediump vec3 nt = texture(normal_xa, v_uv_xa + pixel_xa * 0.5).rgb * 2.0 - 1.0;
	mediump vec3 nw = normalize(vec3(nt.r, nt.b, -nt.g));

	mediump float xanh = clamp((a.g - a.r) * 5.0 + 0.15, 0.0, 1.0) * (1.0 - a.a);
	mediump float nui = smoothstep(16.0, 85.0, v_wy);
	mediump float n1 = texture(nhieu, v_uv_n).r;

	mediump vec3 col = a.rgb * mix(1.0, 0.88 + 0.24 * n1, xanh * do_rung);
	if (nui > 0.01) {
		mediump float da = smoothstep(0.36, 0.68, (1.0 - nw.y) + (n1 - 0.5) * 0.28) * nui;
		col = mix(col, vec3(0.30, 0.28, 0.24) * (0.85 + 0.30 * n1), da * 0.40);
	}
	mediump vec3 col_nuoc = mix(col * 0.72, vec3(0.11, 0.12, 0.09), 0.45);
	ALBEDO = mix(col, col_nuoc, a.a);
	ROUGHNESS = 0.92;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
}
