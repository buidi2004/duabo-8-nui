// Bùn ruộng ướt + vũng nước phù sa + vết lún động (Đua Bò Bảy Núi) — bản dùng với hệ ánh sáng anh_sang.tscn
//
// Tham khảo:
//  - S. Lagarde, "Water drop 2a/2b – Physically based wet surfaces" (Dontnod): khi ngậm nước, vật liệu
//    xốp tối đi (nước lấp lỗ rỗng -> ánh sáng bị hấp thụ thêm), roughness giảm mạnh, nước đọng là
//    lớp phủ hai tầng: mặt nước phẳng (F0 ≈ 0.02) trên nền bùn đã tối màu.
//  - MudRunner / Spintires, Uncharted 4: vết lún là heightmap động + gờ bùn bị đẩy lên quanh vết.
//  - Ảnh ruộng đua Tri Tôn: bùn phù sa xám nâu, bùn bị xới lên có ánh xám xanh (bùn glây yếm khí),
//    nước đục màu cà phê sữa, rơm rạ và gốc rạ vụn lẫn trong bùn, bọt li ti ở mép nước,
//    ruộng đã trục nên khá phẳng, nước loang thành mảng lớn phản chiếu trời.
//
// vet_lun: render-target heightmap (kênh R = độ lún 0..1) do chân bò/bừa vẽ vào, phủ vùng vet_lun_rect.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

group_uniforms mau_sac;
uniform vec3 mau_bun_kho : source_color = vec3(0.33, 0.29, 0.23);  // váng đất se mặt trên mô cao
uniform vec3 mau_bun : source_color = vec3(0.27, 0.225, 0.17);     // bùn phù sa (màu khi khô)
uniform vec3 mau_bun_xoi : source_color = vec3(0.22, 0.21, 0.19);  // bùn bị xới, xám glây
uniform vec3 mau_nuoc_duc : source_color = vec3(0.2, 0.155, 0.1);  // nước đục phù sa (phản xạ khuếch tán thấp)
uniform vec3 mau_rom : source_color = vec3(0.58, 0.47, 0.27);

group_uniforms vat_ly;
uniform float do_am : hint_range(0.0, 1.0) = 0.9;         // độ ngậm nước chung của ruộng
uniform float do_xop : hint_range(0.0, 1.0) = 0.8;        // độ xốp -> mức tối màu khi ướt (Lagarde)
uniform float muc_nuoc : hint_range(0.0, 1.0) = 0.47;     // mực nước theo độ cao chuẩn hoá
uniform float do_trong_nuoc = 0.035;                      // mét: nước sâu hơn thì không thấy đáy
uniform float luong_rom : hint_range(0.0, 1.0) = 0.5;

group_uniforms hinh_dang;
uniform sampler2D noise_height : hint_default_black, repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D vet_lun : hint_default_black, filter_linear;
uniform float uv_scale = 0.04;
uniform float do_cao_go = 0.22;     // mét: biên độ gò bùn (ruộng đã trục, khá phẳng)
uniform float do_lun = 0.25;        // mét: độ lún tối đa của vết
uniform float do_cao_go_vien = 0.5; // gờ bùn quanh vết lún (tỉ lệ so với độ lún)
uniform vec4 vet_lun_rect = vec4(-75.0, -30.0, 150.0, 60.0); // x, z, rộng, dài (mét)
uniform float toc_do_gon = 1.0;

varying vec3 wpos;

float h_go(vec2 p) {
	// Gò bùn: 3 tầng nhiễu lệch tỉ lệ để giảm lặp.
	float h = texture(noise_height, p * uv_scale).r;
	h += (texture(noise_height, p * uv_scale * 4.31 + vec2(0.37, 0.71)).r - 0.5) * 0.45;
	h += (texture(noise_height, p * uv_scale * 13.7 + vec2(0.11, 0.53)).r - 0.5) * 0.18; // cục bùn ~1-2 m
	return h;
}

float lun_tai(vec2 p) {
	return texture(vet_lun, (p - vet_lun_rect.xy) / vet_lun_rect.zw).r;
}

