// Bụi lúa An Giang chuẩn vật lý: sóng gió mùa lùa từng đợt + gốc thân ngập nước ẩm sẫm + bông lúa chín trĩu bắt nắng chiều!
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

varying float chin;
varying float t;
varying float v_gust;

void vertex() {
	chin = INSTANCE_CUSTOM.r;
	t = UV2.x;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Đợt gió mùa chạy xiên đồng ruộng (tạo từng dải sóng lúa mượt) + rung vi mô đầu bông
	float gust_phase = w.x * 0.11 + w.z * 0.075 - TIME * 1.85;
	float gust = 0.5 + 0.5 * sin(gust_phase) + 0.32 * sin(gust_phase * 2.1 + w.z * 0.09);
	v_gust = clamp(gust * 0.72, 0.0, 1.0);
	float sway_x = (sin(TIME * 1.9 + w.x * 0.34 + w.z * 0.22) * 0.55 + gust * 0.68) * 0.082 + 0.022 * sin(TIME * 4.1 + w.x * 1.4);
	float sway_z = (cos(TIME * 1.55 + w.z * 0.28) * 0.55 + gust * 0.42) * 0.048;
	float t2 = t * t;
	VERTEX.x += sway_x * t2;
	VERTEX.z += sway_z * t2;
	VERTEX.y -= (chin * 0.13 + v_gust * 0.032) * t2 * t; // bông lúa chín trĩu & rạp theo đợt gió
}

void fragment() {
	vec3 xanh = mix(vec3(0.085, 0.185, 0.036), vec3(0.26, 0.45, 0.088), t);
	vec3 vang = mix(vec3(0.24, 0.205, 0.058), vec3(0.84, 0.66, 0.21), smoothstep(0.12, 0.92, t));
	vec3 c = mix(xanh, vang, chin);
	// Gốc lúa ẩm dịu tự nhiên (không tối đen cắt gắt với nền ruộng!), đầu bông lúa ánh vàng bắt nắng + sóng gió!
	float wet_base = 1.0 - smoothstep(0.02, 0.22, t);
	float panicle = smoothstep(0.62, 0.96, t);
	c *= mix(1.0, 0.78, wet_base);
	c *= (0.94 + 0.14 * v_gust * panicle);
	c = mix(c, c * vec3(1.16, 1.08, 0.88), panicle * chin * 0.45);
	ALBEDO = c;
	ROUGHNESS = mix(0.62, 0.28, wet_base * 0.72);
	SPECULAR = mix(0.36, 0.55, wet_base * 0.65);
	BACKLIGHT = c * mix(0.55, 1.05, panicle) * (1.0 - wet_base * 0.5);
	// Hướng pháp tuyến tán lúa hơi chếch lên trời (chuẩn cỏ/lúa AAA -> khử sạch dải bóng đen gắt giữa các khóm lúa!)
	vec3 n_f = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 up_v = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = normalize(mix(n_f, up_v, 0.68));
}
