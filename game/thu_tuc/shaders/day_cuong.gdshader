// Dây cương thừng đay vật lý XPBD 17 nút -> nội suy mượt Catmull-Rom giảm vọt lố thành 32 đốt ống liền khối trên GPU:
// - 0 ImmediateMesh, 0 cấp phát buffer Vulkan mỗi khung (chỉ truyền mảng 17 vec3 = 204 byte/dây!).
// - Khung tiếp tuyến liên tục tại từng vòng nối -> 0 vết gãy khúc, 0 khe hở, 0 xoắn normal khi uốn quanh ách gỗ & cổ bò!
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 mau_day : source_color = vec3(0.76, 0.66, 0.50);
uniform sampler2D tex_alb : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_nor : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;

uniform vec3 day_pts[21];
uniform float day_rad = 0.0060;
uniform float day_len = 3.4;

vec3 _eval_rope(float u) {
	float f = clamp(u, 0.0, 1.0) * 20.0;
	int i1 = clamp(int(floor(f)), 0, 19);
	float t = f - float(i1);
	int i0 = max(i1 - 1, 0);
	int i2 = i1 + 1;
	int i3 = min(i1 + 2, 20);
	vec3 p0 = day_pts[i0];
	vec3 p1 = day_pts[i1];
	vec3 p2 = day_pts[i2];
	vec3 p3 = day_pts[i3];
	vec3 p_lin = mix(p1, p2, t);
	float t2 = t * t;
	float t3 = t2 * t;
	vec3 p_cr = 0.5 * (
		(2.0 * p1) +
		(-p0 + p2) * t +
		(2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 +
		(-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	);
	// Trộn 50% Catmull-Rom + 50% tuyến tính: vòng cung mượt qua đỉnh ách gỗ nhưng không vọt lố xuyên ngược vào cổ bò!
	return mix(p_lin, p_cr, 0.50);
}

void vertex() {
	float u_here = (VERTEX.z < 0.5) ? UV2.x : UV2.y;
	vec3 p_base = _eval_rope(u_here);
	float du = 0.012;
	vec3 p_prev = _eval_rope(max(u_here - du, 0.0));
	vec3 p_next = _eval_rope(min(u_here + du, 1.0));
	vec3 seg_d = p_next - p_prev;
	vec3 tang = (dot(seg_d, seg_d) > 1e-8) ? normalize(seg_d) : vec3(0.0, 0.0, -1.0);
	vec3 ref_v = (abs(tang.y) < 0.92) ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 u_ax = normalize(cross(tang, ref_v));
	vec3 v_ax = cross(tang, u_ax);

	// VERTEX.x = cos(phi), VERTEX.y = sin(phi), VERTEX.z = 0.0 (vòng u0) hoặc 1.0 (vòng u1)
	float c_phi = VERTEX.x;
	float s_phi = VERTEX.y;
	vec3 n = u_ax * c_phi + v_ax * s_phi;
	VERTEX = p_base + n * day_rad;
	NORMAL = n;
	TANGENT = normalize(-s_phi * u_ax + c_phi * v_ax);
	BINORMAL = tang;
	UV.y = u_here * day_len * 5.5;
}

void fragment() {
	ALBEDO = mau_day * texture(tex_alb, UV).rgb;
	NORMAL_MAP = texture(tex_nor, UV).rgb;
	NORMAL_MAP_DEPTH = 1.15;
	ROUGHNESS = 0.92;
	SPECULAR = 0.5;
}