// Độ lún kèm gờ: bùn bị đẩy lên quanh vết (lấy trung bình lân cận trừ tại chỗ).
float lun_va_go(vec2 p, float r) {
	float l = lun_tai(p);
	float lb = (lun_tai(p + vec2(r, 0.0)) + lun_tai(p - vec2(r, 0.0))
			+ lun_tai(p + vec2(0.0, r)) + lun_tai(p - vec2(0.0, r))) * 0.25;
	return l - max(lb - l, 0.0) * do_cao_go_vien;
}

float be_mat(vec2 p) { // độ cao thật (mét)
	return h_go(p) * do_cao_go - lun_va_go(p, 0.3) * do_lun;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float y = be_mat(wpos.xz);
	VERTEX.y += y;
	wpos.y += y;
	// Pháp tuyến theo địa hình (sai phân hữu hạn) để ánh sáng đúng với gò bùn.
	float e = 0.25;
	vec3 n = normalize(vec3(be_mat(wpos.xz - vec2(e, 0.0)) - be_mat(wpos.xz + vec2(e, 0.0)), 2.0 * e,
			be_mat(wpos.xz - vec2(0.0, e)) - be_mat(wpos.xz + vec2(0.0, e))));
	NORMAL = n;
	TANGENT = normalize(cross(n, vec3(0.0, 0.0, 1.0)));
	BINORMAL = cross(n, TANGENT);
}

vec3 nm_unpack(vec3 c) { return c * 2.0 - 1.0; }

// Trộn normal kiểu "whiteout".
vec3 nm_tron(vec3 a, vec3 b) { return normalize(vec3(a.xy + b.xy, a.z * b.z)); }

