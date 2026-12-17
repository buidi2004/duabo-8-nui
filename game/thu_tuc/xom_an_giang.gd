extends RefCounted
## Kiến trúc dân gian & bối cảnh làng quê chuẩn Bảy Núi – An Giang (Tri Tôn / Tịnh Biên):
## Đa vật liệu PBR quét ảnh thật (ambientCG + Poly Haven CC0):
##   - Kiểu 0: Nhà sàn gỗ Khmer phum sóc (chân đá bê tông, sàn gỗ, lan can con tiện, mái ngói Khmer, võng & củi dưới gầm)
##   - Kiểu 1: Nhà cấp 4 Nam Bộ mái tôn sóng xanh thật, mái hiên vươn, cửa lá sách, giàn hoa giấy tím hồng
##   - Kiểu 2: Nhà cấp 4 Nam Bộ mái tôn đỏ rỉ thật, tường vàng kem, chái bếp hông, lu nước, giàn hoa giấy cam
##   - Kiểu 3: Nhà mái lá dừa nước / tranh rạ nông thôn miền Tây (ThatchedRoof001A PBR), vách gỗ tre
##   - Lán nghỉ bò đua Sene Dolta (khung tre thật + mái lá + máng nước)
##   - Cổng Tam Quan Khmer 3 mái cong + tường rào chóp vàng, khán đài gỗ giằng chéo, rạp bạt võng catenary,
##     hàng rào tre thật PBR, cột điện bê tông phong hoá, dây điện võng, quán nước, ụ rơm, dù che nắng.

const KT := preload("res://thu_tuc/kien_truc.gd")

const TUONG_NGOC := Color(0.70, 0.82, 0.78, 0.0)
const TUONG_VANG := Color(0.88, 0.81, 0.60, 0.0)
const TUONG_KEM := Color(0.90, 0.85, 0.74, 0.0)
const DADO_XAM := Color(0.42, 0.44, 0.42, 0.0)
const XI_MANG := Color(0.56, 0.54, 0.50, 0.0)
const CUA_GO := Color(0.32, 0.16, 0.08, 0.5)

static var _vl_kt: ShaderMaterial
static var _m_ton_xanh: StandardMaterial3D
static var _m_ton_do: StandardMaterial3D
static var _m_ton_cu: StandardMaterial3D
static var _m_mai_la: StandardMaterial3D
static var _m_ngoi_khmer: StandardMaterial3D
static var _m_tre: StandardMaterial3D
static var _m_be_tong: StandardMaterial3D
static var _m_go_nha: StandardMaterial3D
static var _m_hoa_tim: StandardMaterial3D
static var _m_hoa_cam: StandardMaterial3D
static var _m_banner: StandardMaterial3D
static var _m_chuong: Array = []


static func mat_banner() -> StandardMaterial3D:
	if _m_banner == null:
		var tex_bn: Texture2D = load("res://assets/map/le_hoi/banner_le_hoi.png")
		_m_banner = StandardMaterial3D.new()
		_m_banner.albedo_texture = tex_bn
		_m_banner.albedo_color = Color(1.0, 0.98, 0.94)
		_m_banner.roughness = 0.82
		_m_banner.cull_mode = BaseMaterial3D.CULL_DISABLED
		_m_banner.emission_enabled = true
		_m_banner.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		_m_banner.emission_texture = tex_bn
		_m_banner.emission = Color(1.0, 0.96, 0.88)
		_m_banner.emission_energy_multiplier = 0.42
	return _m_banner


static func vl() -> ShaderMaterial:
	if _vl_kt == null:
		_vl_kt = ShaderMaterial.new()
		_vl_kt.shader = load("res://thu_tuc/shaders/kien_truc.gdshader")
		_vl_kt.set_shader_parameter("tex_ngoi_alb", load("res://assets/map/pbr_acg/ngoi_khmer_acg/color.jpg"))
		_vl_kt.set_shader_parameter("tex_ngoi_nor", load("res://assets/map/pbr_acg/ngoi_khmer_acg/nor_gl.jpg"))
		_vl_kt.set_shader_parameter("tex_ngoi_rgh", load("res://assets/map/pbr_acg/ngoi_khmer_acg/rough.jpg"))
		_vl_kt.set_shader_parameter("tex_vua_alb", load("res://assets/map/pbr_acg/tuong_voi/color.jpg"))
		_vl_kt.set_shader_parameter("tex_vua_nor", load("res://assets/map/pbr_acg/tuong_voi/nor_gl.jpg"))
		_vl_kt.set_shader_parameter("tex_go_alb", load("res://thu_tuc/pbr/brown_planks_04/diff.jpg"))
		_vl_kt.set_shader_parameter("tex_go_nor", load("res://thu_tuc/pbr/brown_planks_04/nor.jpg"))
		_vl_kt.set_shader_parameter("tex_nhieu", load("res://thu_tuc/pbr/nhieu_bake.png"))
	return _vl_kt


static func _tao_pbr_acg(dir: String, col: Color, rough: float, metal: float, scale: float, co_ao := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.albedo_texture = load(dir + "color.jpg")
	m.normal_enabled = true
	m.normal_texture = load(dir + "nor_gl.jpg")
	m.normal_scale = 1.15
	m.roughness_texture = load(dir + "rough.jpg")
	m.roughness = rough
	m.metallic = metal
	if co_ao and ResourceLoader.exists(dir + "ao.jpg"):
		m.ao_enabled = true
		m.ao_texture = load(dir + "ao.jpg")
		m.ao_light_affect = 0.45
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(scale, scale, scale)
	return m


static func mat_ton_xanh() -> StandardMaterial3D:
	if _m_ton_xanh == null:
		_m_ton_xanh = _tao_pbr_acg("res://assets/map/pbr_acg/ton_xanh/", Color(0.24, 0.40, 0.46), 0.56, 0.38, 0.36)
	return _m_ton_xanh


static func mat_ton_do() -> StandardMaterial3D:
	if _m_ton_do == null:
		_m_ton_do = _tao_pbr_acg("res://assets/map/pbr_acg/ton_cu/", Color(0.68, 0.28, 0.19), 0.62, 0.32, 0.36)
	return _m_ton_do


static func mat_ton_cu() -> StandardMaterial3D:
	if _m_ton_cu == null:
		_m_ton_cu = _tao_pbr_acg("res://assets/map/pbr_acg/ton_cu/", Color(0.58, 0.53, 0.48), 0.70, 0.28, 0.36)
	return _m_ton_cu


static func mat_mai_la() -> StandardMaterial3D:
	if _m_mai_la == null:
		_m_mai_la = _tao_pbr_acg("res://assets/map/pbr_acg/mai_la/", Color(0.74, 0.66, 0.50), 0.96, 0.0, 0.48)
		_m_mai_la.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _m_mai_la


static func mat_ngoi_khmer() -> StandardMaterial3D:
	if _m_ngoi_khmer == null:
		_m_ngoi_khmer = _tao_pbr_acg("res://assets/map/pbr_acg/ngoi_khmer_acg/", Color(0.82, 0.42, 0.22), 0.72, 0.0, 0.44)
	return _m_ngoi_khmer


static func mat_tre() -> StandardMaterial3D:
	if _m_tre == null:
		_m_tre = StandardMaterial3D.new()
		_m_tre.albedo_color = Color(0.86, 0.76, 0.48)
		_m_tre.albedo_texture = load("res://thu_tuc/pbr/brown_planks_04/diff.jpg")
		_m_tre.normal_enabled = true
		_m_tre.normal_texture = load("res://thu_tuc/pbr/brown_planks_04/nor.jpg")
		_m_tre.normal_scale = 0.65
		_m_tre.roughness = 0.74
		_m_tre.uv1_triplanar = true
		_m_tre.uv1_scale = Vector3(0.28, 0.28, 0.28)
	return _m_tre


static func mat_be_tong() -> StandardMaterial3D:
	if _m_be_tong == null:
		_m_be_tong = _tao_pbr_acg("res://assets/map/pbr_acg/be_tong_cu/", Color(0.72, 0.69, 0.63), 0.90, 0.0, 0.42, false)
	return _m_be_tong


static func mat_go_nha() -> StandardMaterial3D:
	if _m_go_nha == null:
		_m_go_nha = StandardMaterial3D.new()
		_m_go_nha.albedo_color = Color(0.56, 0.40, 0.26)
		_m_go_nha.albedo_texture = load("res://thu_tuc/pbr/brown_planks_04/diff.jpg")
		_m_go_nha.normal_enabled = true
		_m_go_nha.normal_texture = load("res://thu_tuc/pbr/brown_planks_04/nor.jpg")
		_m_go_nha.normal_scale = 1.15
		_m_go_nha.roughness_texture = load("res://thu_tuc/pbr/brown_planks_04/rough.jpg")
		_m_go_nha.roughness = 0.84
		_m_go_nha.uv1_triplanar = true
		_m_go_nha.uv1_scale = Vector3(0.55, 0.55, 0.55)
	return _m_go_nha


## Bộ 8 ShaderMaterial phong hóa Chuồng Bò chuẩn Miền Tây (loang màu, bùn/phân/rêu bám chân, vũng nước, mái lá 4 tầng, tôn gỉ sét, 0 tốn thêm VRAM!)
## loai: 0=nền chuồng bẩn/nứt, 1=gỗ tràm/vách ván, 2=tre già ố mốc, 3=mái lá dừa nước, 4=mái tôn gỉ, 5=lu gốm da bò, 6=đạo cụ mộc, 7=sân đất 3D gồ ghề
static var _m_chuong_dac: ShaderMaterial = null
static var _m_chuong_mesh: ArrayMesh = null
static var _m_chuong_kho: ShaderMaterial = null
static var _m_chuong_bong_mesh: ArrayMesh = null

static func mat_chuong_mien_tay(loai_idx: int) -> ShaderMaterial:
	if _m_chuong.is_empty():
		_m_chuong.resize(8)
		var la_mob_cb := OS.has_feature("mobile") or OS.get_name() == "Android" or str(RenderingServer.get_current_rendering_method()) in ["mobile", "gl_compatibility"]
		var sh: Shader = load("res://thu_tuc/shaders/chuong_mien_tay.gdshader")
		var sh_gt: Shader = load("res://thu_tuc/shaders/chuong_mien_tay_go_tre.gdshader")
		var sh_mai: Shader = load("res://thu_tuc/shaders/chuong_mien_tay_mai_mobile.gdshader" if la_mob_cb else "res://thu_tuc/shaders/chuong_mien_tay_mai.gdshader")
		var sh_mo: Shader = load("res://thu_tuc/shaders/chuong_mien_tay_mo.gdshader")
		var sh_san: Shader = load("res://thu_tuc/shaders/chuong_san_dat.gdshader")
		var tex_bun_alb: Texture2D = load("res://assets/map/pbr_acg/bun_phu_sa_acg/color.jpg")
		var tex_bun_nor: Texture2D = load("res://assets/map/pbr_acg/bun_phu_sa_acg/nor_gl.jpg")
		var tex_nhieu: Texture2D = load("res://thu_tuc/pbr/nhieu_bake.png")
		var cfgs := [
			["res://assets/map/pbr_acg/be_tong_cu/color.jpg", "res://assets/map/pbr_acg/be_tong_cu/nor_gl.jpg", "res://assets/map/pbr_acg/be_tong_cu/rough.jpg", 0.45, 1.30, 0.92, 0.0],
			["res://thu_tuc/pbr/bark_brown_02/diff.jpg", "res://thu_tuc/pbr/bark_brown_02/nor.jpg", "res://thu_tuc/pbr/bark_brown_02/rough.jpg", 0.56, 1.30, 0.88, 0.0],
			["res://thu_tuc/pbr/brown_planks_04/diff.jpg", "res://thu_tuc/pbr/brown_planks_04/nor.jpg", "res://thu_tuc/pbr/brown_planks_04/rough.jpg", 0.44, 0.55, 0.82, 0.0],
			["res://assets/map/pbr_acg/mai_la/color.jpg", "res://assets/map/pbr_acg/mai_la/nor_gl.jpg", "res://assets/map/pbr_acg/mai_la/rough.jpg", 0.52, 1.45, 0.96, 0.0],
			["res://assets/map/pbr_acg/ton_cu/color.jpg", "res://assets/map/pbr_acg/ton_cu/nor_gl.jpg", "res://assets/map/pbr_acg/ton_cu/rough.jpg", 0.42, 1.20, 0.70, 0.35],
			["res://thu_tuc/pbr/clay_plaster/diff.jpg", "res://thu_tuc/pbr/clay_plaster/nor.jpg", "res://thu_tuc/pbr/clay_plaster/rough.jpg", 0.75, 0.85, 0.36, 0.0],
			["res://thu_tuc/pbr/clay_plaster/diff.jpg", "res://thu_tuc/pbr/clay_plaster/nor.jpg", "res://thu_tuc/pbr/clay_plaster/rough.jpg", 0.65, 0.75, 0.88, 0.0],
			["res://assets/map/pbr_acg/be_tong_cu/color.jpg", "res://assets/map/pbr_acg/be_tong_cu/nor_gl.jpg", "res://assets/map/pbr_acg/be_tong_cu/rough.jpg", 0.35, 1.35, 0.92, 0.0],
		]
		for i in 8:
			var c: Array = cfgs[i]
			var m := ShaderMaterial.new()
			if i == 7:
				m.shader = sh_san
			elif i == 0 or i == 5:
				m.shader = sh
			elif i == 1 or i == 2:
				m.shader = sh_gt
			elif i == 3 or i == 4:
				m.shader = sh_mai
			else:
				m.shader = sh_mo
			if i != 7:
				m.set_shader_parameter("loai", i)
				if i == 3 or i == 4:
					m.set_shader_parameter("base_metal", float(c[6]))
			if i != 6:
				m.set_shader_parameter("tex_alb", load(c[0]))
				m.set_shader_parameter("tex_nor", load(c[1]))
				m.set_shader_parameter("tex_rgh", load(c[2]))
				m.set_shader_parameter("uv_scale", float(c[3]))
				m.set_shader_parameter("normal_depth", float(c[4]))
			if i != 3 and i != 4:
				m.set_shader_parameter("tex_bun_alb", tex_bun_alb)
				m.set_shader_parameter("tex_bun_nor", tex_bun_nor)
			m.set_shader_parameter("tex_nhieu", tex_nhieu)
			_m_chuong[i] = m
	return _m_chuong[clampi(loai_idx, 0, 7)]


static func mat_chuong_san_dat_dac() -> ShaderMaterial:
	if _m_chuong_dac == null:
		var m_src := mat_chuong_mien_tay(7)
		_m_chuong_dac = ShaderMaterial.new()
		_m_chuong_dac.shader = load("res://thu_tuc/shaders/chuong_san_dat_dac.gdshader")
		for k in ["tex_alb", "tex_nor", "tex_rgh", "tex_bun_alb", "tex_bun_nor", "tex_nhieu", "uv_scale", "normal_depth"]:
			_m_chuong_dac.set_shader_parameter(k, m_src.get_shader_parameter(k))
	return _m_chuong_dac


static func mat_chuong_san_dat_kho() -> ShaderMaterial:
	if _m_chuong_kho == null:
		var m_src := mat_chuong_mien_tay(7)
		_m_chuong_kho = ShaderMaterial.new()
		_m_chuong_kho.shader = load("res://thu_tuc/shaders/chuong_san_dat_kho.gdshader")
		for k in ["tex_alb", "tex_nor", "tex_rgh", "tex_bun_alb", "tex_bun_nor", "tex_nhieu", "uv_scale", "normal_depth"]:
			_m_chuong_kho.set_shader_parameter(k, m_src.get_shader_parameter(k))
	return _m_chuong_kho


static func chuong_bo_bong_proxy() -> ArrayMesh:
	if _m_chuong_bong_mesh != null:
		return _m_chuong_bong_mesh
	var src := chuong_bo_chuan_mien_tay()
	var out_pos := PackedVector3Array()
	var out_nor := PackedVector3Array()
	var out_idx := PackedInt32Array()
	var la_mob_bp := OS.has_feature("mobile") or OS.get_name() == "Android" or str(RenderingServer.get_current_rendering_method()) in ["mobile", "gl_compatibility"]
	for si in src.get_surface_count():
		if si == 0:
			continue # Bỏ nền bê tông phẳng sát đất (không đổ bóng lên vật khác -> giảm ~6k tri bóng thừa!)
		if la_mob_bp and (si == 5 or si == 6):
			continue # Trên Mobile bỏ đạo cụ nhỏ dưới mái (chén trà, dây, xô) khỏi shadow pass -> cắt ~14k tri bóng!
		var arr := src.surface_get_arrays(si)
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx_raw: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		if pos.is_empty() or idx_raw.is_empty():
			continue
		var use_idx := idx_raw
		if si == 5 or la_mob_bp:
			# Trên PC rút 50% đạo cụ nhỏ; trên Mobile rút gọn toàn bộ khung mái/cột bóng về ~20% LOD -> 31.5k xuống ~5k tri bóng mà không hở nắng!
			var sd := RenderingServer.mesh_get_surface(src.get_rid(), si)
			var lods = sd.get("lods", [])
			if lods is Array and not lods.is_empty():
				var bpi := 2 if pos.size() <= 65535 else 4
				var ratio := 0.20 if la_mob_bp else 0.50
				var tgt := maxi(120, int(float(idx_raw.size() / 3) * ratio))
				var best_d := 1 << 30
				var best_b := PackedByteArray()
				for entry in lods:
					if entry is Dictionary and entry.has("index_data"):
						var idata: PackedByteArray = entry["index_data"]
						var nt := idata.size() / bpi / 3
						if nt < 64:
							continue
						var d := absi(nt - tgt)
						if d < best_d:
							best_d = d
							best_b = idata
				if not best_b.is_empty():
					var n_i := best_b.size() / bpi
					var li := PackedInt32Array()
					li.resize(n_i)
					if bpi == 2:
						for k in n_i: li[k] = best_b.decode_u16(k * 2)
					else:
						for k in n_i: li[k] = best_b.decode_u32(k * 4)
					use_idx = li
		var base_v := out_pos.size()
		out_pos.append_array(pos)
		out_nor.append_array(nor)
		var prev_i := out_idx.size()
		out_idx.resize(prev_i + use_idx.size())
		for k in use_idx.size():
			out_idx[prev_i + k] = base_v + use_idx[k]
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = out_pos
	a[Mesh.ARRAY_NORMAL] = out_nor
	a[Mesh.ARRAY_INDEX] = out_idx
	var mat_b := StandardMaterial3D.new()
	mat_b.cull_mode = BaseMaterial3D.CULL_DISABLED
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, mat_b)
	im.generate_lods(25.0, 60.0, [])
	_m_chuong_bong_mesh = im.get_mesh()
	return _m_chuong_bong_mesh


static func _mat_hoa_giay(tim: bool) -> StandardMaterial3D:
	if tim:
		if _m_hoa_tim == null:
			_m_hoa_tim = StandardMaterial3D.new()
			_m_hoa_tim.vertex_color_use_as_albedo = true
			_m_hoa_tim.roughness = 0.90
			_m_hoa_tim.metallic_specular = 0.15
			_m_hoa_tim.backlight_enabled = true
			_m_hoa_tim.backlight = Color(0.22, 0.06, 0.12)
		return _m_hoa_tim
	if _m_hoa_cam == null:
		_m_hoa_cam = StandardMaterial3D.new()
		_m_hoa_cam.vertex_color_use_as_albedo = true
		_m_hoa_cam.roughness = 0.90
		_m_hoa_cam.metallic_specular = 0.15
		_m_hoa_cam.backlight_enabled = true
		_m_hoa_cam.backlight = Color(0.24, 0.10, 0.05)
	return _m_hoa_cam


static func _st() -> SurfaceTool:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	return s


static func _xong(st: SurfaceTool) -> ArrayMesh:
	var m := st.commit()
	m.surface_set_material(0, vl())
	return m


static func _them_cum_hoa_giay(st: SurfaceTool, tam: Vector3, mau_hoa: Color, seed_v: int) -> void:
	# Dây leo hoa giấy rủ mềm xuống dọc cột & dưới mép diềm hiên (70% lá xanh thẫm + 30% chùm bông nhỏ dịu, KHÔNG nằm cục vuông trên mái tôn!)
	var LA := Color(0.08, 0.19, 0.05)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for i in 22:
		var u := float(i) / 21.0
		var dy := -u * 1.15 + rng.randf_range(-0.14, 0.10)
		var dx := rng.randf_range(-0.48, 0.48) * (1.0 - 0.35 * u)
		var dz := rng.randf_range(-0.22, 0.30)
		var is_fl := (i % 3 == 0)
		var r := rng.randf_range(0.09, 0.16) if is_fl else rng.randf_range(0.14, 0.24)
		var col := mau_hoa.lightened(rng.randf_range(-0.10, 0.08)) if is_fl else LA.lightened(rng.randf_range(-0.03, 0.07))
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(0, TAU), rng.randf_range(-0.8, 0.8)))
		KT.hop(st, tam + Vector3(dx, dy, dz), Vector3(r * 1.25, r * 0.55, r * 1.05), col, b)


## 4 kiểu nhà chân thật vùng Bảy Núi An Giang (kieu = 0..3) dùng đa vật liệu PBR quét ảnh thật + auto-LOD!
static var _nha_cache := {}
static func nha_an_giang(kieu: int) -> ArrayMesh:
	var k := kieu % 4
	if _nha_cache.has(k):
		return _nha_cache[k]
	var raw := _nha_an_giang_raw(k)
	var im := ImporterMesh.new()
	for si in raw.get_surface_count():
		var st := SurfaceTool.new()
		st.create_from(raw, si)
		st.index()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, raw.surface_get_material(si))
	im.generate_lods(25.0, 60.0, [])
	var out := im.get_mesh()
	_nha_cache[k] = out
	return out


