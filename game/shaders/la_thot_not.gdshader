// Lá thốt nốt (Borassus flabellifer): lá hình quạt xếp nếp, rìa xẻ thùy, xuyên sáng khi ngược nắng.
// UV.x = góc dọc quạt (0..1), UV.y = bán kính (0 = cuống, 1 = mép). COLOR.r = độ héo (0 xanh, 1 khô).
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 mau_xanh : source_color = vec3(0.24, 0.32, 0.12);
uniform vec3 mau_xanh_non : source_color = vec3(0.42, 0.48, 0.18);
uniform vec3 mau_kho : source_color = vec3(0.42, 0.31, 0.17);
uniform vec3 mau_xuyen : source_color = vec3(0.45, 0.55, 0.12);  // màu khi ánh sáng xuyên qua lá
uniform float so_thuy = 46.0;
uniform float gio_lac : hint_range(0.0, 0.3) = 0.06;

varying float heo;

float hash(float n) { return fract(sin(n) * 43758.5453); }

void vertex() {
	heo = COLOR.r;
	// Lá đung đưa: mép lá dao động mạnh hơn cuống.
	vec3 goc = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float pha = goc.x * 0.37 + goc.z * 0.21 + UV.x * 2.0;
	VERTEX += NORMAL * sin(TIME * 1.7 + pha) * gio_lac * UV.y * UV.y;
}

void fragment() {
	float a = UV.x * so_thuy;
	float id = floor(a);
	float f = fract(a);
	// Thùy lá: rách từ khoảng 55% bán kính ra mép, mỗi thùy dài ngắn khác nhau.
	float bat_dau = 0.5 + hash(id + floor(heo * 7.0) * 13.0) * 0.25;
	float khe = smoothstep(bat_dau, 1.0, UV.y) * 0.45;
	float le = abs(f - 0.5) * 2.0;           // 0 giữa thùy, 1 ở khe
	float mep = 1.0 - smoothstep(0.92, 1.0, UV.y + hash(id * 3.1) * 0.06);
	ALPHA = step(le, 1.0 - khe) * mep;
	ALPHA_SCISSOR_THRESHOLD = 0.5;

	// Nếp gấp: sáng/tối xen kẽ theo từng thùy.
	float nep = sin(f * PI);
	vec3 mau = mix(mau_xanh, mau_xanh_non, hash(id) * 0.5 + UV.y * 0.3);
	mau = mix(mau, mau_kho, heo);
	ALBEDO = mau * mix(0.75, 1.05, nep);
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	NORMAL_MAP = normalize(vec3((f - 0.5) * 0.9, 0.0, 1.0)) * 0.5 + 0.5;
	BACKLIGHT = mix(mau_xuyen, mau_kho * 0.6, heo) * 0.8;
}
