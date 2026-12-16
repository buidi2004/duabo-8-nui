// Cờ đuôi nheo, cờ ngũ sắc: phất phới mềm mại theo gió (không phẳng cứng như tấm bảng vuông!).
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform int kieu = 0; // 0 = đuôi nheo (INSTANCE_CUSTOM màu), 1 = cờ Phật giáo 5 sọc
varying vec3 mau;
varying float fold;

void vertex() {
	mau = INSTANCE_CUSTOM.rgb;
	float ph = INSTANCE_CUSTOM.a * 30.0 + MODEL_MATRIX[3].x * 0.17 + MODEL_MATRIX[3].z * 0.13;
	float a = UV.x;
	float amp = kieu == 1 ? 0.44 : 0.16;
	float wave = sin(TIME * 5.6 + a * 7.2 + UV.y * 3.2 + ph) + 0.38 * sin(TIME * 9.2 + a * 12.5 - UV.y * 4.5 + ph * 1.4);
	VERTEX.z += wave * amp * pow(a, 0.85);
	// Rủ tự nhiên ở đuôi cờ theo trọng lực + nhấp nhô gió
	VERTEX.y -= (kieu == 1 ? 0.26 : 0.07) * a * a + cos(TIME * 4.6 + a * 5.4 + ph) * 0.07 * a;
	fold = wave * a;
}

void fragment() {
	vec3 c = mau;
	if (kieu == 1) {
		int i = int(clamp(UV.x * 5.0, 0.0, 4.99));
		vec3 S[5] = vec3[](vec3(0.05, 0.25, 0.75), vec3(0.95, 0.75, 0.05), vec3(0.8, 0.08, 0.06), vec3(0.95, 0.95, 0.95), vec3(0.95, 0.45, 0.05));
		c = S[i];
		if (UV.y > 0.75) c = S[int(clamp(UV.x * 5.0, 0.0, 4.99))] * 0.9;
	}
	c *= 0.88 + 0.16 * fold;
	ALBEDO = c;
	ROUGHNESS = 0.74;
	BACKLIGHT = c * 0.75;
}