static func _nha_an_giang_raw(kieu: int) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var k := kieu % 4
	if k == 0:
		# KIỂU 0: Nhà sàn gỗ Khmer truyền thống phum sóc Bảy Núi (chân bê tông, sàn & vách gỗ PBR, mái ngói Khmer, võng gầm sàn)
		var st_bt := _st()
		for x: float in [-2.85, 0.0, 2.85]:
			for z: float in [-3.8, -0.4, 3.2, 4.9]:
				KT.tru(st_bt, Vector3(x, -0.35, z), 0.72, 0.20, Color.WHITE, 8, 0.16)
		KT.tru(st_bt, Vector3(2.15, -0.10, 4.65), 0.96, 0.43, Color.WHITE, 12, 0.34)
		st_bt.commit(mesh)
		mesh.surface_set_material(0, mat_be_tong())

		var st_go := _st()
		for x: float in [-2.85, 0.0, 2.85]:
			for z: float in [-3.8, -0.4, 3.2, 4.9]:
				KT.tru(st_go, Vector3(x, 0.30, z), 1.85, 0.135, Color.WHITE, 8, 0.125)
		# Giằng ngang & chéo dưới gầm nhà sàn (cấu trúc thật vững chắc)
		for z: float in [-3.8, 3.2]:
			KT._tru_noi(st_go, Vector3(-2.85, 1.15, z), Vector3(2.85, 1.15, z), 0.06, 0.06, Color.WHITE, 6)
			KT._tru_noi(st_go, Vector3(-2.85, 0.45, z), Vector3(0.0, 1.95, z), 0.048, 0.048, Color.WHITE, 6)
			KT._tru_noi(st_go, Vector3(2.85, 0.45, z), Vector3(0.0, 1.95, z), 0.048, 0.048, Color.WHITE, 6)
		# Đống củi khô chất dưới gầm nhà sàn
		for ci in 5:
			KT._tru_noi(st_go, Vector3(-2.4, 0.14 + (ci % 2) * 0.14, -1.8 + ci * 0.18), Vector3(-1.3, 0.14 + (ci % 2) * 0.14, -1.8 + ci * 0.18), 0.07, 0.065, Color.WHITE, 6)
		# Sàn gỗ + vách ván + hàng hiên có con tiện lan can gỗ
		KT.hop(st_go, Vector3(0, 2.12, 0.5), Vector3(6.6, 0.20, 9.6), Color.WHITE)
		KT.hop(st_go, Vector3(0, 3.45, -0.5), Vector3(5.9, 2.55, 7.1), Color.WHITE)
		for sx: float in [-3.05, 3.05]:
			KT._tru_noi(st_go, Vector3(sx, 2.88, 3.1), Vector3(sx, 2.88, 5.1), 0.05, 0.05, Color.WHITE, 7)
			for bz in range(0, 5):
				KT.tru(st_go, Vector3(sx, 2.20, 3.3 + bz * 0.42), 0.68, 0.032, Color.WHITE, 6)
		for seg: Array in [[-3.05, -0.75], [0.75, 3.05]]:
			KT._tru_noi(st_go, Vector3(seg[0], 2.88, 5.10), Vector3(seg[1], 2.88, 5.10), 0.05, 0.05, Color.WHITE, 7)
			for bi in 5:
				var bx := lerpf(float(seg[0]) + 0.2, float(seg[1]) - 0.2, float(bi) / 4.0)
				KT.tru(st_go, Vector3(bx, 2.20, 5.10), 0.68, 0.032, Color.WHITE, 6)
		for x: float in [-2.85, 2.85]:
			KT.tru(st_go, Vector3(x, 2.18, 4.9), 2.45, 0.095, Color.WHITE, 8)
		# Cửa chính & cửa sổ khung nổi
		KT.hop(st_go, Vector3(0, 3.15, 3.09), Vector3(1.4, 1.95, 0.10), Color.WHITE)
		for sx: float in [-1.85, 1.85]:
			KT.hop(st_go, Vector3(sx, 3.55, 3.09), Vector3(0.98, 1.08, 0.10), Color.WHITE)
		for s: float in [-1.0, 1.0]:
			for zz: float in [-2.2, 0.8]:
				KT.hop(st_go, Vector3(s * 2.99, 3.55, zz), Vector3(0.10, 1.08, 1.08), Color.WHITE)
		# Cầu thang gỗ tay vịn đi lên sàn
		for i in 7:
			KT.hop(st_go, Vector3(0, 0.26 + i * 0.29, 5.25 + (6 - i) * 0.26), Vector3(1.12, 0.07, 0.28), Color.WHITE)
		for sx: float in [-0.58, 0.58]:
			KT._tru_noi(st_go, Vector3(sx, 0.65, 6.95), Vector3(sx, 2.88, 5.10), 0.042, 0.042, Color.WHITE, 7)
		st_go.commit(mesh)
		mesh.surface_set_material(1, mat_go_nha())

		# Mái ngói đất nung Khmer 2 mái dốc sâu vươn rộng che mưa nắng
		var st_mai := _st()
		KT.mai(st_mai, Vector3(0, 4.65, 0.4), 11.2, 8.2, 2.75, Color.WHITE, Color(0.86, 0.68, 0.28), false, Color(0.85, 0.66, 0.24))
		st_mai.commit(mesh)
		mesh.surface_set_material(2, mat_ngoi_khmer())

		# Chiếc võng vải treo võng dưới gầm sàn (chất đời sống An Giang!)
		var st_vong := _st()
		var VONG := Color(0.14, 0.44, 0.34)
		for k_v in 8:
			var u0 := float(k_v) / 8.0
			var u1 := float(k_v + 1) / 8.0
			var z0 := lerpf(-0.3, 3.1, u0)
			var z1 := lerpf(-0.3, 3.1, u1)
			var y0 := 1.48 - 0.58 * sin(u0 * PI)
			var y1 := 1.48 - 0.58 * sin(u1 * PI)
			var w0 := 0.08 + 0.34 * sin(u0 * PI)
			var w1 := 0.08 + 0.34 * sin(u1 * PI)
			KT._quad(st_vong, Vector3(1.2 - w0, y0, z0), Vector3(1.2 + w0, y0, z0), Vector3(1.2 + w1, y1, z1), Vector3(1.2 - w1, y1, z1), VONG, Vector3.UP)
			KT._quad(st_vong, Vector3(1.2 - w0, y0 - 0.02, z0), Vector3(1.2 - w1, y1 - 0.02, z1), Vector3(1.2 + w1, y1 - 0.02, z1), Vector3(1.2 + w0, y0 - 0.02, z0), VONG.darkened(0.35), Vector3.DOWN)
		st_vong.commit(mesh)
		mesh.surface_set_material(3, KT.vat_lieu_bat_rap())
		return mesh

	elif k == 1 or k == 2:
		# KIỂU 1 & 2: Nhà cấp 4 Nam Bộ (tôn xanh thật / tôn đỏ gạch thật + mái hiên + chái bếp + cửa gỗ + hoa giấy rủ!)
		var mau_tuong := TUONG_NGOC if k == 1 else TUONG_VANG
		var st_bt := _st()
		KT.hop(st_bt, Vector3(0, 0.02, 0.5), Vector3(7.1, 0.72, 10.9), Color.WHITE)
		KT.hop(st_bt, Vector3(0, 0.14, 6.15), Vector3(3.4, 0.34, 0.85), Color.WHITE)
		# Lu nước lớn đặt cạnh hiên & hông nhà
		KT.tru(st_bt, Vector3(2.58, 0.38, 4.45), 0.94, 0.42, Color.WHITE, 12, 0.34)
		KT.tru(st_bt, Vector3(-3.72, -0.08, 0.8), 0.90, 0.40, Color.WHITE, 12, 0.33)
		st_bt.commit(mesh)
		mesh.surface_set_material(0, mat_be_tong())

		# Tường vữa nhiệt đới + chân tường ốp sẫm + cột hiên tròn trắng có đế & đầu cột
		var st_tuong := _st()
		KT.hop(st_tuong, Vector3(0, 0.92, -0.7), Vector3(6.28, 1.05, 7.68), DADO_XAM)
		KT.hop(st_tuong, Vector3(0, 2.58, -0.7), Vector3(6.22, 2.28, 7.62), mau_tuong)
		# Hồi mái tam giác mặt trước & sau
		for sz_g: float in [-1.0, 1.0]:
			var zg := -0.7 + sz_g * 3.82
			KT._tri(st_tuong, Vector3(-3.1, 3.68, zg), Vector3(3.1, 3.68, zg), Vector3(0, 5.38, zg), mau_tuong.darkened(0.06), Vector3(0, 0, sz_g))
		for x: float in [-2.95, -1.1, 1.1, 2.95]:
			KT.hop(st_tuong, Vector3(x, 0.54, 5.45), Vector3(0.36, 0.36, 0.36), KT.TRANG.darkened(0.08))
			KT.tru(st_tuong, Vector3(x, 0.68, 5.45), 2.55, 0.115, KT.TRANG, 10, 0.105)
			KT.hop(st_tuong, Vector3(x, 3.25, 5.45), Vector3(0.32, 0.16, 0.32), KT.TRANG)
		st_tuong.commit(mesh)
		mesh.surface_set_material(1, vl())

		# Cửa gỗ 4 cánh lá sách có ô lam gió trên + cửa sổ khung nổi & đà xà gồ gỗ nhô dưới mái
		var st_go := _st()
		KT.hop(st_go, Vector3(0, 1.65, 3.15), Vector3(2.25, 2.35, 0.10), Color.WHITE)
		KT.hop(st_go, Vector3(0, 2.86, 3.20), Vector3(2.48, 0.10, 0.22), Color.WHITE)
		# Các thanh đố cửa dọc & lam gió phía trên cửa chính (tạo chiều sâu thật cận cảnh!)
		for dx_c: float in [-1.10, -0.54, 0.0, 0.54, 1.10]:
			KT.hop(st_go, Vector3(dx_c, 1.65, 3.21), Vector3(0.07, 2.35, 0.06), Color.WHITE)
		for dy_c: float in [0.95, 1.65, 2.35, 2.75]:
			KT.hop(st_go, Vector3(0.0, dy_c, 3.21), Vector3(2.25, 0.07, 0.06), Color.WHITE)
		for sx: float in [-2.05, 2.05]:
			KT.hop(st_go, Vector3(sx, 1.98, 3.15), Vector3(1.08, 1.28, 0.10), Color.WHITE)
			KT.hop(st_go, Vector3(sx, 2.66, 3.22), Vector3(1.26, 0.08, 0.22), Color.WHITE)
			KT.hop(st_go, Vector3(sx, 1.32, 3.22), Vector3(1.24, 0.08, 0.18), Color.WHITE)
		# Cửa sổ mặt sau (phá tường hồi trống!) + đà xà gồ nhô dưới mái 2 đầu hồi
		KT.hop(st_go, Vector3(0, 1.98, -4.55), Vector3(1.55, 1.18, 0.10), Color.WHITE)
		KT.hop(st_go, Vector3(0, 2.62, -4.60), Vector3(1.92, 0.09, 0.28), Color.WHITE)
		KT.hop(st_go, Vector3(0, 3.65, -4.55), Vector3(6.40, 0.16, 0.16), Color.WHITE)
		for px_g: float in [-2.6, -1.3, 0.0, 1.3, 2.6]:
			var py_g := 3.65 + (1.0 - absf(px_g) / 3.7) * 1.75
			KT._tru_noi(st_go, Vector3(px_g, py_g, -5.18), Vector3(px_g, py_g, 3.92), 0.055, 0.055, Color.WHITE, 6)
		for s: float in [-1.0, 1.0]:
			for zz: float in [-2.5, 0.6]:
				KT.hop(st_go, Vector3(s * 3.15, 1.98, zz), Vector3(0.10, 1.18, 1.18), Color.WHITE)
				KT.hop(st_go, Vector3(s * 3.24, 1.38, zz), Vector3(0.18, 0.08, 1.34), Color.WHITE)
				KT.hop(st_go, Vector3(s * 3.24, 2.58, zz), Vector3(0.18, 0.08, 1.34), Color.WHITE)
			for zb: float in [-3.1, -0.9, 1.3]:
				KT._tru_noi(st_go, Vector3(s * 3.12, 2.38, zb), Vector3(s * 4.05, 2.74, zb), 0.032, 0.028, Color.WHITE, 6)
		# Băng ghế gỗ trước hiên + khung giàn leo hoa giấy bằng tre/gỗ
		KT.hop(st_go, Vector3(-2.1, 0.86, 4.3), Vector3(1.55, 0.08, 0.48), Color.WHITE)
		for lx: float in [-2.75, -1.45]:
			KT.tru(st_go, Vector3(lx, 0.36, 4.3), 0.50, 0.038, Color.WHITE, 6)
		if k == 2:
			# Cột gỗ chống chái bếp hông nhà kiểu 2
			for zz: float in [-3.4, -0.6, 2.2]:
				KT.tru(st_go, Vector3(4.95, -0.15, zz), 2.35, 0.08, Color.WHITE, 7)
		st_go.commit(mesh)
		mesh.surface_set_material(2, mat_go_nha())

		# Mái tôn sóng thật PBR (mái chính + mái hiên trước + mái hông che cửa sổ / chái bếp)
		var st_ton := _st()
		KT.mai(st_ton, Vector3(0, 3.68, -0.65), 9.1, 7.6, 1.82, Color.WHITE, Color.WHITE, false, Color.WHITE)
		var b_hien := Basis(Vector3.RIGHT, deg_to_rad(14.5))
		KT.hop(st_ton, Vector3(0, 3.30, 4.72), Vector3(7.6, 0.09, 3.25), Color.WHITE, b_hien)
		for s: float in [-1.0, 1.0]:
			if k == 2 and s > 0.0:
				var b_bep := Basis(Vector3.FORWARD, deg_to_rad(-19.0))
				KT.hop(st_ton, Vector3(4.15, 2.66, -0.6), Vector3(2.35, 0.08, 6.4), Color.WHITE, b_bep)
			else:
				var b_hong := Basis(Vector3.FORWARD, -s * deg_to_rad(18.0))
				KT.hop(st_ton, Vector3(s * 3.64, 2.86, -0.9), Vector3(1.18, 0.07, 5.5), Color.WHITE, b_hong)
		st_ton.commit(mesh)
		mesh.surface_set_material(3, mat_ton_xanh() if k == 1 else mat_ton_do())

		# Dây hoa giấy miền Tây rủ mềm xuống dưới mép diềm hiên & dọc cột (tím đậm ở nhà tôn xanh, cam gạch dịu ở nhà tôn đỏ)
		var st_hoa := _st()
		var col_hoa := Color(0.66, 0.11, 0.34) if k == 1 else Color(0.74, 0.25, 0.12)
		_them_cum_hoa_giay(st_hoa, Vector3(2.92, 2.75, 5.75), col_hoa, 301 + k * 37)
		_them_cum_hoa_giay(st_hoa, Vector3(-2.92, 2.68, 5.65), col_hoa.darkened(0.08), 409 + k * 53)
		st_hoa.commit(mesh)
		mesh.surface_set_material(4, _mat_hoa_giay(k == 1))
		return mesh

	else:
		# KIỂU 3: Nhà mái lá dừa nước / tranh rạ nông thôn miền Tây (ThatchedRoof001A PBR thật!) + vách gỗ tre + mái chái
		var st_bt := _st()
		KT.hop(st_bt, Vector3(0, 0.02, 0.0), Vector3(6.4, 0.56, 8.8), Color.WHITE)
		KT.tru(st_bt, Vector3(2.4, 0.25, 3.5), 0.88, 0.38, Color.WHITE, 10, 0.31)
		st_bt.commit(mesh)
		mesh.surface_set_material(0, mat_be_tong())

		var st_go := _st()
		KT.hop(st_go, Vector3(0, 1.72, -0.45), Vector3(5.6, 2.85, 6.7), Color.WHITE)
		KT.hop(st_go, Vector3(0, 1.48, 2.94), Vector3(1.55, 2.15, 0.10), Color.WHITE)
		for s: float in [-1.0, 1.0]:
			KT.hop(st_go, Vector3(s * 2.84, 1.85, -0.5), Vector3(0.09, 1.05, 1.15), Color.WHITE)
		KT.hop(st_go, Vector3(-1.6, 0.65, 3.45), Vector3(1.4, 0.08, 0.45), Color.WHITE)
		st_go.commit(mesh)
		mesh.surface_set_material(1, mat_go_nha())

		var st_tre := _st()
		for x: float in [-2.8, 0.0, 2.8]:
			KT.tru(st_tre, Vector3(x, 0.22, 4.15), 2.65, 0.085, Color.WHITE, 7)
		for zz: float in [-3.1, -0.4, 2.3]:
			KT.tru(st_tre, Vector3(4.95, -0.1, zz), 2.25, 0.07, Color.WHITE, 7)
		# Thanh tre nẹp nóc mái lá
		KT._tru_noi(st_tre, Vector3(0, 5.18, -4.8), Vector3(0, 5.18, 5.2), 0.07, 0.07, Color.WHITE, 7)
		st_tre.commit(mesh)
		mesh.surface_set_material(2, mat_tre())

		# Mái lá dừa nước / tranh rạ dày vươn rộng + chái hông lá dừa
		var st_la := _st()
		KT.mai(st_la, Vector3(0, 3.05, 0.2), 10.0, 7.6, 2.12, Color.WHITE, Color.WHITE, false, Color.WHITE)
		var b_chai := Basis(Vector3.FORWARD, deg_to_rad(-19.0))
		KT.hop(st_la, Vector3(3.95, 2.56, -0.4), Vector3(2.45, 0.14, 6.8), Color.WHITE, b_chai)
		st_la.commit(mesh)
		mesh.surface_set_material(3, mat_mai_la())
		return mesh


## Lán nghỉ bò đua lễ hội Sene Dolta (khung tre thật + mái lá dừa nước PBR + máng nước gỗ — đặc trưng 100% Đua Bò Bảy Núi!).
static func lan_bo_le_hoi() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st_tre := _st()
	var xs := [-3.6, 0.0, 3.6]
	var zs := [-2.3, 2.3]
	for x: float in xs:
		for z: float in zs:
			var h := 2.85 if z > 0.0 else 2.40
			KT._tru_noi(st_tre, Vector3(x, -0.35, z), Vector3(x + 0.06 * signf(x), h, z), 0.075, 0.060, Color.WHITE, 7)
	# Xà ngang & thanh buộc bò phía trước
	for z: float in zs:
		var h := 2.82 if z > 0.0 else 2.38
		KT._tru_noi(st_tre, Vector3(-3.8, h, z), Vector3(3.8, h, z), 0.055, 0.055, Color.WHITE, 7)
	KT._tru_noi(st_tre, Vector3(-3.7, 1.12, 2.28), Vector3(3.7, 1.12, 2.28), 0.048, 0.048, Color.WHITE, 7)
	for x: float in xs:
		KT._tru_noi(st_tre, Vector3(x, 2.38, -2.35), Vector3(x, 2.84, 2.35), 0.050, 0.050, Color.WHITE, 6)
	st_tre.commit(mesh)
	mesh.surface_set_material(0, mat_tre())

	var st_la := _st()
	var b_m := Basis(Vector3.RIGHT, deg_to_rad(-8.5))
	KT.hop(st_la, Vector3(0, 2.68, 0.0), Vector3(8.3, 0.16, 5.7), Color.WHITE, b_m)
	st_la.commit(mesh)
	mesh.surface_set_material(1, mat_mai_la())

	var st_go := _st()
	# Máng nước gỗ cho bò uống đặt dưới mái lán
	KT.hop(st_go, Vector3(-1.4, 0.45, -1.1), Vector3(1.85, 0.42, 0.62), Color.WHITE)
	KT.hop(st_go, Vector3(1.8, 0.35, -1.2), Vector3(1.4, 0.25, 0.55), Color.WHITE)
	st_go.commit(mesh)
	mesh.surface_set_material(2, mat_go_nha())
	return mesh


## Tạo khối tròn xoay (lathe) bóng mượt thật với pháp tuyến đỉnh liên tục (KHÔNG bị gãy mặt phẳng như KT.tru!)
static func _lathe_muot(st: SurfaceTool, base: Vector3, prof: Array, col: Color, segs := 20, rot := Basis.IDENTITY, cap_top := false) -> void:
	var n_r := prof.size()
	if n_r < 2:
		return
	var ny_arr := PackedFloat32Array()
	ny_arr.resize(n_r)
	for r_i in n_r:
		var p_prev: Vector2 = prof[maxi(r_i - 1, 0)]
		var p_next: Vector2 = prof[mini(r_i + 1, n_r - 1)]
		var dr := p_next.x - p_prev.x
		var dy := p_next.y - p_prev.y
		var ln := maxf(sqrt(dr * dr + dy * dy), 0.001)
		ny_arr[r_i] = -dr / ln
	for r_i in n_r - 1:
		var r0: float = prof[r_i].x
		var y0: float = prof[r_i].y
		var r1: float = prof[r_i + 1].x
		var y1: float = prof[r_i + 1].y
		var ny0 := ny_arr[r_i]
		var ny1 := ny_arr[r_i + 1]
		var nr0 := sqrt(maxf(1.0 - ny0 * ny0, 0.01))
		var nr1 := sqrt(maxf(1.0 - ny1 * ny1, 0.01))
		for s_i in segs:
			var a0 := TAU * float(s_i) / float(segs)
			var a1 := TAU * float(s_i + 1) / float(segs)
			var c0 := cos(a0); var s0 := sin(a0)
			var c1 := cos(a1); var s1 := sin(a1)
			var p00 := base + rot * Vector3(c0 * r0, y0, s0 * r0)
			var p10 := base + rot * Vector3(c1 * r0, y0, s1 * r0)
			var p11 := base + rot * Vector3(c1 * r1, y1, s1 * r1)
			var p01 := base + rot * Vector3(c0 * r1, y1, s0 * r1)
			var n00 := (rot * Vector3(c0 * nr0, ny0, s0 * nr0)).normalized()
			var n10 := (rot * Vector3(c1 * nr0, ny0, s1 * nr0)).normalized()
			var n11 := (rot * Vector3(c1 * nr1, ny1, s1 * nr1)).normalized()
			var n01 := (rot * Vector3(c0 * nr1, ny1, s0 * nr1)).normalized()
			st.set_color(col)
			st.set_normal(n00); st.add_vertex(p00)
			st.set_normal(n10); st.add_vertex(p10)
			st.set_normal(n11); st.add_vertex(p11)
			st.set_normal(n00); st.add_vertex(p00)
			st.set_normal(n11); st.add_vertex(p11)
			st.set_normal(n01); st.add_vertex(p01)
	if cap_top and prof[n_r - 1].x > 0.002:
		var rt: float = prof[n_r - 1].x
		var yt: float = prof[n_r - 1].y
		var nt := (rot * Vector3.UP).normalized()
		var ct := base + rot * Vector3(0.0, yt, 0.0)
		st.set_color(col); st.set_normal(nt)
		for s_i in segs:
			var a0 := TAU * float(s_i) / float(segs)
			var a1 := TAU * float(s_i + 1) / float(segs)
			st.add_vertex(ct)
			st.add_vertex(base + rot * Vector3(cos(a1) * rt, yt, sin(a1) * rt))
			st.add_vertex(base + rot * Vector3(cos(a0) * rt, yt, sin(a0) * rt))


## Nhiễu hữu cơ mượt đa tần số (trả về -1..+1) cho mặt đất, mái lá võng, tường ván & lu gốm thủ công!
static func _organ_noise(x: float, y: float, z: float) -> float:
	var a := sin(x * 1.37 + z * 1.91 + y * 0.83) * 0.45
	var b := cos(x * 3.11 - z * 2.43 + y * 1.71) * 0.32
	var c := sin(x * 6.23 + z * 5.77 - y * 3.19) * 0.23
	return a + b + c


