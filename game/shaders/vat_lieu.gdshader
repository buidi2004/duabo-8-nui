// Vật liệu chung cho nhân vật, đạo cụ, công trình (Đua Bò Bảy Núi).
// UV.x = mã vật liệu, UV.y = cao độ ở dáng nghỉ, UV2 = (x, z) dáng nghỉ -> triplanar không trượt khi skin.
// Mã: 0 lông bò | 1 sừng | 2 móng | 3 mắt | 4 mõm | 5 da người | 6 áo | 7 khăn rằn | 8 tóc/lông đuôi
//     9 gỗ | 10 dây | 11 nón lá | 12 quần | 13 vữa tường | 14 ngói | 15 vàng thếp | 16 đá/gạch
//     17 vải rạp | 18 tre | 19 lá lợp
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

instance uniform vec3 mau_long : source_color = vec3(0.80, 0.60, 0.38);
instance uniform vec3 mau_ao : source_color = vec3(1.0);
instance uniform float bun_cao = 0.0;   // vệt bùn bám tới độ cao này (m)
instance uniform float do_uot = 0.0;    // 0 khô -> 1 ướt sũng

uniform sampler2D nhieu : repeat_enable, filter_linear_mipmap;
uniform sampler2D nhieu_n : hint_normal, repeat_enable, filter_linear_mipmap;

varying flat int id;
varying vec3 opos;
varying vec3 onor;

void vertex() {
	id = int(UV.x + 0.5);
	opos = vec3(UV2.x, UV.y, UV2.y);
	onor = NORMAL;
}

vec3 tri_w(vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	return w / (w.x + w.y + w.z + 1e-5);
}

float tri_t(vec3 p, vec3 w) {
	return texture(nhieu, p.zy).r * w.x + texture(nhieu, p.xz).r * w.y + texture(nhieu, p.xy).r * w.z;
}

vec3 tri_bump(vec3 p, vec3 w) {
	vec2 a = texture(nhieu_n, p.zy).xy * 2.0 - 1.0;
	vec2 b = texture(nhieu_n, p.xz).xy * 2.0 - 1.0;
	vec2 c = texture(nhieu_n, p.xy).xy * 2.0 - 1.0;
	return vec3(0.0, a.y, a.x) * w.x + vec3(b.x, 0.0, b.y) * w.y + vec3(c.x, c.y, 0.0) * w.z;
}

