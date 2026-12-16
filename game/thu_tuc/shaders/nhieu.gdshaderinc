// Hàm nhiễu dùng chung
float hash3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	vec3 p0 = fract(i * 0.3183099 + 0.1) * 17.0;
	vec3 p1 = fract((i + 1.0) * 0.3183099 + 0.1) * 17.0;
	vec4 px = vec4(p0.x, p1.x, p0.x, p1.x);
	vec4 py = vec4(p0.y, p0.y, p1.y, p1.y);
	vec4 ab = px * py;
	vec4 apb = px + py;
	vec4 h0 = fract(ab * p0.z * (apb + p0.z));
	vec4 h1 = fract(ab * p1.z * (apb + p1.z));
	vec4 hz = mix(h0, h1, f.z);
	vec2 hy = mix(hz.xy, hz.zw, f.y);
	return mix(hy.x, hy.y, f.x);
}
float fbm3(vec3 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { s += a * noise3(p); p *= 2.03; a *= 0.5; } return s; }
float hash2(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float noise2(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	vec2 a0 = fract(i * 0.1031);
	vec2 a1 = fract((i + 1.0) * 0.1031);
	vec4 px = vec4(a0.x, a1.x, a0.x, a1.x);
	vec4 py = vec4(a0.y, a0.y, a1.y, a1.y);
	vec4 d = px * (py + 33.33) + py * (px + 33.33) + px * (px + 33.33);
	vec4 h = fract((px + py + 2.0 * d) * (px + d));
	vec2 hy = mix(h.xy, h.zw, f.y);
	return mix(hy.x, hy.y, f.x);
}
float fbm2(vec2 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { s += a * noise2(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; } return s; }
// Bump mapping không cần tangent (Mikkelsen surface gradient). N, P trong view space; h theo mét.
vec3 bump_normal(vec3 N, vec3 P, float h) {
	vec3 dpdx = dFdx(P); vec3 dpdy = dFdy(P);
	float dhx = dFdx(h); float dhy = dFdy(h);
	vec3 r1 = cross(dpdy, N); vec3 r2 = cross(N, dpdx);
	float det = dot(dpdx, r1);
	vec3 g = sign(det) * (dhx * r1 + dhy * r2);
	return normalize(abs(det) * N - g);
}