## Thêm 1 tứ giác mượt với pháp tuyến & màu từng đỉnh (tạo mái lá võng, nền nứt gồ ghề, mái tôn sóng thật!)
static func _smooth_quad(st: SurfaceTool, p00: Vector3, p10: Vector3, p11: Vector3, p01: Vector3, n00: Vector3, n10: Vector3, n11: Vector3, n01: Vector3, c00: Color, c10: Color, c11: Color, c01: Color) -> void:
	st.set_color(c00); st.set_normal(n00); st.add_vertex(p00)
	st.set_color(c10); st.set_normal(n10); st.add_vertex(p10)
	st.set_color(c11); st.set_normal(n11); st.add_vertex(p11)
	st.set_color(c00); st.set_normal(n00); st.add_vertex(p00)
	st.set_color(c11); st.set_normal(n11); st.add_vertex(p11)
	st.set_color(c01); st.set_normal(n01); st.add_vertex(p01)


## Thân cột gỗ tràm cong mộc / thanh tre già có mắt đốt với pháp tuyến đỉnh mượt (0 gãy cạnh bát giác, 0 thẳng tắp nhân tạo!)
static func _than_huu_co(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, col: Color, segs := 9, rings := 6, bow := 0.045, knot := 0.0, seed_val := 0.0) -> void:
	var diff := b - a
	var ln := diff.length()
	if ln < 0.005:
		return
	var ax := diff / ln
	var ref := Vector3.UP if absf(ax.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	var u_ax := ref.cross(ax).normalized()
	var v_ax := ax.cross(u_ax).normalized()
	var bow_dir := (u_ax * cos(seed_val * 2.31) + v_ax * sin(seed_val * 2.31)).normalized()
	var bow2_dir := (u_ax * cos(seed_val * 4.17 + 1.4) + v_ax * sin(seed_val * 4.17 + 1.4)).normalized()
	var n_nodes := maxf(roundf(ln / 0.42), 2.0)

	var grid_p: Array = []
	var grid_n: Array = []
	var grid_c: Array = []
	for ri in rings + 1:
		var t := float(ri) / float(rings)
		var sag_mid := sin(t * PI)
		var sag_s := sin(t * TAU)
		var c_pos := a.lerp(b, t) + bow_dir * (sag_mid * bow) + bow2_dir * (sag_s * bow * 0.32)
		var base_r := lerpf(r0, r1, t)
		if knot > 0.0005:
			# Thân tre già mượt cong tự nhiên (không bị khía sâu răng cưa kiểu sâu róm!)
			base_r *= 1.0 + 0.025 * sin(t * 4.5 + seed_val)
		else:
			base_r *= 1.0 + 0.055 * sin(t * 6.5 + seed_val)
		var row_p: Array[Vector3] = []
		var row_n: Array[Vector3] = []
		var row_c: Array[Color] = []
		var tone := lerpf(0.84, 1.04, clampf(t * 1.4, 0.0, 1.0)) * (0.93 + 0.07 * sin(t * 5.2 + seed_val))
		var vcol := Color(col.r * tone, col.g * tone, col.b * tone, col.a)
		for si in segs + 1:
			var ang := TAU * float(si % segs) / float(segs)
			var cs := cos(ang); var sn := sin(ang)
			var wobble_k := 0.030 if knot > 0.0005 else 0.075
			var rad_mod := 1.0 + wobble_k * sin(ang * 3.0 + seed_val + t * 2.2) + wobble_k * 0.6 * cos(ang * 5.0 - seed_val * 1.7)
			var rr := base_r * rad_mod
			var radial := u_ax * cs + v_ax * sn
			row_p.append(c_pos + radial * rr)
			row_n.append(radial.normalized())
			row_c.append(vcol)
		grid_p.append(row_p)
		grid_n.append(row_n)
		grid_c.append(row_c)

	for ri in rings:
		for si in segs:
			_smooth_quad(
				st,
				grid_p[ri][si], grid_p[ri][si + 1], grid_p[ri + 1][si + 1], grid_p[ri + 1][si],
				grid_n[ri][si], grid_n[ri][si + 1], grid_n[ri + 1][si + 1], grid_n[ri + 1][si],
				grid_c[ri][si], grid_c[ri][si + 1], grid_c[ri + 1][si + 1], grid_c[ri + 1][si]
			)


## Dây mây / dây cao su đen quấn chéo chặt khớp cột tràm – gióng tre (dày rõ, đặc trưng thủ công Miền Tây!)
static func _day_buoc_khop(st_ct: SurfaceTool, p: Vector3, rad: float, seed_val: float) -> void:
	var col := Color(0.08, 0.065, 0.05, 0.0)
	var tilts := PackedFloat32Array([0.46, -0.46, 0.06])
	for wi in 3:
		var tilt := tilts[wi]
		var b := Basis.from_euler(Vector3(tilt, seed_val * 0.7 + float(wi) * 1.1, tilt * 0.65))
		for s_i in 8:
			var a0 := float(s_i) / 8.0 * TAU
			var a1 := float(s_i + 1) / 8.0 * TAU
			var p0 := p + b * Vector3(cos(a0) * rad, sin(a0 * 2.0) * 0.014, sin(a0) * rad)
			var p1 := p + b * Vector3(cos(a1) * rad, sin(a1 * 2.0) * 0.014, sin(a1) * rad)
			KT._tru_noi(st_ct, p0, p1, 0.017, 0.017, col, 4)


## Tán lá dây leo phẳng cong hữu cơ 2 cánh (lá mướp / lá hoa giấy — thay thế hoàn toàn khối bầu nhựa!)
static func _la_day_leo(st: SurfaceTool, pos: Vector3, size: float, col: Color, rot: Basis) -> void:
	var p_base := pos + rot * Vector3(0.0, 0.0, -size * 0.45)
	var p_mid := pos + rot * Vector3(0.0, size * 0.09, 0.0)
	var p_tip := pos + rot * Vector3(0.0, -size * 0.08, size * 0.65)
	var p_l := pos + rot * Vector3(-size * 0.46, -size * 0.04, size * 0.04)
	var p_r := pos + rot * Vector3(size * 0.46, -size * 0.04, size * 0.04)
	var n_up := (rot * Vector3.UP).normalized()
	st.set_color(col); st.set_normal(n_up)
	st.add_vertex(p_base); st.add_vertex(p_l); st.add_vertex(p_mid)
	st.add_vertex(p_mid); st.add_vertex(p_l); st.add_vertex(p_tip)
	st.add_vertex(p_base); st.add_vertex(p_mid); st.add_vertex(p_r)
	st.add_vertex(p_mid); st.add_vertex(p_tip); st.add_vertex(p_r)


## Khối tròn xoay hữu cơ nặn tay (lu nước, nồi đất, ông táo, bao cám, cây rơm -> có gợn lồi lõm nhẹ, 0 đều tăm tắp máy tiện!)
static func _lathe_huu_co(st: SurfaceTool, base: Vector3, prof: Array, col: Color, segs := 20, rot := Basis.IDENTITY, cap_top := false, wobble_amp := 0.014, seed_val := 0.0) -> void:
	var n_r := prof.size()
	if n_r < 2:
		return
	var pts: Array = []
	var cols: Array = []
	for r_i in n_r:
		var r_base: float = prof[r_i].x
		var y_base: float = prof[r_i].y
		var row: Array[Vector3] = []
		var crow: Array[Color] = []
		for s_i in segs + 1:
			var a := TAU * float(s_i % segs) / float(segs)
			var w := wobble_amp * (sin(a * 2.0 + y_base * 4.5 + seed_val) * 0.60 + cos(a * 3.0 - y_base * 3.1 + seed_val * 1.7) * 0.40)
			var rr := maxf(r_base + w * minf(r_base * 3.0 + 0.15, 1.0), 0.004)
			var yy := y_base + wobble_amp * 0.35 * sin(a * 2.0 - seed_val) * (1.0 if r_i > 0 else 0.0)
			row.append(base + rot * Vector3(cos(a) * rr, yy, sin(a) * rr))
			var t_col := 0.88 + 0.16 * clampf(float(r_i) / float(n_r - 1), 0.0, 1.0) + 0.06 * sin(a * 3.0 + seed_val)
			crow.append(Color(col.r * t_col, col.g * t_col, col.b * t_col, col.a))
		pts.append(row)
		cols.append(crow)

	var nrms: Array = []
	for r_i in n_r:
		var nrow: Array[Vector3] = []
		var r_prev := maxi(r_i - 1, 0)
		var r_next := mini(r_i + 1, n_r - 1)
		for s_i in segs + 1:
			var s_prev := (s_i - 1 + segs) % segs
			var s_next := (s_i + 1) % segs
			var t_ang: Vector3 = pts[r_i][s_next] - pts[r_i][s_prev]
			var t_up: Vector3 = pts[r_next][s_i] - pts[r_prev][s_i]
			var n := t_up.cross(t_ang)
			if n.length_squared() < 1e-8:
				n = (rot * Vector3(cos(TAU * float(s_i) / float(segs)), 0.0, sin(TAU * float(s_i) / float(segs)))).normalized()
			else:
				n = n.normalized()
			nrow.append(n)
		nrms.append(nrow)

	for r_i in n_r - 1:
		for s_i in segs:
			_smooth_quad(
				st,
				pts[r_i][s_i], pts[r_i][s_i + 1], pts[r_i + 1][s_i + 1], pts[r_i + 1][s_i],
				nrms[r_i][s_i], nrms[r_i][s_i + 1], nrms[r_i + 1][s_i + 1], nrms[r_i + 1][s_i],
				cols[r_i][s_i], cols[r_i][s_i + 1], cols[r_i + 1][s_i + 1], cols[r_i + 1][s_i]
			)
	if cap_top and prof[n_r - 1].x > 0.002:
		var nt := (rot * Vector3.UP).normalized()
		var ct := base + rot * Vector3(0.0, prof[n_r - 1].y, 0.0)
		st.set_color(col); st.set_normal(nt)
		for s_i in segs:
			st.add_vertex(ct)
			st.add_vertex(pts[n_r - 1][s_i + 1])
			st.add_vertex(pts[n_r - 1][s_i])


## Tấm ván gỗ xẻ thô có độ cong vênh nhẹ 2 đốt (thay thế khối hộp KT.hop vuông sắc!)
static func _van_go_tho(st: SurfaceTool, center: Vector3, size: Vector3, col: Color, rot := Basis.IDENTITY, warp := 0.018, seed_val := 0.0) -> void:
	var segs := 3
	for k in segs:
		var f0 := float(k) / float(segs) - 0.5
		var f1 := float(k + 1) / float(segs) - 0.5
		var fm := (f0 + f1) * 0.5
		var arch := sin((fm + 0.5) * PI) * warp
		var twist := fm * warp * 2.2 * sin(seed_val * 1.9)
		var sub_rot := rot * Basis.from_euler(Vector3(twist * 0.5, 0.0, twist))
		var tone := 0.90 + 0.14 * sin(seed_val + float(k) * 1.7)
		var sc := Color(col.r * tone, col.g * tone, col.b * tone, col.a)
		if size.x >= size.y and size.x >= size.z:
			var sub_sz := Vector3(size.x / float(segs) + 0.006, size.y * (0.94 + 0.10 * sin(seed_val + k)), size.z * (0.95 + 0.08 * cos(seed_val + k)))
			KT.hop(st, center + rot * Vector3(fm * size.x, arch, arch * 0.4), sub_sz, sc, sub_rot)
		elif size.y >= size.z:
			var sub_sz := Vector3(size.x * (0.94 + 0.10 * sin(seed_val + k)), size.y / float(segs) + 0.006, size.z * (0.94 + 0.10 * cos(seed_val + k)))
			KT.hop(st, center + rot * Vector3(arch * 0.5, fm * size.y, arch), sub_sz, sc, sub_rot)
		else:
			var sub_sz := Vector3(size.x * (0.94 + 0.10 * sin(seed_val + k)), size.y * (0.94 + 0.10 * cos(seed_val + k)), size.z / float(segs) + 0.006)
			KT.hop(st, center + rot * Vector3(arch * 0.4, arch, fm * size.z), sub_sz, sc, sub_rot)


## Nền xi măng cũ gồ ghề có mép sứt mẻ lượn sóng & chân vát bùn chìm êm xuống mặt sân (0 cạnh hộp vuông 90 độ!)
static func _tao_nen_go_ghe(st: SurfaceTool, cx: float, cz: float, sx: float, sz: float, nx: int, nz: int, top_y: float, bot_y: float, co_ranh_sau: bool, seed_val: float) -> void:
	var hx := sx * 0.5
	var hz := sz * 0.5
	var pts: Array = []
	var nrms: Array = []
	var cols: Array = []
	for iz in nz + 1:
		var vz := float(iz) / float(nz)
		var row_p: Array[Vector3] = []
		var row_c: Array[Color] = []
		for ix in nx + 1:
			var ux := float(ix) / float(nx)
			var lx := cx + lerpf(-hx, hx, ux)
			var lz := cz + lerpf(-hz, hz, vz)
			var edge_x := minf(ux, 1.0 - ux)
			var edge_z := minf(vz, 1.0 - vz)
			var edge_d := minf(edge_x, edge_z)
			# Mép nền lượn sóng sứt mẻ tự nhiên (không thẳng băng như đổ khuôn CNC!)
			if edge_x < 0.001:
				lx += _organ_noise(lz * 0.9, seed_val, 1.3) * 0.11
			if edge_z < 0.001:
				lz += _organ_noise(lx * 0.9, seed_val + 2.1, 0.7) * 0.11
			var relief := _organ_noise(lx * 0.65, seed_val, lz * 0.65) * 0.028 + _organ_noise(lx * 1.9, seed_val + 4.0, lz * 1.9) * 0.011
			var py := top_y + relief
			# Rãnh thoát nước tiểu/rửa chuồng lõm dọc lưng chuồng
			if co_ranh_sau:
				var gutter := exp(-pow((lz - (cz - hz + 0.62)) / 0.36, 2.0))
				py -= gutter * 0.048
			# Mép ngoài vát xuống mượt thành dải bùn/xi măng vỡ thay vì góc vuông sắc!
			var rim_k := smoothstep(0.0, 0.14, edge_d)
			py = lerpf(top_y - 0.065 + relief * 0.5, py, rim_k)
			row_p.append(Vector3(lx, py, lz))
			var shade := lerpf(0.76, 1.04, rim_k) * (0.90 + 0.12 * _organ_noise(lx * 0.5, 3.1, lz * 0.5))
			row_c.append(Color(shade, shade * 0.97, shade * 0.93, 1.0))
		pts.append(row_p)
		cols.append(row_c)

	for iz in nz + 1:
		var nrow: Array[Vector3] = []
		var iz0 := maxi(iz - 1, 0); var iz1 := mini(iz + 1, nz)
		for ix in nx + 1:
			var ix0 := maxi(ix - 1, 0); var ix1 := mini(ix + 1, nx)
			var dx: Vector3 = pts[iz][ix1] - pts[iz][ix0]
			var dz: Vector3 = pts[iz1][ix] - pts[iz0][ix]
			var n := dz.cross(dx)
			nrow.append(n.normalized() if n.length_squared() > 1e-8 else Vector3.UP)
		nrms.append(nrow)

	for iz in nz:
		for ix in nx:
			_smooth_quad(
				st,
				pts[iz][ix], pts[iz][ix + 1], pts[iz + 1][ix + 1], pts[iz + 1][ix],
				nrms[iz][ix], nrms[iz][ix + 1], nrms[iz + 1][ix + 1], nrms[iz + 1][ix],
				cols[iz][ix], cols[iz][ix + 1], cols[iz + 1][ix + 1], cols[iz + 1][ix]
			)

	# Chân vát nghiêng rộng ra 0.24 m ăn sâu xuống dưới sân đất -> xóa sạch mép gờ cứng!
	var rim_pts: Array[Vector3] = []
	for ix in nx + 1: rim_pts.append(pts[0][ix])
	for iz in range(1, nz + 1): rim_pts.append(pts[iz][nx])
	for ix in range(nx - 1, -1, -1): rim_pts.append(pts[nz][ix])
	for iz in range(nz - 1, 0, -1): rim_pts.append(pts[iz][0])
	var rn := rim_pts.size()
	var c_rim_top := Color(0.76, 0.72, 0.65, 1.0)
	var c_rim_bot := Color(0.56, 0.48, 0.38, 1.0)
	for i in rn:
		var p0 := rim_pts[i]
		var p1 := rim_pts[(i + 1) % rn]
		var out0 := Vector3(p0.x - cx, 0.0, p0.z - cz).normalized()
		var out1 := Vector3(p1.x - cx, 0.0, p1.z - cz).normalized()
		var b0 := Vector3(p0.x + out0.x * 0.28, bot_y, p0.z + out0.z * 0.28)
		var b1 := Vector3(p1.x + out1.x * 0.28, bot_y, p1.z + out1.z * 0.28)
		var n0 := (out0 + Vector3(0.0, 0.42, 0.0)).normalized()
		var n1 := (out1 + Vector3(0.0, 0.42, 0.0)).normalized()
		_smooth_quad(st, p0, b0, b1, p1, n0, n0, n1, n1, c_rim_top, c_rim_bot, c_rim_bot, c_rim_top)


## Chuồng bò đua chuẩn Miền Tây – Bảy Núi (gồ ghề, dơ ẩm, loang màu tự nhiên, 0 khối hộp vuông vức, 7 ShaderMaterial PBR!):
## mái lá dừa nước chằm 4 tầng võng giữa nhịp cột + 148 tàu lá xõa rũ + nẹp tre chống bão, 12 cột tràm cong mộc,
## vách ván xẻ hở khe, gióng tre có mắt đốt buộc dây mây, nền xi măng nứt sứt mẻ, bể nước rỗng, 2 lu da bò nặn tay,
## mái tôn sóng gỉ sét, cây rơm lởm chởm xòe ria, rơm dẫm bùn, bếp 3 ông táo muội than & giàn mướp/xe bò/cày cổ!
static func chuong_bo_chuan_mien_tay() -> ArrayMesh:
	if _m_chuong_mesh != null:
		return _m_chuong_mesh
	var st_bt := _st()
	var st_go := _st()
	var st_tre := _st()
	var st_la := _st()
	var st_ton := _st()
	var st_ct := _st()
	var st_lu := _st()

	var rng := RandomNumberGenerator.new()
	rng.seed = 2029

	# 1) Nền chuồng xi măng cũ gồ ghề, nứt bùn, rãnh thoát sau & mép sứt mẻ vát đất + bể nước uống đục lòng + 2 lu gốm da bò nặn tay!
	_tao_nen_go_ghe(st_bt, 0.0, 0.20, 11.9, 6.45, 24, 14, 0.14, -0.14, true, 1.7)
	_tao_nen_go_ghe(st_bt, 6.75, -0.35, 3.1, 4.3, 8, 10, 0.11, -0.14, false, 5.3)
	# Bể nước uống xây xi măng đục rỗng lòng (4 thành dày sứt nhẹ, 0 phải cục đặc!) ở gian phải-sau (x=3.4, z=-1.8)
	_van_go_tho(st_bt, Vector3(3.4, 0.37, -1.44), Vector3(2.14, 0.56, 0.13), Color(0.92, 0.90, 0.86), Basis.from_euler(Vector3(0.02, 0.01, -0.01)), 0.015, 2.1)
	_van_go_tho(st_bt, Vector3(3.4, 0.37, -2.16), Vector3(2.14, 0.56, 0.13), Color(0.86, 0.84, 0.80), Basis.from_euler(Vector3(-0.02, -0.01, 0.01)), 0.015, 3.4)
	_van_go_tho(st_bt, Vector3(2.38, 0.37, -1.80), Vector3(0.13, 0.56, 0.78), Color(0.88, 0.86, 0.82), Basis.IDENTITY, 0.012, 4.2)
	_van_go_tho(st_bt, Vector3(4.42, 0.37, -1.80), Vector3(0.13, 0.56, 0.78), Color(0.88, 0.86, 0.82), Basis.IDENTITY, 0.012, 5.1)
	KT.hop(st_bt, Vector3(3.4, 0.16, -1.80), Vector3(1.96, 0.14, 0.66), Color(0.74, 0.72, 0.68))
	# 2 lu nước gốm da bò Nam Bộ nặn tay thân bầu hơi gồ ghề tự nhiên + kê gạch cũ dưới chân
	var lu_prof := [Vector2(0.24, 0.0), Vector2(0.39, 0.20), Vector2(0.465, 0.44), Vector2(0.435, 0.64), Vector2(0.32, 0.77), Vector2(0.275, 0.82), Vector2(0.325, 0.87)]
	var lu_cfgs := [[Vector3(5.55, 0.07, 2.55), Basis.from_euler(Vector3(0.03, 0.4, -0.025)), 1.2], [Vector3(6.42, 0.06, 2.80), Basis.from_euler(Vector3(-0.02, 1.9, 0.035)), 4.7]]
	for lcfg in lu_cfgs:
		var lp_j: Vector3 = lcfg[0]
		_lathe_huu_co(st_lu, lp_j, lu_prof, Color.WHITE, 24, lcfg[1], false, 0.014, float(lcfg[2]))
		for bk in 3:
			var ba := float(bk) * TAU / 3.0 + float(lcfg[2])
			KT.hop(st_ct, lp_j + Vector3(cos(ba) * 0.22, -0.01, sin(ba) * 0.22), Vector3(0.15, 0.065, 0.09), Color(0.42, 0.20, 0.13, 0.0), Basis(Vector3.UP, ba + 0.3))

	# 2) 12 cột gỗ tràm cong mộc + kèo cột + vách ván xẻ từng tấm hở khe + máng cỏ đục lòng + bàn trà + giá ách + cọc buộc
	var col_xs := [-5.4, -1.8, 1.8, 5.4]
	for ci in col_xs.size():
		var x: float = col_xs[ci]
		var sd := float(ci) * 3.7 + 1.1
		var lx0 := rng.randf_range(-0.04, 0.04)
		var lz0 := rng.randf_range(-0.04, 0.04)
		_than_huu_co(st_go, Vector3(x, -0.40, -2.5), Vector3(x + lx0, 2.64 + rng.randf_range(-0.04, 0.03), -2.5 + lz0), 0.122, 0.086, Color.WHITE, 10, 7, 0.065, 0.0, sd)
		_than_huu_co(st_go, Vector3(x, -0.40, 0.0), Vector3(x - lx0 * 0.7, 4.02 + rng.randf_range(-0.05, 0.04), lz0), 0.132, 0.092, Color.WHITE, 10, 8, 0.075, 0.0, sd + 1.9)
		_than_huu_co(st_go, Vector3(x, -0.40, 2.5), Vector3(x + lx0 * 0.8, 2.74 + rng.randf_range(-0.03, 0.04), 2.5 - lz0), 0.122, 0.086, Color.WHITE, 10, 7, 0.068, 0.0, sd + 3.4)
		# Quá giang ngang & kèo dốc 2 mái gỗ tràm cong mộc
		_than_huu_co(st_go, Vector3(x, 2.58, -2.58), Vector3(x, 2.68, 2.58), 0.082, 0.074, Color.WHITE, 8, 5, 0.042, 0.0, sd + 4.8)
		_than_huu_co(st_go, Vector3(x, 3.98, 0.0), Vector3(x, 2.36, -3.50), 0.076, 0.062, Color.WHITE, 8, 5, 0.045, 0.0, sd + 6.1)
		_than_huu_co(st_go, Vector3(x, 3.98, 0.0), Vector3(x, 2.44, 3.60), 0.076, 0.062, Color.WHITE, 8, 5, 0.045, 0.0, sd + 7.3)
		# Chống chéo góc cột + dây mây quấn khớp
		_than_huu_co(st_go, Vector3(x, 2.02, 2.5), Vector3(x, 2.68, 1.82), 0.052, 0.046, Color.WHITE, 7, 4, 0.025, 0.0, sd + 8.2)
		_day_buoc_khop(st_ct, Vector3(x, 2.68, 2.5), 0.115, sd)
		_day_buoc_khop(st_ct, Vector3(x, 2.60, -2.5), 0.115, sd + 2.0)
	# Xà nóc & xà biên dọc suốt 3 gian (võng tự nhiên giữa các nhịp cột!)
	_than_huu_co(st_go, Vector3(-6.35, 3.98, 0.0), Vector3(6.35, 3.96, 0.0), 0.098, 0.088, Color.WHITE, 9, 9, 0.055, 0.0, 12.4)
	_than_huu_co(st_go, Vector3(-6.20, 2.60, -2.5), Vector3(6.20, 2.58, -2.5), 0.086, 0.080, Color.WHITE, 8, 8, 0.045, 0.0, 14.2)
	_than_huu_co(st_go, Vector3(-6.20, 2.70, 2.5), Vector3(6.20, 2.68, 2.5), 0.086, 0.080, Color.WHITE, 8, 8, 0.045, 0.0, 16.5)

	# Vách ván gỗ xẻ thô từng tấm riêng lẻ có khe hở, cao thấp không đều & nghiêng mộc (THAY HOÀN TOÀN 2 khối hộp tường phẳng!)
	for bi in 34:
		var bx := lerpf(-5.32, 5.32, float(bi) / 33.0) + rng.randf_range(-0.02, 0.02)
		var bh := rng.randf_range(1.42, 1.66)
		var bw := rng.randf_range(0.24, 0.295)
		var lean := Basis.from_euler(Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.04, 0.04), rng.randf_range(-0.035, 0.035)))
		var pcol := Color(rng.randf_range(0.80, 1.06), rng.randf_range(0.78, 1.04), rng.randf_range(0.75, 1.00))
		_van_go_tho(st_go, Vector3(bx, 0.14 + bh * 0.5, -2.58 + rng.randf_range(-0.025, 0.025)), Vector3(bw, bh, 0.042), pcol, lean, 0.018, float(bi) * 1.7)
	# 2 thanh nẹp ngang ép vách lưng
	for ny: float in [0.58, 1.38]:
		_than_huu_co(st_go, Vector3(-5.45, ny, -2.50), Vector3(5.45, ny + 0.02, -2.50), 0.042, 0.038, Color(0.92, 0.90, 0.88), 7, 7, 0.025, 0.0, ny * 9.0)
	# Vách hông trái (-X): 16 tấm ván đứng hở khe lởm chởm tự nhiên
	for si in 16:
		var bz := lerpf(-2.45, 2.02, float(si) / 15.0) + rng.randf_range(-0.02, 0.02)
		var bh := rng.randf_range(1.28, 1.54)
		var bw := rng.randf_range(0.23, 0.28)
		var lean := Basis.from_euler(Vector3(rng.randf_range(-0.035, 0.035), rng.randf_range(-0.04, 0.04), rng.randf_range(-0.03, 0.03)))
		var pcol := Color(rng.randf_range(0.78, 1.05), rng.randf_range(0.76, 1.02), rng.randf_range(0.74, 0.98))
		_van_go_tho(st_go, Vector3(-5.48 + rng.randf_range(-0.025, 0.025), 0.14 + bh * 0.5, bz), Vector3(0.042, bh, bw), pcol, lean, 0.018, float(si) * 2.3 + 11.0)

	# Máng ăn gỗ đục rỗng lòng ghép ván dày có gờ cây tràm tròn cho bò tỳ cổ (0 phải khối đặc!)
	_van_go_tho(st_go, Vector3(-1.75, 0.36, -1.95), Vector3(6.65, 0.08, 0.68), Color(0.84, 0.80, 0.75), Basis.IDENTITY, 0.016, 19.1)
	_van_go_tho(st_go, Vector3(-1.75, 0.58, -1.61), Vector3(6.70, 0.42, 0.07), Color(0.94, 0.90, 0.86), Basis.from_euler(Vector3(0.08, 0.0, 0.0)), 0.018, 20.4)
	_van_go_tho(st_go, Vector3(-1.75, 0.58, -2.29), Vector3(6.70, 0.42, 0.07), Color(0.88, 0.84, 0.80), Basis.from_euler(Vector3(-0.06, 0.0, 0.0)), 0.018, 21.7)
	_van_go_tho(st_go, Vector3(-5.08, 0.56, -1.95), Vector3(0.08, 0.44, 0.72), Color(0.90, 0.86, 0.82), Basis.IDENTITY, 0.012, 22.3)
	_van_go_tho(st_go, Vector3(1.58, 0.56, -1.95), Vector3(0.08, 0.44, 0.72), Color(0.90, 0.86, 0.82), Basis.IDENTITY, 0.012, 23.1)
	_than_huu_co(st_go, Vector3(-5.16, 0.78, -1.58), Vector3(1.66, 0.79, -1.58), 0.044, 0.040, Color.WHITE, 8, 7, 0.025, 0.0, 24.0)
	_than_huu_co(st_go, Vector3(-5.16, 0.78, -2.31), Vector3(1.66, 0.77, -2.31), 0.040, 0.038, Color.WHITE, 8, 7, 0.022, 0.0, 25.2)
	for mx: float in [-4.8, -1.75, 1.3]:
		_than_huu_co(st_go, Vector3(mx, 0.06, -1.65), Vector3(mx, 0.44, -1.65), 0.075, 0.068, Color(0.82, 0.78, 0.74), 7, 4, 0.012, 0.0, mx + 30.0)
		_than_huu_co(st_go, Vector3(mx, 0.06, -2.25), Vector3(mx, 0.44, -2.25), 0.075, 0.068, Color(0.82, 0.78, 0.74), 7, 4, 0.012, 0.0, mx + 35.0)

	# Chái tôn phụ bên phải (4 cột gỗ tràm cong đỡ mái tôn cũ)
	for cx: float in [5.4, 7.9]:
		for cz: float in [-2.2, 1.5]:
			var h_c := 2.54 if cx < 6.0 else 2.08
			_than_huu_co(st_go, Vector3(cx, -0.35, cz), Vector3(cx + 0.03, h_c, cz - 0.02), 0.084, 0.068, Color.WHITE, 8, 6, 0.055, 0.0, cx * 3.1 + cz)
	_than_huu_co(st_go, Vector3(7.9, 2.08, -2.35), Vector3(7.9, 2.04, 1.68), 0.062, 0.058, Color.WHITE, 7, 6, 0.035, 0.0, 41.0)

	# Bàn gỗ uống trà ghép 3 tấm ván hở khe + 2 băng ghế dài gỗ mộc + kệ gỗ mặt tiền cột phải (5.26, 1.36, 2.74)
	for pk in 3:
		var pz_t := 3.65 + (float(pk) - 1.0) * 0.275
		_van_go_tho(st_go, Vector3(4.50, 0.685 + rng.randf_range(-0.005, 0.005), pz_t), Vector3(1.48, 0.058, 0.255), Color(0.95 - pk * 0.04, 0.92 - pk * 0.04, 0.88 - pk * 0.04), Basis.from_euler(Vector3(0.0, rng.randf_range(-0.012, 0.012), 0.0)), 0.010, 50.0 + pk)
	for lx: float in [3.90, 5.10]:
		for lz: float in [3.34, 3.96]:
			_than_huu_co(st_go, Vector3(lx + rng.randf_range(-0.02, 0.02), 0.02, lz + rng.randf_range(-0.02, 0.02)), Vector3(lx, 0.67, lz), 0.050, 0.042, Color.WHITE, 7, 4, 0.018, 0.0, lx + lz * 3.0)
	_van_go_tho(st_go, Vector3(4.50, 0.42, 2.95), Vector3(1.36, 0.058, 0.33), Color(0.92, 0.88, 0.84), Basis.from_euler(Vector3(0.0, 0.03, 0.01)), 0.014, 54.0)
	_van_go_tho(st_go, Vector3(4.50, 0.42, 4.35), Vector3(1.36, 0.058, 0.33), Color(0.90, 0.86, 0.82), Basis.from_euler(Vector3(0.0, -0.04, -0.01)), 0.014, 55.0)
	for bz_g: float in [2.95, 4.35]:
		for bx_g: float in [3.95, 5.05]:
			_than_huu_co(st_go, Vector3(bx_g, 0.02, bz_g), Vector3(bx_g, 0.41, bz_g), 0.042, 0.038, Color(0.86, 0.82, 0.78), 6, 4, 0.012, 0.0, bx_g + bz_g)
	_van_go_tho(st_go, Vector3(5.26, 1.36, 2.74), Vector3(0.50, 0.048, 0.31), Color(0.92, 0.88, 0.84), Basis.from_euler(Vector3(0.0, 0.02, -0.02)), 0.010, 58.0)

	# Giá chữ A gác ách bò & cọc gỗ buộc bò cong mộc sân trái
	for gz: float in [2.7, 4.2]:
		_than_huu_co(st_go, Vector3(-5.82, -0.05, gz), Vector3(-5.10, 1.56, gz), 0.062, 0.048, Color.WHITE, 7, 5, 0.035, 0.0, gz * 4.0)
		_than_huu_co(st_go, Vector3(-4.38, -0.05, gz), Vector3(-5.10, 1.56, gz), 0.062, 0.048, Color.WHITE, 7, 5, 0.035, 0.0, gz * 4.0 + 1.5)
		_day_buoc_khop(st_ct, Vector3(-5.10, 1.48, gz), 0.085, gz)
	_than_huu_co(st_go, Vector3(-5.10, 1.48, 2.50), Vector3(-5.10, 1.47, 4.40), 0.058, 0.052, Color.WHITE, 7, 6, 0.030, 0.0, 62.0)
	_than_huu_co(st_go, Vector3(-5.02, -0.35, 5.20), Vector3(-4.97, 1.40, 5.22), 0.095, 0.074, Color.WHITE, 9, 6, 0.045, 0.0, 64.0)
	_than_huu_co(st_go, Vector3(-3.48, -0.35, 5.18), Vector3(-3.52, 1.36, 5.20), 0.092, 0.072, Color.WHITE, 9, 6, 0.048, 0.0, 65.5)
	_than_huu_co(st_go, Vector3(-5.14, 1.15, 5.20), Vector3(-3.36, 1.13, 5.20), 0.062, 0.056, Color.WHITE, 8, 5, 0.032, 0.0, 67.0)
	_day_buoc_khop(st_ct, Vector3(-4.98, 1.15, 5.21), 0.095, 68.0)
	_day_buoc_khop(st_ct, Vector3(-3.50, 1.14, 5.19), 0.095, 69.0)

	# 3) Tre già nâu xám mộc (đòn tay nằm gọn DƯỚI gầm mái lá -> 0 bao giờ lòi sọc trắng ra ngoài mái!):
	for k in range(1, 5):
		var frac := float(k) / 4.2
		var yy := lerpf(3.78, 2.24, frac)
		var zz := frac * 3.30
		_than_huu_co(st_tre, Vector3(-6.15, yy, zz), Vector3(6.15, yy - 0.03, zz), 0.040, 0.036, Color(0.76, 0.70, 0.58), 7, 7, 0.035, 0.01, float(k) * 3.1)
		_than_huu_co(st_tre, Vector3(-6.15, yy - 0.04, -zz), Vector3(6.15, yy - 0.06, -zz), 0.040, 0.036, Color(0.76, 0.70, 0.58), 7, 7, 0.035, 0.01, float(k) * 3.1 + 5.0)
	# Gióng tre chia 3 ô chuồng + rào trước gian 1 & 2 (tre già xám nâu mượt + dây mây đen buộc khớp dày chắc!)
	for x_div: float in [-1.8, 1.8]:
		for hy: float in [0.54, 1.02, 1.48]:
			_than_huu_co(st_tre, Vector3(x_div, hy, -2.42), Vector3(x_div, hy + rng.randf_range(-0.03, 0.03), 2.42), 0.046, 0.040, Color(0.84, 0.78, 0.66), 7, 6, 0.032, 0.01, x_div * 4.0 + hy * 7.0)
			_day_buoc_khop(st_ct, Vector3(x_div, hy, 2.45), 0.092, x_div + hy)
	for hy: float in [0.58, 1.06, 1.50]:
		_than_huu_co(st_tre, Vector3(-5.42, hy, 2.50), Vector3(-1.78, hy + rng.randf_range(-0.025, 0.025), 2.50), 0.046, 0.040, Color(0.84, 0.78, 0.66), 7, 6, 0.032, 0.01, hy * 9.0)
		_than_huu_co(st_tre, Vector3(-1.82, hy, 2.50), Vector3(1.82, hy + rng.randf_range(-0.025, 0.025), 2.50), 0.046, 0.040, Color(0.84, 0.78, 0.66), 7, 6, 0.032, 0.01, hy * 9.0 + 3.0)
		_day_buoc_khop(st_ct, Vector3(-5.4, hy, 2.5), 0.102, hy * 3.0)
		_day_buoc_khop(st_ct, Vector3(-1.8, hy, 2.5), 0.102, hy * 3.0 + 1.0)
		_day_buoc_khop(st_ct, Vector3(1.8, hy, 2.5), 0.102, hy * 3.0 + 2.0)
	# Cổng gióng tre gian phải kéo mở hé sang bên
	_than_huu_co(st_tre, Vector3(1.8, 0.92, 2.5), Vector3(2.92, 0.89, 3.72), 0.046, 0.040, Color(0.82, 0.76, 0.64), 7, 5, 0.025, 0.01, 71.0)
	_than_huu_co(st_tre, Vector3(1.8, 1.38, 2.5), Vector3(2.92, 1.35, 3.72), 0.046, 0.040, Color(0.82, 0.76, 0.64), 7, 5, 0.025, 0.01, 72.0)
	# Sào tre phơi khăn rằn bên hông trái
	_than_huu_co(st_tre, Vector3(-5.52, 1.85, -1.85), Vector3(-5.52, 1.82, 2.15), 0.036, 0.032, Color(0.80, 0.74, 0.62), 6, 6, 0.042, 0.01, 74.0)
	# Giàn mướp / bầu cột tràm cong & thanh tre già tối màu bên hiên phải (x=5.4..8.2, z=2.0..4.8, y=2.38)
	for gx_m: float in [5.5, 8.1]:
		_than_huu_co(st_go, Vector3(gx_m, -0.25, 4.65), Vector3(gx_m + rng.randf_range(-0.08, 0.08), 2.42, 4.65 + rng.randf_range(-0.06, 0.06)), 0.062, 0.044, Color(0.86, 0.82, 0.76), 7, 6, 0.060, 0.0, gx_m * 3.0)
	for gi_m in 5:
		var z_m := lerpf(2.15, 4.65, float(gi_m) / 4.0)
		_than_huu_co(st_tre, Vector3(5.32, 2.38, z_m), Vector3(8.28, 2.34, z_m + rng.randf_range(-0.05, 0.05)), 0.032, 0.026, Color(0.72, 0.66, 0.54), 6, 5, 0.038, 0.01, 80.0 + gi_m)
	for gj_m in 4:
		var x_m := lerpf(5.45, 8.15, float(gj_m) / 3.0)
		_than_huu_co(st_tre, Vector3(x_m, 2.41, 2.02), Vector3(x_m + rng.randf_range(-0.04, 0.04), 2.38, 4.78), 0.030, 0.024, Color(0.72, 0.66, 0.54), 6, 5, 0.038, 0.01, 90.0 + gj_m)
		_day_buoc_khop(st_ct, Vector3(x_m, 2.38, 4.65), 0.062, 95.0 + gj_m)

	# 4) MÁI LÁ DỪA NƯỚC CHẰM 4 TẦNG VÕNG GIỮA NHỊP CỘT + MÉP LƯỢN SÓNG + 148 TÀU LÁ XÕA RŨ + TRE NẸP BÃO (0 CÒN HỘP PHẲNG!)
	var r_nx := 26
	var r_nv := 9
	for side_s: float in [1.0, -1.0]:
		var eave_z_base := 3.74 if side_s > 0.0 else -3.66
		var eave_y_base := 2.34 if side_s > 0.0 else 2.28
		var ridge_y := 4.18
		var top_p: Array = []
		var bot_p: Array = []
		var top_c: Array = []
		var bot_c: Array = []
		for iv in r_nv + 1:
			var v := float(iv) / float(r_nv)
			# 4 bậc chằm lá nổi khối nhìn rõ hình khối xếp lớp (stepped shingle silhouette!)
			var tier_f := fposmod(v * 4.0, 1.0)
			var tier_bump := (1.0 - tier_f) * 0.048 * smoothstep(0.05, 0.22, v)
			var row_tp: Array[Vector3] = []
			var row_bp: Array[Vector3] = []
			var row_tc: Array[Color] = []
			var row_bc: Array[Color] = []
			for ix in r_nx + 1:
				var u := float(ix) / float(r_nx)
				var lx := lerpf(-6.78, 6.78, u)
				# Đầu hồi trái/phải hơi lởm chởm tự nhiên
				if ix == 0 or ix == r_nx:
					lx += _organ_noise(v * 5.0, side_s, float(ix)) * 0.13
				# Độ võng giữa các nhịp cột (-5.4, -1.8, +1.8, +5.4) + võng tự nhiên theo thời gian
				var bay_sag := absf(sin((lx + 5.4) / 3.6 * PI)) * 0.088 * smoothstep(0.0, 0.4, v)
				var eave_wave_z := _organ_noise(lx * 1.15, side_s * 2.0, 0.5) * 0.13 * v * v
				var eave_wave_y := _organ_noise(lx * 0.92, side_s * 3.1, v * 2.5) * 0.082 * smoothstep(0.10, 1.0, v)
				var slope_curve := sin(v * PI) * 0.085 # mái hơi võng nhẹ lòng chảo thay vì thẳng băng!
				var lz := side_s * lerpf(0.0, absf(eave_z_base), v) + side_s * eave_wave_z
				var ly := lerpf(ridge_y, eave_y_base, v) - bay_sag - slope_curve + tier_bump + eave_wave_y
				var thick := lerpf(0.24, 0.14, v) + 0.03 * _organ_noise(lx * 1.5, v * 4.0, side_s)
				row_tp.append(Vector3(lx, ly, lz))
				row_bp.append(Vector3(lx, ly - thick, lz - side_s * 0.05))
				var t_var := (0.86 + 0.18 * _organ_noise(lx * 0.45, v * 2.2, side_s)) * lerpf(1.04, 0.84, v)
				row_tc.append(Color(t_var, t_var * 0.98, t_var * 0.94, 1.0))
				row_bc.append(Color(t_var * 0.42, t_var * 0.39, t_var * 0.35, 1.0))
			top_p.append(row_tp); bot_p.append(row_bp)
			top_c.append(row_tc); bot_c.append(row_bc)

		var top_n: Array = []
		var bot_n: Array = []
		for iv in r_nv + 1:
			var rnt: Array[Vector3] = []
			var rnb: Array[Vector3] = []
			var iv0 := maxi(iv - 1, 0); var iv1 := mini(iv + 1, r_nv)
			for ix in r_nx + 1:
				var ix0 := maxi(ix - 1, 0); var ix1 := mini(ix + 1, r_nx)
				var dx: Vector3 = top_p[iv][ix1] - top_p[iv][ix0]
				var dv: Vector3 = top_p[iv1][ix] - top_p[iv0][ix]
				var nt := dv.cross(dx) if side_s > 0.0 else dx.cross(dv)
				nt = nt.normalized() if nt.length_squared() > 1e-8 else Vector3(0.0, 0.85, side_s * 0.52).normalized()
				rnt.append(nt)
				rnb.append(-nt)
			top_n.append(rnt); bot_n.append(rnb)

		for iv in r_nv:
			for ix in r_nx:
				if side_s > 0.0:
					_smooth_quad(st_la, top_p[iv][ix], top_p[iv][ix + 1], top_p[iv + 1][ix + 1], top_p[iv + 1][ix], top_n[iv][ix], top_n[iv][ix + 1], top_n[iv + 1][ix + 1], top_n[iv + 1][ix], top_c[iv][ix], top_c[iv][ix + 1], top_c[iv + 1][ix + 1], top_c[iv + 1][ix])
					_smooth_quad(st_la, bot_p[iv][ix], bot_p[iv + 1][ix], bot_p[iv + 1][ix + 1], bot_p[iv][ix + 1], bot_n[iv][ix], bot_n[iv + 1][ix], bot_n[iv + 1][ix + 1], bot_n[iv][ix + 1], bot_c[iv][ix], bot_c[iv + 1][ix], bot_c[iv + 1][ix + 1], bot_c[iv][ix + 1])
				else:
					_smooth_quad(st_la, top_p[iv][ix], top_p[iv + 1][ix], top_p[iv + 1][ix + 1], top_p[iv][ix + 1], top_n[iv][ix], top_n[iv + 1][ix], top_n[iv + 1][ix + 1], top_n[iv][ix + 1], top_c[iv][ix], top_c[iv + 1][ix], top_c[iv + 1][ix + 1], top_c[iv][ix + 1])
					_smooth_quad(st_la, bot_p[iv][ix], bot_p[iv][ix + 1], bot_p[iv + 1][ix + 1], bot_p[iv + 1][ix], bot_n[iv][ix], bot_n[iv][ix + 1], bot_n[iv + 1][ix + 1], bot_n[iv + 1][ix], bot_c[iv][ix], bot_c[iv][ix + 1], bot_c[iv + 1][ix + 1], bot_c[iv + 1][ix])
		# Bịt dày mép hiên (iv = r_nv) & 2 mép hồi (ix = 0, r_nx)
		for ix in r_nx:
			var ne := Vector3(0.0, -0.15, side_s).normalized()
			_smooth_quad(st_la, top_p[r_nv][ix], bot_p[r_nv][ix], bot_p[r_nv][ix + 1], top_p[r_nv][ix + 1], ne, ne, ne, ne, top_c[r_nv][ix], bot_c[r_nv][ix], bot_c[r_nv][ix + 1], top_c[r_nv][ix + 1])
		for iv in r_nv:
			var nl := Vector3(-1.0, 0.0, 0.0)
			var nr := Vector3(1.0, 0.0, 0.0)
			_smooth_quad(st_la, top_p[iv][0], top_p[iv + 1][0], bot_p[iv + 1][0], bot_p[iv][0], nl, nl, nl, nl, top_c[iv][0], top_c[iv + 1][0], bot_c[iv + 1][0], bot_c[iv][0])
			_smooth_quad(st_la, top_p[iv][r_nx], bot_p[iv][r_nx], bot_p[iv + 1][r_nx], top_p[iv + 1][r_nx], nr, nr, nr, nr, top_c[iv][r_nx], bot_c[iv][r_nx], bot_c[iv + 1][r_nx], top_c[iv + 1][r_nx])

		# 92 sợi tàu lá dừa mảnh xõa rũ tua rua dọc mỗi mép hiên (0 tam giác răng cá mập, tỉa gọn phía trên bảng tên để 0 che chữ!)
		for fi in 92:
			var fu := float(fi) / 91.0
			var fx := lerpf(-6.70, 6.70, fu) + rng.randf_range(-0.06, 0.06)
			var f_ix := clampi(int(roundf(fu * float(r_nx))), 0, r_nx)
			var anchor: Vector3 = top_p[r_nv][f_ix]
			var over_sign := (side_s > 0.0 and absf(fx) < 2.30)
			var f_len := rng.randf_range(0.06, 0.12) if over_sign else rng.randf_range(0.14, 0.34)
			var f_w := rng.randf_range(0.016, 0.032)
			var f_drop := rng.randf_range(0.05, 0.10) if over_sign else rng.randf_range(0.10, 0.24)
			var f_splay := rng.randf_range(-0.07, 0.07)
			var p_l := Vector3(fx - f_w, anchor.y - 0.03, anchor.z - side_s * 0.05)
			var p_r := Vector3(fx + f_w, anchor.y - 0.03, anchor.z - side_s * 0.05)
			var p_tip := Vector3(fx + f_splay, anchor.y - f_drop, anchor.z + side_s * f_len * 0.45)
			var fn := Vector3(0.0, 0.35, side_s).normalized()
			var fc := Color(rng.randf_range(0.68, 1.02), rng.randf_range(0.64, 0.94), rng.randf_range(0.56, 0.84), 1.0)
			st_la.set_color(fc); st_la.set_normal(fn)
			st_la.add_vertex(p_l); st_la.add_vertex(p_r); st_la.add_vertex(p_tip)
			st_la.set_color(fc.darkened(0.35)); st_la.set_normal(-fn)
			st_la.add_vertex(p_r); st_la.add_vertex(p_l); st_la.add_vertex(p_tip)
		# 32 sợi tàu lá mảnh xõa rũ dọc 2 đầu hồi mái (trái/phải)
		for g_side: float in [-1.0, 1.0]:
			var g_ix := 0 if g_side < 0.0 else r_nx
			for gi in 16:
				var g_iv := clampi(1 + (gi % r_nv), 1, r_nv)
				var anch: Vector3 = top_p[g_iv][g_ix]
				var fl := rng.randf_range(0.12, 0.28)
				var fd := rng.randf_range(0.09, 0.22)
				var gw := rng.randf_range(0.022, 0.038)
				var p0 := anch + Vector3(-g_side * 0.04, 0.0, -gw)
				var p1 := anch + Vector3(-g_side * 0.04, 0.0, gw)
				var pt := anch + Vector3(g_side * fl, -fd, rng.randf_range(-0.07, 0.07))
				var gn := Vector3(g_side, 0.35, 0.0).normalized()
				var gc := Color(rng.randf_range(0.70, 0.98), rng.randf_range(0.66, 0.92), rng.randf_range(0.58, 0.82), 1.0)
				st_la.set_color(gc); st_la.set_normal(gn)
				st_la.add_vertex(p0); st_la.add_vertex(p1); st_la.add_vertex(pt)

	# Úp nóc lá dừa bó dày lượn sóng mộc + 3 cặp gỗ tràm tối kẹp nóc chống bão (0 thanh tre trắng sọc ngang mái!)
	var r_segs := 24
	for ri in r_segs:
		var u0 := float(ri) / float(r_segs)
		var u1 := float(ri + 1) / float(r_segs)
		var x0 := lerpf(-6.82, 6.82, u0)
		var x1 := lerpf(-6.82, 6.82, u1)
		var y0 := 4.24 - absf(sin((x0 + 5.4) / 3.6 * PI)) * 0.06 + _organ_noise(x0 * 1.1, 2.0, 0.0) * 0.045
		var y1 := 4.24 - absf(sin((x1 + 5.4) / 3.6 * PI)) * 0.06 + _organ_noise(x1 * 1.1, 2.0, 0.0) * 0.045
		var r_th := 0.26 + 0.04 * sin(x0 * 1.9)
		_than_huu_co(st_la, Vector3(x0, y0, 0.0), Vector3(x1, y1, 0.0), r_th, r_th, Color(0.88, 0.82, 0.72), 8, 2, 0.01, 0.0, float(ri))
	for kx: float in [-4.5, 0.0, 4.5]:
		var ky := 4.26 - absf(sin((kx + 5.4) / 3.6 * PI)) * 0.05
		_than_huu_co(st_go, Vector3(kx, ky + 0.16, -0.14), Vector3(kx + 0.06, ky - 0.56, 1.18), 0.032, 0.024, Color(0.74, 0.68, 0.60), 6, 4, 0.018, 0.0, kx + 10.0)
		_than_huu_co(st_go, Vector3(kx, ky + 0.16, 0.14), Vector3(kx - 0.06, ky - 0.58, -1.18), 0.032, 0.024, Color(0.74, 0.68, 0.60), 6, 4, 0.018, 0.0, kx + 20.0)
		_day_buoc_khop(st_ct, Vector3(kx, ky + 0.08, 0.0), 0.068, kx)

	# 5) Mái tôn sóng thật 18 sóng gỉ sét che chái phải (mấp mô nhẹ, mép hơi cong cũ, 0 hộp phẳng!)
	var t_nx := 10
	var t_nz := 24
	var tp: Array = []
	var tn: Array = []
	var tc: Array = []
	for iz in t_nz + 1:
		var vz := float(iz) / float(t_nz)
		var lz := lerpf(-2.62, 1.94, vz)
		var wave := sin(vz * TAU * 18.0) * 0.026
		var row_p: Array[Vector3] = []
		var row_c: Array[Color] = []
		for ix in t_nx + 1:
			var ux := float(ix) / float(t_nx)
			var lx := lerpf(5.16, 8.38, ux)
			var sag_t := sin(ux * PI) * 0.045 + _organ_noise(lx * 1.4, 2.0, lz * 1.1) * 0.022
			var ly := lerpf(2.68, 2.04, ux) + wave - sag_t
			# Chồng mí 2 tấm tôn ở giữa
			if lz > -0.35:
				ly += 0.018
			row_p.append(Vector3(lx, ly, lz))
			var shade := 0.84 + 0.20 * _organ_noise(lx * 0.8, 1.0, lz * 0.8)
			row_c.append(Color(shade, shade, shade, 1.0))
		tp.append(row_p); tc.append(row_c)
	for iz in t_nz + 1:
		var rn: Array[Vector3] = []
		var iz0 := maxi(iz - 1, 0); var iz1 := mini(iz + 1, t_nz)
		for ix in t_nx + 1:
			var ix0 := maxi(ix - 1, 0); var ix1 := mini(ix + 1, t_nx)
			var dp_z: Vector3 = tp[iz1][ix] - tp[iz0][ix]
			var dp_x: Vector3 = tp[iz][ix1] - tp[iz][ix0]
			var n := dp_z.cross(dp_x)
			rn.append(n.normalized() if n.length_squared() > 1e-8 else Vector3(0.2, 0.98, 0.0).normalized())
		tn.append(rn)
	for iz in t_nz:
		for ix in t_nx:
			_smooth_quad(st_ton, tp[iz][ix], tp[iz][ix + 1], tp[iz + 1][ix + 1], tp[iz + 1][ix], tn[iz][ix], tn[iz][ix + 1], tn[iz + 1][ix + 1], tn[iz + 1][ix], tc[iz][ix], tc[iz][ix + 1], tc[iz + 1][ix + 1], tc[iz + 1][ix])

	# 6) ĐẠO CỤ MIỀN TÂY PHONG HÓA TỰ NHIÊN (MÀU DỊU MỘC, HÌNH KHỐI HỮU CƠ, 0 NEON, 0 HỘP VUÔNG!)
	# Cỏ voi xòe rũ tự nhiên 2 khúc trong máng gỗ (xanh ô-liu pha ngọn úa dịu mắt!)
	for i in 96:
		var gx := lerpf(-4.95, 1.45, float(i) / 95.0) + rng.randf_range(-0.10, 0.10)
		var gz := -1.95 + rng.randf_range(-0.24, 0.24)
		var ang := rng.randf_range(0.0, TAU)
		var ln := rng.randf_range(0.32, 0.58)
		var dry_k := rng.randf()
		var gcol := Color(0.18, 0.36, 0.11, 0.0).lerp(Color(0.42, 0.38, 0.16, 0.0), dry_k * 0.35)
		var p0 := Vector3(gx - cos(ang) * ln * 0.32, 0.66, gz - sin(ang) * ln * 0.32)
		var pm := Vector3(gx + cos(ang) * ln * 0.22, 0.88 + rng.randf_range(0.0, 0.12), gz + sin(ang) * ln * 0.22)
		var p1 := Vector3(gx + cos(ang) * ln * 0.66, 0.78 + rng.randf_range(-0.06, 0.08), gz + sin(ang) * ln * 0.66)
		KT._tru_noi(st_ct, p0, pm, 0.022, 0.015, gcol.darkened(0.08), 4)
		KT._tru_noi(st_ct, pm, p1, 0.015, 0.005, gcol.lightened(0.06), 4)

	# Dây lá mướp leo bám cột + 72 lá mướp phẳng cong xếp lớp + tua cuốn + 6 trái mướp/bầu kích thước & độ cao tự nhiên!
	for mv_i in 72:
		var mx := rng.randf_range(5.38, 8.18)
		var mz := rng.randf_range(2.12, 4.72)
		var my := 2.42 + rng.randf_range(-0.07, 0.11)
		var dry_l := rng.randf()
		var mcol := Color(0.14, 0.30, 0.09, 0.0).lerp(Color(0.36, 0.34, 0.12, 0.0), dry_l * 0.32)
		var mrot := Basis.from_euler(Vector3(rng.randf_range(-0.48, 0.48), rng.randf_range(0.0, TAU), rng.randf_range(-0.42, 0.42)))
		_la_day_leo(st_ct, Vector3(mx, my, mz), rng.randf_range(0.24, 0.44), mcol, mrot)
	for td_i in 10:
		var tx := rng.randf_range(5.55, 8.05)
		var tz := rng.randf_range(2.35, 4.65)
		_than_huu_co(st_ct, Vector3(tx, 2.38, tz), Vector3(tx + rng.randf_range(-0.08, 0.08), 2.38 - rng.randf_range(0.28, 0.56), tz + rng.randf_range(-0.08, 0.08)), 0.007, 0.003, Color(0.18, 0.30, 0.10, 0.0), 4, 4, 0.035, 0.0, float(td_i))
	for post_x: float in [5.5, 8.1]:
		for vi in 8:
			var vy := 0.25 + float(vi) * 0.28
			var va := float(vi) * 1.45
			_than_huu_co(st_ct, Vector3(post_x + cos(va) * 0.07, vy, 4.65 + sin(va) * 0.07), Vector3(post_x + cos(va + 1.2) * 0.08, vy + 0.31, 4.65 + sin(va + 1.2) * 0.08), 0.016, 0.012, Color(0.16, 0.28, 0.09, 0.0), 5, 3, 0.018, 0.0, post_x + vi)
			if vi >= 2:
				_la_day_leo(st_ct, Vector3(post_x + cos(va) * 0.14, vy + 0.12, 4.65 + sin(va) * 0.14), rng.randf_range(0.18, 0.28), Color(0.15, 0.31, 0.10, 0.0), Basis.from_euler(Vector3(0.45, va, rng.randf_range(-0.3, 0.3))))
	var gourd_cfgs := [
		[Vector3(5.88, 2.36, 3.05), 0.12, 0.92, Color(0.20, 0.38, 0.13, 0.0)],
		[Vector3(6.72, 2.36, 4.22), 0.24, 1.12, Color(0.24, 0.42, 0.15, 0.0)],
		[Vector3(7.42, 2.35, 2.76), 0.16, 0.78, Color(0.19, 0.35, 0.12, 0.0)],
		[Vector3(7.86, 2.34, 4.18), 0.09, 1.05, Color(0.26, 0.41, 0.16, 0.0)],
		[Vector3(6.18, 2.36, 4.48), 0.20, 0.84, Color(0.21, 0.37, 0.14, 0.0)],
		[Vector3(7.05, 2.35, 3.62), 0.27, 1.18, Color(0.22, 0.40, 0.14, 0.0)],
	]
	for g_i in gourd_cfgs.size():
		var gc_i: Array = gourd_cfgs[g_i]
		var tr_p: Vector3 = gc_i[0]
		var stem_l: float = float(gc_i[1])
		var g_sc: float = float(gc_i[2])
		var g_col: Color = gc_i[3]
		var muop_p := [Vector2(0.011 * g_sc, 0.0), Vector2(0.036 * g_sc, 0.06 * g_sc), Vector2(0.056 * g_sc, 0.16 * g_sc), Vector2(0.048 * g_sc, 0.27 * g_sc), Vector2(0.026 * g_sc, 0.35 * g_sc), Vector2(0.013 * g_sc, 0.40 * g_sc)]
		KT._tru_noi(st_ct, tr_p, tr_p - Vector3(0.0, stem_l, 0.0), 0.008, 0.005, Color(0.18, 0.30, 0.09, 0.0), 5)
		_lathe_huu_co(st_ct, tr_p - Vector3(0.0, stem_l + 0.40 * g_sc, 0.0), muop_p, g_col, 12, Basis.from_euler(Vector3(rng.randf_range(-0.14, 0.14), float(g_i) * 1.4, rng.randf_range(-0.14, 0.14))), false, 0.009, float(g_i) * 2.1)

	# Lối gạch tàu đỏ cũ lún sâu 70% vào bùn đất, vỡ góc & bám sình (0 còn nổi sạch trên mặt đất!)
	for gi_r in 4:
		for gj_c in 8:
			if (gi_r == 3 and (gj_c == 0 or gj_c == 4 or gj_c == 7)) or (gi_r == 2 and (gj_c == 1 or gj_c == 7)) or (gi_r == 1 and gj_c == 0):
				continue
			var bx := lerpf(-1.25, 2.65, float(gj_c) / 7.0) + rng.randf_range(-0.055, 0.055)
			var bz := lerpf(2.75, 4.05, float(gi_r) / 3.0) + rng.randf_range(-0.055, 0.055)
			var by := lerpf(0.072, 0.024, float(gi_r) / 3.0) + rng.randf_range(-0.012, 0.010)
			var brot := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.16, 0.16), rng.randf_range(-0.08, 0.08)))
			var bcol := Color(rng.randf_range(0.25, 0.36), rng.randf_range(0.13, 0.19), rng.randf_range(0.09, 0.13), 0.0)
			KT.hop(st_ct, Vector3(bx, by, bz), Vector3(rng.randf_range(0.32, 0.41), 0.036, rng.randf_range(0.24, 0.32)), bcol, brot)

	# Cờ lưu niệm Giải Nhất vải hơi rũ mềm màu son trầm trên cột (1.8 & 5.4) + hũ muối & rổ trứng trên kệ
	for cx_co: float in [1.80, 5.40]:
		var b_co := Basis.from_euler(Vector3(0.04, rng.randf_range(-0.06, 0.06), rng.randf_range(-0.03, 0.03)))
		_van_go_tho(st_ct, Vector3(cx_co, 1.98, 2.76), Vector3(0.36, 0.28, 0.015), Color(0.70, 0.12, 0.09, 0.0), b_co, 0.018, cx_co)
		KT.tru(st_ct, Vector3(cx_co, 1.66, 2.76), 0.19, 0.01, Color(0.68, 0.12, 0.09, 0.0), 4, 0.18)
		KT._tru_noi(st_ct, Vector3(cx_co - 0.21, 2.13, 2.76), Vector3(cx_co + 0.21, 2.13, 2.76), 0.016, 0.016, Color(0.84, 0.66, 0.20, 0.0), 6)
		KT.hop(st_ct, Vector3(cx_co, 1.98, 2.78), Vector3(0.13, 0.13, 0.010), Color(0.88, 0.72, 0.20, 0.0), b_co * Basis(Vector3.FORWARD, PI * 0.25))
		KT.hop(st_ct, Vector3(cx_co - 0.18, 1.98, 2.768), Vector3(0.022, 0.28, 0.016), Color(0.84, 0.66, 0.20, 0.0), b_co)
		KT.hop(st_ct, Vector3(cx_co + 0.18, 1.98, 2.768), Vector3(0.022, 0.28, 0.016), Color(0.84, 0.66, 0.20, 0.0), b_co)
	_lathe_huu_co(st_ct, Vector3(5.12, 1.39, 2.74), [Vector2(0.055, 0.0), Vector2(0.072, 0.06), Vector2(0.068, 0.12), Vector2(0.048, 0.16), Vector2(0.054, 0.18)], Color(0.76, 0.74, 0.68, 0.0), 14, Basis.IDENTITY, true, 0.005, 1.0)
	_lathe_huu_co(st_ct, Vector3(5.38, 1.39, 2.74), [Vector2(0.09, 0.0), Vector2(0.135, 0.06), Vector2(0.145, 0.11)], Color(0.58, 0.44, 0.24, 0.0), 14, Basis.IDENTITY, false, 0.008, 2.0)
	for eg_i in 6:
		var ea := float(eg_i) * 1.05
		_lathe_huu_co(st_ct, Vector3(5.38 + cos(ea) * 0.05, 1.47, 2.74 + sin(ea) * 0.05), [Vector2(0.012, 0.0), Vector2(0.024, 0.02), Vector2(0.020, 0.04), Vector2(0.008, 0.052)], Color(0.86, 0.78, 0.64, 0.0), 8, Basis.IDENTITY, false, 0.002, float(eg_i))

	# Rơm lót chuồng dẫm nát bết bùn dùng st_la (vân sợi rơm PBR thật — 0 còn ụ đất sét nhẵn hay hoa giấy chữ X trắng!)
	for md_i in 9:
		var mx := rng.randf_range(-4.8, 3.8)
		var mz := rng.randf_range(-1.4, 2.1)
		var m_r := rng.randf_range(0.55, 1.05)
		var m_h := rng.randf_range(0.050, 0.095)
		var m_col := Color(rng.randf_range(0.74, 0.96), rng.randf_range(0.68, 0.88), rng.randf_range(0.54, 0.72), 1.0)
		_lathe_huu_co(st_la, Vector3(mx, 0.115, mz), [Vector2(m_r, 0.0), Vector2(m_r * 0.78, m_h * 0.55), Vector2(m_r * 0.35, m_h * 0.92), Vector2(0.05, m_h)], m_col, 12, Basis.IDENTITY, false, m_r * 0.18, float(md_i) * 3.7)
	for i in 48:
		var cx := rng.randf_range(-5.4, 4.9)
		var cz := rng.randf_range(-1.4, 3.35)
		var base_y := 0.145 if cz < 2.9 else 0.05
		for s_k in 2:
			var ang := rng.randf_range(0.0, TAU)
			var ln := rng.randf_range(0.22, 0.46)
			var dx := cos(ang) * ln * 0.5
			var dz := sin(ang) * ln * 0.5
			var lift := rng.randf_range(0.012, 0.055)
			var rcol := Color(rng.randf_range(0.46, 0.60), rng.randf_range(0.35, 0.46), rng.randf_range(0.16, 0.23), 0.0)
			var p0 := Vector3(cx - dx, base_y, cz - dz)
			var pm := Vector3(cx + rng.randf_range(-0.04, 0.04), base_y + lift, cz + rng.randf_range(-0.04, 0.04))
			var p1 := Vector3(cx + dx, base_y + lift * 0.25, cz + dz)
			KT._tru_noi(st_ct, p0, pm, 0.0085, 0.006, rcol, 3)
			KT._tru_noi(st_ct, pm, p1, 0.006, 0.003, rcol.darkened(0.10), 3)

	# CÂY RƠM MIỀN TÂY SỢI RƠM PBR THẬT (st_la — chóp ố mưa, thân sợi rơm vàng nâu rũ dọc + 96 chùm rơm xõa tua rua + cọc tre nghiêng!)
	var cr := Vector3(-7.3, -0.02, -1.4)
	var cr_rot := Basis.from_euler(Vector3(0.04, 0.3, -0.05))
	_lathe_huu_co(st_la, cr, [Vector2(1.34, 0.0), Vector2(1.18, 0.38), Vector2(1.76, 0.96), Vector2(1.68, 1.48), Vector2(1.32, 1.96), Vector2(0.76, 2.40), Vector2(0.20, 2.72)], Color(0.96, 0.88, 0.72, 1.0), 22, cr_rot, false, 0.16, 7.7)
	# 96 chùm rơm mảnh xõa rũ 3 tầng quanh cây rơm -> phá triệt để bóng dáng nhẵn mịn!
	for rs_i in 96:
		var tier := rs_i % 3
		var ra := float(rs_i) * 2.399 + rng.randf_range(-0.14, 0.14)
		var tier_ys: PackedFloat32Array = PackedFloat32Array([0.76, 1.42, 2.02])
		var tier_rs: PackedFloat32Array = PackedFloat32Array([1.54, 1.46, 0.98])
		var ry := tier_ys[tier] + rng.randf_range(-0.16, 0.16)
		var r_in := tier_rs[tier]
		var r_out := r_in + rng.randf_range(0.22, 0.48)
		var drop_r := rng.randf_range(0.32, 0.66)
		var sc_r := Color(0.95, 0.85, 0.65, 1.0).darkened(0.28 if tier == 2 else rng.randf_range(0.04, 0.18))
		KT._tru_noi(st_la, cr + Vector3(cos(ra) * r_in, ry, sin(ra) * r_in), cr + Vector3(cos(ra) * r_out, maxf(ry - drop_r, 0.04), sin(ra) * r_out), 0.034, 0.007, sc_r, 3)
	_than_huu_co(st_go, cr + Vector3(-0.04, 2.55, 0.0), cr + Vector3(0.14, 3.74, 0.10), 0.056, 0.036, Color(0.78, 0.72, 0.64), 7, 5, 0.048, 0.0, 88.0)

	# Mặt nước bóng trong bể nước xi măng (COLOR.a = 0.5 -> phản chiếu nước trong shader!)
	KT.hop(st_ct, Vector3(3.4, 0.56, -1.8), Vector3(1.86, 0.04, 0.58), Color(0.14, 0.22, 0.20, 0.5))

	# 3 bao cám gạo vải bố căng phồng nhăn nheo xếp nghiêng tự nhiên dưới chái tôn
	var bao_prof := [Vector2(0.24, 0.0), Vector2(0.37, 0.14), Vector2(0.35, 0.30), Vector2(0.15, 0.42), Vector2(0.21, 0.49)]
	_lathe_huu_co(st_ct, Vector3(6.60, 0.10, -1.05), bao_prof, Color(0.58, 0.48, 0.32, 0.0), 16, Basis.from_euler(Vector3(0.06, 0.4, -0.05)), false, 0.028, 11.1)
	_lathe_huu_co(st_ct, Vector3(7.14, 0.10, -0.45), bao_prof, Color(0.54, 0.44, 0.30, 0.0), 16, Basis.from_euler(Vector3(-0.08, 1.3, 0.06)), false, 0.028, 12.2)
	_lathe_huu_co(st_ct, Vector3(6.82, 0.44, -0.78), bao_prof, Color(0.60, 0.50, 0.34, 0.0), 16, Basis.from_euler(Vector3(0.16, 0.35, -0.14)), false, 0.030, 13.3)

	# Võng dù xanh rêu cũ vải mỏng lòng võng cong mềm 14 khúc + dây thừng treo 2 cột phải (x=5.4, z=0..2.5 — 0 thanh vuông dày!)
	var hm_col := Color(0.21, 0.26, 0.17, 0.0)
	KT._tru_noi(st_ct, Vector3(5.38, 1.66, 0.04), Vector3(5.35, 1.54, 0.26), 0.012, 0.012, Color(0.30, 0.25, 0.18, 0.0), 5)
	KT._tru_noi(st_ct, Vector3(5.38, 1.66, 2.46), Vector3(5.35, 1.54, 2.24), 0.012, 0.012, Color(0.30, 0.25, 0.18, 0.0), 5)
	var h_pts: Array = []
	for hi in 13:
		var fv := float(hi) / 12.0
		var sag := 4.0 * fv * (1.0 - fv) * 0.66
		var w_h := 0.28 * sin(fv * PI)
		var cy_h := 1.54 - sag
		var cz_h := lerpf(0.26, 2.24, fv)
		h_pts.append([Vector3(5.35 - w_h, cy_h + 0.08 * sin(fv * PI), cz_h), Vector3(5.35, cy_h - 0.04 * sin(fv * PI), cz_h), Vector3(5.35 + w_h, cy_h + 0.08 * sin(fv * PI), cz_h)])
	for hi in 12:
		var a0: Vector3 = h_pts[hi][0]; var a1: Vector3 = h_pts[hi][1]; var a2: Vector3 = h_pts[hi][2]
		var b0: Vector3 = h_pts[hi + 1][0]; var b1: Vector3 = h_pts[hi + 1][1]; var b2: Vector3 = h_pts[hi + 1][2]
		var nu := Vector3.UP
		_smooth_quad(st_ct, a0, a1, b1, b0, nu, nu, nu, nu, hm_col.lightened(0.06), hm_col.darkened(0.10), hm_col.darkened(0.10), hm_col.lightened(0.06))
		_smooth_quad(st_ct, a1, a2, b2, b1, nu, nu, nu, nu, hm_col.darkened(0.10), hm_col.lightened(0.06), hm_col.lightened(0.06), hm_col.darkened(0.10))

	# Ấm trà tích gốm nâu cũ, bình thủy đỏ sậm, 4 tách sứ & đĩa chuối/thốt nốt đặt thoải mái trên bàn trà
	_lathe_huu_co(st_ct, Vector3(4.38, 0.715, 3.62), [Vector2(0.065, 0.0), Vector2(0.105, 0.07), Vector2(0.102, 0.13), Vector2(0.068, 0.18), Vector2(0.025, 0.21)], Color(0.48, 0.20, 0.09, 0.0), 14, Basis.IDENTITY, false, 0.005, 1.5)
	KT._tru_noi(st_ct, Vector3(4.46, 0.80, 3.62), Vector3(4.57, 0.89, 3.62), 0.020, 0.012, Color(0.48, 0.20, 0.09, 0.0), 7)
	KT._tru_noi(st_ct, Vector3(4.30, 0.86, 3.62), Vector3(4.38, 0.96, 3.62), 0.012, 0.012, Color(0.36, 0.24, 0.12, 0.0), 6)
	_lathe_huu_co(st_ct, Vector3(4.06, 0.715, 3.45), [Vector2(0.072, 0.0), Vector2(0.075, 0.25), Vector2(0.064, 0.30), Vector2(0.050, 0.34)], Color(0.60, 0.14, 0.11, 0.0), 14, Basis.IDENTITY, true, 0.003, 2.5)
	for cup_p: Vector3 in [Vector3(4.65, 0.715, 3.48), Vector3(4.78, 0.715, 3.74), Vector3(4.24, 0.715, 3.84), Vector3(4.56, 0.715, 3.88)]:
		_lathe_huu_co(st_ct, cup_p, [Vector2(0.022, 0.0), Vector2(0.032, 0.03), Vector2(0.036, 0.062)], Color(0.84, 0.82, 0.76, 0.0), 10, Basis.IDENTITY, false, 0.002, cup_p.x)
	_lathe_huu_co(st_ct, Vector3(4.94, 0.715, 3.62), [Vector2(0.10, 0.0), Vector2(0.16, 0.028)], Color(0.78, 0.80, 0.78, 0.0), 14, Basis.IDENTITY, true, 0.004, 3.5)
	for fr_i in 5:
		var fa := float(fr_i) * 1.25
		_lathe_huu_co(st_ct, Vector3(4.94 + cos(fa) * 0.06, 0.735, 3.62 + sin(fa) * 0.06), [Vector2(0.018, 0.0), Vector2(0.042, 0.03), Vector2(0.028, 0.068)], Color(0.76, 0.64, 0.18, 0.0) if (fr_i % 2 == 0) else Color(0.24, 0.44, 0.16, 0.0), 9, Basis.IDENTITY, false, 0.004, float(fr_i))

	# 3 ghế nhựa miền Tây bo tròn cạnh phai màu bụi đất đặt xoay tự nhiên quanh bàn trà
	for gh_cfg in [[Vector3(3.52, 0.06, 3.68), Color(0.54, 0.17, 0.15, 0.0), 0.34], [Vector3(5.46, 0.06, 3.48), Color(0.18, 0.30, 0.48, 0.0), -0.52], [Vector3(4.90, 0.04, 4.78), Color(0.52, 0.17, 0.15, 0.0), 0.18]]:
		var gp: Vector3 = gh_cfg[0]
		var gc: Color = gh_cfg[1]
		var gb := Basis(Vector3.UP, float(gh_cfg[2]))
		_lathe_huu_co(st_ct, gp + Vector3(0, 0.335, 0), [Vector2(0.17, 0.0), Vector2(0.185, 0.018), Vector2(0.175, 0.040)], gc, 12, gb, true, 0.006, gp.x)
		for sx: float in [-0.11, 0.11]:
			for sz: float in [-0.11, 0.11]:
				KT._tru_noi(st_ct, gp + gb * Vector3(sx * 1.18, 0.0, sz * 1.18), gp + gb * Vector3(sx, 0.34, sz), 0.020, 0.016, gc.darkened(0.12), 5)

	# Trống Chhay-dăm Khmer dựng chắc tựa băng ghế + chổi chà + xô tôn xỉn màu + nắp gỗ cũ & gáo dừa trên 2 lu da bò
	var drum_rot := Basis.from_euler(Vector3(-0.14, 0.0, 0.10))
	var drum_base := Vector3(3.62, 0.13, 3.06)
	_lathe_huu_co(st_ct, drum_base, [Vector2(0.105, 0.0), Vector2(0.078, 0.12), Vector2(0.056, 0.34), Vector2(0.068, 0.54), Vector2(0.135, 0.72), Vector2(0.158, 0.86)], Color(0.46, 0.22, 0.09, 0.0), 18, drum_rot, false, 0.004, 4.1)
	_lathe_huu_co(st_ct, drum_base, [Vector2(0.142, 0.74), Vector2(0.164, 0.86), Vector2(0.158, 0.89)], Color(0.68, 0.14, 0.10, 0.0), 18, drum_rot, false, 0.004, 4.2)
	_lathe_huu_co(st_ct, drum_base, [Vector2(0.152, 0.88), Vector2(0.150, 0.905)], Color(0.82, 0.74, 0.58, 0.0), 18, drum_rot, true, 0.003, 4.3)
	_than_huu_co(st_ct, Vector3(4.92, 0.11, 2.74), Vector3(5.28, 1.56, 2.52), 0.017, 0.013, Color(0.50, 0.36, 0.18, 0.0), 6, 5, 0.025, 0.0, 4.5)
	for br_i in 12:
		var ba := float(br_i) * TAU / 12.0
		KT._tru_noi(st_ct, Vector3(4.90, 0.38, 2.75), Vector3(4.86 + cos(ba) * 0.14, 0.09, 2.76 + sin(ba) * 0.14), 0.012, 0.004, Color(0.48, 0.38, 0.19, 0.0), 4)
	_lathe_huu_co(st_ct, Vector3(5.05, 0.12, 2.38), [Vector2(0.135, 0.0), Vector2(0.185, 0.33), Vector2(0.195, 0.35)], Color(0.32, 0.34, 0.36, 0.0), 16, Basis.from_euler(Vector3(0.03, 0.0, -0.02)), false, 0.007, 4.8)
	_lathe_huu_co(st_ct, Vector3(5.55, 0.93, 2.55), [Vector2(0.34, 0.0), Vector2(0.34, 0.035)], Color(0.42, 0.28, 0.15, 0.0), 16, Basis.from_euler(Vector3(0.04, 0.5, -0.02)), true, 0.010, 5.1)
	_lathe_huu_co(st_ct, Vector3(6.42, 0.92, 2.80), [Vector2(0.34, 0.0), Vector2(0.34, 0.035)], Color(0.40, 0.26, 0.14, 0.0), 16, Basis.from_euler(Vector3(-0.03, 1.2, 0.04)), true, 0.010, 5.2)
	_than_huu_co(st_ct, Vector3(5.43, 0.99, 2.51), Vector3(5.77, 1.01, 2.63), 0.014, 0.011, Color(0.42, 0.27, 0.13, 0.0), 5, 4, 0.012, 0.0, 5.3)
	_lathe_huu_co(st_ct, Vector3(5.40, 0.96, 2.50), [Vector2(0.03, 0.0), Vector2(0.075, 0.04), Vector2(0.072, 0.075)], Color(0.28, 0.16, 0.08, 0.0), 12, Basis.IDENTITY, false, 0.005, 5.4)

	# LÒ BẾP 3 ÔNG TÁO ĐẤT NẶN GỒ GHỀ + THAN HỒNG PHÁT SÁNG + NỒI ÁM MUỘI ĐEN + 8 KHÚC CỦI TRÀM CONG (nền tro hòa mịn trong chuong_san_dat!)
	var lo_p := Vector3(6.65, 0.02, 3.55)
	for st_i in 3:
		var sa := float(st_i) * TAU / 3.0 + 0.4
		_lathe_huu_co(st_ct, lo_p + Vector3(cos(sa) * 0.24, 0.0, sin(sa) * 0.24), [Vector2(0.13, 0.0), Vector2(0.145, 0.10), Vector2(0.115, 0.22), Vector2(0.052, 0.29)], Color(0.28, 0.25, 0.22, 0.0), 12, Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), sa, rng.randf_range(-0.08, 0.08))), false, 0.024, float(st_i) * 2.5)
	# Đống than hồng phát sáng ấm (Color(0.92, 0.34, 0.06) kích hoạt emission nhẹ trong shader!)
	_lathe_huu_co(st_ct, lo_p + Vector3(0.0, 0.015, 0.0), [Vector2(0.24, 0.0), Vector2(0.20, 0.042), Vector2(0.08, 0.068)], Color(0.92, 0.34, 0.06, 0.0), 14, Basis.IDENTITY, false, 0.022, 6.4)
	_lathe_huu_co(st_ct, lo_p + Vector3(0.0, 0.22, 0.0), [Vector2(0.16, 0.0), Vector2(0.32, 0.12), Vector2(0.365, 0.26), Vector2(0.31, 0.39), Vector2(0.22, 0.45), Vector2(0.26, 0.49)], Color(0.14, 0.12, 0.11, 0.0), 20, Basis.IDENTITY, false, 0.008, 6.5)
	_lathe_huu_co(st_ct, lo_p + Vector3(0.02, 0.69, -0.01), [Vector2(0.25, 0.0), Vector2(0.18, 0.05), Vector2(0.04, 0.082)], Color(0.40, 0.21, 0.11, 0.0), 16, Basis.from_euler(Vector3(0.05, 0.4, -0.04)), false, 0.008, 6.6)
	# 2 thanh củi thò vào miệng bếp + 6 khúc củi tràm cong chất lộn xộn tự nhiên bên cạnh
	_than_huu_co(st_ct, lo_p + Vector3(0.08, 0.05, 0.06), lo_p + Vector3(0.54, 0.04, 0.38), 0.036, 0.042, Color(0.24, 0.16, 0.10, 0.0), 7, 4, 0.024, 0.0, 6.7)
	_than_huu_co(st_ct, lo_p + Vector3(-0.04, 0.05, 0.10), lo_p + Vector3(-0.34, 0.04, 0.56), 0.034, 0.040, Color(0.26, 0.17, 0.10, 0.0), 7, 4, 0.022, 0.0, 6.8)
	for ci in 6:
		var row_c := ci / 3
		var col_c := ci % 3
		var off_z := (col_c - 1) * 0.08 + rng.randf_range(-0.06, 0.06)
		var yaw_c := rng.randf_range(-0.18, 0.18)
		_than_huu_co(st_ct, Vector3(7.24 + float(col_c) * 0.12, 0.07 + float(row_c) * 0.095, 3.04 + off_z), Vector3(7.32 + float(col_c) * 0.12 + yaw_c, 0.07 + float(row_c) * 0.095, 3.94 + off_z), 0.054, 0.042, Color(0.34, 0.22, 0.12, 0.0), 8, 5, 0.032, 0.0, 7.0 + ci)

	# Xe bò gỗ bánh nan hoa cổ truyền Miền Tây (xoay 0.92 khoe trọn bánh nan hoa 10 căm + sàn ghép ván thô + bao lúa & 2 bó rơm!)
	var xb_c := Vector3(-7.65, 0.0, 2.05)
	var xb_b := Basis(Vector3.UP, 0.92)
	for xk in 4:
		var sx_p := lerpf(-0.46, 0.46, float(xk) / 3.0)
		_van_go_tho(st_go, xb_c + xb_b * Vector3(sx_p, 0.72, 0.0), Vector3(0.28, 0.085, 2.06), Color(0.92 - xk * 0.03, 0.88 - xk * 0.03, 0.84 - xk * 0.03), xb_b, 0.014, 110.0 + xk)
	for sx_x: float in [-0.58, 0.58]:
		_van_go_tho(st_go, xb_c + xb_b * Vector3(sx_x, 0.90, 0.0), Vector3(0.06, 0.16, 2.02), Color.WHITE, xb_b, 0.014, 115.0 + sx_x)
		_than_huu_co(st_go, xb_c + xb_b * Vector3(sx_x, 1.24, -1.0), xb_c + xb_b * Vector3(sx_x, 1.24, 1.0), 0.038, 0.035, Color.WHITE, 7, 5, 0.022, 0.0, 116.0 + sx_x)
		for rail_z: float in [-0.95, -0.48, 0.0, 0.48, 0.95]:
			_than_huu_co(st_go, xb_c + xb_b * Vector3(sx_x, 0.74, rail_z), xb_c + xb_b * Vector3(sx_x, 1.24, rail_z), 0.028, 0.024, Color.WHITE, 6, 3, 0.012, 0.0, rail_z * 3.0)
		_than_huu_co(st_go, xb_c + xb_b * Vector3(sx_x * 0.82, 0.72, 0.95), xb_c + xb_b * Vector3(sx_x * 0.65, 0.28, 2.75), 0.056, 0.044, Color.WHITE, 7, 6, 0.035, 0.0, 120.0 + sx_x)
		var wc := xb_c + xb_b * Vector3(sx_x * 1.22, 0.64, 0.0)
		_than_huu_co(st_go, wc + xb_b * Vector3(-0.10, 0.0, 0.0), wc + xb_b * Vector3(0.10, 0.0, 0.0), 0.118, 0.114, Color.WHITE, 12, 3, 0.004, 0.0, 122.0)
		var rim_n := 18
		for ri in rim_n:
			var a0 := float(ri) / float(rim_n) * TAU
			var a1 := float(ri + 1) / float(rim_n) * TAU
			var p0 := wc + xb_b * Vector3(0.0, cos(a0) * 0.62, sin(a0) * 0.62)
			var p1 := wc + xb_b * Vector3(0.0, cos(a1) * 0.62, sin(a1) * 0.62)
			KT._tru_noi(st_go, p0, p1, 0.044, 0.044, Color.WHITE, 6)
			KT._tru_noi(st_ct, wc + xb_b * Vector3(0.0, cos(a0) * 0.646, sin(a0) * 0.646), wc + xb_b * Vector3(0.0, cos(a1) * 0.646, sin(a1) * 0.646), 0.018, 0.018, Color(0.20, 0.17, 0.15, 0.0), 4)
		for sp_i in 10:
			var sa := float(sp_i) / 10.0 * TAU
			_than_huu_co(st_go, wc, wc + xb_b * Vector3(0.0, cos(sa) * 0.60, sin(sa) * 0.60), 0.025, 0.019, Color.WHITE, 6, 3, 0.008, 0.0, float(sp_i))
	_than_huu_co(st_go, xb_c + xb_b * Vector3(-0.82, 0.64, 0.0), xb_c + xb_b * Vector3(0.82, 0.64, 0.0), 0.054, 0.052, Color.WHITE, 7, 5, 0.014, 0.0, 125.0)
	var bale_p := [Vector2(0.22, 0.0), Vector2(0.31, 0.12), Vector2(0.29, 0.26), Vector2(0.20, 0.36)]
	_lathe_huu_co(st_la, xb_c + xb_b * Vector3(-0.22, 0.77, -0.35), bale_p, Color(0.92, 0.84, 0.66, 1.0), 14, Basis.from_euler(Vector3(0.06, 0.4, -0.05)), false, 0.036, 130.0)
	_lathe_huu_co(st_la, xb_c + xb_b * Vector3(0.24, 0.77, 0.15), bale_p, Color(0.88, 0.80, 0.62, 1.0), 14, Basis.from_euler(Vector3(-0.08, 1.2, 0.07)), false, 0.036, 131.0)
	_lathe_huu_co(st_ct, xb_c + xb_b * Vector3(-0.14, 0.77, 0.44), [Vector2(0.18, 0.0), Vector2(0.28, 0.14), Vector2(0.26, 0.32), Vector2(0.11, 0.44), Vector2(0.16, 0.50)], Color(0.58, 0.48, 0.33, 0.0), 14, Basis.from_euler(Vector3(0.10, 0.2, -0.06)), false, 0.028, 132.0)

	# 2 cái cày cổ truyền Miền Tây (lưỡi cày rèn cong gỉ sét bám bùn khô — 0 phải cục hộp xám!)
	for cay_cfg in [[Vector3(6.45, 0.14, 1.35), -0.35], [Vector3(-5.15, 0.04, 6.25), 1.25]]:
		var cp: Vector3 = cay_cfg[0]
		var cb := Basis(Vector3.UP, float(cay_cfg[1]))
		_than_huu_co(st_go, cp, cp + cb * Vector3(0.0, 0.72, -0.18), 0.046, 0.038, Color.WHITE, 7, 4, 0.022, 0.0, cp.x)
		_than_huu_co(st_go, cp + cb * Vector3(0.0, 0.72, -0.18), cp + cb * Vector3(0.0, 1.24, -0.34), 0.038, 0.028, Color.WHITE, 7, 4, 0.020, 0.0, cp.x + 1.0)
		_than_huu_co(st_go, cp + cb * Vector3(0.0, 0.52, -0.10), cp + cb * Vector3(0.0, 0.42, 0.65), 0.046, 0.040, Color.WHITE, 7, 4, 0.024, 0.0, cp.x + 2.0)
		_than_huu_co(st_go, cp + cb * Vector3(0.0, 0.42, 0.65), cp + cb * Vector3(0.0, 0.28, 1.48), 0.042, 0.034, Color.WHITE, 7, 4, 0.026, 0.0, cp.x + 3.0)
		_than_huu_co(st_go, cp + cb * Vector3(0.0, 0.08, 0.22), cp + cb * Vector3(0.0, 0.44, 0.55), 0.028, 0.026, Color.WHITE, 6, 3, 0.012, 0.0, cp.x + 4.0)
		# Lưỡi cày sắt rèn mũi nhọn & diệp cày cong bám bùn gỉ nâu sẫm
		var iron_col := Color(0.22, 0.16, 0.12, 0.0)
		_than_huu_co(st_ct, cp + cb * Vector3(0.0, 0.09, 0.14), cp + cb * Vector3(0.0, 0.03, 0.54), 0.065, 0.012, iron_col, 7, 4, 0.025, 0.0, cp.x + 6.0)
		_la_day_leo(st_ct, cp + cb * Vector3(0.04, 0.16, 0.22), 0.30, iron_col.lightened(0.04), cb * Basis.from_euler(Vector3(0.55, 0.35, -0.65)))

	# 3 bó rơm sợi thật (st_la) buộc dây lạt + 2 thúng tre đan chứa cỏ voi dịu màu
	var br_idx := 0
	for br_p: Vector3 in [Vector3(-5.85, 0.22, 0.45), Vector3(-6.12, 0.22, -0.28), Vector3(-5.98, 0.54, 0.08)]:
		br_idx += 1
		var bro := Basis.from_euler(Vector3(rng.randf_range(-0.14, 0.14), float(br_idx) * 1.1, rng.randf_range(-0.14, 0.14)))
		_lathe_huu_co(st_la, br_p - Vector3(0, 0.16, 0), [Vector2(0.24, 0.0), Vector2(0.31, 0.10), Vector2(0.22, 0.18), Vector2(0.30, 0.26), Vector2(0.23, 0.35)], Color(0.94, 0.85, 0.65, 1.0), 14, bro, false, 0.040, float(br_idx) * 3.1)
		_lathe_huu_co(st_ct, br_p - Vector3(0, 0.02, 0), [Vector2(0.24, 0.0), Vector2(0.24, 0.045)], Color(0.30, 0.19, 0.10, 0.0), 12, bro, false, 0.010, float(br_idx))
		for ws in 8:
			var wa := float(ws) * 0.78 + float(br_idx)
			KT._tru_noi(st_la, br_p + Vector3(cos(wa) * 0.20, 0.0, sin(wa) * 0.20), br_p + Vector3(cos(wa) * 0.44, rng.randf_range(-0.12, 0.14), sin(wa) * 0.44), 0.016, 0.004, Color(0.90, 0.80, 0.60, 1.0), 3)
	for th_p: Vector3 in [Vector3(-3.05, 0.12, 2.95), Vector3(2.85, 0.12, 2.95)]:
		_lathe_huu_co(st_ct, th_p, [Vector2(0.21, 0.0), Vector2(0.28, 0.12), Vector2(0.34, 0.26), Vector2(0.35, 0.29)], Color(0.56, 0.44, 0.24, 0.0), 14, Basis.from_euler(Vector3(0.03, th_p.x, -0.02)), false, 0.012, th_p.x)
		for g_k in 12:
			var ga := float(g_k) * 0.54 + th_p.x
			var g_len := rng.randf_range(0.32, 0.46)
			var gc := Color(0.18, 0.36, 0.11, 0.0).lerp(Color(0.38, 0.36, 0.14, 0.0), (g_k % 3) * 0.16)
			KT._tru_noi(st_ct, th_p + Vector3(0.0, 0.18, 0.0), th_p + Vector3(cos(ga) * g_len, 0.40 + (g_k % 2) * 0.08, sin(ga) * g_len), 0.026, 0.008, gc, 4)

	# Phụ kiện treo cột hiên: dời 2 nón lá & vòng cổ cà-tha sang cột bên (-5.4 & -1.8) để 2 Cờ Lưu Niệm Giải Nhất nổi bật 100%!
	for nl_p: Vector3 in [Vector3(-5.40, 1.88, 2.66), Vector3(-1.80, 1.98, 2.66)]:
		_lathe_huu_co(st_ct, nl_p, [Vector2(0.22, 0.0), Vector2(0.13, 0.09), Vector2(0.02, 0.20)], Color(0.72, 0.64, 0.44, 0.0), 14, Basis.from_euler(Vector3(0.12, nl_p.x, -0.08)), false, 0.008, nl_p.x)
	for dc_p: Vector3 in [Vector3(-1.80, 1.56, 2.64), Vector3(1.80, 1.48, 2.64)]:
		_lathe_huu_co(st_ct, dc_p, [Vector2(0.13, 0.0), Vector2(0.15, 0.045), Vector2(0.13, 0.09)], Color(0.64, 0.54, 0.34, 0.0), 12, Basis.from_euler(Vector3(0.2, 0.0, 0.1)), false, 0.012, dc_p.x)
	_lathe_huu_co(st_ct, Vector3(-1.80, 1.84, 2.66), [Vector2(0.11, 0.0), Vector2(0.14, 0.07), Vector2(0.11, 0.14)], Color(0.66, 0.15, 0.11, 0.0), 12, Basis.IDENTITY, false, 0.008, 9.1)
	_lathe_huu_co(st_ct, Vector3(-1.80, 1.72, 2.70), [Vector2(0.056, 0.0), Vector2(0.044, 0.055), Vector2(0.026, 0.10)], Color(0.78, 0.62, 0.20, 0.0), 12, Basis.IDENTITY, false, 0.003, 9.2)
	_van_go_tho(st_ct, Vector3(-5.50, 1.56, -0.45), Vector3(0.05, 0.58, 0.42), Color(0.60, 0.18, 0.16, 0.0), Basis.from_euler(Vector3(0.0, 0.0, 0.08)), 0.032, 9.3)
	_van_go_tho(st_ct, Vector3(-5.50, 1.56, 0.85), Vector3(0.05, 0.58, 0.42), Color(0.18, 0.24, 0.34, 0.0), Basis.from_euler(Vector3(0.0, 0.0, -0.06)), 0.032, 9.4)
	for g_i in 4:
		var gx := 1.95 + float(g_i) * 0.05
		_than_huu_co(st_ct, Vector3(gx, 0.14, 2.68), Vector3(1.86 + float(g_i) * 0.02, 1.68, 2.52), 0.017, 0.012, Color(0.48, 0.32, 0.15, 0.0), 5, 4, 0.020, 0.0, float(g_i))

	# 4 chậu hoa vạn thọ đất nung phong hóa (tán lá rậm + bông cánh xòe cam đất dịu, 0 bóng đèn vàng chói!)
	var ch_idx := 0
	for ch_p: Vector3 in [Vector3(-5.68, 0.07, 3.18), Vector3(-2.35, 0.09, 2.86), Vector3(2.42, 0.09, 2.86), Vector3(5.68, 0.07, 3.18)]:
		ch_idx += 1
		var ch_rot := Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), float(ch_idx), rng.randf_range(-0.05, 0.05)))
		_lathe_huu_co(st_lu, ch_p, [Vector2(0.145, 0.0), Vector2(0.185, 0.12), Vector2(0.215, 0.24), Vector2(0.23, 0.28)], Color.WHITE, 14, ch_rot, false, 0.008, float(ch_idx) * 2.1)
		for li in 18:
			var la := float(li) * 0.35 + float(ch_idx)
			var lr := 0.08 + (li % 3) * 0.055
			var l_top := ch_p + Vector3(cos(la) * lr * 1.5, 0.38 + (li % 3) * 0.06, sin(la) * lr * 1.5)
			KT._tru_noi(st_ct, ch_p + Vector3(0.0, 0.22, 0.0), l_top, 0.012, 0.005, Color(0.14, 0.26, 0.09, 0.0), 4)
			_la_day_leo(st_ct, l_top, rng.randf_range(0.09, 0.14), Color(0.15, 0.29, 0.09, 0.0), Basis.from_euler(Vector3(0.35, la, rng.randf_range(-0.3, 0.3))))
		for fi in 12:
			var fa := float(fi) * 2.399 + float(ch_idx)
			var fr := 0.04 + sqrt(float(fi) / 12.0) * 0.14
			var fy := 0.43 + (1.0 - fr * 3.0) * 0.11 + rng.randf_range(-0.03, 0.03)
			var fcol := Color(0.74, 0.40, 0.05, 0.0) if (fi % 3 != 0) else Color(0.68, 0.26, 0.04, 0.0)
			var fpos := ch_p + Vector3(cos(fa) * fr, fy, sin(fa) * fr)
			for pt_k in 3:
				_la_day_leo(st_ct, fpos, 0.065, fcol, Basis.from_euler(Vector3(0.45, fa + float(pt_k) * 2.1, 0.25)))

	# Dây leo hoa giấy thân gỗ xoắn + chùm lá xanh rậm & cụm cánh hoa giấy đỏ tím bám sát thân dây (0 chấm hồng bay lơ lửng!)
	for hg_x: float in [-5.45, 5.45]:
		var sgn_hg := -1.0 if hg_x < 0.0 else 1.0
		var prev_hg := Vector3(hg_x + sgn_hg * 0.14, 0.10, 2.38)
		for vi in 10:
			var vf := float(vi + 1) / 10.0
			var va := vf * 5.2 + (0.0 if sgn_hg < 0.0 else 2.1)
			var cur_hg := Vector3(hg_x + cos(va) * 0.13, lerpf(0.12, 2.55, vf), 2.40 + sin(va) * 0.11)
			_than_huu_co(st_go, prev_hg, cur_hg, 0.024 * (1.1 - vf * 0.4), 0.018 * (1.1 - vf * 0.4), Color(0.76, 0.72, 0.66), 5, 3, 0.018, 0.0, vf * 7.0)
			prev_hg = cur_hg
			if vi >= 3:
				for cl in 5:
					var ca := va + float(cl) * 1.25
					var cp_b := cur_hg + Vector3(cos(ca) * rng.randf_range(0.05, 0.15), rng.randf_range(-0.06, 0.08), sin(ca) * rng.randf_range(0.04, 0.13))
					var is_fl := (vi >= 5 and cl % 2 == 0)
					var bcol := Color(0.58, 0.14, 0.26, 0.0) if is_fl else Color(0.14, 0.28, 0.09, 0.0)
					_la_day_leo(st_ct, cp_b, rng.randf_range(0.10, 0.16), bcol, Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), ca, rng.randf_range(-0.5, 0.5))))

	# Dây thừng võng treo cờ đuôi nheo vải phai màu lễ hội + 2 đèn lồng tròn mềm hai bên bảng tên (khớp đúng cao độ bảng tên mới!)
	var co_cols := [Color(0.68, 0.16, 0.12, 0.0), Color(0.80, 0.62, 0.16, 0.0), Color(0.18, 0.34, 0.60, 0.0), Color(0.18, 0.44, 0.20, 0.0)]
	for side_f: float in [-1.0, 1.0]:
		var x_a := side_f * 2.28
		var x_b := side_f * 6.05
		var p_prev := Vector3(x_a, 2.24, 3.68)
		for fk in range(1, 9):
			var fu := float(fk) / 8.0
			var fx := lerpf(x_a, x_b, fu)
			var fy := 2.24 - sin(fu * PI) * 0.16
			var p_cur := Vector3(fx, fy, 3.68)
			KT._tru_noi(st_ct, p_prev, p_cur, 0.008, 0.008, Color(0.24, 0.20, 0.16, 0.0), 4)
			if fk < 8:
				var f_sw := rng.randf_range(-0.18, 0.18)
				var f_pt := p_cur + Vector3(f_sw * 0.35, -0.26, 0.05 + f_sw * 0.25)
				var fc: Color = co_cols[(fk + (0 if side_f < 0.0 else 2)) % 4]
				var fn := Vector3(0.0, 0.0, 1.0)
				st_ct.set_color(fc); st_ct.set_normal(fn)
				st_ct.add_vertex(p_cur + Vector3(-0.10, 0.0, 0.0)); st_ct.add_vertex(p_cur + Vector3(0.10, 0.0, 0.0)); st_ct.add_vertex(f_pt)
			p_prev = p_cur
	for dl_x: float in [-2.32, 2.32]:
		var dl_rot := Basis.from_euler(Vector3(0.02, 0.0, 0.03 if dl_x < 0.0 else -0.03))
		KT._tru_noi(st_ct, Vector3(dl_x, 2.42, 3.74), Vector3(dl_x, 2.26, 3.74), 0.008, 0.008, Color(0.18, 0.13, 0.08, 0.0), 5)
		_lathe_huu_co(st_ct, Vector3(dl_x, 1.98, 3.74), [Vector2(0.085, 0.0), Vector2(0.148, 0.05), Vector2(0.172, 0.12), Vector2(0.172, 0.17), Vector2(0.145, 0.23), Vector2(0.085, 0.27)], Color(0.74, 0.16, 0.09, 0.0), 16, dl_rot, false, 0.004, dl_x)
		_lathe_huu_co(st_ct, Vector3(dl_x, 2.24, 3.74), [Vector2(0.092, 0.0), Vector2(0.092, 0.028)], Color(0.76, 0.58, 0.18, 0.0), 14, dl_rot, true, 0.002, dl_x)
		_lathe_huu_co(st_ct, Vector3(dl_x, 1.96, 3.74), [Vector2(0.092, 0.0), Vector2(0.092, 0.028)], Color(0.76, 0.58, 0.18, 0.0), 14, dl_rot, false, 0.002, dl_x)
		KT._tru_noi(st_ct, Vector3(dl_x, 1.96, 3.74), Vector3(dl_x, 1.80, 3.74), 0.018, 0.008, Color(0.76, 0.58, 0.16, 0.0), 6)

	# Đánh chỉ mục hàn đỉnh (~3x ít vertex shader) + tự sinh Mesh LOD & Shadow Mesh cho 53k tam giác chuồng bò!
	var im := ImporterMesh.new()
	var sts := [st_bt, st_go, st_tre, st_la, st_ton, st_ct, st_lu]
	var mat_ids := [0, 1, 2, 3, 4, 6, 5]
	for si in sts.size():
		var st_i: SurfaceTool = sts[si]
		st_i.index()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st_i.commit_to_arrays(), [], {}, mat_chuong_mien_tay(mat_ids[si]))
	im.generate_lods(25.0, 60.0, [])
	_m_chuong_mesh = im.get_mesh()
	return _m_chuong_mesh


