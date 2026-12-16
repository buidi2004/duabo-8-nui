extends Node
## Hệ thống Gameplay Đua Bò Bảy Núi chuẩn luật lễ hội Sene Dolta (Tri Tôn – Tịnh Biên, An Giang):
## - 2 vòng đua truyền thống: Vòng 1 (VÒNG HÔ — giữ sức, chọn làn bùn chắc) + Vòng 2 (VÒNG THẢ — bứt tốc sống còn!).
## - Luật Chạm Bừa đích thực: Đội Đuổi chạm được bừa Đội Dẫn trong Vòng Thả -> THẮNG KNOCKOUT NGAY (kèm slow-mo kịch tính)!
##   Nếu không chạm kịp -> đôi cán vạch đích 2 vòng trước thắng.
## - 3 kỹ năng nài bò: (1) Giữ Thăng Bằng trên bừa khi ôm cua/bùn xóc, (2) Thúc Xà-lul đúng nhịp vàng tăng lực & tiết kiệm sức,
##   (3) Đọc địa hình bùn đặc / nước sâu / rãnh cày để chuyển làn chiến thuật + Ghìm dây cương (S) hồi sức vào cua.

const AmThanh := preload("res://thu_tuc/am_thanh_le_hoi.gd")
const DoiBo := preload("res://thu_tuc/doi_bo.gd")
const Cutscene := preload("res://thu_tuc/cutscene_dien_anh.gd")

enum TrangThai { MENU, DEMO, DEM_NGUOC, DANG_DUA, KET_THUC }
enum DoKho { DE, VUA, KHO }
enum CheDo { DUA_NHANH, MUA_GIAI }

const DO_KHO_TEN := {DoKho.DE: "Xóm Mèo (Dễ)", DoKho.VUA: "Miêu Tiên (Vừa)", DoKho.KHO: "8 Núi (Khó)"}
const DO_KHO_AI_SPEED := {DoKho.DE: 9.05, DoKho.VUA: 9.40, DoKho.KHO: 9.75}
const VONG_GIAI_TEN := ["Tứ Kết Xóm Mèo (1/3)", "Bán Kết Miêu Tiên (2/3)", "Chung Kết 8 Núi (3/3)"]
const SAVE_PATH := "user://mua_giai_thu_tuc.json"

const S_DAN := 44.0
const S_DUOI := 34.5 # Xuất phát so le 9.5m chuẩn luật Sene Dolta!
const KHOANG_CHAM_BUA := 2.45

var trang_thai: TrangThai = TrangThai.MENU
var do_kho: DoKho = DoKho.VUA
var che_do: CheDo = CheDo.MUA_GIAI
var chon_doi_duoi := true # true = cầm lái Đôi Trắng (Đội Đuổi), false = Đôi Vàng (Đội Dẫn)
var _che_do_chup := false

# Tiến trình Mùa Giải Sene Dolta & Chuồng nuôi/huấn luyện đôi bò (Kế hoạch Mục 1)
var vong_giai := 0           # 0 = Tứ kết, 1 = Bán kết, 2 = Chung kết
var so_cup := 0
var diem_hl := 2             # Điểm huấn luyện (thắng +1, Chạm Bừa +2)
var lv_toc := 0              # 0..5 Sức kéo (+3% tốc/cấp)
var lv_ben := 0              # 0..5 Sức bền (+10% hồi sức/cấp)
var lv_bun := 0              # 0..5 Lội bùn & thăng bằng (+10% ổn định/cấp)
var _mm_t := 0.0

var d_dan: DoiBo # Đôi Vàng Bảy Núi (xuất phát trước)
var d_duoi: DoiBo # Đôi Trắng Khmer (xuất phát sau, đuổi chạm bừa)
var am_thanh: AmThanh
var cutscene: Cutscene
var bat_cutscene := true

# Tiến độ đua thực tế (tính theo mét tích lũy)
var _qd_dan := 0.0
var _qd_duoi := 0.0
var _prev_s_dan := S_DAN
var _prev_s_duoi := S_DUOI
var _tg_dua := 0.0
var _dem_nguoc := 3.6
var _dem_so_cu := 4
var _da_bao_vong_tha := false
var _da_chot_xuat_phat := false
var _xuat_phat_hoan_hao := false

# Cơ chế tay nghề nài bò (Thăng bằng + Nhịp thúc xà-lul + Thống kê)
var thang_bang := 0.0        # -1..+1 (nguy hiểm khi |thang_bang| > 0.85)
var _tb_nguy_hiem_t := 0.0
var _truot_bua_t := 0.0
var _nhip_cd := 0.0          # đếm ngược đến cửa sổ vàng thúc chuẩn nhịp
var _nhip_window := 0.0      # > 0 là đang trong cửa sổ vàng thúc chuẩn nhịp!
var _combo_nhip := 0
var _tong_thuc_chuan := 0
var _toc_do_dinh := 0.0
var _slowmo_t := 0.0
var _rung_cam := 0.0
var _fov_bonus := 0.0
var _toast_t := 0.0

# UI Layer & thành phần HUD
var _cl: CanvasLayer
var _panel_menu: PanelContainer
var _panel_ket_qua: PanelContainer
var _hud_root: Control
var _lbl_vong: Label
var _lbl_khoang: Label
var _lbl_thoigian: Label
var _lbl_tocdo: Label
var _lbl_bun: Label
var _lbl_goi_y: Label
var _bar_stamina: ProgressBar
var _bar_nhip: ProgressBar
var _bal_indicator: ColorRect
var _bal_track: ColorRect
var _lbl_giua: Label
var _lbl_toast: Label
var _lbl_demo_hint: Label
var _lbl_kq_title: Label
var _lbl_kq_sub: Label
var _lbl_kq_stats: Label
var _btn_doi_duoi: Button
var _btn_doi_dan: Button
var _btn_kho: Array = []
var _btn_che_do: Array = []
var _btn_hl: Array = []
var _lbl_hl_info: Label
var _btn_dh: Array = []
var _btn_buoi: Array = []
var _btn_kq_chinh: Button
var _minimap: Control


## Widget Minimap hình đường đua oval tối ưu ZERO-ALLOC (cache đường đua + StyleBox 1 lần, chỉ vẽ 2 chấm bò mỗi 30Hz!).
class MinimapOval extends Control:
	var lu: Node
	var _bg_sb: StyleBoxFlat
	var _pts_oval := PackedVector2Array()
	var _sp_dich := Vector2.ZERO
	var _cached_sz := Vector2.ZERO
	var _sx := 1.0
	var _sy := 1.0
	var _c := Vector2.ZERO

	func _cap_nhat_cache() -> void:
		if _bg_sb == null:
			_bg_sb = StyleBoxFlat.new()
			_bg_sb.bg_color = Color(0.048, 0.052, 0.058, 0.74)
			_bg_sb.border_color = Color(1.0, 1.0, 1.0, 0.12)
			_bg_sb.set_border_width_all(1)
			_bg_sb.set_corner_radius_all(5)
		_cached_sz = size
		_c = Vector2(size.x * 0.5, size.y * 0.52)
		_sx = (size.x - 28.0) / 118.0
		_sy = (size.y - 26.0) / 48.0
		_pts_oval.clear()
		var n := 56
		for i in n + 1:
			var p3: Vector3 = lu.d_dan.diem_tai_lan(float(i) / n * lu.d_dan.chu_vi, 0.0)[0]
			_pts_oval.append(Vector2(_c.x + p3.x * _sx, _c.y + p3.z * _sy))
		var sf: Vector3 = lu.d_dan.diem_tai_lan(S_DAN, 0.0)[0]
		_sp_dich = Vector2(_c.x + sf.x * _sx, _c.y + sf.z * _sy)

	func _draw() -> void:
		if lu == null or lu.d_dan == null or lu.d_duoi == null:
			return
		if _pts_oval.is_empty() or _cached_sz != size:
			_cap_nhat_cache()
		draw_style_box(_bg_sb, Rect2(Vector2.ZERO, size))
		draw_polyline(_pts_oval, Color(0.26, 0.24, 0.21, 0.88), 5.0, true)
		draw_polyline(_pts_oval, Color(0.92, 0.90, 0.86, 0.22), 1.0, true)
		draw_line(_sp_dich + Vector2(0, -6), _sp_dich + Vector2(0, 6), Color(0.94, 0.94, 0.90, 0.82), 1.6)
		var p1: Vector3 = lu.d_dan.vi_tri_bo()
		var p2: Vector3 = lu.d_duoi.vi_tri_bo()
		var q1 := Vector2(_c.x + p1.x * _sx, _c.y + p1.z * _sy)
		var q2 := Vector2(_c.x + p2.x * _sx, _c.y + p2.z * _sy)
		var q_ai := q1 if lu.chon_doi_duoi else q2
		var q_pl := q2 if lu.chon_doi_duoi else q1
		draw_circle(q_ai, 3.6, Color(0.76, 0.78, 0.80, 0.90))
		draw_circle(q_pl, 4.2, Color(0.86, 0.73, 0.42, 1.0))
		draw_arc(q_pl, 6.8, 0.0, TAU, 18, Color(0.94, 0.88, 0.68, 0.78), 1.4, true)


