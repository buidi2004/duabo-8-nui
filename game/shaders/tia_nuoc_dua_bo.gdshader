// Shader tia nước & giọt bắn vật lý Đua Bò Bảy Núi (Godot 4.8 Forward+ · unshaded cực nhanh cho GTX 1650!):
// - Axial velocity-aligned billboard duỗi theo quỹ đạo parabol thực (MODEL_MATRIX[1]) + lật ngang = 8 biến thể
// - Culling ngay tại vertex shader dưới mặt nước & gần camera FP -> 0% chi phí fragment cho hạt thừa
// - Chi tiết vi mô thủ tục sắc nét ở cự ly gần + quang học nước phù sa/bọt trắng + xuyên nắng Mie + lóe nắng s^48!
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, unshaded, fog_disabled;

uniform sampler2D tex_splash : source_color, repeat_disable, filter_linear_mipmap;
uniform vec3 mau_nuoc_sin : source_color = vec3(0.56, 0.49, 0.39);
uniform vec3 mau_bot_sang : source_color = vec3(1.0, 0.99, 0.96);
uniform vec3 mau_troi_fresnel : source_color = vec3(0.95, 0.87, 0.74);
uniform vec3 mat_troi_dir = vec3(-0.68, 0.34, 0.65);
uniform vec3 mat_troi_mau = vec3(2.25, 1.84, 1.32);
uniform float muc_nuoc_min = -0.02;
uniform float do_dai_tia = 1.56;
uniform float do_rong_tia = 1.18;

varying flat float v_breakup;
varying flat float v_cam_fade;
varying flat float v_seed;
varying flat vec2 v_cell_off;
varying vec3 v_world_pos;
varying vec3 v_world_norm;
varying flat vec4 v_col;

void vertex() {
	float age = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
	float seed = INSTANCE_CUSTOM.z;
	float tone = mix(0.84, 1.08, fract(seed * 29.7));
	v_col = vec4(COLOR.rgb * vec3(tone, tone * 0.99, tone * 0.96), COLOR.a);
	v_breakup = smoothstep(0.14, 0.84, age);
	v_seed = seed * 37.0;

	// Tính sẵn ô atlas 2x2 ngay tại vertex
	float cell_id = floor(fract(seed * 7.13) * 4.0);
	v_cell_off = vec2(mod(cell_id, 2.0), floor(cell_id * 0.5)) * 0.5;

	vec3 p_pos = MODEL_MATRIX[3].xyz;
	vec3 to_cam_v = CAMERA_POSITION_WORLD - p_pos;
	float cam_dist = length(to_cam_v);
	v_cam_fade = smoothstep(0.78, 2.05, cam_dist);

	// Vertex culling: sụp tam giác = 0 nếu hạt rơi dưới mặt nước hoặc quá sát ống kính FP -> 0% overdraw!
	if (p_pos.y < muc_nuoc_min - 0.36 || v_cam_fade < 0.01 || v_col.a < 0.01) {
		VERTEX = vec3(0.0);
		v_world_pos = p_pos;
		v_world_norm = vec3(0.0, 1.0, 0.0);
	} else {
		vec3 col0 = MODEL_MATRIX[0].xyz;
		vec3 col1 = MODEL_MATRIX[1].xyz;
		float p_scale = max(length(col0), 0.001);
		float col1_len = max(length(col1), 0.001);
		vec3 y_ax = col1 / col1_len;
		vec3 to_cam = to_cam_v / max(cam_dist, 0.001);

		vec3 x_ax = cross(to_cam, y_ax);
		float xl = length(x_ax);
		if (xl > 0.005) {
			x_ax /= xl;
		} else {
			x_ax = normalize(col0);
		}
		vec3 z_ax = normalize(cross(x_ax, y_ax));

		float age_w = mix(0.70, 1.54, smoothstep(0.0, 0.84, age));
		float age_l = mix(1.18, 0.80, smoothstep(0.12, 0.94, age));
		float flip_x = (fract(seed * 17.3) > 0.5) ? 1.0 : -1.0;
		vec2 q_pos = VERTEX.xy * vec2(p_scale * do_rong_tia * age_w * flip_x, p_scale * do_dai_tia * age_l);
		vec3 w_pos = p_pos + x_ax * q_pos.x + y_ax * q_pos.y;
		v_world_pos = w_pos;
		v_world_norm = normalize(z_ax * 0.72 + x_ax * (UV.x * 2.0 - 1.0) * 0.58 + y_ax * (UV.y - 0.5) * 0.28);

		VERTEX = (VIEW_MATRIX * vec4(w_pos, 1.0)).xyz;
	}
}

