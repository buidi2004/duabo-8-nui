// AMD FidelityFX CAS (Contrast Adaptive Sharpening) chuẩn nhẹ cho GTX 1650 (~0.1 ms GPU):
// Khôi phục độ sắc nét vi mô (lông bò, vân bùn, sợi khăn rằn, nan tre, ngói chùa) sau FSR2/TAA
// mà không tạo viền hào quang (anti-ringing thích ứng theo độ tương phản cục bộ).
shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float sharpness : hint_range(0.0, 1.0) = 0.42;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 e = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	if (sharpness <= 0.005) {
		COLOR = vec4(e, 1.0);
	} else {
		vec3 b = textureLod(screen_tex, SCREEN_UV + vec2(0.0, -px.y), 0.0).rgb;
		vec3 d = textureLod(screen_tex, SCREEN_UV + vec2(-px.x, 0.0), 0.0).rgb;
		vec3 f = textureLod(screen_tex, SCREEN_UV + vec2(px.x, 0.0), 0.0).rgb;
		vec3 h = textureLod(screen_tex, SCREEN_UV + vec2(0.0, px.y), 0.0).rgb;

		// Độ sáng luma nhanh (ưu tiên kênh G theo công thức gốc AMD FidelityFX CAS)
		float lb = b.g * 0.5 + (b.r + b.b) * 0.25;
		float ld = d.g * 0.5 + (d.r + d.b) * 0.25;
		float le = e.g * 0.5 + (e.r + e.b) * 0.25;
		float lf = f.g * 0.5 + (f.r + f.b) * 0.25;
		float lh = h.g * 0.5 + (h.r + h.b) * 0.25;

		float mn = min(min(min(lb, ld), min(lf, lh)), le);
		float mx = max(max(max(lb, ld), max(lf, lh)), le);

		// Hệ số thích ứng độ tương phản: tự giảm làm nét ở cạnh tương phản gắt (lá cây/trời) -> 0 viền halo!
		float amp = clamp(min(mn, 1.0 - mx) / max(mx, 1e-4), 0.0, 1.0);
		amp = sqrt(amp);
		float peak = -1.0 / mix(8.0, 5.0, sharpness);
		float w = amp * peak;

		vec3 out_col = ((b + d + f + h) * w + e) / (1.0 + 4.0 * w);
		COLOR = vec4(clamp(out_col, vec3(0.0), vec3(1.0)), 1.0);
	}
}
