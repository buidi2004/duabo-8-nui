// Lúa: cụm lá rải bằng MultiMesh, gió thổi thành từng đợt sóng. UV.y = độ cao tương đối (0 gốc -> 1 ngọn).
// INSTANCE_CUSTOM.r = độ chín (0 xanh -> 1 vàng), .g = độ sáng ngẫu nhiên.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 mau_goc : source_color = vec3(0.06, 0.16, 0.04);
uniform vec3 mau_ngon : source_color = vec3(0.42, 0.58, 0.14);
uniform vec3 mau_chin : source_color = vec3(0.8, 0.66, 0.26);
uniform vec2 huong_gio = vec2(0.8, 0.45);

varying float h;
varying float chin;
varying float sang;

void vertex() {
	h = UV.y;
	chin = INSTANCE_CUSTOM.r;
	sang = INSTANCE_CUSTOM.g;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float song = sin(dot(w.xz, huong_gio) * 0.18 - TIME * 1.6) * 0.6 + sin(dot(w.xz, vec2(-0.3, 0.9)) * 0.55 - TIME * 2.7) * 0.25;
	float run = sin(TIME * 7.0 + w.x * 3.1 + w.z * 2.3) * 0.08;
	vec3 lech = vec3(huong_gio.x, 0.0, huong_gio.y) * (song * 0.16 + run * 0.05) * h * h;
	lech.y = -abs(song) * 0.04 * h * h;
	mat3 m = mat3(MODEL_MATRIX);
	VERTEX += transpose(m) * lech / dot(m[0], m[0]);
}

void fragment() {
	vec3 ngon = mix(mau_ngon, mau_chin, chin);
	vec3 col = mix(mau_goc, ngon, smoothstep(0.0, 0.9, h)) * (0.8 + 0.4 * sang);
	ALBEDO = col;
	ROUGHNESS = 0.6;
	SPECULAR = 0.35;
	BACKLIGHT = col * 0.6 * h;
	AO = mix(0.35, 1.0, h);
}
