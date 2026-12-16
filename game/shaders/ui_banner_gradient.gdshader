shader_type canvas_item;
// Shader Trình Chiếu Banner Sắc Nét + Dải Trong Suốt Gradient (AAA Title / Carousel Banner — Godot 4.8):
// - Làm nét thích ứng cục bộ (CAS Micro-Sharpen) giúp tranh banner giữ chi tiết sắc cạnh ở 1080p/1440p/4K.
// - Hiệu ứng Ken Burns trôi nhẹ mượt mà (zoom + pan).
// - Dải mờ trong suốt gradient 4 biên & dải lụa ánh sáng thần tiên lướt nhẹ giúp hòa quyền tự nhiên với cảnh 3D thật.
// - Bo góc SDF khử răng cưa khi dùng cho thẻ thumbnail banner.

uniform float sharpen_amt : hint_range(0.0, 0.8) = 0.28;
uniform float zoom : hint_range(1.0, 1.25) = 1.04;
uniform vec2 pan = vec2(0.0, 0.0);

// Dải trong suốt gradient 4 phía (0 = không mờ, >0 = tỉ lệ vùng chuyển mờ trong suốt)
uniform float fade_left : hint_range(0.0, 0.85) = 0.0;
uniform float fade_right : hint_range(0.0, 0.85) = 0.0;
uniform float fade_top : hint_range(0.0, 0.6) = 0.0;
uniform float fade_bottom : hint_range(0.0, 0.85) = 0.0;
uniform float base_alpha : hint_range(0.0, 1.0) = 1.0;

// Phủ dải màu trong suốt gradient (ví dụ làm dịu bên trái để chữ menu kính mờ nổi rõ)
uniform vec4 grad_left_col : source_color = vec4(0.035, 0.042, 0.058, 0.72);
uniform vec4 grad_right_col : source_color = vec4(0.035, 0.042, 0.058, 0.08);
uniform vec4 grad_bottom_col : source_color = vec4(0.030, 0.034, 0.045, 0.78);
uniform float grad_bottom_h : hint_range(0.0, 0.8) = 0.36;

// Dải ánh sáng thần tiên trong suốt trôi xiên (translucent ethereal gradient ribbon)
uniform vec4 ribbon_col : source_color = vec4(0.95, 0.84, 0.56, 0.14);
uniform float ribbon_speed : hint_range(0.0, 0.5) = 0.045;
uniform float vignette_amt : hint_range(0.0, 0.6) = 0.22;

// Bo góc SDF (dùng cho thẻ banner carousel; đặt 0.0 cho nền toàn màn hình)
uniform float corner_radius : hint_range(0.0, 32.0) = 0.0;
uniform vec2 rect_size = vec2(1920.0, 1080.0);

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	float shape_a = 1.0;
	if (corner_radius > 0.2) {
		vec2 sz = max(rect_size, vec2(4.0));
		vec2 px = (UV - vec2(0.5)) * sz;
		float rad = min(corner_radius, min(sz.x, sz.y) * 0.48);
		float dist = sd_round_box(px, sz * 0.5 - vec2(0.5), rad);
		shape_a = 1.0 - smoothstep(-0.75, 0.75, dist);
		if (shape_a <= 0.002) {
			discard;
		}
	}

	// UV Ken Burns mượt (luôn giữ trong [0, 1])
	vec2 uv = (UV - vec2(0.5)) / max(zoom, 1.0) + vec2(0.5) + pan;
	uv = clamp(uv, vec2(0.002), vec2(0.998));

	// CAS Micro-Sharpen 5-tap chống mờ khi scale (giữ nét tranh banner 1080p/4K)
	vec2 texel = TEXTURE_PIXEL_SIZE;
	vec3 c = texture(TEXTURE, uv).rgb;
	if (sharpen_amt > 0.01) {
		vec3 n = texture(TEXTURE, uv + vec2(0.0, -texel.y)).rgb;
		vec3 s = texture(TEXTURE, uv + vec2(0.0,  texel.y)).rgb;
		vec3 e = texture(TEXTURE, uv + vec2( texel.x, 0.0)).rgb;
		vec3 w = texture(TEXTURE, uv + vec2(-texel.x, 0.0)).rgb;
		vec3 mn = min(c, min(min(n, s), min(e, w)));
		vec3 mx = max(c, max(max(n, s), max(e, w)));
		// Tự hạn chế làm nét ở biên tương phản cực gắt để không tạo quầng trắng halo
		vec3 contrast = clamp(1.0 - (mx - mn) * 1.4, 0.25, 1.0);
		vec3 sharp = c * 5.0 - (n + s + e + w);
		c = mix(c, clamp(mix(c, sharp, 0.35), mn * 0.92, mx * 1.08), sharpen_amt * contrast);
	}

	// Phủ dải gradient màu ngang (trái -> phải) + đáy lên trên để làm nổi khối UI kính mờ
	vec4 h_grad = mix(grad_left_col, grad_right_col, smoothstep(0.0, 0.78, UV.x));
	c = mix(c, h_grad.rgb, h_grad.a);
	if (grad_bottom_h > 0.01) {
		float bf = smoothstep(1.0 - grad_bottom_h, 1.0, UV.y);
		c = mix(c, grad_bottom_col.rgb, grad_bottom_col.a * bf);
	}

	// Dải lụa ánh sáng thần tiên trong suốt trôi xiên nhẹ
	if (ribbon_col.a > 0.002) {
		float phase = fract(TIME * ribbon_speed);
		float d1 = UV.x * 0.78 + UV.y * 0.62;
		float wave1 = exp(-pow((d1 - (phase * 2.2 - 0.5)) * 5.2, 2.0));
		float wave2 = exp(-pow((d1 - (fract(phase + 0.5) * 2.2 - 0.5)) * 8.5, 2.0)) * 0.45;
		c += ribbon_col.rgb * ribbon_col.a * (wave1 + wave2);
	}

	// Vignette tinh tế chuẩn điện ảnh AAA
	vec2 vp = UV - vec2(0.5);
	float vig = 1.0 - dot(vp, vp) * vignette_amt * 2.4;
	c *= clamp(vig, 0.62, 1.04);

	// Dải trong suốt alpha gradient 4 phía (hòa cảnh 3D sống động xuyên qua banner!)
	float alpha = base_alpha * shape_a * COLOR.a;
	if (fade_left > 0.001) {
		alpha *= smoothstep(0.0, fade_left, UV.x);
	}
	if (fade_right > 0.001) {
		alpha *= smoothstep(0.0, fade_right, 1.0 - UV.x);
	}
	if (fade_top > 0.001) {
		alpha *= smoothstep(0.0, fade_top, UV.y);
	}
	if (fade_bottom > 0.001) {
		alpha *= smoothstep(0.0, fade_bottom, 1.0 - UV.y);
	}

	COLOR = vec4(c, alpha);
}