## Cổng Tam Quan Khmer 3 mái cong + tường rào chóp vàng bao quanh sân chùa (ngói Khmer đậm + tường vữa phong hoá thật).
static func tam_quan_va_tuong_chua() -> ArrayMesh:
	var st := _st()
	var hx := 34.0
	var hz := 28.0
	KT.hop(st, Vector3(0, 0.95, -hz), Vector3(hx * 2.0, 1.9, 0.38), KT.KEM)
	KT.hop(st, Vector3(0, 1.95, -hz), Vector3(hx * 2.0, 0.18, 0.56), KT.DO_MAI)
	KT.hop(st, Vector3(-hx, 0.95, 0), Vector3(0.38, 1.9, hz * 2.0), KT.KEM)
	KT.hop(st, Vector3(-hx, 1.95, 0), Vector3(0.56, 0.18, hz * 2.0), KT.DO_MAI)
	KT.hop(st, Vector3(hx, 0.95, 0), Vector3(0.38, 1.9, hz * 2.0), KT.KEM)
	KT.hop(st, Vector3(hx, 1.95, 0), Vector3(0.56, 0.18, hz * 2.0), KT.DO_MAI)
	KT.hop(st, Vector3(-19.5, 0.95, hz), Vector3(29.0, 1.9, 0.38), KT.KEM)
	KT.hop(st, Vector3(-19.5, 1.95, hz), Vector3(29.0, 0.18, 0.56), KT.DO_MAI)
	KT.hop(st, Vector3(19.5, 0.95, hz), Vector3(29.0, 1.9, 0.38), KT.KEM)
	KT.hop(st, Vector3(19.5, 1.95, hz), Vector3(29.0, 0.18, 0.56), KT.DO_MAI)
	for x in range(-32, 33, 8):
		for sz: float in [-1.0, 1.0]:
			if sz > 0 and absf(x) < 6:
				continue
			KT.hop(st, Vector3(x, 0.22, sz * hz), Vector3(0.95, 0.44, 0.95), KT.TRANG)
			KT.hop(st, Vector3(x, 1.25, sz * hz), Vector3(0.68, 2.3, 0.68), KT.TRANG)
			KT.tru(st, Vector3(x, 2.4, sz * hz), 0.85, 0.38, KT.VANG, 8, 0.02)
	for z in range(-24, 25, 8):
		for sx: float in [-1.0, 1.0]:
			KT.hop(st, Vector3(sx * hx, 0.22, z), Vector3(0.95, 0.44, 0.95), KT.TRANG)
			KT.hop(st, Vector3(sx * hx, 1.25, z), Vector3(0.68, 2.3, 0.68), KT.TRANG)
			KT.tru(st, Vector3(sx * hx, 2.4, z), 0.85, 0.38, KT.VANG, 8, 0.02)
	for sx: float in [-4.8, -2.2, 2.2, 4.8]:
		var cao_tru := 5.6 if absf(sx) < 3.0 else 4.2
		KT.hop(st, Vector3(sx, 0.32, hz), Vector3(1.25, 0.64, 1.25), KT.TRANG)
		KT.tru(st, Vector3(sx, 0.64, hz), cao_tru - 0.64, 0.44, Color(0.76, 0.16, 0.08, 0.0), 10, 0.38)
		KT.tru(st, Vector3(sx, cao_tru - 0.25, hz), 0.42, 0.38, KT.VANG, 10, 0.62)
	KT.hop(st, Vector3(0, 5.2, hz), Vector3(5.6, 1.15, 1.15), KT.DO_MAI)
	KT.hop(st, Vector3(-3.5, 3.9, hz), Vector3(3.0, 0.78, 0.88), KT.DO_MAI)
	KT.hop(st, Vector3(3.5, 3.9, hz), Vector3(3.0, 0.78, 0.88), KT.DO_MAI)
	KT.mai(st, Vector3(0, 5.8, hz), 2.8, 6.8, 2.1, KT.DO_MAI, KT.VANG, true)
	KT.mai(st, Vector3(0, 7.1, hz), 2.0, 4.4, 1.9, KT.CAM_MAI, KT.VANG, true)
	KT.tru(st, Vector3(0, 9.0, hz), 2.5, 0.40, KT.VANG, 10, 0.02)
	KT.mai(st, Vector3(-3.5, 4.35, hz), 2.2, 3.4, 1.3, KT.CAM_MAI, KT.VANG, true)
	KT.mai(st, Vector3(3.5, 4.35, hz), 2.2, 3.4, 1.3, KT.CAM_MAI, KT.VANG, true)
	return _xong(st)


