// Shader màn sương nước mịn bắt nắng sau cánh quạt bừa (unshaded cực nhẹ ~6 ALU/pixel, không dính shadow/volfog!)
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, unshaded, fog_disabled;

uniform sampler2D tex_mist : source_color, repeat_disable, filter_linear_mipmap;
uniform vec3 mau_suong : source_color = vec3(0.92, 0.86, 0.74);
uniform vec3 mau_troi_fresnel : source_color = vec3(0.94, 0.84, 0.68);
uniform vec3 mat_troi_dir = vec3(-0.68, 0.34, 0.65);
uniform vec3 mat_troi_mau = vec3(1.55, 1.24, 0.88);
uniform float muc_nuoc_min = -0.02;

varying flat float v_age;
varying flat float v_cam_fade;
varying vec3 v_world_pos;
varying flat vec3 v_lit_col;
varying flat float v_alpha_mul;

void vertex() {
	v_age = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);

	vec3 p_pos = MODEL_MATRIX[3].xyz;
	vec3 to_cam_v = CAMERA_POSITION_WORLD - p_pos;
	float cam_dist = length(to_cam_v);
	v_cam_fade = smoothstep(1.65, 3.65, cam_dist);
	v_alpha_mul = COLOR.a * v_cam_fade;

	// Vertex culling dưới mặt nước hoặc sát camera FP -> 0% fragment cost!
	if (p_pos.y < muc_nuoc_min - 0.55 || v_alpha_mul < 0.01) {
		VERTEX = vec3(0.0);
		v_world_pos = p_pos;
		v_lit_col = vec3(1.0);
	} else {
		float p_scale = max(length(MODEL_MATRIX[0].xyz), 0.001);
		float ang = INSTANCE_CUSTOM.x;
		float ca = cos(ang);
		float sa = sin(ang);

		vec3 cam_r = INV_VIEW_MATRIX[0].xyz;
		vec3 cam_u = INV_VIEW_MATRIX[1].xyz;
		vec2 rot_xy = vec2(VERTEX.x * ca - VERTEX.y * sa, VERTEX.x * sa + VERTEX.y * ca) * p_scale;
		vec3 w_pos = p_pos + cam_r * rot_xy.x + cam_u * rot_xy.y;
		v_world_pos = w_pos;

		// Tính sẵn ánh nắng ngược chiều Mie ngay tại vertex (siêu nhẹ, sáng hòa vòm trời không bị xám!)
		vec3 view_w = to_cam_v / max(cam_dist, 0.001);
		float bm = clamp(dot(-view_w, normalize(mat_troi_dir)), 0.0, 1.0);
		float back_mie = bm * bm * bm;
		v_lit_col = mau_suong * COLOR.rgb * (mau_troi_fresnel * 1.05 + mat_troi_mau * (0.62 + 1.05 * back_mie));

		VERTEX = (VIEW_MATRIX * vec4(w_pos, 1.0)).xyz;
	}
}

void fragment() {
	float above_water = smoothstep(muc_nuoc_min - 0.02, muc_nuoc_min + 0.12, v_world_pos.y);
	float env_a = v_alpha_mul * above_water;
	if (env_a < 0.008) {
		discard;
	}

	float m = texture(tex_mist, UV).r;
	float alpha = smoothstep(0.10 + v_age * 0.24, 0.88, m) * env_a;
	if (alpha < 0.008) {
		discard;
	}
	ALBEDO = v_lit_col;
	ALPHA = clamp(alpha, 0.0, 0.26);
}
