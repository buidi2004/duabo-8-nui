// Thẻ lúa 3D chuẩn cánh đồng Tà Pạ - Tri Tôn, An Giang (MultiMesh + normal map the_lua_nor.png):
// Sóng gió Tây Nam cuộn từng đợt qua biển lúa, bông lúa chín trĩu hạt bắt nắng chiều ngược sáng!
// INSTANCE_CUSTOM.r = độ chín (0 lúa non xanh mạ -> 0.45 trổ đòng -> 1 chín vàng), .g = độ sáng, .b = lệch pha, .a = gốc rạ (0 lúa cao, 1 rơm rạ)
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_lua : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_lua_nor : hint_normal, filter_linear_mipmap;
uniform vec2 huong_gio = vec2(0.84, 0.54);

varying flat float chin;
varying flat float sang;
varying flat float la_ra;
varying float h;

void vertex() {
	chin = INSTANCE_CUSTOM.r;
	sang = INSTANCE_CUSTOM.g;
	la_ra = 1.0 - INSTANCE_CUSTOM.a;
	h = clamp(1.0 - UV.y, 0.0, 1.0); // top of card = UV.y 0 -> h = 1
	if (h > 0.001) {
		float ph = INSTANCE_CUSTOM.b * 6.2831;
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		// Sóng gió 2 tầng cuộn dài qua ô ruộng đồng bộ chiều gió cờ ngũ sắc!
		float song_lon = sin(dot(w.xz, huong_gio) * 0.13 - TIME * 1.85) * 0.68
			+ sin(dot(w.xz, vec2(-0.35, 0.93)) * 0.34 - TIME * 2.85 + ph * 0.3) * 0.32;
		float run = sin(TIME * 6.4 + w.x * 2.2 + w.z * 1.8 + ph) * 0.055;
		float bend_k = mix(1.0, 0.22, la_ra);
		float h2_b = h * h * bend_k;
		vec3 lech = vec3(huong_gio.x, 0.0, huong_gio.y) * ((song_lon * 0.20 + run) * h2_b);
		// Bông lúa càng chín càng trĩu hạt cong mềm xuống!
		lech.y = (-abs(song_lon) * 0.055 - chin * 0.13) * h2_b;
		mat3 m = mat3(MODEL_MATRIX);
		VERTEX += transpose(m) * lech / max(dot(m[0], m[0]), 0.001);
	}
	// Pháp tuyến hướng hơi lên trên giúp ánh nắng chiều lướt mềm qua biển lúa
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.58));
}

void fragment() {
	vec4 tx = texture(tex_lua, UV);
	if (tx.a < 0.38) discard;
	// 3 tầng sinh trưởng rực rỡ chuẩn cánh đồng lúa bậc màu Tà Pạ - An Giang:
	// mạ non xanh cốm tươi -> lúa thì con gái xanh ngọc -> lúa chín vàng mật ong (không chói trắng!)
	vec3 ma_xanh = vec3(tx.r * 0.84, tx.g * 1.18 + 0.04, tx.b * 0.36);
	vec3 dong_xanh = vec3(tx.r * 0.56, tx.g * 0.98 + 0.02, tx.b * 0.30);
	vec3 chin_vang = vec3(tx.r * 1.22 + 0.04, tx.g * 0.88 + 0.015, tx.b * 0.20);
	vec3 base_lua = mix(ma_xanh, dong_xanh, smoothstep(0.08, 0.48, chin));
	// Ngọn bông lúa (h > 0.35) ngả vàng óng đều xuống thân, không bị đen gốc/trắng đỉnh
	float chin_ngon = clamp(chin * (0.68 + 0.52 * smoothstep(0.22, 0.88, h)), 0.0, 1.0);
	vec3 col = mix(base_lua, chin_vang, smoothstep(0.22, 0.90, chin_ngon)) * (0.82 + 0.30 * sang);

	// Rơm rạ ẩm ven mép sân đua (đặt trước bước tối bùn chân gốc để rạ bám chặt xuống bùn, không bị nổi vàng giả!)
	vec3 rom_am = vec3(0.22, 0.17, 0.09) * (0.74 + 0.32 * sang);
	float lua_kho = smoothstep(0.76, 0.98, chin) * smoothstep(0.60, 0.90, 1.0 - sang) * 0.36;
	col = mix(col, rom_am, clamp(lua_kho + la_ra * 0.86, 0.0, 0.88));

	// Thấm bùn ẩm sẫm màu ở chân gốc (mạnh hơn trên gốc rạ cắt thấp để hòa liền vào bùn ướt sân đua!)
	vec3 goc_am = mix(vec3(0.16, 0.22, 0.09), vec3(0.062, 0.052, 0.036), la_ra);
	col = mix(col, goc_am, smoothstep(mix(0.28, 0.56, la_ra), 0.0, h) * mix(0.46, 0.86, la_ra));

	ALBEDO = col;
	NORMAL_MAP = texture(tex_lua_nor, UV).rgb;
	NORMAL_MAP_DEPTH = 0.42;
	ROUGHNESS = mix(0.70, 0.86, clamp(chin * 0.45 + la_ra * 0.55, 0.0, 1.0));
	SPECULAR = mix(0.16, 0.08, la_ra);
	BACKLIGHT = col * (0.52 + 0.32 * h) * (1.0 - la_ra * 0.72);
	AO = mix(mix(0.42, 0.18, la_ra), 1.0, h);
}
