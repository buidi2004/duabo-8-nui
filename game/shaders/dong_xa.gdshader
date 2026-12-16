// Đồng lúa xa quanh ruộng đua: ô ruộng xanh/vàng xen ô nước, bờ ngăn. Rẻ, chỉ dùng nhiễu.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D nhieu : repeat_enable, filter_linear_mipmap;
uniform vec3 lua_xanh : source_color = vec3(0.20, 0.30, 0.08);
uniform vec3 lua_vang : source_color = vec3(0.42, 0.40, 0.14);
uniform vec3 nuoc : source_color = vec3(0.22, 0.19, 0.13);
uniform vec3 bo : source_color = vec3(0.30, 0.27, 0.18);
uniform vec2 o_ruong = vec2(38.0, 26.0);

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 15731.743); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 o = wpos.xz / o_ruong;
	vec2 id = floor(o);
	vec2 f = fract(o);
	float r = hash(id);
	float n = texture(nhieu, wpos.xz * 0.02).r;
	float n2 = texture(nhieu, wpos.xz * 0.15).r;
	vec3 mau = mix(lua_xanh, lua_vang, smoothstep(0.3, 0.9, r + (n - 0.5) * 0.4));
	mau *= mix(0.8, 1.1, n2);
	float la_nuoc = step(0.82, r);               // ô vừa cày, ngập nước
	float d = min(min(f.x, 1.0 - f.x) * o_ruong.x, min(f.y, 1.0 - f.y) * o_ruong.y);
	float la_bo = 1.0 - smoothstep(0.5, 1.2, d);  // bờ ruộng rộng ~1 m
	mau = mix(mau, nuoc, la_nuoc);
	mau = mix(mau, bo, la_bo);
	ALBEDO = mau;
	ROUGHNESS = mix(mix(0.85, 0.05, la_nuoc), 0.95, la_bo);
	SPECULAR = mix(0.35, 0.25, la_nuoc);
	// Lúa: pháp tuyến lắc nhẹ theo nhiễu cho mặt ruộng đỡ phẳng lì.
	NORMAL_MAP = mix(vec3(n2 - 0.5, n - 0.5, 1.0) * vec3(0.6, 0.6, 1.0) * 0.5 + 0.5, vec3(0.5, 0.5, 1.0), max(la_nuoc, la_bo));
}
