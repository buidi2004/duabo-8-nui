extends Control
## Bộ điều khiển cảm ứng đa điểm ĐỘC LẬP 100% ĐỦ NÚT ĐỐI CHIẾU BẢN PC (Multi-Touch Native InputEventScreenTouch):
## - Hỗ trợ đồng thời nhiều ngón (`index 0, 1, 2...`): giữ cần gạt trái + bấm/giữ nút phải + xoay/zoom camera không xung đột!
## - ĐỦ 100% nút bản PC:
##   * ĐUA BÒ: Cần gạt lái [A/D] + Gyro, THÚC [Space/W], GHÌM [S], CHỌC T [Q], CHỌC P [X], NÚP GIÓ [Ctrl/8],
##     CỬ CHỈ [4-7: Chào/Mừng/Hô Hây +6%/Gõ gậy], ĐI BỘ [E], GÓC [V].
##   * ĐI BỘ & DẮT BÒ: Cần gạt 360° [WASD] + tự chạy [Shift], DẮT BÒ/THẢ DÂY [F], LÊN BỪA [E], NHẢY [Space],
##     GẬY [Q], LƯỚT [X], CÚI [Ctrl], CHẠY [Shift toggle], CỬ CHỈ [4-8: Chào/Mừng/Lau trán/Múa gậy/Vuốt cổ bò], GÓC [V].
##   * CHUỒNG BÒ [B]: ◀ Góc / Góc ▶ [Q/E], Khóa Pha [Space], Thoát [B].

var san_dua: Node3D
var camera: Camera3D

var gyro_bat := false
var sprint_khoa := false
var _cu_chi_mo := false
var _joy_idx := -1
var _joy_center := Vector2.ZERO
var _joy_knob := Vector2.ZERO
var _joy_vec := Vector2.ZERO
const JOY_RADIUS := 82.0
const JOY_DEADZONE := 0.08

var _box_dua: Control
var _box_di_bo: Control
var _box_chuong_bo: Control
var _panel_cu_chi: PanelContainer
var _hb_cc_dua: HBoxContainer
var _hb_cc_di_bo: HBoxContainer

var _btn_thuc: Button
var _btn_ghim: Button
var _btn_choc_t: Button
var _btn_choc_p: Button
var _btn_nup_gio: Button
var _btn_gyro: Button
var _btn_xuong_bo: Button
var _btn_cam_v: Button
var _btn_cc_dua: Button

var _btn_dat_bo: Button
var _btn_len_bua: Button
var _btn_nhay: Button
var _btn_gay: Button
var _btn_luot: Button
var _btn_cui: Button
var _btn_chay: Button
var _btn_cam_v2: Button
var _btn_cc_di_bo: Button

## Bản đồ đa chạm cho cụm nút tròn: mỗi entry = {btn, parent, hold, on_down, on_up, on_tap, hit_pad}
var _touch_btns: Array[Dictionary] = []
var _btn_fingers := {}         # finger_index (int) -> Dictionary entry
var _last_raw_touch_ms := -99999

var _ui_t := 0.0
var _nhip_vang_prev := false
var _nup_gio_prev := false
var _cui_prev := false
var _di_bo_prev := -1
var _thuc_dang_giu := false
var _ghim_dang_giu := false


func _ready() -> void:
	name = "DieuKhienCamUngMobile"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dung_cum_nut()
	resized.connect(queue_redraw)


func _exit_tree() -> void:
	_reset_all_inputs()


func khoi_tao(san_ref: Node3D, cam_ref: Camera3D) -> void:
	san_dua = san_ref
	camera = cam_ref


func _tao_style_tron(bg: Color, border: Color, rad := 48, bw := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.44)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 2.0)
	sb.content_margin_left = 3
	sb.content_margin_right = 3
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb


func _tao_nut_tron(txt: String, sz: int, bg: Color, border: Color, fsz := 12) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(sz, sz)
	b.size = Vector2(sz, sz)
	b.pivot_offset = Vector2(sz * 0.5, sz * 0.5)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.add_theme_font_size_override("font_size", fsz)
	b.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.92))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.95, 0.78))
	var r := int(sz / 2)
	b.add_theme_stylebox_override("normal", _tao_style_tron(bg, border, r, 2))
	b.add_theme_stylebox_override("hover", _tao_style_tron(bg.lightened(0.10), border, r, 2))
	b.add_theme_stylebox_override("pressed", _tao_style_tron(border.darkened(0.22), Color(1.0, 0.94, 0.72), r, 3))
	return b


func _tao_nut_pill(txt: String, cb: Callable, bg := Color(0.08, 0.11, 0.16, 0.88), border := Color(0.88, 0.76, 0.44, 0.82)) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 38)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	var sb := _tao_style_tron(bg, border, 10, 1)
	sb.content_margin_left = 11
	sb.content_margin_right = 11
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", _tao_style_tron(bg.lightened(0.12), border, 10, 1))
	b.add_theme_stylebox_override("pressed", _tao_style_tron(border.darkened(0.25), Color(1.0, 0.94, 0.72), 10, 2))
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


