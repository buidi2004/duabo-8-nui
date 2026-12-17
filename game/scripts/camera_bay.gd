extends Camera3D
## Camera đa chế độ chuyên sâu cho Đua Bò 8 Núi · Tỉnh Mèo (Godot 4.8):
## - Tối ưu quay chuột lên/xuống (Pitch) mượt không giật ở mọi chế độ:
##   + Spring-arm dò địa hình mượt giúp ngẩng nhìn lên núi/mây/mái chùa tới +55° ở Góc Thứ 3 mà không bị kẹt trần 12° hay xuyên đất.
##   + Làm mượt mục tiêu góc nhìn 34 Hz bất biến FPS (tắt/bật được), tùy chỉnh độ nhạy ngang/dọc riêng, đảo trục Y, chống nhảy khung khi khóa chuột.
## - Hệ thống Tắt/Ẩn Trỏ Chuột chuyên sâu không lỗi:
##   + [Tab] Tắt/Bật trỏ chuột 360° · [Esc] Hiện lại trỏ ngay (không bật nhầm Sảnh) · Giữ [Alt] tạm hiện trỏ bấm nút HUD rồi thả ra tự ẩn lại.
##   + Tự động nhả trỏ an toàn khi Alt+Tab mất tiêu điểm cửa sổ, mở Sảnh/Modal/Drawer/Cutscene/2P, chống lệch trạng thái OS.

signal khoa_chuot_doi(bat: bool, tam_mo_alt: bool)
signal cai_dat_chuot_doi()

enum CheDo { GOC_DAT_SAN, THU_3_LAI_BO, THU_3_DI_BO, THU_1_LAI_BO, THU_1_DI_BO, CHUONG_BO }

const MOUSE_CFG_PATH := "user://cai_dat_chuot.json"

const TEN_GOC := [
	"Ven Đường Đua",
	"Cận Cảnh Rượt Đuổi",
	"Ngược Nắng Thốt Nốt",
	"Toàn Cảnh Lễ Hội",
	"Flycam 8 Núi",
]
const GOC_CHUONG_TEN := [
	"Toàn Cảnh Chuồng",
	"Cận Cảnh Đeo Ách & Bừa",
	"Theo Chân Dắt Bò",
	"Bàn Trà, Ông Hai & Bếp Củi",
	"Bê Con, Xe Bò & Gà Vườn",
]
const PHA_CHUONG_TEN := [
	"Chăm Bò & Khiêng Ách",
	"Đeo Ách & Móc Bừa",
	"Dắt Bò Ra Sân",
]

@export var toc_do := 11.0
@export var do_nhay_chuot := 0.0030       ## Độ nhạy xoay ngang X (0.0010 .. 0.0080; 0.0030 = 100%)
@export var ty_le_doc_y := 0.90           ## Tỷ lệ độ nhạy quay Lên/Xuống Y so với X (0.50 .. 1.50)
@export var dao_truc_y := false           ## true = đảo trục Y (kéo lên nhìn xuống như máy bay)
@export var muot_chuot := true            ## true = làm mượt góc chuột 34 Hz khử rung chuột 125Hz
@export var tu_can_giua := true           ## true = tự trả góc nhìn về phía trước sau 2.6s khi lái bò không khóa chuột

## [vị trí cục bộ trong SanDua, điểm nhìn cục bộ trong SanDua, bám theo bò?]
const GOC_MAY := [
	[Vector3(19.0, 2.55, 28.8), Vector3(-10.0, 2.8, -6.0), false],    # 0: góc thấp ven đường đua
	[Vector3(0.0, 1.65, 0.0), Vector3(0.0, 1.0, 0.0), true],          # 1: cận cảnh bám theo đôi bò
	[Vector3(36.0, 2.15, -14.5), Vector3(-88.0, 11.2, 13.5), false],  # 2: ngược nắng tia sáng thốt nốt
	[Vector3(46.0, 11.5, 48.0), Vector3(-14.0, 2.5, -12.0), false],   # 3: toàn cảnh trường đua & chùa Khmer
	[Vector3(15.0, 56.0, 115.0), Vector3(-10.0, 0.0, -35.0), false],  # 4: flycam trên cao Bảy Núi
]

var che_do: CheDo = CheDo.GOC_DAT_SAN
var khoa_chuot := false
@export var tu_dong_an_tro := true
var khoa_cutscene := false

var _alt_tam_mo := false                  ## true khi đang giữ phím Alt để tạm hiện trỏ chuột bấm HUD
var _capture_guard_until_ms := 0          ## cửa sổ 90ms lọc xung warp lớn >90px từ OS khi mới capture trỏ

var _yaw := 0.0
var _pitch := -0.18
var _yaw_tgt := 0.0
var _pitch_tgt := -0.18
var _goc := 0
var _theo_bo := false
var _dang_lai := false
var _doi_lai: Node3D
var _nhan_vat: Node3D
var _san_dua: Node3D
var _ban_do: Node3D
var _doi_truoc: Node3D
var _doi_sau: Node3D
var _chuong_bo: Node3D
var _goc_chuong_idx := 0
var _pha_chuong_khoa := -1
var _t_rung := 0.0

# Tham số xoay quỹ đạo (Orbit) + mục tiêu mượt cho Góc nhìn thứ 3
var _orbit_yaw := 0.0
var _orbit_pitch := -0.22
var _orbit_yaw_tgt := 0.0
var _orbit_pitch_tgt := -0.22
var _orbit_dist := 4.4
var _orbit_dist_tgt := 4.4
var _orbit_arm_dist := 4.4

var _drive_yaw_off := 0.0
var _drive_pitch_off := 0.0
var _drive_yaw_tgt := 0.0
var _drive_pitch_tgt := 0.0
var _drive_dist := 5.6
var _drive_dist_tgt := 5.6
var _drive_arm_dist := 5.6
var _drive_orbit_idle := 9.9

# Tham số Góc nhìn thứ 1 (First-Person) + mục tiêu mượt
var _fp_yaw_off := 0.0
var _fp_pitch_off := -0.06
var _fp_yaw_tgt := 0.0
var _fp_pitch_tgt := -0.06
var _fp_idle := 9.9
var _fp_walk_yaw := 0.0
var _fp_walk_pitch := -0.05
var _fp_walk_yaw_tgt := 0.0
var _fp_walk_pitch_tgt := -0.05

# Tham số xoay chuột tương tác trong Chuồng Bò 3D
var _cb_yaw_off := 0.0
var _cb_pitch_off := 0.0
var _cb_yaw_tgt := 0.0
var _cb_pitch_tgt := 0.0
var _cb_zoom := 1.0
var _cb_zoom_tgt := 1.0

var _keo_chuot_trai := false
var _keo_chuot_phai := false
var _touch_cam_idx := -1
var _touch_pts := {}
var _pinch_dist_prev := 0.0
var _walk_pivot_y := 0.0
var _walk_pivot_init := false


func _ready() -> void:
	far = 35000.0
	near = 0.08
	_tai_cai_dat_chuot()
	call_deferred("_khoi_tao_goc")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_keo_chuot_trai = false
		_keo_chuot_phai = false
		if khoa_chuot or _alt_tam_mo:
			dat_khoa_chuot(false)


func _khoi_tao_goc() -> void:
	if che_do == CheDo.GOC_DAT_SAN:
		dat_goc(_goc)


func _luu_cai_dat_chuot() -> void:
	var f := FileAccess.open(MOUSE_CFG_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"do_nhay_chuot": do_nhay_chuot,
		"ty_le_doc_y": ty_le_doc_y,
		"dao_truc_y": dao_truc_y,
		"muot_chuot": muot_chuot,
		"tu_can_giua": tu_can_giua,
	}))
	f.close()


