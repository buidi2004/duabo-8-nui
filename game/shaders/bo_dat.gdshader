// Bờ ruộng / bờ bao trường đua: mặt trên cỏ lẫn đất giẫm, sườn đất ướt.
shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D nhieu : repeat_enable, filter_linear_mipmap;
uniform sampler2D nhieu_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float giam_co = 0.0;   // 1 = bờ bao đông người giẫm, ít cỏ

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n1 = texture(nhieu, wp.xz * 0.05).r;
	float n2 = texture(nhieu, wp.xz * 0.4).r;
	float n3 = texture(nhieu, wp.xz * 2.2 + wp.y).r;
	float tren = smoothstep(0.75, 0.95, wn.y);
	float co = smoothstep(0.35, 0.6, n1 * 0.7 + n2 * 0.4 - giam_co * 0.35) * mix(0.55, 1.0, tren);
	vec3 dat = mix(vec3(0.2, 0.15, 0.1), vec3(0.36, 0.29, 0.19), n2 * 0.7 + n3 * 0.3);
	dat = mix(dat * 0.55, dat, smoothstep(0.1, 0.5, wp.y + 0.2));   // chân bờ ướt
	vec3 cvx = mix(vec3(0.07, 0.15, 0.03), vec3(0.25, 0.32, 0.07), n3 * 0.6 + n1 * 0.4);
	ALBEDO = mix(dat, cvx, co);
	ROUGHNESS = mix(mix(0.6, 0.92, smoothstep(0.0, 0.4, wp.y + 0.2)), 0.85, co);
	vec3 nm = texture(nhieu_n, wp.xz * 1.3 + wp.y * 0.7).xyz * 2.0 - 1.0;
	vec3 n = normalize(wn + vec3(nm.x, 0.0, nm.y) * 0.45);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	BACKLIGHT = vec3(0.08, 0.12, 0.02) * co;
}
