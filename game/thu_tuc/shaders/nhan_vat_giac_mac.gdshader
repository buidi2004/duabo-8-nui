// Shader Giác Mạc kính ướt trong suốt (Cornea Glass Dome — Surface 9 của mắt 2 lớp chuẩn AAA):
// - Tạo điểm phản sáng (catchlight) sắc lẹm trên mặt cầu lồi nổi 1.6mm phía trước mống mắt sâu!
// - Giữ trọn độ trong suốt (alpha Fresnel nhẹ) để nhìn xuyên xuống mống mắt nâu hạt dẻ phía dưới có chiều sâu thật!
shader_type spatial;
render_mode blend_mix, depth_draw_never, specular_schlick_ggx;

void fragment() {
	vec3 n_v = normalize(NORMAL);
	vec3 v_v = normalize(VIEW);
	float ndv = clamp(dot(n_v, v_v), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 4.2);

	// Giác mạc trong suốt với viền Fresnel nước mắt mảnh + độ bóng kính cao tối đa -> bắt sáng mặt trời & bầu trời cực sắc!
	ALBEDO = vec3(0.015, 0.016, 0.018);
	ALPHA = clamp(0.022 + fres * 0.24, 0.022, 0.28);
	ROUGHNESS = 0.010;
	METALLIC = 0.0;
	SPECULAR = 1.0;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.005;
	RIM = 0.12;
	RIM_TINT = 0.35;
}
