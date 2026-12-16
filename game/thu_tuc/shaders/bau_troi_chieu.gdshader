// Bầu trời chiều miền Tây: dải màu, quầng mặt trời, mây tích tĩnh (không dùng TIME -> radiance không tính lại mỗi khung).
shader_type sky;
render_mode use_half_res_pass;
#include "res://thu_tuc/shaders/nhieu.gdshaderinc"

uniform vec3 mau_dinh : source_color = vec3(0.20, 0.40, 0.78);
uniform vec3 mau_chan : source_color = vec3(0.88, 0.80, 0.68);
uniform float may = 0.5;
uniform float sang = 1.0;

void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y, 0.0);
	vec3 col = mix(mau_chan, mau_dinh, pow(h, 0.42));
	if (d.y < 0.0) col = mau_chan * 0.75;
	vec3 sd = LIGHT0_DIRECTION;
	float mu = max(dot(d, sd), 0.0);
	vec3 lc = LIGHT0_COLOR * LIGHT0_ENERGY;
	col += lc * (pow(mu, 6.0) * 0.18 + pow(mu, 48.0) * 0.45);
	col = mix(col, vec3(1.0, 0.72, 0.42), pow(mu, 3.0) * (1.0 - h) * 0.35);
	if (!AT_CUBEMAP_PASS) {
		col += lc * smoothstep(0.99955, 0.9998, dot(d, sd)) * 25.0;
	}
	if (d.y > 0.0) {
		vec2 uv = d.xz / (d.y + 0.07);
		float c = fbm2(uv * 1.1 + vec2(3.0, 1.0)) + (fbm2(uv * 4.3) - 0.5) * 0.25;
		c = smoothstep(1.0 - may, 1.0 - may + 0.3, c);
		float fade = smoothstep(0.0, 0.12, d.y);
		float day = fbm2(uv * 1.1 + vec2(3.12, 1.05));
		vec3 cc = mix(vec3(0.98, 0.95, 0.92), vec3(0.50, 0.53, 0.60), smoothstep(0.45, 0.9, day) * 0.7);
		cc += vec3(1.0, 0.68, 0.38) * pow(mu, 5.0) * 1.2;
		col = mix(col, cc, c * fade * 0.92);
	}
	COLOR = col * sang;
}