func _dang_ky_nut_cam_ung(btn: Button, parent_box: Control, la_giu: bool, on_down: Callable, on_up: Callable, on_tap: Callable, hit_pad := 9.0) -> void:
	_touch_btns.append({
		"btn": btn,
		"parent": parent_box,
		"hold": la_giu,
		"on_down": on_down,
		"on_up": on_up,
		"on_tap": on_tap,
		"hit_pad": hit_pad,
	})
	# Fallback click chuột trên desktop (tự bỏ qua nếu vừa có sự kiện InputEventScreenTouch thật trong 260ms -> 0 kích đúp!)
	if la_giu:
		btn.button_down.connect(func() -> void:
			if Time.get_ticks_msec() - _last_raw_touch_ms < 260:
				return
			if on_down.is_valid():
				on_down.call()
		)
		btn.button_up.connect(func() -> void:
			if Time.get_ticks_msec() - _last_raw_touch_ms < 260:
				return
			if on_up.is_valid():
				on_up.call()
		)
	else:
		btn.pressed.connect(func() -> void:
			if Time.get_ticks_msec() - _last_raw_touch_ms < 260:
				return
			if on_tap.is_valid():
				on_tap.call()
		)


func _dung_cum_nut() -> void:
	_touch_btns.clear()

	# ---- 1) CỤM NÚT ĐUA BÒ (GÓC PHẢI DƯỚI — 9 nút tròn chuẩn cung ngón cái, 100% đủ phím PC, khoảng hở >= 14px!) ----
	_box_dua = Control.new()
	_box_dua.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_box_dua.offset_left = -444
	_box_dua.offset_top = -324
	_box_dua.offset_right = -18
	_box_dua.offset_bottom = -16
	_box_dua.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box_dua)

	_btn_thuc = _tao_nut_tron("THÚC\nXÀ-LUL", 108, Color(0.58, 0.14, 0.10, 0.88), Color(0.96, 0.80, 0.36, 0.95), 14)
	_btn_thuc.position = Vector2(312, 190)
	_box_dua.add_child(_btn_thuc)
	_dang_ky_nut_cam_ung(_btn_thuc, _box_dua, true, func() -> void: _dat_lai_thuc(true), func() -> void: _dat_lai_thuc(false), Callable(), 11.0)

	_btn_ghim = _tao_nut_tron("GHÌM", 80, Color(0.08, 0.11, 0.15, 0.86), Color(0.74, 0.80, 0.88, 0.80), 13)
	_btn_ghim.position = Vector2(216, 214)
	_box_dua.add_child(_btn_ghim)
	_dang_ky_nut_cam_ung(_btn_ghim, _box_dua, true, func() -> void: _dat_lai_ghim(true), func() -> void: _dat_lai_ghim(false), Callable(), 10.0)

	_btn_choc_t = _tao_nut_tron("CHỌC\nTRÁI", 64, Color(0.42, 0.22, 0.08, 0.86), Color(0.96, 0.78, 0.34, 0.88), 11)
	_btn_choc_t.position = Vector2(232, 134)
	_box_dua.add_child(_btn_choc_t)
	_dang_ky_nut_cam_ung(_btn_choc_t, _box_dua, false, Callable(), Callable(), func() -> void: _choc_bo_ben(0), 8.0)

	_btn_choc_p = _tao_nut_tron("CHỌC\nPHẢI", 64, Color(0.42, 0.22, 0.08, 0.86), Color(0.96, 0.78, 0.34, 0.88), 11)
	_btn_choc_p.position = Vector2(342, 108)
	_box_dua.add_child(_btn_choc_p)
	_dang_ky_nut_cam_ung(_btn_choc_p, _box_dua, false, Callable(), Callable(), func() -> void: _choc_bo_ben(1), 8.0)

	_btn_nup_gio = _tao_nut_tron("NÚP\nGIÓ", 62, Color(0.08, 0.14, 0.20, 0.84), Color(0.56, 0.82, 0.94, 0.80), 11)
	_btn_nup_gio.position = Vector2(136, 224)
	_box_dua.add_child(_btn_nup_gio)
	_dang_ky_nut_cam_ung(_btn_nup_gio, _box_dua, false, Callable(), Callable(), func() -> void:
		if san_dua == null: return
		var d: Node3D = san_dua.call("doi_cua_nguoi_choi") if san_dua.has_method("doi_cua_nguoi_choi") else null
		if is_instance_valid(d) and d.has_method("chuyen_nup_gio"):
			d.call("chuyen_nup_gio")
			Input.vibrate_handheld(12)
	, 8.0)

	_btn_xuong_bo = _tao_nut_tron("ĐI BỘ", 60, Color(0.10, 0.24, 0.22, 0.84), Color(0.42, 0.86, 0.74, 0.84), 11)
	_btn_xuong_bo.position = Vector2(354, 30)
	_box_dua.add_child(_btn_xuong_bo)
	_dang_ky_nut_cam_ung(_btn_xuong_bo, _box_dua, false, Callable(), Callable(), func() -> void:
		if san_dua and san_dua.has_method("xuong_bo_di_map"):
			_reset_all_inputs()
			san_dua.call("xuong_bo_di_map")
			Input.vibrate_handheld(14)
	, 8.0)

	_btn_cam_v = _tao_nut_tron("GÓC", 56, Color(0.08, 0.10, 0.14, 0.82), Color(0.86, 0.76, 0.48, 0.78), 11)
	_btn_cam_v.position = Vector2(278, 52)
	_box_dua.add_child(_btn_cam_v)
	_dang_ky_nut_cam_ung(_btn_cam_v, _box_dua, false, Callable(), Callable(), func() -> void:
		if camera and camera.has_method("chuyen_goc_nhin_1_3"):
			camera.call("chuyen_goc_nhin_1_3")
			Input.vibrate_handheld(10)
	, 8.0)

	_btn_cc_dua = _tao_nut_tron("CỬ\nCHỈ", 56, Color(0.12, 0.12, 0.18, 0.82), Color(0.88, 0.76, 0.46, 0.78), 11)
	_btn_cc_dua.position = Vector2(206, 62)
	_box_dua.add_child(_btn_cc_dua)
	_dang_ky_nut_cam_ung(_btn_cc_dua, _box_dua, false, Callable(), Callable(), _chuyen_ngan_cu_chi, 8.0)

	_btn_gyro = _tao_nut_tron("GYRO", 56, Color(0.08, 0.10, 0.14, 0.80), Color(0.62, 0.68, 0.76, 0.74), 11)
	_btn_gyro.position = Vector2(154, 144)
	_box_dua.add_child(_btn_gyro)
	_dang_ky_nut_cam_ung(_btn_gyro, _box_dua, false, Callable(), Callable(), _doi_che_do_gyro, 8.0)

	# ---- 2) CỤM NÚT ĐI BỘ & DẮT BÒ RA SÂN (GÓC PHẢI DƯỚI — 9 nút tròn 100% đủ phím PC: F, E, Space, Q, X, Ctrl, Shift, V, 4-8!) ----
	_box_di_bo = Control.new()
	_box_di_bo.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_box_di_bo.offset_left = -444
	_box_di_bo.offset_top = -324
	_box_di_bo.offset_right = -18
	_box_di_bo.offset_bottom = -16
	_box_di_bo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box_di_bo.visible = false
	add_child(_box_di_bo)

	_btn_dat_bo = _tao_nut_tron("DẮT BÒ", 98, Color(0.46, 0.30, 0.08, 0.90), Color(0.98, 0.82, 0.34, 0.95), 14)
	_btn_dat_bo.position = Vector2(316, 196)
	_box_di_bo.add_child(_btn_dat_bo)
	_dang_ky_nut_cam_ung(_btn_dat_bo, _box_di_bo, false, Callable(), Callable(), func() -> void:
		if san_dua and san_dua.has_method("chuyen_doi_dat_bo"):
			san_dua.call("chuyen_doi_dat_bo")
			Input.vibrate_handheld(18)
	, 11.0)

	_btn_len_bua = _tao_nut_tron("LÊN BỪA", 84, Color(0.56, 0.14, 0.10, 0.90), Color(0.98, 0.82, 0.34, 0.95), 13)
	_btn_len_bua.position = Vector2(214, 210)
	_box_di_bo.add_child(_btn_len_bua)
	_dang_ky_nut_cam_ung(_btn_len_bua, _box_di_bo, false, Callable(), Callable(), func() -> void:
		if san_dua and san_dua.has_method("len_bua_lai"):
			_reset_all_inputs()
			san_dua.call("len_bua_lai", true)
			Input.vibrate_handheld(22)
	, 10.0)

	_btn_nhay = _tao_nut_tron("NHẢY", 74, Color(0.10, 0.14, 0.18, 0.84), Color(0.68, 0.78, 0.88, 0.82), 12)
	_btn_nhay.position = Vector2(328, 104)
	_box_di_bo.add_child(_btn_nhay)
	_dang_ky_nut_cam_ung(_btn_nhay, _box_di_bo, false, Callable(), Callable(), func() -> void:
		if san_dua and is_instance_valid(san_dua.get("nguoi_choi")):
			san_dua.get("nguoi_choi").set("ui_nhay", true)
			Input.vibrate_handheld(12)
	, 9.0)

	_btn_gay = _tao_nut_tron("GẬY", 70, Color(0.36, 0.18, 0.10, 0.86), Color(0.94, 0.78, 0.42, 0.88), 12)
	_btn_gay.position = Vector2(232, 126)
	_box_di_bo.add_child(_btn_gay)
	_dang_ky_nut_cam_ung(_btn_gay, _box_di_bo, false, Callable(), Callable(), func() -> void:
		if san_dua and is_instance_valid(san_dua.get("nguoi_choi")) and san_dua.get("nguoi_choi").has_method("kich_hoat_danh_gay"):
			san_dua.get("nguoi_choi").call("kich_hoat_danh_gay")
			Input.vibrate_handheld(14)
	, 9.0)

	_btn_luot = _tao_nut_tron("LƯỚT", 64, Color(0.10, 0.22, 0.26, 0.86), Color(0.48, 0.88, 0.84, 0.84), 11)
	_btn_luot.position = Vector2(136, 222)
	_box_di_bo.add_child(_btn_luot)
	_dang_ky_nut_cam_ung(_btn_luot, _box_di_bo, false, Callable(), Callable(), func() -> void:
		if san_dua and is_instance_valid(san_dua.get("nguoi_choi")) and san_dua.get("nguoi_choi").has_method("kich_hoat_luot"):
			san_dua.get("nguoi_choi").call("kich_hoat_luot")
			Input.vibrate_handheld(14)
	, 8.0)

	_btn_cui = _tao_nut_tron("CÚI", 60, Color(0.08, 0.12, 0.18, 0.84), Color(0.68, 0.76, 0.86, 0.78), 11)
	_btn_cui.position = Vector2(150, 144)
	_box_di_bo.add_child(_btn_cui)
	_dang_ky_nut_cam_ung(_btn_cui, _box_di_bo, false, Callable(), Callable(), func() -> void:
		if san_dua and is_instance_valid(san_dua.get("nguoi_choi")) and san_dua.get("nguoi_choi").has_method("chuyen_cui_thap"):
			san_dua.get("nguoi_choi").call("chuyen_cui_thap")
			Input.vibrate_handheld(10)
	, 8.0)

	_btn_cam_v2 = _tao_nut_tron("GÓC", 58, Color(0.08, 0.10, 0.14, 0.82), Color(0.86, 0.76, 0.48, 0.78), 11)
	_btn_cam_v2.position = Vector2(354, 28)
	_box_di_bo.add_child(_btn_cam_v2)
	_dang_ky_nut_cam_ung(_btn_cam_v2, _box_di_bo, false, Callable(), Callable(), func() -> void:
		if camera and camera.has_method("chuyen_goc_nhin_1_3"):
			camera.call("chuyen_goc_nhin_1_3")
			Input.vibrate_handheld(10)
	, 8.0)

	_btn_cc_di_bo = _tao_nut_tron("CỬ\nCHỈ", 58, Color(0.12, 0.12, 0.18, 0.82), Color(0.88, 0.76, 0.46, 0.78), 11)
	_btn_cc_di_bo.position = Vector2(274, 48)
	_box_di_bo.add_child(_btn_cc_di_bo)
	_dang_ky_nut_cam_ung(_btn_cc_di_bo, _box_di_bo, false, Callable(), Callable(), _chuyen_ngan_cu_chi, 8.0)

	_btn_chay = _tao_nut_tron("CHẠY", 56, Color(0.08, 0.12, 0.16, 0.82), Color(0.68, 0.74, 0.82, 0.74), 11)
	_btn_chay.position = Vector2(204, 62)
	_box_di_bo.add_child(_btn_chay)
	_dang_ky_nut_cam_ung(_btn_chay, _box_di_bo, false, Callable(), Callable(), _doi_khoa_chay, 8.0)

	# ---- 3) NGĂN XỔ CỬ CHỈ & HÔ HÂY / VUỐT CỔ BÒ (GỌN GÀNG, CHỈ HIỆN KHI BẤM "CỬ CHỈ") ----
	_panel_cu_chi = PanelContainer.new()
	_panel_cu_chi.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_panel_cu_chi.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel_cu_chi.offset_left = -220
	_panel_cu_chi.offset_right = 220
	_panel_cu_chi.offset_top = -152
	_panel_cu_chi.offset_bottom = -96
	_panel_cu_chi.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_cu_chi.visible = false
	var sb_cc := _tao_style_tron(Color(0.04, 0.055, 0.085, 0.90), Color(0.92, 0.78, 0.42, 0.82), 12, 1)
	sb_cc.content_margin_left = 10
	sb_cc.content_margin_right = 10
	sb_cc.content_margin_top = 8
	sb_cc.content_margin_bottom = 8
	_panel_cu_chi.add_theme_stylebox_override("panel", sb_cc)
	add_child(_panel_cu_chi)

	var cc_wrap := VBoxContainer.new()
	cc_wrap.add_theme_constant_override("separation", 0)
	_panel_cu_chi.add_child(cc_wrap)

	_hb_cc_dua = HBoxContainer.new()
	_hb_cc_dua.add_theme_constant_override("separation", 6)
	cc_wrap.add_child(_hb_cc_dua)
	for rc in [["Chào", 1], ["Mừng", 2], ["Hô Hây +6%", 3], ["Gõ gậy", 4]]:
		var rid: int = int(rc[1])
		var cb_r := func() -> void:
			if san_dua:
				var d: Node3D = san_dua.call("doi_cua_nguoi_choi") if san_dua.has_method("doi_cua_nguoi_choi") else null
				if is_instance_valid(d) and d.has_method("kich_hoat_cu_chi"):
					d.call("kich_hoat_cu_chi", rid)
					Input.vibrate_handheld(12)
			_cu_chi_mo = false
			_panel_cu_chi.visible = false
		var b_r := _tao_nut_pill(String(rc[0]), Callable())
		_hb_cc_dua.add_child(b_r)
		_dang_ky_nut_cam_ung(b_r, _panel_cu_chi, false, Callable(), Callable(), cb_r, 6.0)

	_hb_cc_di_bo = HBoxContainer.new()
	_hb_cc_di_bo.add_theme_constant_override("separation", 6)
	_hb_cc_di_bo.visible = false
	cc_wrap.add_child(_hb_cc_di_bo)
	for wc in [["Chào", 1], ["Mừng", 2], ["Lau trán", 3], ["Múa gậy", 4], ["Vuốt cổ bò", 5]]:
		var wid: int = int(wc[1])
		var cb_w := func() -> void:
			if san_dua and is_instance_valid(san_dua.get("nguoi_choi")) and san_dua.get("nguoi_choi").has_method("kich_hoat_cu_chi"):
				san_dua.get("nguoi_choi").call("kich_hoat_cu_chi", wid)
				Input.vibrate_handheld(12)
			_cu_chi_mo = false
			_panel_cu_chi.visible = false
		var b_w := _tao_nut_pill(String(wc[0]), Callable())
		_hb_cc_di_bo.add_child(b_w)
		_dang_ky_nut_cam_ung(b_w, _panel_cu_chi, false, Callable(), Callable(), cb_w, 6.0)

	# ---- 4) THANH THAM QUAN CHUỒNG BÒ 5 GÓC + NÚT XUỐNG DẮT BÒ RA SÂN NỔI BẬT (CHỈ HIỆN KHI ĐANG THĂM CHUỒNG BÒ!) ----
	_box_chuong_bo = HBoxContainer.new()
	_box_chuong_bo.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_box_chuong_bo.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_box_chuong_bo.offset_left = -540
	_box_chuong_bo.offset_right = -24
	_box_chuong_bo.offset_top = -74
	_box_chuong_bo.offset_bottom = -22
	_box_chuong_bo.add_theme_constant_override("separation", 8)
	_box_chuong_bo.visible = false
	add_child(_box_chuong_bo)

	_box_chuong_bo.add_child(_tao_nut_pill("★ Dắt bò ra sân", func() -> void:
		if san_dua and san_dua.has_method("bat_dau_dat_bo_chuong"):
			san_dua.call("bat_dau_dat_bo_chuong")
	, Color(0.56, 0.34, 0.06, 0.95), Color(1.0, 0.86, 0.36, 0.98)))
	_box_chuong_bo.add_child(_tao_nut_pill("◀ Góc", func() -> void:
		if camera and camera.has_method("doi_goc_chuong"):
			camera.call("doi_goc_chuong", -1)
	))
	_box_chuong_bo.add_child(_tao_nut_pill("Góc ▶", func() -> void:
		if camera and camera.has_method("doi_goc_chuong"):
			camera.call("doi_goc_chuong", 1)
	))
	_box_chuong_bo.add_child(_tao_nut_pill("Đổi pha", func() -> void:
		if camera and camera.has_method("chuyen_pha_chuong"):
			camera.call("chuyen_pha_chuong")
	))
	_box_chuong_bo.add_child(_tao_nut_pill("Thoát", func() -> void:
		if camera and camera.has_method("thoat_chuong_bo"):
			camera.call("thoat_chuong_bo")
	, Color(0.46, 0.12, 0.10, 0.90), Color(0.98, 0.80, 0.36, 0.92)))


