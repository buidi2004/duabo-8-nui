extends RefCounted
## Sinh mesh chùa Khmer, tháp, rạp lễ, nhà sàn, khán đài, cổng, bừa, ách bằng SurfaceTool.
## Màu đỉnh; alpha = 1 là vàng kim (shader kien_truc cho ánh kim loại).

const VANG := Color(0.76, 0.54, 0.16, 1.0)
const DO_MAI := Color(0.55, 0.18, 0.08, 0.0)
const CAM_MAI := Color(0.68, 0.31, 0.09, 0.0)
const XANH_VIEN := Color(0.09, 0.30, 0.22, 0.0)
const KEM := Color(0.79, 0.68, 0.45, 0.0)
const TRANG := Color(0.78, 0.74, 0.66, 0.0)
const GO := Color(0.28, 0.19, 0.12, 0.5)
const GO_TOI := Color(0.15, 0.10, 0.07, 0.5)

static var _vl: ShaderMaterial
static var _vl_go_bua: StandardMaterial3D
static var _vl_sat_bua: StandardMaterial3D
static var _vl_sat_ri: StandardMaterial3D
static var _vl_day_bua: StandardMaterial3D
static var _vl_bat_rap: ShaderMaterial
static var _vl_tre: StandardMaterial3D
static var _vl_day_rao: StandardMaterial3D
static var _vl_be_tong: ShaderMaterial
static var _vl_banner: StandardMaterial3D
static var _vl_nha_mai: Array[ShaderMaterial] = []
static var _mesh_san_chua: ArrayMesh
static var _mesh_bua: ArrayMesh
static var _mesh_ach: ArrayMesh


static func _vat_lieu_go_bua() -> StandardMaterial3D:
	if _vl_go_bua == null:
		_vl_go_bua = StandardMaterial3D.new()
		_vl_go_bua.albedo_color = Color(0.76, 0.64, 0.50)
		_vl_go_bua.albedo_texture = load("res://assets/nguoi/tex/go_bua_alb.png")
		_vl_go_bua.normal_enabled = true
		_vl_go_bua.normal_texture = load("res://assets/nguoi/tex/go_bua_nor.png")
		_vl_go_bua.normal_scale = 1.15
		_vl_go_bua.ao_enabled = true
		_vl_go_bua.ao_texture = load("res://assets/nguoi/tex/go_bua_arm.png")
		_vl_go_bua.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		_vl_go_bua.roughness_texture = load("res://assets/nguoi/tex/go_bua_arm.png")
		_vl_go_bua.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		_vl_go_bua.roughness = 0.82
		_vl_go_bua.uv1_triplanar = true
		_vl_go_bua.uv1_scale = Vector3(1.4, 1.4, 1.4)
	return _vl_go_bua


static func _vat_lieu_sat_bua() -> StandardMaterial3D:
	if _vl_sat_bua == null:
		_vl_sat_bua = StandardMaterial3D.new()
		_vl_sat_bua.albedo_color = Color(0.16, 0.14, 0.12)
		_vl_sat_bua.metallic = 0.72
		_vl_sat_bua.roughness = 0.42
	return _vl_sat_bua


static func _vat_lieu_sat_ri() -> StandardMaterial3D:
	if _vl_sat_ri == null:
		_vl_sat_ri = StandardMaterial3D.new()
		_vl_sat_ri.albedo_color = Color(0.32, 0.22, 0.16)
		_vl_sat_ri.albedo_texture = load("res://assets/map/pbr_acg/ton_cu/color.jpg")
		_vl_sat_ri.normal_enabled = true
		_vl_sat_ri.normal_texture = load("res://assets/map/pbr_acg/ton_cu/nor_gl.jpg")
		_vl_sat_ri.normal_scale = 0.90
		_vl_sat_ri.roughness_texture = load("res://assets/map/pbr_acg/ton_cu/rough.jpg")
		_vl_sat_ri.metallic = 0.34
		_vl_sat_ri.roughness = 0.84
		_vl_sat_ri.uv1_triplanar = true
		_vl_sat_ri.uv1_scale = Vector3(1.2, 1.2, 1.2)
	return _vl_sat_ri


static func _vat_lieu_day_bua() -> StandardMaterial3D:
	if _vl_day_bua == null:
		_vl_day_bua = StandardMaterial3D.new()
		_vl_day_bua.albedo_color = Color(0.58, 0.46, 0.30)
		_vl_day_bua.normal_enabled = true
		_vl_day_bua.normal_texture = load("res://assets/nguoi/tex/da_day_nor.png")
		_vl_day_bua.roughness = 0.90
		_vl_day_bua.uv1_triplanar = true
		_vl_day_bua.uv1_scale = Vector3(4.0, 4.0, 4.0)
	return _vl_day_bua


static func vat_lieu() -> ShaderMaterial:
	if _vl == null:
		_vl = ShaderMaterial.new()
		_vl.shader = load("res://thu_tuc/shaders/kien_truc.gdshader")
		# Dùng ngói đất nung đậm & tường vữa nhiệt đới CC0 thật từ ambientCG (đậm chất chùa Khmer hơn bản sáng!)
		_vl.set_shader_parameter("tex_ngoi_alb", load("res://assets/map/pbr_acg/ngoi_khmer_acg/color.jpg"))
		_vl.set_shader_parameter("tex_ngoi_nor", load("res://assets/map/pbr_acg/ngoi_khmer_acg/nor_gl.jpg"))
		_vl.set_shader_parameter("tex_ngoi_rgh", load("res://assets/map/pbr_acg/ngoi_khmer_acg/rough.jpg"))
		_vl.set_shader_parameter("tex_vua_alb", load("res://assets/map/pbr_acg/tuong_voi/color.jpg"))
		_vl.set_shader_parameter("tex_vua_nor", load("res://assets/map/pbr_acg/tuong_voi/nor_gl.jpg"))
		_vl.set_shader_parameter("tex_go_alb", load("res://thu_tuc/pbr/brown_planks_04/diff.jpg"))
		_vl.set_shader_parameter("tex_go_nor", load("res://thu_tuc/pbr/brown_planks_04/nor.jpg"))
		_vl.set_shader_parameter("tex_nhieu", load("res://thu_tuc/pbr/nhieu_bake.png"))
	return _vl


static func vat_lieu_tre() -> StandardMaterial3D:
	if _vl_tre == null:
		_vl_tre = StandardMaterial3D.new()
		# Tre cũ phơi nắng mưa nhiều mùa: màu vàng xám bạc, thô ráp tự nhiên
		_vl_tre.albedo_color = Color(0.56, 0.50, 0.36)
		_vl_tre.albedo_texture = load("res://assets/map/pbr_acg/tre_acg/color.jpg")
		_vl_tre.normal_enabled = true
		_vl_tre.normal_texture = load("res://assets/map/pbr_acg/tre_acg/nor_gl.jpg")
		_vl_tre.normal_scale = 1.25
		_vl_tre.roughness_texture = load("res://assets/map/pbr_acg/tre_acg/rough.jpg")
		_vl_tre.roughness = 0.91
		_vl_tre.uv1_triplanar = true
		_vl_tre.uv1_scale = Vector3(1.1, 0.75, 1.1)
	return _vl_tre


static func vat_lieu_day_rao() -> StandardMaterial3D:
	if _vl_day_rao == null:
		_vl_day_rao = StandardMaterial3D.new()
		_vl_day_rao.albedo_color = Color(0.46, 0.40, 0.30)
		_vl_day_rao.albedo_texture = load("res://assets/map/pbr_acg/day_thung/color.jpg")
		_vl_day_rao.normal_enabled = true
		_vl_day_rao.normal_texture = load("res://assets/map/pbr_acg/day_thung/nor_gl.jpg")
		_vl_day_rao.roughness_texture = load("res://assets/map/pbr_acg/day_thung/rough.jpg")
		_vl_day_rao.roughness = 0.95
		_vl_day_rao.uv1_triplanar = true
		_vl_day_rao.uv1_scale = Vector3(3.0, 3.0, 3.0)
	return _vl_day_rao


static func vat_lieu_bat_rap() -> ShaderMaterial:
	if _vl_bat_rap == null:
		_vl_bat_rap = ShaderMaterial.new()
		_vl_bat_rap.shader = load("res://thu_tuc/shaders/bat_rap_cu.gdshader")
		_vl_bat_rap.set_shader_parameter("tex_vua_alb", load("res://assets/map/pbr_acg/tuong_voi/color.jpg"))
		_vl_bat_rap.set_shader_parameter("tex_vai_nor", load("res://thu_tuc/pbr/cotton_jersey/nor.jpg"))
		_vl_bat_rap.set_shader_parameter("tex_nhieu", load("res://thu_tuc/pbr/nhieu_bake.png"))
	return _vl_bat_rap


static func vat_lieu_be_tong() -> ShaderMaterial:
	if _vl_be_tong == null:
		_vl_be_tong = ShaderMaterial.new()
		_vl_be_tong.shader = load("res://thu_tuc/shaders/be_tong_cu.gdshader")
		_vl_be_tong.set_shader_parameter("tex_alb", load("res://assets/map/pbr_acg/be_tong_cu/color.jpg"))
		_vl_be_tong.set_shader_parameter("tex_nor", load("res://assets/map/pbr_acg/be_tong_cu/nor_gl.jpg"))
		_vl_be_tong.set_shader_parameter("tex_rgh", load("res://assets/map/pbr_acg/be_tong_cu/rough.jpg"))
		_vl_be_tong.set_shader_parameter("tex_nhieu", load("res://thu_tuc/pbr/nhieu_bake.png"))
	return _vl_be_tong


static func vat_lieu_banner() -> StandardMaterial3D:
	if _vl_banner == null:
		var tex_bn: Texture2D = load("res://assets/map/le_hoi/banner_le_hoi.png")
		_vl_banner = StandardMaterial3D.new()
		_vl_banner.albedo_color = Color(1.0, 0.98, 0.94)
		_vl_banner.albedo_texture = tex_bn
		_vl_banner.normal_enabled = true
		_vl_banner.normal_texture = load("res://thu_tuc/pbr/cotton_jersey/nor.jpg")
		_vl_banner.normal_scale = 0.55
		_vl_banner.roughness = 0.84
		_vl_banner.cull_mode = BaseMaterial3D.CULL_DISABLED
		_vl_banner.backlight_enabled = true
		_vl_banner.backlight = Color(0.24, 0.15, 0.08)
		_vl_banner.emission_enabled = true
		_vl_banner.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		_vl_banner.emission_texture = tex_bn
		_vl_banner.emission = Color(1.0, 0.96, 0.88)
		_vl_banner.emission_energy_multiplier = 0.42
	return _vl_banner


