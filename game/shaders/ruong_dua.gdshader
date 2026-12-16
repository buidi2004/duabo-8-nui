// Ruộng đua: bùn ướt/khô + vũng nước phù sa + vết lún động (chân bò, bừa) vẽ vào texture vet_lun.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 mau_bun_kho : source_color = vec3(0.36, 0.29, 0.2);
uniform vec3 mau_bun_uot : source_color = vec3(0.15, 0.11, 0.075);
uniform vec3 mau_nuoc : source_color = vec3(0.2, 0.17, 0.11);
uniform sampler2D nhieu : repeat_enable, filter_linear_mipmap;
uniform sampler2D nhieu_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D vet_lun : hint_default_black, filter_linear;
uniform float muc_nuoc : hint_range(0.0, 1.0) = 0.46;
uniform float do_cao_go = 0.32;
uniform float do_lun = 0.3;
uniform vec4 vet_lun_rect = vec4(-75.0, -30.0, 150.0, 60.0);

varying vec3 wp;
varying vec3 wn;

float go(vec2 xz, float lod) {
	return textureLod(nhieu, xz * 0.017, lod).r * 0.65 + textureLod(nhieu, xz * 0.085 + 0.37, lod).r * 0.35;
}
float lun(vec2 xz) {
	return textureLod(vet_lun, (xz - vet_lun_rect.xy) / vet_lun_rect.zw, 0.0).r;
}
float cao(vec2 xz) {
	return go(xz, 0.0) * do_cao_go - lun(xz) * do_lun;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float e = 0.3;
	float h = cao(wp.xz);
	float hx = cao(wp.xz + vec2(e, 0.0));
	float hz = cao(wp.xz + vec2(0.0, e));
	VERTEX.y += h;
	wp.y += h;
	wn = normalize(vec3(-(hx - h) / e, 1.0, -(hz - h) / e));
	NORMAL = wn;
}

void fragment() {
	float l = lun(wp.xz);
	float g = texture(nhieu, wp.xz * 0.017).r * 0.65 + texture(nhieu, wp.xz * 0.085 + 0.37).r * 0.35;
	float hn = g - l * 0.55;
	float n3 = texture(nhieu, wp.xz * 0.6).r;
	float n4 = texture(nhieu, wp.xz * 2.7).r;
	float uot = smoothstep(muc_nuoc + 0.16, muc_nuoc - 0.01, hn + (n3 - 0.5) * 0.06);
	uot = max(uot, smoothstep(0.15, 0.6, l));
	float vung = smoothstep(muc_nuoc - 0.005, muc_nuoc - 0.06, hn);
	vec3 kho = mau_bun_kho * (0.8 + 0.35 * n4);
	// rơm rạ vụn trên chỗ khô
	float rom = smoothstep(0.78, 0.86, texture(nhieu, wp.xz * vec2(9.0, 3.0)).r) * (1.0 - uot);
	kho = mix(kho, vec3(0.55, 0.45, 0.24), rom * 0.6);
	vec3 col = mix(kho, mau_bun_uot * (0.85 + 0.3 * n3), uot);
	col = mix(col, mau_nuoc * (0.9 + 0.2 * n3), vung);
	col *= 1.0 - smoothstep(0.2, 0.9, l) * 0.25;    // rãnh vừa cày sẫm hơn
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.92, 0.32, uot), 0.02, vung);
	SPECULAR = 0.5;
	// chi tiết pháp tuyến: nứt bùn khô, gợn nước động
	vec3 nb = texture(nhieu_n, wp.xz * 0.9).xyz * 2.0 - 1.0;
	vec3 nr = texture(nhieu_n, wp.xz * 0.35 + vec2(TIME * 0.02, TIME * 0.013)).xyz * 2.0 - 1.0;
	vec3 nr2 = texture(nhieu_n, wp.xz * 0.5 - vec2(TIME * 0.017, -TIME * 0.021)).xyz * 2.0 - 1.0;
	vec2 d = mix(nb.xy * mix(0.55, 0.3, uot), (nr.xy + nr2.xy) * 0.035, vung);
	vec3 n = normalize(mix(wn, vec3(0.0, 1.0, 0.0), vung) + vec3(d.x, 0.0, d.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
