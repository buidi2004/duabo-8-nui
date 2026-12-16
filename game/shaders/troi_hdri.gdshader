// Bầu trời HDRI (Poly Haven, CC0) với hướng quay điều khiển được.
// Quy ước: phi = 0 là hướng Bắc (-Z), phi = 90° là hướng Đông (+X).
// Ảnh HDRI pixel (u, v) <-> hướng: phi = (u - xoay) * TAU, theta = v * PI.
shader_type sky;

uniform sampler2D hdri : filter_linear, repeat_enable;
uniform float xoay = 0.0;
uniform float nang_luong = 1.0;
uniform float kep_radiance = 10.0;   // kẹp đĩa mặt trời khi tính ánh sáng môi trường (đã có DirectionalLight)
uniform float bao_hoa = 1.0;
uniform vec3 mau_ngam : source_color = vec3(1.0);

vec3 lay(vec3 d) {
	float phi = atan(d.x, -d.z);
	float u = fract(phi / TAU + xoay);
	float v = acos(clamp(d.y, -1.0, 1.0)) / PI;
	return texture(hdri, vec2(u, v)).rgb;
}

void sky() {
	vec3 d = EYEDIR;
	vec3 c;
	if (d.y >= 0.0) {
		c = lay(d);
	} else {
		// dưới chân trời: lấy màu chân trời, tối dần (địa hình che gần hết)
		vec3 hz = lay(normalize(vec3(d.x, 0.002, d.z)));
		c = mix(hz, hz * vec3(0.45, 0.42, 0.36), clamp(-d.y * 4.0, 0.0, 1.0));
	}
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(l), c, bao_hoa) * mau_ngam * nang_luong;
	if (AT_CUBEMAP_PASS) {
		c = min(c, vec3(kep_radiance));
	}
	COLOR = c;
}