## 4 vật liệu mái nhà cũ kỹ miền Nam (dùng shader mai_nha_cu.gdshader có rêu mốc, vệt mưa & biến thiên từng mái):
## 0 = Ngói đất nung miền Nam đóng rêu | 1 = Mái lá dừa nước cũ mục | 2 = Mái tôn cũ rỉ sét nặng | 3 = Mái tôn xanh cũ bạc phếch rỉ viền.
static func _vat_lieu_mai_nha(kieu: int) -> ShaderMaterial:
	if _vl_nha_mai.is_empty():
		var sh: Shader = load("res://thu_tuc/shaders/mai_nha_cu.gdshader")
		var tex_nhieu: Texture2D = load("res://thu_tuc/pbr/nhieu_bake.png")
		var cfgs: Array = [
			# 0: Ngói đất nung miền Nam (Poly Haven clay_roof_tiles_02 CC0 — ngói đỏ gạch sẫm cổ, rêu tụ cục bộ trong khe ngói)
			{
				"alb": "res://thu_tuc/pbr/clay_roof_tiles_02/diff.jpg",
				"nor": "res://thu_tuc/pbr/clay_roof_tiles_02/nor.jpg",
				"rgh": "res://thu_tuc/pbr/clay_roof_tiles_02/rough.jpg",
				"col": Color(0.58, 0.22, 0.11), "s": 0.72, "reu": 0.88, "ri": 0.0, "m": 0.0, "r": 0.88,
			},
			# 1: Mái lá dừa nước / tranh rạ cũ bạc mục đen chân mái (ambientCG ThatchedRoof001A)
			{
				"alb": "res://assets/map/pbr_acg/mai_la/color.jpg",
				"nor": "res://assets/map/pbr_acg/mai_la/nor_gl.jpg",
				"rgh": "res://assets/map/pbr_acg/mai_la/rough.jpg",
				"col": Color(0.48, 0.39, 0.27), "s": 0.46, "reu": 0.92, "ri": 0.0, "m": 0.0, "r": 0.96,
			},
			# 2: Mái tôn cũ rỉ sét nặng miền Tây (ambientCG CorrugatedSteel007B)
			{
				"alb": "res://assets/map/pbr_acg/ton_cu/color.jpg",
				"nor": "res://assets/map/pbr_acg/ton_cu/nor_gl.jpg",
				"rgh": "res://assets/map/pbr_acg/ton_cu/rough.jpg",
				"col": Color(0.45, 0.38, 0.31), "s": 0.38, "reu": 0.42, "ri": 0.96, "m": 0.20, "r": 0.82,
			},
			# 3: Mái tôn sóng xanh cũ phơi nắng bạc phếch rỉ viền (ambientCG CorrugatedSteel007A)
			{
				"alb": "res://assets/map/pbr_acg/ton_xanh/color.jpg",
				"nor": "res://assets/map/pbr_acg/ton_xanh/nor_gl.jpg",
				"rgh": "res://assets/map/pbr_acg/ton_xanh/rough.jpg",
				"col": Color(0.21, 0.34, 0.36), "s": 0.38, "reu": 0.38, "ri": 0.72, "m": 0.18, "r": 0.78,
			},
		]
		for item in cfgs:
			var c: Dictionary = item
			var sm := ShaderMaterial.new()
			sm.shader = sh
			sm.set_shader_parameter("tex_alb", load(String(c["alb"])))
			sm.set_shader_parameter("tex_nor", load(String(c["nor"])))
			sm.set_shader_parameter("tex_rgh", load(String(c["rgh"])))
			sm.set_shader_parameter("tex_nhieu", tex_nhieu)
			sm.set_shader_parameter("mau_goc", c["col"])
			sm.set_shader_parameter("uv_scale", float(c["s"]))
			sm.set_shader_parameter("do_reu", float(c["reu"]))
			sm.set_shader_parameter("do_ri", float(c["ri"]))
			sm.set_shader_parameter("do_kim_loai", float(c["m"]))
			sm.set_shader_parameter("do_nham", float(c["r"]))
			_vl_nha_mai.append(sm)
	return _vl_nha_mai[kieu % _vl_nha_mai.size()]


## Proxy siêu nhẹ (~56 tam giác) cho hàng trăm cây thốt nốt xa > 185m (thay cho 5.176 tam giác/cây!).
static func thot_not_xa() -> ArrayMesh:
	var st := _bat_dau()
	var than_col := Color(0.24, 0.20, 0.17, 0.0)
	tru(st, Vector3.ZERO, 13.0, 0.28, than_col, 5, 0.17)
	var la_col := Color(0.11, 0.22, 0.055, 0.0)
	var kho_col := Color(0.32, 0.24, 0.13, 0.0)
	var top := Vector3(0.0, 13.1, 0.0)
	# 6 tán lá quạt 2 mặt xòe tròn + váy lá khô rủ
	for i in 6:
		var a := TAU * i / 6.0
		var d := Vector3(cos(a), 0.0, sin(a))
		var s := Vector3(-d.z, 0.0, d.x)
		var tip := top + d * 2.55 + Vector3(0, 0.55 if i % 2 == 0 else -0.45, 0)
		var l1 := top + d * 1.15 - s * 1.15 + Vector3(0, 0.45, 0)
		var r1 := top + d * 1.15 + s * 1.15 + Vector3(0, 0.45, 0)
		_tri(st, top, l1, tip, la_col, Vector3.UP + d * 0.3)
		_tri(st, top, tip, r1, la_col, Vector3.UP + d * 0.3)
		_tri(st, top, tip, l1, la_col.darkened(0.25), Vector3.DOWN)
		_tri(st, top, r1, tip, la_col.darkened(0.25), Vector3.DOWN)
	# Váy lá khô sát ngọn
	tru(st, Vector3(0.0, 11.4, 0.0), 1.4, 0.65, kho_col, 5, 0.28)
	st.index()
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.surface_set_material(0, mat)
	return m


static func _bat_dau() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## Tạo shadow_mesh chỉ chứa đỉnh vị trí (position-only) hàn kín cạnh sắc từng surface -> giảm ~55-65% đỉnh shadow pass, bóng giống 100.000%!
static func _gan_shadow_mesh_kin(mesh: ArrayMesh) -> ArrayMesh:
	var sm := ArrayMesh.new()
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if idx.size() > 0:
			for ii in idx:
				st.add_vertex(verts[ii])
		else:
			for v in verts:
				st.add_vertex(v)
		st.index()
		st.commit(sm)
	mesh.shadow_mesh = sm
	return mesh


static func _xong(st: SurfaceTool) -> ArrayMesh:
	st.index()
	var m := st.commit()
	m.surface_set_material(0, vat_lieu())
	return _gan_shadow_mesh_kin(m)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, n: Vector3) -> void:
	st.set_color(col)
	st.set_normal(n.normalized())
	var pts := [a, c, b, a, d, c] if (b - a).cross(c - a).dot(n) > 0.0 else [a, b, c, a, c, d]
	for v in pts:
		st.add_vertex(v)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, n: Vector3) -> void:
	st.set_color(col)
	st.set_normal(n.normalized())
	var pts := [a, c, b] if (b - a).cross(c - a).dot(n) > 0.0 else [a, b, c]
	for v in pts:
		st.add_vertex(v)


static func hop(st: SurfaceTool, c: Vector3, s: Vector3, col: Color, b := Basis()) -> void:
	var X := b.x * s.x * 0.5
	var Y := b.y * s.y * 0.5
	var Z := b.z * s.z * 0.5
	_quad(st, c + X - Y - Z, c + X + Y - Z, c + X + Y + Z, c + X - Y + Z, col, b.x)
	_quad(st, c - X - Y - Z, c - X + Y - Z, c - X + Y + Z, c - X - Y + Z, col, -b.x)
	_quad(st, c - X + Y - Z, c + X + Y - Z, c + X + Y + Z, c - X + Y + Z, col, b.y)
	_quad(st, c - X - Y - Z, c + X - Y - Z, c + X - Y + Z, c - X - Y + Z, col, -b.y)
	_quad(st, c - X - Y + Z, c + X - Y + Z, c + X + Y + Z, c - X + Y + Z, col, b.z)
	_quad(st, c - X - Y - Z, c + X - Y - Z, c + X + Y - Z, c - X + Y - Z, col, -b.z)


