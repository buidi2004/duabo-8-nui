// Bầu trời An Giang kết hợp HDRI 4K thật + mây tích nhiệt đới viền nắng vàng (Henyey-Greenstein) + hào quang mặt trời.
// KHÔNG dùng TIME trong sky shader để Godot chỉ nướng radiance cubemap 1 lần (tiết kiệm ~25 ms/khung trên GTX 1650!).
shader_type sky;
render_mode use_half_res_pass;

uniform sampler2D tex_hdri : source_color, filter_linear_mipmap;
uniform sampler2D tex_nhieu : filter_linear_mipmap, repeat_enable;
uniform float xoay_hdri = 0.0;
uniform float do_phu_may = 0.56;
uniform float cuong_do_troi = 1.05;
uniform vec3 mau_may_sang : source_color = vec3(1.0, 0.90, 0.74);
uniform vec3 mau_may_toi : source_color = vec3(0.30, 0.36, 0.48);
uniform vec3 mau_vien_nang : source_color = vec3(1.0, 0.68, 0.30);

float sample_cloud(vec2 uv) {
	vec2 w1 = uv * 0.24 + vec2(0.18, 0.09);
	vec2 w2 = uv * 0.58 - vec2(0.11, -0.07);
	vec2 w3 = uv * 1.45 + vec2(0.31, 0.17);
	float c1 = texture(tex_nhieu, w1).r;
	float c2 = texture(tex_nhieu, w2).g;
	float c3 = texture(tex_nhieu, w3).b;
	return c1 * 0.58 + c2 * 0.30 + c3 * 0.12;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	// Đọc nền HDRI 4K thật (xoay khớp vị trí mặt trời)
	float az = atan(d.x, -d.z) + xoay_hdri;
	float u = fract(az / TAU + 0.5);
	float v = acos(clamp(d.y, -1.0, 1.0)) / PI;
	vec3 col = texture(tex_hdri, vec2(u, v)).rgb * cuong_do_troi;

	vec3 sd = normalize(LIGHT0_DIRECTION);
	float mu = max(dot(d, sd), 0.0);
	vec3 lc = LIGHT0_COLOR * LIGHT0_ENERGY;

	// Quầng tán xạ Mie vừa phải + đĩa mặt trời gọn rực (không gây cháy trắng cả vùng núi/nhà!)
	float mie_wide = pow(mu, 6.0) * 0.055;
	float mie_tight = pow(mu, 56.0) * 0.22;
	float sun_core = smoothstep(0.99968, 0.99990, dot(d, sd)) * 7.5;
	col += lc * (mie_wide + mie_tight);
	if (!AT_CUBEMAP_PASS) {
		col += lc * sun_core;
	}

	// Mây tích (cumulus) cuồn cuộn đặc trưng chiều mùa nước nổi An Giang
	if (d.y > 0.015) {
		vec2 p = d.xz / (d.y + 0.14);
		float n_base = sample_cloud(p);
		float thresh = 1.0 - do_phu_may;
		float dens = smoothstep(thresh, thresh + 0.28, n_base);
		vec2 sun_step = normalize(sd.xz + vec2(1e-4)) * 0.075;
		float n_sun = sample_cloud(p + sun_step);
		float thickness = clamp((n_sun - n_base) * 2.8 + dens * 0.65, 0.0, 1.0);

		float hg = pow(mu, 4.0) * 0.65 + pow(mu, 18.0) * 1.45;
		vec3 cloud_col = mix(mau_may_sang, mau_may_toi, thickness * 0.78);
		float rim = (1.0 - thickness * 0.75) * smoothstep(0.05, 0.45, dens);
		cloud_col += mau_vien_nang * rim * (0.28 + hg * 1.15);
		float cirrus = smoothstep(0.56, 0.82, texture(tex_nhieu, p * vec2(0.18, 0.55) + vec2(0.12, 0.2)).g) * 0.24 * smoothstep(0.08, 0.35, d.y);

		float horizon_fade = smoothstep(0.015, 0.18, d.y) * smoothstep(0.95, 0.45, length(p) * 0.075);
		col = mix(col, mau_may_sang * 1.05, cirrus * horizon_fade * 0.6);
		col = mix(col, cloud_col, clamp(dens * 0.92, 0.0, 0.94) * horizon_fade);
	}

	COLOR = col;
}