func _choc_bo_ben(ox_idx: int) -> void:
	if san_dua == null:
		return
	var d: Node3D = san_dua.call("doi_cua_nguoi_choi") if san_dua.has_method("doi_cua_nguoi_choi") else null
	if is_instance_valid(d):
		if not (d.get("nguoi_choi_lai") == true):
			d.set("nguoi_choi_lai", true)
		if d.has_method("kich_hoat_thuc_chuot"):
			d.call("kich_hoat_thuc_chuot", ox_idx)
		Input.vibrate_handheld(14)


func _chuyen_ngan_cu_chi() -> void:
	_cu_chi_mo = not _cu_chi_mo
	if _panel_cu_chi:
		_panel_cu_chi.visible = _cu_chi_mo
		_panel_cu_chi.reset_size()
	Input.vibrate_handheld(10)


func _doi_khoa_chay() -> void:
	sprint_khoa = not sprint_khoa
	var col_b := Color(1.0, 0.84, 0.32, 0.96) if sprint_khoa else Color(0.68, 0.74, 0.82, 0.74)
	var col_bg := Color(0.36, 0.24, 0.08, 0.90) if sprint_khoa else Color(0.08, 0.12, 0.16, 0.82)
	_btn_chay.add_theme_stylebox_override("normal", _tao_style_tron(col_bg, col_b, 27, 2))
	Input.vibrate_handheld(10)