func _nap_tien_trinh() -> void:
	if _che_do_chup or not FileAccess.file_exists(SAVE_PATH):
		return
	var txt := FileAccess.get_file_as_string(SAVE_PATH)
	var d: Variant = JSON.parse_string(txt)
	if d is Dictionary:
		vong_giai = clampi(int(d.get("vong_giai", 0)), 0, 2)
		so_cup = maxi(int(d.get("so_cup", 0)), 0)
		diem_hl = maxi(int(d.get("diem_hl", 2)), 0)
		lv_toc = clampi(int(d.get("lv_toc", 0)), 0, 5)
		lv_ben = clampi(int(d.get("lv_ben", 0)), 0, 5)
		lv_bun = clampi(int(d.get("lv_bun", 0)), 0, 5)


func _luu_tien_trinh() -> void:
	if _che_do_chup:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"vong_giai": vong_giai, "so_cup": so_cup, "diem_hl": diem_hl,
			"lv_toc": lv_toc, "lv_ben": lv_ben, "lv_bun": lv_bun,
		}))


func _nang_cap_bo(loai: int) -> void:
	if diem_hl <= 0:
		return
	if loai == 0 and lv_toc < 5:
		lv_toc += 1; diem_hl -= 1
	elif loai == 1 and lv_ben < 5:
		lv_ben += 1; diem_hl -= 1
	elif loai == 2 and lv_bun < 5:
		lv_bun += 1; diem_hl -= 1
	else:
		return
	_luu_tien_trinh()
	if am_thanh:
		am_thanh.phat_thuc_bo(true)
	_cap_nhat_nut_menu()


func khoi_tao(doi_dan: DoiBo, doi_duoi: DoiBo, che_do_chup := false, vao_choi_ngay := false) -> void:
	_che_do_chup = che_do_chup
	d_dan = doi_dan
	d_duoi = doi_duoi
	d_dan.doi_thu = d_duoi
	d_duoi.doi_thu = d_dan
	d_dan.la_doi_sau = false
	d_duoi.la_doi_sau = true
	_nap_tien_trinh()

	am_thanh = AmThanh.new()
	add_child(am_thanh)
	_tao_giao_dien()

	if che_do_chup and not vao_choi_ngay:
		vao_che_do_demo()
	elif vao_choi_ngay:
		vao_tran_chup_pov()
	else:
		mo_menu()


func gan_cutscene(cs: Cutscene) -> void:
	cutscene = cs
	if cutscene and not cutscene.cutscene_ket_thuc.is_connected(_khi_cutscene_xong):
		cutscene.cutscene_ket_thuc.connect(_khi_cutscene_xong)


func an_tat_ca_ui_cutscene() -> void:
	if _panel_menu:
		_panel_menu.visible = false
	if _panel_ket_qua:
		_panel_ket_qua.visible = false
	if _hud_root:
		_hud_root.visible = false
	if _lbl_giua:
		_lbl_giua.visible = false
	if _lbl_toast:
		_lbl_toast.visible = false
	if _lbl_demo_hint:
		_lbl_demo_hint.visible = false


func phat_cutscene_intro_thu_cong() -> void:
	bat_dau_tran_moi(true)


func _khi_cutscene_xong(kieu_int: int) -> void:
	if kieu_int == int(Cutscene.Kieu.INTRO_TRAN_DAU):
		_cap_nhat_hien_thi_ui()
		_lbl_giua.visible = true
		_lbl_giua.text = "CHUẨN BỊ!"
		_lbl_giua.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	elif kieu_int == int(Cutscene.Kieu.VONG_THA_MINI):
		_cap_nhat_hien_thi_ui()
		_hien_thong_bao("VÒNG 2: VÒNG THẢ! THÚC BÒ HẾT TỐC LỰC — CHẠM BỪA LÀ THẮNG!", Color(1.0, 0.78, 0.18), 2.5)
	elif kieu_int == int(Cutscene.Kieu.OUTRO_CHIEN_THANG):
		_cap_nhat_hien_thi_ui()


func vao_tran_chup_pov() -> void:
	bat_dau_tran_moi(false)
	_dem_nguoc = 0.0
	trang_thai = TrangThai.DANG_DUA
	d_dan.cho_xuat_phat = false
	d_duoi.cho_xuat_phat = false
	_qd_dan = d_dan.chu_vi * 1.08
	_qd_duoi = d_duoi.chu_vi * 1.08 - 6.2
	_da_bao_vong_tha = true
	_cap_nhat_toc_do_vong(true)
	d_dan.v = 9.3
	d_duoi.v = 9.9
	_cap_nhat_hien_thi_ui()
	_hien_thong_bao("VÒNG THẢ! ÁP SÁT CHẠM BỪA!", Color(1.0, 0.85, 0.22), 2.5)


func lay_doi_nguoi_choi() -> DoiBo:
	return d_duoi if chon_doi_duoi else d_dan


func lay_doi_ai() -> DoiBo:
	return d_dan if chon_doi_duoi else d_duoi


func dang_o_che_do_choi() -> bool:
	return trang_thai == TrangThai.DEM_NGUOC or trang_thai == TrangThai.DANG_DUA or trang_thai == TrangThai.KET_THUC


func lay_rung_cam() -> float:
	return _rung_cam


func lay_fov_bonus() -> float:
	return _fov_bonus


func mo_menu() -> void:
	Engine.time_scale = 1.0
	trang_thai = TrangThai.MENU
	d_dan.cho_xuat_phat = false
	d_duoi.cho_xuat_phat = false
	d_dan.dat_sau_khi_dua(false)
	d_duoi.dat_sau_khi_dua(false)
	d_dan.nguoi_choi_lai = false
	d_duoi.nguoi_choi_lai = false
	d_dan.toc_do_goc = 9.0
	d_duoi.toc_do_goc = 9.15
	_cap_nhat_hien_thi_ui()


func vao_che_do_demo() -> void:
	Engine.time_scale = 1.0
	trang_thai = TrangThai.DEMO
	d_dan.cho_xuat_phat = false
	d_duoi.cho_xuat_phat = false
	d_dan.dat_sau_khi_dua(false)
	d_duoi.dat_sau_khi_dua(false)
	d_dan.nguoi_choi_lai = false
	d_duoi.nguoi_choi_lai = false
	d_dan.toc_do_goc = 9.0
	d_duoi.toc_do_goc = 9.15
	_cap_nhat_hien_thi_ui()


func bat_dau_tran_moi(phat_intro := true) -> void:
	Engine.time_scale = 1.0
	_slowmo_t = 0.0
	if cutscene and cutscene.dang_chay:
		cutscene.bo_qua()
	trang_thai = TrangThai.DEM_NGUOC
	_dem_nguoc = 3.4
	_dem_so_cu = 4
	_tg_dua = 0.0
	_qd_dan = 0.0
	_qd_duoi = 0.0
	_da_bao_vong_tha = false
	_da_chot_xuat_phat = false
	_xuat_phat_hoan_hao = false
	thang_bang = 0.0
	_tb_nguy_hiem_t = 0.0
	_truot_bua_t = 0.0
	_nhip_cd = 0.8
	_nhip_window = 0.0
	_combo_nhip = 0
	_tong_thuc_chuan = 0
	_toc_do_dinh = 0.0
	_rung_cam = 0.0
	_fov_bonus = 0.0

	if che_do == CheDo.MUA_GIAI:
		do_kho = clampi(vong_giai, 0, 2) as DoKho
	d_dan.s0 = S_DAN
	d_duoi.s0 = S_DUOI
	d_dan.lech_lan = -0.65
	d_duoi.lech_lan = 0.65
	d_dan.dat_lai_xuat_phat(true)
	d_duoi.dat_lai_xuat_phat(true)
	# Làm sạch lớp bùn đầu trận để bùn bám dần trên da bò & áo nài đúng Kế hoạch Mục 4!
	for d: DoiBo in [d_dan, d_duoi]:
		for b in d.bo:
			if is_instance_valid(b):
				b.do_bun_tich_luy = 0.22
	_prev_s_dan = d_dan.s
	_prev_s_duoi = d_duoi.s

	d_dan.nguoi_choi_lai = not chon_doi_duoi
	d_duoi.nguoi_choi_lai = chon_doi_duoi
	lay_doi_ai().do_kho_ai = int(do_kho)
	lay_doi_nguoi_choi().do_kho_ai = 1
	_cap_nhat_toc_do_vong(false)
	if phat_intro and cutscene != null and bat_cutscene and not _che_do_chup:
		an_tat_ca_ui_cutscene()
		var v_boss := vong_giai if che_do == CheDo.MUA_GIAI else int(do_kho)
		cutscene.bat_dau(Cutscene.Kieu.INTRO_TRAN_DAU, lay_doi_nguoi_choi(), lay_doi_ai(), v_boss)
	else:
		_cap_nhat_hien_thi_ui()
		_lbl_giua.visible = true
		_lbl_giua.text = VONG_GIAI_TEN[vong_giai] if che_do == CheDo.MUA_GIAI else "CHUẨN BỊ!"
		_lbl_giua.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))


