extends Node3D
## Quản lý sân đua bò Tri Tôn: gắn hai đôi bò thi đấu (luật xuất phát so le: đôi sau đuổi đôi trước),
## kết nối hệ vẽ vết lún động (VetLunDong) và ReflectionProbe phản xạ bầu trời/cây/chùa xuống mặt bùn nước.

const DoiBo := preload("res://thu_tuc/doi_bo.gd")
const NguoiChoiDiBo := preload("res://scripts/nhan_vat/nguoi_choi_di_bo.gd")
const AmThanhLeHoi := preload("res://scripts/am_thanh_le_hoi.gd")
const MuaGiai := preload("res://scripts/mua_giai.gd")
const CheDoMoRong := preload("res://scripts/che_do_mo_rong.gd")
const ChiaManHinh2P := preload("res://scripts/chia_man_hinh_2p.gd")
const CutsceneDienAnh := preload("res://thu_tuc/cutscene_dien_anh.gd")

enum TrangThaiDua { TU_DO, DEM_NGUOC, DANG_DUA, KET_THUC }
enum CheDoChoi { DUA_NHANH, MUA_GIAI, TIME_TRIAL, LOI_DAI, THU_THACH, DOI_KHANG_2P }

signal trang_thai_doi(thong_bao: String)
signal ket_thuc_luot_dua(ket_qua: Dictionary)
signal doi_che_do_2p(bat: bool)
signal bat_dau_luot_dua_moi()
signal trang_thai_cutscene(dang_chay: bool)
signal hien_chon_perk_loi_dai(perks: Array, info: Dictionary)

@export var vet_lun: Node
@export var camera: Camera3D

const NOISE_RES := 128
const _NOISE_MASK := NOISE_RES - 1
const _P_BO0 := &"bo_0"
const _P_BO1 := &"bo_1"
const _P_BUA0 := &"bua_0"
const _P_BUA1 := &"bua_1"
const _P_BO0_DIR := &"bo_0_dir"
const _P_BO1_DIR := &"bo_1_dir"
const _P_BUA0_DIR := &"bua_0_dir"
const _P_BUA1_DIR := &"bua_1_dir"
const _BUA_TOOTH_OFF := Vector3(0.0, 0.0, -0.10)
const DUONG_NUA := Vector2(56.0, 20.0)
const BO_GOC := 13.0
const MUC_NUOC := 0.012
const DO_LUN := 0.24
const DO_GO_BUN := 0.022
const SO_VONG_DUA := 2               ## Vòng 1: Vòng Hô · Vòng 2: Vòng Thả nước rút (chuẩn luật Sene Dolta!)

var doi_truoc: Node3D
var doi_sau: Node3D
var nguoi_choi: Node3D
var ban_do: Node3D
var am_thanh: Node
var mua_giai: Node
var che_do_mo_rong: Node
var split_2p: CanvasLayer
var cutscene: Node
var bat_cutscene := true
var dang_di_bo := false
var dang_2_nguoi := false
var chan_dieu_khien_ui := false      ## true khi Sảnh Vào Game hoặc modal trung tâm đang mở -> chặn phím/chuột rò rỉ xuống gameplay!
var _drive_click_down := false
var _drive_click_pos := Vector2.ZERO

# Trạng thái luật đua Bảy Núi thật + Đa chế độ mở rộng
var trang_thai_dua: TrangThaiDua = TrangThaiDua.TU_DO
var che_do_choi: CheDoChoi = CheDoChoi.DUA_NHANH
var mat_san_idx := 0                 ## 0 = Chuẩn Sene Dolta, 1 = Bùn Đặc, 2 = Mưa Sâu
var ai_tinh_cach_tu_chon := 1        ## 0..3 cá tính AI cho Đua Nhanh
var thu_thach_idx := 0               ## 0..3 thử thách kỹ năng hiện tại
var tt_co_ghost_dang_chay := false
var tt_delta_hien_tai := 0.0
var tt_s1_ghi := 0.0
var p1_thang_2p := 0                 ## Tỉ số 2P Best-of-3 Đổi Vai công bằng
var p2_thang_2p := 0
var van_2p := 1                      ## 1..3
var p1_la_doi_sau := true            ## Ván 1 P1 Đuổi, Ván 2 P2 Đuổi, Ván 3 quyết định!
var _doi_vai_van_sau_2p := false     ## Chỉ đảo vai ở đầu ván kế (không làm camera giật sang đội kia lúc đang diễu hành!)
var _da_chot_xp_p1 := false
var _da_chot_xp_p2 := false
var _xp_hoan_hao_p1 := false
var _xp_hoan_hao_p2 := false
var _pham_quy_vong_ho_cd := 0.0
var vai_doi_sau := true              ## true = bạn cầm lái Đôi Sau đuổi chạm bừa; false = bạn lái Đôi Trước phòng thủ về đích
var do_kho_ai := 1                   ## 0 = Dễ, 1 = Vừa, 2 = Khó
var quay_cham := false
var dem_nguoc_t := 0.0
var _dem_nguoc_so_cu := 4
var thoi_gian_dua := 0.0
var khoang_cach_gan_nhat := 99.0
var ket_qua_cuoi: Dictionary = {}
var _da_bao_vong_tha := false
var _da_chot_xuat_phat := false
var _xuat_phat_hoan_hao := false
var _cho_ket_qua_sau_outro := false
var _giu_fp_truoc_cutscene := false
var _da_bao_vao_san_dat := false
var vua_dat_bo_len_bua := false
var _cb_da_noi_height := false
var _cb_cache: Node3D = null
var _la_mob_san_cached := -1
var _bun_wave_idle_synced := false
var _bun_wave_last_p0 := Vector3(1e9, 0.0, 0.0)
var _bun_wave_last_p1 := Vector3(1e9, 0.0, 0.0)

var _ruong: MeshInstance3D
var _mat_bun: ShaderMaterial
var _noise_grid := PackedFloat32Array()
var _probe: ReflectionProbe
var _probe_delay_frames := 0
var _probe_refresh_frames := 0
var _vet_lun_co_gop := false
var _vet_lun_co_grad := false


func _ready() -> void:
	_khoi_tao_truong_bun()

	# Đôi 1 (đi trước): đôi bò vàng Bảy Núi đặc trưng, nài mặc áo đỏ lễ hội
	doi_truoc = DoiBo.new()
	doi_truoc.name = "DoiBoTruoc"
	doi_truoc.mau_bo = [Color(0.76, 0.54, 0.30), Color(0.68, 0.46, 0.25)]
	doi_truoc.mau_ao = Color(0.76, 0.11, 0.08)
	doi_truoc.mau_khan_co = Color(0.86, 0.12, 0.08)
	doi_truoc.s0 = 33.0
	doi_truoc.toc_do_goc = 9.0
	doi_truoc.lech_lan = -0.65
	add_child(doi_truoc)

	# Đôi 2 (đuổi theo sát phía sau ~9.5 m): đôi bò trắng/xám Khmer, nài mặc áo xanh lam
	doi_sau = DoiBo.new()
	doi_sau.name = "DoiBoSau"
	doi_sau.mau_bo = [Color(0.86, 0.83, 0.77), Color(0.80, 0.75, 0.67)]
	doi_sau.mau_ao = Color(0.10, 0.30, 0.68)
	doi_sau.mau_khan_co = Color(0.92, 0.68, 0.10)
	doi_sau.s0 = 23.5
	doi_sau.toc_do_goc = 9.15
	doi_sau.lech_lan = 0.75
	doi_sau.la_doi_sau = true
	add_child(doi_sau)

	# Kết nối 2 đôi bò để chạy vật lý & AI rượt đuổi thật theo luật Bảy Núi
	doi_truoc.doi_thu = doi_sau
	doi_sau.doi_thu = doi_truoc

	# Đăng ký cả 2 đôi bò vào hệ vết lún động 3 kênh (8 móng thật + răng bừa xoay theo góc trượt + gờ bùn nổi)
	if vet_lun:
		_vet_lun_co_gop = vet_lun.has_method("lay_lun_va_go")
		_vet_lun_co_grad = vet_lun.has_method("lay_grad_lun")
		if vet_lun.has_method("dang_ky_doi"):
			vet_lun.dang_ky_doi(doi_truoc)
			vet_lun.dang_ky_doi(doi_sau)
		elif vet_lun.has_method("dang_ky"):
			vet_lun.dang_ky(doi_truoc.cum_bo, "bo")
			vet_lun.dang_ky(doi_truoc.cum_bua, "bua")
			vet_lun.dang_ky(doi_sau.cum_bo, "bo")
			vet_lun.dang_ky(doi_sau.cum_bua, "bua")

	# ReflectionProbe phủ sân đua (512px trên PC, box_projection -> mặt bùn nước & gốm/vàng phản chiếu rõ cây thốt nốt, cờ & chùa!)
	_probe = ReflectionProbe.new()
	_probe.name = "PhanXaSan"
	_probe.position = Vector3(0, 6.5, 0)
	_probe.size = Vector3(220.0, 36.0, 126.0)
	_probe.max_distance = 1800.0
	_probe.box_projection = true
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_probe.intensity = 1.12
	_probe.blend_distance = 14.0
	_probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	add_child(_probe)
	# Nướng lại probe sau khi BanDoBayNui dựng xong chùa, cây thốt nốt và vành đai lúa 3D
	call_deferred("lam_moi_phan_xa")

	ban_do = get_parent().get_node_or_null("BanDoBayNui") if get_parent() else null

	# Nhân vật Nài Bò góc nhìn thứ 3 (xuống bừa đi bộ tự do khắp bản đồ Tri Tôn)
	nguoi_choi = NguoiChoiDiBo.new()
	nguoi_choi.name = "NguoiChoiDiBo"
	nguoi_choi.mau_ao = Color(0.10, 0.30, 0.68)
	nguoi_choi.san_dua = self
	nguoi_choi.ban_do = ban_do
	nguoi_choi.camera = camera
	if get_parent():
		get_parent().call_deferred("add_child", nguoi_choi)
	else:
		add_child(nguoi_choi)
	if vet_lun and vet_lun.has_method("dang_ky_nguoi_choi"):
		vet_lun.dang_ky_nguoi_choi(nguoi_choi)

	# Âm thanh lễ hội thủ tục (trống Chhay-dăm, quất xà-lul, bùn nước bì bõm, nhạc thắng)
	am_thanh = AmThanhLeHoi.new()
	am_thanh.name = "AmThanhLeHoi"
	add_child(am_thanh)

	# Chế độ Mùa Giải 4 vòng + Chế độ Mở Rộng (Time Trial & Ghost / Lôi Đài / 4 Thử Thách) & 2P Split-Screen Bo3
	mua_giai = MuaGiai.new()
	mua_giai.name = "MuaGiai"
	add_child(mua_giai)

	che_do_mo_rong = CheDoMoRong.new()
	che_do_mo_rong.name = "CheDoMoRong"
	add_child(che_do_mo_rong)

	split_2p = ChiaManHinh2P.new()
	split_2p.name = "ChiaManHinh2P"
	add_child(split_2p)
	split_2p.connect("thoat_2p", tat_2_nguoi_choi)
	split_2p.connect("dua_lai_2p", func() -> void: bat_dau_luot_dua_2p(false))

	if camera and camera.has_method("dat_muc_tieu"):
		camera.dat_muc_tieu(self, doi_truoc, doi_sau, ban_do)

	call_deferred("_ap_dung_mua_giai_ban_dau")
	call_deferred("_khoi_tao_cutscene")


func _khoi_tao_cutscene() -> void:
	if get_parent() and str(get_parent().get("_chup")) != "":
		bat_cutscene = false
	if ban_do == null and get_parent():
		ban_do = get_parent().get_node_or_null("BanDoBayNui")
	if is_instance_valid(nguoi_choi) and ban_do != null:
		nguoi_choi.ban_do = ban_do
	var env_node := get_parent().get_node_or_null("WorldEnvironment") as WorldEnvironment if get_parent() else null
	var cam_attr := (env_node.camera_attributes as CameraAttributesPractical) if env_node else null
	var cb: Node3D = ban_do.get("chuong_bo") if is_instance_valid(ban_do) else null
	cutscene = CutsceneDienAnh.new()
	cutscene.name = "CutsceneDienAnh"
	add_child(cutscene)
	cutscene.call("khoi_tao", camera, cam_attr, doi_truoc, doi_sau, am_thanh, cb)
	cutscene.connect("cutscene_ket_thuc", _khi_cutscene_xong)
	if is_instance_valid(cb):
		_ket_noi_chuong_bo(cb)
	elif is_instance_valid(ban_do) and ban_do.has_signal("tai_xong") and not bool(ban_do.get("da_tai_xong")):
		# Tải theo khung hình (progressive load từ ManHinhTaiGame): tự động nối Chuồng Bò vào Cutscene ngay khi dựng xong!
		ban_do.connect("tai_xong", func() -> void:
			lay_chuong_bo()
		, CONNECT_ONE_SHOT)


func dang_cutscene() -> bool:
	return is_instance_valid(cutscene) and bool(cutscene.get("dang_chay"))


func _la_mobile_san() -> bool:
	if _la_mob_san_cached < 0:
		_la_mob_san_cached = 1 if (OS.has_feature("mobile") or OS.get_name() == "Android" or str(RenderingServer.get_current_rendering_method()) in ["mobile", "gl_compatibility"]) else 0
	return _la_mob_san_cached == 1


func chuyen_bat_cutscene() -> void:
	bat_cutscene = not bat_cutscene
	if _la_mobile_san():
		trang_thai_doi.emit("Cutscene điện ảnh tự động: BẬT" if bat_cutscene else "Cutscene điện ảnh tự động: TẮT (vào đua ngay)")
	else:
		trang_thai_doi.emit("Cutscene điện ảnh tự động: BẬT [K xem ngay]" if bat_cutscene else "Cutscene điện ảnh tự động: TẮT (vào đua ngay)")


func _bat_cutscene(kieu: int, vong_idx := 0, pl_thang := true, do_cham := false) -> bool:
	if not is_instance_valid(cutscene) or dang_2_nguoi or not is_instance_valid(doi_truoc) or not is_instance_valid(doi_sau):
		return false
	var cb_sync := lay_chuong_bo()
	if is_instance_valid(cb_sync) and cutscene.has_method("dat_chuong"):
		cutscene.call("dat_chuong", cb_sync)
	_giu_fp_truoc_cutscene = camera != null and camera.has_method("dang_o_thu_1") and bool(camera.call("dang_o_thu_1"))
	if camera:
		camera.set("khoa_cutscene", true)
		if bool(camera.get("khoa_chuot")) and camera.has_method("dat_khoa_chuot"):
			camera.call("dat_khoa_chuot", false)
	trang_thai_cutscene.emit(true)
	cutscene.call("bat_dau", kieu, doi_cua_nguoi_choi(), doi_cua_ai(), vong_idx, pl_thang, do_cham)
	return true


func _khi_cutscene_xong(kieu_int: int) -> void:
	if camera:
		camera.set("khoa_cutscene", false)
	Engine.time_scale = 0.35 if quay_cham else 1.0
	trang_thai_cutscene.emit(false)
	if kieu_int == int(CutsceneDienAnh.Kieu.INTRO_TRAN_DAU):
		if trang_thai_dua == TrangThaiDua.DEM_NGUOC:
			dem_nguoc_t = 3.2
			_dem_nguoc_so_cu = 4
			_da_chot_xuat_phat = false
			_xuat_phat_hoan_hao = false
			if camera and camera.has_method("dat_che_do_lai"):
				camera.dat_che_do_lai(true, doi_cua_nguoi_choi(), _giu_fp_truoc_cutscene)
			if camera and camera.has_method("tu_dong_bat_khoa_chuot"):
				camera.call_deferred("tu_dong_bat_khoa_chuot")
			trang_thai_doi.emit("Vào vạch xuất phát so le! Canh chạm THÚC đúng lúc HÂY để xuất phát hoàn hảo!" if _la_mobile_san() else "Vào vạch xuất phát so le! Canh bấm [SPACE] đúng lúc HÂY để xuất phát hoàn hảo!")
	elif kieu_int == int(CutsceneDienAnh.Kieu.VONG_THA_MINI):
		if camera and camera.has_method("dat_che_do_lai"):
			camera.dat_che_do_lai(true, doi_cua_nguoi_choi(), _giu_fp_truoc_cutscene)
		if camera and camera.has_method("tu_dong_bat_khoa_chuot"):
			camera.call_deferred("tu_dong_bat_khoa_chuot")
		trang_thai_doi.emit("VÒNG 2 · VÒNG THẢ QUYẾT ĐỊNH! Mở hết tốc lực — CHẠM BỪA LÀ THẮNG!")
	elif kieu_int == int(CutsceneDienAnh.Kieu.OUTRO_CHIEN_THANG):
		if camera and camera.has_method("dat_che_do_lai"):
			camera.dat_che_do_lai(true, doi_cua_nguoi_choi(), false)
		if _cho_ket_qua_sau_outro:
			_cho_ket_qua_sau_outro = false
			ket_thuc_luot_dua.emit(ket_qua_cuoi)