## Quán nước giải khát ven đường mùa lễ hội Đua Bò (khung tre thật + mái lá dừa/vải cotton PBR + quầy gỗ).
static func quan_nuoc(mau_mai: Color) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st_tre := _st()
	for x: float in [-2.2, 2.2]:
		KT.tru(st_tre, Vector3(x, -0.25, -1.6), 2.60, 0.058, Color.WHITE, 7)
		KT.tru(st_tre, Vector3(x, -0.25, 1.6), 3.10, 0.058, Color.WHITE, 7)
	KT._tru_noi(st_tre, Vector3(-2.3, 2.35, -1.6), Vector3(2.3, 2.35, -1.6), 0.042, 0.042, Color.WHITE, 6)
	KT._tru_noi(st_tre, Vector3(-2.3, 2.85, 1.6), Vector3(2.3, 2.85, 1.6), 0.042, 0.042, Color.WHITE, 6)
	st_tre.commit(mesh)
	mesh.surface_set_material(0, mat_tre())

	var st_mai := _st()
	var b_mai := Basis(Vector3.RIGHT, deg_to_rad(-11.0))
	var m_diu := mau_mai.lerp(Color(0.45, 0.43, 0.40), 0.22)
	KT.hop(st_mai, Vector3(0, 2.68, 0.0), Vector3(5.3, 0.08, 4.1), m_diu, b_mai)
	st_mai.commit(mesh)
	mesh.surface_set_material(1, KT.vat_lieu_bat_rap())

	var st_do := _st()
	KT.hop(st_do, Vector3(-1.2, 0.48, -0.7), Vector3(1.8, 0.95, 0.65), KT.GO)
	KT.hop(st_do, Vector3(1.1, 0.38, 0.6), Vector3(1.1, 0.72, 0.75), Color(0.14, 0.46, 0.76, 0.0))
	for gx: float in [0.4, 1.8]:
		KT.hop(st_do, Vector3(gx, 0.24, 0.6), Vector3(0.36, 0.46, 0.36), Color(0.76, 0.14, 0.10, 0.0))
	st_do.commit(mesh)
	mesh.surface_set_material(2, vl())
	return mesh