void fragment() {
	vec3 n = normalize(onor);
	vec3 w = tri_w(n);
	float n1 = tri_t(opos * 1.1, w);
	float n2 = tri_t(opos * 6.0, w);
	vec3 col = COLOR.rgb;
	vec3 lin = pow(max(col, vec3(0.0)), vec3(2.2));
	vec3 alb = lin;
	float rough = 0.8;
	float metal = 0.0;
	float sss = 0.0;
	float spec = 0.5;
	float bs = 0.3;    // độ mạnh bump
	float bf = 10.0;   // tần số bump

	if (id == 0) {           // lông bò: loang lớn + lông ngắn
		alb = mau_long * col * (0.78 + 0.44 * n1) * (0.9 + 0.2 * n2);
		rough = 0.6 + 0.2 * n2; sss = 0.22; bs = 0.22; bf = 22.0; spec = 0.4;
	} else if (id == 1) {    // sừng
		alb = lin * (0.6 + 0.7 * n2) * mix(1.0, 0.55, smoothstep(0.0, 1.0, n1));
		rough = 0.42; bs = 0.5; bf = 35.0;
	} else if (id == 2) {    // móng
		alb = lin * (0.7 + 0.5 * n2); rough = 0.35; bs = 0.4; bf = 25.0;
	} else if (id == 3) {    // mắt
		alb = lin; rough = 0.04; spec = 0.8; bs = 0.0;
	} else if (id == 4) {    // mõm ướt
		alb = lin * (0.75 + 0.5 * n2); rough = 0.28; bs = 0.6; bf = 60.0; spec = 0.6;
	} else if (id == 5) {    // da người
		alb = lin * (0.86 + 0.25 * n1); rough = 0.48 + 0.12 * n2; sss = 0.55; bs = 0.12; bf = 45.0;
	} else if (id == 6) {    // áo vải
		alb = lin * mau_ao * (0.88 + 0.18 * n2); rough = 0.88; bs = 0.25; bf = 70.0; spec = 0.3;
	} else if (id == 7) {    // khăn rằn caro
		float ck = mod(floor(opos.x * 52.0) + floor(opos.y * 52.0) + floor(opos.z * 52.0), 2.0);
		alb = mix(lin, vec3(0.78, 0.76, 0.70), ck) * (0.9 + 0.15 * n2); rough = 0.85; bs = 0.2; bf = 60.0;
	} else if (id == 8) {    // tóc, chùm lông đuôi
		alb = lin * (0.8 + 0.4 * n2); rough = 0.5; spec = 0.35; bs = 0.5; bf = 80.0;
	} else if (id == 9) {    // gỗ
		float van = tri_t(opos * vec3(1.5, 7.0, 1.5), w);
		alb = lin * (0.6 + 0.55 * n1) * (0.75 + 0.4 * van); rough = 0.78; bs = 0.35; bf = 14.0;
	} else if (id == 10) {   // dây thừng
		alb = lin * (0.8 + 0.3 * n2); rough = 0.92; bs = 0.4; bf = 90.0;
	} else if (id == 11) {   // nón lá
		float vong = sin(length(opos.xz) * 230.0) * 0.5 + 0.5;
		alb = lin * (0.82 + 0.18 * vong) * (0.9 + 0.15 * n2); rough = 0.7;
	} else if (id == 12) {   // quần vải
		alb = lin * mau_ao * (0.9 + 0.15 * n2); rough = 0.9; bs = 0.2; bf = 70.0; spec = 0.3;
	} else if (id == 13) {   // tường vữa: ố mốc dưới chân tường
		float o_moc = smoothstep(1.6, 0.0, opos.y) * (0.5 + 0.5 * n1);
		alb = lin * (0.8 + 0.28 * n1) * (1.0 - 0.45 * o_moc); rough = 0.9; bs = 0.25; bf = 6.0;
	} else if (id == 14) {   // ngói
		float hang = smoothstep(0.0, 0.18, fract(opos.y * 4.5));
		float rmn = smoothstep(0.0, 0.08, abs(fract(opos.x * 2.8 + opos.z * 2.8) - 0.5));
		alb = lin * (0.62 + 0.38 * hang * (0.7 + 0.3 * rmn)) * (0.8 + 0.35 * n1); rough = 0.62; bs = 0.3; bf = 8.0;
	} else if (id == 15) {   // vàng thếp
		alb = lin * (0.85 + 0.25 * n2); metal = 1.0; rough = 0.22 + 0.2 * n1; bs = 0.15; bf = 12.0;
	} else if (id == 16) {   // đá, gạch
		alb = lin * (0.65 + 0.55 * n1) * (0.85 + 0.2 * n2); rough = 0.88; bs = 0.45; bf = 7.0;
	} else if (id == 17) {   // vải rạp
		alb = lin * (0.9 + 0.12 * n2); rough = 0.85; sss = 0.15; spec = 0.3;
	} else if (id == 18) {   // tre
		float dot_tre = smoothstep(0.9, 1.0, fract(opos.y * 2.3));
		alb = lin * (0.85 + 0.25 * n2) * (1.0 - 0.45 * dot_tre); rough = 0.45;
	} else if (id == 19) {   // lá lợp
		float soi = tri_t(opos * vec3(10.0, 1.0, 10.0), w);
		alb = lin * (0.6 + 0.6 * soi); rough = 0.95; bs = 0.6; bf = 20.0;
	}

	// Bùn bám theo chiều cao + vết bắn lấm tấm
	if (bun_cao > 0.0 && id != 3) {
		float nb = tri_t(opos * 3.5, w);
		float m = smoothstep(bun_cao + 0.1, bun_cao - 0.12, opos.y + (nb - 0.5) * 0.3);
		float ban = step(0.74, tri_t(opos * 9.0 + 3.1, w)) * smoothstep(bun_cao + 0.75, bun_cao, opos.y);
		m = max(m, ban * 0.85);
		vec3 bun = mix(vec3(0.2, 0.15, 0.1), vec3(0.1, 0.072, 0.048), do_uot) * (0.75 + 0.5 * nb);
		alb = mix(alb, bun, m);
		rough = mix(rough, mix(0.9, 0.22, do_uot), m);
		sss *= 1.0 - m;
		bs = mix(bs, 0.7, m);
	}

	ALBEDO = alb;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	SSS_STRENGTH = sss;
	vec3 nb2 = n + tri_bump(opos * bf, w) * bs;
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(normalize(nb2), 0.0))).xyz);
}