func _cap_nhat_toc_do_vong(la_vong_tha: bool) -> void:
	var k_vong := 1.0 if la_vong_tha else 0.78 # Vòng Hô giữ tốc ~78%, Vòng Thả mở khóa 100%!
	var ai_spd: float = float(DO_KHO_AI_SPEED[do_kho]) * k_vong
	var pl := lay_doi_nguoi_choi()
	var ai := lay_doi_ai()
	pl.toc_do_goc = 9.65 * k_vong
	ai.toc_do_goc = ai_spd
	# Đồng bộ trực tiếp 3 cấp Huấn Luyện Mùa Giải vào hệ số động lực học Bekker 60Hz của DoiBo!
	pl.he_so_toc_do = 1.0 + float(lv_toc) * 0.035
	pl.he_so_suc_ben = 1.0 + float(lv_ben) * 0.08
	pl.he_so_can_bang = 1.0 + float(lv_bun) * 0.09
	ai.he_so_toc_do = 1.0
	ai.he_so_suc_ben = 1.0
	ai.he_so_can_bang = 1.0


func _hien_thong_bao(txt: String, col := Color(1.0, 0.90, 0.30), dur := 1.6) -> void:
	if _lbl_toast == null:
		return
	_lbl_toast.text = txt
	_lbl_toast.add_theme_color_override("font_color", col)
	_lbl_toast.visible = true
	_toast_t = dur


func _unhandled_input(e: InputEvent) -> void:
	if cutscene != null and cutscene.dang_chay:
		return
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	match e.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if trang_thai == TrangThai.MENU or trang_thai == TrangThai.DEMO or trang_thai == TrangThai.KET_THUC:
				bat_dau_tran_moi()
				get_viewport().set_input_as_handled()
		KEY_P:
			if trang_thai == TrangThai.DEMO or trang_thai == TrangThai.MENU:
				bat_dau_tran_moi()
			else:
				mo_menu()
			get_viewport().set_input_as_handled()
		KEY_ESCAPE:
			if trang_thai == TrangThai.MENU:
				vao_che_do_demo()
			elif trang_thai == TrangThai.DANG_DUA or trang_thai == TrangThai.DEM_NGUOC:
				mo_menu()
			elif trang_thai == TrangThai.KET_THUC:
				mo_menu()
			get_viewport().set_input_as_handled()
		KEY_R:
			if trang_thai == TrangThai.DANG_DUA or trang_thai == TrangThai.KET_THUC or trang_thai == TrangThai.DEM_NGUOC:
				bat_dau_tran_moi(false)
				get_viewport().set_input_as_handled()
		KEY_TAB:
			if trang_thai == TrangThai.MENU or trang_thai == TrangThai.KET_THUC:
				chon_doi_duoi = not chon_doi_duoi
				_cap_nhat_nut_menu()
				if trang_thai == TrangThai.KET_THUC:
					bat_dau_tran_moi()
				get_viewport().set_input_as_handled()
		KEY_M:
			if am_thanh:
				var on := am_thanh.bat_tat_tieng()
				_hien_thong_bao("ÂM THANH: BẬT" if on else "ÂM THANH: TẮT", Color(0.85, 0.92, 1.0), 1.0)
		KEY_SPACE:
			if trang_thai == TrangThai.DEM_NGUOC and not _da_chot_xuat_phat:
				_da_chot_xuat_phat = true
				if _dem_nguoc < 0.35:
					_xuat_phat_hoan_hao = true
					_rung_cam = 0.28
					if am_thanh:
						am_thanh.phat_thuc_bo(true)
					_hien_thong_bao("XUẤT PHÁT HOÀN HẢO! +20% ĐÀ", Color(0.35, 1.0, 0.55), 1.8)
				else:
					_hien_thong_bao("HƠI SỚM! ĐỢI CÒNG THẢ BÒ", Color(1.0, 0.55, 0.35), 1.0)
			elif trang_thai == TrangThai.DANG_DUA and _truot_bua_t <= 0.0:
				_xu_ly_thuc_nhip()


func _xu_ly_thuc_nhip() -> void:
	var pl := lay_doi_nguoi_choi()
	if pl.suc_ben <= 0.17:
		_hien_thong_bao("BÒ MỆT! GIỮ [S] HỒI SỨC", Color(1.0, 0.38, 0.30), 1.0)
		return
	if _nhip_window > 0.0:
		# Thúc đúng nhịp vàng -> bứt tốc có quán tính theo sức bền thực, hoàn sức bền & kích hoạt cửa sổ nhịp DoiBo!
		_combo_nhip += 1
		_tong_thuc_chuan += 1
		_nhip_window = 0.0
		_nhip_cd = 0.92
		var boost_dv := (0.95 + 0.45 * pl.suc_ben) * (1.0 + float(lv_toc) * 0.025)
		pl.v = minf(pl.v + boost_dv, pl.toc_do_goc * pl.he_so_toc_do * 1.32)
		pl.suc_ben = minf(pl.suc_ben + 0.085 * pl.he_so_suc_ben, 1.0)
		pl.thuc_xung = maxf(pl.thuc_xung, 1.05)
		pl.thuc_chuan_vua_roi = maxf(pl.thuc_chuan_vua_roi, 1.15)
		_rung_cam = maxf(_rung_cam, 0.24)
		_fov_bonus = maxf(_fov_bonus, 6.5)
		if am_thanh:
			am_thanh.phat_thuc_bo(true)
		_hien_thong_bao("THÚC CHUẨN NHỊP x%d! (+LỰC)" % _combo_nhip, Color(1.0, 0.88, 0.25), 1.1)
	elif _nhip_cd <= 0.42:
		_combo_nhip = 0
		_nhip_cd = 0.95
		_rung_cam = maxf(_rung_cam, 0.14)
		if am_thanh:
			am_thanh.phat_thuc_bo(false)