func _doi_che_do_gyro() -> void:
	gyro_bat = not gyro_bat
	var col_b := Color(0.95, 0.78, 0.30, 0.95) if gyro_bat else Color(0.62, 0.68, 0.76, 0.74)
	var col_bg := Color(0.32, 0.24, 0.08, 0.88) if gyro_bat else Color(0.08, 0.10, 0.14, 0.80)
	_btn_gyro.add_theme_stylebox_override("normal", _tao_style_tron(col_bg, col_b, 27, 2))
	Input.vibrate_handheld(12)
	if san_dua and san_dua.has_signal("trang_thai_doi"):
		san_dua.emit_signal("trang_thai_doi", "Lái nghiêng máy (Gyro): BẬT" if gyro_bat else "Lái nghiêng máy (Gyro): TẮT")


func _dat_lai_thuc(bat: bool) -> void:
	_thuc_dang_giu = bat
	if san_dua == null:
		return
	if bat and int(san_dua.get("trang_thai_dua")) == 1 and san_dua.has_method("_xu_ly_xuat_phat_hoan_hao"):
		san_dua.call("_xu_ly_xuat_phat_hoan_hao")
		Input.vibrate_handheld(24)
		return
	var d: Node3D = san_dua.call("doi_cua_nguoi_choi") if san_dua.has_method("doi_cua_nguoi_choi") else null
	if is_instance_valid(d):
		if bat and not (d.get("nguoi_choi_lai") == true):
			d.set("nguoi_choi_lai", true)
		d.set("ui_thuc", bat)
		if bat:
			# Bật bộ đệm 0.16s chống rớt chạm nhanh (tap 20-40ms trên màn 120Hz vẫn ăn chuẩn Nhịp Vàng!)
			if d.has_method("kich_hoat_thuc_chuot"):
				d.call("kich_hoat_thuc_chuot", -1)
			Input.vibrate_handheld(16)