## Thanh hộp nối hai điểm a -> b.
static func dam(st: SurfaceTool, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d := b - a
	var y := d.normalized()
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	var z := x.cross(y)
	hop(st, (a + b) * 0.5, Vector3(w, d.length(), w), col, Basis(x, y, z))


static func tru(st: SurfaceTool, day: Vector3, cao: float, r: float, col: Color, canh := 8, r_tren := -1.0) -> void:
	if r_tren < 0.0:
		r_tren = r
	var up := Vector3(0, cao, 0)
	for i in canh:
		var a0 := TAU * i / canh
		var a1 := TAU * (i + 1) / canh
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var n := Vector3(cos((a0 + a1) * 0.5), (r - r_tren) / maxf(cao, 0.01), sin((a0 + a1) * 0.5))
		_quad(st, day + d0 * r, day + d1 * r, day + up + d1 * r_tren, day + up + d0 * r_tren, col, n)
		if r_tren > 0.001:
			_tri(st, day + up, day + up + d0 * r_tren, day + up + d1 * r_tren, col, Vector3.UP)


## Mái đầu hồi, nóc dọc trục Z; c là tâm ở cao độ diềm mái.
static func mai(st: SurfaceTool, c: Vector3, dai: float, rong: float, cao: float, col: Color, vien: Color, trang_tri := true, mep := VANG, co_soc := true) -> void:
	var hz := dai * 0.5
	var hx := rong * 0.5
	var L0 := c + Vector3(-hx, 0, -hz)
	var L1 := c + Vector3(-hx, 0, hz)
	var R0 := c + Vector3(hx, 0, -hz)
	var R1 := c + Vector3(hx, 0, hz)
	var T0 := c + Vector3(0, cao, -hz)
	var T1 := c + Vector3(0, cao, hz)
	var nl := Vector3(-cao, hx, 0)
	var nr := Vector3(cao, hx, 0)
	if co_soc:
		var soc := 10
		for i in soc:
			var z0 := -hz + dai * i / soc
			var z1 := -hz + dai * (i + 1) / soc
			var cc := col.darkened(0.05 * (i % 2))
			_quad(st, c + Vector3(-hx, 0, z0), c + Vector3(-hx, 0, z1), c + Vector3(0, cao, z1), c + Vector3(0, cao, z0), cc, nl)
			_quad(st, c + Vector3(hx, 0, z0), c + Vector3(hx, 0, z1), c + Vector3(0, cao, z1), c + Vector3(0, cao, z0), cc, nr)
	else:
		_quad(st, L0, L1, T1, T0, col, nl)
		_quad(st, R0, R1, T1, T0, col, nr)
	var dn := Vector3(0, -0.15, 0)
	_quad(st, L0 + dn, L1 + dn, T1 + dn, T0 + dn, col.darkened(0.6), -nl)
	_quad(st, R0 + dn, R1 + dn, T1 + dn, T0 + dn, col.darkened(0.6), -nr)
	for s in [-1.0, 1.0]:
		var z: float = s * (hz - 0.3)
		_tri(st, c + Vector3(-hx * 0.9, 0.05, z), c + Vector3(hx * 0.9, 0.05, z), c + Vector3(0, cao * 0.94, z), vien, Vector3(0, 0, s))
	hop(st, c + Vector3(-hx, 0, 0), Vector3(0.14, 0.2, dai), mep)
	hop(st, c + Vector3(hx, 0, 0), Vector3(0.14, 0.2, dai), mep)
	hop(st, c + Vector3(0, cao + 0.06, 0), Vector3(0.2, 0.18, dai + 0.2), mep)
	for s in [-1.0, 1.0]:
		for side in [-1.0, 1.0]:
			dam(st, c + Vector3(side * hx, 0, s * hz), c + Vector3(0, cao, s * hz), 0.18, mep)
	if trang_tri:
		for s in [-1.0, 1.0]:
			var t := c + Vector3(0, cao, s * hz)
			dam(st, t, t + Vector3(0, 1.1, s * 0.55), 0.14, VANG)      # chofa
			dam(st, t + Vector3(0, 1.1, s * 0.55), t + Vector3(0, 1.55, s * 0.4), 0.09, VANG)
			for side in [-1.0, 1.0]:
				var e := c + Vector3(side * hx, 0, s * hz)
				dam(st, e, e + Vector3(side * 0.2, 0.75, s * 0.35), 0.11, VANG)  # đuôi rắn naga


static func chua() -> ArrayMesh:
	var st := _bat_dau()
	hop(st, Vector3(0, 0.3, 0), Vector3(26, 0.6, 40), TRANG)
	hop(st, Vector3(0, 0.85, 0), Vector3(23, 0.5, 37), KEM.darkened(0.05))
	hop(st, Vector3(0, 1.3, 0), Vector3(21, 0.4, 35), TRANG)
	hop(st, Vector3(0, 1.52, 0), Vector3(21.2, 0.06, 35.2), VANG)
	hop(st, Vector3(0, 4.1, 0), Vector3(13, 5.2, 25), KEM)
	for i in range(-1, 2):
		# Cửa chánh điện lõm khung vàng + vòm nhọn lá đề đặc trưng chùa Khmer Nam Bộ
		hop(st, Vector3(i * 3.2, 3.15, 12.52), Vector3(1.65, 3.1, 0.14), Color(0.28, 0.08, 0.04, 0.5))
		hop(st, Vector3(i * 3.2 - 0.90, 3.15, 12.58), Vector3(0.18, 3.2, 0.18), VANG)
		hop(st, Vector3(i * 3.2 + 0.90, 3.15, 12.58), Vector3(0.18, 3.2, 0.18), VANG)
		hop(st, Vector3(i * 3.2, 4.85, 12.60), Vector3(2.2, 0.28, 0.22), VANG)
		hop(st, Vector3(i * 3.2, 5.22, 12.60), Vector3(1.4, 0.44, 0.20), VANG)
		hop(st, Vector3(i * 3.2, 5.60, 12.60), Vector3(0.6, 0.42, 0.18), VANG)
	for z in range(-10, 11, 4):
		for s in [-1.0, 1.0]:
			hop(st, Vector3(s * 6.53, 3.9, z), Vector3(0.14, 1.85, 1.2), Color(0.24, 0.07, 0.04, 0.5))
			hop(st, Vector3(s * 6.58, 3.9, z - 0.68), Vector3(0.16, 1.95, 0.14), VANG)
			hop(st, Vector3(s * 6.58, 3.9, z + 0.68), Vector3(0.16, 1.95, 0.14), VANG)
			hop(st, Vector3(s * 6.58, 4.95, z), Vector3(0.18, 0.26, 1.58), VANG)
			hop(st, Vector3(s * 6.58, 5.28, z), Vector3(0.16, 0.36, 0.85), VANG)
	# Lan can hành lang bậc tam cấp quanh chánh điện
	for s in [-1.0, 1.0]:
		hop(st, Vector3(s * 10.1, 2.05, 0.0), Vector3(0.24, 0.85, 33.0), TRANG)
		hop(st, Vector3(s * 10.1, 2.52, 0.0), Vector3(0.32, 0.12, 33.2), VANG)
	for zi in range(-4, 5):
		for s in [-1.0, 1.0]:
			var p := Vector3(s * 9.0, 1.5, zi * 3.8)
			hop(st, p + Vector3(0, 0.24, 0), Vector3(0.86, 0.48, 0.86), TRANG.darkened(0.14))
			tru(st, p, 5.0, 0.32, KEM, 10)
			hop(st, p + Vector3(0, 4.9, 0), Vector3(0.8, 0.25, 0.8), VANG)
			# Khớp chống xiên vàng (chống kèo truyền thống Khmer)
			dam(st, p + Vector3(0, 3.9, 0), p + Vector3(-s * 1.1, 5.05, 0), 0.14, VANG)
	for xi in range(-2, 3):
		for s in [-1.0, 1.0]:
			var p := Vector3(xi * 4.5, 1.5, s * 15.6)
			hop(st, p + Vector3(0, 0.24, 0), Vector3(0.86, 0.48, 0.86), TRANG.darkened(0.14))
			tru(st, p, 5.0, 0.32, KEM, 10)
			hop(st, p + Vector3(0, 4.9, 0), Vector3(0.8, 0.25, 0.8), VANG)
	hop(st, Vector3(0, 6.6, 0), Vector3(19, 0.4, 32), KEM.darkened(0.25))
	mai(st, Vector3(0, 6.8, 0), 33.0, 20.5, 4.0, DO_MAI, XANH_VIEN)
	mai(st, Vector3(0, 8.7, 0), 25.0, 14.0, 4.3, CAM_MAI, VANG)
	mai(st, Vector3(0, 10.8, 0), 17.0, 8.6, 4.0, DO_MAI, VANG)
	var y := 14.8
	hop(st, Vector3(0, y + 0.3, 0), Vector3(1.8, 0.6, 1.8), VANG)
	hop(st, Vector3(0, y + 0.8, 0), Vector3(1.3, 0.4, 1.3), VANG)
	tru(st, Vector3(0, y + 1.0, 0), 3.2, 0.55, VANG, 8, 0.02)
	for i in 5:
		hop(st, Vector3(0, 0.15 * (i + 1), 17.5 + 0.3 * (5 - i)), Vector3(6.0, 0.3 * (i + 1), 0.6 * (5 - i)), TRANG)
	for s in [-1.0, 1.0]:
		dam(st, Vector3(s * 3.2, 0.5, 20.6), Vector3(s * 3.2, 1.9, 17.4), 0.3, VANG)
		dam(st, Vector3(s * 3.2, 0.3, 20.6), Vector3(s * 3.2, 1.5, 21.0), 0.35, VANG)
	return _xong(st)


## Sân gạch đá phong hoá + tường rào thấp + trụ cổng chùa Khmer + 8 cột Sima bao quanh chánh điện.
static func san_chua() -> ArrayMesh:
	if _mesh_san_chua != null:
		return _mesh_san_chua
	var mesh := ArrayMesh.new()
	# Surface 0: nền sân lát đá/bê tông phong hoá cắm móng sâu xuống gò đất (-0.85m -> không bao giờ hở chân trên sườn dốc!)
	var st_san := _bat_dau()
	hop(st_san, Vector3(0.0, -0.35, 2.0), Vector3(39.0, 1.02, 52.0), Color(0.68, 0.64, 0.56))
	# Tường bao thấp 3 mặt & mặt trước mở lối vào giữa (kéo chân tường sâu vào gò)
	hop(st_san, Vector3(0.0, 0.30, -23.6), Vector3(39.2, 1.55, 0.38), Color(0.76, 0.72, 0.62))
	for s in [-1.0, 1.0]:
		hop(st_san, Vector3(s * 19.4, 0.30, 2.0), Vector3(0.38, 1.55, 51.6), Color(0.76, 0.72, 0.62))
		hop(st_san, Vector3(s * 11.8, 0.30, 27.6), Vector3(15.2, 1.55, 0.38), Color(0.76, 0.72, 0.62))
	st_san.index()
	st_san.commit(mesh)
	mesh.surface_set_material(0, vat_lieu_be_tong())

	# Surface 1: trụ rào + đỉnh tháp nhọn vàng + trụ cổng chùa Khmer + cột Sima
	var st_tt := _bat_dau()
	for s in [-1.0, 1.0]:
		# Cặp trụ cổng chùa lớn ở mặt tiền (z = 27.6, x = ±4.2)
		var cp := Vector3(s * 4.2, 0.0, 27.6)
		hop(st_tt, cp + Vector3(0, 1.6, 0), Vector3(1.15, 3.2, 1.15), KEM)
		hop(st_tt, cp + Vector3(0, 3.35, 0), Vector3(1.42, 0.32, 1.42), VANG)
		tru(st_tt, cp + Vector3(0, 3.5, 0), 1.65, 0.42, VANG, 8, 0.03)
		# Trụ rào dọc tường
		for zi in [-23.6, -11.0, 2.0, 15.0, 27.6]:
			var tp := Vector3(s * 19.4, 0.0, zi)
			hop(st_tt, tp + Vector3(0, 0.75, 0), Vector3(0.62, 1.5, 0.62), KEM)
			tru(st_tt, tp + Vector3(0, 1.5, 0), 0.75, 0.26, VANG, 6, 0.03)
		# Cột Sima quanh chánh điện
		for sz in [-18.5, 0.0, 18.5]:
			var sp := Vector3(s * 14.5, 0.14, sz)
			hop(st_tt, sp + Vector3(0, 0.45, 0), Vector3(0.75, 0.9, 0.75), TRANG)
			tru(st_tt, sp + Vector3(0, 0.9, 0), 0.85, 0.28, VANG, 6, 0.04)
	st_tt.index()
	st_tt.commit(mesh)
	mesh.surface_set_material(1, vat_lieu())
	_mesh_san_chua = _gan_shadow_mesh_kin(mesh)
	return _mesh_san_chua


static func thap() -> ArrayMesh:
	var st := _bat_dau()
	hop(st, Vector3(0, 0.6, 0), Vector3(5, 1.2, 5), TRANG)
	hop(st, Vector3(0, 1.5, 0), Vector3(4.2, 0.6, 4.2), VANG)
	hop(st, Vector3(0, 2.2, 0), Vector3(3.6, 0.8, 3.6), TRANG)
	hop(st, Vector3(0, 2.9, 0), Vector3(3.0, 0.6, 3.0), VANG)
	tru(st, Vector3(0, 3.2, 0), 2.0, 1.4, TRANG, 14, 1.0)
	for i in 6:
		tru(st, Vector3(0, 5.2 + i * 0.5, 0), 0.5, 0.9 - i * 0.12, VANG, 12, 0.85 - i * 0.12)
	tru(st, Vector3(0, 8.2, 0), 3.0, 0.3, VANG, 8, 0.02)
	return _xong(st)


static func rap(mau: Color) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st_khung := _bat_dau()
	for x in [-3.0, 3.0]:
		for z in [-4.0, 0.0, 4.0]:
			# Chân sắt cắm sâu -0.60 m xuống đất đê gồ ghề -> không bao giờ hở chân rạp!
			tru(st_khung, Vector3(x, -0.60, z), 3.45, 0.052, Color(0.56, 0.44, 0.36, 0.0), 6)
			# Đế sắt rỉ sét bản bắt đất + thanh giằng góc khung rạp cũ
			hop(st_khung, Vector3(x, -0.02, z), Vector3(0.24, 0.16, 0.24), Color(0.42, 0.34, 0.28, 0.0))
	for z in [-4.0, 0.0, 4.0]:
		dam(st_khung, Vector3(-3.0, 2.75, z), Vector3(3.0, 2.75, z), 0.052, Color(0.52, 0.42, 0.34))
		dam(st_khung, Vector3(-3.0, 2.25, z), Vector3(-2.3, 2.75, z), 0.036, Color(0.52, 0.42, 0.34))
		dam(st_khung, Vector3(3.0, 2.25, z), Vector3(2.3, 2.75, z), 0.036, Color(0.52, 0.42, 0.34))
	for x in [-3.0, 3.0]:
		dam(st_khung, Vector3(x, 2.78, -4.1), Vector3(x, 2.78, 4.1), 0.052, Color(0.52, 0.42, 0.34))
	st_khung.index()
	st_khung.commit(mesh)
	mesh.surface_set_material(0, _vat_lieu_sat_ri())

	var st_bat := _bat_dau()
	# Bạt rạp lễ cũ phơi nắng mưa nhiều mùa: phai màu bụi nhẹ, viền diềm vải bạc nắng
	var m_diu := mau.lerp(Color(0.46, 0.42, 0.36), 0.38)
	mai(st_bat, Vector3(0, 2.82, 0), 8.6, 6.6, 1.38, m_diu, m_diu.lightened(0.14), false, m_diu.darkened(0.16), false)
	for s in [-1.0, 1.0]:
		hop(st_bat, Vector3(s * 3.30, 2.60, 0), Vector3(0.035, 0.42, 8.6), m_diu.lightened(0.18))
		hop(st_bat, Vector3(s * 3.32, 2.38, 0), Vector3(0.04, 0.055, 8.6), Color(0.70, 0.56, 0.24))
	st_bat.index()
	st_bat.commit(mesh)
	mesh.surface_set_material(1, vat_lieu_bat_rap())
	return mesh


## Hàng mũi ngói ống / ngói âm dương 3D lượn sóng chạy dọc mép diềm mái (tạo đường viền mái ngói miền Nam chân thật!).
static func _hang_mui_ngoi_3d(st_mai: SurfaceTool, p_start: Vector3, p_end: Vector3, dir_doc: Vector3, buoc := 0.36) -> void:
	var d := p_end - p_start
	var len_e := d.length()
	var n := maxi(4, int(len_e / buoc))
	var slope := dir_doc.normalized()
	for i in n + 1:
		var t := float(i) / float(n)
		var p := p_start.lerp(p_end, t)
		_tru_noi(st_mai, p - slope * 0.22, p + slope * 0.10, 0.068, 0.058, Color(0.92, 0.86, 0.80), 5)


## Mái bánh ít / mái ngói tứ diện 4 dốc chuẩn nhà cổ miền Nam (độ dốc uốn võng nhẹ, bờ nóc & 4 bờ quyết đắp vữa rêu cổ,
## hàng mũi ngói ống 3D dọc diềm mái & hàng đầu kèo gỗ cũ khi chi_tiet=true cho nhà gần <290m).
static func _mai_banh_it_mien_nam(st_mai: SurfaceTool, st_go: SurfaceTool, st_vua: SurfaceTool, c: Vector3, rong_x: float, sau_z: float, dai_noc: float, cao: float, chi_tiet := true) -> void:
	var hx := rong_x * 0.5
	var hz := sau_z * 0.5
	var hn := minf(dai_noc * 0.5, hx - 1.2)
	var VUA_NOC := Color(0.45, 0.41, 0.34, 0.0)
	var m_hx := lerpf(hn, hx, 0.66)
	var m_hz := hz * 0.66
	var y_m := cao * 0.28 # võng nhẹ truyền thống Nam Bộ: trên dốc đứng ~38°, chân mái xòe dịu ~21°

	var TL := c + Vector3(-hn, cao, 0.0)
	var TR := c + Vector3(hn, cao, 0.0)
	var MFL := c + Vector3(-m_hx, y_m, m_hz)
	var MFR := c + Vector3(m_hx, y_m, m_hz)
	var MBL := c + Vector3(-m_hx, y_m, -m_hz)
	var MBR := c + Vector3(m_hx, y_m, -m_hz)
	var FL := c + Vector3(-hx, 0.0, hz)
	var FR := c + Vector3(hx, 0.0, hz)
	var BL := c + Vector3(-hx, 0.0, -hz)
	var BR := c + Vector3(hx, 0.0, -hz)

	# 4 mặt mái trên (góc dốc mạnh)
	var n_fu := Vector3(0.0, m_hz, cao - y_m).normalized()
	var n_bu := Vector3(0.0, m_hz, -(cao - y_m)).normalized()
	var n_lu := Vector3(-(cao - y_m), m_hx - hn, 0.0).normalized()
	var n_ru := Vector3(cao - y_m, m_hx - hn, 0.0).normalized()
	_quad(st_mai, MFL, MFR, TR, TL, Color.WHITE, n_fu)
	_quad(st_mai, MBR, MBL, TL, TR, Color.WHITE, n_bu)
	_tri(st_mai, MBL, MFL, TL, Color.WHITE, n_lu)
	_tri(st_mai, MFR, MBR, TR, Color.WHITE, n_ru)

	# 4 vành mái dưới xòe dịu (che tường vôi chống mưa tạt miền Tây) + mặt gầm mái tối
	var n_fl := Vector3(0.0, hz - m_hz, y_m).normalized()
	var n_bl := Vector3(0.0, hz - m_hz, -y_m).normalized()
	var n_ll := Vector3(-y_m, hx - m_hx, 0.0).normalized()
	var n_rl := Vector3(y_m, hx - m_hx, 0.0).normalized()
	_quad(st_mai, FL, FR, MFR, MFL, Color.WHITE, n_fl)
	_quad(st_mai, BR, BL, MBL, MBR, Color.WHITE, n_bl)
	_quad(st_mai, BL, FL, MFL, MBL, Color.WHITE, n_ll)
	_quad(st_mai, FR, BR, MBR, MFR, Color.WHITE, n_rl)

	var dn := Vector3(0.0, -0.12, 0.0)
	_quad(st_mai, FL + dn, FR + dn, MFR + dn, MFL + dn, Color(0.28, 0.22, 0.18), -n_fl)
	_quad(st_mai, BR + dn, BL + dn, MBL + dn, MBR + dn, Color(0.28, 0.22, 0.18), -n_bl)
	_quad(st_mai, BL + dn, FL + dn, MFL + dn, MBL + dn, Color(0.28, 0.22, 0.18), -n_ll)
	_quad(st_mai, FR + dn, BR + dn, MBR + dn, MFR + dn, Color(0.28, 0.22, 0.18), -n_rl)

	# Bờ nóc đắp vữa vôi cổ + ngói úp nóc tròn + 2 đầu hồi uốn nhẹ & 4 đường bờ quyết sống mái uốn theo độ võng
	_tru_noi(st_vua, TL - Vector3(0.14, -0.09, 0.0), TR + Vector3(0.14, 0.09, 0.0), 0.14, 0.14, VUA_NOC, 6)
	hop(st_vua, c + Vector3(0.0, cao + 0.06, 0.0), Vector3(dai_noc + 0.26, 0.14, 0.22), VUA_NOC.darkened(0.08))
	for sx in [-1.0, 1.0]:
		var end_p := c + Vector3(sx * (hn + 0.10), cao + 0.16, 0.0)
		hop(st_vua, end_p, Vector3(0.22, 0.22, 0.20), VUA_NOC.darkened(0.10))
	for edge in [[TL, MFL, FL], [TR, MFR, FR], [TL, MBL, BL], [TR, MBR, BR]]:
		var p0: Vector3 = edge[0] + Vector3(0.0, 0.06, 0.0)
		var p1: Vector3 = edge[1] + Vector3(0.0, 0.06, 0.0)
		var p2: Vector3 = edge[2] + Vector3(0.0, 0.05, 0.0)
		_tru_noi(st_vua, p0, p1, 0.11, 0.10, VUA_NOC, 5)
		_tru_noi(st_vua, p1, p2, 0.10, 0.09, VUA_NOC, 5)

	# Hàng mũi ngói ống 3D lượn sóng & hàng đầu kèo gỗ cũ (chỉ dựng cho nhà gần <290m để tiết kiệm ~600k tam giác tầm xa!)
	if chi_tiet:
		_hang_mui_ngoi_3d(st_mai, FL + Vector3(0.15, 0.02, 0.0), FR + Vector3(-0.15, 0.02, 0.0), Vector3(0.0, -0.34, 1.0), 0.38)
		_hang_mui_ngoi_3d(st_mai, BL + Vector3(0.15, 0.02, 0.0), BR + Vector3(-0.15, 0.02, 0.0), Vector3(0.0, -0.34, -1.0), 0.44)
	hop(st_go, c + Vector3(0.0, -0.10, hz - 0.14), Vector3(rong_x - 0.2, 0.13, 0.07), GO_TOI)
	hop(st_go, c + Vector3(0.0, -0.10, -hz + 0.14), Vector3(rong_x - 0.2, 0.13, 0.07), GO_TOI)
	hop(st_go, c + Vector3(-hx + 0.14, -0.10, 0.0), Vector3(0.07, 0.13, sau_z - 0.2), GO_TOI)
	hop(st_go, c + Vector3(hx - 0.14, -0.10, 0.0), Vector3(0.07, 0.13, sau_z - 0.2), GO_TOI)
	if chi_tiet:
		var so_keo := maxi(6, int(rong_x / 1.05))
		for ki in so_keo + 1:
			var kx := -hx + 0.45 + (rong_x - 0.90) * float(ki) / float(so_keo)
			hop(st_go, c + Vector3(kx, -0.11, hz - 0.34), Vector3(0.075, 0.10, 0.66), GO_TOI)
			hop(st_go, c + Vector3(kx, -0.11, -hz + 0.34), Vector3(0.075, 0.10, 0.66), GO_TOI)


## Mái ngói đầu hồi miền Nam (dùng cho nhà vườn vách ván k=2: nóc vữa cổ + mũi ngói 3D + hàng đầu kèo gỗ).
static func _mai_ngoi_mien_nam(st_mai: SurfaceTool, st_go: SurfaceTool, st_vua: SurfaceTool, c: Vector3, rong_x: float, sau_z: float, cao: float, noc_ngang := true, chi_tiet := true) -> void:
	var hx := rong_x * 0.5
	var hz := sau_z * 0.5
	var VUA_NOC := Color(0.46, 0.42, 0.35, 0.0)
	var VIEN_NGOI := Color(0.68, 0.60, 0.50)
	if noc_ngang:
		_mai_banh_it_mien_nam(st_mai, st_go, st_vua, c, rong_x, sau_z, rong_x * 0.48, cao, chi_tiet)
	else:
		mai(st_mai, c, sau_z, rong_x, cao, Color.WHITE, VIEN_NGOI, false, VUA_NOC, false)
		_tru_noi(st_vua, c + Vector3(0.0, cao + 0.10, -hz - 0.12), c + Vector3(0.0, cao + 0.10, hz + 0.12), 0.13, 0.13, VUA_NOC, 6)
		if chi_tiet:
			_hang_mui_ngoi_3d(st_mai, c + Vector3(-hx, 0.02, -hz + 0.15), c + Vector3(-hx, 0.02, hz - 0.15), Vector3(-1.0, -0.45, 0.0), 0.42)
			_hang_mui_ngoi_3d(st_mai, c + Vector3(hx, 0.02, -hz + 0.15), c + Vector3(hx, 0.02, hz - 0.15), Vector3(1.0, -0.45, 0.0), 0.42)
		for s in [-1.0, 1.0]:
			hop(st_go, c + Vector3(s * (hx - 0.12), -0.08, 0.0), Vector3(0.08, 0.14, sau_z), GO_TOI)
			if chi_tiet:
				for kz in range(-3, 4):
					hop(st_go, c + Vector3(s * (hx - 0.26), -0.10, float(kz) * (sau_z / 7.2)), Vector3(0.56, 0.11, 0.08), GO_TOI)


## 4 mẫu nhà dân miền Tây & Khmer Tri Tôn cũ kỹ chân thật (mái ngói miền Nam đóng rêu, cột cũ rêu mốc, vách ván mục, mái lá, tôn rỉ):
## kieu 0 = Nhà 3 gian mái ngói miền Nam (ngói đất nung đóng rêu + mái hiên ngói + 4 cột hiên cũ kỹ + chái bếp ngói)
## kieu 1 = Nhà sàn gỗ Khmer cũ kỹ (cột gỗ thâm đen ngấm lũ + giằng chéo + mái lá dừa nước cũ mục)
## kieu 2 = Nhà vườn miền Tây cũ vách ván + mái ngói miền Nam + chái bếp tôn rỉ sét nặng + cột gỗ cũ kê đá
## kieu 3 = Nhà cấp 4 Nam Bộ cũ tường vôi ố mưa + cột gạch rêu mốc + mái tôn xanh bạc phếch rỉ sét.
static func nha(kieu: int, chi_tiet := true) -> ArrayMesh:
	var k := kieu % 4
	var mesh := ArrayMesh.new()
	var st_than := _bat_dau()
	var st_bt := _bat_dau()
	var st_mai := _bat_dau()
	var st_mai_phu := _bat_dau()
	var co_mai_phu := false
	var CUA_TOI := Color(0.09, 0.06, 0.04, 0.5)
	var KHUNG_GO := Color(0.20, 0.13, 0.08, 0.5)
	var CUA_XANH_CU := Color(0.14, 0.24, 0.20, 0.5)

	if k == 0:
		# === KIỂU 0: NHÀ 3 GIAN MÁI NGÓI MIỀN NAM CŨ KỸ (NGÓI ĐẤT NUNG ĐÓNG RÊU + CỘT HIÊN CŨ + CHÁI BẾP NGÓI) ===
		var VOI_VANG_CU := Color(0.68, 0.58, 0.40, 0.0)
		var VOI_COT := Color(0.62, 0.54, 0.40, 0.0)
		var CHAN_REU := Color(0.44, 0.41, 0.34, 0.0)
		# Nền gạch xi măng cũ cắm móng sâu -0.85 m xuống gò đất gồ ghề + bậc tam cấp cắm sâu không hở chân!
		hop(st_bt, Vector3(0.0, -0.17, 0.45), Vector3(8.1, 1.38, 8.2), Color(0.56, 0.52, 0.46))
		hop(st_bt, Vector3(0.0, -0.34, 4.78), Vector3(2.8, 0.72, 0.90), Color(0.52, 0.48, 0.42))
		for i in 3:
			hop(st_bt, Vector3(0.0, 0.08 + i * 0.15, 4.78 - i * 0.26), Vector3(2.8, 0.17, 0.30), Color(0.56, 0.52, 0.46))
		# Thân nhà 3 gian tường vôi vàng cũ ố mưa (x = -3.8..3.8, z = -3.3..2.1) + chân tường tối chống ẩm
		hop(st_than, Vector3(0.0, 1.05, -0.60), Vector3(7.68, 1.15, 5.48), CHAN_REU)
		hop(st_than, Vector3(0.0, 2.38, -0.60), Vector3(7.60, 3.65, 5.40), VOI_VANG_CU)
		# 4 trụ bổ tường (pilaster) góc nhà tạo chiều sâu kiến trúc nhà xưa miền Nam
		for sx in [-3.82, 3.82]:
			for sz in [-3.30, 2.10]:
				hop(st_than, Vector3(sx, 2.35, sz), Vector3(0.28, 3.70, 0.28), VOI_COT.darkened(0.08))
		# 4 CỘT HIÊN BÁT GIÁC/VUÔNG CŨ KỸ (chân bệ bê tông mẻ rêu + cổ cột đắp gờ + thân vữa tróc lộ gạch đỏ + đầu cột & con sơn gỗ cũ)
		for cx in [-3.65, -1.25, 1.25, 3.65]:
			hop(st_bt, Vector3(cx, 0.78, 4.18), Vector3(0.46, 0.58, 0.46), Color(0.46, 0.43, 0.37))
			hop(st_bt, Vector3(cx, 1.12, 4.18), Vector3(0.38, 0.12, 0.38), Color(0.42, 0.39, 0.33))
			tru(st_than, Vector3(cx, 1.14, 4.18), 2.18, 0.175, VOI_COT, 8, 0.162)
			hop(st_than, Vector3(cx, 3.24, 4.18), Vector3(0.36, 0.10, 0.36), VOI_COT.darkened(0.14))
			hop(st_than, Vector3(cx, 3.36, 4.18), Vector3(0.44, 0.14, 0.44), VOI_COT.darkened(0.18))
			# Xà ngang gỗ cũ đỡ mái hiên nối vào tường nhà + chống kèo gỗ (con sơn)
			dam(st_than, Vector3(cx, 3.44, 4.18), Vector3(cx, 3.74, 2.10), 0.13, GO_TOI)
			dam(st_than, Vector3(cx, 2.64, 4.18), Vector3(cx, 3.42, 3.42), 0.085, GO_TOI)
			dam(st_than, Vector3(cx, 2.95, 2.12), Vector3(cx, 3.65, 2.78), 0.075, GO_TOI)
		# Đà gỗ dọc mặt hiên + hàng đòn tay gỗ dưới mái hiên + lan can gạch xây lửng rêu phong
		hop(st_than, Vector3(0.0, 3.44, 4.18), Vector3(7.95, 0.16, 0.16), GO_TOI)
		hop(st_than, Vector3(0.0, 3.66, 3.15), Vector3(8.10, 0.11, 0.11), GO_TOI)
		for s in [-1.0, 1.0]:
			hop(st_than, Vector3(s * 2.45, 0.94, 4.18), Vector3(2.20, 0.82, 0.18), VOI_COT.darkened(0.10))
			hop(st_bt, Vector3(s * 2.45, 1.38, 4.18), Vector3(2.28, 0.09, 0.25), Color(0.48, 0.44, 0.38))
			hop(st_than, Vector3(s * 3.65, 0.94, 3.15), Vector3(0.18, 0.82, 2.00), VOI_COT.darkened(0.10))
		# Hệ cửa bức bàn / lá sách gỗ cũ 3 gian mặt tiền (gian giữa cửa chính 4 cánh, 2 gian bên cửa sổ lá sách + ô bông gió)
		hop(st_than, Vector3(0.0, 1.72, 2.12), Vector3(2.10, 2.35, 0.10), KHUNG_GO)
		hop(st_than, Vector3(0.0, 1.66, 2.15), Vector3(1.86, 2.12, 0.08), CUA_TOI)
		for s in [-1.0, 1.0]:
			hop(st_than, Vector3(s * 1.15, 1.68, 2.24), Vector3(0.44, 2.10, 0.05), CUA_XANH_CU)
			hop(st_than, Vector3(s * 2.48, 1.88, 2.12), Vector3(1.20, 1.32, 0.10), KHUNG_GO)
			hop(st_than, Vector3(s * 2.48, 1.88, 2.15), Vector3(0.98, 1.10, 0.08), CUA_TOI)
			hop(st_than, Vector3(s * 2.48, 2.66, 2.12), Vector3(1.20, 0.24, 0.09), GO_TOI)
		# Cửa sổ hông trái có ô văng che mưa
		for wz in [-1.9, 0.5]:
			hop(st_than, Vector3(-3.82, 1.92, wz), Vector3(0.10, 1.24, 1.18), KHUNG_GO)
			hop(st_than, Vector3(-3.85, 1.92, wz), Vector3(0.08, 1.02, 0.96), CUA_TOI)
			hop(st_than, Vector3(-3.98, 2.62, wz), Vector3(0.36, 0.08, 1.40), CHAN_REU)
		# Chái bếp nhỏ liền kề hông phải (+X) xây tường thấp cắm móng sâu xuống gò đất
		hop(st_bt, Vector3(4.85, -0.24, -1.05), Vector3(2.35, 1.18, 4.35), Color(0.50, 0.46, 0.40))
		hop(st_than, Vector3(4.80, 1.56, -1.05), Vector3(2.15, 2.55, 4.05), VOI_VANG_CU.darkened(0.14))
		hop(st_than, Vector3(5.89, 1.65, -0.5), Vector3(0.09, 1.05, 0.95), KHUNG_GO)
		hop(st_than, Vector3(5.92, 1.65, -0.5), Vector3(0.07, 0.85, 0.78), CUA_TOI)
		# MÁI BÁNH ÍT 4 DỐC CHUẨN NGÓI MIỀN NAM (độ võng chân mái + bờ nóc/4 bờ quyết vữa cổ + hàng mũi ngói ống 3D + đầu kèo gỗ)
		_mai_banh_it_mien_nam(st_mai, st_than, st_than, Vector3(0.0, 4.18, -0.60), 9.1, 6.8, 4.5, 2.48, chi_tiet)
		# Mái hiên ngói hạ cấp dốc dịu (lồng sâu dưới diềm mái chính + đà che khe không lộ tia trời!) + mũi ngói ống 3D + ván diềm gỗ cũ
		hop(st_than, Vector3(0.0, 4.04, 2.12), Vector3(8.10, 0.32, 0.22), GO_TOI)
		hop(st_mai, Vector3(0.0, 3.74, 3.38), Vector3(8.7, 0.12, 2.96), Color(0.95, 0.93, 0.90), Basis(Vector3.RIGHT, 0.25))
		if chi_tiet:
			_hang_mui_ngoi_3d(st_mai, Vector3(-4.20, 3.36, 4.78), Vector3(4.20, 3.36, 4.78), Vector3(0.0, -0.25, 1.0), 0.38)
		hop(st_than, Vector3(0.0, 3.24, 4.62), Vector3(8.6, 0.12, 0.06), GO_TOI)
		# Mái ngói chái bếp dốc xuôi ra ngoài bên hông phải + mũi ngói 3D
		hop(st_mai, Vector3(4.98, 2.98, -1.05), Vector3(2.75, 0.10, 4.65), Color(0.90, 0.86, 0.82), Basis(Vector3.FORWARD, 0.28))
		if chi_tiet:
			_hang_mui_ngoi_3d(st_mai, Vector3(6.28, 2.60, -3.20), Vector3(6.28, 2.60, 1.10), Vector3(1.0, -0.28, 0.0), 0.42)

	elif k == 1:
		# === KIỂU 1: NHÀ SÀN GỖ KHMER CŨ KỸ MÁI LÁ DỪA NƯỚC MỤC (CỘT GỖ & BỆ BÊ TÔNG CẮM SÂU XUỐNG ĐẤT GỒ GHỀ!) ===
		for x in [-2.65, 0.0, 2.65]:
			for z in [-3.4, 0.2, 2.4, 4.1]:
				hop(st_bt, Vector3(x, -0.26, z), Vector3(0.46, 1.10, 0.46), Color(0.50, 0.46, 0.40))
				tru(st_than, Vector3(x, -0.20, z), 2.16, 0.125, GO_TOI, 6, 0.105)
		# Thanh giằng chéo gỗ cũ chống rung dưới gầm nhà sàn
		for z in [-3.4, 2.4]:
			dam(st_than, Vector3(-2.65, 0.42, z), Vector3(0.0, 1.78, z), 0.075, GO_TOI)
			dam(st_than, Vector3(2.65, 0.42, z), Vector3(0.0, 1.78, z), 0.075, GO_TOI)
		for z in [-3.4, 0.2, 2.4, 4.1]:
			hop(st_than, Vector3(0.0, 1.82, z), Vector3(5.6, 0.16, 0.14), GO_TOI)
		for x in [-2.65, 0.0, 2.65]:
			hop(st_than, Vector3(x, 1.72, 0.35), Vector3(0.14, 0.14, 7.8), GO_TOI)
		hop(st_than, Vector3(0.0, 1.96, 0.35), Vector3(5.85, 0.14, 7.95), GO)
		# Cột gỗ hiên trước cũ nứt nẻ + chống kèo gỗ
		for x in [-2.65, -0.85, 0.85, 2.65]:
			tru(st_than, Vector3(x, 2.02, 4.10), 2.42, 0.098, GO_TOI, 6, 0.088)
			dam(st_than, Vector3(x, 3.85, 4.10), Vector3(x, 4.38, 3.55), 0.065, GO_TOI)
		for s in [-1.0, 1.0]:
			hop(st_than, Vector3(s * 1.75, 2.88, 4.10), Vector3(1.85, 0.09, 0.08), GO)
			hop(st_than, Vector3(s * 1.75, 2.42, 4.10), Vector3(1.85, 0.07, 0.06), GO_TOI)
			hop(st_than, Vector3(s * 2.65, 2.88, 3.25), Vector3(0.08, 0.09, 1.75), GO)
			hop(st_than, Vector3(s * 2.65, 2.42, 3.25), Vector3(0.06, 0.07, 1.75), GO_TOI)
		hop(st_than, Vector3(0.0, 3.24, -0.55), Vector3(5.4, 2.42, 5.75), GO.darkened(0.12))
		hop(st_than, Vector3(0.0, 2.98, 2.34), Vector3(1.36, 1.92, 0.08), KHUNG_GO)
		hop(st_than, Vector3(0.0, 2.95, 2.36), Vector3(1.14, 1.78, 0.06), CUA_TOI)
		hop(st_than, Vector3(-0.78, 2.95, 2.44), Vector3(0.42, 1.76, 0.05), GO.lightened(0.05))
		hop(st_than, Vector3(0.78, 2.95, 2.44), Vector3(0.42, 1.76, 0.05), GO.lightened(0.05))
		for s in [-1.0, 1.0]:
			for wz in [-1.8, 0.6]:
				hop(st_than, Vector3(s * 2.71, 3.35, wz), Vector3(0.08, 1.05, 1.15), KHUNG_GO)
				hop(st_than, Vector3(s * 2.73, 3.35, wz), Vector3(0.06, 0.88, 0.96), CUA_TOI)
				hop(st_than, Vector3(s * 2.86, 3.92, wz), Vector3(0.32, 0.07, 1.32), GO_TOI)
		for i in 7:
			var t := float(i) / 6.0
			hop(st_than, Vector3(0.0, 0.24 + t * 1.68, 5.45 - t * 1.25), Vector3(1.05, 0.06, 0.24), GO)
		for s in [-1.0, 1.0]:
			dam(st_than, Vector3(s * 0.56, 0.10, 5.55), Vector3(s * 0.56, 1.95, 4.15), 0.08, GO_TOI)
			dam(st_than, Vector3(s * 0.56, 0.88, 5.55), Vector3(s * 0.56, 2.82, 4.15), 0.06, GO)
		# Mái lá dừa nước cũ mục vươn rộng che cả hiên trước
		mai(st_mai, Vector3(0.0, 4.38, 0.45), 9.6, 7.5, 2.42, Color.WHITE, Color(0.40, 0.30, 0.20), false, Color(0.34, 0.25, 0.17), false)

	elif k == 2:
		# === KIỂU 2: NHÀ VƯỜN MIỀN TÂY CŨ VÁCH VÁN + MÁI NGÓI MIỀN NAM + CHÁI BẾP TÔN RỈ SÉT NẶNG ===
		var VACH_GO := Color(0.34, 0.24, 0.15, 0.5)
		var CHAN_GACH := Color(0.52, 0.46, 0.37, 0.0)
		hop(st_bt, Vector3(0.0, -0.22, 0.0), Vector3(6.3, 1.26, 8.5), Color(0.54, 0.50, 0.44))
		hop(st_than, Vector3(0.0, 0.92, -0.45), Vector3(5.65, 1.10, 6.2), CHAN_GACH)
		hop(st_than, Vector3(0.0, 2.58, -0.45), Vector3(5.58, 2.30, 6.15), VACH_GO)
		hop(st_bt, Vector3(3.85, -0.24, -1.2), Vector3(2.3, 1.12, 4.2), Color(0.52, 0.48, 0.42))
		hop(st_than, Vector3(3.80, 1.55, -1.2), Vector3(2.1, 2.55, 3.9), VACH_GO.darkened(0.14))
		# 4 cột gỗ tròn cũ kỹ kê trên tảng đá/bê tông rêu mốc + đà gỗ đỡ hiên
		for x in [-2.6, -0.9, 0.9, 2.6]:
			hop(st_bt, Vector3(x, 0.42, 3.85), Vector3(0.34, 0.26, 0.34), Color(0.48, 0.46, 0.40))
			tru(st_than, Vector3(x, 0.50, 3.85), 2.65, 0.10, GO_TOI, 6, 0.088)
			dam(st_than, Vector3(x, 2.70, 3.85), Vector3(x, 3.12, 3.25), 0.065, GO_TOI)
		hop(st_than, Vector3(0.0, 3.14, 3.85), Vector3(5.6, 0.12, 0.12), GO_TOI)
		hop(st_than, Vector3(0.0, 1.56, 2.66), Vector3(1.42, 2.12, 0.10), KHUNG_GO)
		hop(st_than, Vector3(0.0, 1.52, 2.69), Vector3(1.20, 1.96, 0.08), CUA_TOI)
		for s in [-1.0, 1.0]:
			hop(st_than, Vector3(s * 1.78, 1.82, 2.66), Vector3(0.98, 1.15, 0.10), KHUNG_GO)
			hop(st_than, Vector3(s * 1.78, 1.82, 2.69), Vector3(0.78, 0.94, 0.08), CUA_TOI)
		for wz in [-2.0, 0.4]:
			hop(st_than, Vector3(-2.80, 1.85, wz), Vector3(0.10, 1.12, 1.05), KHUNG_GO)
			hop(st_than, Vector3(-2.83, 1.85, wz), Vector3(0.08, 0.92, 0.85), CUA_TOI)
		# Mái chính lợp ngói đất nung miền Nam cũ rêu phong + mái hiên ngói
		_mai_ngoi_mien_nam(st_mai, st_than, st_than, Vector3(0.0, 3.72, -0.45), 7.2, 7.6, 2.08, false, chi_tiet)
		hop(st_mai, Vector3(0.0, 3.08, 3.45), Vector3(6.5, 0.09, 2.25), Color(0.92, 0.88, 0.84), Basis(Vector3.RIGHT, 0.24))
		# Chái bếp bên hông lợp tôn cũ rỉ sét nặng dốc xuôi ra ngoài (phối cảnh miền Tây cực thật!)
		hop(st_mai_phu, Vector3(3.95, 2.86, -1.2), Vector3(2.68, 0.07, 4.48), Color(0.90, 0.86, 0.82), Basis(Vector3.FORWARD, 0.26))
		co_mai_phu = true

	else:
		# === KIỂU 3: NHÀ CẤP 4 NAM BỘ CŨ TƯỜNG VÔI Ố MƯA + CỘT GẠCH RÊU MỐC + MÁI TÔN XANH BẠC PHẾCH RỈ SÉT ===
		var VANG_KEM_CU := Color(0.66, 0.60, 0.46, 0.0)
		var CHAN_TUONG := Color(0.45, 0.42, 0.36, 0.0)
		hop(st_bt, Vector3(0.0, -0.18, 0.25), Vector3(6.4, 1.36, 8.9), Color(0.56, 0.52, 0.46))
		hop(st_bt, Vector3(0.0, -0.34, 4.85), Vector3(2.4, 0.72, 0.90), Color(0.52, 0.49, 0.44))
		for i in 3:
			hop(st_bt, Vector3(0.0, 0.08 + i * 0.14, 4.95 - i * 0.26), Vector3(2.4, 0.16, 0.30), Color(0.54, 0.51, 0.46))
		hop(st_than, Vector3(0.0, 1.05, -0.70), Vector3(5.96, 1.15, 6.26), CHAN_TUONG)
		hop(st_than, Vector3(0.0, 2.32, -0.70), Vector3(5.9, 3.65, 6.2), VANG_KEM_CU)
		# 4 cột gạch cũ rêu chân + đầu cột vữa cũ + đà hiên gỗ
		for x in [-2.8, -1.1, 1.1, 2.8]:
			hop(st_bt, Vector3(x, 0.76, 4.35), Vector3(0.38, 0.58, 0.38), Color(0.50, 0.47, 0.41))
			hop(st_than, Vector3(x, 2.08, 4.35), Vector3(0.28, 2.28, 0.28), VANG_KEM_CU.darkened(0.10))
			hop(st_than, Vector3(x, 3.16, 4.35), Vector3(0.36, 0.14, 0.36), CHAN_TUONG)
		for s in [-1.0, 1.0]:
			hop(st_than, Vector3(s * 1.95, 0.92, 4.35), Vector3(1.65, 0.85, 0.18), VANG_KEM_CU.darkened(0.12))
			hop(st_than, Vector3(s * 2.80, 0.92, 3.35), Vector3(0.18, 0.85, 1.95), VANG_KEM_CU.darkened(0.12))
		hop(st_than, Vector3(0.0, 1.68, 2.42), Vector3(1.56, 2.25, 0.10), CUA_XANH_CU)
		hop(st_than, Vector3(0.0, 1.62, 2.45), Vector3(1.32, 2.05, 0.08), CUA_TOI)
		for s in [-1.0, 1.0]:
			hop(st_than, Vector3(s * 1.90, 1.88, 2.42), Vector3(1.10, 1.25, 0.10), CUA_XANH_CU)
			hop(st_than, Vector3(s * 1.90, 1.88, 2.45), Vector3(0.88, 1.02, 0.08), CUA_TOI)
			for wz in [-2.0, 0.5]:
				hop(st_than, Vector3(s * 2.97, 1.92, wz), Vector3(0.10, 1.20, 1.18), CUA_XANH_CU)
				hop(st_than, Vector3(s * 3.00, 1.92, wz), Vector3(0.08, 0.98, 0.94), CUA_TOI)
				hop(st_than, Vector3(s * 3.12, 2.58, wz), Vector3(0.32, 0.07, 1.38), CHAN_TUONG)
		mai(st_mai, Vector3(0.0, 4.10, -0.70), 7.4, 7.6, 2.05, Color.WHITE, Color(0.62, 0.56, 0.45), false, Color(0.46, 0.44, 0.40), false)
		hop(st_mai, Vector3(0.0, 3.22, 3.60), Vector3(6.8, 0.08, 2.65), Color(0.90, 0.92, 0.90), Basis(Vector3.RIGHT, 0.25))

	st_than.index()
	st_than.commit(mesh)
	mesh.surface_set_material(0, vat_lieu())
	st_bt.index()
	st_bt.commit(mesh)
	mesh.surface_set_material(1, vat_lieu_be_tong())
	st_mai.index()
	st_mai.commit(mesh)
	var mai_idx: int = 0 if (k == 0 or k == 2) else (1 if k == 1 else 3)
	mesh.surface_set_material(2, _vat_lieu_mai_nha(mai_idx))
	if co_mai_phu:
		st_mai_phu.index()
		st_mai_phu.commit(mesh)
		mesh.surface_set_material(3, _vat_lieu_mai_nha(2))
	return _gan_shadow_mesh_kin(mesh)


## Proxy siêu nhẹ (~36 tam giác/nhà thay vì 1.226 tam giác!) cho hàng trăm ngôi nhà làng xa > 290 m:
## giữ đúng hình khối mái ngói/lá/tôn rỉ + tường vôi/gỗ miền Tây, tiết kiệm ~950.000 tam giác/khung!
static func nha_xa(kieu: int) -> ArrayMesh:
	var k := kieu % 4
	var mesh := ArrayMesh.new()
	var st_than := _bat_dau()
	var st_mai := _bat_dau()
	var w := 7.6 if k == 0 else (5.5 if k == 1 else 5.8)
	var d := 6.0 if k == 0 else 6.6
	var h := 3.6 if k != 1 else 4.2
	var col_than: Color = Color(0.66, 0.56, 0.40, 0.0) if k == 0 else (GO.darkened(0.10) if k == 1 else (Color(0.38, 0.28, 0.19, 0.5) if k == 2 else Color(0.64, 0.58, 0.45, 0.0)))
	# Thân nhà chính (1 hộp 12 tam giác) + bóng hiên nhỏ phía trước
	hop(st_than, Vector3(0.0, h * 0.46, -0.3), Vector3(w, h, d), col_than)
	# Mái dốc 2 chiều + 2 đầu hồi (10 tam giác) dùng đúng shader mái ngói/lá/tôn
	var hx := w * 0.58
	var hz := d * 0.58
	var y0 := h * 0.94
	var y_top := y0 + (2.35 if k == 0 else 2.05)
	var nl := Vector3(-(y_top - y0), hx, 0.0)
	var nr := Vector3(y_top - y0, hx, 0.0)
	_quad(st_mai, Vector3(-hx, y0, -hz), Vector3(-hx, y0, hz), Vector3(0.0, y_top, hz), Vector3(0.0, y_top, -hz), Color.WHITE, nl)
	_quad(st_mai, Vector3(hx, y0, -hz), Vector3(hx, y0, hz), Vector3(0.0, y_top, hz), Vector3(0.0, y_top, -hz), Color.WHITE, nr)
	_tri(st_than, Vector3(-hx * 0.92, y0, -hz * 0.94), Vector3(hx * 0.92, y0, -hz * 0.94), Vector3(0.0, y_top * 0.98, -hz * 0.94), col_than.darkened(0.14), Vector3(0, 0, -1))
	_tri(st_than, Vector3(-hx * 0.92, y0, hz * 0.94), Vector3(hx * 0.92, y0, hz * 0.94), Vector3(0.0, y_top * 0.98, hz * 0.94), col_than.darkened(0.14), Vector3(0, 0, 1))
	st_than.index()
	st_than.commit(mesh)
	mesh.surface_set_material(0, vat_lieu())
	st_mai.index()
	st_mai.commit(mesh)
	var mai_idx: int = 0 if (k == 0 or k == 2) else (1 if k == 1 else 3)
	mesh.surface_set_material(1, _vat_lieu_mai_nha(mai_idx))
	return mesh


## Khán đài dài theo Z, bậc ngồi lên dần về phía -X: bê tông phong hoá ambientCG + kèo thép + băng-rôn lễ hội.
static func khan_dai(dai := 36.0) -> Array:
	var mesh := ArrayMesh.new()
	var ghe := []

	# Surface 0: mái ngói đất nung miền Nam đóng rêu cũ kỹ + hàng mũi ngói ống 3D dọc mặt tiền khán đài
	var st_mai := _bat_dau()
	mai(st_mai, Vector3(-2.2, 5.6, 0), dai + 2.0, 7.6, 2.5, Color.WHITE, Color(0.50, 0.42, 0.34), false, Color(0.42, 0.36, 0.30), false)
	_hang_mui_ngoi_3d(st_mai, Vector3(1.58, 5.58, -(dai * 0.5 + 0.8)), Vector3(1.58, 5.58, dai * 0.5 + 0.8), Vector3(1.0, -0.58, 0.0), 0.52)
	st_mai.index()
	st_mai.commit(mesh)
	mesh.surface_set_material(0, _vat_lieu_mai_nha(0))

	# Surface 1: bậc ngồi & cột bê tông-gạch cũ rêu mốc (tróc vữa lộ gạch đỏ!) + đế chân cột sứt mẻ + vì kèo gỗ cũ
	var st_bt := _bat_dau()
	for i in 5:
		var h := 0.6 + i * 0.45
		hop(st_bt, Vector3(-i * 1.0, (h - 0.55) * 0.5, 0), Vector3(1.0, h + 0.55, dai), Color(0.54, 0.50, 0.43).darkened(0.10 * (i % 2)))
		var z := -dai * 0.5 + 0.6
		while z < dai * 0.5 - 0.5:
			ghe.append(Vector3(-i * 1.0, h, z))
			z += 0.62
	for zi in range(-3, 4):
		var zp := zi * dai / 6.4
		for x in [0.6, -5.0]:
			# Chân đế cột bê tông cũ sứt mẻ cắm sâu -0.55 m + thân cột to cũ kỹ tróc vữa rêu mốc + cổ cột & đầu cột
			hop(st_bt, Vector3(x, 0.08, zp), Vector3(0.52, 1.28, 0.52), Color(0.40, 0.37, 0.31))
			hop(st_bt, Vector3(x, 0.78, zp), Vector3(0.42, 0.14, 0.42), Color(0.36, 0.33, 0.28))
			tru(st_bt, Vector3(x, 0.0, zp), 5.6, 0.175, Color(0.48, 0.44, 0.37), 8, 0.155)
			hop(st_bt, Vector3(x, 5.36, zp), Vector3(0.40, 0.14, 0.40), Color(0.42, 0.38, 0.32))
			hop(st_bt, Vector3(x, 5.50, zp), Vector3(0.48, 0.16, 0.48), Color(0.38, 0.35, 0.29))
		# Vì kèo gỗ cũ đầy đủ (xà ngang, trụ trốn giữa, thanh giằng chéo hai đầu)
		dam(st_bt, Vector3(-5.0, 5.45, zp), Vector3(0.85, 5.45, zp), 0.14, Color(0.22, 0.15, 0.10))
		dam(st_bt, Vector3(-2.2, 5.45, zp), Vector3(-2.2, 7.85, zp), 0.12, Color(0.22, 0.15, 0.10))
		dam(st_bt, Vector3(0.6, 4.55, zp), Vector3(-0.55, 5.45, zp), 0.095, Color(0.22, 0.15, 0.10))
		dam(st_bt, Vector3(-5.0, 4.55, zp), Vector3(-3.85, 5.45, zp), 0.095, Color(0.22, 0.15, 0.10))
	# Dầm xà dọc gỗ cũ trước hiên + bờ nóc vữa cổ + hàng đầu kèo gỗ dưới diềm mái ngói
	hop(st_bt, Vector3(0.65, 5.42, 0.0), Vector3(0.18, 0.30, dai + 1.0), Color(0.22, 0.15, 0.10))
	_tru_noi(st_bt, Vector3(-2.2, 8.16, -(dai * 0.5 + 1.1)), Vector3(-2.2, 8.16, dai * 0.5 + 1.1), 0.16, 0.16, Color(0.44, 0.40, 0.34), 6)
	for kz in range(-12, 13):
		hop(st_bt, Vector3(1.25, 5.52, float(kz) * 1.45), Vector3(0.75, 0.11, 0.10), Color(0.20, 0.14, 0.09))
	st_bt.index()
	st_bt.commit(mesh)
	mesh.surface_set_material(1, vat_lieu_be_tong())

	# Surface 2: Băng-rôn đỏ vàng lễ hội Đua Bò 8 Núi · Tỉnh Mèo mặt tiền khán đài (tỉ lệ chuẩn 6.4:1 không méo chữ!)
	var st_bn := SurfaceTool.new()
	st_bn.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bx := 1.66
	var by0 := 4.18
	var by1 := 5.62
	var bz := 4.61
	var p0 := Vector3(bx, by0, bz)
	var p1 := Vector3(bx, by0, -bz)
	var p2 := Vector3(bx, by1, -bz)
	var p3 := Vector3(bx, by1, bz)
	for v in [[p0, Vector2(0, 1)], [p1, Vector2(1, 1)], [p2, Vector2(1, 0)],
			[p0, Vector2(0, 1)], [p2, Vector2(1, 0)], [p3, Vector2(0, 0)]]:
		st_bn.set_normal(Vector3(1, 0, 0))
		st_bn.set_uv(v[1])
		st_bn.add_vertex(v[0])
	st_bn.index()
	st_bn.commit(mesh)
	mesh.surface_set_material(2, vat_lieu_banner())
	return [_gan_shadow_mesh_kin(mesh), ghe]


## Cổng chào: trụ ở z = ±5, gắn chân đế bê tông phong hoá + băng-rôn chào mừng lễ hội 2 mặt.
static func cong() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := _bat_dau()
	for s in [-1.0, 1.0]:
		hop(st, Vector3(0, 3.6, s * 5.0), Vector3(1.0, 7.2, 1.0), Color(0.54, 0.13, 0.08, 0.0))
		hop(st, Vector3(0, 0.0, s * 5.0), Vector3(1.52, 1.24, 1.52), TRANG.darkened(0.16))
		hop(st, Vector3(0, 1.05, s * 5.0), Vector3(1.22, 0.9, 1.22), KEM)
		hop(st, Vector3(0, 7.25, s * 5.0), Vector3(1.32, 0.3, 1.32), VANG)
	hop(st, Vector3(0, 6.6, 0), Vector3(0.62, 1.65, 10.0), Color(0.56, 0.12, 0.08, 0.0))
	hop(st, Vector3(0, 5.74, 0), Vector3(0.76, 0.12, 10.2), VANG)
	hop(st, Vector3(0, 7.45, 0), Vector3(0.82, 0.14, 11.4), VANG)
	mai(st, Vector3(0, 7.5, 0), 12.0, 2.2, 1.6, DO_MAI, VANG, true, VANG, false)
	st.index()
	st.commit(mesh)
	mesh.surface_set_material(0, vat_lieu())

	# Băng-rôn chào mừng 2 mặt trên xà ngang cổng chào (hướng +X vào sân & -X ra ngoài)
	var st_bn := SurfaceTool.new()
	st_bn.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.34
		var q0 := Vector3(x, 5.92, 4.45 * side)
		var q1 := Vector3(x, 5.92, -4.45 * side)
		var q2 := Vector3(x, 7.24, -4.45 * side)
		var q3 := Vector3(x, 7.24, 4.45 * side)
		for v in [[q0, Vector2(0, 1)], [q1, Vector2(1, 1)], [q2, Vector2(1, 0)],
				[q0, Vector2(0, 1)], [q2, Vector2(1, 0)], [q3, Vector2(0, 0)]]:
			st_bn.set_normal(Vector3(side, 0, 0))
			st_bn.set_uv(v[1])
			st_bn.add_vertex(v[0])
	st_bn.index()
	st_bn.commit(mesh)
	mesh.surface_set_material(1, vat_lieu_banner())
	return _gan_shadow_mesh_kin(mesh)


## Ống trụ tròn nối hai điểm a -> b (thay cho thanh vuông cứng).
static func _tru_noi(st: SurfaceTool, a: Vector3, b: Vector3, r1: float, r2: float, col: Color, canh := 10) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var y := d / l
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	var z := x.cross(y)
	for i in canh:
		var a0 := TAU * i / canh
		var a1 := TAU * (i + 1) / canh
		var u0 := x * cos(a0) + z * sin(a0)
		var u1 := x * cos(a1) + z * sin(a1)
		var n := (u0 + u1).normalized()
		_quad(st, a + u0 * r1, a + u1 * r1, b + u1 * r2, b + u0 * r2, col, n)
		_tri(st, a, a + u1 * r1, a + u0 * r1, col, -y)
		_tri(st, b, b + u0 * r2, b + u1 * r2, col, y)


## Ống gỗ cong trơn liên tục dọc theo mảng điểm pts (dùng tạc ách bò thủ công không lộ khối vuông!).
static func _ong_cong(st: SurfaceTool, pts: Array[Vector3], r_list: Array[float], col: Color, canh := 12) -> void:
	var n_pts := pts.size()
	var rings: Array = []
	var norms: Array = []
	for i in n_pts:
		var tang: Vector3
		if i == 0:
			tang = (pts[1] - pts[0]).normalized()
		elif i == n_pts - 1:
			tang = (pts[i] - pts[i - 1]).normalized()
		else:
			tang = (pts[i + 1] - pts[i - 1]).normalized()
		var up := Vector3.UP if absf(tang.dot(Vector3.UP)) < 0.9 else Vector3.FORWARD
		var side := tang.cross(up).normalized()
		var nup := side.cross(tang).normalized()
		var r := r_list[i]
		var ring := []
		var nr := []
		for j in canh:
			var ang := TAU * j / canh
			var dir := side * cos(ang) + nup * sin(ang)
			ring.append(pts[i] + dir * r)
			nr.append(dir)
		rings.append(ring)
		norms.append(nr)
	for i in n_pts - 1:
		for j in canh:
			var j1 := (j + 1) % canh
			var n: Vector3 = (norms[i][j] + norms[i][j1] + norms[i + 1][j] + norms[i + 1][j1]).normalized()
			_quad(st, rings[i][j], rings[i][j1], rings[i + 1][j1], rings[i + 1][j], col, n)
	# Nắp bo tròn 2 đầu thanh ách
	var d0 := (pts[0] - pts[1]).normalized()
	var d1 := (pts[n_pts - 1] - pts[n_pts - 2]).normalized()
	for j in canh:
		var j1 := (j + 1) % canh
		_tri(st, pts[0] + d0 * r_list[0] * 0.55, rings[0][j1], rings[0][j], col, d0)
		_tri(st, pts[n_pts - 1] + d1 * r_list[n_pts - 1] * 0.55, rings[n_pts - 1][j], rings[n_pts - 1][j1], col, d1)


## Giàn bừa đua Bảy Núi gỗ cứng PBR bo tròn cạnh: ván đứng có thanh nẹp tròn, dầm răng bừa bo cạnh, 10 răng gỗ-sắt.
static func bua() -> ArrayMesh:
	if _mesh_bua != null:
		return _mesh_bua
	var mesh := ArrayMesh.new()
	var st_go := _bat_dau()
	var WGO := Color(0.76, 0.58, 0.42)
	hop(st_go, Vector3(0.0, 0.185, 0.02), Vector3(1.18, 0.048, 0.30), WGO)
	# Viền gỗ tròn 4 cạnh bàn bừa (xóa cảm giác tấm phẳng sắc 90 độ!)
	_tru_noi(st_go, Vector3(-0.62, 0.185, -0.145), Vector3(0.62, 0.185, -0.145), 0.028, 0.028, WGO, 8)
	_tru_noi(st_go, Vector3(-0.62, 0.185, 0.185), Vector3(0.62, 0.185, 0.185), 0.028, 0.028, WGO, 8)
	_tru_noi(st_go, Vector3(-0.60, 0.185, -0.15), Vector3(-0.60, 0.185, 0.19), 0.026, 0.026, WGO, 8)
	_tru_noi(st_go, Vector3(0.60, 0.185, -0.15), Vector3(0.60, 0.185, 0.19), 0.026, 0.026, WGO, 8)
	for nx: float in [-0.46, -0.32, -0.18, 0.18, 0.32, 0.46]:
		_tru_noi(st_go, Vector3(nx, 0.210, -0.12), Vector3(nx, 0.210, 0.16), 0.012, 0.012, WGO.darkened(0.1), 6)
	# Dầm ngang tròn giữ 10 răng bừa
	_tru_noi(st_go, Vector3(-0.67, 0.105, -0.10), Vector3(0.67, 0.105, -0.10), 0.052, 0.052, WGO.darkened(0.08), 10)
	_tru_noi(st_go, Vector3(0.0, 0.205, -0.05), Vector3(0.0, 0.215, -0.30), 0.055, 0.044, WGO, 10)
	_tru_noi(st_go, Vector3(-0.34, 0.16, 0.04), Vector3(-0.06, 0.22, -0.22), 0.024, 0.022, WGO, 8)
	_tru_noi(st_go, Vector3(0.34, 0.16, 0.04), Vector3(0.06, 0.22, -0.22), 0.024, 0.022, WGO, 8)
	for i in 10:
		var rx := -0.585 + i * 0.13
		tru(st_go, Vector3(rx, -0.02, -0.10), 0.12, 0.015, WGO, 6, 0.022)
	st_go.index()
	st_go.commit(mesh)
	mesh.surface_set_material(0, _vat_lieu_go_bua())

	var st_sat := _bat_dau()
	for i in 10:
		var rx := -0.585 + i * 0.13
		tru(st_sat, Vector3(rx, -0.13, -0.10), 0.12, 0.004, Color.WHITE, 6, 0.015)
	tru(st_sat, Vector3(0.0, 0.21, -0.24), 0.09, 0.016, Color.WHITE, 8, 0.014)
	st_sat.index()
	st_sat.commit(mesh)
	mesh.surface_set_material(1, _vat_lieu_sat_bua())

	var st_day := _bat_dau()
	for sx: float in [-0.08, 0.08]:
		_tru_noi(st_day, Vector3(sx, 0.14, -0.17), Vector3(sx, 0.27, -0.17), 0.018, 0.018, Color.WHITE, 8)
	st_day.index()
	st_day.commit(mesh)
	mesh.surface_set_material(2, _vat_lieu_day_bua())
	_mesh_bua = _gan_shadow_mesh_kin(mesh)
	return _mesh_bua


## Cái ách bò cong điêu khắc tròn trơn (12 cạnh liên tục, KHÔNG khối hộp 90 độ!) + chốt gỗ tròn + dây mây cong.
static func ach() -> ArrayMesh:
	if _mesh_ach != null:
		return _mesh_ach
	var mesh := ArrayMesh.new()
	var st_go := _bat_dau()
	var WGO := Color(0.78, 0.58, 0.36)
	var pts: Array[Vector3] = []
	var radii: Array[float] = []
	var segs := 18
	for i in segs + 1:
		var u := float(i) / float(segs) * 2.0 - 1.0
		var x := u * 0.98
		var arch := 0.058 * exp(-pow((absf(x) - 0.54) / 0.22, 2.0))
		var droop := -0.055 * pow(maxf(absf(x) - 0.72, 0.0) / 0.30, 1.6)
		var z := -0.032 * cos(u * PI)
		pts.append(Vector3(x, 1.22 + arch + droop, z))
		radii.append(lerpf(0.042, 0.024, pow(absf(u), 1.4)))
	_ong_cong(st_go, pts, radii, WGO, 12)
	# 4 thanh chốt cổ (căm ách) bo tròn gọn vừa khít thanh ách (nhô nhẹ 4 cm, không chọc nhọn lên trên!)
	for x: float in [-0.54, 0.54]:
		for o: float in [-0.18, 0.18]:
			_tru_noi(st_go, Vector3(x + o * 0.92, 0.94, 0.0), Vector3(x + o * 1.02, 1.31, 0.0), 0.015, 0.012, WGO.darkened(0.08), 8)
	st_go.index()
	st_go.commit(mesh)
	mesh.surface_set_material(0, _vat_lieu_go_bua())

	var st_day := _bat_dau()
	for x: float in [-0.54, 0.54]:
		var dpts: Array[Vector3] = [
			Vector3(x - 0.17, 0.96, 0.0), Vector3(x - 0.09, 0.89, -0.02),
			Vector3(x, 0.86, -0.03), Vector3(x + 0.09, 0.89, -0.02), Vector3(x + 0.17, 0.96, 0.0)
		]
		var dr: Array[float] = [0.012, 0.012, 0.013, 0.012, 0.012]
		_ong_cong(st_day, dpts, dr, Color.WHITE, 6)
	# Bó dây mây quấn giữa ách nối cần bừa
	_tru_noi(st_day, Vector3(-0.07, 1.24, 0.0), Vector3(0.07, 1.24, 0.0), 0.056, 0.056, Color.WHITE, 10)
	st_day.index()
	st_day.commit(mesh)
	mesh.surface_set_material(1, _vat_lieu_day_bua())
	_mesh_ach = _gan_shadow_mesh_kin(mesh)
	return _mesh_ach