func _physics_process(dt: float) -> void:
	if d_dan == null or d_duoi == null:
		return

	# Slow-motion tự hồi về tốc độ thực sau khoảnh khắc Chạm Bừa kịch tính
	if _slowmo_t > 0.0:
		_slowmo_t -= dt / maxf(Engine.time_scale, 0.05)
		if _slowmo_t <= 0.0:
			Engine.time_scale = 1.0

	_rung_cam = maxf(_rung_cam - dt * 1.4, 0.0)

	if trang_thai == TrangThai.DEM_NGUOC:
		# Trong lúc phát Cutscene Intro: giữ yên đôi bò tại vạch xuất phát (dậm móng, thở căng thẳng 0.28), chưa chạy đếm ngược 3-2-1!
		if cutscene != null and cutscene.dang_chay:
			d_dan.cang_thang_xuat_phat = 0.28
			d_duoi.cang_thang_xuat_phat = 0.28
			_prev_s_dan = d_dan.s
			_prev_s_duoi = d_duoi.s
			return
		# Cập nhật sẵn đầy đủ HUD (0 km/h, 100% sức bền, thăng bằng giữa, Vòng 1/2) để khung HUD KHÔNG bao giờ rỗng lúc 3-2-1!
		_cap_nhat_hud(lay_doi_nguoi_choi(), 0.0, S_DAN - S_DUOI, false)
		# DoiBo đã khóa cho_xuat_phat = true sạch sẽ; tăng dần độ căng thẳng co người chuẩn bị phóng theo nhịp 3-2-1!
		var tens := clampf(1.0 - _dem_nguoc / 3.4, 0.25, 1.0)
		d_dan.cang_thang_xuat_phat = tens
		d_duoi.cang_thang_xuat_phat = tens
		_prev_s_dan = d_dan.s
		_prev_s_duoi = d_duoi.s

		_dem_nguoc -= dt
		var so := int(ceil(_dem_nguoc))
		if so != _dem_so_cu and so >= 1 and so <= 3:
			_dem_so_cu = so
			_lbl_giua.text = "%d" % so
			_lbl_giua.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28))
			if am_thanh:
				am_thanh.phat_trong(false)
		if _dem_nguoc <= 0.0:
			trang_thai = TrangThai.DANG_DUA
			d_dan.cho_xuat_phat = false
			d_duoi.cho_xuat_phat = false
			d_dan.cang_thang_xuat_phat = 0.0
			d_duoi.cang_thang_xuat_phat = 0.0
			_lbl_giua.text = "THẢ BÒ!"
			_lbl_giua.add_theme_color_override("font_color", Color(0.32, 1.0, 0.48))
			_hien_thong_bao("VÒNG 1: VÒNG HÔ — GIỮ SỨC & CHỌN LÀN BÙN CHẮC!", Color(0.95, 0.92, 0.65), 2.4)
			# Xuất phát tự nhiên từ đứng yên -> bước đạp đầu nặng -> kiệu -> phi (KHÔNG dịch chuyển tốc độ 0 -> 4.2 m/s trong 1 khung!)
			d_dan.v = maxf(d_dan.v, 0.65)
			d_duoi.v = maxf(d_duoi.v, 0.65)
			d_dan.thuc_xung = maxf(d_dan.thuc_xung, 0.72)
			d_duoi.thuc_xung = maxf(d_duoi.thuc_xung, 0.72)
			if _xuat_phat_hoan_hao:
				var pl_go := lay_doi_nguoi_choi()
				pl_go.v = maxf(pl_go.v, 1.45)
				pl_go.thuc_xung = 1.25
				_xuat_phat_hoan_hao = false
			if am_thanh:
				am_thanh.phat_xuat_phat()
			_cap_nhat_hien_thi_ui()
		return

	if trang_thai != TrangThai.DANG_DUA:
		if am_thanh:
			am_thanh.dat_trang_thai_nen(0.25, 0.4, 0.15, false)
		return

	_tg_dua += dt
	if _tg_dua > 1.05 and _lbl_giua.visible:
		_lbl_giua.visible = false

	# 1) Cập nhật quãng đường tích lũy thực của 2 đội
	var ds1 := fposmod(d_dan.s - _prev_s_dan, d_dan.chu_vi)
	if ds1 > d_dan.chu_vi * 0.5:
		ds1 = 0.0
	var ds2 := fposmod(d_duoi.s - _prev_s_duoi, d_duoi.chu_vi)
	if ds2 > d_duoi.chu_vi * 0.5:
		ds2 = 0.0
	_qd_dan += ds1
	_qd_duoi += ds2
	_prev_s_dan = d_dan.s
	_prev_s_duoi = d_duoi.s

	var pl := lay_doi_nguoi_choi()
	var pl_qd := _qd_duoi if chon_doi_duoi else _qd_dan
	var la_vong_tha := maxf(_qd_dan, _qd_duoi) >= d_dan.chu_vi

	if la_vong_tha and not _da_bao_vong_tha:
		_da_bao_vong_tha = true
		_cap_nhat_toc_do_vong(true)
		_rung_cam = 0.30
		if am_thanh:
			am_thanh.phat_xuat_phat()
		if cutscene != null and bat_cutscene and not _che_do_chup:
			an_tat_ca_ui_cutscene()
			cutscene.bat_dau(Cutscene.Kieu.VONG_THA_MINI, lay_doi_nguoi_choi(), lay_doi_ai(), vong_giai)
		else:
			_hien_thong_bao("VÒNG 2: VÒNG THẢ! THÚC BÒ HẾT TỐC LỰC — CHẠM BỪA LÀ THẮNG!", Color(1.0, 0.78, 0.18), 2.8)

	# 2) Cập nhật cửa sổ vàng Nhịp Thúc Xà-lul
	if _nhip_cd > 0.0:
		_nhip_cd = maxf(_nhip_cd - dt, 0.0)
		if _nhip_cd <= 0.0:
			_nhip_window = 0.48
	elif _nhip_window > 0.0:
		_nhip_window = maxf(_nhip_window - dt, 0.0)
		if _nhip_window <= 0.0:
			_nhip_cd = 0.55

	# 3) Cơ chế Giữ Thăng Bằng vật lý THẬT: mô-men cắt rãnh cày thực (lay_grad_ranh) + độ cắm răng bừa + lướt nước + ly tâm!
	var steer_in := (1.0 if (Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) else 0.0) \
			- (1.0 if (Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)) else 0.0)
	var ghim := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var mud_k := 1.0 / maxf(pl.he_so_can_bang, 0.5)
	var rut_torque := 0.0
	var san_par := get_parent()
	if san_par != null and san_par.has_method("lay_grad_ranh") and is_instance_valid(pl.cum_bua):
		var tooth_w: Vector3 = pl.cum_bua.to_global(Vector3(0.0, 0.0, -0.10))
		var bp_loc: Vector3 = san_par.to_local(tooth_w)
		var grad: Vector2 = san_par.call("lay_grad_ranh", Vector2(bp_loc.x, bp_loc.z))
		var rt3: Vector3 = san_par.global_basis.inverse() * pl.cum_bua.global_basis.x
		var rt2 := Vector2(rt3.x, rt3.z)
		rt2 = rt2.normalized() if rt2.length_squared() > 1e-6 else Vector2.RIGHT
		rut_torque = clampf(grad.dot(rt2) * 1.65, -0.55, 0.55) * clampf(pl.v / 8.5, 0.0, 1.25) * (0.45 + 0.55 * pl.bua_tooth_pen)
	var hydro_slip := pl.bua_slip_angle * (1.35 + 0.65 * pl.bua_hydroplane)
	var tooth_jolt := sin(_tg_dua * (6.5 + pl.v * 0.45)) * 0.14 * pl.do_lun_ranh_hien_tai * pl.bua_tooth_pen * clampf(pl.v / 9.5, 0.0, 1.15)
	var drift_force := (pl.gia_toc_ngang * 0.105 + hydro_slip + rut_torque + tooth_jolt) * mud_k
	var stab_rate := (3.7 if ghim else 1.85) * pl.he_so_can_bang
	# Người chơi kéo nhẹ ngược chiều lệch (hoặc giữ S ghìm dây) để giữ kim trong vùng xanh!
	thang_bang += (drift_force - steer_in * 1.02 - thang_bang * stab_rate) * dt
	# Chạm sát mép bờ ruộng (|làn| > 3.0) gây rung lệch thăng bằng mạnh!
	if absf(pl.lan_hien_tai) > 3.02:
		thang_bang += signf(pl.lan_hien_tai) * 1.45 * dt
	thang_bang = clampf(thang_bang, -1.0, 1.0)
	# Đồng bộ 1-1 trở lại DoiBo.can_bang để dáng con lắc ngược 34 xương của nài & vận tốc phản hồi ĐÚNG kim thăng bằng!
	pl.can_bang = clampf(1.0 - absf(thang_bang) * 0.78 - (0.34 if _truot_bua_t > 0.0 else 0.0), 0.18, 1.0)

	if _truot_bua_t > 0.0:
		_truot_bua_t -= dt
		pl.v = minf(pl.v, pl.toc_do_goc * 0.64)
	elif absf(thang_bang) > 0.88:
		_tb_nguy_hiem_t += dt
		if _tb_nguy_hiem_t >= 0.62:
			_tb_nguy_hiem_t = 0.0
			_truot_bua_t = 1.15
			thang_bang *= 0.25
			_combo_nhip = 0
			pl.v *= 0.66
			_rung_cam = 0.42
			if am_thanh:
				am_thanh.phat_truot_bua()
			_hien_thong_bao("TRƯỢT CHÂN TRÊN BỪA! GIỮ [S] ỔN ĐỊNH VÀO CUA", Color(1.0, 0.32, 0.25), 1.8)
	else:
		_tb_nguy_hiem_t = maxf(_tb_nguy_hiem_t - dt * 2.0, 0.0)

	# 4) Theo dõi tốc độ đỉnh, FOV động & âm thanh nền lễ hội
	var kmh := pl.v * 3.6
	_toc_do_dinh = maxf(_toc_do_dinh, kmh)
	var tgt_fov := clampf((pl.v - 6.0) * 1.45 + pl.thuc_xung * 5.2, 0.0, 12.5)
	_fov_bonus = lerpf(_fov_bonus, tgt_fov, 1.0 - exp(-dt * 5.0))

	# Khoảng cách thực tế đồng bộ từ va chạm 2D chính xác của DoiBo (khoang_cach_cham_bua = hở mũi bò -> bàn bừa!)
	var p_bo_duoi := d_duoi.vi_tri_bo()
	var p_bua_dan := d_dan.vi_tri_bua()
	var dist_center := Vector2(p_bo_duoi.x - p_bua_dan.x, p_bo_duoi.z - p_bua_dan.z).length()
	var dist_cham := d_duoi.khoang_cach_cham_bua if d_duoi.khoang_cach_cham_bua < 90.0 else maxf(dist_center - 1.65, 0.0)
	var kich_tinh := clampf(1.0 - dist_cham / 10.0, 0.0, 1.0)
	if am_thanh:
		am_thanh.dat_trang_thai_nen(pl.v / 9.5, clampf((pl.do_sau_nuoc_hien_tai + 0.01) / 0.09, 0.0, 1.0), kich_tinh, la_vong_tha)

	# 5) KIỂM TRA ĐIỀU KIỆN THẮNG / THUA CHUẨN LUẬT SENE DOLTA!
	var dich := d_dan.chu_vi * 2.0
	if la_vong_tha:
		# Luật 1: Chạm bừa (Knockout Sene Dolta — ưu tiên va chạm vật lý 2D chính xác từ DoiBo.da_cham_bua_truoc!)
		var vuot_mat := _qd_duoi >= _qd_dan + (S_DAN - S_DUOI) - 0.65
		if d_duoi.da_cham_bua_truoc or dist_cham <= 0.35 or vuot_mat:
			_ket_thuc_tran(true, true)
			return
		# Luật 2: Về đích hết 2 vòng
		if _qd_dan >= dich:
			_ket_thuc_tran(false, false)
			return
		if _qd_duoi >= dich + (S_DAN - S_DUOI):
			_ket_thuc_tran(true, false)
			return

	# Cập nhật HUD 60Hz mượt mà
	_cap_nhat_hud(pl, pl_qd, dist_cham, la_vong_tha)


