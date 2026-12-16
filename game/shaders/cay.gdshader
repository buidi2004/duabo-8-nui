// Cây: thốt nốt, cây tán, nhà lợp lá. UV.x = mã: 0 vỏ thân thốt nốt | 1 lá quạt | 2 lá khô | 3 cuống lá
// | 4 tán lá cây | 5 thân cây gỗ. Lá quạt: UV.y = bán kính (0 tâm -> 1 mép), UV2.x = vị trí gân (0..1).
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D nhieu : repeat_enable, filter_linear_mipmap;
uniform float so_gan = 22.0;

varying flat int id;
varying vec2 t;
varying vec3 opos;
varying float bien_the;

void vertex() {
	id = int(UV.x + 0.5);
	t = vec2(UV.y, UV2.x);
	opos = VERTEX;
	vec3 goc = MODEL_MATRIX[3].xyz;
	float ph = goc.x * 0.13 + goc.z * 0.07;
	bien_the = fract(sin(dot(goc.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float cao = max(VERTEX.y, 0.0);
	float s = smoothstep(2.0, 16.0, cao);
	float gio = sin(TIME * 0.8 + ph) * 0.6 + sin(TIME * 1.9 + ph * 2.0) * 0.25;
	VERTEX.x += gio * 0.22 * s * s;
	VERTEX.z += cos(TIME * 0.6 + ph * 1.3) * 0.12 * s * s;
	if (id == 1 || id == 2 || id == 4) {
		float f = (id == 4) ? 0.3 : UV.y;
		VERTEX.y += sin(TIME * 3.3 + ph + UV2.x * 9.0 + VERTEX.x) * 0.06 * f;
		VERTEX.x += sin(TIME * 2.1 + ph * 3.0 + VERTEX.z) * 0.04 * f;
	}
}

float bam(float x) { return fract(sin(x * 91.7) * 43758.5); }

void fragment() {
	float n = texture(nhieu, opos.xz * 0.9 + opos.y * 0.2).r;
	vec3 col = vec3(0.2);
	float rough = 0.85;
	vec3 xuyen = vec3(0.0);
	if (id == 0) {
		float vong = smoothstep(0.75, 1.0, sin(opos.y * 22.0 + n * 2.0) * 0.5 + 0.5);
		float doc = texture(nhieu, vec2(t.y * 3.0, opos.y * 0.6)).r;
		col = vec3(0.13, 0.11, 0.095) * (0.65 + 0.6 * doc) * (1.0 - 0.35 * vong);
		col = mix(col, vec3(0.2, 0.18, 0.12), smoothstep(1.5, 0.0, opos.y) * 0.5);
		rough = 0.92;
	} else if (id == 1 || id == 2) {
		float gan = t.y * so_gan;
		float i = floor(gan);
		float fr = fract(gan);
		// lá xẻ thuỳ ở mép, mép rách lởm chởm
		float sau = 0.5 + 0.35 * bam(i + bien_the * 7.0);
		if (t.x > sau && abs(fr - 0.5) < 0.07 + 0.25 * (t.x - sau)) discard;
		if (t.x > 0.93 + 0.07 * bam(i * 3.1)) discard;
		float gan_sang = smoothstep(0.08, 0.0, abs(fr - 0.5));
		if (id == 1) {
			col = mix(vec3(0.07, 0.15, 0.035), vec3(0.2, 0.3, 0.07), n * 0.7 + bien_the * 0.3);
			col = mix(col, vec3(0.32, 0.32, 0.1), smoothstep(0.75, 1.0, t.x) * 0.35);
			xuyen = col * 0.9;
			rough = 0.5;
		} else {
			col = mix(vec3(0.24, 0.16, 0.08), vec3(0.42, 0.32, 0.16), n);
			xuyen = col * 0.4;
			rough = 0.8;
		}
		col *= 1.0 + gan_sang * 0.25;
	} else if (id == 3) {
		col = vec3(0.16, 0.2, 0.07) * (0.8 + 0.4 * n);
		rough = 0.6;
	} else if (id == 4) {
		float nn = texture(nhieu, opos.xz * 2.5 + opos.y * 1.7).r;
		if (nn < 0.28) discard;
		col = mix(vec3(0.03, 0.08, 0.02), vec3(0.14, 0.24, 0.05), nn * 0.8 + bien_the * 0.2);
		xuyen = col * 0.7;
		rough = 0.7;
	} else {
		col = vec3(0.18, 0.15, 0.12) * (0.7 + 0.5 * n);
		rough = 0.9;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	BACKLIGHT = xuyen;
}
