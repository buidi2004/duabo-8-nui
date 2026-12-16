// Khán giả: MultiMesh + hoạt hoạ đỉnh (VAT thủ tục). INSTANCE_CUSTOM: r = màu áo, g = màu da, b = pha, a = kiểu động tác.
// UV.x = mã vật liệu (như vat_lieu), UV2.x = bộ phận (0 thân, 1 tay trái, 2 tay phải, 3 đầu).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D nhieu : repeat_enable, filter_linear_mipmap;

varying flat int id;
varying vec3 opos;
varying vec3 onor;
varying vec3 tint_ao;
varying vec3 tint_quan;
varying float tone;

const vec3 AO[10] = vec3[10](vec3(0.92, 0.92, 0.9), vec3(0.78, 0.14, 0.12), vec3(0.16, 0.28, 0.6), vec3(0.9, 0.74, 0.22),
	vec3(0.22, 0.5, 0.32), vec3(0.6, 0.26, 0.5), vec3(0.93, 0.48, 0.16), vec3(0.4, 0.62, 0.82), vec3(0.85, 0.85, 0.82), vec3(0.3, 0.3, 0.32));
const vec3 QUAN[4] = vec3[4](vec3(0.08, 0.08, 0.09), vec3(0.18, 0.2, 0.28), vec3(0.3, 0.26, 0.2), vec3(0.06, 0.06, 0.06));

vec3 quay_x(vec3 p, float a) { float c = cos(a), s = sin(a); return vec3(p.x, p.y * c - p.z * s, p.y * s + p.z * c); }
vec3 quay_z(vec3 p, float a) { float c = cos(a), s = sin(a); return vec3(p.x * c - p.y * s, p.x * s + p.y * c, p.z); }
vec3 quay_y(vec3 p, float a) { float c = cos(a), s = sin(a); return vec3(p.x * c + p.z * s, p.y, -p.x * s + p.z * c); }

void vertex() {
	id = int(UV.x + 0.5);
	opos = VERTEX;
	vec4 ic = INSTANCE_CUSTOM;
	tint_ao = pow(AO[int(ic.r * 9.99)], vec3(2.2));
	tint_quan = pow(QUAN[int(fract(ic.r * 17.3) * 3.99)], vec3(2.2));
	tone = ic.g;
	float pha = ic.b * 6.2831;
	int kieu = int(ic.a * 3.99);
	float part = UV2.x;
	float bob = 0.0;
	if (kieu == 2) bob = max(0.0, sin(TIME * 6.0 + pha)) * 0.05;
	vec3 p = VERTEX;
	vec3 nn = NORMAL;
	if (part > 0.5 && part < 2.5) {
		float s = part < 1.5 ? -1.0 : 1.0;
		vec3 piv = vec3(0.17 * s, 1.41, 0.0);
		float ax = 0.0;
		float az = 0.0;
		if (kieu == 0) {
			ax = 0.08 * sin(TIME * 1.1 + pha);
		} else if (kieu == 1) {           // vỗ tay
			float v = sin(TIME * 10.0 + pha);
			ax = 1.2;
			az = -s * (0.32 + 0.18 * v);
		} else if (kieu == 2) {           // giơ hai tay hò reo
			ax = 2.75 + 0.2 * sin(TIME * 6.0 + pha);
			az = -s * 0.25;
		} else {                          // vẫy một tay
			if (s > 0.0) { ax = 2.6; az = 0.45 * sin(TIME * 5.0 + pha); }
			else { ax = 0.05; }
		}
		float az0 = -s * 0.5;   // mesh nghỉ dáng chữ A -> hạ tay xuống
		p = quay_z(quay_x(quay_z(p - piv, az0), ax), az) + piv;
		nn = quay_z(quay_x(quay_z(nn, az0), ax), az);
	} else if (part > 2.5) {
		vec3 piv = vec3(0.0, 1.5, 0.0);
		float ay = 0.35 * sin(TIME * 0.4 + pha * 3.0);
		p = quay_y(p - piv, ay) + piv;
		nn = quay_y(nn, ay);
	}
	p.y += bob;
	VERTEX = p;
	NORMAL = nn;
	onor = nn;
}

void fragment() {
	vec3 n = normalize(onor);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z + 1e-5);
	float n2 = texture(nhieu, opos.zy * 5.0).r * w.x + texture(nhieu, opos.xz * 5.0).r * w.y + texture(nhieu, opos.xy * 5.0).r * w.z;
	vec3 lin = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	vec3 alb = lin;
	float rough = 0.85;
	float sss = 0.0;
	if (id == 5) {
		alb = lin * mix(0.55, 1.2, tone);
		rough = 0.5; sss = 0.4;
	} else if (id == 6) {
		alb = tint_ao * (0.85 + 0.2 * n2);
	} else if (id == 12) {
		alb = tint_quan * (0.85 + 0.2 * n2);
	} else if (id == 7) {
		float ck = mod(floor(opos.x * 45.0) + floor(opos.y * 45.0) + floor(opos.z * 45.0), 2.0);
		alb = mix(lin, vec3(0.75, 0.73, 0.68), ck);
	} else if (id == 8) {
		rough = 0.5;
	} else if (id == 11) {
		alb = lin * (0.85 + 0.15 * sin(length(opos.xz) * 200.0));
		rough = 0.7;
	} else if (id == 3) {
		rough = 0.1;
	}
	ALBEDO = alb * (0.92 + 0.12 * n2);
	ROUGHNESS = rough;
	SSS_STRENGTH = sss;
}