func _dat_lai_ghim(bat: bool) -> void:
	_ghim_dang_giu = bat
	if san_dua == null:
		return
	var d: Node3D = san_dua.call("doi_cua_nguoi_choi") if san_dua.has_method("doi_cua_nguoi_choi") else null
	if is_instance_valid(d):
		if bat and not (d.get("nguoi_choi_lai") == true):
			d.set("nguoi_choi_lai", true)
		d.set("ui_ghim", bat)


func _to_local_touch(vp_pos: Vector2) -> Vector2:
	# Dùng get_global_transform() (tọa độ canvas thuần, KHÔNG nhân lặp viewport stretch scale trên 720p/1440p WQHD+!)
	return get_global_transform().affine_inverse() * vp_pos


func _tim_nut_tai_diem(vp_pos: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d2 := INF
	for entry in _touch_btns:
		var pbox: Control = entry["parent"]
		var btn: Button = entry["btn"]
		if not is_instance_valid(pbox) or not pbox.visible or not is_instance_valid(btn) or not btn.is_visible_in_tree():
			continue
		var r := btn.get_global_rect().grow(float(entry["hit_pad"]))
		if r.has_point(vp_pos):
			var c := btn.get_global_rect().get_center()
			var d2 := vp_pos.distance_squared_to(c)
			if d2 < best_d2:
				best_d2 = d2
				best = entry
	return best


func _input(e: InputEvent) -> void:
	if not visible or san_dua == null:
		return
	var dang_cb: bool = (camera != null and camera.has_method("dang_o_chuong_bo") and camera.call("dang_o_chuong_bo") == true)
	if dang_cb:
		return
	if (san_dua.get("chan_dieu_khien_ui") == true) or (san_dua.has_method("dang_cutscene") and san_dua.call("dang_cutscene") == true):
		_reset_all_inputs()
		return
	var cur_sz := size
	if cur_sz.x < 64.0 or cur_sz.y < 64.0:
		cur_sz = get_viewport_rect().size

	if e is InputEventScreenTouch:
		var st := e as InputEventScreenTouch
		_last_raw_touch_ms = Time.get_ticks_msec()
		if st.pressed:
			# 1) Bắt nút tròn cụm phải ĐỘC LẬP theo st.index (hỗ trợ đa chạm thật cùng lúc giữ cần gạt trái!)
			var hit := _tim_nut_tai_diem(st.position)
			if not hit.is_empty():
				_btn_fingers[st.index] = hit
				var btn_h: Button = hit["btn"]
				btn_h.pivot_offset = btn_h.size * 0.5
				btn_h.scale = Vector2(0.92, 0.92)
				if bool(hit["hold"]):
					var cb_d: Callable = hit["on_down"]
					if cb_d.is_valid():
						cb_d.call()
				else:
					var cb_t: Callable = hit["on_tap"]
					if cb_t.is_valid():
						cb_t.call()
				get_viewport().set_input_as_handled()
				return

			# 2) Cần gạt ảo nửa trái-dưới (quy đổi chuẩn tọa độ cục bộ dưới Safe-Area, né trọn cụm Minimap + Thanh nhanh trên trái!)
			var lp := _to_local_touch(st.position)
			if _joy_idx == -1 and lp.x >= -12.0 and lp.x < cur_sz.x * 0.44 and lp.y > cur_sz.y * 0.36:
				_joy_idx = st.index
				_joy_center = Vector2(
					clampf(lp.x, JOY_RADIUS + 18.0, cur_sz.x * 0.42),
					clampf(lp.y, cur_sz.y * 0.38, cur_sz.y - JOY_RADIUS - 18.0)
				)
				_joy_knob = _joy_center
				_joy_vec = Vector2.ZERO
				queue_redraw()
				get_viewport().set_input_as_handled()
				return
		else:
			if _btn_fingers.has(st.index):
				var rel: Dictionary = _btn_fingers[st.index]
				_btn_fingers.erase(st.index)
				var btn_r: Button = rel["btn"]
				if is_instance_valid(btn_r):
					btn_r.scale = Vector2.ONE
				if bool(rel["hold"]):
					var cb_u: Callable = rel["on_up"]
					if cb_u.is_valid():
						cb_u.call()
				get_viewport().set_input_as_handled()
				return
			if st.index == _joy_idx:
				_reset_joy()
				get_viewport().set_input_as_handled()
				return

	elif e is InputEventScreenDrag:
		var sd := e as InputEventScreenDrag
		if _btn_fingers.has(sd.index):
			get_viewport().set_input_as_handled()
			return
		if sd.index == _joy_idx:
			var lp_d := _to_local_touch(sd.position)
			var delta := lp_d - _joy_center
			var len_d := delta.length()
			if len_d > JOY_RADIUS:
				delta = delta * (JOY_RADIUS / len_d)
			_joy_knob = _joy_center + delta
			_joy_vec = delta / JOY_RADIUS
			queue_redraw()
			get_viewport().set_input_as_handled()
			return


func _reset_joy() -> void:
	if _joy_idx != -1 or _joy_vec.length_squared() > 1e-5:
		_joy_idx = -1
		_joy_vec = Vector2.ZERO
		queue_redraw()
	_day_input_vao_game(Vector2.ZERO)


func _reset_all_inputs() -> void:
	_joy_idx = -1
	_joy_vec = Vector2.ZERO
	_cu_chi_mo = false
	if _panel_cu_chi:
		_panel_cu_chi.visible = false
	for k in _btn_fingers.keys():
		var ent: Dictionary = _btn_fingers[k]
		var b: Button = ent["btn"]
		if is_instance_valid(b):
			b.scale = Vector2.ONE
	_btn_fingers.clear()
	if _thuc_dang_giu:
		_dat_lai_thuc(false)
	if _ghim_dang_giu:
		_dat_lai_ghim(false)
	if san_dua != null:
		var nv: Node3D = san_dua.get("nguoi_choi")
		if is_instance_valid(nv):
			nv.set("ui_stick", Vector2.ZERO)
			nv.set("ui_chay", false)
		var d: Node3D = san_dua.call("doi_cua_nguoi_choi") if san_dua.has_method("doi_cua_nguoi_choi") else null
		if is_instance_valid(d):
			d.set("ui_steer", 0.0)
			d.set("ui_thuc", false)
			d.set("ui_ghim", false)
	queue_redraw()


func _ap_dung_duong_cong_lai(raw: float) -> float:
	var a := absf(raw)
	if a <= JOY_DEADZONE:
		return 0.0
	var norm := clampf((a - JOY_DEADZONE) / (1.0 - JOY_DEADZONE), 0.0, 1.0)
	return signf(raw) * pow(norm, 1.30)


func _day_input_vao_game(v: Vector2) -> void:
	if san_dua == null:
		return
	var di_bo: bool = (san_dua.get("dang_di_bo") == true)
	if di_bo:
		var nv: Node3D = san_dua.get("nguoi_choi")
		if is_instance_valid(nv):
			var mag := v.length()
			if mag <= JOY_DEADZONE:
				nv.set("ui_stick", Vector2.ZERO)
				nv.set("ui_chay", false)
			else:
				var scaled := ((mag - JOY_DEADZONE) / (1.0 - JOY_DEADZONE))
				var dir_n := v / mag
				nv.set("ui_stick", Vector2(dir_n.x, -dir_n.y) * clampf(scaled, 0.0, 1.0))
				nv.set("ui_chay", sprint_khoa or (mag > 0.84))
	else:
		var d: Node3D = san_dua.call("doi_cua_nguoi_choi") if san_dua.has_method("doi_cua_nguoi_choi") else null
		if is_instance_valid(d):
			var steer := _ap_dung_duong_cong_lai(v.x)
			if gyro_bat and absf(steer) < 0.06:
				var acc := Input.get_accelerometer()
				var flip_g := -1.0 if DisplayServer.screen_get_orientation() == DisplayServer.SCREEN_REVERSE_LANDSCAPE else 1.0
				var g_s := clampf((acc.y * flip_g) / 4.0, -1.0, 1.0)
				if absf(g_s) > 0.09:
					steer = _ap_dung_duong_cong_lai(g_s)
			if absf(steer) > 0.05 and not (d.get("nguoi_choi_lai") == true):
				d.set("nguoi_choi_lai", true)
			d.set("ui_steer", steer)


func _process(dt: float) -> void:
	_ui_t += dt
	if san_dua == null:
		return
	var bi_chan_chung: bool = (san_dua.get("chan_dieu_khien_ui") == true) \
		or (san_dua.has_method("dang_cutscene") and san_dua.call("dang_cutscene") == true) \
		or (san_dua.get("dang_2_nguoi") == true)
	if bi_chan_chung:
		if visible:
			visible = false
			_reset_all_inputs()
		return
	if not visible:
		visible = true
		queue_redraw()

	var dang_cb: bool = (camera != null and camera.has_method("dang_o_chuong_bo") and camera.call("dang_o_chuong_bo") == true)
	if _box_chuong_bo:
		_box_chuong_bo.visible = dang_cb
	if dang_cb:
		if _box_dua.visible or _box_di_bo.visible:
			_box_dua.visible = false
			_box_di_bo.visible = false
			_reset_all_inputs()
			queue_redraw()
		return

	var di_bo: bool = (san_dua.get("dang_di_bo") == true)
	var di_bo_i := 1 if di_bo else 0
	if di_bo_i != _di_bo_prev or (not _box_dua.visible and not _box_di_bo.visible):
		_di_bo_prev = di_bo_i
		_reset_all_inputs()
		_box_dua.visible = not di_bo
		_box_di_bo.visible = di_bo
		if _hb_cc_dua: _hb_cc_dua.visible = not di_bo
		if _hb_cc_di_bo: _hb_cc_di_bo.visible = di_bo
		queue_redraw()

	_day_input_vao_game(_joy_vec)

	if di_bo:
		var dang_dat: bool = san_dua.has_method("dang_dat_bo_ra_san") and (san_dua.call("dang_dat_bo_ra_san") == true)
		var gan_dat: bool = san_dua.has_method("co_the_dat_bo_chuong") and (san_dua.call("co_the_dat_bo_chuong") == true)
		var gan_len: bool = san_dua.has_method("co_the_len_bua") and (san_dua.call("co_the_len_bua") == true)
		_btn_dat_bo.visible = dang_dat or gan_dat
		_btn_dat_bo.text = "THẢ DÂY" if dang_dat else "DẮT BÒ"
		_btn_len_bua.visible = gan_len
		_btn_nhay.visible = not dang_dat
		var nv: Node3D = san_dua.get("nguoi_choi")
		var dang_cui: bool = is_instance_valid(nv) and (nv.get("dang_cui") == true)
		if dang_cui != _cui_prev:
			_cui_prev = dang_cui
			var bg_c := Color(0.18, 0.34, 0.42, 0.90) if dang_cui else Color(0.08, 0.12, 0.18, 0.84)
			var bd_c := Color(0.56, 0.92, 1.0, 0.96) if dang_cui else Color(0.68, 0.76, 0.86, 0.78)
			_btn_cui.add_theme_stylebox_override("normal", _tao_style_tron(bg_c, bd_c, 30, 2))
	else:
		var d: Node3D = san_dua.call("doi_cua_nguoi_choi") if san_dua.has_method("doi_cua_nguoi_choi") else null
		var nhip_v: bool = is_instance_valid(d) and (d.get("nhip_vang_mo") == true)
		if nhip_v != _nhip_vang_prev:
			_nhip_vang_prev = nhip_v
			var bg := Color(0.76, 0.42, 0.06, 0.94) if nhip_v else Color(0.58, 0.14, 0.10, 0.88)
			var bd := Color(1.0, 0.92, 0.42, 1.0) if nhip_v else Color(0.96, 0.80, 0.36, 0.95)
			_btn_thuc.add_theme_stylebox_override("normal", _tao_style_tron(bg, bd, 54, 3 if nhip_v else 2))
		var nup_on: bool = is_instance_valid(d) and (d.get("dang_nup_gio") == true)
		if nup_on != _nup_gio_prev:
			_nup_gio_prev = nup_on
			var bg_n := Color(0.14, 0.38, 0.44, 0.92) if nup_on else Color(0.08, 0.14, 0.20, 0.84)
			var bd_n := Color(0.62, 0.96, 1.0, 0.98) if nup_on else Color(0.56, 0.82, 0.94, 0.80)
			_btn_nup_gio.add_theme_stylebox_override("normal", _tao_style_tron(bg_n, bd_n, 31, 2))


func _draw() -> void:
	if not visible:
		return
	if _box_chuong_bo != null and _box_chuong_bo.visible:
		return
	var sz := size
	if sz.x < 64.0 or sz.y < 64.0:
		sz = get_viewport_rect().size
	var active := (_joy_idx != -1)
	var base_c := _joy_center if active else Vector2(142.0, sz.y - 134.0)
	var knob_c := _joy_knob if active else base_c
	var alpha_k := 0.94 if active else 0.46
	var is_sprint := active and (_di_bo_prev == 1) and (sprint_khoa or _joy_vec.length() > 0.84)

	draw_circle(base_c, JOY_RADIUS, Color(0.05, 0.07, 0.10, 0.36 * alpha_k))
	var rim_col := Color(1.0, 0.86, 0.32, 0.96) if is_sprint else Color(0.96, 0.86, 0.54, 0.68 * alpha_k)
	draw_arc(base_c, JOY_RADIUS, 0.0, TAU, 40, rim_col, 3.0 if is_sprint else 2.4, true)
	draw_arc(base_c, JOY_RADIUS * 0.46, 0.0, TAU, 28, Color(0.96, 0.86, 0.54, 0.24 * alpha_k), 1.2, true)

	var ar_col := Color(0.98, 0.92, 0.72, 0.55 * alpha_k)
	var r_in := JOY_RADIUS - 13.0
	for dx in [-1.0, 1.0]:
		var tip := base_c + Vector2(dx * (r_in + 5.0), 0.0)
		var b1 := base_c + Vector2(dx * (r_in - 3.0), -6.0)
		var b2 := base_c + Vector2(dx * (r_in - 3.0), 6.0)
		draw_colored_polygon(PackedVector2Array([tip, b1, b2]), ar_col)
	if _di_bo_prev == 1:
		for dy in [-1.0, 1.0]:
			var tip_y := base_c + Vector2(0.0, dy * (r_in + 5.0))
			var b1_y := base_c + Vector2(-6.0, dy * (r_in - 3.0))
			var b2_y := base_c + Vector2(6.0, dy * (r_in - 3.0))
			draw_colored_polygon(PackedVector2Array([tip_y, b1_y, b2_y]), ar_col)

	var knob_col := Color(1.0, 0.82, 0.30, 0.88) if is_sprint else Color(0.95, 0.80, 0.38, 0.78 * alpha_k)
	draw_circle(knob_c, 32.0, knob_col)
	draw_arc(knob_c, 32.0, 0.0, TAU, 28, Color(1.0, 0.96, 0.84, 0.95 * alpha_k), 2.2, true)
