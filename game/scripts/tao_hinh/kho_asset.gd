class_name KhoAsset
extends RefCounted
## Kho asset dùng chung: sinh mesh thủ tục một lần rồi lưu .res vào assets/sinh/ (lần sau nạp tức thì),
## và giữ các vật liệu/texture nhiễu dùng chung cho toàn cảnh.
## Đổi PHIEN_BAN khi sửa định nghĩa hình để sinh lại.

const PHIEN_BAN := "v1"
const THU_MUC := "res://assets/sinh"

static var _cache := {}
static var _vat_lieu: ShaderMaterial
static var _nhieu: NoiseTexture2D
static var _nhieu_n: NoiseTexture2D


static func _lay(ten: String, tao: Callable) -> Mesh:
	if _cache.has(ten):
		return _cache[ten]
	var duong := "%s/%s_%s.res" % [THU_MUC, ten, PHIEN_BAN]
	var m: Mesh = null
	if ResourceLoader.exists(duong):
		m = load(duong) as Mesh
	if m == null:
		var t0 := Time.get_ticks_msec()
		m = tao.call()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(THU_MUC))
		var loi := ResourceSaver.save(m, duong)
		print("[KhoAsset] sinh %s: %d tam giác, %d ms (lưu: %s)" % [ten, _so_tam_giac(m), Time.get_ticks_msec() - t0, error_string(loi)])
	_cache[ten] = m
	return m


static func _so_tam_giac(m: Mesh) -> int:
	var arr := m.surface_get_arrays(0)
	var idx = arr[Mesh.ARRAY_INDEX]
	if idx != null and idx.size() > 0:
		return idx.size() / 3
	return (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3


static func mesh_bo() -> Mesh:
	return _lay("bo", func(): return Bo.dinh_nghia().tao(0.02, true, 0.05))


static func mesh_nai() -> Mesh:
	return _lay("nai", func(): return NaiBo.dinh_nghia("nai").tao(0.012, true, 0.035))


static func mesh_khan_gia(kieu: String) -> Mesh:
	return _lay("kg_" + kieu, func(): return NaiBo.dinh_nghia(kieu).tao(0.033, false, 0.03, NaiBo.BO_PHAN, true, 1))


static func nhieu() -> Texture2D:
	if _nhieu == null:
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.012
		fn.fractal_octaves = 5
		fn.seed = 7
		_nhieu = NoiseTexture2D.new()
		_nhieu.width = 512
		_nhieu.height = 512
		_nhieu.seamless = true
		_nhieu.generate_mipmaps = true
		_nhieu.noise = fn
	return _nhieu


static func nhieu_n() -> Texture2D:
	if _nhieu_n == null:
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.03
		fn.fractal_octaves = 4
		fn.seed = 11
		_nhieu_n = NoiseTexture2D.new()
		_nhieu_n.width = 512
		_nhieu_n.height = 512
		_nhieu_n.seamless = true
		_nhieu_n.as_normal_map = true
		_nhieu_n.bump_strength = 10.0
		_nhieu_n.generate_mipmaps = true
		_nhieu_n.noise = fn
	return _nhieu_n


static func vat_lieu_shader(duong: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(duong)
	m.set_shader_parameter("nhieu", nhieu())
	m.set_shader_parameter("nhieu_n", nhieu_n())
	return m


static func vat_lieu() -> ShaderMaterial:
	if _vat_lieu == null:
		_vat_lieu = vat_lieu_shader("res://shaders/vat_lieu.gdshader")
	return _vat_lieu
