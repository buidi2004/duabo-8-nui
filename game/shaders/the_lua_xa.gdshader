// Thẻ lúa 3D tầm xa (175..375 m, Lua3D_Xa): KHÔNG TIME (thoát khỏi Motion Pass sang Opaque Pass tĩnh!)
// & KHÔNG normal map vi mô ở cự ly >175m -> 100% cùng sắc lúa Tà Pạ & xuyên sáng, tiết kiệm mạnh Motion Pass!
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_lua : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_lua_nor : hint_normal, filter_linear_mipmap;

varying flat float chin;
varying flat float sang;
varying flat float la_ra;
varying float h;

void vertex() {
	chin = INSTANCE_CUSTOM.r;
	sang = INSTANCE_CUSTOM.g;
	la_ra = 1.0 - INSTANCE_CUSTOM.a;
	h = clamp(1.0 - UV.y, 0.0, 1.0);
	if (h > 0.001) {
		float bend_k = mix(1.0, 0.22, la_ra);
		VERTEX.y -= chin * 0.13 * h * h * bend_k;
	}
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.58));
}

void fragment() {
	vec4 tx = texture(tex_lua, UV);
	if (tx.a < 0.38) discard;
	vec3 ma_xanh = vec3(tx.r * 0.84, tx.g * 1.18 + 0.04, tx.b * 0.36);
	vec3 dong_xanh = vec3(tx.r * 0.56, tx.g * 0.98 + 0.02, tx.b * 0.30);
	vec3 chin_vang = vec3(tx.r * 1.22 + 0.04, tx.g * 0.88 + 0.015, tx.b * 0.20);
	vec3 base_lua = mix(ma_xanh, dong_xanh, smoothstep(0.08, 0.48, chin));
	float chin_ngon = clamp(chin * (0.68 + 0.52 * smoothstep(0.22, 0.88, h)), 0.0, 1.0);
	vec3 col = mix(base_lua, chin_vang, smoothstep(0.22, 0.90, chin_ngon)) * (0.82 + 0.30 * sang);

	vec3 rom_am = vec3(0.22, 0.17, 0.09) * (0.74 + 0.32 * sang);
	float lua_kho = smoothstep(0.76, 0.98, chin) * smoothstep(0.60, 0.90, 1.0 - sang) * 0.36;
	col = mix(col, rom_am, clamp(lua_kho + la_ra * 0.86, 0.0, 0.88));

	vec3 goc_am = mix(vec3(0.16, 0.22, 0.09), vec3(0.062, 0.052, 0.036), la_ra);
	col = mix(col, goc_am, smoothstep(mix(0.28, 0.56, la_ra), 0.0, h) * mix(0.46, 0.86, la_ra));

	ALBEDO = col;
	NORMAL_MAP = texture(tex_lua_nor, UV).rgb;
	NORMAL_MAP_DEPTH = 0.42;
	ROUGHNESS = mix(0.70, 0.86, clamp(chin * 0.45 + la_ra * 0.55, 0.0, 1.0));
	SPECULAR = mix(0.16, 0.08, la_ra);
	BACKLIGHT = col * (0.52 + 0.32 * h) * (1.0 - la_ra * 0.72);
	AO = mix(mix(0.42, 0.18, la_ra), 1.0, h);
}
