// Sương ẩm đồng ruộng (FogVolume): tầng sương đặc sát mặt bùn + lớp ẩm loãng cao tới ngọn thốt nốt
// để các tia nắng thể tích (volumetric god-rays) hiện sắc nét từ tán cây xiên xuống mặt ruộng đua.
shader_type fog;

uniform float mat_do : hint_range(0.0, 1.0) = 0.03;   // mật độ sát mặt đất
uniform float do_cao : hint_range(0.1, 20.0) = 2.6;   // chiều cao suy giảm 1/e (mét)
uniform float y_goc = 0.0;                            // cao độ mặt ruộng
uniform vec3 mau : source_color = vec3(0.96, 0.92, 0.84);
uniform sampler3D nhieu : repeat_enable, filter_linear;
uniform float co_vet : hint_range(0.0, 1.0) = 0.74;   // độ loang lổ vệt sương
uniform vec3 gio = vec3(0.6, 0.0, 0.25);              // m/s

void fog() {
	// Cắt nhánh sớm các froxel ở mép/trần hộp hoặc trên trần độ cao sương (0 phép chia trong exp!)
	ALBEDO = mau;
	float h = max(WORLD_POSITION.y - y_goc, 0.0);
	if (mat_do <= 0.0001 || h > do_cao * 5.2) {
		DENSITY = 0.0;
	} else {
		vec2 canh = min(UVW.xz, 1.0 - UVW.xz);
		float m_canh = smoothstep(0.0, 0.16, min(canh.x, canh.y)) * smoothstep(1.0, 0.78, UVW.y);
		if (m_canh > 0.001) {
			float inv_h = 1.0 / max(do_cao, 0.05);
			// Tầng hơi ẩm tập trung 0..18m (từ mặt bùn lên xuyên qua tán thốt nốt) để bóng DirectionalLight3D cắt tia nắng thể tích thật sắc nét!
			float d = exp(-h * inv_h) * 0.58 + exp(-h * inv_h * 0.32258065) * 0.42;
			vec3 p = WORLD_POSITION * vec3(0.028, 0.085, 0.028) - gio * TIME * 0.026;
			// 1 lần lấy mẫu 3D (8 texel thay vì 16 texel) -> nhanh gấp đôi mà vẫn giữ vệt sương trôi mềm mại!
			float n = texture(nhieu, p).r;
			n = mix(1.0, smoothstep(0.24, 0.78, n) * 1.55, co_vet);
			DENSITY = mat_do * d * n * m_canh;
		} else {
			DENSITY = 0.0;
		}
	}
}
