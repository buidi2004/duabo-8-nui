// Shader cục bùn vón 3D siêu nhẹ (Godot 4.8 Forward+ · unshaded, 0 Shadow/VolFog/PBR Clearcoat pass cho GTX 1650!):
// - Culling đỉnh tức thì khi cục bùn rơi chạm mặt nước (muc_nuoc_min) hoặc sát ống kính FP
// - Biến dạng hữu cơ theo từng hạt (INSTANCE_CUSTOM.z) kết hợp duỗi nhẹ dọc quỹ đạo bay
// - Chiếu sáng đất sét phù sa ướt đồng bộ hướng/màu nắng AnhSang + bóng màng nước Fresnel!
shader_type spatial;
render_mode cull_back, unshaded, fog_disabled;

uniform vec3 mau_bun_dam : source_color = vec3(0.175, 0.132, 0.084);
uniform vec3 mau_bun_am : source_color = vec3(0.315, 0.242, 0.156);
uniform vec3 mau_troi_fresnel : source_color = vec3(0.94, 0.84, 0.68);
uniform vec3 mat_troi_dir = vec3(-0.68, 0.34, 0.65);
uniform vec3 mat_troi_mau = vec3(1.55, 1.24, 0.88);
uniform float muc_nuoc_min = -0.02;

varying vec3 v_world_pos;
varying vec3 v_world_norm;
varying flat vec3 v_base_col;
varying flat float v_wet;

void vertex() {
	vec3 p_pos = MODEL_MATRIX[3].xyz;
	float cam_dist = length(CAMERA_POSITION_WORLD - p_pos);
	float seed = INSTANCE_CUSTOM.z;

	// Cắt đỉnh tức thì dưới mặt nước hoặc quá sát camera FP -> 0% chi phí fragment cho hạt đã rơi xuống ruộng!
	if (p_pos.y < muc_nuoc_min - 0.06 || cam_dist < 0.45) {
		VERTEX = vec3(0.0);
		v_world_pos = p_pos;
		v_world_norm = vec3(0.0, 1.0, 0.0);
		v_base_col = mau_bun_dam;
		v_wet = 0.5;
	} else {
		float s1 = fract(seed * 13.73 + 0.17);
		float s2 = fract(seed * 29.41 + 0.43);
		float s3 = fract(seed * 53.19 + 0.71);
		// Biến dạng góc cạnh mạnh cho từng mảnh/cục bùn (từ mảnh dẹt vụn tới vệt bùn kéo giọt dọc trục bay Y!)
		vec3 deform = vec3(mix(0.55, 1.48, s1), mix(0.72, 1.92, s2), mix(0.50, 1.38, s3));
		float crag = 0.78 + 0.44 * sin(VERTEX.x * 110.0 + s1 * 6.28 + VERTEX.y * 85.0);
		VERTEX = VERTEX * deform * crag;
		vec3 w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		v_world_pos = w_pos;
		v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL / deform, 0.0)).xyz);
		v_base_col = mix(mau_bun_dam, mau_bun_am, s1 * 0.60 + s3 * 0.40) * COLOR.rgb;
		v_wet = mix(0.32, 0.72, s2);
	}
}

void fragment() {
	if (v_world_pos.y < muc_nuoc_min - 0.015) {
		discard;
	}
	vec3 n_w = normalize(v_world_norm);
	vec3 view_w = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 sun_d = normalize(mat_troi_dir);

	float ndl = dot(n_w, sun_d);
	float diff = clamp(ndl * 0.58 + 0.42, 0.0, 1.0);
	float sky_k = clamp(n_w.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 hemi = mix(vec3(0.18, 0.14, 0.10), mau_troi_fresnel * 0.48, sky_k);

	float ndv = clamp(dot(n_w, view_w), 0.0, 1.0);
	float f1 = 1.0 - ndv;
	float fres = f1 * f1 * f1;

	// Ánh ẩm đất sét mềm rộng (pow 6, bỏ đốm trắng gắt kiểu bi kính!)
	vec3 h_w = normalize(sun_d + view_w);
	float sp = clamp(dot(n_w, h_w), 0.0, 1.0);
	float sp2 = sp * sp;
	float soft_sheen = sp2 * sp2 * sp2 * (0.14 + 0.16 * v_wet);

	vec3 lit = v_base_col * (hemi + mat_troi_mau * (0.78 * diff))
			+ mau_troi_fresnel * (fres * 0.14 * v_wet)
			+ mat_troi_mau * soft_sheen;
	ALBEDO = lit;
}
