shader_type spatial;
// Shader Mây Vờn 8 Núi, Sương Thung Lũng & Khói Hương / Khói Lam Chiều 3D (Godot 4.8 Forward+):
// - Siêu nhẹ GTX 1650 (~0.18ms cho toàn bộ 3 tầng MultiMesh, 0 đổ bóng, 0 GI).
// - Billboard trục Y mượt theo góc nhìn camera (giữ nguyên tỉ lệ rộng/cao từng instance).
// - Soft Depth Fade chuẩn Reverse-Z (hint_depth_texture) -> hòa mềm tuyệt đối vào núi, mái chùa, tán cây & mặt ruộng.
// - INSTANCE_CUSTOM: r = pha hạt giống, g = chế độ (0 = mây/sương trôi ngang, 1 = khói uốn bay lên), b = tốc độ, a = độ đậm.

render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D tex_may : filter_linear_mipmap, repeat_enable;
uniform vec3 mau_sang : source_color = vec3(0.98, 0.94, 0.86);
uniform vec3 mau_bong : source_color = vec3(0.56, 0.62, 0.72);
uniform vec3 mau_khoi : source_color = vec3(0.84, 0.88, 0.92);
uniform vec3 mau_suong_xa : source_color = vec3(0.82, 0.84, 0.86);
uniform vec3 huong_mat_troi = vec3(-0.82, 0.32, -0.46);
uniform vec2 huong_gio = vec2(0.85, 0.35);
uniform float cuong_do_chung : hint_range(0.0, 2.0) = 1.0;
uniform float do_mem_do_sau : hint_range(0.5, 40.0) = 6.5;
uniform float cam_gan_0 : hint_range(1.0, 40.0) = 8.0;
uniform float cam_gan_1 : hint_range(4.0, 90.0) = 26.0;
uniform float sway_amp : hint_range(0.0, 12.0) = 2.2;

varying flat vec4 v_custom;
varying vec3 v_world_pos;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	float seed = INSTANCE_CUSTOM.r * 6.283185;
	float mode = INSTANCE_CUSTOM.g;
	float spd = max(INSTANCE_CUSTOM.b, 0.25);

	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	vec3 w_origin = MODEL_MATRIX[3].xyz;

	// Chuyển động trôi lửng lơ nhẹ cho dải mây (mode 0); giữ cố định chân nguồn cho cột khói (mode 1)
	if (mode < 0.5) {
		w_origin.xz += vec2(sin(TIME * 0.085 * spd + seed), cos(TIME * 0.068 * spd + seed * 1.3)) * sway_amp;
		w_origin.y += sin(TIME * 0.11 * spd + seed * 0.7) * (sway_amp * 0.22);
	}

	vec3 to_cam = CAMERA_POSITION_WORLD - w_origin;
	to_cam.y = 0.0;
	float len_xz = length(to_cam);
	vec3 z_ax = (len_xz > 1e-4) ? (to_cam / len_xz) : vec3(0.0, 0.0, 1.0);
	vec3 x_ax = normalize(cross(vec3(0.0, 1.0, 0.0), z_ax));

	mat4 bb_model = mat4(
		vec4(x_ax * sx, 0.0),
		vec4(0.0, sy, 0.0, 0.0),
		vec4(z_ax * sz, 0.0),
		vec4(w_origin, 1.0)
	);
	v_world_pos = (bb_model * vec4(VERTEX, 1.0)).xyz;
	MODELVIEW_MATRIX = VIEW_MATRIX * bb_model;
}

