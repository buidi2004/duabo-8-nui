// Cỏ chết / cỏ úa khô phơi nắng rạp trên bờ đê & chân hàng rào An Giang:
// lấy hình dáng sợi cỏ glTF thật nhưng chuyển độ sáng sang bảng màu rơm vàng héo, cỏ chết nâu xám (không bị ám xanh đậm!).
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_alb : source_color, filter_linear_mipmap;
uniform sampler2D tex_nor : hint_normal, filter_linear_mipmap;
uniform sampler2D tex_nhieu : filter_linear_mipmap, repeat_enable;
uniform vec3 mau_rom_sang : source_color = vec3(0.68, 0.54, 0.30);
uniform vec3 mau_chet_toi : source_color = vec3(0.30, 0.22, 0.12);

varying float h_local;
varying vec2 v_var;

void vertex() {
	h_local = clamp(VERTEX.y * 5.2, 0.0, 1.0);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Gió mùa thổi xào xạc đám cỏ khô rạp nắng
	float sway = sin(TIME * 2.5 + w.x * 0.65 + w.z * 0.55) * 0.032 + sin(TIME * 5.4 + w.x * 1.9) * 0.010;
	VERTEX.x += sway * h_local;
	VERTEX.z += sway * 0.65 * h_local;
	// Nghiêng nhẹ pháp tuyến lên trên để sợi cỏ rơm khô bắt sáng vàng óng rõ ràng cả từ góc toàn cảnh trên cao
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.48));
	vec2 wp_xz = w.xz + vec2(sway, sway * 0.65) * h_local;
	v_var = vec2(textureLod(tex_nhieu, wp_xz * 0.14, 0.0).r, textureLod(tex_nhieu, wp_xz * 0.38, 0.0).g);
}

void fragment() {
	vec4 tx = texture(tex_alb, UV);
	if (tx.a < 0.38) discard;

	float lum = dot(tx.rgb, vec3(0.26, 0.60, 0.14));
	float patch_n = v_var.x;
	float dry_var = v_var.y;

	// Sắc rơm vàng bạc & cỏ chết nâu xám tự nhiên (cân bằng R/G, sáng thoáng rõ từng bụi cỏ khô!)
	float t_blade = smoothstep(0.02, 0.24, lum);
	vec3 col = mix(mau_chet_toi, mau_rom_sang, clamp(t_blade * 0.60 + h_local * 0.52, 0.0, 1.0));
	vec3 bac_nang = vec3(0.46, 0.39, 0.22);
	vec3 xam_kho = vec3(0.18, 0.155, 0.095);
	col = mix(col, bac_nang, smoothstep(0.46, 0.84, patch_n) * 0.52);
	col = mix(col, xam_kho, smoothstep(0.58, 0.88, dry_var) * 0.40);
	col *= mix(0.68, 1.16, h_local);

	ALBEDO = col;
	NORMAL_MAP = texture(tex_nor, UV).rgb;
	NORMAL_MAP_DEPTH = 0.72;
	ROUGHNESS = 0.94;
	SPECULAR = 0.12;
	BACKLIGHT = col * (0.48 + 0.25 * h_local);
}
