// Khán giả chuẩn giải phẫu (MakeHuman gamebody proxy + nón lá):
// MultiMesh 2 draw call, AO nướng trong UV2.x, bảng màu vải cotton/bà ba chuẩn tuyến tính (không neon!),
// 4 dáng hoạt hoạ tự nhiên: đứng xem, vỗ tay, vẫy 1 tay, giơ 2 tay hò reo chữ V bất đối xứng.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Bảng màu tuyến tính nướng sẵn ở compile-time (triệt tiêu 8 triệu lệnh pow/khung ở vertex shader!)
const vec3 AO_LIN[12] = vec3[](
	vec3(0.350, 0.018, 0.013), vec3(0.023, 0.071, 0.258), vec3(0.682, 0.629, 0.515), vec3(0.546, 0.302, 0.036),
	vec3(0.036, 0.148, 0.052), vec3(0.199, 0.036, 0.106), vec3(0.515, 0.133, 0.023), vec3(0.036, 0.039, 0.047),
	vec3(0.106, 0.237, 0.401), vec3(0.428, 0.093, 0.133), vec3(0.218, 0.148, 0.076), vec3(0.579, 0.500, 0.325)
);
const vec3 QUAN_LIN[6] = vec3[](
	vec3(0.013, 0.015, 0.023), vec3(0.023, 0.043, 0.106), vec3(0.061, 0.043, 0.029),
	vec3(0.093, 0.099, 0.119), vec3(0.008, 0.008, 0.009), vec3(0.148, 0.112, 0.066)
);
const vec3 DA_LIN[4] = vec3[](
	vec3(0.302, 0.148, 0.081), vec3(0.388, 0.199, 0.106), vec3(0.218, 0.099, 0.052), vec3(0.456, 0.247, 0.141)
);

varying flat vec3 c_ao;
varying flat vec3 c_quan;
varying flat vec3 c_da;
varying flat vec3 c_non;
varying float v_ao;
varying float v_y;
varying vec3 v_pos;

void vertex() {
	vec4 cu = INSTANCE_CUSTOM;
	float fade_v = 0.76 + 0.44 * fract(cu.b * 23.0);
	c_ao = AO_LIN[int(cu.r * 11.99)] * fade_v;
	c_quan = QUAN_LIN[int(cu.g * 5.99)];
	c_da = DA_LIN[int(fract(cu.b * 7.0) * 3.99)];
	float hs = fract(cu.b * 13.0);
	// Tóc đen tự nhiên hoặc nón lá / mũ vải (tuyến tính trực tiếp, 0 pow)
	c_non = hs < 0.64 ? vec3(0.0078, 0.0057, 0.0044) : (hs < 0.88 ? vec3(0.515, 0.388, 0.164) : AO_LIN[int(fract(cu.b * 3.0) * 11.99)] * 0.70);

	v_ao = clamp(UV2.x > 0.01 ? UV2.x : 1.0, 0.42, 1.0);
	v_y = VERTEX.y;
	v_pos = VERTEX;

	float t = TIME * (1.7 + cu.b * 1.4) + cu.b * 40.0;
	float raise = cu.a;
	float aL = UV.x;
	float aR = UV.y;
	float am = max(aL, aR);
	if (am > 0.02) {
		float side = aL > aR ? -1.0 : 1.0;
		float is_wave_side = (fract(cu.b * 19.0) < 0.5) ? -1.0 : 1.0;
		vec3 sh = vec3(0.18 * side, 1.33, -0.01);

		// 4 kiểu dáng tay tự nhiên (không giang ngang T-pose):
		// <0.32 đứng xem thả lỏng | 0.32..0.58 vỗ tay nhẹ trước ngực | 0.58..0.80 vẫy 1 tay | >=0.80 giơ 2 tay hò reo
		float ang_x = 0.08 + 0.05 * sin(t * 1.2 + side);
		float ang_z = 0.0;
		if (raise >= 0.80) {
			ang_x = 2.15 + 0.26 * sin(t * 3.2 + side * 0.45);
			ang_z = (-0.20 + 0.10 * sin(t * 3.2)) * side;
		} else if (raise >= 0.58) {
			if (side * is_wave_side > 0.0) {
				ang_x = 2.02 + 0.30 * sin(t * 3.6);
				ang_z = (-0.18 + 0.12 * sin(t * 3.6)) * side;
			} else {
				ang_x = 0.24 + 0.08 * sin(t * 1.6);
				ang_z = 0.04 * side;
			}
		} else if (raise >= 0.32) {
			ang_x = 0.54 + 0.16 * sin(t * 4.4);
			ang_z = 0.16 * side * (0.7 + 0.3 * sin(t * 4.4));
		}

		float cz = cos(ang_z), sz = sin(ang_z);
		float cx = cos(ang_x), sx = sin(ang_x);
		vec3 p = VERTEX - sh;
		vec3 px = vec3(p.x, cx * p.y - sx * p.z, sx * p.y + cx * p.z);
		vec3 pr = vec3(cz * px.x - sz * px.y, sz * px.x + cz * px.y, px.z);
		vec3 nx = vec3(NORMAL.x, cx * NORMAL.y - sx * NORMAL.z, sx * NORMAL.y + cx * NORMAL.z);
		vec3 nr = vec3(cz * nx.x - sz * nx.y, sz * nx.x + cz * nx.y, nx.z);
		VERTEX = mix(VERTEX, sh + pr, am);
		NORMAL = normalize(mix(NORMAL, nr, am));
	}
	VERTEX.y += max(sin(t * 2.2), 0.0) * 0.036 * smoothstep(0.45, 1.0, raise);
	VERTEX.x += sin(t * 0.8) * 0.015;
}

void fragment() {
	vec4 m = COLOR / max(COLOR.r + COLOR.g + COLOR.b + COLOR.a, 0.001);
	// Vành nón lá rơm vàng dịu tự nhiên: chỉ tính sqrt+sin khi đúng vùng nón/đầu (bỏ qua ~95% pixel khán giả!)
	vec3 non_col = c_non;
	if (m.a > 0.001 && v_y >= 1.50) {
		float r_head = length(v_pos.xz);
		if (r_head >= 0.11) {
			float van_non = 0.80 + 0.22 * sin(r_head * 210.0);
			vec3 non_la_lin = vec3(0.546, 0.428, 0.181) * van_non;
			non_col = mix(c_non, non_la_lin, m.a);
		}
	}

	// Vi cấu trúc nếp vải cotton nhẹ: chỉ tính sin khi có áo/quần!
	float weave = 1.0;
	if ((m.g + m.b) > 0.001) {
		weave = 0.94 + 0.08 * sin(v_pos.y * 55.0 + v_pos.x * 38.0);
	}
	vec3 alb = c_da * m.r + c_ao * weave * m.g + c_quan * weave * m.b + non_col * m.a;
	ALBEDO = alb;
	ROUGHNESS = mix(0.86, 0.54, m.r);
	SPECULAR = mix(0.30, 0.46, m.r);
	AO = v_ao;
	AO_LIGHT_AFFECT = 0.58;
	// Tối ưu GPU: bỏ SSS screen-space trên khán giả ở xa (tiết kiệm pass blur 11-tap), giữ sắc da ấm bằng rim + diffuse!
	RIM = 0.18;
	RIM_TINT = 0.55;
}
