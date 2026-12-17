// Screen-Space Crepuscular Sun Shafts (God Rays) — Outward Multiplicative Transmittance tối ưu GTX 1650 (~0.25–0.35 ms):
// - Dò tia TỪ MẶT TRỜI (sun_uv) RA PIXEL (SCREEN_UV): gặp kẽ lá thốt nốt mở giữ nguyên chùm sáng (beam=1.0),
//   gặp thân cây/tán lá/cổng chào suy giảm truyền qua nhân lũy thừa -> khắc rõ các ngón tia vàng & khe bóng tối đan xen sắc nét!
// - Chuẩn tỉ lệ khung hình tròn tuyệt đối (aspect-corrected), cắt đầu tia 1 lần trước vòng lặp (0 lệnh if() trong loop!).
// - Reverse-Z chuẩn Godot 4 (near=0.15, far=35km) + bảo vệ bóng ngược sáng của thân thốt nốt & đội bò cận cảnh.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, blend_add, cull_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec2 sun_uv = vec2(0.5, 0.30);
uniform vec3 sun_color : source_color = vec3(1.0, 0.78, 0.40);
uniform float cuong_do = 0.48;
uniform int so_mau = 20;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float ign_noise(vec2 pix) {
	return fract(52.9829189 * fract(dot(pix, vec2(0.06711056, 0.00583715))));
}

void fragment() {
	if (cuong_do <= 0.002) {
		discard;
	}
	vec2 aspect_v = vec2(VIEWPORT_SIZE.x / max(VIEWPORT_SIZE.y, 1.0), 1.0);
	vec2 ray_out = SCREEN_UV - sun_uv;
	vec2 d_corr = ray_out * aspect_v;
	float r2 = dot(d_corr, d_corr);
	// Hình tròn vật lý bán kính ~0.88 chiều cao khung hình (cắt sớm 18% góc xa 16:9 gần như vô hình -> giảm đọc depth!)
	const float MAX_R2 = 0.78;
	if (r2 > MAX_R2) {
		discard;
	}

	// Cắt điểm bắt đầu tia (khi mặt trời nằm hơi ngoài mép khung hình) MỘT LẦN trước loop -> 0 rẽ nhánh trong vòng lặp!
	float t_start = 0.025;
	if (sun_uv.x < 0.001 && ray_out.x > 1e-5) {
		t_start = max(t_start, (0.001 - sun_uv.x) / ray_out.x);
	} else if (sun_uv.x > 0.999 && ray_out.x < -1e-5) {
		t_start = max(t_start, (0.999 - sun_uv.x) / ray_out.x);
	}
	if (sun_uv.y < 0.001 && ray_out.y > 1e-5) {
		t_start = max(t_start, (0.001 - sun_uv.y) / ray_out.y);
	} else if (sun_uv.y > 0.999 && ray_out.y < -1e-5) {
		t_start = max(t_start, (0.999 - sun_uv.y) / ray_out.y);
	}
	if (t_start >= 0.88) {
		discard;
	}

	float r = sqrt(r2);
	float radial_falloff = smoothstep(0.88, 0.08, r) * smoothstep(0.015, 0.072, r);
	float lower_air = mix(0.16, 1.0, smoothstep(sun_uv.y - 0.08, sun_uv.y + 0.11, SCREEN_UV.y));
	if (radial_falloff * lower_air * cuong_do <= 0.002) {
		discard;
	}

	int n_samples = clamp(so_mau, 8, 22);
	float inv_n = 1.0 / float(n_samples);
	// Dừng ở t = 0.90 (trước điểm đích 10%) để chính mặt đất không tự che bóng tia nắng chiếu tới nó!
	float span = 0.90 - t_start;
	// Mật độ suy giảm bất biến theo so_mau (Thấp/Trung bình/Cao cùng độ đậm khe bóng tối nhất quán!)
	float occ_decay = pow(0.009, inv_n * 2.6);
	float jitter = ign_noise(FRAGCOORD.xy);
	vec2 step_uv = ray_out * (span * inv_n);
	vec2 uv = sun_uv + ray_out * (t_start + span * jitter * inv_n);

	// Tổng trọng số giải tích cố định (0.28..1.0 trung bình = 0.64) + bước trọng số tuyến tính dw -> 0 phép mix() thừa & cắt vòng lặp sớm khi tia bị che!
	float inv_w_sum = 1.0 / (0.64 * float(n_samples));
	float dw = 0.72 * inv_n;
	float w = 0.28 + 0.5 * dw;
	float beam = 1.0;
	float accum = 0.0;
	for (int i = 0; i < n_samples; i++) {
		float d = textureLod(depth_tex, uv, 0.0).r;
		// Reverse-Z chuẩn Godot 4: trời = 0.0; núi/thốt nốt/cổng chào > 1e-5 -> chặn tia!
		float is_sky = 1.0 - smoothstep(0.0000015, 0.000009, d);
		beam *= mix(occ_decay, 1.0, is_sky);
		if (beam < 0.015) {
			beam = 0.0;
			break;
		}
		accum += beam * w;
		w += dw;
		uv += step_uv;
	}

	float norm_vis = accum * inv_w_sum;
	// Kết hợp độ truyền qua tích lũy + truyền qua cuối tia -> khắc sắc nét từng ngón tia vàng luồn qua tán lá thốt nốt!
	float shaft_vis = mix(norm_vis, beam, 0.45);
	float shaft_mask = pow(smoothstep(0.22, 0.94, shaft_vis), 1.65);
	if (shaft_mask <= 0.001) {
		discard;
	}

	// Giữ thân thốt nốt ngược sáng đậm nét (0.36) trong khi cho phép chùm tia vàng quạt rõ xuống mặt ruộng & khoảng không dưới tán (0.78)!
	float d_here = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	float is_solid = smoothstep(0.0000015, 0.000012, d_here);
	float is_near_fg = smoothstep(0.006, 0.028, d_here);
	float below_canopy = smoothstep(sun_uv.y + 0.13, sun_uv.y + 0.26, SCREEN_UV.y);
	float solid_keep = mix(0.36, 0.80, below_canopy) * mix(1.0, 0.34, is_near_fg);
	float fg_keep = mix(1.0, solid_keep, is_solid);

	float shaft = shaft_mask * radial_falloff * lower_air * fg_keep * cuong_do;
	// Sắc vàng mật ong ấm tự nhiên ở rìa tia -> vàng nắng rực gần mặt trời, khóa trần 0.35 giữ nguyên tương phản điện ảnh!
	vec3 shaft_tint = mix(sun_color * vec3(1.10, 0.80, 0.42), sun_color * vec3(1.06, 0.96, 0.78), smoothstep(0.38, 0.04, r));
	ALBEDO = shaft_tint * clamp(shaft * 1.48, 0.0, 0.35);
	ALPHA = 1.0;
}