func _ket_thuc_tran(doi_duoi_thang: bool, do_cham_bua: bool) -> void:
	trang_thai = TrangThai.KET_THUC
	d_dan.nguoi_choi_lai = false
	d_duoi.nguoi_choi_lai = false
	# Chuyển cả 2 đôi sang chế độ SAU KHI ĐUA: thả trớn giảm tốc mượt -> đi bộ hồi sức/diễu hành -> dừng nghỉ thở dốc!
	d_dan.dat_sau_khi_dua(true, not doi_duoi_thang)
	d_duoi.dat_sau_khi_dua(true, doi_duoi_thang)
	var nguoi_choi_thang := (doi_duoi_thang == chon_doi_duoi)
	if do_cham_bua:
		Engine.time_scale = 0.35
		_slowmo_t = 1.25
		_rung_cam = 0.55
	if am_thanh:
		am_thanh.phat_ket_thuc(nguoi_choi_thang)

	var thuong_txt := ""
	if nguoi_choi_thang:
		var pt := 2 if do_cham_bua else 1
		diem_hl += pt
		if che_do == CheDo.MUA_GIAI:
			if vong_giai >= 2:
				so_cup += 1
				vong_giai = 0
				thuong_txt = "  |  VÔ ĐỊCH CÚP 8 NÚI (#%d) +%d Điểm HL!" % [so_cup, pt]
			else:
				vong_giai += 1
				thuong_txt = "  |  Vào %s (+%d Điểm HL)" % [VONG_GIAI_TEN[vong_giai], pt]
		else:
			thuong_txt = "  |  +%d Điểm Huấn Luyện" % pt
		_luu_tien_trinh()
		_lbl_kq_title.text = "CHẠM BỪA! CHIẾN THẮNG TUYỆT ĐỐI!" if do_cham_bua else "CÁN ĐÍCH CHIẾN THẮNG!"
		_lbl_kq_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.22))
		_lbl_kq_sub.text = "Đôi Bò %s thắng lượt Bát Sơn%s" % ["Trắng Mèo Tiên" if chon_doi_duoi else "Vàng 8 Núi", thuong_txt]
	else:
		_lbl_kq_title.text = "BỊ CHẠM BỪA! THUA LƯỢT ĐUA" if do_cham_bua else "ĐỐI THỦ VỀ ĐÍCH TRƯỚC!"
		_lbl_kq_title.add_theme_color_override("font_color", Color(1.0, 0.38, 0.32))
		_lbl_kq_sub.text = "Mẹo: Ghìm [S] khi vào cua bùn sâu & nhấn [SPACE] đúng vùng vàng để bứt phá!"
	if _btn_kq_chinh:
		_btn_kq_chinh.text = ("VÒNG TIẾP [R]" if (che_do == CheDo.MUA_GIAI and nguoi_choi_thang) else "ĐUA LẠI [R]")
	_lbl_kq_stats.text = "Thời gian: %.1fs  |  Đỉnh: %.1f km/h  |  Thúc chuẩn: %d  |  Điểm HL hiện có: %d" % [
		_tg_dua, _toc_do_dinh, _tong_thuc_chuan, diem_hl
	]
	if cutscene != null and bat_cutscene and not _che_do_chup:
		an_tat_ca_ui_cutscene()
		cutscene.bat_dau(Cutscene.Kieu.OUTRO_CHIEN_THANG, lay_doi_nguoi_choi(), lay_doi_ai(), vong_giai, nguoi_choi_thang, do_cham_bua)
	else:
		_cap_nhat_hien_thi_ui()