## Ụ rơm vàng nông thôn An Giang (18 cạnh bo tròn tự nhiên nhiều tầng + cọc tre đỉnh, dùng vật liệu rơm/lá dừa PBR).
static func u_rom() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := _st()
	KT.tru(st, Vector3(0, -0.15, 0), 0.85, 1.38, Color.WHITE, 18, 1.52)
	KT.tru(st, Vector3(0, 0.70, 0), 0.75, 1.52, Color.WHITE, 18, 1.34)
	KT.tru(st, Vector3(0, 1.45, 0), 0.68, 1.34, Color.WHITE, 18, 0.78)
	KT.tru(st, Vector3(0, 2.13, 0), 0.52, 0.78, Color.WHITE, 18, 0.10)
	st.commit(mesh)
	mesh.surface_set_material(0, mat_mai_la())

	var st_c := _st()
	KT.tru(st_c, Vector3(0, 2.50, 0), 0.80, 0.042, Color.WHITE, 6)
	st_c.commit(mesh)
	mesh.surface_set_material(1, mat_tre())
	return mesh


## Cột điện bê tông ly tâm phong hoá nông thôn miền Tây (+ tùy chọn loa phóng thanh lễ hội).
static func cot_dien(co_loa := false) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st_bt := _st()
	KT.tru(st_bt, Vector3(0, -0.30, 0), 8.9, 0.16, Color.WHITE, 8, 0.095)
	st_bt.commit(mesh)
	mesh.surface_set_material(0, mat_be_tong())

	var st_pk := _st()
	KT.hop(st_pk, Vector3(0, 7.9, 0), Vector3(1.65, 0.08, 0.08), Color(0.32, 0.33, 0.35, 0.25))
	KT.hop(st_pk, Vector3(0, 7.2, 0), Vector3(1.25, 0.07, 0.07), Color(0.32, 0.33, 0.35, 0.25))
	for x: float in [-0.72, 0.0, 0.72]:
		KT.tru(st_pk, Vector3(x, 7.94, 0), 0.16, 0.055, KT.TRANG, 6)
	if co_loa:
		for s: float in [-1.0, 1.0]:
			var b := Basis(Vector3.FORWARD, s * deg_to_rad(72.0))
			KT.hop(st_pk, Vector3(s * 0.32, 6.4, 0), Vector3(0.36, 0.42, 0.36), KT.TRANG, b)
	st_pk.commit(mesh)
	mesh.surface_set_material(1, vl())
	return mesh