func phat_cutscene_intro() -> void:
	if dang_2_nguoi:
		return
	if dang_cutscene():
		cutscene.call("bo_qua")
		return
	var la_mg := is_instance_valid(mua_giai) and bool(mua_giai.get("dang_o_mua_giai"))
	bat_dau_luot_dua(la_mg, true)


func chuyen_tham_quan_chuong_bo() -> void:
	if dang_2_nguoi or dang_cutscene():
		return
	if camera != null and camera.has_method("dang_o_chuong_bo") and bool(camera.call("dang_o_chuong_bo")):
		camera.call("thoat_chuong_bo")
		trang_thai_doi.emit("Đã quay lại sân đua chính")
		return
	if trang_thai_dua == TrangThaiDua.DEM_NGUOC:
		trang_thai_dua = TrangThaiDua.TU_DO
		dem_nguoc_t = 0.0
	if ban_do == null and get_parent():
		ban_do = get_parent().get_node_or_null("BanDoBayNui")
	var cb: Node3D = ban_do.get("chuong_bo") if is_instance_valid(ban_do) else null
	if is_instance_valid(cb) and camera != null and camera.has_method("bat_chuong_bo"):
		camera.call("bat_chuong_bo", cb, 0)
		trang_thai_doi.emit("Chuồng Bò 8 Núi · Chạm ◀ Góc / Góc ▶ · Đổi pha · Thoát" if _la_mobile_san() else "Chuồng Bò 8 Núi · [Q/E] Đổi 5 góc · [SPACE] Đổi 3 pha · [B/ESC] Thoát")


func _ap_dung_mua_giai_ban_dau() -> void:
	if is_instance_valid(mua_giai) and mua_giai.has_method("ap_dung_len_doi_bo"):
		mua_giai.call("ap_dung_len_doi_bo", doi_cua_nguoi_choi(), nguoi_choi)


## Đọc đúng texture nhiễu FastNoiseLite của shader bun_ruong.gdshader để CPU & GPU dùng CÙNG 1 địa hình bùn/nước!
func _khoi_tao_truong_bun() -> void:
	_ruong = get_node_or_null("Ruong") as MeshInstance3D
	if _ruong == null:
		return
	var la_mob := OS.has_feature("mobile") or OS.get_name() == "Android" or str(RenderingServer.get_current_rendering_method()) in ["mobile", "gl_compatibility"]
	if la_mob and _ruong.mesh is PlaneMesh:
		var pm_r := (_ruong.mesh as PlaneMesh).duplicate() as PlaneMesh
		pm_r.subdivide_width = 96
		pm_r.subdivide_depth = 44
		_ruong.mesh = pm_r
	_mat_bun = _ruong.get_active_material(0) as ShaderMaterial
	if _mat_bun == null:
		return
	if la_mob:
		# Chuyển sang shader bùn ruộng bản Mobile TBDR (100% Opaque Early-Z, mediump FP16, bỏ 4 vòng Kelvin per-pixel)
		_mat_bun.shader = load("res://shaders/bun_ruong_mobile.gdshader")
	var tex_n: Variant = _mat_bun.get_shader_parameter("nhieu")
	if tex_n is NoiseTexture2D and (tex_n as NoiseTexture2D).noise != null:
		var nt := tex_n as NoiseTexture2D
		var img: Image = nt.noise.get_seamless_image(NOISE_RES, NOISE_RES)
		if img != null:
			_noise_grid.resize(NOISE_RES * NOISE_RES)
			for y in NOISE_RES:
				var row := y * NOISE_RES
				for x in NOISE_RES:
					_noise_grid[row + x] = img.get_pixel(x, y).r
		_nuong_dinh_ruong_tinh(nt)


static func _mau_nhieu_gpu_buf(buf: PackedFloat32Array, res: int, uv: Vector2) -> float:
	var mask := res - 1
	var u := uv.x * float(res) - 0.5
	var v := uv.y * float(res) - 0.5
	var fx := floorf(u)
	var fy := floorf(v)
	var x0 := int(fx) & mask
	var y0 := int(fy) & mask
	var x1 := (x0 + 1) & mask
	var y1 := (y0 + 1) & mask
	var tx := u - fx
	var ty := v - fy
	var r0 := y0 * res
	var r1 := y1 * res
	return lerpf(lerpf(buf[r0 + x0], buf[r0 + x1], tx), lerpf(buf[r1 + x0], buf[r1 + x1], tx), ty)


static func _cao_nen_gpu_buf(buf: PackedFloat32Array, res: int, p: Vector2) -> float:
	var n_lon := _mau_nhieu_gpu_buf(buf, res, p * 0.011 + Vector2(0.17, 0.43)) - 0.5
	var n_vua := _mau_nhieu_gpu_buf(buf, res, p * 0.042 + Vector2(0.61, 0.29)) - 0.5
	var sd := _sd_round_rect(p, DUONG_NUA, BO_GOC)
	var long_lan := 1.0 - smoothstep(1.5, 5.2, absf(sd))
	var go_ben := smoothstep(2.5, 4.8, absf(sd)) * (1.0 - smoothstep(5.0, 8.0, absf(sd)))
	var m := Vector2(maxf(absf(p.x) - 68.0, 0.0), maxf(absf(p.y) - 24.5, 0.0))
	var mep_bo := smoothstep(0.0, 6.5, m.length()) * 0.24
	return n_lon * 0.14 + n_vua * 0.065 - long_lan * 0.075 + go_ben * 0.04 + mep_bo