void fragment() {
	vec2 p = wpos.xz;
	float l = lun_va_go(p, 0.3);
	float l_tho = lun_tai(p);
	float cuc = texture(noise_height, p * 0.85).r;                     // cục bùn, hạt đất
	// Độ cao chuẩn hoá dùng cho mực nước (vết lún sâu thì nước tràn vào).
	// Mép nước lởm chởm theo cục bùn nhỏ, không tròn trịa.
	float h = h_go(p) - l * (do_lun / do_cao_go) + (cuc - 0.5) * 0.07;
	float sau_m = (muc_nuoc - h) * do_cao_go; // độ sâu nước (mét), âm = trên mặt nước

	// --- Tầng vật liệu ---
	float bien = texture(noise_height, p * 0.013 + vec2(0.5)).r;      // loang màu vùng lớn
	float xoi = smoothstep(0.04, 0.35, l_tho);                         // vùng bị chân bò / bừa xới
	vec3 nen = mix(mau_bun, mau_bun_kho, smoothstep(0.6, 0.9, h + (cuc - 0.5) * 0.25) * (1.0 - xoi));
	nen = mix(nen, mau_bun_xoi, xoi * 0.85);
	nen *= mix(0.85, 1.12, bien) * mix(0.93, 1.05, cuc);

	// Rơm rạ vụn: sợi mảnh theo 2 hướng, mọc thành từng đám.
	vec2 q1 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	vec2 q2 = mat2(vec2(0.28, -0.96), vec2(0.96, 0.28)) * p;
	float soi = max(smoothstep(0.66, 0.70, texture(noise_height, q1 * vec2(7.0, 0.45)).r),
			smoothstep(0.66, 0.70, texture(noise_height, q2 * vec2(7.0, 0.45) + 0.5).r));
	float dam = smoothstep(0.55, 0.8, texture(noise_height, p * 0.06 + vec2(0.2, 0.9)).r);
	float rom = soi * dam * luong_rom * (1.0 - xoi);

	// --- Độ ẩm (Lagarde): bùn ngậm nước tối đi, bớt nhám ---
	float uot = clamp(do_am + smoothstep(-0.05, 0.0, sau_m) + xoi * 0.5, 0.0, 1.0);
	uot *= 1.0 - smoothstep(0.72, 0.95, h) * 0.5;         // đỉnh gò cao nhất hơi se mặt
	float toi = mix(1.0, mix(1.0, 0.38, do_xop), uot);
	vec3 bun_uot = nen * toi;
	bun_uot = mix(vec3(dot(bun_uot, vec3(0.299, 0.587, 0.114))), bun_uot, 1.0 + uot * 0.15); // ướt -> đậm màu hơn
	bun_uot = mix(bun_uot, mau_rom * mix(1.0, 0.6, uot), rom);

	// Màng nước mỏng phủ bùn (trước khi thành vũng) và vũng nước.
	float mang = smoothstep(-0.025, 0.0, sau_m);
	float vung = smoothstep(0.0, 0.006, sau_m);
	float duc = 1.0 - exp(-max(sau_m, 0.0) / do_trong_nuoc);   // nước càng sâu càng đục
	vec3 nuoc = mix(bun_uot * 0.85, mau_nuoc_duc, duc);
	// Bọt li ti và rạ nổi ở mép nước.
	float mep_nuoc = vung * (1.0 - smoothstep(0.0, 0.03, sau_m));
	float bot = smoothstep(0.78, 0.84, texture(noise_height, p * 3.1).r) * mep_nuoc;
	nuoc = mix(nuoc, vec3(0.5, 0.46, 0.38), bot * 0.6);
	nuoc = mix(nuoc, mau_rom * 0.7, soi * dam * luong_rom * 0.6 * vung);

	ALBEDO = mix(bun_uot, nuoc, vung);

	// Bùn nhão có ánh láng loang lổ (chỗ nước rỉ lên mặt).
	float lang = smoothstep(0.35, 0.7, texture(noise_height, p * 0.33 + vec2(0.7, 0.2)).r);
	float nham_bun = mix(0.95, mix(0.5, 0.24, lang), uot);
	nham_bun = mix(nham_bun, 0.8, rom);
	ROUGHNESS = mix(mix(nham_bun, 0.12, mang), 0.035 + bot * 0.3, vung);
	SPECULAR = mix(0.4, 0.25, max(mang, vung));                 // nước: F0 ≈ 0.02
	AO = mix(0.55, 1.0, smoothstep(0.15, 0.6, cuc + 0.4 - xoi * 0.2));
	AO_LIGHT_AFFECT = 0.25;

	// --- Pháp tuyến chi tiết ---
	vec3 n_cuc = nm_unpack(texture(noise_normal, p * 0.21).xyz);
	vec3 n_hat = nm_unpack(texture(noise_normal, p * 1.37 + vec2(0.3, 0.1)).xyz);
	vec3 n_bun = nm_tron(n_cuc, vec3(n_hat.xy * 0.6, n_hat.z));
	// Mép vết lún sắc nét hơn lưới đỉnh (gradient của heightmap vết).
	float e = 0.06;
	vec2 g = vec2(lun_tai(p + vec2(e, 0.0)) - lun_tai(p - vec2(e, 0.0)),
			lun_tai(p + vec2(0.0, e)) - lun_tai(p - vec2(0.0, e))) / (2.0 * e);
	n_bun = normalize(n_bun + vec3(g.x, -g.y, 0.0) * do_lun * 2.0);
	n_bun = normalize(mix(n_bun, vec3(0.0, 0.0, 1.0), mang * 0.7)); // màng nước làm phẳng bề mặt
	// Mặt nước: 2 lớp gợn đi ngược chiều, không thấy cuộn trôi đều.
	float t = TIME * toc_do_gon;
	vec3 g1 = nm_unpack(texture(noise_normal, p * 0.31 + vec2(t * 0.013, t * 0.008)).xyz);
	vec3 g2 = nm_unpack(texture(noise_normal, p * 0.57 - vec2(t * 0.009, -t * 0.011)).xyz);
	vec3 n_nuoc = normalize(vec3((g1.xy + g2.xy) * 0.06, 1.0));
	vec3 n = normalize(mix(n_bun, n_nuoc, vung));
	NORMAL_MAP = n * 0.5 + 0.5;
}
