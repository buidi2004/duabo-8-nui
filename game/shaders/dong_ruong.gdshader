// Đồng ruộng quanh trường đua: mỗi ô ruộng (theo lưới bờ) có loại riêng đọc từ texture o_ruong:
// <0.3 lúa xanh | <0.55 lúa ngả vàng | <0.85 ruộng ngập nước (soi bóng trời) | còn lại gốc rạ, bùn.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D o_ruong : filter_nearest, repeat_enable;
uniform sampler2D nhieu : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nhieu_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 goc_o = vec2(-1536.0, -1024.0);
uniform vec2 kich_o = vec2(48.0, 32.0);

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 q = (wp.xz - goc_o) / kich_o;
	vec2 o = floor(q);
	vec2 f = fract(q);
	float loai = texture(o_ruong, (o + 0.5) / 64.0).r;
	float bien = min(min(f.x, 1.0 - f.x) * kich_o.x, min(f.y, 1.0 - f.y) * kich_o.y);
	float n1 = texture(nhieu, wp.xz * 0.011).r;
	float n2 = texture(nhieu, wp.xz * 0.07).r;
	float n3 = texture(nhieu, wp.xz * 0.45).r;
	float kc = length(wp - CAMERA_POSITION_WORLD);
	float hang = mix(sin(wp.x * 22.0) * 0.5 + 0.5, 0.5, clamp(kc / 50.0, 0.0, 1.0));
	vec3 col;
	float rough = 0.85;
	float nuoc = 0.0;
	float bump = 0.35;
	if (loai < 0.3) {
		col = mix(vec3(0.045, 0.13, 0.025), vec3(0.17, 0.33, 0.05), n2 * 0.55 + hang * 0.25 + n1 * 0.3);
		rough = 0.8;
	} else if (loai < 0.55) {
		col = mix(vec3(0.24, 0.3, 0.06), vec3(0.52, 0.45, 0.14), n2 * 0.6 + n1 * 0.4) * (0.85 + 0.25 * hang);
		rough = 0.8;
	} else if (loai < 0.85) {
		col = vec3(0.035, 0.04, 0.03) * (0.8 + 0.4 * n3);
		float beo = smoothstep(0.62, 0.7, n3 * 0.6 + n2 * 0.5) * smoothstep(0.0, 6.0, bien);
		col = mix(col, vec3(0.12, 0.3, 0.05), beo);
		// mạ lấm tấm
		float ma = step(0.5, sin(wp.x * 18.0) * sin(wp.z * 18.0)) * smoothstep(0.5, 0.8, n1) * (1.0 - smoothstep(30.0, 60.0, kc));
		col = mix(col, vec3(0.2, 0.36, 0.06), ma * 0.7);
		rough = mix(0.03, 0.7, max(beo, ma));
		nuoc = 1.0 - max(beo, ma);
		bump = 0.04;
	} else {
		float rom = smoothstep(0.3, 0.9, sin(wp.x * 9.0 + n3 * 3.0) * 0.5 + 0.5);
		col = mix(vec3(0.17, 0.13, 0.085), vec3(0.42, 0.35, 0.18), rom * 0.6 + n3 * 0.4) * (0.8 + 0.3 * n2);
		rough = 0.92;
	}
	// mép ruộng sát bờ ẩm, sẫm
	col *= mix(0.62, 1.0, smoothstep(0.0, 1.8, bien));
	rough = mix(rough * 0.6, rough, smoothstep(0.0, 1.5, bien));
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	vec3 nm = texture(nhieu_n, wp.xz * mix(0.6, 0.12, nuoc) + vec2(TIME * 0.01, 0.0) * nuoc).xyz * 2.0 - 1.0;
	vec3 n = normalize(wn + vec3(nm.x, 0.0, nm.y) * bump);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