## Nướng 1 lần 6 thuộc tính tĩnh (h_base, dh_x, dh_z, n_macro, wake_base.xy) từ đúng ảnh NoiseTexture2D 512x512 vào CUSTOM0/CUSTOM1
## -> triệt tiêu 7 textureLod + 4 SDF + atan mỗi đỉnh trên 3 pass/frame (49k đỉnh x 7 fetch = 340k fetch/frame, 100% khớp toán học!).
func _nuong_dinh_ruong_tinh(nt: NoiseTexture2D) -> void:
	if _ruong == null or _mat_bun == null or _ruong.mesh == null or nt == null or nt.noise == null:
		return
	var res := nt.width
	if res <= 0 or res != nt.height or (res & (res - 1)) != 0:
		return
	var img_gpu: Image = nt.noise.get_seamless_image(res, res, nt.invert, nt.in_3d_space, nt.seamless_blend_skirt, nt.normalize)
	if img_gpu == null:
		return
	var raw := img_gpu.get_data()
	var nbuf := PackedFloat32Array()
	nbuf.resize(res * res)
	var bpp := maxi(1, raw.size() / (res * res))
	for i in res * res:
		nbuf[i] = float(raw[i * bpp]) / 255.0
	var arr: Array = _ruong.mesh.surface_get_arrays(0) if _ruong.mesh is ArrayMesh else (_ruong.mesh as PrimitiveMesh).get_mesh_arrays()
	if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
		return
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nv := verts.size()
	var c0 := PackedFloat32Array()
	c0.resize(nv * 4)
	var c1 := PackedFloat32Array()
	c1.resize(nv * 2)
	var c_box := DUONG_NUA - Vector2(BO_GOC, BO_GOC)
	var e := 0.55
	for i in nv:
		var p := Vector2(verts[i].x, verts[i].z)
		var hb := _cao_nen_gpu_buf(nbuf, res, p)
		var dhx := (_cao_nen_gpu_buf(nbuf, res, p + Vector2(e, 0.0)) - hb) / e
		var dhz := (_cao_nen_gpu_buf(nbuf, res, p + Vector2(0.0, e)) - hb) / e
		var nm := _mau_nhieu_gpu_buf(nbuf, res, p * 0.025)
		var o4 := i * 4
		c0[o4] = hb; c0[o4 + 1] = dhx; c0[o4 + 2] = dhz; c0[o4 + 3] = nm
		var alp := Vector2(absf(p.x), absf(p.y))
		var qc := alp - c_box
		var sd_tr := Vector2(maxf(qc.x, 0.0), maxf(qc.y, 0.0)).length() + minf(maxf(qc.x, qc.y), 0.0) - BO_GOC
		var s_perim: float
		if qc.x > 0.0 and qc.y > 0.0:
			s_perim = c_box.x + BO_GOC * (1.5707963 - atan2(qc.y, qc.x))
		else:
			var bx := smoothstep(-2.4, 2.4, qc.x - qc.y)
			var s_h := alp.x
			var s_v := c_box.x + BO_GOC * 1.5707963 + (c_box.y - alp.y)
			s_perim = lerpf(s_h, s_v, bx)
		var o2 := i * 2
		c1[o2] = s_perim * 0.14
		c1[o2 + 1] = sd_tr * 0.68
	arr[Mesh.ARRAY_CUSTOM0] = c0
	arr[Mesh.ARRAY_CUSTOM1] = c1
	var flags: int = (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
	am.surface_set_material(0, _mat_bun)
	_ruong.mesh = am
	_mat_bun.set_shader_parameter("co_bake_dinh", 1.0)


func _mau_nhieu(uv: Vector2) -> float:
	if _noise_grid.is_empty():
		return 0.5
	var u := fposmod(uv.x, 1.0) * float(NOISE_RES)
	var v := fposmod(uv.y, 1.0) * float(NOISE_RES)
	var fx := floorf(u)
	var fy := floorf(v)
	var x0 := int(fx) & _NOISE_MASK
	var y0 := int(fy) & _NOISE_MASK
	var x1 := (x0 + 1) & _NOISE_MASK
	var y1 := (y0 + 1) & _NOISE_MASK
	var tx := u - fx
	var ty := v - fy
	var r0 := y0 * NOISE_RES
	var r1 := y1 * NOISE_RES
	var a := lerpf(_noise_grid[r0 + x0], _noise_grid[r0 + x1], tx)
	var b := lerpf(_noise_grid[r1 + x0], _noise_grid[r1 + x1], tx)
	return lerpf(a, b, ty)


static func _sd_round_rect(p: Vector2, b: Vector2, r: float) -> float:
	var q := Vector2(absf(p.x) - b.x + r, absf(p.y) - b.y + r)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - r


## Trả về trạng thái mặt bùn/nước ĐỒNG BỘ 100% VỚI GPU bun_ruong.gdshader tại tọa độ cục bộ sân đua:
## Vector4(y_dat_bun, do_sau_nuoc [>0 = ngập nước], do_nhao_bun [0..1], do_lun_ranh [0..1])
func lay_mat_bun(p_local: Vector2) -> Vector4:
	var n_lon := _mau_nhieu(p_local * 0.011 + Vector2(0.17, 0.43)) - 0.5
	var n_vua := _mau_nhieu(p_local * 0.042 + Vector2(0.61, 0.29)) - 0.5
	var sd := _sd_round_rect(p_local, DUONG_NUA, BO_GOC)
	var long_lan := 1.0 - smoothstep(1.5, 5.2, absf(sd))
	var go_ben := smoothstep(2.5, 4.8, absf(sd)) * (1.0 - smoothstep(5.0, 8.0, absf(sd)))
	var m := Vector2(maxf(absf(p_local.x) - 68.0, 0.0), maxf(absf(p_local.y) - 24.5, 0.0))
	var mep_bo := smoothstep(0.0, 6.5, m.length()) * 0.24
	var rut := 0.0
	var berm := 0.0
	if vet_lun:
		if _vet_lun_co_gop:
			var rg: Vector2 = vet_lun.lay_lun_va_go(p_local)
			rut = rg.x
			berm = rg.y
		else:
			if vet_lun.has_method("lay_do_lun"):
				rut = float(vet_lun.call("lay_do_lun", p_local))
			if vet_lun.has_method("lay_do_go_bun"):
				berm = float(vet_lun.call("lay_do_go_bun", p_local))
	var h := n_lon * 0.14 + n_vua * 0.065 - long_lan * 0.075 + go_ben * 0.04 + mep_bo - rut * DO_LUN + berm * DO_GO_BUN
	var do_sau_nuoc := MUC_NUOC - h
	var do_nhao := clampf(0.24 + smoothstep(-0.07, 0.14, do_sau_nuoc) * 0.64 + rut * 0.24, 0.16, 1.0)
	return Vector4(h, do_sau_nuoc, do_nhao, rut)


func lay_grad_ranh(p_local: Vector2) -> Vector2:
	if vet_lun and _vet_lun_co_grad:
		return vet_lun.lay_grad_lun(p_local)
	return Vector2.ZERO


func doi_cua_nguoi_choi() -> Node3D:
	return doi_sau if vai_doi_sau else doi_truoc


func doi_cua_ai() -> Node3D:
	return doi_truoc if vai_doi_sau else doi_sau


func tat_ca_doi_bo() -> Array:
	var out: Array = []
	if is_instance_valid(doi_truoc):
		out.append(doi_truoc)
	if is_instance_valid(doi_sau):
		out.append(doi_sau)
	return out


func lam_moi_phan_xa() -> void:
	if is_instance_valid(_probe):
		# Đợi 6 frame cho Sky PROCESS_MODE_INCREMENTAL hội tụ đủ 6 mặt radiance rồi mới nướng đúng 1 frame duy nhất!
		_probe_delay_frames = 6


func _cap_nhat_nguon_song(p_src: StringName, p_dir: StringName, n: Node3D, spd: float, co_off: bool) -> void:
	if not is_instance_valid(n):
		return
	var p_loc: Vector3 = (n.transform * _BUA_TOOTH_OFF) if co_off else n.position
	var fwd: Vector3 = -n.basis.z
	var f2 := Vector2(fwd.x, fwd.z)
	var fl := f2.length()
	if fl > 1e-4:
		f2 /= fl
	else:
		f2 = Vector2.RIGHT
	_mat_bun.set_shader_parameter(p_src, Vector4(p_loc.x, p_loc.z, spd, 0.0))
	_mat_bun.set_shader_parameter(p_dir, f2)


func _process(dt: float) -> void:
	if is_instance_valid(_probe):
		if _probe_delay_frames > 0:
			_probe_delay_frames -= 1
			if _probe_delay_frames == 0:
				# Luôn giữ UPDATE_ONCE (cho phép atlas 512px sắc gấp 4x trên PC không cảnh báo!): bật lại cờ rebake 1 khung sạch!
				_probe_refresh_frames = 1 - _probe_refresh_frames
				_probe.update_mode = ReflectionProbe.UPDATE_ONCE
				_probe.size = Vector3(220.0 + (0.04 if _probe_refresh_frames == 1 else 0.0), 36.0, 126.0)

	# 1) Truyền vị trí, tốc độ & vector hướng chuẩn hóa (0 cấp phát, 0 uniform dirtying thừa khi cả 2 đội đứng yên!)
	if _mat_bun != null and is_instance_valid(doi_truoc) and is_instance_valid(doi_sau):
		var v0: float = doi_truoc.v
		var v1: float = doi_sau.v
		var vb0_sq: float = doi_truoc.bua_vel_xz.length_squared()
		var vb1_sq: float = doi_sau.bua_vel_xz.length_squared()
		var p0_cur: Vector3 = doi_truoc.cum_bo.position
		var p1_cur: Vector3 = doi_sau.cum_bo.position
		var dang_dung_yen := v0 < 0.005 and v1 < 0.005 and vb0_sq < 0.0001 and vb1_sq < 0.0001 and p0_cur.distance_squared_to(_bun_wave_last_p0) < 1e-4 and p1_cur.distance_squared_to(_bun_wave_last_p1) < 1e-4
		if not (dang_dung_yen and _bun_wave_idle_synced):
			var v_bua0: float = sqrt(vb0_sq) if vb0_sq > 0.01 else v0
			var v_bua1: float = sqrt(vb1_sq) if vb1_sq > 0.01 else v1
			_cap_nhat_nguon_song(_P_BO0, _P_BO0_DIR, doi_truoc.cum_bo, v0, false)
			_cap_nhat_nguon_song(_P_BUA0, _P_BUA0_DIR, doi_truoc.cum_bua, v_bua0, true)
			_cap_nhat_nguon_song(_P_BO1, _P_BO1_DIR, doi_sau.cum_bo, v1, false)
			_cap_nhat_nguon_song(_P_BUA1, _P_BUA1_DIR, doi_sau.cum_bua, v_bua1, true)
			_bun_wave_last_p0 = p0_cur
			_bun_wave_last_p1 = p1_cur
			_bun_wave_idle_synced = (v0 < 0.005 and v1 < 0.005 and vb0_sq < 0.0001 and vb1_sq < 0.0001)

	# 2) Cập nhật âm thanh 3D không gian quất xà-lul + lệch nhịp + cảnh báo trượt bừa + bùn nước
	if is_instance_valid(am_thanh):
		if dang_2_nguoi:
			for d_p in [doi_sau, doi_truoc]:
				if is_instance_valid(d_p):
					var d_idx := 1 if d_p == doi_sau else 0
					if d_p.thuc_vua_phat:
						am_thanh.call("phat_thuc_roi", d_p.thuc_chuan_flag, maxi(int(d_p.combo_nhip), 1))
						d_p.thuc_vua_phat = false
					if d_p.lech_nhip_vua_phat:
						if am_thanh.has_method("phat_lech_nhip"): am_thanh.call("phat_lech_nhip")
						d_p.lech_nhip_vua_phat = false
					if d_p.truot_bua_vua_phat:
						if am_thanh.has_method("phat_canh_bao_truot"): am_thanh.call("phat_canh_bao_truot")
						elif am_thanh.has_method("phat_cong_chieng"): am_thanh.call("phat_cong_chieng", -7.0)
						d_p.truot_bua_vua_phat = false
			var v_max_2p := maxf(doi_sau.v if is_instance_valid(doi_sau) else 0.0, doi_truoc.v if is_instance_valid(doi_truoc) else 0.0)
			if is_instance_valid(doi_sau) and not doi_sau.cho_xuat_phat:
				am_thanh.cap_nhat_bun_chay(dt, v_max_2p, true, false)
		else:
			var doi_ban := doi_cua_nguoi_choi()
			if is_instance_valid(doi_ban):
				var b_idx := 1 if doi_ban == doi_sau else 0
				if doi_ban.thuc_vua_phat:
					am_thanh.call("phat_thuc_roi", doi_ban.thuc_chuan_flag, maxi(int(doi_ban.combo_nhip), 1))
					doi_ban.thuc_vua_phat = false
				if doi_ban.lech_nhip_vua_phat:
					if am_thanh.has_method("phat_lech_nhip"): am_thanh.call("phat_lech_nhip")
					else: am_thanh.call("phat_dem_nguoc", false)
					doi_ban.lech_nhip_vua_phat = false
				if doi_ban.truot_bua_vua_phat:
					if am_thanh.has_method("phat_canh_bao_truot"): am_thanh.call("phat_canh_bao_truot")
					elif am_thanh.has_method("phat_cong_chieng"): am_thanh.call("phat_cong_chieng", -7.0)
					doi_ban.truot_bua_vua_phat = false
					if trang_thai_dua == TrangThaiDua.DANG_DUA:
						trang_thai_doi.emit("⚠ TRƯỢT BỪA! Giữ GHÌM & trả cần lái nhẹ để giữ thăng bằng!" if _la_mobile_san() else "⚠ TRƯỢT BỪA! Ghìm [S] & trả lái nhẹ để giữ thăng bằng!")
			if dang_di_bo and is_instance_valid(nguoi_choi) and nguoi_choi.thuc_vua_phat:
				am_thanh.call("phat_thuc_roi", false, 1)
				nguoi_choi.thuc_vua_phat = false
			if dang_di_bo and is_instance_valid(nguoi_choi):
				am_thanh.cap_nhat_bun_chay(dt, nguoi_choi.toc_do_ngang, nguoi_choi.dang_loi_bun, true)
			elif is_instance_valid(doi_ban) and not doi_ban.vang_nai and not doi_ban.cho_xuat_phat:
				am_thanh.cap_nhat_bun_chay(dt, doi_ban.v, true, false)

	# 2B) Quản lý chế độ nhẹ cho Chuồng Bò 3D & 2 Đôi Bò ở xa (0 cấp phát String/Array mỗi khung!)
	var la_mob_opt := _la_mobile_san()
	var dang_cs := dang_cutscene()
	var cb_n := lay_chuong_bo()
	if is_instance_valid(cb_n):
		var dang_xem_cb := camera != null and camera.has_method("dang_o_chuong_bo") and bool(camera.call("dang_o_chuong_bo"))
		var dang_dat_cb := bool(cb_n.get("dang_duoc_dat")) or bool(cb_n.get("da_tach_khoi_chuong"))
		var nguong_nhe := 44.0 if la_mob_opt else 62.0
		var dang_dua_mob := la_mob_opt and (trang_thai_dua == TrangThaiDua.DANG_DUA or trang_thai_dua == TrangThaiDua.DEM_NGUOC)
		var xa_cb := dang_dua_mob or camera == null or camera.global_position.distance_to(cb_n.global_position) > nguong_nhe
		if cb_n.has_method("dat_che_do_nhe"):
			cb_n.call("dat_che_do_nhe", xa_cb and not dang_cs and not dang_xem_cb and not dang_dat_cb)
		if bool(cb_n.get("dang_duoc_dat")) and cb_n.has_method("da_vao_san_dua"):
			var vao_san := bool(cb_n.call("da_vao_san_dua"))
			if vao_san and not _da_bao_vao_san_dat:
				_da_bao_vao_san_dat = true
				trang_thai_doi.emit("★ Đôi bò đã xuống lòng sân bùn! Chạm LÊN BỪA cầm lái ngay · hoặc chạm ĐUA vào vạch thi đấu!" if la_mob_opt else "★ Đôi bò đã xuống lòng sân bùn! Bấm [E] LÊN BỪA cầm lái ngay · hoặc [G] vào vạch thi đấu!")
			elif not vao_san:
				_da_bao_vao_san_dat = false

	# 2C) Khi đang khám phá / dắt bò ở Chuồng Bò hoặc Chùa Miêu Tiên (không thi đấu thật): giảm tải 2 đôi bò sân đua ở xa >62m (-75% CPU IK + VFX!)
	var co_the_giam_doi := (trang_thai_dua == TrangThaiDua.TU_DO) and (not dang_cs) and (dang_di_bo or chan_dieu_khien_ui)
	var nguong_doi := 48.0 if la_mob_opt else 62.0
	var nguong_doi_chay := 66.0 if la_mob_opt else 76.0
	for _di in 2:
		var d_opt: Node3D = doi_truoc if _di == 0 else doi_sau
		if is_instance_valid(d_opt):
			var dist_d := 0.0
			if camera != null and d_opt.has_method("vi_tri_bua"):
				var pb_w: Vector3 = d_opt.call("vi_tri_bua")
				dist_d = camera.global_position.distance_to(pb_w)
			if d_opt.has_method("dat_che_do_xa"):
				var xa_d := false
				if co_the_giam_doi and camera != null:
					xa_d = dist_d > (nguong_doi if float(d_opt.get("v")) < 0.08 else nguong_doi_chay)
				d_opt.call("dat_che_do_xa", xa_d)
			if la_mob_opt and camera != null and d_opt.has_method("cap_nhat_lod_va_ik_mobile"):
				# Phân tầng thực thụ trên Mobile: <16m LOD0 full 60Hz, 16-30m LOD1 + 1-tap ASTC + 30Hz AI IK, >30m LOD2 (cắt micro-triangle & tránh đánh thức Exynos M5!)
				d_opt.call("cap_nhat_lod_va_ik_mobile", dist_d)

	# 3) Máy trạng thái Luật Đua Bò Bảy Núi thật + Đa Chế Độ (Đua Nhanh / Mùa Giải / Time Trial & Ghost / Lôi Đài / Thử Thách / 2P Bo3)
	if dang_cutscene():
		return
	_pham_quy_vong_ho_cd = maxf(_pham_quy_vong_ho_cd - dt, 0.0)
	if trang_thai_dua == TrangThaiDua.DEM_NGUOC:
		dem_nguoc_t -= dt
		var cang := clampf(1.0 - dem_nguoc_t / 3.2, 0.20, 1.0)
		if is_instance_valid(doi_truoc): doi_truoc.set("cang_thang_xuat_phat", cang)
		if is_instance_valid(doi_sau): doi_sau.set("cang_thang_xuat_phat", cang)
		var so := int(ceilf(dem_nguoc_t))
		if so != _dem_nguoc_so_cu and so >= 1 and so <= 3:
			_dem_nguoc_so_cu = so
			if is_instance_valid(am_thanh):
				am_thanh.call("phat_dem_nguoc", false)
		if dem_nguoc_t <= 0.0:
			trang_thai_dua = TrangThaiDua.DANG_DUA
			thoi_gian_dua = 0.0
			khoang_cach_gan_nhat = 99.0
			tt_delta_hien_tai = 0.0
			tt_s1_ghi = 0.0
			var la_tt_vong_tha := (che_do_choi == CheDoChoi.THU_THACH) or (che_do_choi == CheDoChoi.TIME_TRIAL)
			_da_bao_vong_tha = la_tt_vong_tha
			var v_bonus := 2.1 if _xuat_phat_hoan_hao else 0.0
			var bonus_t := 0.0
			var bonus_s := 0.0
			if dang_2_nguoi:
				bonus_s = 2.0 if ((p1_la_doi_sau and _xp_hoan_hao_p1) or ((not p1_la_doi_sau) and _xp_hoan_hao_p2)) else 0.0
				bonus_t = 2.0 if (((not p1_la_doi_sau) and _xp_hoan_hao_p1) or (p1_la_doi_sau and _xp_hoan_hao_p2)) else 0.0
			else:
				bonus_s = v_bonus if vai_doi_sau else 0.0
				bonus_t = v_bonus if (not vai_doi_sau) else 0.0
			var la_th3 := (che_do_choi == CheDoChoi.THU_THACH and thu_thach_idx == 3)
			var v_goc_t := 9.20 if la_th3 else (9.25 if la_tt_vong_tha else 8.20)
			var v_goc_s := 9.45 if la_tt_vong_tha else 8.35
			if is_instance_valid(doi_truoc):
				doi_truoc.set("cho_xuat_phat", false)
				doi_truoc.set("dang_vong_tha", la_tt_vong_tha)
				doi_truoc.set("toc_do_goc", v_goc_t)
				doi_truoc.set("v", (5.5 if la_th3 else 4.5) + bonus_t)
			if is_instance_valid(doi_sau):
				doi_sau.set("cho_xuat_phat", false)
				doi_sau.set("dang_vong_tha", la_tt_vong_tha)
				doi_sau.set("toc_do_goc", v_goc_s)
				doi_sau.set("v", 4.6 + bonus_s)
			if che_do_choi == CheDoChoi.TIME_TRIAL and is_instance_valid(che_do_mo_rong):
				che_do_mo_rong.call("tt_bat_dau_ghi")
			if is_instance_valid(am_thanh):
				am_thanh.call("phat_dem_nguoc", true)
			if che_do_choi == CheDoChoi.TIME_TRIAL:
				var g_txt := " · Đang đua cùng Bóng Ma Kỷ Lục!" if tt_co_ghost_dang_chay else " · Chạy 2 vòng lập kỷ lục Ghost đầu tiên!"
				trang_thai_doi.emit("HÂY!! BẤM GIỜ 2 VÒNG BẮT ĐẦU%s" % g_txt)
			elif che_do_choi == CheDoChoi.THU_THACH:
				var th_info: Dictionary = CheDoMoRong.THU_THACH[clampi(thu_thach_idx, 0, CheDoMoRong.THU_THACH.size() - 1)]
				trang_thai_doi.emit("HÂY!! %s — %s" % [str(th_info["ten"]), str(th_info["muc_tieu"])])
			elif _xuat_phat_hoan_hao or _xp_hoan_hao_p1 or _xp_hoan_hao_p2:
				trang_thai_doi.emit("HÂY!! XUẤT PHÁT HOÀN HẢO (+20% ĐÀ) — VÒNG HÔ (1/2)!")
			else:
				trang_thai_doi.emit("HÂY!! VÒNG 1 (VÒNG HÔ) — Giữ sức, ăn Nhịp Vàng Xà-lul & chuẩn bị bứt tốc Vòng Thả!")
	elif trang_thai_dua == TrangThaiDua.DANG_DUA and is_instance_valid(doi_truoc) and is_instance_valid(doi_sau):
		thoi_gian_dua += dt
		var cv := maxf(float(doi_sau.get("chu_vi")), 1.0)
		var dich_m := cv * float(SO_VONG_DUA)
		var qd_truoc := float(doi_truoc.get("quang_duong_tich_luy"))
		var qd_sau := float(doi_sau.get("quang_duong_tich_luy"))

		# ---- NHÁNH A: TIME TRIAL & GHOST REPLAY ----
		if che_do_choi == CheDoChoi.TIME_TRIAL:
			if is_instance_valid(che_do_mo_rong):
				che_do_mo_rong.call("tt_ghi_mau", dt, thoi_gian_dua, float(doi_sau.s), float(doi_sau.lan_hien_tai), float(doi_sau.v))
				if tt_co_ghost_dang_chay:
					var gm: Dictionary = che_do_mo_rong.call("tt_mau_ghost_tai", mat_san_idx, thoi_gian_dua, cv)
					if bool(gm.get("ok", false)):
						doi_truoc.call("cap_nhat_ghost", float(gm["s"]), float(gm["lan"]), float(gm["v"]), dt)
						if bool(gm.get("done", false)):
							var rec_done: Dictionary = che_do_mo_rong.call("tt_lay_ky_luc", mat_san_idx)
							tt_delta_hien_tai = clampf(thoi_gian_dua - float(rec_done.get("best_time", thoi_gian_dua)), -12.0, 25.0)
						else:
							var ds_gh: float = float(doi_sau.call("khoang_cach_den", doi_truoc))
							tt_delta_hien_tai = clampf(ds_gh / maxf(float(doi_sau.v), 5.0), -12.0, 12.0)
			if tt_s1_ghi <= 0.0 and qd_sau >= cv:
				tt_s1_ghi = thoi_gian_dua
				if is_instance_valid(am_thanh):
					am_thanh.call("phat_dem_nguoc", true)
				var rec_tt: Dictionary = che_do_mo_rong.call("tt_lay_ky_luc", mat_san_idx) if is_instance_valid(che_do_mo_rong) else {}
				var s1_best := float(rec_tt.get("best_s1", 0.0))
				var d_s1 := (" (%+.2fs)" % (tt_s1_ghi - s1_best)) if s1_best > 0.1 else ""
				trang_thai_doi.emit("VÒNG 2/2! Sector 1: %.2fs%s — Bung hết nhịp vàng!" % [tt_s1_ghi, d_s1])
			if qd_sau >= dich_m:
				var s1_f := tt_s1_ghi if tt_s1_ghi > 0.1 else thoi_gian_dua * 0.52
				var kq_tt: Dictionary = che_do_mo_rong.call("tt_chot_luot", mat_san_idx, thoi_gian_dua, s1_f) if is_instance_valid(che_do_mo_rong) else {}
				var pha := bool(kq_tt.get("pha_ky_luc", false))
				var hc := str(kq_tt.get("ten_hc", "Hoàn thành"))
				var medal_i := int(kq_tt.get("medal", 0))
				var td_tt := "KỶ LỤC MỚI · %s!" % hc.to_upper() if pha else "HOÀN THÀNH BẤM GIỜ · %s" % hc
				var ct_tt := "Tổng %.2fs (Vòng 1: %.2fs · Vòng 2: %.2fs)\nMặt sân: %s · %s" % [
					thoi_gian_dua, float(kq_tt.get("s1", s1_f)), float(kq_tt.get("s2", thoi_gian_dua - s1_f)),
					str(CheDoMoRong.MAT_SAN[mat_san_idx]["ten"]),
					"Đã lưu Bóng Ma Kỷ Lục mới!" if pha else ("Chậm hơn kỷ lục %+.2fs" % float(kq_tt.get("delta", 0.0))),
				]
				_chot_ket_qua_dua(medal_i >= 1 or pha, td_tt, ct_tt, false, true, {"medal_override": clampi(medal_i, 1, 3)})
			return

		# ---- NHÁNH B: 4 THỬ THÁCH KỸ NĂNG ----
		if che_do_choi == CheDoChoi.THU_THACH:
			_cap_nhat_thu_thach(dt, cv, qd_sau)
			return

		# ---- NHÁNH C: ĐUA 2 VÒNG CHUẨN SENE DOLTA (Đua Nhanh / Mùa Giải / Lôi Đài / 2P Bo3) ----
		var gap_bua: float = doi_sau.vi_tri_bua().distance_to(doi_truoc.vi_tri_bua())
		var dist_cham: float = doi_sau.khoang_cach_cham_bua if doi_sau.khoang_cach_cham_bua < 90.0 else maxf(gap_bua - 3.5, 0.0)
		var ds_doc: float = float(doi_sau.call("khoang_cach_den", doi_truoc))
		khoang_cach_gan_nhat = minf(khoang_cach_gan_nhat, dist_cham)

		# Chuyển tiếp Vòng 1 (Vòng Hô) -> Vòng 2 (Vòng Thả): mở khóa 100% tốc lực + tiếng trống & hò reo!
		if not _da_bao_vong_tha and (qd_truoc >= cv or qd_sau >= cv):
			_da_bao_vong_tha = true
			doi_truoc.set("dang_vong_tha", true)
			doi_sau.set("dang_vong_tha", true)
			doi_truoc.set("toc_do_goc", 9.25)
			doi_sau.set("toc_do_goc", 9.45)
			if is_instance_valid(am_thanh):
				am_thanh.call("phat_dem_nguoc", true)
				if am_thanh.has_method("phat_reo_ho"): am_thanh.call("phat_reo_ho", 0.85)
			if bat_cutscene and not dang_2_nguoi and che_do_choi != CheDoChoi.LOI_DAI and is_instance_valid(cutscene):
				var v_i := int(mua_giai.get("chang_hien_tai")) if (che_do_choi == CheDoChoi.MUA_GIAI and is_instance_valid(mua_giai)) else do_kho_ai
				_bat_cutscene(int(CutsceneDienAnh.Kieu.VONG_THA_MINI), v_i)
			else:
				trang_thai_doi.emit("★ VÒNG 2 · VÒNG THẢ QUYẾT ĐỊNH! Bung hết tốc lực — CHẠM BỪA LÀ THẮNG NGAY!")

		# Luật Vòng Hô (Vòng 1): giữ đội hình, cấm vượt chạm bừa sớm -> chỉ mở Knockout Chạm Bừa từ Vòng Thả (Vòng 2)!
		var cham_luc_nay: bool = thoi_gian_dua > 2.5 and (bool(doi_sau.get("da_cham_bua_truoc")) or dist_cham <= 0.30 or ds_doc <= 0.65)
		# Vạch đích chung: đôi sau xuất phát sau 9.5m (s0=23.5 vs 33.0) nên cần vượt qua đúng vạch đích chung mới tính về trước!
		var dich_sau_m := dich_m + maxf(float(doi_truoc.s0) - float(doi_sau.s0), 0.0)
		if cham_luc_nay and not _da_bao_vong_tha:
			if _pham_quy_vong_ho_cd <= 0.0:
				_pham_quy_vong_ho_cd = 1.6
				doi_sau.set("pham_quy_t", 0.85)
				if is_instance_valid(am_thanh):
					if am_thanh.has_method("phat_cong_chieng"): am_thanh.call("phat_cong_chieng", -5.0)
					else: am_thanh.call("phat_dem_nguoc", false)
				trang_thai_doi.emit("⚑ VÒNG HÔ: Giữ đội hình sau đôi dẫn! Luật Chạm Bừa chỉ mở khi vào Vòng 2 (Vòng Thả)!")
		elif cham_luc_nay and _da_bao_vong_tha:
			if is_instance_valid(am_thanh) and am_thanh.has_method("phat_reo_ho"):
				am_thanh.call("phat_reo_ho", 1.0)
			if dang_2_nguoi:
				var p1_thang_van := p1_la_doi_sau
				_xu_ly_van_2p(p1_thang_van, true, gap_bua)
			else:
				_chot_ket_qua_dua(vai_doi_sau, "CHẠM BỪA TUYỆT ĐỐI!" if vai_doi_sau else "BỊ ĐỐI THỦ CHẠM BỪA!",
					"Bừa đôi sau đã áp sát chạm bừa đôi trước trong Vòng Thả sau %.1f giây!" % thoi_gian_dua, true, true)
		elif qd_truoc >= dich_m or qd_sau >= dich_sau_m:
			var sau_ve_truoc := qd_sau >= dich_sau_m and (qd_sau - dich_sau_m) >= (qd_truoc - dich_m)
			if dang_2_nguoi:
				var p1_thang_van := (sau_ve_truoc and p1_la_doi_sau) or ((not sau_ve_truoc) and (not p1_la_doi_sau))
				_xu_ly_van_2p(p1_thang_van, false, gap_bua)
			else:
				var ban_thang := (sau_ve_truoc and vai_doi_sau) or ((not sau_ve_truoc) and (not vai_doi_sau))
				if ban_thang:
					_chot_ket_qua_dua(true, "CHIẾN THẮNG VỀ ĐÍCH!", "Hoàn thành 2 vòng (Vòng Hô + Vòng Thả) giữ vững ngôi đầu!", false, sau_ve_truoc)
				else:
					_chot_ket_qua_dua(false, "CHƯA KỊP CHẠM BỪA!", "Đôi trước đã về đích Vòng Thả trước với cách biệt %.1f m." % gap_bua, false, sau_ve_truoc)


func _cap_nhat_thu_thach(_dt: float, cv: float, qd_sau: float) -> void:
	var th_i := clampi(thu_thach_idx, 0, CheDoMoRong.THU_THACH.size() - 1)
	var combo_max := int(doi_sau.combo_toi_da)
	var truot_n := int(doi_sau.so_lan_truot_bua)
	var lech_n := int(doi_sau.so_lan_lech_nhip)
	match th_i:
		0: # 100m Cổng Trống Xuất Phát
			if qd_sau >= 100.0:
				var dat := thoi_gian_dua <= 11.2
				var medal := 3 if thoi_gian_dua <= 10.1 else (2 if thoi_gian_dua <= 10.6 else (1 if dat else 0))
				_hoan_tat_thu_thach(th_i, dat, medal, thoi_gian_dua, "Chạy 100m đầu trong %.2fs%s" % [thoi_gian_dua, " (Xuất phát Hoàn Hảo!)" if _xuat_phat_hoan_hao else ""])
			elif thoi_gian_dua >= 18.0:
				_hoan_tat_thu_thach(th_i, false, 0, thoi_gian_dua, "Hết giờ (mới chạy %.0f/100m)!" % qd_sau)
		1: # Nhịp Vàng Xà-lul (Combo >= 5 trong 34s; Vàng >= 7)
			if combo_max >= 7 and lech_n <= 1:
				_hoan_tat_thu_thach(th_i, true, 3, float(combo_max), "Đạt Combo Nhịp Vàng ×%d (lệch %d lần) sau %.1fs!" % [combo_max, lech_n, thoi_gian_dua])
			elif thoi_gian_dua >= 34.0:
				var dat := combo_max >= 5
				var medal := 3 if (combo_max >= 7 and lech_n <= 1) else (2 if combo_max >= 6 else (1 if dat else 0))
				_hoan_tat_thu_thach(th_i, dat, medal, float(combo_max), "Hết 34s · Combo cao nhất ×%d (lệch nhịp %d lần)" % [combo_max, lech_n])
		2: # Vũ Điệu Ôm Cua Bùn (1 vòng = 282m Mưa Sâu không trượt bừa < 34.0s)
			if truot_n > 0:
				_hoan_tat_thu_thach(th_i, false, 0, thoi_gian_dua, "Bị trượt bừa ở %.1fs! Hãy ghìm [S] sớm khi vào cua trên Mưa Rào Nước Sâu!" % thoi_gian_dua)
			elif qd_sau >= cv:
				var dat := thoi_gian_dua <= 34.0
				var medal := 3 if thoi_gian_dua <= 30.2 else (2 if thoi_gian_dua <= 32.0 else (1 if dat else 0))
				_hoan_tat_thu_thach(th_i, dat, medal, thoi_gian_dua, "Hoàn thành 1 vòng Mưa Sâu sạch 0 lần trượt trong %.2fs!" % thoi_gian_dua)
		3: # Áp Sát Chạm Bừa 18s (xuất phát cách 15m)
			var gap_b: float = doi_sau.vi_tri_bua().distance_to(doi_truoc.vi_tri_bua())
			var dist_c: float = doi_sau.khoang_cach_cham_bua if doi_sau.khoang_cach_cham_bua < 90.0 else maxf(gap_b - 3.5, 0.0)
			var ds_d: float = float(doi_sau.call("khoang_cach_den", doi_truoc))
			khoang_cach_gan_nhat = minf(khoang_cach_gan_nhat, dist_c)
			if thoi_gian_dua > 1.2 and (doi_sau.da_cham_bua_truoc or dist_c <= 0.30 or ds_d <= 0.65):
				if is_instance_valid(am_thanh) and am_thanh.has_method("phat_reo_ho"):
					am_thanh.call("phat_reo_ho", 1.0)
				var medal := 3 if thoi_gian_dua <= 13.5 else (2 if thoi_gian_dua <= 15.8 else 1)
				_hoan_tat_thu_thach(th_i, true, medal, thoi_gian_dua, "Đuổi chạm bừa thần tốc sau %.2fs!" % thoi_gian_dua)
			elif thoi_gian_dua >= 18.0:
				_hoan_tat_thu_thach(th_i, false, 0, thoi_gian_dua, "Hết 18.0s (còn cách bừa trước %.1fm)!" % gap_b)


func _hoan_tat_thu_thach(idx: int, dat: bool, medal: int, gia_tri: float, mo_ta: String) -> void:
	var kq_th: Dictionary = che_do_mo_rong.call("th_chot_ket_qua", idx, dat, medal, gia_tri) if is_instance_valid(che_do_mo_rong) else {"dat": dat, "medal": medal, "ten_hc": "", "thuong_diem": 0}
	var thuong := int(kq_th.get("thuong_diem", 0))
	if thuong > 0 and is_instance_valid(mua_giai) and mua_giai.has_method("cong_diem_thuong"):
		mua_giai.call("cong_diem_thuong", thuong)
	var hc_txt := str(kq_th.get("ten_hc", ""))
	var td := "ĐẠT THỬ THÁCH · HUY CHƯƠNG %s!" % hc_txt.to_upper() if dat else "CHƯA ĐẠT THỬ THÁCH!"
	var ct := mo_ta + (("\n✦ Thưởng +%d điểm Huấn Luyện Mùa Giải!" % thuong) if thuong > 0 else "")
	_chot_ket_qua_dua(dat, td, ct, idx == 3 and dat, dat, {"medal_override": maxi(medal, 1)})


func _xu_ly_van_2p(p1_thang_van: bool, do_cham: bool, gap_bua: float) -> void:
	if p1_thang_van:
		p1_thang_2p += 1
	else:
		p2_thang_2p += 1
	var p_win := "P1 (Xanh)" if p1_thang_van else "P2 (Đỏ)"
	var cach_t := "CHẠM BỪA" if do_cham else "VỀ ĐÍCH"
	var xong_bo3 := (p1_thang_2p >= 2 or p2_thang_2p >= 2)
	var td: String
	var ct: String
	if xong_bo3:
		td = "%s VÔ ĐỊCH 2P (%d — %d)!" % [p_win, p1_thang_2p, p2_thang_2p]
		ct = "%s thắng Ván %d bằng %s sau %.1fs · Kết thúc loạt Bo3 Đổi Vai!" % [p_win, van_2p, cach_t, thoi_gian_dua]
		_doi_vai_van_sau_2p = false
	else:
		td = "%s THẮNG VÁN %d/3 (%d — %d)!" % [p_win, van_2p, p1_thang_2p, p2_thang_2p]
		ct = "%s thắng bằng %s (cách %.1fm) · Ván sau TỰ ĐỘNG ĐỔI VAI Đuổi ↔ Dẫn!" % [p_win, cach_t, gap_bua]
		van_2p += 1
		_doi_vai_van_sau_2p = true
	var sau_th := (p1_thang_van == p1_la_doi_sau)
	_chot_ket_qua_dua(true, td, ct, do_cham, sau_th, {"bo3_xong": xong_bo3, "p1_score": p1_thang_2p, "p2_score": p2_thang_2p})


func _chot_ket_qua_dua(ban_thang: bool, tieu_de: String, chi_tiet: String, do_cham := false, sau_thang := true, extra: Dictionary = {}) -> void:
	trang_thai_dua = TrangThaiDua.KET_THUC
	if quay_cham:
		chuyen_quay_cham(false)
	if is_instance_valid(doi_sau) and doi_sau.has_method("dat_sau_khi_dua"):
		doi_sau.call("dat_sau_khi_dua", true, sau_thang)
	if is_instance_valid(doi_truoc) and not bool(doi_truoc.get("la_ghost")) and doi_truoc.has_method("dat_sau_khi_dua"):
		doi_truoc.call("dat_sau_khi_dua", true, not sau_thang)
	var doi_ban := doi_cua_nguoi_choi()
	var vmax := float(doi_ban.get("toc_do_toi_da")) * 3.6 if is_instance_valid(doi_ban) else 0.0
	var thuc_ok := int(doi_ban.get("so_lan_thuc_chuan")) if is_instance_valid(doi_ban) else 0
	var combo_max := int(doi_ban.get("combo_toi_da")) if is_instance_valid(doi_ban) else 0
	var truot_n := int(doi_ban.get("so_lan_truot_bua")) if is_instance_valid(doi_ban) else 0
	if dang_2_nguoi and is_instance_valid(doi_truoc) and is_instance_valid(doi_sau):
		vmax = maxf(float(doi_sau.get("toc_do_toi_da")), float(doi_truoc.get("toc_do_toi_da"))) * 3.6
		thuc_ok = int(doi_sau.get("so_lan_thuc_chuan")) + int(doi_truoc.get("so_lan_thuc_chuan"))
		combo_max = maxi(int(doi_sau.get("combo_toi_da")), int(doi_truoc.get("combo_toi_da")))
	var was_mg := false
	var chang_truoc := 0
	var chi_tiet_full := chi_tiet
	if che_do_choi == CheDoChoi.MUA_GIAI and (not dang_2_nguoi) and is_instance_valid(mua_giai) and bool(mua_giai.get("dang_o_mua_giai")):
		was_mg = true
		chang_truoc = int(mua_giai.get("chang_hien_tai"))
		var mg_res: Dictionary = mua_giai.call("xu_ly_ket_qua_chang", ban_thang, {
			"combo_max": combo_max,
			"so_lan_truot": truot_n,
			"do_cham": do_cham,
		})
		chi_tiet_full += "\n✦ " + str(mg_res.get("msg", ""))
	elif che_do_choi == CheDoChoi.LOI_DAI and is_instance_valid(che_do_mo_rong):
		var ld_res: Dictionary = che_do_mo_rong.call("ld_xu_ly_ket_qua", ban_thang, do_cham)
		if ban_thang:
			if is_instance_valid(am_thanh):
				am_thanh.call("phat_chien_thang")
			if is_instance_valid(mua_giai) and mua_giai.has_method("cong_diem_thuong"):
				mua_giai.call("cong_diem_thuong", int(ld_res.get("diem_vong", 0)))
			trang_thai_doi.emit("★ LÔI ĐÀI CHUỖI %d! Chọn 1 trong 3 Phúc Lợi cho vòng kế!" % int(ld_res.get("chuoi", 1)))
			hien_chon_perk_loi_dai.emit(ld_res.get("perks", []), ld_res)
			return
		else:
			chi_tiet_full += "\n✦ Chuỗi Lôi Đài: %d trận (Kỷ lục: %d · Điểm: %d)" % [
				int(ld_res.get("chuoi", 0)), int(ld_res.get("ky_luc", 0)), int(ld_res.get("tong_diem", 0))
			]
	var sao := int(extra.get("medal_override", 3 if (ban_thang and (do_cham or thoi_gian_dua < 62.0 or combo_max >= 4)) else (2 if ban_thang else 1)))
	ket_qua_cuoi = {
		"thang": ban_thang,
		"tieu_de": tieu_de,
		"chi_tiet": chi_tiet_full,
		"thoi_gian": thoi_gian_dua,
		"vmax_kmh": vmax,
		"kc_gan_nhat": khoang_cach_gan_nhat,
		"thuc_chuan": thuc_ok,
		"combo_max": combo_max,
		"so_lan_truot": truot_n,
		"sao": sao,
		"che_do": int(che_do_choi),
		"che_do_2p": dang_2_nguoi,
		"bo3_xong": bool(extra.get("bo3_xong", true)),
		"mua_giai": was_mg,
	}
	if ban_thang and is_instance_valid(am_thanh):
		am_thanh.call("phat_chien_thang")
	trang_thai_doi.emit("%s · %.1fs · Max %.1f km/h · Combo ×%d" % [tieu_de, thoi_gian_dua, vmax, combo_max])
	if bat_cutscene and not dang_2_nguoi and che_do_choi in [CheDoChoi.DUA_NHANH, CheDoChoi.MUA_GIAI] and is_instance_valid(cutscene):
		_cho_ket_qua_sau_outro = true
		var v_i := chang_truoc if was_mg else do_kho_ai
		_bat_cutscene(int(CutsceneDienAnh.Kieu.OUTRO_CHIEN_THANG), v_i, ban_thang, do_cham)
	else:
		_cho_ket_qua_sau_outro = false
		ket_thuc_luot_dua.emit(ket_qua_cuoi)


func _ap_dung_mat_san_len_hai_doi() -> void:
	if not is_instance_valid(che_do_mo_rong):
		return
	var ms: Dictionary = che_do_mo_rong.call("thong_tin_mat_san", mat_san_idx)
	for d in [doi_truoc, doi_sau]:
		if is_instance_valid(d) and d.has_method("dat_dieu_kien_mat_san"):
			d.call("dat_dieu_kien_mat_san", float(ms["k_bun"]), float(ms["k_nuoc"]), float(ms["k_truot"]))


func dat_mat_san(idx: int) -> void:
	mat_san_idx = posmod(idx, CheDoMoRong.MAT_SAN.size())
	_ap_dung_mat_san_len_hai_doi()
	var ms: Dictionary = CheDoMoRong.MAT_SAN[mat_san_idx]
	trang_thai_doi.emit("Mặt sân: %s — %s" % [str(ms["ten"]), str(ms["mo_ta"])])


func dat_ai_tinh_cach(idx: int) -> void:
	ai_tinh_cach_tu_chon = posmod(idx, CheDoMoRong.AI_TINH_CACH.size())
	var doi_ai_r := doi_cua_ai()
	if is_instance_valid(doi_ai_r):
		doi_ai_r.set("ai_tinh_cach", ai_tinh_cach_tu_chon)
	var tc: Dictionary = CheDoMoRong.AI_TINH_CACH[ai_tinh_cach_tu_chon]
	trang_thai_doi.emit("Cá tính AI: %s — %s" % [str(tc["ten"]), str(tc["mo_ta"])])


func chon_giong_bo_mua_giai(idx: int) -> void:
	if not is_instance_valid(mua_giai):
		return
	mua_giai.call("chon_giong_bo", idx)
	mua_giai.call("ap_dung_len_doi_bo", doi_cua_nguoi_choi(), nguoi_choi)
	var gb: Dictionary = mua_giai.call("giong_bo_hien_tai")
	trang_thai_doi.emit("Đã chọn giống: %s (%s) — %s" % [str(gb["ten"]), str(gb["biet_danh"]), str(gb["mo_ta"])])


func cham_bo_mua_giai(action_id: String) -> Dictionary:
	if not is_instance_valid(mua_giai):
		return {"ok": false, "msg": "Chưa khởi tạo Mùa Giải"}
	var kq: Dictionary = mua_giai.call("cham_bo_truoc_tran", action_id)
	if bool(kq.get("ok", false)):
		mua_giai.call("ap_dung_len_doi_bo", doi_cua_nguoi_choi(), nguoi_choi)
		if is_instance_valid(ban_do) and is_instance_valid(ban_do.get("chuong_bo")):
			var cb_n: Node3D = ban_do.get("chuong_bo")
			if cb_n.has_method("ap_dung_pha"):
				cb_n.call("ap_dung_pha", float(kq.get("pha_chuong", 0)), 0.0)
		if is_instance_valid(am_thanh):
			if am_thanh.has_method("phat_cong_chieng"): am_thanh.call("phat_cong_chieng", -6.0)
			else: am_thanh.call("phat_thuc_roi", true)
	trang_thai_doi.emit(str(kq.get("msg", "")))
	return kq


func _reset_he_so_ai(d_ai: Node3D) -> void:
	if not is_instance_valid(d_ai):
		return
	d_ai.set("he_so_toc_do", 1.0)
	d_ai.set("he_so_suc_ben", 1.0)
	d_ai.set("he_so_can_bang", 1.0)
	d_ai.set("he_so_bun_bo", 1.0)
	d_ai.set("he_so_nuoc_bo", 1.0)
	d_ai.set("he_so_cua_so_nhip", 1.0)
	d_ai.set("he_so_luc_nhip", 1.0)


func _dat_lai_mac_dinh_hai_doi(giu_ai_extra := false) -> void:
	if is_instance_valid(doi_truoc):
		doi_truoc.visible = true
		doi_truoc.set("la_ghost", false)
		doi_truoc.set("khong_va_cham", false)
		doi_truoc.set("dang_vong_tha", false)
		if not giu_ai_extra:
			doi_truoc.set("ai_toc_do_extra", 1.0)
		doi_truoc.s0 = 33.0
		doi_truoc.lech_lan = -0.65
	if is_instance_valid(doi_sau):
		doi_sau.visible = true
		doi_sau.set("la_ghost", false)
		doi_sau.set("khong_va_cham", false)
		doi_sau.set("dang_vong_tha", false)
		if not giu_ai_extra:
			doi_sau.set("ai_toc_do_extra", 1.0)
		doi_sau.s0 = 23.5
		doi_sau.lech_lan = 0.75
	tt_co_ghost_dang_chay = false
	_ap_dung_mat_san_len_hai_doi()


func bat_dau_time_trial(mat_san_opt := -1) -> void:
	if dang_2_nguoi:
		tat_2_nguoi_choi()
	if dang_cutscene():
		cutscene.call("bo_qua")
	if quay_cham:
		chuyen_quay_cham(false)
	if dang_di_bo:
		len_bua_lai(true)
	if camera != null and camera.has_method("dang_o_chuong_bo") and bool(camera.call("dang_o_chuong_bo")):
		camera.call("thoat_chuong_bo")
	if mat_san_opt >= 0:
		mat_san_idx = posmod(mat_san_opt, CheDoMoRong.MAT_SAN.size())
	che_do_choi = CheDoChoi.TIME_TRIAL
	vai_doi_sau = true
	if is_instance_valid(mua_giai):
		mua_giai.set("dang_o_mua_giai", false)
	_dat_lai_mac_dinh_hai_doi()
	var as_node: Node = get_parent().get_node_or_null("AnhSang") if get_parent() else null
	if is_instance_valid(as_node) and as_node.has_method("chon_buoi"):
		as_node.call("chon_buoi", int(CheDoMoRong.MAT_SAN[mat_san_idx]["buoi_goi_y"]), true)
	if is_instance_valid(mua_giai) and mua_giai.has_method("ap_dung_len_doi_bo"):
		mua_giai.call("ap_dung_len_doi_bo", doi_sau, nguoi_choi, {}, true)
	doi_sau.set("nguoi_choi_so", 0)
	doi_sau.set("khong_va_cham", true)
	doi_sau.set("toc_do_goc", 9.45)
	doi_sau.dat_vang_nai(false)
	doi_sau.dat_lai_xuat_phat(true)
	doi_sau.nguoi_choi_lai = true

	tt_co_ghost_dang_chay = is_instance_valid(che_do_mo_rong) and bool(che_do_mo_rong.call("tt_co_ghost", mat_san_idx))
	doi_truoc.set("nguoi_choi_so", 0)
	doi_truoc.set("la_ghost", true)
	doi_truoc.set("khong_va_cham", true)
	doi_truoc.nguoi_choi_lai = false
	doi_truoc.s0 = 23.5
	doi_truoc.lech_lan = -0.55
	doi_truoc.dat_vang_nai(false)
	doi_truoc.dat_lai_xuat_phat(true)
	if tt_co_ghost_dang_chay:
		doi_truoc.visible = true
		if doi_truoc.has_method("cap_nhat_ngoai_hinh"):
			doi_truoc.call("cap_nhat_ngoai_hinh", [Color(0.72, 0.86, 0.96), Color(0.62, 0.78, 0.92)], Color(0.96, 0.82, 0.24))
	else:
		doi_truoc.visible = false
	if vet_lun and vet_lun.has_method("dat_lai_vet_lun"):
		vet_lun.call("dat_lai_vet_lun")
	var cb_rst_tt := lay_chuong_bo()
	if is_instance_valid(cb_rst_tt) and cb_rst_tt.has_method("dat_lai_ve_chuong"):
		cb_rst_tt.call("dat_lai_ve_chuong")
	_da_bao_vao_san_dat = false
	trang_thai_dua = TrangThaiDua.DEM_NGUOC
	dem_nguoc_t = 2.6
	_dem_nguoc_so_cu = 4
	thoi_gian_dua = 0.0
	_da_bao_vong_tha = true
	_da_chot_xuat_phat = false
	_xuat_phat_hoan_hao = false
	ket_qua_cuoi = {}
	bat_dau_luot_dua_moi.emit()
	var giu_fp := camera != null and camera.has_method("dang_o_thu_1") and bool(camera.call("dang_o_thu_1"))
	if camera and camera.has_method("dat_che_do_lai"):
		camera.dat_che_do_lai(true, doi_sau, giu_fp)
	trang_thai_doi.emit("⏱ BẤM GIỜ 2 VÒNG · %s%s" % [str(CheDoMoRong.MAT_SAN[mat_san_idx]["ten"]), " · Có Bóng Ma Kỷ Lục!" if tt_co_ghost_dang_chay else ""])


func bat_dau_loi_dai(tiep_tuc_vong := false) -> void:
	if not is_instance_valid(che_do_mo_rong):
		return
	if dang_2_nguoi:
		tat_2_nguoi_choi()
	if dang_cutscene():
		cutscene.call("bo_qua")
	if quay_cham:
		chuyen_quay_cham(false)
	if dang_di_bo:
		len_bua_lai(true)
	if camera != null and camera.has_method("dang_o_chuong_bo") and bool(camera.call("dang_o_chuong_bo")):
		camera.call("thoat_chuong_bo")
	var v_info: Dictionary = che_do_mo_rong.get("ld_vong_hien_tai") if (tiep_tuc_vong and bool(che_do_mo_rong.get("ld_dang_chay"))) else che_do_mo_rong.call("ld_bat_dau_chuoi_moi")
	che_do_choi = CheDoChoi.LOI_DAI
	vai_doi_sau = bool(v_info.get("vai_doi_sau", true))
	mat_san_idx = int(v_info.get("mat_san", 0))
	dat_do_kho(int(v_info.get("do_kho", 1)))
	if is_instance_valid(mua_giai):
		mua_giai.set("dang_o_mua_giai", false)
	var as_node: Node = get_parent().get_node_or_null("AnhSang") if get_parent() else null
	if is_instance_valid(as_node) and as_node.has_method("chon_buoi"):
		as_node.call("chon_buoi", int(v_info.get("buoi", 2)), true)
	_dat_lai_mac_dinh_hai_doi(false)
	var doi_ban := doi_cua_nguoi_choi()
	var doi_ai_r := doi_cua_ai()
	var perks_sum: Dictionary = che_do_mo_rong.call("ld_tong_he_so_perk")
	if is_instance_valid(mua_giai) and mua_giai.has_method("ap_dung_len_doi_bo"):
		mua_giai.call("ap_dung_len_doi_bo", doi_ban, nguoi_choi, perks_sum, true)
	if is_instance_valid(doi_ai_r):
		_reset_he_so_ai(doi_ai_r)
		doi_ai_r.set("he_so_suc_ben", float(v_info.get("ai_suc_ben", 1.0)))
		doi_ai_r.set("ai_tinh_cach", int(v_info.get("ai_tinh_cach", 1)))
		doi_ai_r.set("ai_toc_do_extra", float(v_info.get("ai_toc_do", 1.0)))
		if doi_ai_r.has_method("cap_nhat_ngoai_hinh"):
			doi_ai_r.call("cap_nhat_ngoai_hinh", v_info.get("mau_bo_dt", []), v_info.get("mau_ao_dt", Color(0.76, 0.11, 0.08)))
	var old_cs := bat_cutscene
	bat_cutscene = false
	bat_dau_luot_dua(true, false, CheDoChoi.LOI_DAI)
	bat_cutscene = old_cs
	var vai_t := "Đuổi Chạm Bừa" if vai_doi_sau else "Dẫn Giữ Ngôi Đầu"
	trang_thai_doi.emit("⚔ LÔI ĐÀI VÒNG %d · %s · %s · %s" % [
		int(v_info.get("vong", 1)), str(v_info.get("doi_thu", "")), vai_t, str(CheDoMoRong.MAT_SAN[mat_san_idx]["ngan"])
	])


func chon_perk_loi_dai(idx: int) -> void:
	if not is_instance_valid(che_do_mo_rong):
		return
	var pk: Dictionary = che_do_mo_rong.call("ld_chon_perk", idx)
	if not pk.is_empty():
		trang_thai_doi.emit("✦ Đã nhận phúc lợi: %s (%s)" % [str(pk["ten"]), str(pk["mo_ta"])])
	bat_dau_loi_dai(true)


func bat_dau_thu_thach(idx: int) -> void:
	if dang_2_nguoi:
		tat_2_nguoi_choi()
	if dang_cutscene():
		cutscene.call("bo_qua")
	if quay_cham:
		chuyen_quay_cham(false)
	if dang_di_bo:
		len_bua_lai(true)
	if camera != null and camera.has_method("dang_o_chuong_bo") and bool(camera.call("dang_o_chuong_bo")):
		camera.call("thoat_chuong_bo")
	thu_thach_idx = clampi(idx, 0, CheDoMoRong.THU_THACH.size() - 1)
	var th: Dictionary = CheDoMoRong.THU_THACH[thu_thach_idx]
	che_do_choi = CheDoChoi.THU_THACH
	vai_doi_sau = true
	mat_san_idx = int(th["mat_san"])
	if is_instance_valid(mua_giai):
		mua_giai.set("dang_o_mua_giai", false)
	var as_node: Node = get_parent().get_node_or_null("AnhSang") if get_parent() else null
	if is_instance_valid(as_node) and as_node.has_method("chon_buoi"):
		as_node.call("chon_buoi", int(th["buoi"]), true)
	_dat_lai_mac_dinh_hai_doi()
	if is_instance_valid(mua_giai) and mua_giai.has_method("ap_dung_len_doi_bo"):
		mua_giai.call("ap_dung_len_doi_bo", doi_sau, nguoi_choi, {}, true)
	var co_doi_thu := (thu_thach_idx == 3)
	doi_sau.set("nguoi_choi_so", 0)
	doi_sau.set("khong_va_cham", not co_doi_thu)
	doi_sau.set("toc_do_goc", 9.45 if co_doi_thu else 9.25)
	doi_sau.dat_vang_nai(false)
	doi_sau.dat_lai_xuat_phat(true)
	doi_sau.nguoi_choi_lai = true
	if co_doi_thu:
		doi_truoc.visible = true
		doi_truoc.s0 = 38.5
		doi_truoc.lech_lan = -0.45
		doi_truoc.set("nguoi_choi_so", 0)
		doi_truoc.set("khong_va_cham", false)
		_reset_he_so_ai(doi_truoc)
		doi_truoc.set("do_kho_ai", 1)
		doi_truoc.set("ai_tinh_cach", 2)
		doi_truoc.set("ai_toc_do_extra", 1.02)
		doi_truoc.set("toc_do_goc", 9.20)
		doi_truoc.dat_vang_nai(false)
		doi_truoc.dat_lai_xuat_phat(true)
		doi_truoc.nguoi_choi_lai = false
	else:
		doi_truoc.visible = false
		doi_truoc.set("la_ghost", true)
		doi_truoc.set("khong_va_cham", true)
	if vet_lun and vet_lun.has_method("dat_lai_vet_lun"):
		vet_lun.call("dat_lai_vet_lun")
	var cb_rst_th := lay_chuong_bo()
	if is_instance_valid(cb_rst_th) and cb_rst_th.has_method("dat_lai_ve_chuong"):
		cb_rst_th.call("dat_lai_ve_chuong")
	_da_bao_vao_san_dat = false
	trang_thai_dua = TrangThaiDua.DEM_NGUOC
	dem_nguoc_t = 2.6
	_dem_nguoc_so_cu = 4
	thoi_gian_dua = 0.0
	khoang_cach_gan_nhat = 99.0
	_da_bao_vong_tha = co_doi_thu
	_da_chot_xuat_phat = false
	_xuat_phat_hoan_hao = false
	ket_qua_cuoi = {}
	bat_dau_luot_dua_moi.emit()
	var giu_fp := camera != null and camera.has_method("dang_o_thu_1") and bool(camera.call("dang_o_thu_1"))
	if camera and camera.has_method("dat_che_do_lai"):
		camera.dat_che_do_lai(true, doi_sau, giu_fp)
	trang_thai_doi.emit("🎯 THỬ THÁCH: %s — %s" % [str(th["ten"]), str(th["muc_tieu"])])


func tom_tat_thu_thach() -> String:
	if che_do_choi != CheDoChoi.THU_THACH or not is_instance_valid(doi_sau):
		return ""
	var cv := maxf(float(doi_sau.get("chu_vi")), 1.0)
	match thu_thach_idx:
		0: return "100m: %.0f/100m · %.2fs (Mục tiêu <11.2s)" % [minf(float(doi_sau.quang_duong_tich_luy), 100.0), thoi_gian_dua]
		1: return "Combo ×%d (Max ×%d/5) · Còn %.1fs" % [int(doi_sau.combo_nhip), int(doi_sau.combo_toi_da), maxf(34.0 - thoi_gian_dua, 0.0)]
		2: return "1 vòng Mưa Sâu: %d%% · Trượt: %d · %.1fs (<34s)" % [int(clampf(float(doi_sau.quang_duong_tich_luy) / cv * 100.0, 0.0, 100.0)), int(doi_sau.so_lan_truot_bua), thoi_gian_dua]
		3: return "Còn %.1fs · Cách bừa: %.1fm (Chạm bừa thắng!)" % [maxf(18.0 - thoi_gian_dua, 0.0), doi_sau.vi_tri_bua().distance_to(doi_truoc.vi_tri_bua())]
	return ""


func bat_dau_luot_dua(giu_mua_giai := false, ep_cutscene := false, che_do_ep: int = -1) -> void:
	if dang_2_nguoi:
		bat_dau_luot_dua_2p(false)
		return
	if dang_cutscene():
		cutscene.call("bo_qua")
	if quay_cham:
		chuyen_quay_cham(false)
	if dang_di_bo:
		len_bua_lai(true)
	if camera != null and camera.has_method("dang_o_chuong_bo") and bool(camera.call("dang_o_chuong_bo")):
		camera.call("thoat_chuong_bo")
	if not is_instance_valid(doi_truoc) or not is_instance_valid(doi_sau):
		return
	_cho_ket_qua_sau_outro = false
	_dat_lai_mac_dinh_hai_doi(giu_mua_giai)
	if che_do_ep >= 0:
		che_do_choi = che_do_ep as CheDoChoi
	elif giu_mua_giai:
		che_do_choi = CheDoChoi.MUA_GIAI
	else:
		che_do_choi = CheDoChoi.DUA_NHANH
	if not giu_mua_giai:
		if is_instance_valid(mua_giai):
			mua_giai.set("dang_o_mua_giai", false)
		var doi_ai_r := doi_cua_ai()
		if is_instance_valid(doi_ai_r):
			_reset_he_so_ai(doi_ai_r)
			doi_ai_r.set("ai_tinh_cach", ai_tinh_cach_tu_chon)
			doi_ai_r.set("ai_toc_do_extra", 1.0)
			if doi_ai_r.has_method("cap_nhat_ngoai_hinh"):
				if vai_doi_sau:
					doi_ai_r.call("cap_nhat_ngoai_hinh", [Color(0.76, 0.54, 0.30), Color(0.68, 0.46, 0.25)], Color(0.76, 0.11, 0.08))
				else:
					doi_ai_r.call("cap_nhat_ngoai_hinh", [Color(0.86, 0.83, 0.77), Color(0.80, 0.75, 0.67)], Color(0.10, 0.30, 0.68))
		if is_instance_valid(mua_giai) and mua_giai.has_method("ap_dung_len_doi_bo"):
			mua_giai.call("ap_dung_len_doi_bo", doi_cua_nguoi_choi(), nguoi_choi, {}, true)
	doi_truoc.set("nguoi_choi_so", 0)
	doi_sau.set("nguoi_choi_so", 0)
	doi_truoc.set("toc_do_goc", 9.0)
	doi_sau.set("toc_do_goc", 9.15)
	doi_truoc.dat_vang_nai(false)
	doi_sau.dat_vang_nai(false)
	doi_truoc.set("do_kho_ai", do_kho_ai)
	doi_sau.set("do_kho_ai", do_kho_ai)
	doi_truoc.dat_lai_xuat_phat(true)
	doi_sau.dat_lai_xuat_phat(true)
	var bo_qua_cs_vi_vua_dat := vua_dat_bo_len_bua and not ep_cutscene
	vua_dat_bo_len_bua = false
	var cb_rst := lay_chuong_bo()
	if is_instance_valid(cb_rst) and cb_rst.has_method("dat_lai_ve_chuong"):
		cb_rst.call("dat_lai_ve_chuong")
	_da_bao_vao_san_dat = false
	if vet_lun and vet_lun.has_method("dat_lai_vet_lun"):
		vet_lun.call("dat_lai_vet_lun")
	doi_truoc.nguoi_choi_lai = not vai_doi_sau
	doi_sau.nguoi_choi_lai = vai_doi_sau
	trang_thai_dua = TrangThaiDua.DEM_NGUOC
	dem_nguoc_t = 3.2
	_dem_nguoc_so_cu = 4
	thoi_gian_dua = 0.0
	khoang_cach_gan_nhat = 99.0
	_da_bao_vong_tha = false
	_da_chot_xuat_phat = false
	_xuat_phat_hoan_hao = false
	_pham_quy_vong_ho_cd = 0.0
	ket_qua_cuoi = {}
	bat_dau_luot_dua_moi.emit()
	var giu_fp := camera != null and camera.has_method("dang_o_thu_1") and bool(camera.call("dang_o_thu_1"))
	if camera and camera.has_method("dat_che_do_lai"):
		camera.dat_che_do_lai(true, doi_cua_nguoi_choi(), giu_fp)
	if (ep_cutscene or (bat_cutscene and not bo_qua_cs_vi_vua_dat)) and is_instance_valid(cutscene):
		var v_i := int(mua_giai.get("chang_hien_tai")) if (che_do_choi == CheDoChoi.MUA_GIAI and is_instance_valid(mua_giai)) else do_kho_ai
		_bat_cutscene(int(CutsceneDienAnh.Kieu.INTRO_TRAN_DAU), v_i)
	else:
		if camera and camera.has_method("tu_dong_bat_khoa_chuot"):
			camera.call_deferred("tu_dong_bat_khoa_chuot")
		trang_thai_doi.emit("Vào vạch xuất phát so le! Canh chạm THÚC sát lúc HÂY để xuất phát hoàn hảo!" if _la_mobile_san() else "Vào vạch xuất phát so le! Canh bấm [SPACE] sát lúc HÂY để xuất phát hoàn hảo!")


func bat_dau_chang_mua_giai() -> void:
	if not is_instance_valid(mua_giai):
		return
	if dang_2_nguoi:
		tat_2_nguoi_choi()
	var ch: Dictionary = mua_giai.call("thong_tin_chang")
	vai_doi_sau = bool(ch.get("vai_doi_sau", true))
	mat_san_idx = int(ch.get("mat_san", 0))
	dat_do_kho(int(ch.get("do_kho", 1)))
	var as_node: Node = get_parent().get_node_or_null("AnhSang") if get_parent() else null
	if is_instance_valid(as_node) and as_node.has_method("chon_buoi"):
		as_node.call("chon_buoi", int(ch.get("buoi", 2)), true)
	var doi_ban := doi_cua_nguoi_choi()
	var doi_ai_r := doi_cua_ai()
	if is_instance_valid(doi_ai_r):
		_reset_he_so_ai(doi_ai_r)
		doi_ai_r.set("ai_tinh_cach", int(ch.get("ai_tinh_cach", 1)))
		doi_ai_r.set("ai_toc_do_extra", float(ch.get("ai_toc_do", 1.0)))
		if doi_ai_r.has_method("cap_nhat_ngoai_hinh"):
			var mb_dt: Array = ch.get("mau_bo_dt", [])
			var ma_dt: Color = ch.get("mau_ao_dt", Color(0.76, 0.11, 0.08))
			doi_ai_r.call("cap_nhat_ngoai_hinh", mb_dt, ma_dt)
	mua_giai.call("ap_dung_len_doi_bo", doi_ban, nguoi_choi)
	mua_giai.set("dang_o_mua_giai", true)
	bat_dau_luot_dua(true, false, CheDoChoi.MUA_GIAI)
	trang_thai_doi.emit("★ %s · %s · Sân %s" % [str(ch.get("ten", "")), str(ch.get("doi_thu", "")), str(CheDoMoRong.MAT_SAN[mat_san_idx]["ngan"])])


func nang_cap_mua_giai(loai: String) -> Dictionary:
	if not is_instance_valid(mua_giai):
		return {"ok": false, "msg": "Chưa khởi tạo Mùa Giải"}
	var kq: Dictionary = mua_giai.call("nang_cap", loai)
	if bool(kq.get("ok", false)):
		mua_giai.call("ap_dung_len_doi_bo", doi_cua_nguoi_choi(), nguoi_choi)
	trang_thai_doi.emit(str(kq.get("msg", "")))
	return kq


func doi_ngoai_hinh_mua_giai(long_idx: int, ao_idx: int) -> void:
	if not is_instance_valid(mua_giai):
		return
	mua_giai.call("chon_ngoai_hinh", long_idx, ao_idx)
	mua_giai.call("ap_dung_len_doi_bo", doi_cua_nguoi_choi(), nguoi_choi)
	trang_thai_doi.emit("Đã cập nhật ngoại hình đôi bò & áo nài ngay trên sân!")


func dat_lai_mua_giai() -> void:
	if not is_instance_valid(mua_giai):
		return
	mua_giai.call("dat_lai_mua_giai")
	mua_giai.call("ap_dung_len_doi_bo", doi_cua_nguoi_choi(), nguoi_choi)
	trang_thai_doi.emit("Đã đặt lại tiến độ Mùa Giải về Vòng 1/4 (280 điểm khởi đầu)")


func bat_2_nguoi_choi() -> void:
	if not is_instance_valid(split_2p):
		return
	bat_dau_luot_dua_2p(true)


func bat_dau_luot_dua_2p(reset_bo3 := false) -> void:
	if not is_instance_valid(doi_truoc) or not is_instance_valid(doi_sau) or not is_instance_valid(split_2p):
		return
	if dang_cutscene():
		cutscene.call("bo_qua")
	if quay_cham:
		chuyen_quay_cham(false)
	if dang_di_bo:
		len_bua_lai(true)
	if camera != null and camera.has_method("dang_o_chuong_bo") and bool(camera.call("dang_o_chuong_bo")):
		camera.call("thoat_chuong_bo")
	if is_instance_valid(mua_giai):
		mua_giai.set("dang_o_mua_giai", false)
	var moi_bat := not dang_2_nguoi
	if moi_bat or reset_bo3 or p1_thang_2p >= 2 or p2_thang_2p >= 2:
		p1_thang_2p = 0
		p2_thang_2p = 0
		van_2p = 1
		p1_la_doi_sau = true
		_doi_vai_van_sau_2p = false
	elif _doi_vai_van_sau_2p:
		p1_la_doi_sau = not p1_la_doi_sau
		_doi_vai_van_sau_2p = false
	dang_2_nguoi = true
	che_do_choi = CheDoChoi.DOI_KHANG_2P
	_cho_ket_qua_sau_outro = false
	_dat_lai_mac_dinh_hai_doi()
	# Thi đấu đối kháng Bo3 Đổi Vai công bằng 1.0x: P1 luôn áo Xanh Lam, P2 luôn áo Đỏ Son dù đổi vai Đuổi <-> Dẫn!
	var d_p1 := doi_sau if p1_la_doi_sau else doi_truoc
	var d_p2 := doi_truoc if p1_la_doi_sau else doi_sau
	for d_2p in [doi_sau, doi_truoc]:
		d_2p.set("he_so_toc_do", 1.0)
		d_2p.set("he_so_suc_ben", 1.0)
		d_2p.set("he_so_can_bang", 1.0)
		d_2p.set("he_so_bun_bo", 1.0)
		d_2p.set("he_so_nuoc_bo", 1.0)
		d_2p.set("he_so_cua_so_nhip", 1.0)
		d_2p.set("he_so_luc_nhip", 1.0)
	doi_sau.set("toc_do_goc", 9.15)
	doi_truoc.set("toc_do_goc", 9.0)
	if d_p1.has_method("cap_nhat_ngoai_hinh"):
		d_p1.call("cap_nhat_ngoai_hinh", [Color(0.86, 0.83, 0.77), Color(0.80, 0.75, 0.67)], Color(0.10, 0.32, 0.74))
	if d_p2.has_method("cap_nhat_ngoai_hinh"):
		d_p2.call("cap_nhat_ngoai_hinh", [Color(0.78, 0.56, 0.28), Color(0.70, 0.48, 0.24)], Color(0.78, 0.12, 0.08))
	d_p1.set("nguoi_choi_so", 1)
	d_p2.set("nguoi_choi_so", 2)
	doi_sau.dat_vang_nai(false)
	doi_truoc.dat_vang_nai(false)
	doi_sau.dat_lai_xuat_phat(true)
	doi_truoc.dat_lai_xuat_phat(true)
	var cb_rst2 := lay_chuong_bo()
	if is_instance_valid(cb_rst2) and cb_rst2.has_method("dat_lai_ve_chuong"):
		cb_rst2.call("dat_lai_ve_chuong")
	_da_bao_vao_san_dat = false
	if vet_lun and vet_lun.has_method("dat_lai_vet_lun"):
		vet_lun.call("dat_lai_vet_lun")
	doi_sau.nguoi_choi_lai = true
	doi_truoc.nguoi_choi_lai = true
	trang_thai_dua = TrangThaiDua.DEM_NGUOC
	dem_nguoc_t = 3.2
	_dem_nguoc_so_cu = 4
	thoi_gian_dua = 0.0
	khoang_cach_gan_nhat = 99.0
	_da_bao_vong_tha = false
	_da_chot_xuat_phat = false
	_xuat_phat_hoan_hao = false
	_da_chot_xp_p1 = false
	_da_chot_xp_p2 = false
	_xp_hoan_hao_p1 = false
	_xp_hoan_hao_p2 = false
	_pham_quy_vong_ho_cd = 0.0
	ket_qua_cuoi = {}
	bat_dau_luot_dua_moi.emit()
	if moi_bat:
		split_2p.call("bat", self)
		doi_che_do_2p.emit(true)
	var v_desc := "P1 ĐUỔI · P2 DẪN" if p1_la_doi_sau else "P2 ĐUỔI · P1 DẪN"
	trang_thai_doi.emit("ĐỐI KHÁNG 2P Bo3 · Ván %d (%d—%d) · %s · Canh Space/Enter sát HÂY!" % [van_2p, p1_thang_2p, p2_thang_2p, v_desc])


func tat_2_nguoi_choi() -> void:
	if not dang_2_nguoi:
		return
	dang_2_nguoi = false
	che_do_choi = CheDoChoi.DUA_NHANH
	if is_instance_valid(split_2p):
		split_2p.call("tat")
	_dat_lai_mac_dinh_hai_doi()
	if is_instance_valid(doi_sau):
		doi_sau.set("nguoi_choi_so", 0)
		doi_sau.set("cho_xuat_phat", false)
		doi_sau.set("sau_khi_dua", false)
		doi_sau.nguoi_choi_lai = vai_doi_sau
	if is_instance_valid(doi_truoc):
		doi_truoc.set("nguoi_choi_so", 0)
		doi_truoc.set("cho_xuat_phat", false)
		doi_truoc.set("sau_khi_dua", false)
		doi_truoc.nguoi_choi_lai = not vai_doi_sau
	if is_instance_valid(mua_giai):
		mua_giai.call("ap_dung_len_doi_bo", doi_cua_nguoi_choi(), nguoi_choi)
	trang_thai_dua = TrangThaiDua.TU_DO
	if camera and camera.has_method("dat_che_do_lai"):
		camera.dat_che_do_lai(true, doi_cua_nguoi_choi(), false)
	doi_che_do_2p.emit(false)
	trang_thai_doi.emit("Đã quay về chế độ 1 Người Chơi!")


func chuyen_2_nguoi_choi() -> void:
	if dang_2_nguoi:
		tat_2_nguoi_choi()
	else:
		bat_2_nguoi_choi()


func dat_do_kho(dk: int) -> void:
	do_kho_ai = clampi(dk, 0, 2)
	if is_instance_valid(doi_truoc):
		doi_truoc.set("do_kho_ai", do_kho_ai)
	if is_instance_valid(doi_sau):
		doi_sau.set("do_kho_ai", do_kho_ai)
	var ten: String = ["Dễ", "Vừa", "Khó"][do_kho_ai]
	trang_thai_doi.emit("Độ khó đối thủ AI: %s" % ten)


func doi_vai_doi_bo() -> void:
	if dang_2_nguoi or dang_cutscene():
		return
	vai_doi_sau = not vai_doi_sau
	if is_instance_valid(mua_giai) and mua_giai.has_method("ap_dung_len_doi_bo"):
		var doi_ai_r := doi_cua_ai()
		_reset_he_so_ai(doi_ai_r)
		mua_giai.call("ap_dung_len_doi_bo", doi_cua_nguoi_choi(), nguoi_choi)
	if not dang_di_bo and is_instance_valid(doi_truoc) and is_instance_valid(doi_sau):
		var dang_lai := bool(doi_truoc.nguoi_choi_lai) or bool(doi_sau.nguoi_choi_lai)
		if dang_lai:
			doi_truoc.nguoi_choi_lai = not vai_doi_sau
			doi_sau.nguoi_choi_lai = vai_doi_sau
			var giu_fp := camera != null and camera.has_method("dang_o_thu_1") and bool(camera.call("dang_o_thu_1"))
			if camera and camera.has_method("dat_che_do_lai"):
				camera.dat_che_do_lai(true, doi_cua_nguoi_choi(), giu_fp)
	trang_thai_doi.emit("Vai của bạn: %s" % ("ĐÔI SAU (Bò Trắng · Đuổi Chạm Bừa)" if vai_doi_sau else "ĐÔI TRƯỚC (Bò Vàng · Giữ Khoảng Cách)"))


func chuyen_quay_cham(bat_opt: Variant = null) -> void:
	quay_cham = (not quay_cham) if bat_opt == null else bool(bat_opt)
	if not dang_cutscene():
		Engine.time_scale = 0.35 if quay_cham else 1.0
	trang_thai_doi.emit("Đã bật QUAY CHẬM ĐIỆN ẢNH (0.35x) [Z]" if quay_cham else "Đã trả tốc độ bình thường (1.0x)")


func chuyen_am_thanh() -> void:
	if is_instance_valid(am_thanh) and am_thanh.has_method("dat_bat_am"):
		var b := not bool(am_thanh.get("bat_am"))
		am_thanh.call("dat_bat_am", b)
		trang_thai_doi.emit("Âm thanh lễ hội: BẬT [N]" if b else "Âm thanh lễ hội: TẮT [N]")


func vong_hien_tai() -> int:
	var doi_ban := doi_cua_nguoi_choi()
	if not is_instance_valid(doi_ban):
		return 1
	var cv := maxf(float(doi_ban.get("chu_vi")), 1.0)
	return clampi(int(floorf(float(doi_ban.get("quang_duong_tich_luy")) / cv)) + 1, 1, SO_VONG_DUA)


func chuyen_tu_lai() -> void:
	if dang_2_nguoi or dang_cutscene():
		return
	if dang_di_bo:
		len_bua_lai(true)
		return
	var doi_ban := doi_cua_nguoi_choi()
	if doi_ban == null:
		return
	if che_do_choi == CheDoChoi.TIME_TRIAL or che_do_choi == CheDoChoi.THU_THACH:
		che_do_choi = CheDoChoi.DUA_NHANH
		_dat_lai_mac_dinh_hai_doi()
	doi_ban.set("sau_khi_dua", false)
	doi_ban.nguoi_choi_lai = not doi_ban.nguoi_choi_lai
	if doi_cua_ai():
		doi_cua_ai().set("sau_khi_dua", false)
		doi_cua_ai().nguoi_choi_lai = false
	var giu_fp := camera != null and camera.has_method("dang_o_thu_1") and bool(camera.call("dang_o_thu_1"))
	if camera and camera.has_method("dat_che_do_lai"):
		camera.dat_che_do_lai(doi_ban.nguoi_choi_lai, doi_ban, giu_fp)
	trang_thai_doi.emit(("Đang TỰ CẦM LÁI đôi bò — Chạm THÚC đúng Nhịp Vàng để bứt tốc!" if _la_mobile_san() else "Đang TỰ CẦM LÁI đôi bò — [V] Đổi góc Thứ 1/Thứ 3 · Space thúc xà-lul!") if doi_ban.nguoi_choi_lai else "Đã bật AI đua tự động")


func xuong_bo_di_map() -> void:
	if dang_2_nguoi or dang_cutscene():
		return
	var doi_ban := doi_cua_nguoi_choi()
	if dang_di_bo or not is_instance_valid(nguoi_choi) or not is_instance_valid(doi_ban):
		return
	if trang_thai_dua == TrangThaiDua.DEM_NGUOC or trang_thai_dua == TrangThaiDua.DANG_DUA or trang_thai_dua == TrangThaiDua.KET_THUC:
		trang_thai_dua = TrangThaiDua.TU_DO
		if che_do_choi == CheDoChoi.TIME_TRIAL or che_do_choi == CheDoChoi.THU_THACH:
			che_do_choi = CheDoChoi.DUA_NHANH
			_dat_lai_mac_dinh_hai_doi()
		if is_instance_valid(doi_truoc):
			doi_truoc.set("cho_xuat_phat", false)
			doi_truoc.set("sau_khi_dua", false)
		if is_instance_valid(doi_sau):
			doi_sau.set("cho_xuat_phat", false)
			doi_sau.set("sau_khi_dua", false)
	if ban_do == null and get_parent():
		ban_do = get_parent().get_node_or_null("BanDoBayNui")
		nguoi_choi.ban_do = ban_do
	var giu_fp := camera != null and camera.has_method("dang_o_thu_1") and bool(camera.call("dang_o_thu_1"))
	dang_di_bo = true
	doi_ban.dat_vang_nai(true)
	var bua_w: Vector3 = doi_ban.vi_tri_bua()
	var fwd_w: Vector3 = doi_ban.huong_chay()
	var right_w := Vector3(-fwd_w.z, 0.0, fwd_w.x).normalized()
	var spawn_w := bua_w + right_w * 2.1 - fwd_w * 0.5
	var yaw_w := atan2(-fwd_w.x, -fwd_w.z)
	var bun_cur: float = float(doi_ban.get("_nai_mud")) if doi_ban.get("_nai_mud") != null else 0.42
	nguoi_choi.kich_hoat(spawn_w, yaw_w, bun_cur)
	if camera:
		if giu_fp and camera.has_method("bat_thu_1_di_bo"):
			camera.bat_thu_1_di_bo(nguoi_choi)
		elif camera.has_method("bat_thu_3_di_bo"):
			camera.bat_thu_3_di_bo(nguoi_choi, yaw_w)
		if camera.has_method("tu_dong_bat_khoa_chuot"):
			camera.call_deferred("tu_dong_bat_khoa_chuot")
	trang_thai_doi.emit("Đã xuống bừa đi bộ! Dùng cần gạt đi dạo · Chạm ĐÁNH GẬY, GÓC NHÌN hoặc LÊN BỪA" if _la_mobile_san() else "Đã xuống bừa! WASD đi bộ · [Q / Click] Đánh xà-lul · [V] Góc Thứ 1/Thứ 3 · [E] lên lại bừa")


func len_bua_lai(bat_lai := true) -> void:
	var doi_ban := doi_cua_nguoi_choi()
	if not is_instance_valid(doi_ban):
		return
	var cb := lay_chuong_bo()
	var chuyen_bo_tu_chuong := false
	if is_instance_valid(cb):
		var vao_san := cb.has_method("da_vao_san_dua") and bool(cb.call("da_vao_san_dua"))
		var gan_bo_chuong := is_instance_valid(nguoi_choi) and cb.has_method("khoang_cach_toi_doi_bo") and float(cb.call("khoang_cach_toi_doi_bo", nguoi_choi.global_position)) <= 8.5
		if vao_san and (bool(cb.get("dang_duoc_dat")) or gan_bo_chuong):
			var info: Dictionary = cb.call("lay_thong_tin_dat_bo")
			var pos_w: Vector3 = info.get("pos_w", Vector3.ZERO)
			var p_loc := to_local(pos_w)
			if doi_ban.has_method("dat_tai_vi_tri_san"):
				doi_ban.call("dat_tai_vi_tri_san", Vector2(p_loc.x, p_loc.z), float(info.get("toc_do_mps", 0.0)), float(info.get("do_bun", 0.42)))
			if cb.has_method("an_doi_bo_chuong"):
				cb.call("an_doi_bo_chuong", true)
			chuyen_bo_tu_chuong = true
		elif bool(cb.get("dang_duoc_dat")):
			if cb.has_method("ket_thuc_nguoi_dat"):
				cb.call("ket_thuc_nguoi_dat", false)
	var giu_fp := camera != null and camera.has_method("dang_o_thu_1") and bool(camera.call("dang_o_thu_1"))
	dang_di_bo = false
	if is_instance_valid(nguoi_choi):
		if nguoi_choi.has_method("dat_trang_thai_dat_bo"):
			nguoi_choi.call("dat_trang_thai_dat_bo", false, null)
		var bun_di_bo: float = float(nguoi_choi.get("do_bun"))
		if doi_ban.has_method("dat_do_bun_nai"):
			doi_ban.call("dat_do_bun_nai", bun_di_bo)
		nguoi_choi.tat_hoat_dong()
	doi_ban.dat_vang_nai(false)
	doi_ban.set("sau_khi_dua", false)
	doi_ban.nguoi_choi_lai = bat_lai
	if doi_cua_ai():
		doi_cua_ai().set("sau_khi_dua", false)
		doi_cua_ai().nguoi_choi_lai = false
	if camera and camera.has_method("dat_che_do_lai"):
		camera.dat_che_do_lai(bat_lai, doi_ban, giu_fp)
	if chuyen_bo_tu_chuong:
		vua_dat_bo_len_bua = true
		trang_thai_doi.emit("★ Đã lên bừa đôi bò bạn vừa dắt xuống sân! Chạm KHAI CUỘC ĐUA 2 VÒNG hoặc kéo cần chạy thử!" if _la_mobile_san() else "★ Đã lên bừa đôi bò bạn vừa dắt xuống sân! Bấm [G] Khai cuộc Đua 2 Vòng ngay hoặc [SPACE] chạy thử!")
	else:
		vua_dat_bo_len_bua = false
		trang_thai_doi.emit("Đã lên bừa cầm cương! Kéo cần gạt rẽ · Chạm THÚC tăng tốc · Giữ GHÌM khi ôm cua" if _la_mobile_san() else "Đã lên bừa cầm cương! ([V] Góc Thứ 1/Thứ 3 · Space thúc bò · A/D rẽ · S ghìm)")


func chuyen_doi_len_xuong() -> void:
	if dang_2_nguoi or dang_cutscene():
		return
	if dang_di_bo:
		len_bua_lai(true)
	else:
		xuong_bo_di_map()


func dat_lai_luot_dua() -> void:
	if dang_2_nguoi:
		bat_dau_luot_dua_2p(false)
	elif che_do_choi == CheDoChoi.TIME_TRIAL:
		bat_dau_time_trial(mat_san_idx)
	elif che_do_choi == CheDoChoi.THU_THACH:
		bat_dau_thu_thach(thu_thach_idx)
	elif che_do_choi == CheDoChoi.LOI_DAI:
		if is_instance_valid(che_do_mo_rong) and bool(che_do_mo_rong.get("ld_cho_chon_perk")):
			hien_chon_perk_loi_dai.emit(che_do_mo_rong.get("ld_lua_chon_perk"), {
				"chuoi": int(che_do_mo_rong.get("ld_chuoi")),
				"diem_vong": 0,
				"ky_luc": int(che_do_mo_rong.get("ld_ky_luc")),
			})
		else:
			bat_dau_loi_dai(false)
	elif che_do_choi == CheDoChoi.MUA_GIAI or (is_instance_valid(mua_giai) and bool(mua_giai.get("dang_o_mua_giai"))):
		bat_dau_chang_mua_giai()
	else:
		# Đua lại nhanh bằng [R]: bỏ qua cutscene Intro để vào ngay vạch đếm ngược 3-2-1!
		var old_cs := bat_cutscene
		bat_cutscene = false
		bat_dau_luot_dua(false, false)
		bat_cutscene = old_cs


## Dịch chuyển nhanh nhân vật đi bộ tới các địa danh tiêu biểu của lễ hội Đua Bò 8 Núi · Tỉnh Mèo.
func dich_chuyen_nhanh(id_diem: String) -> void:
	if dang_2_nguoi or dang_cutscene() or not is_instance_valid(nguoi_choi):
		return
	if dang_dat_bo_ra_san():
		dung_dat_bo_chuong(false)
	if not dang_di_bo:
		xuong_bo_di_map()
	var pos_w := Vector3.ZERO
	var look_w := Vector3.ZERO
	var ten_diem := ""
	match id_diem:
		"bo":
			var doi_ban := doi_cua_nguoi_choi()
			var bua_w: Vector3 = doi_ban.vi_tri_bua()
			var fwd_w: Vector3 = doi_ban.huong_chay()
			var right_w := Vector3(-fwd_w.z, 0.0, fwd_w.x).normalized()
			pos_w = bua_w + right_w * 2.4 - fwd_w * 0.6
			look_w = bua_w + fwd_w * 2.0
			ten_diem = "Cạnh Đôi Bò Của Bạn"
		"chuong_bo":
			var cb: Node3D = lay_chuong_bo()
			if is_instance_valid(cb) and cb.is_inside_tree():
				if bool(cb.get("bo_da_an_len_san")) and cb.has_method("dat_lai_ve_chuong"):
					cb.call("dat_lai_ve_chuong")
				pos_w = cb.to_global(Vector3(1.05, 0.0, 9.2))
				look_w = cb.to_global(Vector3(0.0, 1.2, 4.8))
			else:
				pos_w = to_global(Vector3(76.0, 0.0, 38.0))
				look_w = to_global(Vector3(84.0, 0.0, 48.0))
			ten_diem = "Khu Chuồng Bò 8 Núi · Tỉnh Mèo (Lại gần bò chạm DẮT BÒ ra sân!)" if _la_mobile_san() else "Khu Chuồng Bò 8 Núi · Tỉnh Mèo (Lại gần bò bấm [F] dắt ra sân!)"
		"chua":
			pos_w = to_global(Vector3(-73.0, 0.0, -54.0))
			look_w = to_global(Vector3(-86.0, 0.0, -68.0))
			ten_diem = "Khuôn Viên Chùa Miêu Tiên"
		"xom_lang":
			pos_w = to_global(Vector3(-105.5, 0.0, -42.5))
			look_w = to_global(Vector3(-118.5, 0.0, -49.5))
			ten_diem = "Xóm Mèo Trắng & Lũy Tre Tiên"
		"khan_dai":
			pos_w = to_global(Vector3(0.0, 0.0, -32.2))
			look_w = to_global(Vector3(0.0, 0.0, 0.0))
			ten_diem = "Khán Đài Chính Lễ Hội"
		"bo_nam":
			pos_w = to_global(Vector3(-14.0, 0.0, 35.5))
			look_w = to_global(Vector3(-6.0, 0.0, -8.0))
			ten_diem = "Bờ Đê Khán Giả Phía Nam"
		_:
			return
	var d := (look_w - pos_w)
	d.y = 0.0
	var yaw_w := atan2(-d.x, -d.z) if d.length_squared() > 1e-4 else 0.0
	var giu_fp := camera != null and camera.has_method("dang_o_thu_1") and bool(camera.call("dang_o_thu_1"))
	nguoi_choi.dat_vi_tri_the_gioi(pos_w, yaw_w)
	if camera:
		if giu_fp and camera.has_method("bat_thu_1_di_bo"):
			camera.bat_thu_1_di_bo(nguoi_choi)
		elif camera.has_method("bat_thu_3_di_bo"):
			camera.bat_thu_3_di_bo(nguoi_choi, yaw_w)
		if camera.has_method("tu_dong_bat_khoa_chuot"):
			camera.call_deferred("tu_dong_bat_khoa_chuot")
	trang_thai_doi.emit("Đã đến: %s" % ten_diem)


func khoang_cach_toi_bo() -> float:
	var doi_ban := doi_cua_nguoi_choi()
	if not dang_di_bo or not is_instance_valid(nguoi_choi) or not is_instance_valid(doi_ban):
		return 0.0
	return nguoi_choi.global_position.distance_to(doi_ban.vi_tri_bua())


func co_the_len_bua() -> bool:
	if not dang_di_bo:
		return false
	if bo_chuong_da_vao_san():
		var cb := lay_chuong_bo()
		if is_instance_valid(cb) and (bool(cb.get("dang_duoc_dat")) or (is_instance_valid(nguoi_choi) and float(cb.call("khoang_cach_toi_doi_bo", nguoi_choi.global_position)) <= 8.5)):
			return true
	return khoang_cach_toi_bo() <= 8.5


# ---------------- LUỒNG DẮT ĐÔI BÒ TỪ CHUỒNG RA SÂN ĐUA ([F]) ----------------

func lay_chuong_bo() -> Node3D:
	if is_instance_valid(_cb_cache):
		if not _cb_da_noi_height:
			_ket_noi_chuong_bo(_cb_cache)
		return _cb_cache
	if ban_do == null and get_parent():
		ban_do = get_parent().get_node_or_null("BanDoBayNui")
	if is_instance_valid(ban_do):
		var cb: Node3D = ban_do.get("chuong_bo")
		if is_instance_valid(cb):
			_cb_cache = cb
			if not _cb_da_noi_height:
				_ket_noi_chuong_bo(cb)
			return cb
	return null


func _ket_noi_chuong_bo(cb: Node3D) -> void:
	if not is_instance_valid(cb):
		return
	if is_instance_valid(cutscene) and cutscene.has_method("dat_chuong"):
		cutscene.call("dat_chuong", cb)
	if is_instance_valid(nguoi_choi) and nguoi_choi.has_method("lay_do_cao_mat_dat"):
		cb.set("lay_cao_dat", Callable(nguoi_choi, "lay_do_cao_mat_dat"))
		_cb_da_noi_height = true
	if vet_lun and vet_lun.has_method("dang_ky_chuong_bo"):
		vet_lun.call("dang_ky_chuong_bo", cb)


func dang_dat_bo_ra_san() -> bool:
	var cb := lay_chuong_bo()
	return is_instance_valid(cb) and bool(cb.get("dang_duoc_dat"))


func bo_chuong_da_vao_san() -> bool:
	var cb := lay_chuong_bo()
	return is_instance_valid(cb) and cb.has_method("da_vao_san_dua") and bool(cb.call("da_vao_san_dua"))


func co_the_dat_bo_chuong() -> bool:
	if not dang_di_bo or dang_2_nguoi or dang_cutscene() or not is_instance_valid(nguoi_choi):
		return false
	var cb := lay_chuong_bo()
	if not is_instance_valid(cb) or bool(cb.get("dang_duoc_dat")):
		return false
	return cb.has_method("co_the_dat_bo") and bool(cb.call("co_the_dat_bo", nguoi_choi.global_position, 5.8))


func bat_dau_dat_bo_chuong() -> bool:
	if dang_2_nguoi or dang_cutscene() or not is_instance_valid(nguoi_choi):
		return false
	var cb := lay_chuong_bo()
	if not is_instance_valid(cb) or not cb.is_inside_tree():
		return false
	if camera != null and camera.has_method("dang_o_chuong_bo") and bool(camera.call("dang_o_chuong_bo")):
		camera.call("thoat_chuong_bo")
	if bool(cb.get("bo_da_an_len_san")) and cb.has_method("dat_lai_ve_chuong"):
		cb.call("dat_lai_ve_chuong")
	# Nếu đang đứng trên bừa hoặc ở xa/sau lưng bò -> đưa nhân vật tới vị trí cầm dây mũi tự nhiên trước mũi bò hướng ra Cổng Dắt Bò!
	if not dang_di_bo:
		xuong_bo_di_map()
	var nose_w: Vector3 = cb.call("lay_diem_mui_trung_tam_world") if cb.has_method("lay_diem_mui_trung_tam_world") else cb.to_global(Vector3(0.0, 1.0, 7.1))
	var d_nose := Vector2(nguoi_choi.global_position.x - nose_w.x, nguoi_choi.global_position.z - nose_w.z).length()
	if d_nose > 2.85 or float(cb.call("khoang_cach_toi_doi_bo", nguoi_choi.global_position)) > 6.5:
		var info_cb: Dictionary = cb.call("lay_thong_tin_dat_bo")
		var ox_pos_w: Vector3 = info_cb.get("pos_w", cb.to_global(Vector3(0.0, 0.0, 5.95)))
		var fwd_out := cb.global_basis.z
		if bool(info_cb.get("da_tach", false)):
			var oy_w := float(info_cb.get("yaw", 0.0))
			fwd_out = Vector3(-sin(oy_w), 0.0, -cos(oy_w))
		fwd_out.y = 0.0
		fwd_out = fwd_out.normalized() if fwd_out.length_squared() > 1e-4 else Vector3.FORWARD
		var right_out := Vector3(-fwd_out.z, 0.0, fwd_out.x)
		var spawn_w := ox_pos_w + fwd_out * 2.55 + right_out * 0.55
		var yaw_out := atan2(-fwd_out.x, -fwd_out.z)
		nguoi_choi.dat_vi_tri_the_gioi(spawn_w, yaw_out)
	if camera:
		if camera.has_method("dang_o_thu_1") and bool(camera.call("dang_o_thu_1")) and camera.has_method("bat_thu_1_di_bo"):
			camera.bat_thu_1_di_bo(nguoi_choi)
		elif camera.has_method("bat_thu_3_di_bo"):
			camera.bat_thu_3_di_bo(nguoi_choi, nguoi_choi.rotation.y)
		if camera.has_method("tu_dong_bat_khoa_chuot"):
			camera.call_deferred("tu_dong_bat_khoa_chuot")
	if cb.call("bat_dau_nguoi_dat", nguoi_choi, self):
		if nguoi_choi.has_method("dat_trang_thai_dat_bo"):
			nguoi_choi.call("dat_trang_thai_dat_bo", true, cb)
		_da_bao_vao_san_dat = bool(cb.call("da_vao_san_dua"))
		trang_thai_doi.emit("Đang cầm dây mũi dắt đôi bò! Dùng cần gạt đi qua cổng xuống sân · Chạm THẢ DÂY hoặc vào sân chạm LÊN BỪA!" if _la_mobile_san() else "Đang cầm dây mũi dắt đôi bò! WASD đi thẳng qua cổng bờ đê xuống sân · [F] Thả dây · Vào sân bấm [E] lên bừa!")
		return true
	return false


func dung_dat_bo_chuong(tra_ve_chuong := false) -> void:
	var cb := lay_chuong_bo()
	if is_instance_valid(cb) and cb.has_method("ket_thuc_nguoi_dat"):
		cb.call("ket_thuc_nguoi_dat", tra_ve_chuong)
	if is_instance_valid(nguoi_choi) and nguoi_choi.has_method("dat_trang_thai_dat_bo"):
		nguoi_choi.call("dat_trang_thai_dat_bo", false, null)
	if tra_ve_chuong:
		_da_bao_vao_san_dat = false
		trang_thai_doi.emit("Đã đưa đôi bò về nghỉ lại Chuồng Bò 8 Núi")
	else:
		trang_thai_doi.emit("Đã thả dây mũi · Đôi bò đứng nghỉ tại chỗ (Chạm DẮT BÒ để dẫn tiếp)" if _la_mobile_san() else "Đã thả dây mũi · Đôi bò đứng nghỉ tại chỗ ([F] Cầm dây dắt tiếp)")


func chuyen_doi_dat_bo() -> void:
	if dang_2_nguoi or dang_cutscene():
		return
	if dang_dat_bo_ra_san():
		dung_dat_bo_chuong(false)
	elif co_the_dat_bo_chuong():
		bat_dau_dat_bo_chuong()
	elif camera != null and camera.has_method("dang_o_chuong_bo") and bool(camera.call("dang_o_chuong_bo")):
		bat_dau_dat_bo_chuong()


func _xu_ly_xuat_phat_hoan_hao() -> void:
	if trang_thai_dua != TrangThaiDua.DEM_NGUOC or _da_chot_xuat_phat or dang_2_nguoi or dang_cutscene():
		return
	_da_chot_xuat_phat = true
	if dem_nguoc_t <= 0.48:
		_xuat_phat_hoan_hao = true
		if is_instance_valid(am_thanh):
			am_thanh.call("phat_thuc_roi", true)
		trang_thai_doi.emit("★ XUẤT PHÁT HOÀN HẢO! (+20% ĐÀ BỨT TỐC)")
	else:
		var mob_s3 := OS.has_feature("mobile") or OS.get_name() == "Android" or str(RenderingServer.get_current_rendering_method()) in ["mobile", "gl_compatibility"]
		trang_thai_doi.emit("Hơi sớm! Canh chạm THÚC sát lúc HÂY để lấy đà xuất phát!" if mob_s3 else "Hơi sớm! Canh bấm [SPACE] sát lúc HÂY để lấy đà xuất phát!")


func _unhandled_input(e: InputEvent) -> void:
	if chan_dieu_khien_ui or dang_cutscene():
		_drive_click_down = false
		return
	if e is InputEventJoypadButton and e.pressed:
		var jb: int = (e as InputEventJoypadButton).button_index
		if jb == JOY_BUTTON_A and trang_thai_dua == TrangThaiDua.DEM_NGUOC and not dang_2_nguoi:
			_xu_ly_xuat_phat_hoan_hao()
			get_viewport().set_input_as_handled()
		elif jb == JOY_BUTTON_Y and not dang_2_nguoi:
			chuyen_doi_len_xuong()
			get_viewport().set_input_as_handled()
		return
	# Click trái nhanh khi đang TỰ CẦM LÁI đôi bò -> thúc xà-lul (phân biệt rõ với kéo chuột >7px xoay camera!)
	if e is InputEventMouseButton and not dang_di_bo and not dang_2_nguoi:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and trang_thai_dua == TrangThaiDua.DEM_NGUOC:
				_xu_ly_xuat_phat_hoan_hao()
				return
			var doi_ban := doi_cua_nguoi_choi()
			if is_instance_valid(doi_ban) and bool(doi_ban.get("nguoi_choi_lai")):
				if mb.pressed:
					var khoa_that := camera != null and (bool(camera.call("dang_khoa_chuot_that")) if camera.has_method("dang_khoa_chuot_that") else bool(camera.get("khoa_chuot")))
					if khoa_that:
						if doi_ban.has_method("kich_hoat_thuc_chuot"):
							doi_ban.call("kich_hoat_thuc_chuot")
						_drive_click_down = false
						get_viewport().set_input_as_handled()
					else:
						_drive_click_down = true
						_drive_click_pos = mb.position
				else:
					if _drive_click_down and mb.position.distance_to(_drive_click_pos) < 7.0:
						if doi_ban.has_method("kich_hoat_thuc_chuot"):
							doi_ban.call("kich_hoat_thuc_chuot")
					_drive_click_down = false
		return

	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	var kc: int = (e as InputEventKey).keycode
	if kc == KEY_F8:
		chuyen_2_nguoi_choi()
		get_viewport().set_input_as_handled()
		return
	if kc == KEY_Z:
		chuyen_quay_cham()
		get_viewport().set_input_as_handled()
		return
	if kc == KEY_N:
		chuyen_am_thanh()
		get_viewport().set_input_as_handled()
		return
	if dang_2_nguoi:
		if trang_thai_dua == TrangThaiDua.DEM_NGUOC:
			if (kc == KEY_SPACE or kc == KEY_W) and not _da_chot_xp_p1:
				_da_chot_xp_p1 = true
				if dem_nguoc_t <= 0.48:
					_xp_hoan_hao_p1 = true
					if is_instance_valid(am_thanh): am_thanh.call("phat_thuc_roi", true)
				get_viewport().set_input_as_handled()
				return
			elif (kc == KEY_ENTER or kc == KEY_KP_ENTER or kc == KEY_UP) and not _da_chot_xp_p2:
				_da_chot_xp_p2 = true
				if dem_nguoc_t <= 0.48:
					_xp_hoan_hao_p2 = true
					if is_instance_valid(am_thanh): am_thanh.call("phat_thuc_roi", true)
				get_viewport().set_input_as_handled()
				return
		if kc == KEY_R:
			bat_dau_luot_dua_2p(false)
			get_viewport().set_input_as_handled()
		elif kc == KEY_ESCAPE:
			tat_2_nguoi_choi()
			get_viewport().set_input_as_handled()
		return
	if trang_thai_dua == TrangThaiDua.DEM_NGUOC and (kc == KEY_SPACE or kc == KEY_W or kc == KEY_UP):
		_xu_ly_xuat_phat_hoan_hao()
		get_viewport().set_input_as_handled()
		return
	# Khi đang thăm Chuồng Bò bằng camera chuyên dụng: nhường phím Q/E/Space cho CameraBay đổi góc/pha!
	var dang_cb := camera != null and camera.has_method("dang_o_chuong_bo") and bool(camera.call("dang_o_chuong_bo"))
	if kc == KEY_B:
		chuyen_tham_quan_chuong_bo()
		get_viewport().set_input_as_handled()
	elif kc == KEY_K:
		phat_cutscene_intro()
		get_viewport().set_input_as_handled()
	elif kc == KEY_P:
		chuyen_tu_lai()
		get_viewport().set_input_as_handled()
	elif kc == KEY_G:
		bat_dau_luot_dua()
		get_viewport().set_input_as_handled()
	elif kc == KEY_F:
		if dang_cb or dang_di_bo:
			chuyen_doi_dat_bo()
			get_viewport().set_input_as_handled()
	elif kc == KEY_E and not dang_cb:
		chuyen_doi_len_xuong()
		get_viewport().set_input_as_handled()
	elif kc == KEY_R:
		dat_lai_luot_dua()
		get_viewport().set_input_as_handled()


func tom_tat_vat_ly() -> String:
	if not is_instance_valid(doi_sau) or not is_instance_valid(doi_truoc):
		return ""
	var kmh := float(doi_sau.v) * 3.6
	var sb := int(round(float(doi_sau.suc_ben) * 100.0))
	var slip := rad_to_deg(float(doi_sau.bua_slip_angle))
	var gap: float = doi_sau.vi_tri_bua().distance_to(doi_truoc.vi_tri_bua())
	var mode_str := "TU LAI (Space/W thuc | A/D re | S ghim)" if doi_sau.nguoi_choi_lai else "AI dua (P tu cam lai)"
	var mat_str: String = str(doi_sau.call("ten_mat_bun")) if doi_sau.has_method("ten_mat_bun") else "Bun sin"
	return "%s | %.1f km/h | Suc ben %d%% | %s | Truot bua %+.1f deg | Cach bua truoc %.1fm" % [mode_str, kmh, sb, mat_str, slip, gap]
