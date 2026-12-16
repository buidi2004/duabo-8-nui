// Mái nhà cũ kỹ miền Nam (ngói đất nung âm dương/vảy cá đóng rêu, mái lá dừa nước cũ mục, mái tôn bạc phếch rỉ sét):
// dùng texture PBR CC0 thật kết hợp rêu mốc, vệt nước mưa chảy dọc mái và biến thiên cũ tự nhiên theo vị trí thế giới.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_rgh : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_nhieu : filter_linear_mipmap, repeat_enable;

uniform vec3 mau_goc : source_color = vec3(0.58, 0.24, 0.12);
uniform float uv_scale = 0.55;
uniform float do_reu = 0.72;
uniform float do_ri = 0.0;
uniform float do_kim_loai = 0.0;
uniform float do_nham = 0.86;

varying vec3 wp;
varying vec3 lp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lp = VERTEX;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec3 an = abs(wn);
	vec2 uv = an.y > 0.35 ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
	float dist = length(CAMERA_POSITION_WORLD - wp);
	float detail_fade = smoothstep(120.0, 20.0, dist);

	vec3 t_alb = texture(tex_alb, uv * uv_scale).rgb;
	vec3 t_nor = (detail_fade > 0.001) ? (texture(tex_nor, uv * uv_scale).rgb * 2.0 - 1.0) : vec3(0.0, 0.0, 1.0);
	float t_rgh = texture(tex_rgh, uv * uv_scale).r;

	// Nhiễu phong hóa đa tầng gộp kênh RGB (giảm 2 texture tap/pixel, giữ nguyên 100% lớp rêu/ngói cũ!)
	vec3 n_lo = texture(tex_nhieu, wp.xz * 0.045).rgb;
	float macro = n_lo.r;
	float mid_age = n_lo.b;
	float patch_n = texture(tex_nhieu, wp.xz * 0.24).g;
	float micro = texture(tex_nhieu, uv * 1.25).r;
	float top_face = smoothstep(0.15, 0.55, wn.y);
	float streak = (top_face > 0.001 && (do_reu > 0.001 || do_ri > 0.01)) ? texture(tex_nhieu, vec2(uv.x * 1.10 + macro * 0.2, uv.y * 0.18)).b : 0.5;

	// Ngói từng viên khác màu (có viên cháy sẫm lâu năm, có viên đất nung mới vá cam sáng lác đác)
	vec2 tile_cell = floor(uv * uv_scale * vec2(5.0, 3.2));
	float tile_h = hash21(tile_cell);
	float tile_dark = smoothstep(0.18, 0.85, tile_h);
	float patch_tile = smoothstep(0.91, 0.96, tile_h) * (1.0 - step(0.01, do_ri)) * step(0.55, uv_scale);

	vec3 col = COLOR.rgb * mau_goc * (0.36 + 0.94 * t_alb);
	col *= mix(0.56, 1.12, tile_dark * 0.45 + macro * 0.30 + micro * 0.25);
	// Vài viên ngói vá thay thế sáng cam đất nung rải rác phá sự đều tăm tắp
	col = mix(col, vec3(0.32, 0.095, 0.032) * (0.65 + 0.65 * t_alb), patch_tile * 0.72);

	// Khe trũng giữa các hàng ngói tích bụi đen & rêu xanh đậm (bỏ qua toàn bộ khi là gầm mái top_face == 0!)
	float moss_clump = 0.0;
	if (top_face > 0.001 && do_reu > 0.001) {
		float crevice = clamp(1.0 - dot(t_alb, vec3(0.5, 0.35, 0.15)) * 1.35, 0.0, 1.0);
		float rain_soot = top_face * smoothstep(0.28, 0.76, patch_n * 0.46 + mid_age * 0.30 + streak * 0.44 + crevice * 0.28) * do_reu;
		moss_clump = top_face * smoothstep(0.54, 0.84, patch_n * 0.58 + mid_age * 0.36 + crevice * 0.34 - macro * 0.12) * do_reu;
		float lichen_spot = top_face * smoothstep(0.70, 0.90, micro * 0.55 + patch_n * 0.55) * do_reu * (1.0 - step(0.01, do_ri));
		col = mix(col, col * vec3(0.26, 0.23, 0.19), rain_soot * 0.80);
		col = mix(col, vec3(0.016, 0.030, 0.007) * (0.65 + 0.60 * micro), moss_clump * 0.78);
		col = mix(col, vec3(0.14, 0.145, 0.11), lichen_spot * 0.42);
	}

	// Vết rỉ sét cam nâu loang sâu cho mái tôn cũ (màu tuyến tính chuẩn)
	float rust_mask = 0.0;
	if (do_ri > 0.01 && top_face > 0.001) {
		rust_mask = top_face * smoothstep(0.32, 0.74, patch_n * 0.60 + streak * 0.52 + mid_age * 0.24) * do_ri;
		vec3 rust_col = mix(vec3(0.12, 0.030, 0.008), vec3(0.055, 0.020, 0.007), micro);
		col = mix(col, rust_col, rust_mask * 0.88);
	}

	// Bóng ẩm tối gầm mái đua
	float under_dark = smoothstep(0.05, -0.35, wn.y);
	col *= mix(1.0, 0.46, under_dark);

	vec3 nw = wn;
	if (detail_fade > 0.001) {
		vec3 pert = an.y > 0.35 ? vec3(t_nor.x, 0.0, t_nor.y) : (an.x > an.z ? vec3(0.0, t_nor.y, t_nor.x) : vec3(t_nor.x, t_nor.y, 0.0));
		nw = normalize(wn + pert * (0.92 * detail_fade));
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	ALBEDO = col;
	METALLIC = do_kim_loai * (1.0 - rust_mask * 0.85) * (1.0 - moss_clump * 0.9);
	ROUGHNESS = clamp(mix(do_nham * (0.74 + 0.42 * t_rgh), 0.96, max(moss_clump, rust_mask)), 0.46, 0.98);
	SPECULAR = mix(0.30, 0.14, max(moss_clump, rust_mask));
}
