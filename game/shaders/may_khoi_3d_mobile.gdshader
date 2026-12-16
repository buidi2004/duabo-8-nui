shader_type spatial;
// Biến thể Mobile TBDR (Note 20 Ultra Mali-G77 / Adreno 650) của Mây Vờn 8 Núi & Khói Lam Chiều:
// - KHÔNG đọc hint_depth_texture -> loại bỏ hoàn toàn Depth Buffer Resolve pass (tiết kiệm ~2.5ms/khung trên TBDR!).
// - Hòa mềm bằng đường biên giải tích & phối cảnh khí quyển theo khoảng cách.

render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;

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
	if (base_a <= 0.004) {
		discard;
	}
	vec3 to_cam = v_world_pos - CAMERA_POSITION_WORLD;
	float cam_dist = length(to_cam);
	float cam_fade = smoothstep(cam_gan_0, cam_gan_1, cam_dist);
	float base_vis = base_a * cam_fade;
	if (base_vis <= 0.004) {
		discard;
	}

	float seed = v_custom.r;
	float mode = v_custom.g;
	float spd = max(v_custom.b, 0.25);

	vec3 view_dir = to_cam / max(cam_dist, 1e-5);
	float sun_dot = dot(view_dir, normalize(huong_mat_troi));
	float fs_b = clamp(sun_dot * 0.5 + 0.5, 0.0, 1.0);
	float fs_2 = fs_b * fs_b;
	float forward_scatter = fs_2 * fs_2;

	float shape_a = 0.0;
	vec3 col = mau_sang;

	if (mode < 0.5) {
		float sx_m = max(sin(UV.x * PI), 0.0);
		float edge_x = (sx_m > 1e-4) ? pow(sx_m, 1.45) : 0.0;
		float edge_y = smoothstep(0.0, 0.40, UV.y) * smoothstep(1.0, 0.28, UV.y);
		float edge_m = edge_x * edge_y;
		if (edge_m * base_vis <= 0.004) {
			discard;
		}
		float drift_x = TIME * 0.016 * spd;
		vec3 m_a = texture(tex_may, vec2(UV.x * 1.45 - drift_x + seed, UV.y * 1.15 + seed * 0.5)).rgb;
		float density = smoothstep(0.30, 0.86, m_a.r * 0.65 + m_a.g * 0.35);
		shape_a = density * edge_m;
		if (shape_a * base_vis <= 0.004) {
			discard;
		}
		float top_lit = clamp((1.0 - UV.y) * 0.82 + m_a.g * 0.30, 0.0, 1.0);
		col = mix(mau_bong, mau_sang, smoothstep(0.18, 0.88, top_lit));
		col += mau_sang * forward_scatter * (0.26 + 0.42 * (1.0 - density * 0.5));
	} else {
		float h_up = 1.0 - UV.y;
		float quad_m = smoothstep(0.0, 0.14, h_up) * smoothstep(1.0, 0.28, h_up) * smoothstep(0.0, 0.10, UV.x) * smoothstep(1.0, 0.90, UV.x);
		if (quad_m * base_vis <= 0.004) {
			discard;
		}
		float h_pos = max(h_up, 1e-4);
		float s_main = sin(h_up * 6.8 - TIME * 1.05 * spd + seed * 6.2831) * 0.14 * smoothstep(0.0, 0.62, h_up);
		float x_rel = UV.x - 0.36 - s_main - (huong_gio.x * 0.24) * pow(h_pos, 1.3);
		float half_w = mix(0.045, 0.34, pow(h_pos, 0.78));
		float rad_b = smoothstep(half_w, half_w * 0.08, abs(x_rel));
		float radial = (rad_b > 1e-4) ? pow(rad_b, 1.35) : 0.0;
		float smoke_env = radial * quad_m;
		if (smoke_env * base_vis <= 0.004) {
			discard;
		}
		vec2 s_uv1 = vec2(UV.x * 2.10 - s_main * 1.4 + seed, UV.y * 1.55 + TIME * 0.14 * spd);
		vec3 nm = texture(tex_may, s_uv1).rgb;
		float curl = smoothstep(0.30, 0.86, nm.r * 0.55 + nm.g * 0.45);
		shape_a = smoke_env * curl;
		if (shape_a * base_vis <= 0.004) {
			discard;
		}
		float edge_rim = (1.0 - radial * 0.68) * smoothstep(0.06, 0.52, radial);
		col = mix(mau_khoi, mau_sang, clamp(0.16 + 0.22 * h_up + edge_rim * 0.50 * (0.45 + 0.60 * forward_scatter), 0.0, 0.90));
	}

	float aerial = clamp(1.0 - exp(-cam_dist * 0.00055), 0.0, 0.55);
	col = mix(col, mau_suong_xa, aerial * (1.0 - mode * 0.5));
	float final_a = clamp(shape_a * base_vis * 0.88, 0.0, 0.68);
	if (final_a <= 0.004) {
		discard;
	}
	ALBEDO = col;
	ALPHA = final_a;
}