## Hàng rào tre mộc nông thôn dùng vật liệu tre thật PBR (cọc tre hơi nghiêng, cao thấp tự nhiên + dây mây buộc).
static func hang_rao_tre() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := _st()
	var xs := [-2.85, -1.45, -0.05, 1.40, 2.82]
	var hs := [1.14, 1.02, 1.24, 1.08, 1.18]
	var leans := [0.07, -0.05, 0.04, -0.08, 0.05]
	for i in xs.size():
		KT._tru_noi(st, Vector3(xs[i], -0.18, 0.0), Vector3(xs[i] + leans[i], hs[i], leans[i] * 0.6), 0.048, 0.038, Color.WHITE, 7)
	KT._tru_noi(st, Vector3(-3.0, 0.40, 0.04), Vector3(3.0, 0.44, -0.02), 0.028, 0.026, Color.WHITE, 6)
	KT._tru_noi(st, Vector3(-3.0, 0.86, -0.02), Vector3(3.0, 0.82, 0.04), 0.028, 0.026, Color.WHITE, 6)
	st.commit(mesh)
	mesh.surface_set_material(0, mat_tre())
	return mesh


## Khán đài gỗ mộc miền Tây (trụ gỗ tròn + giằng chéo + lan can sau + ván ốp hồi + bạt diềm vải PBR đỏ-vàng lượn sóng + mái ngói Khmer).
static func khan_dai_an_giang(dai := 40.0) -> Array:
	var mesh := ArrayMesh.new()
	var st := _st()
	var ghe := []
	var GO_SAN := Color(0.42, 0.30, 0.18, 0.5)
	var GO_TRU := Color(0.28, 0.18, 0.10, 0.5)
	var BAT_DO := Color(0.68, 0.16, 0.11, 1.0)
	var BAT_VANG := Color(0.84, 0.66, 0.18, 1.0)
	for i in 5:
		var h := 0.52 + i * 0.44
		var x := -float(i) * 1.02
		KT.hop(st, Vector3(x, h, 0), Vector3(0.68, 0.08, dai), GO_SAN.darkened(0.04 * (i % 2)))
		KT.hop(st, Vector3(x + 0.25, h - 0.24, 0), Vector3(0.42, 0.06, dai), GO_SAN.darkened(0.12))
		for zi in range(-4, 5):
			KT.tru(st, Vector3(x, -0.45, zi * dai / 8.4), h + 0.48, 0.075, GO_TRU, 7)
		var z := -dai * 0.5 + 0.9
		while z < dai * 0.5 - 0.8:
			ghe.append(Vector3(x, h + 0.04, z))
			z += 0.72
	KT._tru_noi(st, Vector3(0.55, 1.05, -dai * 0.5), Vector3(0.55, 1.05, dai * 0.5), 0.045, 0.045, GO_TRU, 8)
	KT._tru_noi(st, Vector3(-4.65, 3.10, -dai * 0.5), Vector3(-4.65, 3.10, dai * 0.5), 0.045, 0.045, GO_TRU, 8)
	KT._tru_noi(st, Vector3(-4.65, 2.68, -dai * 0.5), Vector3(-4.65, 2.68, dai * 0.5), 0.032, 0.032, GO_TRU, 7)
	for sz_end: float in [-1.0, 1.0]:
		var ze := sz_end * (dai * 0.5 + 0.04)
		KT._quad(st, Vector3(0.55, -0.35, ze), Vector3(-4.65, -0.35, ze), Vector3(-4.65, 2.45, ze), Vector3(0.55, 0.85, ze), GO_TRU.lightened(0.05), Vector3(0, 0, sz_end))
	for zi in range(-3, 3):
		var z0 := zi * dai / 6.4
		var z1 := (zi + 1) * dai / 6.4
		KT._tru_noi(st, Vector3(-4.8, 0.15, z0), Vector3(-4.8, 2.45, z1), 0.042, 0.042, GO_TRU, 6)
		KT._tru_noi(st, Vector3(-4.8, 2.45, z0), Vector3(-4.8, 0.15, z1), 0.042, 0.042, GO_TRU, 6)
		KT._tru_noi(st, Vector3(-2.1, 0.15, z0), Vector3(-2.1, 1.45, z1), 0.036, 0.036, GO_TRU, 6)
	for zi in range(-3, 4):
		for x: float in [0.55, -4.8]:
			KT.tru(st, Vector3(x, -0.45, zi * dai / 6.4), 5.95, 0.11, GO_TRU, 8)
	KT.mai(st, Vector3(-2.1, 5.4, 0), dai + 2.4, 7.6, 2.3, KT.CAM_MAI, KT.VANG, true)
	st.commit(mesh)
	mesh.surface_set_material(0, vl())

	var st_bat := _st()
	var seg_b := 20
	for k in seg_b:
		var z0 := -dai * 0.5 + dai * k / seg_b
		var z1 := -dai * 0.5 + dai * (k + 1) / seg_b
		var sag0 := 0.14 * absf(sin(PI * k * 0.5))
		var sag1 := 0.14 * absf(sin(PI * (k + 1) * 0.5))
		var c_bat := BAT_DO if k % 2 == 0 else BAT_VANG
		KT._quad(st_bat, Vector3(0.58, 1.02, z0), Vector3(0.58, 1.02, z1), Vector3(0.58, 0.42 - sag1, z1), Vector3(0.58, 0.42 - sag0, z0), c_bat, Vector3.RIGHT)
		KT._quad(st_bat, Vector3(0.56, 1.02, z1), Vector3(0.56, 1.02, z0), Vector3(0.56, 0.42 - sag0, z0), Vector3(0.56, 0.42 - sag1, z1), c_bat.darkened(0.25), Vector3.LEFT)
	st_bat.commit(mesh)
	mesh.surface_set_material(1, KT.vat_lieu_bat_rap())

	# Băng-rôn ngang "Lễ Hội Đua Bò 8 Núi · Tỉnh Mèo" treo sát mép diềm mái ngoài (tỉ lệ chuẩn 6.4:1!)
	var st_bn := _st()
	var bx := 1.82
	var by0 := 4.02
	var by1 := 5.42
	var bz := 4.48
	# Nhìn từ +X vào khán đài: trái là +Z (u=0), phải là -Z (u=1) -> chữ đọc xuôi chuẩn tiếng Việt!
	var q0 := Vector3(bx, by0, bz)
	var q1 := Vector3(bx, by0, -bz)
	var q2 := Vector3(bx, by1, -bz)
	var q3 := Vector3(bx, by1, bz)
	for v in [[q0, Vector2(0, 1)], [q1, Vector2(1, 1)], [q2, Vector2(1, 0)], [q0, Vector2(0, 1)], [q2, Vector2(1, 0)], [q3, Vector2(0, 0)]]:
		st_bn.set_normal(Vector3.RIGHT)
		st_bn.set_uv(v[1])
		st_bn.add_vertex(v[0])
	st_bn.commit(mesh)
	mesh.surface_set_material(2, mat_banner())
	return [mesh, ghe]


