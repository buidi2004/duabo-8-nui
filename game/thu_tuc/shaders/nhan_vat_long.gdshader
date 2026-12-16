// Shader alpha mượt chuyên biệt cho Lông mày & Lông mi 3D MakeHuman (KHÔNG dùng discard răng cưa!):
// - Hòa trộn mượt từng sợi tơ ở đầu mày & đuôi mi vào da 2048px phía dưới như MetaHuman / điện ảnh.
// - Giữ sắc nâu đen espresso tự nhiên có ánh sợi nhẹ dưới nắng, hoàn toàn không bị vệt bút lông đen cứng!
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_alb : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha_gain = 1.15;
uniform vec3 tint_mau : source_color = vec3(0.055, 0.042, 0.036);

void fragment() {
	vec4 hc = texture(tex_alb, UV);
	float a = clamp(hc.a * alpha_gain, 0.0, 1.0);
	if (a < 0.015) discard;
	float luma = dot(hc.rgb, vec3(0.30, 0.59, 0.11));
	// Sắc lông mày / lông mi nâu đen châu Á có chuyển độ sáng sợi tự nhiên (không phẳng đen #000!)
	ALBEDO = tint_mau * (0.65 + 0.70 * luma);
	ALPHA = a;
	ROUGHNESS = 0.68;
	SPECULAR = 0.24;
	RIM = 0.14;
	RIM_TINT = 0.55;
}
