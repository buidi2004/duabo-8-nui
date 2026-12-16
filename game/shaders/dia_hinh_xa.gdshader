// Địa hình nền xa toàn vùng Bảy Núi (~31x40 km): ảnh vệ tinh thật không mây EOX Sentinel-2 Cloudless (CC BY 4.0)
// ghép khớp SRTM DEM + mặt nạ nước OSM thật (alpha) + chi tiết tán rừng & vách đá granite Núi Cấm / Núi Cô Tô.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_xa : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_xa : filter_linear_mipmap, repeat_disable;
uniform sampler2D nhieu : filter_linear_mipmap, repeat_enable;
uniform vec2 goc_xa = vec2(0.0);
uniform vec2 kich_thuoc_xa = vec2(1.0);
uniform vec2 pixel_xa = vec2(1.0);
uniform float do_rung = 1.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = (wpos.xz - goc_xa) / kich_thuoc_xa;
	vec4 a = texture(albedo_xa, uv + pixel_xa * 0.25);
	vec3 nt = texture(normal_xa, uv + pixel_xa * 0.5).rgb * 2.0 - 1.0;
	vec3 nw = normalize(vec3(nt.r, nt.b, -nt.g));

	float xanh = clamp((a.g - a.r) * 5.0 + 0.15, 0.0, 1.0) * (1.0 - a.a);
	float nui = smoothstep(16.0, 85.0, wpos.y);
	float doc = 1.0 - nw.y;

	float n1 = 0.5;
	float n2 = 0.5;
	float n3 = 0.5;
	if (xanh > 0.001 || nui > 0.001) {
		vec3 ns_lo = texture(nhieu, wpos.xz * 0.012).rgb;
		vec3 ns_hi = texture(nhieu, wpos.xz * 0.085).rgb;
		n1 = ns_lo.r;
		n2 = ns_hi.g;
		n3 = ns_hi.b;
	}

	// Giữ màu ảnh vệ tinh thật Sentinel-2 sắc nét, chỉ bổ sung độ nổi tán rừng & vách đá granite trên sườn dốc
	vec3 col = a.rgb * mix(1.0, 0.86 + 0.28 * (n1 * 0.5 + n2 * 0.5), xanh * do_rung);
	if (nui > 0.001) {
		float da = smoothstep(0.36, 0.68, doc + (n1 - 0.5) * 0.30) * nui;
		col = mix(col, vec3(0.30, 0.28, 0.24) * (0.82 + 0.36 * n3), da * 0.42);
	}

	float nuoc = a.a;
	// Nước ruộng ngập & kênh rạch xa phản chiếu bầu trời tự nhiên
	vec3 col_nuoc = mix(col * 0.72, vec3(0.11, 0.12, 0.09), 0.45);
	ALBEDO = mix(col, col_nuoc, nuoc);
	// Nâng roughness kênh rạch xa (2-15km) lên 0.24 để tránh kích SSR raymarch vô ích ở chân trời, giữ nguyên ánh phản chiếu Sky IBL!
	ROUGHNESS = mix(mix(0.90, 0.84, xanh), 0.24, nuoc);
	SPECULAR = mix(0.32, 0.68, nuoc);
	float np_k = 0.30 * xanh + 0.24 * nui;
	if (np_k > 0.001) {
		nw = normalize(nw + vec3(n2 - 0.5, 0.0, n3 - 0.5) * np_k);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
}