void fragment() {
	float above_water = smoothstep(muc_nuoc_min - 0.02, muc_nuoc_min + 0.055, v_world_pos.y);
	float env_a = v_col.a * above_water * v_cam_fade;
	if (env_a < 0.015) {
		discard;
	}

	// Lề UV an toàn 0.025..0.975 triệt tiêu mipmap bleed giữa 4 ô atlas 2x2
	vec2 uv_s = v_cell_off + clamp(UV, vec2(0.025), vec2(0.975)) * 0.5;
	vec3 sp = texture(tex_splash, uv_s).rgb;
	if (sp.r + sp.g < 0.005) {
		discard;
	}

	// Chi tiết vi mô thủ tục (2 phép sin/cos siêu nhẹ!) xé sắc cạnh màn nước thành sợi bọt & giọt li ti ở cự ly gần!
	float hf = sin(UV.x * 38.0 + v_seed + UV.y * 19.0) * cos(UV.y * 46.0 - v_seed * 0.7 - UV.x * 15.0);
	float sheet = clamp(sp.r + hf * 0.11 * sp.r, 0.0, 1.0);
	float drops = clamp(sp.g * (1.0 + hf * 0.22), 0.0, 1.0);
	float foam = sp.b;

	float thr = v_breakup * 0.62;
	float sheet_erode = smoothstep(thr, thr + 0.34, sheet);
	float mask = max(sheet_erode * (1.0 - v_breakup * 0.42), smoothstep(0.14, 0.62, drops) * (0.86 + 0.32 * v_breakup));
	float alpha = mask * env_a;
	if (alpha < 0.02) {
		discard;
	}

	vec3 n_w = normalize(v_world_norm + vec3(hf * 0.28, (sp.r - sp.g) * 0.30, -hf * 0.18));
	vec3 view_w = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 sun_d = normalize(mat_troi_dir);

	float ndv = clamp(abs(dot(n_w, view_w)), 0.0, 1.0);
	float f1 = 1.0 - ndv;
	float fres = f1 * f1 * f1;
	// Hạt nước càng bay lên cao càng hòa khí thành bọt trắng sáng lấp lánh (không bao giờ xám đen trước nền trời!)
	float tip_bright = clamp(foam * 0.82 + (1.0 - UV.y) * 0.28 + drops * 0.55 + v_breakup * 0.38, 0.0, 1.0);
	vec3 base_col = mix(mau_nuoc_sin, mau_bot_sang, tip_bright) * v_col.rgb;

	float ndl = dot(n_w, sun_d);
	float wrap_diff = clamp(ndl * 0.40 + 0.60, 0.0, 1.0);
	float bm = clamp(dot(-view_w, sun_d), 0.0, 1.0);
	float bm2 = bm * bm;
	float back_mie = bm2 * bm2;

	vec3 h_w = normalize(sun_d + view_w);
	float sp1 = clamp(abs(dot(n_w, h_w)), 0.0, 1.0);
	float sp2 = sp1 * sp1;
	float sp4 = sp2 * sp2;
	float sp16 = sp4 * sp4 * sp4 * sp4;
	float glint = sp16 * sp16 * sp16;

	// Tán xạ đa hướng bọt khí theo vòm trời + xuyên nắng vàng-bạc + tia lấp lánh sắc nét trên giọt bay!
	vec3 backlit_tint = mix(vec3(1.0, 0.93, 0.78), vec3(1.0, 0.99, 0.96), tip_bright);
	vec3 lit = base_col * (mau_troi_fresnel * (0.94 + 0.54 * fres) + mat_troi_mau * (0.72 * wrap_diff))
			+ backlit_tint * mat_troi_mau * (back_mie * (0.42 + 0.90 * (0.35 + 0.65 * v_breakup)))
			+ mat_troi_mau * (sp16 * 0.28 + glint * 1.45 * max(drops, tip_bright * 0.75));

	ALBEDO = lit;
	ALPHA = clamp(alpha, 0.0, 0.88);
}
