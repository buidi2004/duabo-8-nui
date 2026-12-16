// Núi xa (núi Cấm, núi Tô...): rừng phủ xanh thẫm, đá granite lộ ở sườn dốc. Sương xa do Environment lo.
shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D nhieu : repeat_enable, filter_linear_mipmap;
uniform sampler2D nhieu_n : hint_normal, repeat_enable, filter_linear_mipmap;

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n1 = texture(nhieu, wp.xz * 0.0025).r;
	float n2 = texture(nhieu, wp.xz * 0.02).r;
	float n3 = texture(nhieu, wp.xz * 0.11).r;
	float doc = 1.0 - wn.y;
	vec3 rung = mix(vec3(0.025, 0.06, 0.02), vec3(0.09, 0.14, 0.04), n2 * 0.6 + n3 * 0.4);
	rung = mix(rung, vec3(0.13, 0.15, 0.06), smoothstep(0.6, 0.8, n1) * 0.5);
	float da = smoothstep(0.5, 0.75, doc + (n1 - 0.5) * 0.5 + (n3 - 0.5) * 0.3);
	da = max(da, smoothstep(0.72, 0.8, n2 * 0.6 + n3 * 0.5) * 0.85);
	vec3 da_col = vec3(0.27, 0.26, 0.23) * (0.7 + 0.5 * n3);
	vec3 chan = mix(vec3(0.15, 0.2, 0.06), vec3(0.3, 0.28, 0.12), n2);
	vec3 col = mix(rung, da_col, da);
	col = mix(chan, col, smoothstep(4.0, 30.0, wp.y));
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.8, da);
	vec3 nm = texture(nhieu_n, wp.xz * 0.05).xyz * 2.0 - 1.0;
	vec3 n = normalize(wn + vec3(nm.x, 0.0, nm.y) * 0.7);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