func _process(dt: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= dt
		if _toast_t <= 0.0 and _lbl_toast:
			_lbl_toast.visible = false
	if _minimap and _minimap.visible:
		_mm_t += dt
		if _mm_t >= 0.033:
			_mm_t = 0.0
			_minimap.queue_redraw()


func _cap_nhat_hud(pl: DoiBo, pl_qd: float, dist_cham: float, la_vong_tha: bool) -> void:
	var vong_txt := "VÒNG 2/2: VÒNG THẢ" if la_vong_tha else "VÒNG 1/2: VÒNG HÔ"
	_lbl_vong.text = "%s  (%d%%)" % [vong_txt, int(clampf(pl_qd / (pl.chu_vi * 2.0) * 100.0, 0.0, 100.0))]
	_lbl_vong.add_theme_color_override("font_color", Color(1.0, 0.82, 0.22) if la_vong_tha else Color(0.92, 0.96, 0.88))

	if la_vong_tha and dist_cham < 4.5:
		_lbl_khoang.text = "CÁCH BỪA: %.1f m — SẮP CHẠM BỪA!" % dist_cham
		_lbl_khoang.add_theme_color_override("font_color", Color(1.0, 0.30, 0.22))
	else:
		var vai := "Đuổi bừa đối thủ" if chon_doi_duoi else "Cách đôi đuổi"
		_lbl_khoang.text = "%s: %.1f m" % [vai, dist_cham]
		_lbl_khoang.add_theme_color_override("font_color", Color(0.95, 0.95, 0.92))

	_lbl_thoigian.text = "Thời gian: %.1fs  |  %s%s" % [
		_tg_dua,
		"Đội Trắng (Đuổi)" if chon_doi_duoi else "Đội Vàng (Dẫn)",
		("  |  " + VONG_GIAI_TEN[vong_giai]) if che_do == CheDo.MUA_GIAI else ""
	]
	_lbl_tocdo.text = "%d km/h" % int(round(pl.v * 3.6))
	var mat_bun_vn := pl.ten_mat_bun()
	mat_bun_vn = mat_bun_vn.replace("Ranh sin ", "Rãnh sình ").replace("Nuoc sau ", "Nước sâu ").replace("Bun sin nhao", "Bùn sình nhão").replace("Go bun dac", "Gò bùn đặc")
	var trang_bua := "Lướt nước" if pl.bua_hydroplane > 0.42 else ("Răng cày sâu" if pl.bua_tooth_pen > 0.76 else "Bám bùn tốt")
	var do_lun_cm := int(round(clampf(pl.do_lun_ranh_hien_tai * 18.5 + maxf(pl.do_sau_nuoc_hien_tai, 0.0) * 28.0, 1.0, 26.0)))
	_lbl_bun.text = "%s (Lún %dcm) · %s · Làn %+.1fm" % [mat_bun_vn, do_lun_cm, trang_bua, pl.lan_hien_tai]

	# Thanh sức bền đôi bò
	_bar_stamina.value = pl.suc_ben * 100.0
	var sb_fill := _bar_stamina.get_theme_stylebox("fill") as StyleBoxFlat
	if sb_fill:
		sb_fill.bg_color = Color(0.84, 0.86, 0.84, 0.90) if pl.suc_ben > 0.45 else (Color(0.88, 0.65, 0.30) if pl.suc_ben > 0.24 else Color(0.88, 0.34, 0.28))

	# Thanh nhịp thúc xà-lul (sáng đồng mờ khi vào cửa sổ thúc chuẩn nhịp)
	if _nhip_window > 0.0:
		_bar_nhip.value = 100.0
		_lbl_goi_y.text = "[SPACE] THÚC CHUẨN NHỊP · [A/D] Lái · [S] Ghìm cua"
		_lbl_goi_y.add_theme_color_override("font_color", Color(0.86, 0.73, 0.42))
	else:
		_bar_nhip.value = clampf((1.0 - _nhip_cd) * 100.0, 0.0, 96.0)
		_lbl_goi_y.text = "[A/D] Lái & Thăng bằng · [SPACE] Thúc · [S] Ghìm · [R] Đua lại"
		_lbl_goi_y.add_theme_color_override("font_color", Color(0.56, 0.59, 0.63))

	# Kim thanh Thăng Bằng nài bò
	var tw := _bal_track.size.x
	var px := clampf((thang_bang * 0.5 + 0.5) * (tw - 8.0), 0.0, tw - 8.0)
	_bal_indicator.position.x = px
	_bal_indicator.color = Color(0.92, 0.92, 0.90) if absf(thang_bang) < 0.55 else (Color(0.88, 0.65, 0.30) if absf(thang_bang) < 0.82 else Color(0.88, 0.34, 0.28))


func _cap_nhat_hien_thi_ui() -> void:
	if _panel_menu == null:
		return
	_panel_menu.visible = (trang_thai == TrangThai.MENU)
	_panel_ket_qua.visible = (trang_thai == TrangThai.KET_THUC)
	_hud_root.visible = (trang_thai == TrangThai.DEM_NGUOC or trang_thai == TrangThai.DANG_DUA)
	_lbl_demo_hint.visible = (trang_thai == TrangThai.DEMO)
	if trang_thai != TrangThai.DEM_NGUOC and trang_thai != TrangThai.DANG_DUA:
		_lbl_giua.visible = false
		if _lbl_toast:
			_lbl_toast.visible = false
			_toast_t = 0.0
	if _panel_ket_qua.visible:
		call_deferred("_co_gon_bang_ket_qua")
	_cap_nhat_nut_menu()


func _co_gon_bang_ket_qua() -> void:
	if _panel_ket_qua == null or not _panel_ket_qua.visible:
		return
	_panel_ket_qua.offset_left = -280.0
	_panel_ket_qua.offset_right = 280.0
	_panel_ket_qua.offset_top = 52.0
	_panel_ket_qua.offset_bottom = 52.0
	_panel_ket_qua.size = Vector2(560.0, 0.0)
	_panel_ket_qua.reset_size()


func _ap_style_nut(btn: Button, loai: String) -> void:
	var n_sb := StyleBoxFlat.new()
	var h_sb := StyleBoxFlat.new()
	n_sb.set_corner_radius_all(4)
	h_sb.set_corner_radius_all(4)
	n_sb.set_content_margin_all(7)
	h_sb.set_content_margin_all(7)
	if loai == "chinh":
		n_sb.bg_color = Color(0.66, 0.14, 0.09, 0.96)
		n_sb.border_color = Color(0.98, 0.82, 0.36, 0.98)
		n_sb.set_border_width_all(2)
		h_sb.bg_color = Color(0.80, 0.19, 0.12, 1.0)
		h_sb.border_color = Color(1.0, 0.92, 0.54, 1.0)
		h_sb.set_border_width_all(2)
		btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	elif loai == "chon":
		n_sb.bg_color = Color(0.20, 0.175, 0.12, 0.92)
		n_sb.border_color = Color(0.86, 0.73, 0.42, 0.68)
		n_sb.set_border_width_all(1)
		h_sb.bg_color = Color(0.26, 0.22, 0.145, 0.96)
		h_sb.border_color = Color(0.92, 0.80, 0.50, 0.90)
		h_sb.set_border_width_all(1)
		btn.add_theme_color_override("font_color", Color(0.88, 0.76, 0.46))
	else:
		n_sb.bg_color = Color(0.11, 0.12, 0.135, 0.82)
		n_sb.border_color = Color(1.0, 1.0, 1.0, 0.11)
		n_sb.set_border_width_all(1)
		h_sb.bg_color = Color(0.17, 0.185, 0.205, 0.92)
		h_sb.border_color = Color(1.0, 1.0, 1.0, 0.24)
		h_sb.set_border_width_all(1)
		btn.add_theme_color_override("font_color", Color(0.86, 0.87, 0.85))
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", h_sb)
	btn.add_theme_stylebox_override("focus", n_sb)


func _cap_nhat_nut_menu() -> void:
	if _btn_doi_duoi == null:
		return
	if _btn_che_do.size() == 2:
		_btn_che_do[0].text = ("★ " if che_do == CheDo.MUA_GIAI else "") + "Mùa Giải 8 Núi (%s · Cúp: %d)" % [VONG_GIAI_TEN[vong_giai], so_cup]
		_btn_che_do[1].text = ("★ " if che_do == CheDo.DUA_NHANH else "") + "Đua Nhanh Tự Do"
		_ap_style_nut(_btn_che_do[0], "chon" if che_do == CheDo.MUA_GIAI else "phu")
		_ap_style_nut(_btn_che_do[1], "chon" if che_do == CheDo.DUA_NHANH else "phu")
	_btn_doi_duoi.text = ("✓ " if chon_doi_duoi else "") + "Đôi Trắng Mèo Tiên (Đuổi Chạm Bừa)"
	_btn_doi_dan.text = ("✓ " if not chon_doi_duoi else "") + "Đôi Vàng 8 Núi (Dẫn Về Đích)"
	_ap_style_nut(_btn_doi_duoi, "chon" if chon_doi_duoi else "phu")
	_ap_style_nut(_btn_doi_dan, "chon" if not chon_doi_duoi else "phu")
	for idx in _btn_kho.size():
		var b: Button = _btn_kho[idx]
		var k: DoKho = idx as DoKho
		var active_k := (vong_giai == idx) if che_do == CheDo.MUA_GIAI else (do_kho == k)
		b.text = ("★ " if active_k else "") + DO_KHO_TEN[k]
		b.disabled = (che_do == CheDo.MUA_GIAI)
		_ap_style_nut(b, "chon" if active_k else "phu")
	if _lbl_hl_info:
		_lbl_hl_info.text = "Chuồng bò & Huấn luyện (Điểm HL: %d — Thắng +1, Chạm Bừa +2):" % diem_hl
	if _btn_hl.size() == 3:
		var lv_arr := [lv_toc, lv_ben, lv_bun]
		var ten_arr := ["Sức Kéo", "Sức Bền", "Lội Bùn"]
		for i in 3:
			var bh: Button = _btn_hl[i]
			var lv: int = lv_arr[i]
			bh.text = "%s Lv.%d/5 %s" % [ten_arr[i], lv, "(MAX)" if lv >= 5 else ("(+1)" if diem_hl > 0 else "")]
			bh.disabled = (diem_hl <= 0 or lv >= 5)
			_ap_style_nut(bh, "chon" if (diem_hl > 0 and lv < 5) else "phu")
	var par := get_parent()
	if par and _btn_dh.size() == 4:
		var cur_m := int(par.get("muc"))
		var ten_dh := ["Thấp", "Trung bình", "Cao", "Ultra (SDFGI)"]
		for i in 4:
			_btn_dh[i].text = ("● " if cur_m == i else "") + ten_dh[i]
			_ap_style_nut(_btn_dh[i], "chon" if cur_m == i else "phu")
	if par and _btn_buoi.size() == 3:
		var cur_b := int(par.get("buoi"))
		var ten_b := ["Chiều vàng", "Sáng sớm", "Trưa nắng"]
		for i in 3:
			_btn_buoi[i].text = ("☀ " if cur_b == i else "") + ten_b[i]
			_ap_style_nut(_btn_buoi[i], "chon" if cur_b == i else "phu")


func _style_panel(bg: Color, border := Color(1.0, 1.0, 1.0, 0.12), r := 5) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(r)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	return sb


func _tao_giao_dien() -> void:
	_cl = CanvasLayer.new()
	_cl.layer = 10
	add_child(_cl)

	# ---------------- 1) HUD TRONG TRẬN ----------------
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cl.add_child(_hud_root)

	# Góc trên trái (dưới dòng FPS nhỏ)
	var p_tl := PanelContainer.new()
	p_tl.position = Vector2(14, 44)
	p_tl.add_theme_stylebox_override("panel", _style_panel(Color(0.050, 0.054, 0.060, 0.74), Color(1.0, 1.0, 1.0, 0.11), 5))
	var vb_tl := VBoxContainer.new()
	vb_tl.add_theme_constant_override("separation", 2)
	_lbl_vong = Label.new()
	_lbl_vong.add_theme_font_size_override("font_size", 14)
	_lbl_khoang = Label.new()
	_lbl_khoang.add_theme_font_size_override("font_size", 12)
	_lbl_thoigian = Label.new()
	_lbl_thoigian.add_theme_font_size_override("font_size", 10)
	_lbl_thoigian.add_theme_color_override("font_color", Color(0.66, 0.69, 0.72))
	vb_tl.add_child(_lbl_vong)
	vb_tl.add_child(_lbl_khoang)
	vb_tl.add_child(_lbl_thoigian)
	p_tl.add_child(vb_tl)
	_hud_root.add_child(p_tl)

	# Góc trên phải: Minimap đường đua Oval
	_minimap = MinimapOval.new()
	(_minimap as MinimapOval).lu = self
	_minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_minimap.position = Vector2(-186, 12)
	_minimap.size = Vector2(172, 86)
	_hud_root.add_child(_minimap)

	# Cạnh dưới giữa: Tốc kế + Sức bền + Nhịp xà-lul + Thanh Thăng Bằng (siêu gọn, ít màu mè)
	var p_bot := PanelContainer.new()
	p_bot.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	p_bot.position = Vector2(-240, -116)
	p_bot.custom_minimum_size = Vector2(480, 102)
	p_bot.add_theme_stylebox_override("panel", _style_panel(Color(0.050, 0.054, 0.060, 0.76), Color(1.0, 1.0, 1.0, 0.11), 5))
	var vb_b := VBoxContainer.new()
	vb_b.add_theme_constant_override("separation", 5)

	var hb_top := HBoxContainer.new()
	_lbl_tocdo = Label.new()
	_lbl_tocdo.add_theme_font_size_override("font_size", 24)
	_lbl_tocdo.add_theme_color_override("font_color", Color(0.94, 0.94, 0.92))
	_lbl_tocdo.custom_minimum_size = Vector2(118, 0)
	_lbl_bun = Label.new()
	_lbl_bun.add_theme_font_size_override("font_size", 11)
	_lbl_bun.add_theme_color_override("font_color", Color(0.68, 0.71, 0.74))
	_lbl_bun.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_bun.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb_top.add_child(_lbl_tocdo)
	hb_top.add_child(_lbl_bun)
	vb_b.add_child(hb_top)

	# Hàng thanh Sức bền & Nhịp thúc
	var hb_bars := HBoxContainer.new()
	hb_bars.add_theme_constant_override("separation", 10)
	_bar_stamina = ProgressBar.new()
	_bar_stamina.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar_stamina.custom_minimum_size = Vector2(160, 8)
	_bar_stamina.show_percentage = false
	var st_bg := StyleBoxFlat.new(); st_bg.bg_color = Color(0.03, 0.035, 0.04); st_bg.set_corner_radius_all(2)
	var st_fl := StyleBoxFlat.new(); st_fl.bg_color = Color(0.84, 0.86, 0.84); st_fl.set_corner_radius_all(2)
	_bar_stamina.add_theme_stylebox_override("background", st_bg)
	_bar_stamina.add_theme_stylebox_override("fill", st_fl)

	_bar_nhip = ProgressBar.new()
	_bar_nhip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar_nhip.custom_minimum_size = Vector2(160, 8)
	_bar_nhip.show_percentage = false
	var np_bg := StyleBoxFlat.new(); np_bg.bg_color = Color(0.03, 0.035, 0.04); np_bg.set_corner_radius_all(2)
	var np_fl := StyleBoxFlat.new(); np_fl.bg_color = Color(0.86, 0.73, 0.42); np_fl.set_corner_radius_all(2)
	_bar_nhip.add_theme_stylebox_override("background", np_bg)
	_bar_nhip.add_theme_stylebox_override("fill", np_fl)
	var sweet_zone := ColorRect.new()
	sweet_zone.color = Color(0.86, 0.73, 0.42, 0.24)
	sweet_zone.set_anchors_preset(Control.PRESET_FULL_RECT)
	sweet_zone.anchor_left = 0.82
	sweet_zone.anchor_right = 1.0
	_bar_nhip.add_child(sweet_zone)
	var sweet_tick := ColorRect.new()
	sweet_tick.color = Color(0.95, 0.86, 0.56, 0.85)
	sweet_tick.set_anchors_preset(Control.PRESET_FULL_RECT)
	sweet_tick.anchor_left = 0.82
	sweet_tick.anchor_right = 0.835
	_bar_nhip.add_child(sweet_tick)

	var l_st := Label.new(); l_st.text = "Bền"; l_st.add_theme_font_size_override("font_size", 10); l_st.add_theme_color_override("font_color", Color(0.55, 0.58, 0.62))
	var l_np := Label.new(); l_np.text = "Xà-lul"; l_np.add_theme_font_size_override("font_size", 10); l_np.add_theme_color_override("font_color", Color(0.55, 0.58, 0.62))
	hb_bars.add_child(l_st); hb_bars.add_child(_bar_stamina)
	hb_bars.add_child(l_np); hb_bars.add_child(_bar_nhip)
	vb_b.add_child(hb_bars)

	# Thanh Thăng Bằng trên bừa
	var hb_bal := HBoxContainer.new()
	hb_bal.add_theme_constant_override("separation", 8)
	var l_bal := Label.new(); l_bal.text = "Thăng bằng"; l_bal.add_theme_font_size_override("font_size", 10); l_bal.add_theme_color_override("font_color", Color(0.55, 0.58, 0.62))
	_bal_track = ColorRect.new()
	_bal_track.color = Color(0.03, 0.035, 0.04)
	_bal_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bal_track.custom_minimum_size = Vector2(300, 8)
	var safe_zone := ColorRect.new()
	safe_zone.color = Color(1.0, 1.0, 1.0, 0.10)
	safe_zone.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe_zone.anchor_left = 0.24
	safe_zone.anchor_right = 0.76
	_bal_track.add_child(safe_zone)
	_bal_indicator = ColorRect.new()
	_bal_indicator.color = Color(0.92, 0.92, 0.90)
	_bal_indicator.size = Vector2(8, 8)
	_bal_track.add_child(_bal_indicator)
	hb_bal.add_child(l_bal)
	hb_bal.add_child(_bal_track)
	vb_b.add_child(hb_bal)

	_lbl_goi_y = Label.new()
	_lbl_goi_y.add_theme_font_size_override("font_size", 10)
	_lbl_goi_y.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb_b.add_child(_lbl_goi_y)

	p_bot.add_child(vb_b)
	_hud_root.add_child(p_bot)

	# Đếm ngược lớn & Thông báo sự kiện giữa màn hình
	_lbl_giua = Label.new()
	_lbl_giua.set_anchors_preset(Control.PRESET_CENTER)
	_lbl_giua.position = Vector2(-220, -90)
	_lbl_giua.custom_minimum_size = Vector2(440, 90)
	_lbl_giua.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_giua.add_theme_font_size_override("font_size", 64)
	_lbl_giua.add_theme_constant_override("outline_size", 8)
	_lbl_giua.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.02))
	_lbl_giua.visible = false
	_cl.add_child(_lbl_giua)

	_lbl_toast = Label.new()
	_lbl_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_lbl_toast.position = Vector2(-360, 112)
	_lbl_toast.custom_minimum_size = Vector2(720, 40)
	_lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_toast.add_theme_font_size_override("font_size", 22)
	_lbl_toast.add_theme_constant_override("outline_size", 5)
	_lbl_toast.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02))
	_lbl_toast.visible = false
	_cl.add_child(_lbl_toast)

	# Gợi ý cực gọn ở chế độ xem Demo / Khám phá map
	_lbl_demo_hint = Label.new()
	_lbl_demo_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_lbl_demo_hint.position = Vector2(-240, -34)
	_lbl_demo_hint.custom_minimum_size = Vector2(480, 26)
	_lbl_demo_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_demo_hint.add_theme_font_size_override("font_size", 14)
	_lbl_demo_hint.add_theme_color_override("font_color", Color(1.0, 0.92, 0.52))
	_lbl_demo_hint.text = "Chế độ Demo  |  Nhấn [ENTER] hoặc [P] để VÀO ĐUA BÒ 8 NÚI!"
	_lbl_demo_hint.visible = false
	_cl.add_child(_lbl_demo_hint)

	# ---------------- 2) MENU BẮT ĐẦU: MÙA GIẢI, HUẤN LUYỆN BÒ & CẤU HÌNH ĐỒ HOẠ (KẾ HOẠCH MỤC 1 & 5) ----------------
	_panel_menu = PanelContainer.new()
	_panel_menu.anchor_left = 0.5
	_panel_menu.anchor_right = 0.5
	_panel_menu.anchor_top = 0.64
	_panel_menu.anchor_bottom = 0.64
	_panel_menu.offset_left = -325.0
	_panel_menu.offset_right = 325.0
	_panel_menu.offset_top = -230.0
	_panel_menu.offset_bottom = 230.0
	_panel_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel_menu.custom_minimum_size = Vector2(650, 0)
	_panel_menu.add_theme_stylebox_override("panel", _style_panel(Color(0.048, 0.052, 0.058, 0.90), Color(1.0, 1.0, 1.0, 0.14), 6))
	var vm := VBoxContainer.new()
	vm.add_theme_constant_override("separation", 8)

	var t1 := Label.new()
	t1.text = "ĐUA BÒ 8 NÚI · TỈNH MÈO"
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t1.add_theme_font_size_override("font_size", 26)
	t1.add_theme_color_override("font_color", Color(1.0, 0.86, 0.26))
	var t2 := Label.new()
	t2.text = "Vùng Đất Thần Tiên · Lễ Hội Sương Tiên  |  1 Vòng Hô + 1 Vòng Thả Chạm Bừa"
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t2.add_theme_font_size_override("font_size", 12)
	t2.add_theme_color_override("font_color", Color(0.95, 0.88, 0.74))
	vm.add_child(t1); vm.add_child(t2)

	vm.add_child(HSeparator.new())
	# Chế độ chơi: Mùa Giải Sene Dolta vs Đua Nhanh
	var hb_cd := HBoxContainer.new()
	hb_cd.add_theme_constant_override("separation", 8)
	var b_mg := Button.new(); b_mg.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b_mg.size_flags_stretch_ratio = 1.65
	b_mg.pressed.connect(func(): che_do = CheDo.MUA_GIAI; _cap_nhat_nut_menu())
	var b_dn := Button.new(); b_dn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_dn.pressed.connect(func(): che_do = CheDo.DUA_NHANH; _cap_nhat_nut_menu())
	_btn_che_do = [b_mg, b_dn]
	hb_cd.add_child(b_mg); hb_cd.add_child(b_dn)
	vm.add_child(hb_cd)

	# Chọn đôi bò (2 cột gọn đẹp)
	var hb_doi := HBoxContainer.new()
	hb_doi.add_theme_constant_override("separation", 8)
	_btn_doi_duoi = Button.new(); _btn_doi_duoi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_doi_duoi.pressed.connect(func(): chon_doi_duoi = true; _cap_nhat_nut_menu())
	_btn_doi_dan = Button.new(); _btn_doi_dan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_doi_dan.pressed.connect(func(): chon_doi_duoi = false; _cap_nhat_nut_menu())
	hb_doi.add_child(_btn_doi_duoi); hb_doi.add_child(_btn_doi_dan)
	vm.add_child(hb_doi)

	# Chuồng bò & Huấn luyện đôi bò
	_lbl_hl_info = Label.new()
	_lbl_hl_info.add_theme_font_size_override("font_size", 13)
	_lbl_hl_info.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	vm.add_child(_lbl_hl_info)
	var hb_hl := HBoxContainer.new()
	hb_hl.add_theme_constant_override("separation", 8)
	for i in 3:
		var bh := Button.new()
		bh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx_hl := i
		bh.pressed.connect(func(): _nang_cap_bo(idx_hl))
		_btn_hl.append(bh)
		hb_hl.add_child(bh)
	vm.add_child(hb_hl)

	# Độ khó đối thủ AI
	var hb_dk := HBoxContainer.new()
	hb_dk.add_theme_constant_override("separation", 8)
	for idx in 3:
		var bk := Button.new()
		bk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var d_val: DoKho = idx as DoKho
		bk.pressed.connect(func(): do_kho = d_val; _cap_nhat_nut_menu())
		_btn_kho.append(bk)
		hb_dk.add_child(bk)
	vm.add_child(hb_dk)

	# Cấu hình Đồ hoạ GTX 1650 (F1-F4) & Buổi trong ngày (1-3)
	var hb_dh := HBoxContainer.new()
	hb_dh.add_theme_constant_override("separation", 6)
	var l_dh := Label.new(); l_dh.text = "Đồ hoạ:"; l_dh.add_theme_font_size_override("font_size", 12)
	hb_dh.add_child(l_dh)
	for i in 4:
		var bd := Button.new(); bd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bd.add_theme_font_size_override("font_size", 12)
		var m_idx := i
		bd.pressed.connect(func():
			var par := get_parent()
			if par and par.has_method("ap_dung_do_hoa"):
				par.call("ap_dung_do_hoa", m_idx)
			_cap_nhat_nut_menu()
		)
		_btn_dh.append(bd)
		hb_dh.add_child(bd)
	vm.add_child(hb_dh)

	var hb_bu := HBoxContainer.new()
	hb_bu.add_theme_constant_override("separation", 6)
	var l_bu := Label.new(); l_bu.text = "Ánh sáng:"; l_bu.add_theme_font_size_override("font_size", 12)
	hb_bu.add_child(l_bu)
	for i in 3:
		var bb := Button.new(); bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bb.add_theme_font_size_override("font_size", 12)
		var b_idx := i
		bb.pressed.connect(func():
			var par := get_parent()
			if par and par.has_method("ap_dung_buoi"):
				par.call("ap_dung_buoi", b_idx)
			_cap_nhat_nut_menu()
		)
		_btn_buoi.append(bb)
		hb_bu.add_child(bb)
	vm.add_child(hb_bu)

	var l_hd := Label.new()
	l_hd.text = "[A/D] Lái & thăng bằng · [SPACE] Thúc xà-lul · [S] Ghìm cua · [C] Cam/POV · [K] Cutscene · [M] Tiếng"
	l_hd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l_hd.add_theme_font_size_override("font_size", 11)
	l_hd.add_theme_color_override("font_color", Color(0.86, 0.90, 0.84))
	vm.add_child(l_hd)

	var hb_go := HBoxContainer.new()
	hb_go.add_theme_constant_override("separation", 8)
	var btn_start := Button.new()
	btn_start.text = "BẮT ĐẦU ĐUA NGAY  [ENTER]"
	btn_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_start.size_flags_stretch_ratio = 1.6
	btn_start.custom_minimum_size = Vector2(0, 42)
	btn_start.add_theme_font_size_override("font_size", 16)
	_ap_style_nut(btn_start, "chinh")
	btn_start.pressed.connect(bat_dau_tran_moi)
	var btn_cb := Button.new()
	btn_cb.text = "Chuồng Bò [V]"
	btn_cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_cb.size_flags_stretch_ratio = 0.85
	btn_cb.custom_minimum_size = Vector2(0, 42)
	_ap_style_nut(btn_cb, "chon")
	btn_cb.pressed.connect(func():
		vao_che_do_demo()
		var p := get_parent()
		if p != null and p.has_method("vao_tham_quan_chuong_bo"):
			p.call("vao_tham_quan_chuong_bo")
	)
	var btn_demo := Button.new()
	btn_demo.text = "Bay Map [ESC]"
	btn_demo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_demo.size_flags_stretch_ratio = 0.80
	btn_demo.custom_minimum_size = Vector2(0, 42)
	_ap_style_nut(btn_demo, "phu")
	btn_demo.pressed.connect(vao_che_do_demo)
	hb_go.add_child(btn_start); hb_go.add_child(btn_cb); hb_go.add_child(btn_demo)
	vm.add_child(hb_go)

	_panel_menu.add_child(vm)
	_cl.add_child(_panel_menu)

	# ---------------- 3) BẢNG KẾT QUẢ CHUNG CUỘC (ÔM KHÍT NỘI DUNG ~185px, CĂN GIỮA PHÍA TRÊN ĐỂ THẤY TRỌN ĐÔI BÒ CHIẾN THẮNG!) ----------------
	_panel_ket_qua = PanelContainer.new()
	_panel_ket_qua.anchor_left = 0.5
	_panel_ket_qua.anchor_right = 0.5
	_panel_ket_qua.anchor_top = 0.0
	_panel_ket_qua.anchor_bottom = 0.0
	_panel_ket_qua.offset_left = -280.0
	_panel_ket_qua.offset_right = 280.0
	_panel_ket_qua.offset_top = 52.0
	_panel_ket_qua.offset_bottom = 52.0
	_panel_ket_qua.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel_ket_qua.grow_vertical = Control.GROW_DIRECTION_END
	_panel_ket_qua.custom_minimum_size = Vector2(560, 0)
	_panel_ket_qua.add_theme_stylebox_override("panel", _style_panel(Color(0.048, 0.052, 0.058, 0.90), Color(1.0, 1.0, 1.0, 0.15), 6))
	var vk := VBoxContainer.new()
	vk.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	vk.add_theme_constant_override("separation", 10)
	_lbl_kq_title = Label.new()
	_lbl_kq_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_kq_title.add_theme_font_size_override("font_size", 24)
	_lbl_kq_sub = Label.new()
	_lbl_kq_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_kq_sub.custom_minimum_size = Vector2(520, 0)
	_lbl_kq_sub.autowrap_mode = TextServer.AUTOWRAP_WORD
	_lbl_kq_sub.add_theme_font_size_override("font_size", 15)
	_lbl_kq_stats = Label.new()
	_lbl_kq_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_kq_stats.add_theme_font_size_override("font_size", 14)
	_lbl_kq_stats.add_theme_color_override("font_color", Color(0.92, 0.90, 0.82))
	vk.add_child(_lbl_kq_title); vk.add_child(_lbl_kq_sub); vk.add_child(_lbl_kq_stats)

	var hb_kq := HBoxContainer.new()
	hb_kq.add_theme_constant_override("separation", 10)
	var b_re := Button.new(); b_re.text = "ĐUA LẠI [R]"; b_re.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b_re.custom_minimum_size = Vector2(0, 42)
	_btn_kq_chinh = b_re
	_ap_style_nut(b_re, "chinh")
	b_re.pressed.connect(bat_dau_tran_moi)
	var b_sw := Button.new(); b_sw.text = "ĐỔI ĐỘI [TAB]"; b_sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b_sw.custom_minimum_size = Vector2(0, 42)
	_ap_style_nut(b_sw, "phu")
	b_sw.pressed.connect(func(): chon_doi_duoi = not chon_doi_duoi; bat_dau_tran_moi())
	var b_mn := Button.new(); b_mn.text = "MENU [ESC]"; b_mn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b_mn.custom_minimum_size = Vector2(0, 42)
	_ap_style_nut(b_mn, "phu")
	b_mn.pressed.connect(mo_menu)
	hb_kq.add_child(b_re); hb_kq.add_child(b_sw); hb_kq.add_child(b_mn)
	vk.add_child(hb_kq)
	_panel_ket_qua.add_child(vk)
	_cl.add_child(_panel_ket_qua)