## Bàn thờ Ông Thiên đặc trưng 100% trước sân nhà miền Tây – An Giang (trụ bê tông, miếu mái ngói đỏ, lư hương đỏ).
static func ban_tho_ong_thien() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st_bt := _st()
	KT.hop(st_bt, Vector3(0, 0.08, 0), Vector3(0.56, 0.24, 0.56), Color.WHITE)
	KT.hop(st_bt, Vector3(0, 0.72, 0), Vector3(0.20, 1.15, 0.20), Color.WHITE)
	KT.hop(st_bt, Vector3(0, 1.32, 0), Vector3(0.58, 0.09, 0.54), Color.WHITE)
	st_bt.commit(mesh)
	mesh.surface_set_material(0, mat_be_tong())

	var st_am := _st()
	KT.hop(st_am, Vector3(0, 1.54, -0.18), Vector3(0.46, 0.36, 0.07), KT.TRANG)
	for sx: float in [-0.21, 0.21]:
		KT.hop(st_am, Vector3(sx, 1.54, -0.02), Vector3(0.06, 0.36, 0.36), KT.TRANG)
	KT.tru(st_am, Vector3(0, 1.36, 0.06), 0.14, 0.075, Color(0.76, 0.12, 0.08, 0.0), 8, 0.09)
	KT.mai(st_am, Vector3(0, 1.72, -0.02), 0.56, 0.68, 0.24, KT.DO_MAI, KT.VANG, false, KT.VANG)
	st_am.commit(mesh)
	mesh.surface_set_material(1, vl())
	return mesh


## Xe máy nông thôn miền Tây (Honda Dream/Cub 2 vật liệu PBR phủ bụi đất: lốp tròn 18 cạnh rỗng lòng căm inox, vè chắn bùn cong, yên bo mềm, yếm cong, đèn tròn, phuộc lò xo & baga sau!).
static func xe_may_mien_tay(mau_xe: Color) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st_den := _st()
	var LOP := Color(0.08, 0.075, 0.072)
	var LOP_BUI := Color(0.18, 0.15, 0.11)
	var YEN := Color(0.11, 0.095, 0.085)
	var MAY := Color(0.22, 0.21, 0.20)
	# 2 bánh lốp cao su hình xuyến (torus 18 đoạn tròn mượt có rỗng lòng giữa — 0 còn trụ phẳng 10 cạnh!)
	for bz: float in [-0.62, 0.62]:
		var seg_t := 18
		for ti in seg_t:
			var a0 := float(ti) / float(seg_t) * TAU
			var a1 := float(ti + 1) / float(seg_t) * TAU
			var p0 := Vector3(0.0, 0.27 + cos(a0) * 0.235, bz + sin(a0) * 0.235)
			var p1 := Vector3(0.0, 0.27 + cos(a1) * 0.235, bz + sin(a1) * 0.235)
			var t_col := LOP_BUI if (p0.y < 0.16) else LOP
			KT._tru_noi(st_den, p0, p1, 0.046, 0.046, t_col, 7)
	# Yên da bo cong thuôn 4 khúc + lốc máy & gác chân + tay lái cong + bao tay + 2 gương tròn + chân chống nghiêng
	_than_huu_co(st_den, Vector3(0, 0.72, -0.12), Vector3(0, 0.76, 0.56), 0.115, 0.095, YEN, 10, 5, 0.025, 0.0, 1.0)
	_lathe_huu_co(st_den, Vector3(0, 0.28, -0.04), [Vector2(0.09, 0.0), Vector2(0.12, 0.09), Vector2(0.10, 0.21), Vector2(0.06, 0.25)], MAY, 10, Basis.from_euler(Vector3(0.4, 0.0, 0.0)), true, 0.006, 2.0)
	KT._tru_noi(st_den, Vector3(-0.22, 0.28, -0.10), Vector3(0.22, 0.28, -0.10), 0.016, 0.016, LOP, 6)
	KT._tru_noi(st_den, Vector3(-0.34, 0.94, -0.36), Vector3(-0.10, 0.96, -0.44), 0.018, 0.015, LOP, 6)
	KT._tru_noi(st_den, Vector3(0.34, 0.94, -0.36), Vector3(0.10, 0.96, -0.44), 0.018, 0.015, LOP, 6)
	for sx: float in [-1.0, 1.0]:
		KT._tru_noi(st_den, Vector3(sx * 0.18, 0.97, -0.42), Vector3(sx * 0.27, 1.13, -0.38), 0.006, 0.006, MAY, 5)
		_lathe_huu_co(st_den, Vector3(sx * 0.28, 1.14, -0.38), [Vector2(0.042, 0.0), Vector2(0.042, 0.016)], LOP, 10, Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0)), true, 0.001, sx)
	KT._tru_noi(st_den, Vector3(-0.08, 0.26, 0.12), Vector3(-0.26, 0.0, 0.16), 0.013, 0.010, LOP, 5)
	st_den.commit(mesh)
	var mat_den := StandardMaterial3D.new()
	mat_den.vertex_color_use_as_albedo = true
	mat_den.roughness = 0.88
	mat_den.roughness_texture = load("res://assets/map/pbr_acg/be_tong_cu/rough.jpg")
	mat_den.normal_enabled = true
	mat_den.normal_texture = load("res://assets/map/pbr_acg/be_tong_cu/nor_gl.jpg")
	mat_den.normal_scale = 0.22
	mat_den.uv1_triplanar = true
	mat_den.metallic_specular = 0.20
	mesh.surface_set_material(0, mat_den)

	# Surface 1: Niềng căm thép cũ, chắn bùn cong ôm bánh, phuộc đôi, yếm xe cong, đầu đèn tròn cổ điển, baga sau & ống pô!
	var st_son := _st()
	var INOX := Color(0.46, 0.47, 0.48)
	var HUB := Color(0.28, 0.29, 0.30)
	var YEM_COL := Color(0.76, 0.72, 0.64) # yếm trắng ngà cũ đặc trưng Honda Dream/Cub miền Tây!
	for bz: float in [-0.62, 0.62]:
		_lathe_huu_co(st_son, Vector3(-0.055, 0.27, bz), [Vector2(0.062, 0.0), Vector2(0.068, 0.055), Vector2(0.062, 0.11)], HUB, 12, Basis.from_euler(Vector3(0.0, 0.0, -PI * 0.5)), true, 0.002, bz)
		for sp_i in 10:
			var sa := float(sp_i) * PI / 10.0
			var dy := cos(sa) * 0.19
			var dz := sin(sa) * 0.19
			KT._tru_noi(st_son, Vector3(0.0, 0.27 - dy, bz - dz), Vector3(0.0, 0.27 + dy, bz + dz), 0.006, 0.006, INOX, 4)
		for ri in 16:
			var a0 := float(ri) / 16.0 * TAU
			var a1 := float(ri + 1) / 16.0 * TAU
			KT._tru_noi(st_son, Vector3(0.0, 0.27 + cos(a0) * 0.19, bz + sin(a0) * 0.19), Vector3(0.0, 0.27 + cos(a1) * 0.19, bz + sin(a1) * 0.19), 0.015, 0.015, INOX, 5)
		# Vè chắn bùn cong ôm nửa trên bánh xe (trước & sau)
		for fi in 6:
			var fa0 := lerpf(-1.05, 0.95, float(fi) / 6.0)
			var fa1 := lerpf(-1.05, 0.95, float(fi + 1) / 6.0)
			var fp0 := Vector3(0.0, 0.27 + cos(fa0) * 0.31, bz + sin(fa0) * 0.31)
			var fp1 := Vector3(0.0, 0.27 + cos(fa1) * 0.31, bz + sin(fa1) * 0.31)
			KT._tru_noi(st_son, fp0, fp1, 0.052, 0.052, mau_xe.darkened(0.08), 6)
	# Thân sườn cong + phuộc trước đôi + phuộc nhún sau đôi + baga inox chở hàng
	_than_huu_co(st_son, Vector3(0, 0.44, -0.38), Vector3(0, 0.67, 0.58), 0.095, 0.072, mau_xe, 9, 5, 0.035, 0.0, 3.0)
	for sx_f: float in [-0.075, 0.075]:
		KT._tru_noi(st_son, Vector3(sx_f, 0.27, -0.62), Vector3(sx_f, 0.88, -0.44), 0.020, 0.024, INOX, 6)
		KT._tru_noi(st_son, Vector3(sx_f * 1.1, 0.28, 0.62), Vector3(sx_f * 1.1, 0.66, 0.46), 0.022, 0.022, INOX.darkened(0.12), 6)
		KT._tru_noi(st_son, Vector3(sx_f * 1.4, 0.72, 0.28), Vector3(sx_f * 1.4, 0.74, 0.78), 0.010, 0.010, INOX, 5)
	KT._tru_noi(st_son, Vector3(-0.11, 0.74, 0.78), Vector3(0.11, 0.74, 0.78), 0.010, 0.010, INOX, 5)
	# Yếm xe cong mềm 2 cánh (0 hộp vuông phẳng!) + đầu đèn tròn cổ điển + ống pô inox cong
	for sy: float in [-1.0, 1.0]:
		_than_huu_co(st_son, Vector3(sy * 0.06, 0.42, -0.42), Vector3(sy * 0.16, 0.76, -0.44), 0.068, 0.048, YEM_COL, 7, 4, 0.025, 0.0, sy * 2.0)
	_lathe_huu_co(st_son, Vector3(0, 0.94, -0.46), [Vector2(0.065, 0.0), Vector2(0.088, 0.04), Vector2(0.082, 0.10), Vector2(0.055, 0.13)], mau_xe.lightened(0.04), 12, Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0)), true, 0.002, 4.0)
	_lathe_huu_co(st_son, Vector3(0, 0.94, -0.52), [Vector2(0.062, 0.0), Vector2(0.062, 0.02)], Color(0.80, 0.78, 0.68), 12, Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0)), true, 0.001, 4.5)
	_than_huu_co(st_son, Vector3(0.11, 0.24, -0.02), Vector3(0.13, 0.33, 0.72), 0.024, 0.042, INOX, 8, 5, 0.020, 0.0, 5.0)
	st_son.commit(mesh)
	var mat_son := StandardMaterial3D.new()
	mat_son.vertex_color_use_as_albedo = true
	mat_son.metallic = 0.24
	mat_son.roughness = 0.56
	mat_son.roughness_texture = load("res://assets/map/pbr_acg/be_tong_cu/rough.jpg")
	mat_son.normal_enabled = true
	mat_son.normal_texture = load("res://assets/map/pbr_acg/be_tong_cu/nor_gl.jpg")
	mat_son.normal_scale = 0.18
	mat_son.uv1_triplanar = true
	mesh.surface_set_material(1, mat_son)
	return mesh


## Quần thể Chùa Vạn Linh & Tượng Phật Di Lặc trắng tinh nổi bật trên sườn cao Núi Cấm (dấu ấn nhận diện 100% Thất Sơn – Bảy Núi!).
static func chua_nui_cam() -> ArrayMesh:
	var st := _st()
	# Tháp chùa 3 tầng mái đỏ-vàng & sân trắng
	KT.hop(st, Vector3(0, 2.5, 0), Vector3(48.0, 6.0, 34.0), KT.TRANG)
	KT.hop(st, Vector3(-14.0, 9.0, 0), Vector3(16.0, 10.0, 14.0), KT.KEM)
	KT.mai(st, Vector3(-14.0, 14.0, 0), 18.0, 18.0, 7.0, KT.DO_MAI, KT.VANG, true)
	KT.tru(st, Vector3(-14.0, 21.0, 0), 16.0, 3.2, KT.VANG, 8, 0.3)
	# Tượng Phật Di Lặc trắng uy nghi (tỷ lệ tầm nhìn xa 3.5km để thấy rõ chấm trắng đặc trưng trên đỉnh Núi Cấm!)
	KT.hop(st, Vector3(14.0, 8.0, 0), Vector3(18.0, 8.0, 16.0), KT.TRANG)
	KT.tru(st, Vector3(14.0, 12.0, 0), 14.0, 8.5, KT.TRANG, 10, 5.2)
	KT.tru(st, Vector3(14.0, 26.0, 0), 7.5, 4.2, KT.TRANG, 10, 3.5)
	return _xong(st)


## Rạp bạt lễ hội mái vải cotton PBR võng catenary tự nhiên + diềm rủ lượn sóng + 4 dây chằng + bàn ghế nhựa bên dưới!
static func rap_bat_vong(mau: Color) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := _st()
	var W := 6.6
	var L := 8.8
	var H := 2.75
	var H_TOP := 4.15
	var COT := Color(0.66, 0.64, 0.60, 0.25)
	var DAY := Color(0.55, 0.50, 0.40, 0.0)
	for x: float in [-W * 0.46, W * 0.46]:
		for z: float in [-L * 0.45, 0.0, L * 0.45]:
			KT.tru(st, Vector3(x, -0.35, z), H + 0.37, 0.048, COT, 7)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			KT._tru_noi(st, Vector3(sx * W * 0.48, H, sz * L * 0.46), Vector3(sx * (W * 0.48 + 1.45), -0.25, sz * (L * 0.46 + 1.25)), 0.022, 0.020, DAY.darkened(0.25), 6)
	var BAN := Color(0.14, 0.44, 0.78, 0.0)
	var GHE_DO := Color(0.78, 0.14, 0.10, 0.0)
	for zz: float in [-2.1, 1.6]:
		KT.hop(st, Vector3(-0.6, 0.72, zz), Vector3(1.15, 0.06, 0.75), BAN)
		for lx: float in [-1.1, -0.1]:
			for lz: float in [-0.3, 0.3]:
				KT.tru(st, Vector3(lx, -0.15, zz + lz), 0.85, 0.025, BAN.darkened(0.2), 5)
		for gx: float in [-1.65, 0.45]:
			KT.hop(st, Vector3(gx, 0.24, zz), Vector3(0.34, 0.46, 0.34), GHE_DO)
	KT.hop(st, Vector3(1.6, 0.34, -0.5), Vector3(0.75, 0.68, 0.52), Color(0.82, 0.16, 0.10, 0.0))
	KT.hop(st, Vector3(1.6, 0.71, -0.5), Vector3(0.78, 0.08, 0.55), KT.TRANG)
	st.commit(mesh)
	mesh.surface_set_material(0, vl())

	var st_bat := _st()
	var m_diu := mau.lerp(Color(0.38, 0.36, 0.33), 0.28)
	var nx := 6
	var nz := 8
	for side: float in [-1.0, 1.0]:
		for ix in nx:
			var u0 := float(ix) / nx
			var u1 := float(ix + 1) / nx
			for iz in nz:
				var v0 := float(iz) / nz
				var v1 := float(iz + 1) / nz
				var pts: Array[Vector3] = []
				for uv in [[u0, v0], [u1, v0], [u1, v1], [u0, v1]]:
					var u: float = uv[0]
					var v: float = uv[1]
					var px := side * u * (W * 0.54)
					var pz := (v - 0.5) * L
					var ridge_sag := 0.20 * sin(v * PI) * (1.0 - u)
					var cat_sag := 0.52 * sin(u * PI) * (0.48 + 0.52 * absf(sin(v * PI * 2.0)))
					var py := lerpf(H_TOP, H, u) - ridge_sag - cat_sag
					pts.append(Vector3(px, py, pz))
				var n: Vector3 = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
				if n.y < 0.0:
					n = -n
				var c_roof := m_diu.darkened(0.08 * (iz % 2))
				KT._quad(st_bat, pts[0], pts[1], pts[2], pts[3], c_roof, n)
				KT._quad(st_bat, pts[0] - Vector3(0, 0.03, 0), pts[3] - Vector3(0, 0.03, 0), pts[2] - Vector3(0, 0.03, 0), pts[1] - Vector3(0, 0.03, 0), c_roof.darkened(0.42), -n)
	for side: float in [-1.0, 1.0]:
		for k in 12:
			var z0 := -L * 0.5 + L * k / 12.0
			var z1 := -L * 0.5 + L * (k + 1) / 12.0
			var d0 := 0.44 + 0.24 * absf(sin(k * 1.15))
			var d1 := 0.44 + 0.24 * absf(sin((k + 1) * 1.15))
			var ce := m_diu.lightened(0.14)
			KT._quad(st_bat, Vector3(side * W * 0.54, H, z0), Vector3(side * W * 0.54, H, z1), Vector3(side * W * 0.54, H - d1, z1), Vector3(side * W * 0.54, H - d0, z0), ce, Vector3(side, 0, 0))
			KT._quad(st_bat, Vector3(side * W * 0.53, H, z1), Vector3(side * W * 0.53, H, z0), Vector3(side * W * 0.53, H - d0, z0), Vector3(side * W * 0.53, H - d1, z1), ce.darkened(0.28), Vector3(-side, 0, 0))
	st_bat.commit(mesh)
	mesh.surface_set_material(1, KT.vat_lieu_bat_rap())
	return mesh


## Dù che nắng lễ hội (cho khán giả & quán nước).
static func du_che_nang(mau: Color) -> ArrayMesh:
	var st := _st()
	KT.tru(st, Vector3.ZERO, 2.45, 0.025, Color(0.68, 0.68, 0.70, 0.25), 6)
	KT.tru(st, Vector3(0, 2.05, 0), 0.52, 1.35, Color(mau.r, mau.g, mau.b, 0.0), 8, 0.03)
	return _xong(st)


## Tạo 1 mesh dây điện võng tự nhiên nối liên tiếp qua danh sách điểm đặt cột điện.
static func day_dien(cac_cot: Array) -> ArrayMesh:
	var st := _st()
	var DAY := Color(0.05, 0.05, 0.06, 0.0)
	for i in cac_cot.size() - 1:
		var a: Vector3 = cac_cot[i]
		var b: Vector3 = cac_cot[i + 1]
		for off_x: float in [-0.70, 0.0, 0.70]:
			var p0 := a + Vector3(off_x, 7.98, 0)
			var p1 := b + Vector3(off_x, 7.98, 0)
			var prev := p0
			for k in range(1, 7):
				var u := float(k) / 6.0
				var sag := 4.0 * u * (1.0 - u) * 0.62
				var cur := p0.lerp(p1, u) - Vector3(0, sag, 0)
				KT.dam(st, prev, cur, 0.018, DAY)
				prev = cur
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.06, 0.06, 0.07)
	mat.roughness = 0.8
	m.surface_set_material(0, mat)
	return m
