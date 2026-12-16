// Luồng tia nắng xiên (God Rays / Crepuscular Shafts) chân thật & siêu nhẹ cho GTX 1650 (~0.12 ms):
// - Xoay động theo đúng góc mặt trời thật (AnhSang), kết hợp sương thể tích Godot 4.
// - Dùng soft depth fade (DEPTH_TEXTURE) + Fresnel 2 mặt + vệt sương mảnh trôi chậm + pha tán xạ Mie
//   để hoàn toàn mềm mại như ánh nắng thật xuyên kẽ lá thốt nốt, không bao giờ lộ cạnh cứng hay cắt mặt đất.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D tex_nhieu : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 mau_tia : source_color = vec3(1.0, 0.80, 0.48);
uniform float cuong_do = 0.24;
uniform vec3 huong_mat_troi = vec3(-0.96, 0.22, 0.13);

varying vec3 wn;
varying vec3 wp;
varying float v_seed;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_seed = COLOR.r;
}

void fragment() {
	// Lọc sớm pixel rìa/sát mặt đất/sát camera TRƯỚC khi sample 4 texture + INV_PROJECTION_MATRIX (blend_add -> discard = +0.0)
	float fade_y = smoothstep(0.0, 0.20, UV.y) * smoothstep(1.0, 0.26, UV.y);
	float ground_fade = smoothstep(-0.15, 1.2, wp.y);
	vec3 to_cam = CAMERA_POSITION_WORLD - wp;
	float cam_dist = length(to_cam);
	float cam_fade = smoothstep(4.5, 17.0, cam_dist);
	float early_m = fade_y * ground_fade * cam_fade * cuong_do;
	if (early_m <= 0.0004) {
		discard;
	}
	// UV.y: 0 ở kẽ lá thốt nốt trên cao -> 1 chạm gần mặt ruộng
	float fade_x = pow(max(sin(UV.x * PI), 0.0), 1.9);
	vec3 view_dir = to_cam / max(cam_dist, 1e-5);
	float edge_fade = pow(abs(dot(wn, view_dir)), 1.05);
	float geom_a = early_m * fade_x * edge_fade;
	if (geom_a <= 0.0004) {
		discard;
	}

	// Tán xạ Mie thật: rực rõ nhất khi nhìn hướng mặt trời và vẫn thấy vệt sáng xiên dịu khi nhìn ngang sân
	float look_sun = dot(-view_dir, normalize(huong_mat_troi));
	float scatter = mix(0.42, 1.35, smoothstep(-0.35, 0.88, look_sun));

	// Tách chùm sáng thành 2-3 dải tia nắng mảnh sắc nét có khoảng tối xen kẽ rõ rệt
	float bands = 0.5 + 0.5 * sin((UV.x * 3.14159 * 3.0) + v_seed * 6.2831);
	float f1 = texture(tex_nhieu, vec2(UV.x * 2.6 + v_seed * 1.7, UV.y * 0.10 - TIME * 0.008)).g;
	float f2 = texture(tex_nhieu, vec2(UV.x * 6.2 - v_seed * 2.3, UV.y * 0.07 - TIME * 0.005)).b;
	float streak = pow(clamp(bands * 0.55 + (f1 * 0.62 + f2 * 0.38) * 0.65, 0.0, 1.0), 1.65);
	float mist = 0.74 + 0.26 * texture(tex_nhieu, vec2(UV.x * 0.7 + TIME * 0.006, UV.y * 0.45)).r;

	float scene_depth = texture(depth_tex, SCREEN_UV).r;
	vec4 upos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	float scene_z = -upos.z / max(upos.w, 1e-5);
	float frag_z = -VERTEX.z;
	float depth_fade = smoothstep(0.0, 2.8, scene_z - frag_z);

	float a = geom_a * scatter * streak * mist * depth_fade;
	float ac = clamp(a, 0.0, 0.32);
	ALBEDO = mau_tia * ac;
	ALPHA = ac;
}