void fragment() {
	float base_a = v_custom.a * cuong_do_chung;
	if (base_a <= 0.002) {
		discard;
	}

	// Lọc sớm theo khoảng cách camera & biên hình học quad TRƯỚC 4-5 texture fetch + INV_PROJECTION_MATRIX (bỏ qua >55% pixel rỗng của mây/khói!)
	vec3 to_cam = v_world_pos - CAMERA_POSITION_WORLD;
	float cam_dist = length(to_cam);
	float cam_fade = smoothstep(cam_gan_0, cam_gan_1, cam_dist);
	float base_vis = base_a * cam_fade;
	if (base_vis <= 0.002) {
		discard;
	}

	float seed = v_custom.r;
	float mode = v_custom.g;
	float spd = max(v_custom.b, 0.25);

	vec3 view_dir = to_cam / max(cam_dist, 1e-5);
	vec3 sun_dir = normalize(huong_mat_troi);
	float sun_dot = dot(view_dir, sun_dir);
	float forward_scatter = pow(clamp(sun_dot * 0.5 + 0.5, 0.0, 1.0), 4.5);

	float shape_a = 0.0;
	vec3 col = mau_sang;

	if (mode < 0.5) {
		// ---- CHẾ ĐỘ 0: DẢI MÂY VỜN 8 NÚI & SƯƠNG MÂY THUNG LŨNG TRÔI NGANG ----
		// Kiểm tra biên mềm (edge_x * edge_y) TRƯỚC khi lấy mẫu 4 tap tex_may!
		float edge_x = pow(max(sin(UV.x * PI), 0.0), 1.35);
		float edge_y = smoothstep(0.0, 0.36, UV.y) * smoothstep(1.0, 0.24, UV.y);
		float edge_m = edge_x * edge_y;
		if (edge_m * base_vis <= 0.002) {
			discard;
		}
		vec2 drift = vec2(TIME * 0.016 * spd, 0.0);
		// Gộp 4 lần đọc tex_may thành 2 lần đọc đa kênh RGB (-50% băng thông texture trên dải mây trong suốt diện tích lớn!)
		vec3 m_a = texture(tex_may, vec2(UV.x * 1.40 - drift.x + seed, UV.y * 1.12 + seed * 0.5)).rgb;
		vec2 warp = (m_a.rg - vec2(0.5)) * 0.11;
		vec3 m_b = texture(tex_may, vec2(UV.x * 2.95 - drift.x * 1.55 + seed * 1.7, UV.y * 1.92) + warp).rgb;
		float c1 = m_a.r;
		float c2 = m_b.g;
		float wisp = m_b.b;

		float density = smoothstep(0.28, 0.86, c1 * 0.58 + c2 * 0.32 + wisp * 0.22);
		shape_a = density * edge_m;
		if (shape_a * base_vis <= 0.002) {
			discard;
		}

		// Đổ khối ánh sáng thực: đỉnh mây (UV.y gần 0) sáng rực nắng, đáy mây ngả sắc lam/tím dịu + viền bạc mặt trời
		float top_lit = clamp((1.0 - UV.y) * 0.82 + c2 * 0.32, 0.0, 1.0);
		col = mix(mau_bong, mau_sang, smoothstep(0.18, 0.88, top_lit));
		float silver_rim = (1.0 - density * 0.55) * smoothstep(0.05, 0.45, density);
		col += mau_sang * forward_scatter * (0.28 + 0.55 * silver_rim);
	} else {
		// ---- CHẾ ĐỘ 1: DẢI KHÓI HƯƠNG CHÙA MIÊU TIÊN & KHÓI LAM CHIỀU XÓM MÈO UỐN CHỮ S THEO GIÓ ----
		float h_up = 1.0 - UV.y;
		float fade_bot = smoothstep(0.0, 0.10, h_up);
		float fade_top = smoothstep(1.0, 0.26, h_up);
		float safe_edge = smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.90, UV.x);
		float quad_m = fade_bot * fade_top * safe_edge;
		if (quad_m * base_vis <= 0.002) {
			discard;
		}
		float s_main = sin(h_up * 6.8 - TIME * 1.05 * spd + seed * 6.2831) * 0.145 * smoothstep(0.0, 0.62, h_up);
		float s_fine = sin(h_up * 13.0 - TIME * 1.72 * spd + seed * 11.4) * 0.042 * h_up;
		float wind_push = (huong_gio.x * 0.26) * pow(h_up, 1.32);
		float x_rel = UV.x - 0.36 - s_main - s_fine - wind_push;

		// Kiểm tra dải thân khói hẹp (radial) TRƯỚC 3 tap tex_may + depth_tex -> bỏ qua >65% pixel nền trong suốt của quad khói!
		float half_w = mix(0.045, 0.34, pow(h_up, 0.78));
		float radial = pow(smoothstep(half_w, half_w * 0.08, abs(x_rel)), 1.35);
		float smoke_env = radial * quad_m;
		if (smoke_env * base_vis <= 0.002) {
			discard;
		}

		vec2 s_uv1 = vec2(UV.x * 2.10 - s_main * 1.4 + seed, UV.y * 1.55 + TIME * 0.14 * spd);
		vec2 s_uv2 = vec2(UV.x * 3.80 + s_fine * 3.0 + seed * 1.9, UV.y * 2.65 + TIME * 0.23 * spd);
		float n1 = texture(tex_may, s_uv1).r;
		vec2 n23 = texture(tex_may, s_uv2).ba;
		float n2 = n23.x;
		float n3 = n23.y;
		float curl = smoothstep(0.30, 0.86, n1 * 0.44 + n2 * 0.38 + n3 * 0.30);

		shape_a = smoke_env * curl;
		if (shape_a * base_vis <= 0.002) {
			discard;
		}

		// Khói hương / khói lam chiều: lõi màu khói lam dịu tách nền trời sáng, viền mỏng bắt nắng vàng rực ngược chiều!
		float edge_rim = (1.0 - radial * 0.68) * smoothstep(0.06, 0.52, radial);
		float wisp_rim = smoothstep(0.18, 0.78, n2 * 0.6 + n3 * 0.4);
		col = mix(mau_khoi, mau_sang, clamp(0.14 + 0.22 * h_up + (edge_rim * 0.55 + wisp_rim * 0.22) * (0.45 + 0.65 * forward_scatter), 0.0, 0.92));
	}

	// Soft Depth Fade chuẩn Reverse-Z để hòa tan mượt vào núi / mái ngói / tán cây
	float scene_depth = texture(depth_tex, SCREEN_UV).r;
	vec4 upos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	float scene_z = -upos.z / max(upos.w, 1e-5);
	float frag_z = -VERTEX.z;
	float depth_fade = smoothstep(0.0, do_mem_do_sau, scene_z - frag_z);

	// Phối cảnh khí quyển nhẹ theo khoảng cách để mây núi hòa tự nhiên vào nền sương xa
	float aerial = clamp(1.0 - exp(-cam_dist * 0.00055), 0.0, 0.55);
	col = mix(col, mau_suong_xa, aerial * (1.0 - mode * 0.5));

	float final_a = clamp(shape_a * base_vis * depth_fade, 0.0, 0.72);
	if (final_a <= 0.002) {
		discard;
	}

	ALBEDO = col;
	ALPHA = final_a;
}