func _tai_cai_dat_chuot() -> void:
	if not FileAccess.file_exists(MOUSE_CFG_PATH):
		return
	var f := FileAccess.open(MOUSE_CFG_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var d: Dictionary = parsed
		if d.has("do_nhay_chuot"):
			do_nhay_chuot = clampf(float(d["do_nhay_chuot"]), 0.0010, 0.0080)
		if d.has("ty_le_doc_y"):
			ty_le_doc_y = clampf(float(d["ty_le_doc_y"]), 0.50, 1.50)
		if d.has("dao_truc_y"):
			dao_truc_y = bool(d["dao_truc_y"])
		if d.has("muot_chuot"):
			muot_chuot = bool(d["muot_chuot"])
		if d.has("tu_can_giua"):
			tu_can_giua = bool(d["tu_can_giua"])


func chinh_do_nhay_chuot(buoc: float) -> void:
	do_nhay_chuot = clampf(do_nhay_chuot + buoc, 0.0010, 0.0080)
	_luu_cai_dat_chuot()
	cai_dat_chuot_doi.emit()
	if _san_dua and _san_dua.has_signal("trang_thai_doi"):
		_san_dua.emit_signal("trang_thai_doi", "Độ nhạy chuột: %d%%" % int(round(do_nhay_chuot / 0.0030 * 100.0)))


func chinh_ty_le_doc_y(buoc: float) -> void:
	ty_le_doc_y = clampf(ty_le_doc_y + buoc, 0.50, 1.50)
	_luu_cai_dat_chuot()
	cai_dat_chuot_doi.emit()
	if _san_dua and _san_dua.has_signal("trang_thai_doi"):
		_san_dua.emit_signal("trang_thai_doi", "Độ nhạy quay Lên/Xuống (Y): %d%%" % int(round(ty_le_doc_y * 100.0)))


func chuyen_dao_truc_y() -> void:
	dao_truc_y = not dao_truc_y
	_luu_cai_dat_chuot()
	cai_dat_chuot_doi.emit()
	if _san_dua and _san_dua.has_signal("trang_thai_doi"):
		_san_dua.emit_signal("trang_thai_doi", "Đảo trục dọc Y: BẬT (kéo lên nhìn xuống)" if dao_truc_y else "Đảo trục dọc Y: TẮT (chuẩn tự nhiên)")


func chuyen_muot_chuot() -> void:
	muot_chuot = not muot_chuot
	_luu_cai_dat_chuot()
	cai_dat_chuot_doi.emit()
	if _san_dua and _san_dua.has_signal("trang_thai_doi"):
		_san_dua.emit_signal("trang_thai_doi", "Làm mượt chuột 34 Hz: BẬT (êm chống rung)" if muot_chuot else "Làm mượt chuột: TẮT (1:1 tức thì)")


func chuyen_tu_can_giua() -> void:
	tu_can_giua = not tu_can_giua
	_luu_cai_dat_chuot()
	cai_dat_chuot_doi.emit()
	if _san_dua and _san_dua.has_signal("trang_thai_doi"):
		_san_dua.emit_signal("trang_thai_doi", "Tự căn giữa góc lái: BẬT" if tu_can_giua else "Tự căn giữa góc lái: TẮT (giữ nguyên góc lên/xuống)")


func dat_muc_tieu(san: Node3D, truoc: Node3D, sau: Node3D, ban_do_ref: Node3D = null) -> void:
	_san_dua = san
	_doi_truoc = truoc
	_doi_sau = sau
	if ban_do_ref:
		_ban_do = ban_do_ref
	elif get_parent():
		_ban_do = get_parent().get_node_or_null("BanDoBayNui")
	if che_do == CheDo.GOC_DAT_SAN:
		dat_goc(_goc)


func _dong_bo_an_dau() -> void:
	var an_bo := (che_do == CheDo.THU_1_LAI_BO)
	var an_nv := (che_do == CheDo.THU_1_DI_BO)
	var doi: Node3D = _doi_lai if is_instance_valid(_doi_lai) else _doi_sau
	if is_instance_valid(_doi_truoc) and _doi_truoc.has_method("dat_an_dau_fp"):
		_doi_truoc.call("dat_an_dau_fp", an_bo and doi == _doi_truoc)
	if is_instance_valid(_doi_sau) and _doi_sau.has_method("dat_an_dau_fp"):
		_doi_sau.call("dat_an_dau_fp", an_bo and doi == _doi_sau)
	if is_instance_valid(_nhan_vat) and _nhan_vat.has_method("dat_an_dau_fp"):
		_nhan_vat.call("dat_an_dau_fp", an_nv)


func dang_o_thu_1() -> bool:
	return che_do == CheDo.THU_1_LAI_BO or che_do == CheDo.THU_1_DI_BO


func dang_o_chuong_bo() -> bool:
	return che_do == CheDo.CHUONG_BO


## true khi trỏ chuột thực sự đang bị ẩn/khóa (không ở trạng thái giữ Alt tạm hiện trỏ).
func dang_khoa_chuot_that() -> bool:
	return khoa_chuot and not _alt_tam_mo


func dang_tam_mo_alt() -> bool:
	return khoa_chuot and _alt_tam_mo


func goc_ngang_doc_deg() -> float:
	return rad_to_deg(_pitch)


func ten_goc_chuong() -> String:
	return GOC_CHUONG_TEN[posmod(_goc_chuong_idx, GOC_CHUONG_TEN.size())]


func ten_pha_chuong() -> String:
	return "Tự động" if _pha_chuong_khoa < 0 else PHA_CHUONG_TEN[clampi(_pha_chuong_khoa, 0, PHA_CHUONG_TEN.size() - 1)]


func bat_chuong_bo(cb: Node3D = null, goc_idx := -1) -> void:
	if cb != null:
		_chuong_bo = cb
	elif _chuong_bo == null and is_instance_valid(_ban_do):
		_chuong_bo = _ban_do.get("chuong_bo")
	if not is_instance_valid(_chuong_bo):
		return
	if goc_idx >= 0:
		_goc_chuong_idx = posmod(goc_idx, GOC_CHUONG_TEN.size())
	_dang_lai = false
	_theo_bo = false
	che_do = CheDo.CHUONG_BO
	_cb_yaw_off = 0.0
	_cb_pitch_off = 0.0
	_cb_yaw_tgt = 0.0
	_cb_pitch_tgt = 0.0
	_cb_zoom = 1.0
	_cb_zoom_tgt = 1.0
	_dong_bo_an_dau()
	if _chuong_bo.has_method("dat_che_do_nhe"):
		_chuong_bo.call("dat_che_do_nhe", false)
	_chuong_bo.set("che_do_cutscene", _pha_chuong_khoa >= 0)
	_cap_nhat_chuong_bo(1.0)


func doi_goc_chuong(delta: int) -> void:
	_goc_chuong_idx = posmod(_goc_chuong_idx + delta, GOC_CHUONG_TEN.size())
	_cb_yaw_tgt = 0.0
	_cb_pitch_tgt = 0.0
	_cb_zoom_tgt = 1.0
	if _san_dua and _san_dua.has_signal("trang_thai_doi"):
		_san_dua.emit_signal("trang_thai_doi", "Chuồng Bò · Góc %d/5: %s" % [_goc_chuong_idx + 1, ten_goc_chuong()])


func chuyen_pha_chuong() -> void:
	_pha_chuong_khoa = -1 if _pha_chuong_khoa >= 2 else (_pha_chuong_khoa + 1)
	if is_instance_valid(_chuong_bo):
		_chuong_bo.set("che_do_cutscene", _pha_chuong_khoa >= 0)
		if _pha_chuong_khoa >= 0 and _chuong_bo.has_method("ap_dung_pha"):
			_chuong_bo.call("ap_dung_pha", float(_pha_chuong_khoa) + 0.55, 0.016)
	if _san_dua and _san_dua.has_signal("trang_thai_doi"):
		_san_dua.emit_signal("trang_thai_doi", "Chuồng Bò · Pha: %s" % ten_pha_chuong())


func thoat_chuong_bo() -> void:
	if che_do != CheDo.CHUONG_BO:
		return
	if is_instance_valid(_chuong_bo):
		_chuong_bo.set("che_do_cutscene", false)
	if _san_dua and bool(_san_dua.get("dang_di_bo")) and is_instance_valid(_nhan_vat):
		bat_thu_3_hien_tai()
	else:
		var doi_active: Node3D = _san_dua.call("doi_cua_nguoi_choi") if (_san_dua and _san_dua.has_method("doi_cua_nguoi_choi")) else _doi_sau
		if is_instance_valid(doi_active) and bool(doi_active.get("nguoi_choi_lai")):
			bat_thu_3_hien_tai()
		else:
			dat_goc(0)


func dat_che_do_lai(bat: bool, doi_lai: Node3D = null, giu_thu_1 := false) -> void:
	_dang_lai = bat
	_doi_lai = doi_lai
	if bat:
		if giu_thu_1 or che_do == CheDo.THU_1_LAI_BO or che_do == CheDo.THU_1_DI_BO:
			che_do = CheDo.THU_1_LAI_BO
			_fp_yaw_off = 0.0
			_fp_pitch_off = -0.07
			_fp_yaw_tgt = 0.0
			_fp_pitch_tgt = -0.07
			_dong_bo_an_dau()
			_cap_nhat_thu_1_lai_bo(1.0)
		else:
			che_do = CheDo.THU_3_LAI_BO
			_theo_bo = true
			_drive_yaw_off = 0.0
			_drive_pitch_off = 0.0
			_drive_yaw_tgt = 0.0
			_drive_pitch_tgt = 0.0
			_drive_dist_tgt = 5.6
			_drive_dist = 5.6
			_drive_arm_dist = 5.6
			_dong_bo_an_dau()
			_cap_nhat_thu_3_lai_bo(1.0)
	else:
		if che_do == CheDo.THU_3_LAI_BO or che_do == CheDo.THU_1_LAI_BO:
			che_do = CheDo.GOC_DAT_SAN
			_theo_bo = false
			_yaw_tgt = _yaw
			_pitch_tgt = _pitch
		_dong_bo_an_dau()
		fov = 56.0


func bat_thu_3_di_bo(nv: Node3D, yaw_khoi_dau := 0.0) -> void:
	_nhan_vat = nv
	_dang_lai = false
	_theo_bo = false
	che_do = CheDo.THU_3_DI_BO
	_orbit_yaw = -yaw_khoi_dau
	_orbit_pitch = -0.22
	_orbit_yaw_tgt = _orbit_yaw
	_orbit_pitch_tgt = _orbit_pitch
	_orbit_dist_tgt = 4.3
	_orbit_dist = 4.3
	_orbit_arm_dist = 4.3
	fov = 58.0
	_dong_bo_an_dau()
	_cap_nhat_thu_3_di_bo(1.0)


func bat_thu_1_di_bo(nv: Node3D = null) -> void:
	if nv != null:
		_nhan_vat = nv
	if not is_instance_valid(_nhan_vat):
		return
	_dang_lai = false
	_theo_bo = false
	if che_do == CheDo.THU_3_DI_BO:
		_fp_walk_yaw = _orbit_yaw
		_fp_walk_pitch = clampf(_orbit_pitch * 0.65, -0.75, 0.75)
	else:
		_fp_walk_yaw = -_nhan_vat.rotation.y
		_fp_walk_pitch = -0.05
	_fp_walk_yaw_tgt = _fp_walk_yaw
	_fp_walk_pitch_tgt = _fp_walk_pitch
	che_do = CheDo.THU_1_DI_BO
	fov = 66.0
	_dong_bo_an_dau()
	_cap_nhat_thu_1_di_bo(1.0)


func bat_thu_1_lai_bo(doi: Node3D = null) -> void:
	if doi != null:
		_doi_lai = doi
	elif not is_instance_valid(_doi_lai):
		_doi_lai = _doi_sau
	if not is_instance_valid(_doi_lai):
		return
	che_do = CheDo.THU_1_LAI_BO
	_fp_yaw_off = 0.0
	_fp_pitch_off = -0.07
	_fp_yaw_tgt = 0.0
	_fp_pitch_tgt = -0.07
	_fp_idle = 9.9
	fov = 68.0
	_dong_bo_an_dau()
	_cap_nhat_thu_1_lai_bo(1.0)


func bat_thu_1_hien_tai() -> void:
	if _san_dua and bool(_san_dua.get("dang_di_bo")) and is_instance_valid(_nhan_vat):
		bat_thu_1_di_bo(_nhan_vat)
	else:
		var doi_active: Node3D = _san_dua.call("doi_cua_nguoi_choi") if (_san_dua and _san_dua.has_method("doi_cua_nguoi_choi")) else _doi_sau
		bat_thu_1_lai_bo(doi_active)


func bat_thu_3_hien_tai() -> void:
	if _san_dua and bool(_san_dua.get("dang_di_bo")) and is_instance_valid(_nhan_vat):
		if che_do == CheDo.THU_1_DI_BO:
			_orbit_yaw = _fp_walk_yaw
			_orbit_pitch = clampf(_fp_walk_pitch, -0.95, 0.75)
			_orbit_yaw_tgt = _orbit_yaw
			_orbit_pitch_tgt = _orbit_pitch
		che_do = CheDo.THU_3_DI_BO
		_dong_bo_an_dau()
		_cap_nhat_thu_3_di_bo(1.0)
	else:
		var doi_active: Node3D = _san_dua.call("doi_cua_nguoi_choi") if (_san_dua and _san_dua.has_method("doi_cua_nguoi_choi")) else _doi_sau
		if is_instance_valid(doi_active):
			_doi_lai = doi_active
			che_do = CheDo.THU_3_LAI_BO
			_drive_yaw_off = 0.0
			_drive_pitch_off = 0.0
			_drive_yaw_tgt = 0.0
			_drive_pitch_tgt = 0.0
			_dong_bo_an_dau()
			_cap_nhat_thu_3_lai_bo(1.0)


## Phím [V]: Chuyển nhanh Góc Nhìn Thứ 1 <-> Góc Nhìn Thứ 3 ở cả Lái Bò lẫn Đi Bộ!
func chuyen_goc_nhin_1_3() -> void:
	if dang_o_thu_1():
		bat_thu_3_hien_tai()
	else:
		bat_thu_1_hien_tai()


func dat_khoa_chuot(bat: bool, im_lang := false, luu_tuy_chon := false) -> void:
	var khong_pc := OS.has_feature("mobile") or OS.get_name() == "Android" or DisplayServer.get_name() == "headless" or str(RenderingServer.get_current_rendering_method()) in ["mobile", "gl_compatibility"]
	var chan_bat: bool = khong_pc or khoa_cutscene or (_san_dua != null and (bool(_san_dua.get("dang_2_nguoi")) or bool(_san_dua.get("chan_dieu_khien_ui"))))
	var target_bat := bat and not chan_bat
	if luu_tuy_chon and not khong_pc:
		tu_dong_an_tro = bat
	var changed := (khoa_chuot != target_bat) or _alt_tam_mo
	khoa_chuot = target_bat
	_alt_tam_mo = false
	_keo_chuot_trai = false
	_keo_chuot_phai = false
	if target_bat:
		# Cửa sổ 90ms chặn xung OS warp trỏ về tâm (>90px) nhưng không làm trễ thao tác di chuột nhỏ tức thì!
		_capture_guard_until_ms = Time.get_ticks_msec() + 90
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_capture_guard_until_ms = 0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if changed:
		khoa_chuot_doi.emit(khoa_chuot, false)
		if not im_lang and _san_dua and _san_dua.has_signal("trang_thai_doi"):
			if khoa_chuot:
				_san_dua.emit_signal("trang_thai_doi", "Đã ẨN trỏ chuột 360° · Di chuột xoay góc nhìn · [Tab]/[Esc] Hiện lại trỏ · Giữ [Alt] bấm HUD")
			else:
				_san_dua.emit_signal("trang_thai_doi", "Đã HIỆN lại trỏ chuột · Bấm [Tab] hoặc nút [Ẩn trỏ] để ẩn trỏ khi chơi")


## Tự động ẩn trỏ chuột khi bắt đầu chơi (vào đua, đi bộ, dắt bò) nếu người chơi đang bật tùy chọn Ẩn trỏ!
func tu_dong_bat_khoa_chuot() -> void:
	if not tu_dong_an_tro or khoa_chuot:
		return
	if OS.has_feature("mobile") or OS.get_name() == "Android" or DisplayServer.get_name() == "headless" or str(RenderingServer.get_current_rendering_method()) in ["mobile", "gl_compatibility"]:
		return
	if not DisplayServer.window_is_focused():
		return
	if che_do == CheDo.CHUONG_BO:
		return
	dat_khoa_chuot(true, true, false)


func _dat_tam_mo_alt(bat: bool) -> void:
	if not khoa_chuot:
		_alt_tam_mo = false
		return
	if _alt_tam_mo == bat:
		return
	_alt_tam_mo = bat
	_keo_chuot_trai = false
	_keo_chuot_phai = false
	if bat:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_capture_guard_until_ms = Time.get_ticks_msec() + 90
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	khoa_chuot_doi.emit(khoa_chuot, _alt_tam_mo)


func zoom_buoc(delta: float) -> void:
	if che_do == CheDo.THU_3_DI_BO:
		_orbit_dist_tgt = clampf(_orbit_dist_tgt + delta, 2.2, 10.5)
	elif che_do == CheDo.THU_3_LAI_BO:
		_drive_dist_tgt = clampf(_drive_dist_tgt + delta, 3.4, 13.0)
	elif che_do == CheDo.THU_1_DI_BO or che_do == CheDo.THU_1_LAI_BO:
		fov = clampf(fov + delta * 3.5, 52.0, 86.0)
	elif che_do == CheDo.CHUONG_BO:
		_cb_zoom_tgt = clampf(_cb_zoom_tgt + delta * 0.14, 0.65, 1.65)


func can_giua() -> void:
	if che_do == CheDo.THU_3_LAI_BO:
		_drive_yaw_tgt = 0.0
		_drive_pitch_tgt = 0.0
		_drive_dist_tgt = 5.6
	elif che_do == CheDo.THU_1_LAI_BO:
		_fp_yaw_tgt = 0.0
		_fp_pitch_tgt = -0.07
		fov = 68.0
	elif che_do == CheDo.THU_3_DI_BO and is_instance_valid(_nhan_vat):
		_orbit_yaw_tgt = -_nhan_vat.rotation.y
		_orbit_pitch_tgt = -0.22
		_orbit_dist_tgt = 4.3
	elif che_do == CheDo.THU_1_DI_BO and is_instance_valid(_nhan_vat):
		_fp_walk_pitch_tgt = -0.05
		fov = 66.0
	elif che_do == CheDo.CHUONG_BO:
		_cb_yaw_tgt = 0.0
		_cb_pitch_tgt = 0.0
		_cb_zoom_tgt = 1.0
	elif che_do == CheDo.GOC_DAT_SAN:
		_pitch_tgt = -0.14


func ten_che_do_cam() -> String:
	match che_do:
		CheDo.THU_1_DI_BO:
			return "Thứ 1 · Mắt Đi Bộ"
		CheDo.THU_1_LAI_BO:
			return "Thứ 1 · Mắt Nài Bò"
		CheDo.THU_3_DI_BO:
			return "Thứ 3 · Theo Nhân Vật"
		CheDo.THU_3_LAI_BO:
			return "Thứ 3 · Theo Đôi Bò"
		CheDo.CHUONG_BO:
			return "Chuồng Bò · %s" % ten_goc_chuong()
		_:
			if _theo_bo:
				return "Bám Rượt Đuổi"
			return TEN_GOC[posmod(_goc, TEN_GOC.size())]


func dat_goc(i: int) -> void:
	_goc = posmod(i, GOC_MAY.size())
	if che_do == CheDo.CHUONG_BO and is_instance_valid(_chuong_bo):
		_chuong_bo.set("che_do_cutscene", false)
	che_do = CheDo.GOC_DAT_SAN
	_dang_lai = false
	_dong_bo_an_dau()
	# Khi chủ động chọn Flycam (góc 4), tạm chuyển đội bò sang AI nếu đang tự lái để WASD bay tự do được ngay!
	if _goc == 4 and _san_dua != null and not bool(_san_dua.get("dang_di_bo")):
		var doi_b: Node3D = _san_dua.call("doi_cua_nguoi_choi") if _san_dua.has_method("doi_cua_nguoi_choi") else _doi_sau
		if is_instance_valid(doi_b) and bool(doi_b.get("nguoi_choi_lai")):
			doi_b.set("nguoi_choi_lai", false)
			if _san_dua.has_signal("trang_thai_doi"):
				_san_dua.emit_signal("trang_thai_doi", "Flycam 8 Núi · WASD+Space/Q bay · [Tab] Tắt trỏ chuột xoay 360° · [P] Cầm lái lại")
	if not is_inside_tree():
		return
	fov = 56.0
	var g: Array = GOC_MAY[_goc]
	_theo_bo = bool(g[2])
	if _theo_bo:
		_cap_nhat_theo_bo_ai(1.0)
		return
	var p_loc: Vector3 = g[0]
	var t_loc: Vector3 = g[1]
	var p_w: Vector3 = _san_dua.to_global(p_loc) if (_san_dua and _san_dua.is_inside_tree()) else p_loc
	var t_w: Vector3 = _san_dua.to_global(t_loc) if (_san_dua and _san_dua.is_inside_tree()) else t_loc
	global_position = p_w
	var d := (t_w - p_w).normalized()
	_yaw = atan2(d.x, -d.z)
	_pitch = asin(clampf(d.y, -0.99, 0.99))
	_yaw_tgt = _yaw
	_pitch_tgt = _pitch
	_cap_nhat_huong()


func _cap_nhat_huong() -> void:
	global_basis = Basis.from_euler(Vector3(_pitch, -_yaw, 0.0), EULER_ORDER_YXZ)


func _do_cao_mat_dat_cam(wx: float, wz: float) -> float:
	if is_instance_valid(_nhan_vat) and _nhan_vat.has_method("lay_do_cao_mat_dat"):
		return float(_nhan_vat.call("lay_do_cao_mat_dat", wx, wz))
	if is_instance_valid(_ban_do) and _ban_do.has_method("cao_dat"):
		return float(_ban_do.call("cao_dat", wx, wz, 0.0))
	return 0.0


## Spring-arm dò địa hình dọc tia từ pivot ra phía sau camera:
## Khi người chơi ngẩng chuột nhìn lên trời/núi (back_v.y < 0), camera thu ngắn mượt dọc mặt đất thay vì kẹt trần 12°!
func _tinh_khoang_cach_spring_arm(pivot: Vector3, back_v: Vector3, max_dist: float, min_dist: float, clear_h: float) -> float:
	var best_d := max_dist
	# Lấy mẫu 5 điểm dọc tia camera (từ gần đến xa) để tính chính xác sườn dốc bờ đê / sân chùa
	for si in range(1, 6):
		var frac := float(si) / 5.0
		var d_test := lerpf(min_dist, max_dist, frac)
		var pt := pivot + back_v * d_test
		var gy := _do_cao_mat_dat_cam(pt.x, pt.z)
		var min_y := gy + clear_h
		if pt.y < min_y:
			if back_v.y < -0.02:
				var d_hit := (min_y - pivot.y) / back_v.y
				best_d = minf(best_d, clampf(d_hit, min_dist, max_dist))
			else:
				best_d = minf(best_d, d_test * 0.85)
			break
	return clampf(best_d, min_dist, max_dist)


func _ap_dung_xoay_chuot(dx: float, dy_raw: float) -> void:
	var dy := (-dy_raw if dao_truc_y else dy_raw) * ty_le_doc_y
	match che_do:
		CheDo.THU_1_DI_BO:
			_fp_walk_yaw_tgt += dx
			_fp_walk_pitch_tgt = clampf(_fp_walk_pitch_tgt - dy, -1.38, 1.35)
		CheDo.THU_1_LAI_BO:
			_fp_yaw_tgt = clampf(_fp_yaw_tgt + dx, -1.42, 1.42)
			_fp_pitch_tgt = clampf(_fp_pitch_tgt - dy, -1.02, 1.12)
			_fp_idle = 0.0
		CheDo.THU_3_DI_BO:
			_orbit_yaw_tgt += dx
			_orbit_pitch_tgt = clampf(_orbit_pitch_tgt - dy, -1.12, 0.96)
		CheDo.THU_3_LAI_BO:
			_drive_yaw_tgt = wrapf(_drive_yaw_tgt + dx, -PI, PI)
			_drive_pitch_tgt = clampf(_drive_pitch_tgt - dy, -0.82, 1.18)
			_drive_orbit_idle = 0.0
		CheDo.CHUONG_BO:
			_cb_yaw_tgt = clampf(_cb_yaw_tgt + dx, -1.35, 1.35)
			_cb_pitch_tgt = clampf(_cb_pitch_tgt - dy, -0.68, 0.78)
		_:
			_theo_bo = false
			_yaw_tgt += dx
			_pitch_tgt = clampf(_pitch_tgt - dy, -1.48, 1.48)


func _cap_nhat_thu_1_di_bo(he_so: float) -> void:
	if not is_instance_valid(_nhan_vat) or not _nhan_vat.is_inside_tree():
		return
	var eye_w: Vector3 = _nhan_vat.call("vi_tri_mat_global") if _nhan_vat.has_method("vi_tri_mat_global") else (_nhan_vat.global_position + Vector3(0.0, 1.56, 0.0))
	global_position = eye_w if he_so >= 0.99 else global_position.lerp(eye_w, clampf(he_so * 1.4, 0.0, 1.0))
	_yaw = _fp_walk_yaw
	_pitch = _fp_walk_pitch
	_cap_nhat_huong()
	var spd_nv: float = float(_nhan_vat.get("toc_do_ngang")) if _nhan_vat.get("toc_do_ngang") != null else 0.0
	var tgt_fov := 66.0 + clampf((spd_nv - 3.0) * 1.8, 0.0, 6.5)
	fov = lerpf(fov, tgt_fov, he_so * 0.45)


func _cap_nhat_thu_1_lai_bo(he_so: float) -> void:
	var doi: Node3D = _doi_lai if is_instance_valid(_doi_lai) else _doi_sau
	if not is_instance_valid(doi) or not is_instance_valid(doi.cum_bua) or not doi.cum_bua.is_inside_tree():
		return
	var bua_n: Node3D = doi.cum_bua
	var fwd := -bua_n.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 1e-4 else Vector3.FORWARD

	if tu_can_giua and not _keo_chuot_phai and not _keo_chuot_trai and not dang_khoa_chuot_that() and _fp_idle > 2.8:
		_fp_yaw_tgt = lerpf(_fp_yaw_tgt, 0.0, he_so * 0.35)
		_fp_pitch_tgt = lerpf(_fp_pitch_tgt, -0.07, he_so * 0.35)

	var spd: float = float(doi.get("v"))
	var thuc: float = float(doi.get("thuc_xung"))
	var chuan_fx: float = clampf(float(doi.get("thuc_chuan_vua_roi")), 0.0, 1.0)
	var truot_fx: float = 1.0 if float(doi.get("truot_bua_t")) > 0.0 else 0.0
	var eye_pos: Vector3 = doi.call("vi_tri_mat_nai_global") if doi.has_method("vi_tri_mat_nai_global") else (bua_n.global_position + Vector3(0.0, 1.62, 0.0))
	var rung_k := 0.012 * clampf(spd / 10.0, 0.0, 1.3) + truot_fx * 0.022 + chuan_fx * 0.008
	var rung := Vector3(sin(_t_rung * (29.0 if truot_fx > 0.5 else 19.0)), cos(_t_rung * 25.0), 0.0) * rung_k
	global_position = (eye_pos + rung) if he_so >= 0.99 else global_position.lerp(eye_pos + rung, clampf(he_so * 1.35, 0.0, 1.0))

	var base_yaw := atan2(fwd.x, -fwd.z)
	var roll_bua := clampf(-float(doi.get("_bua_roll")) * 0.42 - float(doi.get("_lean_roll")) * 0.25, -0.18, 0.18)
	_yaw = base_yaw + _fp_yaw_off
	_pitch = clampf(_fp_pitch_off + float(doi.get("_bua_pitch")) * 0.25, -1.08, 1.18)
	global_basis = Basis.from_euler(Vector3(_pitch, -_yaw, roll_bua), EULER_ORDER_YXZ)

	var tgt_fov := 68.0 + clampf((spd - 6.5) * 1.6 + thuc * 4.5 + chuan_fx * 2.8, 0.0, 13.0)
	fov = lerpf(fov, tgt_fov, he_so * 0.45)


func _cap_nhat_thu_3_di_bo(he_so: float) -> void:
	if not is_instance_valid(_nhan_vat) or not _nhan_vat.is_inside_tree():
		return
	_orbit_dist = lerpf(_orbit_dist, _orbit_dist_tgt, he_so)
	var cam_rot := Basis.from_euler(Vector3(_orbit_pitch, -_orbit_yaw, 0.0), EULER_ORDER_YXZ)
	var right_v := cam_rot.x
	var back_v := cam_rot.z
	var nv_p := _nhan_vat.global_position
	var land_dip := clampf(float(_nhan_vat.get("_land_crouch")) * 0.45, 0.0, 0.10) if _nhan_vat.get("_land_crouch") != null else 0.0
	var tgt_py := nv_p.y + 1.46 - land_dip
	if not _walk_pivot_init or he_so >= 0.99 or absf(tgt_py - _walk_pivot_y) > 4.0:
		_walk_pivot_y = tgt_py
		_walk_pivot_init = true
	else:
		_walk_pivot_y = lerpf(_walk_pivot_y, tgt_py, clampf(he_so * 1.15, 0.0, 1.0))
	var pivot := Vector3(nv_p.x, _walk_pivot_y, nv_p.z) + right_v * 0.28

	# Spring-arm thu ngắn tức thì khi gặp đất (ngẩng lên trời/núi), nhả ra mượt khi cúi xuống!
	var safe_arm := _tinh_khoang_cach_spring_arm(pivot, back_v, _orbit_dist, 1.65, 0.40)
	if he_so >= 0.99 or safe_arm < _orbit_arm_dist:
		_orbit_arm_dist = safe_arm if he_so >= 0.99 else lerpf(_orbit_arm_dist, safe_arm, clampf(he_so * 1.8, 0.0, 1.0))
	else:
		_orbit_arm_dist = lerpf(_orbit_arm_dist, safe_arm, clampf(he_so * 0.75, 0.0, 1.0))

	var desired := pivot + back_v * _orbit_arm_dist
	var gy := _do_cao_mat_dat_cam(desired.x, desired.z)
	if desired.y < gy + 0.36:
		desired.y = gy + 0.36

	global_position = desired if he_so >= 0.99 else global_position.lerp(desired, clampf(he_so * 1.35, 0.0, 1.0))
	# Giữ chính xác góc quay Lên/Xuống người chơi yêu cầu (không bị ghì xuống khi spring-arm sát đất!)
	_yaw = _orbit_yaw
	_pitch = _orbit_pitch
	_cap_nhat_huong()

	var spd_nv: float = float(_nhan_vat.get("toc_do_ngang")) if _nhan_vat.get("toc_do_ngang") != null else 0.0
	var tgt_fov := 56.0 + clampf((spd_nv - 3.0) * 2.2, 0.0, 7.0)
	fov = lerpf(fov, tgt_fov, he_so)


func _cap_nhat_thu_3_lai_bo(he_so: float) -> void:
	var doi: Node3D = _doi_lai if is_instance_valid(_doi_lai) else _doi_sau
	if not is_instance_valid(doi) or not is_instance_valid(doi.cum_bua) or not doi.cum_bua.is_inside_tree():
		return
	var bua_n: Node3D = doi.cum_bua
	var bo_n: Node3D = doi.cum_bo
	var fwd := -bua_n.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 1e-4 else Vector3.FORWARD

	if tu_can_giua and not _keo_chuot_phai and not _keo_chuot_trai and not dang_khoa_chuot_that() and _drive_orbit_idle > 2.6:
		_drive_yaw_tgt = lerp_angle(_drive_yaw_tgt, 0.0, he_so * 0.42)
		_drive_pitch_tgt = lerpf(_drive_pitch_tgt, 0.0, he_so * 0.42)

	_drive_dist = lerpf(_drive_dist, _drive_dist_tgt, he_so)
	var base_yaw := atan2(fwd.x, -fwd.z)
	var total_yaw := base_yaw + _drive_yaw_off
	var total_pitch := clampf(-0.26 + _drive_pitch_off, -1.08, 0.92)
	var cam_rot := Basis.from_euler(Vector3(total_pitch, -total_yaw, 0.0), EULER_ORDER_YXZ)

	var spd: float = float(doi.get("v"))
	var heave_v: float = absf(float(doi.get("_bua_heave_v"))) if doi.get("_bua_heave_v") != null else 0.0
	var thuc_v: float = float(doi.get("thuc_xung")) if doi.get("thuc_xung") != null else 0.0
	var chuan_v: float = clampf(float(doi.get("thuc_chuan_vua_roi")), 0.0, 1.0)
	var truot_v: float = 1.0 if float(doi.get("truot_bua_t")) > 0.0 else 0.0
	var rung_amp := 0.011 * clampf(spd / 10.0, 0.0, 1.3) + clampf(heave_v * 0.055 + thuc_v * 0.016 + truot_v * 0.026, 0.0, 0.052)
	var rung := Vector3(sin(_t_rung * (27.0 if truot_v > 0.5 else 17.0)), cos(_t_rung * 23.0), 0.0) * rung_amp
	var pivot := bua_n.global_position.lerp(bo_n.global_position, 0.32) + Vector3(0.0, 1.72, 0.0) + cam_rot.x * 0.38

	# Spring-arm cho Góc Thứ 3 Lái Bò: ngẩng chuột lên thu gọn mượt về gần bừa thay vì bị chặn cứng ở +12°!
	var safe_arm := _tinh_khoang_cach_spring_arm(pivot, cam_rot.z, _drive_dist, 2.35, 0.42)
	if he_so >= 0.99 or safe_arm < _drive_arm_dist:
		_drive_arm_dist = safe_arm if he_so >= 0.99 else lerpf(_drive_arm_dist, safe_arm, clampf(he_so * 1.8, 0.0, 1.0))
	else:
		_drive_arm_dist = lerpf(_drive_arm_dist, safe_arm, clampf(he_so * 0.70, 0.0, 1.0))

	var desired := pivot + cam_rot.z * _drive_arm_dist + rung
	var gy := _do_cao_mat_dat_cam(desired.x, desired.z)
	if desired.y < gy + 0.38:
		desired.y = gy + 0.38

	global_position = desired if he_so >= 0.99 else global_position.lerp(desired, clampf(he_so * 1.35, 0.0, 1.0))
	fov = lerpf(fov, 56.0 + clampf((spd - 7.5) * 1.8 + thuc_v * 2.5 + chuan_v * 2.6, 0.0, 12.5), he_so)

	# Hòa trộn thông minh giữa bám đường đua (khi căn giữa) và góc xoay Lên/Xuống tự do (khi người chơi chủ động di chuột!)
	var center_w := (1.0 - smoothstep(0.12, 0.50, absf(_drive_yaw_off))) * (1.0 - smoothstep(0.08, 0.34, absf(_drive_pitch_off)))
	if center_w > 0.01:
		var look_t := pivot + (fwd * 2.2 - Vector3(0.0, 0.22, 0.0))
		var dl := (look_t - global_position).normalized()
		var track_yaw := atan2(dl.x, -dl.z)
		var track_pitch := asin(clampf(dl.y, -0.99, 0.99))
		_yaw = lerp_angle(total_yaw, track_yaw, center_w)
		_pitch = lerpf(total_pitch, track_pitch, center_w)
	else:
		_yaw = total_yaw
		_pitch = total_pitch
	_cap_nhat_huong()


func _cap_nhat_theo_bo_ai(he_so: float) -> void:
	if not is_inside_tree() or not is_instance_valid(_doi_truoc) or not is_instance_valid(_doi_truoc.cum_bo) or not _doi_truoc.cum_bo.is_inside_tree():
		return
	var bo_node: Node3D = _doi_truoc.cum_bo
	var fwd := -bo_node.global_basis.z
	var right := bo_node.global_basis.x
	var muc_tieu_pos := bo_node.global_position + fwd * 6.8 + right * 4.4 + Vector3(0.0, 1.85, 0.0)
	var nhin := bo_node.global_position - fwd * 2.8 + Vector3(0.0, 0.95, 0.0)
	if is_instance_valid(_doi_sau) and is_instance_valid(_doi_sau.cum_bo):
		nhin = bo_node.global_position.lerp(_doi_sau.cum_bo.global_position, 0.34) + Vector3(0.0, 0.92, 0.0)
	global_position = muc_tieu_pos if he_so >= 0.99 else global_position.lerp(muc_tieu_pos, he_so)
	var d := (nhin - global_position).normalized()
	_yaw = atan2(d.x, -d.z)
	_pitch = asin(clampf(d.y, -0.99, 0.99))
	_yaw_tgt = _yaw
	_pitch_tgt = _pitch
	_cap_nhat_huong()


func _cap_nhat_chuong_bo(he_so: float) -> void:
	if not is_instance_valid(_chuong_bo) or not _chuong_bo.is_inside_tree():
		return
	_cb_zoom = lerpf(_cb_zoom, _cb_zoom_tgt, he_so)
	var p_cb: Vector3
	var look_cb: Vector3
	var fov_cb := 44.0
	match _goc_chuong_idx:
		1:
			p_cb = _chuong_bo.to_global(Vector3(-4.6 + sin(_t_rung * 0.30) * 0.45, 1.82, 7.6 + cos(_t_rung * 0.30) * 0.70))
			look_cb = _chuong_bo.call("diem_ach_world").lerp(_chuong_bo.to_global(Vector3(0.2, 0.55, 3.9)), 0.36)
			fov_cb = 42.0
		2:
			var tam_cb: Vector3 = _chuong_bo.call("diem_tam_doi_bo_world")
			p_cb = _chuong_bo.to_global(Vector3(5.2, 1.65, _chuong_bo.to_local(tam_cb).z + 4.2))
			look_cb = tam_cb.lerp(_chuong_bo.call("diem_nai_dat_world"), 0.28)
			fov_cb = 40.0
		3:
			p_cb = _chuong_bo.to_global(Vector3(7.6 + sin(_t_rung * 0.24) * 0.50, 2.02, 8.4))
			look_cb = _chuong_bo.to_global(Vector3(5.3, 1.12, 3.1))
			fov_cb = 43.0
		4:
			p_cb = _chuong_bo.to_global(Vector3(-7.6 + sin(_t_rung * 0.24) * 0.50, 2.28, 9.4))
			look_cb = _chuong_bo.to_global(Vector3(-4.5, 0.92, 2.8))
			fov_cb = 44.0
		_:
			var ang_c := 0.22 + sin(_t_rung * 0.18) * 0.38
			p_cb = _chuong_bo.to_global(Vector3(sin(ang_c) * 11.8, 2.50, 4.4 + cos(ang_c) * 9.0))
			look_cb = _chuong_bo.to_global(Vector3(0.2, 1.32, 3.5))

	# Cho phép xoay chuột lên/xuống & trái/phải quanh điểm ngắm Chuồng Bò + cuộn zoom mượt!
	var off_cb := (p_cb - look_cb) * _cb_zoom
	if absf(_cb_yaw_off) > 0.0005 or absf(_cb_pitch_off) > 0.0005:
		var base_dir := (-off_cb).normalized()
		var b_yaw := atan2(base_dir.x, -base_dir.z) + _cb_yaw_off
		var b_pitch := clampf(asin(clampf(base_dir.y, -0.95, 0.95)) + _cb_pitch_off, -0.95, 0.78)
		var rot_cb := Basis.from_euler(Vector3(b_pitch, -b_yaw, 0.0), EULER_ORDER_YXZ)
		var arm_cb := _tinh_khoang_cach_spring_arm(look_cb, rot_cb.z, off_cb.length(), 2.2, 0.45)
		p_cb = look_cb + rot_cb.z * arm_cb
		_yaw = b_yaw
		_pitch = b_pitch
	else:
		p_cb = look_cb + off_cb
		var gy0 := _do_cao_mat_dat_cam(p_cb.x, p_cb.z)
		if p_cb.y < gy0 + 0.55:
			p_cb.y = gy0 + 0.55
		var d := (look_cb - p_cb).normalized()
		_yaw = atan2(d.x, -d.z)
		_pitch = asin(clampf(d.y, -0.99, 0.99))

	var gy := _do_cao_mat_dat_cam(p_cb.x, p_cb.z)
	if p_cb.y < gy + 0.45:
		p_cb.y = gy + 0.45
	global_position = p_cb if he_so >= 0.99 else global_position.lerp(p_cb, he_so)
	fov = fov_cb if he_so >= 0.99 else lerpf(fov, fov_cb, he_so)
	_cap_nhat_huong()


func _input(e: InputEvent) -> void:
	# Bắt phím [Alt] ở _input để dù đang rê/bấm trên HUD khi thả Alt vẫn nhả sạch trạng thái tạm hiện trỏ!
	if e is InputEventKey:
		var ke_alt := e as InputEventKey
		if ke_alt.keycode == KEY_ALT and not ke_alt.echo and khoa_chuot:
			if khoa_cutscene or (_san_dua != null and ((_san_dua.get("dang_2_nguoi") == true) or (_san_dua.get("chan_dieu_khien_ui") == true))):
				return
			_dat_tam_mo_alt(ke_alt.pressed)


func _unhandled_input(e: InputEvent) -> void:
	if khoa_cutscene:
		_keo_chuot_trai = false
		_keo_chuot_phai = false
		_touch_pts.clear()
		_touch_cam_idx = -1
		_pinch_dist_prev = 0.0
		return
	if _san_dua != null and ((_san_dua.get("dang_2_nguoi") == true) or (_san_dua.get("chan_dieu_khien_ui") == true)):
		_keo_chuot_trai = false
		_keo_chuot_phai = false
		_touch_pts.clear()
		_touch_cam_idx = -1
		_pinch_dist_prev = 0.0
		return
	if e is InputEventJoypadButton and e.pressed:
		var jb: int = (e as InputEventJoypadButton).button_index
		if jb == JOY_BUTTON_LEFT_SHOULDER:
			chuyen_goc_nhin_1_3()
			get_viewport().set_input_as_handled()
		elif jb == JOY_BUTTON_RIGHT_SHOULDER:
			if che_do != CheDo.GOC_DAT_SAN:
				dat_goc(0)
			else:
				dat_goc(_goc + 1)
			get_viewport().set_input_as_handled()
		elif jb == JOY_BUTTON_RIGHT_STICK:
			if che_do != CheDo.GOC_DAT_SAN:
				can_giua()
			else:
				_theo_bo = not _theo_bo
			get_viewport().set_input_as_handled()
		return
	# Cảm ứng đa điểm Android (Note 20 Ultra): vuốt vùng phải xoay Camera 360°, chụm 2 ngón zoom mượt không xung đột cần gạt trái!
	if e is InputEventScreenTouch:
		var st := e as InputEventScreenTouch
		var vp_sz := get_viewport().get_visible_rect().size
		if st.pressed:
			# Bỏ qua vùng cần gạt ảo nửa trái-dưới (x < 42%, y > 28%) để ngón trái điều khiển bò/đi bộ độc lập!
			if st.position.x < vp_sz.x * 0.42 and st.position.y > vp_sz.y * 0.28 and che_do != CheDo.CHUONG_BO:
				return
			_touch_pts[st.index] = st.position
			if _touch_cam_idx == -1:
				_touch_cam_idx = st.index
			if _touch_pts.size() == 2:
				var ks := _touch_pts.keys()
				_pinch_dist_prev = (_touch_pts[ks[0]] as Vector2).distance_to(_touch_pts[ks[1]] as Vector2)
		else:
			_touch_pts.erase(st.index)
			if st.index == _touch_cam_idx:
				_touch_cam_idx = -1
			_pinch_dist_prev = 0.0
		return
	if e is InputEventScreenDrag:
		var sd := e as InputEventScreenDrag
		if _touch_pts.has(sd.index):
			_touch_pts[sd.index] = sd.position
			if _touch_pts.size() >= 2:
				var ks := _touch_pts.keys()
				var d_now := (_touch_pts[ks[0]] as Vector2).distance_to(_touch_pts[ks[1]] as Vector2)
				if _pinch_dist_prev > 10.0:
					var dd := (d_now - _pinch_dist_prev) * 0.012
					if absf(dd) > 0.01:
						zoom_buoc(-dd)
				_pinch_dist_prev = d_now
			elif sd.index == _touch_cam_idx:
				var s_touch := do_nhay_chuot * 1.45
				_ap_dung_xoay_chuot(sd.relative.x * s_touch, sd.relative.y * s_touch)
		return

	if e is InputEventMouseButton:
		if OS.has_feature("mobile") or OS.get_name() == "Android":
			return
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_keo_chuot_phai = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_keo_chuot_trai = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_MIDDLE:
			can_giua()
			get_viewport().set_input_as_handled()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_buoc(-0.55)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_buoc(0.55)
		return

	if e is InputEventMouseMotion:
		if OS.has_feature("mobile") or OS.get_name() == "Android":
			return
		# Chống kẹt xoay camera nếu người chơi thả nút chuột khi con trỏ nằm trên một tấm kính HUD!
		if _keo_chuot_trai and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_keo_chuot_trai = false
		if _keo_chuot_phai and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			_keo_chuot_phai = false
		var dang_xoay := dang_khoa_chuot_that() or _keo_chuot_phai or _keo_chuot_trai
		if not dang_xoay:
			return
		var mm := e as InputEventMouseMotion
		var rel := mm.relative
		# Lọc xung OS warp cực lớn (>90px) ngay trong 90ms đầu sau khi ẩn trỏ chuột
		if _capture_guard_until_ms > 0 and Time.get_ticks_msec() < _capture_guard_until_ms:
			if rel.length_squared() > 90.0 * 90.0:
				return
		# Chặn xung motion bất thường (DPI spike > 220px trong 1 event)
		if rel.length_squared() > 220.0 * 220.0:
			rel = rel.normalized() * 220.0
		_ap_dung_xoay_chuot(rel.x * do_nhay_chuot, rel.y * do_nhay_chuot)
		return

	if e is InputEventKey and e.pressed and not e.echo:
		var kc: int = (e as InputEventKey).keycode
		if che_do == CheDo.CHUONG_BO:
			if kc == KEY_Q:
				doi_goc_chuong(-1)
				get_viewport().set_input_as_handled()
				return
			elif kc == KEY_E:
				doi_goc_chuong(1)
				get_viewport().set_input_as_handled()
				return
			elif kc == KEY_SPACE:
				chuyen_pha_chuong()
				get_viewport().set_input_as_handled()
				return
		if kc == KEY_TAB:
			dat_khoa_chuot(not khoa_chuot, false, true)
			get_viewport().set_input_as_handled()
		elif kc == KEY_ESCAPE and khoa_chuot:
			dat_khoa_chuot(false, false, false)
			get_viewport().set_input_as_handled()
		elif kc == KEY_V:
			chuyen_goc_nhin_1_3()
			get_viewport().set_input_as_handled()
		elif kc == KEY_C:
			if che_do != CheDo.GOC_DAT_SAN:
				dat_goc(0)
			else:
				dat_goc(_goc + 1)
			get_viewport().set_input_as_handled()
		elif kc == KEY_F:
			# Ưu tiên phím [F] để cầm/thả dây mũi dắt bò khi đang ở Chuồng Bò hoặc đứng gần/đang dắt đôi bò!
			var uu_tien_dat := (che_do == CheDo.CHUONG_BO) or (
				_san_dua != null and bool(_san_dua.get("dang_di_bo")) and (
					(_san_dua.has_method("dang_dat_bo_ra_san") and bool(_san_dua.call("dang_dat_bo_ra_san")))
					or (_san_dua.has_method("co_the_dat_bo_chuong") and bool(_san_dua.call("co_the_dat_bo_chuong")))
				)
			)
			if uu_tien_dat and _san_dua != null and _san_dua.has_method("chuyen_doi_dat_bo"):
				_san_dua.call("chuyen_doi_dat_bo")
				get_viewport().set_input_as_handled()
				return
			if che_do != CheDo.GOC_DAT_SAN:
				can_giua()
			else:
				_theo_bo = not _theo_bo
			get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if khoa_cutscene:
		return
	if _san_dua != null and (_san_dua.get("dang_2_nguoi") == true):
		return
	# Đồng bộ an toàn trạng thái chuột & Alt-peek (chống lệch với OS/Wayland/Alt+Tab)
	if _keo_chuot_trai and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_keo_chuot_trai = false
	if _keo_chuot_phai and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_keo_chuot_phai = false
	if _alt_tam_mo and DisplayServer.get_name() != "headless" and not Input.is_key_pressed(KEY_ALT):
		_dat_tam_mo_alt(false)
	if khoa_chuot and not _alt_tam_mo and DisplayServer.get_name() != "headless":
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			dat_khoa_chuot(false, true)

	_t_rung += dt
	var ui_chan: bool = _san_dua != null and (_san_dua.get("chan_dieu_khien_ui") == true)
	# Hỗ trợ cần gạt phải Tay Cầm (Right Stick) xoay góc nhìn Lên/Xuống/Trái/Phải mượt ở mọi chế độ!
	if not ui_chan:
		var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
		var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
		if absf(rx) > 0.16 or absf(ry) > 0.16:
			var jdx := (rx if absf(rx) > 0.16 else 0.0) * 2.1 * dt
			var jdy := (ry if absf(ry) > 0.16 else 0.0) * 1.65 * dt
			_ap_dung_xoay_chuot(jdx, jdy)

	# Làm mượt góc chuột theo tốc độ không phụ thuộc FPS (34 Hz siêu nhạy khi bật, 1:1 khi tắt)
	var real_dt := dt / maxf(Engine.time_scale, 0.05)
	var a_look := (1.0 - exp(-real_dt * 34.0)) if muot_chuot else 1.0
	match che_do:
		CheDo.CHUONG_BO:
			_cb_yaw_off = lerpf(_cb_yaw_off, _cb_yaw_tgt, a_look)
			_cb_pitch_off = lerpf(_cb_pitch_off, _cb_pitch_tgt, a_look)
			_cap_nhat_chuong_bo(1.0 - exp(-dt * 6.5))
			return
		CheDo.THU_1_DI_BO:
			_fp_walk_yaw = lerpf(_fp_walk_yaw, _fp_walk_yaw_tgt, a_look)
			_fp_walk_pitch = lerpf(_fp_walk_pitch, _fp_walk_pitch_tgt, a_look)
			_cap_nhat_thu_1_di_bo(1.0 - exp(-dt * 24.0))
			return
		CheDo.THU_1_LAI_BO:
			_fp_idle += dt
			_fp_yaw_off = lerpf(_fp_yaw_off, _fp_yaw_tgt, a_look)
			_fp_pitch_off = lerpf(_fp_pitch_off, _fp_pitch_tgt, a_look)
			_cap_nhat_thu_1_lai_bo(1.0 - exp(-dt * 24.0))
			return
		CheDo.THU_3_DI_BO:
			_orbit_yaw = lerpf(_orbit_yaw, _orbit_yaw_tgt, a_look)
			_orbit_pitch = lerpf(_orbit_pitch, _orbit_pitch_tgt, a_look)
			_cap_nhat_thu_3_di_bo(1.0 - exp(-dt * 12.5))
			return
		CheDo.THU_3_LAI_BO:
			_drive_orbit_idle += dt
			_drive_yaw_off = lerp_angle(_drive_yaw_off, _drive_yaw_tgt, a_look)
			_drive_pitch_off = lerpf(_drive_pitch_off, _drive_pitch_tgt, a_look)
			_cap_nhat_thu_3_lai_bo(1.0 - exp(-dt * 9.5))
			return

	# GOC_DAT_SAN (Khán giả & Flycam): luôn làm mượt góc xoay chuột lên/xuống mượt ở 60/120Hz!
	if not _theo_bo:
		_yaw = lerpf(_yaw, _yaw_tgt, a_look)
		_pitch = lerpf(_pitch, _pitch_tgt, a_look)
		_cap_nhat_huong()

	# Chặn xung đột phím WASD / Space / Q của Flycam khi đang mở Sảnh/Modal, đi bộ hoặc tự cầm lái đôi bò!
	var dang_dieu_khien_nv := _san_dua != null and bool(_san_dua.get("dang_di_bo"))
	var doi_ban: Node3D = _san_dua.call("doi_cua_nguoi_choi") if (_san_dua and _san_dua.has_method("doi_cua_nguoi_choi")) else _doi_sau
	var dang_tu_lai := is_instance_valid(doi_ban) and bool(doi_ban.get("nguoi_choi_lai"))
	if ui_chan or dang_dieu_khien_nv or dang_tu_lai:
		if _theo_bo:
			_cap_nhat_theo_bo_ai(1.0 - exp(-dt * 7.0))
		return

	var v := Vector3(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_SPACE)) - float(Input.is_key_pressed(KEY_Q)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	var fly_jx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var fly_jy := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if absf(fly_jx) > 0.18:
		v.x += fly_jx
	if absf(fly_jy) > 0.18:
		v.z += fly_jy
	if v != Vector3.ZERO:
		_theo_bo = false
		var nhanh := 4.5 if (Input.is_key_pressed(KEY_SHIFT) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_STICK)) else 1.0
		global_position += global_basis * v.normalized() * toc_do * nhanh * dt
	elif _theo_bo:
		_cap_nhat_theo_bo_ai(1.0 - exp(-dt * 7.0))
