// Bạt rạp lễ hội cũ kỹ phơi nắng mưa nhiều mùa ở An Giang:
// võng nhẹ giữa khung sắt, rèm diềm bay nhẹ theo gió, có nếp nhăn vải, vệt nước mưa ố đen & mảng mốc nắng bụi đất.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_vua_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_vai_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_nhieu : filter_linear_mipmap, repeat_enable;

varying vec3 wp;
varying vec3 lp;
varying vec3 wn;

void vertex() {
	lp = VERTEX;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Diềm bạt treo dưới mép mái (y < 2.82) rung nhẹ theo gió mùa
	float skirt = smoothstep(2.84, 2.38, VERTEX.y);
	if (skirt > 0.0001) {
		float flut = sin(TIME * 7.2 + w.x * 1.4 + w.z * 1.2) * 0.045 + sin(TIME * 12.0 + w.z * 2.6) * 0.018;
		VERTEX.x += flut * skirt;
		VERTEX.z += flut * 0.6 * skirt;
		wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	} else {
		wp = w;
	}
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 an = abs(wn);
	vec2 uv = an.y > 0.35 ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);

	vec3 grime_tex = texture(tex_vua_alb, uv * 0.42).rgb;
	vec3 vn = texture(tex_vai_nor, uv * 1.65).rgb * 2.0 - 1.0;

	float macro = texture(tex_nhieu, wp.xz * 0.09).r;
	float patch_n = texture(tex_nhieu, uv * 0.32).g;
	float streak = texture(tex_nhieu, vec2(uv.x * 1.1 + macro * 0.3, uv.y * 0.22)).b;
	float fold = sin(uv.y * 4.5 + patch_n * 2.5) * 0.5 + 0.5;

	// Làm dịu sắc bạt, giữ đậm màu vải cũ có chiều sâu dưới nắng trưa + bụi nắng phai & đường gấp bạt cũ
	vec3 base = COLOR.rgb * 0.68 * mix(vec3(0.62), vec3(1.06), grime_tex * 0.55 + vec3(macro * 0.45));
	float lum = dot(base, vec3(0.2126, 0.7152, 0.0722));
	vec3 col = mix(vec3(lum), base, 0.72);
	// Phai nắng nhẹ dọc sống mái bạt (không cháy trắng)
	float sun_bleach = smoothstep(3.3, 4.15, lp.y) * (0.14 + 0.14 * macro);
	col = mix(col, vec3(0.16, 0.14, 0.10), sun_bleach);
	// Vết nước mưa chảy đen & mốc ẩm gần mép diềm bạt + nếp gấp ngang
	float eave_stain = smoothstep(3.45, 2.5, lp.y) * smoothstep(0.28, 0.74, patch_n * 0.6 + streak * 0.52);
	float mildew = smoothstep(0.44, 0.80, patch_n * 0.68 + streak * 0.42);
	col = mix(col, col * vec3(0.36, 0.34, 0.28), clamp(eave_stain * 0.82 + mildew * 0.52, 0.0, 0.86));
	col *= mix(0.84, 1.05, fold);

	vec3 pert = an.y > 0.35 ? vec3(vn.x, 0.0, vn.y) : (an.x > an.z ? vec3(0.0, vn.y, vn.x) : vec3(vn.x, vn.y, 0.0));
	vec3 nw = normalize(wn + pert * 0.42);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	ALBEDO = col;
	ROUGHNESS = 0.93;
	SPECULAR = 0.14;
	BACKLIGHT = col * 0.24;
}
