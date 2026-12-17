extends CanvasLayer
## Giao diện HUD chuẩn game Steam PC — "Đua Bò 8 Núi · Tỉnh Mèo (Vùng Đất Thần Tiên)" (Godot 4.8):
## - Thiết kế tối giản ít màu mè (Obsidian-ink + hairline trắng mờ + 1 điểm nhấn đồng mờ), >88% khung hình thông thoáng.
## - Đầy đủ nút bấm & hỗ trợ người chơi:
##   * Thanh thao tác nhanh 1 hàng (góc dưới trái) + Thanh trạng thái hệ thống (góc trên phải) đều có nhãn phím rõ ràng.
##   * Ngăn kéo Điều Khiển 3 Tab [O] (Đua & AI | Cam & Map | Hệ thống): gom gọn toàn bộ tính năng, không tràn viền.
##   * Dải phím ngữ cảnh thích ứng (Forza / SnowRunner / RDR2 style) tự đổi theo trạng thái Đua / Đi bộ / Xem AI.
##   * Chế độ Tập Trung Đua [F6] (chỉ giữ Telemetry + Truy đuổi) & Ẩn sạch [U] (chụp ảnh).
## - Telemetry chuyên sâu:
##   * Sơ đồ sống 2 Bò + Ách + Giàn Bừa xoay theo góc trượt thật + chớp từng con bò khi đánh Xà-lul.
##   * Cảnh báo khúc cua kiểu Rally Pacenote (tính chính xác theo hình học đường đua A=56, B=20, R=13).
##   * Khoảng cách + tốc độ rút ngắn Δv (m/s) + vạch chạm bừa 3.15 m + tiến độ 2 vòng đua + trục trượt bừa & cửa sổ Thúc Chuẩn.

const ManHinhVaoGame := preload("res://scripts/man_hinh_vao_game.gd")
const SH_GLASS := preload("res://shaders/ui_kinh_mo.gdshader")
const SH_GLASS_MOBILE := preload("res://shaders/ui_kinh_mo_mobile.gdshader")
const DieuKhienCamUng := preload("res://scripts/dieu_khien_cam_ung.gd")

static func _la_mobile_ui() -> bool:
	if OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS":
		return true
	var rm := str(RenderingServer.get_current_rendering_method())
	if rm == "mobile" or rm == "gl_compatibility":
		return true
	for a in OS.get_cmdline_user_args():
		if a == "--mobile":
			return true
	return false
const FONT_INK := preload("res://assets/ui/fonts/Charm-Bold.ttf")
const FONT_UI := preload("res://assets/ui/fonts/BeVietnamPro-Medium.ttf")
const FONT_UI_BOLD := preload("res://assets/ui/fonts/BeVietnamPro-SemiBold.ttf")

const COL_BG        := Color(0.048, 0.052, 0.058, 0.80)
const COL_BG_DEEP   := Color(0.044, 0.048, 0.054, 0.93)
const COL_BG_WELL   := Color(0.026, 0.029, 0.034, 0.86)
const COL_BORDER    := Color(1.00, 1.00, 1.00, 0.12)
const COL_BORDER_HI := Color(0.86, 0.73, 0.42, 0.64)
const COL_TEXT      := Color(0.95, 0.95, 0.93, 0.98)
const COL_TEXT_SUB  := Color(0.76, 0.79, 0.82, 0.94)
const COL_TEXT_MUTE := Color(0.62, 0.65, 0.69, 0.92)
const COL_ACCENT    := Color(0.88, 0.75, 0.44, 1.00)
const COL_GOOD      := Color(0.48, 0.85, 0.61, 0.98)
const COL_WARN      := Color(0.92, 0.70, 0.34, 0.98)
const COL_DANGER    := Color(0.98, 0.45, 0.38, 0.98)


## 1) La bàn thanh mảnh không viền hộp, mờ dần hai đầu, bóng chữ nổi trên nền trời sáng.
class LaBanCtrl extends Control:
	var yaw_cam := 0.0
	var diem_moc: Array = []   # [{ten, goc, dist, chinh}]
	var _scrim_tex: GradientTexture2D

	func _ensure_scrim() -> void:
		if _scrim_tex != null:
			return
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.22, 0.78, 1.0])
		g.colors = PackedColorArray([
			Color(0.025, 0.030, 0.038, 0.0),
			Color(0.025, 0.030, 0.038, 0.72),
			Color(0.025, 0.030, 0.038, 0.72),
			Color(0.025, 0.030, 0.038, 0.0),
		])
		_scrim_tex = GradientTexture2D.new()
		_scrim_tex.gradient = g
		_scrim_tex.width = 256
		_scrim_tex.height = 4
		_scrim_tex.fill_from = Vector2(0.0, 0.5)
		_scrim_tex.fill_to = Vector2(1.0, 0.5)

	func _draw_txt_sh(font: Font, pos: Vector2, txt: String, fsz: int, col: Color) -> void:
		var sa := 0.82 * col.a
		draw_string(font, pos + Vector2(1.0, 1.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(0.0, 0.0, 0.0, sa))
		draw_string(font, pos + Vector2(-0.6, 0.6), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(0.0, 0.0, 0.0, sa * 0.65))
		draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, col)

	func _draw() -> void:
		_ensure_scrim()
		var sz := size
		var cx := sz.x * 0.5
		var font: Font = FONT_UI_BOLD
		var half_fov := deg_to_rad(66.0)
		var base_y := 21.0

		# Dải tối chuyển mượt liên tục bằng GradientTexture2D (0 gãy bậc, không hộp viền nặng)
		draw_texture_rect(_scrim_tex, Rect2(0.0, 2.0, sz.x, sz.y - 4.0), false)

		var segs := 12
		var x0 := 10.0
		var span := sz.x - 20.0
		for i in segs:
			var t0 := float(i) / float(segs)
			var t1 := float(i + 1) / float(segs)
			var fade := sin(((t0 + t1) * 0.5) * PI)
			draw_line(Vector2(x0 + t0 * span, base_y + 1.0), Vector2(x0 + t1 * span, base_y + 1.0), Color(0.0, 0.0, 0.0, 0.52 * fade), 1.0)
			draw_line(Vector2(x0 + t0 * span, base_y), Vector2(x0 + t1 * span, base_y), Color(1.0, 1.0, 1.0, 0.44 * fade), 1.0)

		draw_colored_polygon(PackedVector2Array([
			Vector2(cx, base_y - 1.5),
			Vector2(cx - 3.4, base_y - 5.8),
			Vector2(cx + 3.4, base_y - 5.8),
		]), Color(0.92, 0.80, 0.46, 0.98))

		for deg_i in range(-180, 180, 15):
			var ang := deg_to_rad(float(deg_i))
			var d := wrapf(ang - yaw_cam, -PI, PI)
			if absf(d) > half_fov:
				continue
			var u := d / half_fov
			var fade := clampf(1.0 - pow(absf(u), 2.2), 0.0, 1.0)
			var x := cx + u * (sz.x * 0.44)
			var is_card := (posmod(deg_i, 90) == 0)
			var is_inter := (posmod(deg_i, 45) == 0) and not is_card
			var th := 5.5 if is_card else (3.5 if is_inter else 2.2)
			var ta := (0.90 if is_card else (0.62 if is_inter else 0.34)) * fade
			draw_line(Vector2(x + 1.0, base_y), Vector2(x + 1.0, base_y + th), Color(0.0, 0.0, 0.0, 0.45 * fade), 1.0)
			draw_line(Vector2(x, base_y), Vector2(x, base_y + th), Color(0.96, 0.96, 0.94, ta), 1.1)
			if is_card:
				var lbl := "B"
				match posmod(deg_i, 360):
					90: lbl = "Đ"
					180: lbl = "N"
					270: lbl = "T"
				var tw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
				_draw_txt_sh(font, Vector2(x - tw * 0.5, base_y + 15.0), lbl, 10, Color(0.97, 0.97, 0.95, 0.96 * fade))
			elif is_inter:
				var lbl2 := "ĐB"
				match posmod(deg_i, 360):
					135: lbl2 = "ĐN"
					225: lbl2 = "TN"
					315: lbl2 = "TB"
				var tw2 := font.get_string_size(lbl2, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
				_draw_txt_sh(font, Vector2(x - tw2 * 0.5, base_y + 14.5), lbl2, 9, Color(0.94, 0.95, 0.96, 0.92 * fade))

		# Sắp xếp ưu tiên mốc: Đôi Bò trước, sau đó theo khoảng cách gần nhất để chữ không bao giờ đè nhau
		var cands: Array = []
		for m in diem_moc:
			var ang: float = float(m["goc"])
			var d := wrapf(ang - yaw_cam, -PI, PI)
			if absf(d) > half_fov:
				continue
			var u := d / half_fov
			var fade := clampf(1.0 - pow(absf(u), 2.4), 0.0, 1.0)
			var x := cx + u * (sz.x * 0.44)
			var la_bo: bool = bool(m["chinh"])
			var col := Color(0.94, 0.82, 0.48, 0.98 * fade) if la_bo else Color(0.92, 0.94, 0.96, 0.92 * fade)
			draw_circle(Vector2(x, base_y - 4.0), 2.4 if la_bo else 1.9, col)
			if absf(d) <= half_fov * 0.62:
				cands.append({
					"x": x,
					"la_bo": la_bo,
					"dist": float(m["dist"]),
					"ten": str(m["ten"]),
					"col": col,
				})
		cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if bool(a["la_bo"]) != bool(b["la_bo"]):
				return bool(a["la_bo"])
			return float(a["dist"]) < float(b["dist"])
		)
		var drawn_ranges: Array = []
		for c in cands:
			var x: float = float(c["x"])
			var dist_m: int = int(round(float(c["dist"])))
			var txt := "%s %dm" % [str(c["ten"]), dist_m]
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			var x_lo := x - tw * 0.5 - 7.0
			var x_hi := x + tw * 0.5 + 7.0
			var trung := false
			for rng in drawn_ranges:
				if x_lo < float(rng[1]) and x_hi > float(rng[0]):
					trung = true
					break
			if not trung:
				_draw_txt_sh(font, Vector2(x - tw * 0.5, base_y - 9.0), txt, 9, c["col"])
				drawn_ranges.append([x_lo, x_hi])


## 2) Thanh đo truy đuổi + Δv rút ngắn + Tiến độ 2 vòng + Pacenote khúc cua phía trước.
class PursuitBarCtrl extends Control:
	var gap_m := 9.5
	var walk_label := "CÁCH ĐÔI BÒ"
	var walk_done := false
	var walk_max_m := 60.0
	var closing_mps := 0.0
	var dang_di_bo := false
	var dang_dua := false
	var vai_doi_sau := true
	var p_prog := 0.0
	var ai_prog := 0.0
	var pacenote_txt := ""
	var pacenote_warn := false
	var pacenote_good := false
	var custom_mode := false
	var custom_top := ""
	var custom_right := ""
	var custom_right_good := false
	var custom_right_warn := false
	var custom_sub := ""

	func _draw() -> void:
		var w := size.x
		var font: Font = FONT_UI_BOLD

		if custom_mode:
			draw_string(font, Vector2(0.0, 10.0), custom_top, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_ACCENT)
			var tw_cr := font.get_string_size(custom_right, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			var cr_col := COL_GOOD if custom_right_good else (COL_WARN if custom_right_warn else COL_TEXT)
			draw_string(font, Vector2(w - tw_cr, 10.0), custom_right, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, cr_col)
			var by_c := 16.0
			draw_rect(Rect2(0.0, by_c, w, 4.5), COL_BG_WELL, true)
			draw_rect(Rect2(0.0, by_c, w * clampf(p_prog, 0.0, 1.0), 4.5), COL_ACCENT, true)
			draw_line(Vector2(w * 0.5, by_c - 1.5), Vector2(w * 0.5, by_c + 6.0), Color(1.0, 1.0, 1.0, 0.32), 1.0)
			if custom_sub != "":
				draw_string(font, Vector2(0.0, 32.0), custom_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_TEXT_SUB)
			if pacenote_txt != "":
				var pc_c := COL_WARN if pacenote_warn else (COL_GOOD if pacenote_good else COL_TEXT_SUB)
				draw_string(font, Vector2(0.0, 44.0), pacenote_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, pc_c)
			return

		if dang_di_bo:
			var val_r := "ĐÃ VÀO SÂN!" if walk_done else ("%.1f m" % gap_m)
			var near_ok := walk_done or gap_m <= 8.5
			draw_string(font, Vector2(0.0, 10.0), walk_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_ACCENT if walk_done else COL_TEXT_MUTE)
			var tw := font.get_string_size(val_r, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(font, Vector2(w - tw, 10.0), val_r, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_ACCENT if near_ok else COL_TEXT)
			var bar_y := 16.0
			draw_rect(Rect2(0.0, bar_y, w, 4.0), COL_BG_WELL, true)
			var fill_u := 1.0 if walk_done else clampf(1.0 - gap_m / maxf(walk_max_m, 1.0), 0.03, 1.0)
			draw_rect(Rect2(0.0, bar_y, w * fill_u, 4.0), COL_ACCENT if near_ok else Color(0.72, 0.75, 0.78, 0.82), true)
			var tx := w * (1.0 - minf(8.5 / maxf(walk_max_m, 1.0), 0.85))
			draw_line(Vector2(tx, bar_y - 2.0), Vector2(tx, bar_y + 6.0), Color(0.86, 0.73, 0.42, 0.70), 1.0)
			return

		var cham_gan := gap_m < 4.5
		var head_txt := "CHẠM BỪA  %.1fm" % gap_m if cham_gan else "KHOẢNG CÁCH  %.1fm" % gap_m
		draw_string(font, Vector2(0.0, 10.0), head_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_DANGER if cham_gan else COL_TEXT)

		var dv_clean := 0.0 if absf(closing_mps) < 0.05 else closing_mps
		var dv_txt := "0.0 m/s" if dv_clean == 0.0 else ("%+.1f m/s" % dv_clean)
		var dv_col := COL_TEXT_MUTE
		if absf(dv_clean) >= 0.15:
			var co_loi := (dv_clean < 0.0) if vai_doi_sau else (dv_clean > 0.0)
			dv_col = COL_GOOD if co_loi else COL_WARN
		var tw_dv := font.get_string_size(dv_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(font, Vector2(w - tw_dv, 10.0), dv_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, dv_col)

		var by := 16.0
		var bh := 4.5
		draw_rect(Rect2(0.0, by, w, bh), COL_BG_WELL, true)
		var max_g := 20.0
		var prox := clampf(1.0 - gap_m / max_g, 0.02, 1.0)
		var touch_x := w * (1.0 - 3.15 / max_g)
		draw_rect(Rect2(touch_x, by, w - touch_x, bh), Color(0.88, 0.34, 0.28, 0.24), true)
		var fill_col := COL_DANGER if cham_gan else (COL_ACCENT if prox > 0.58 else Color(0.76, 0.78, 0.80, 0.82))
		draw_rect(Rect2(0.0, by, w * prox, bh), fill_col, true)
		draw_line(Vector2(touch_x, by - 2.0), Vector2(touch_x, by + bh + 2.0), Color(0.95, 0.85, 0.60, 0.78), 1.2)

		var next_y := 32.0
		if dang_dua:
			var ly := 27.0
			draw_rect(Rect2(0.0, ly, w, 3.0), COL_BG_WELL, true)
			draw_rect(Rect2(0.0, ly, w * clampf(p_prog, 0.0, 1.0), 3.0), COL_ACCENT, true)
			draw_line(Vector2(w * 0.5, ly - 2.0), Vector2(w * 0.5, ly + 5.0), Color(1.0, 1.0, 1.0, 0.36), 1.0)
			draw_circle(Vector2(w * clampf(ai_prog, 0.0, 1.0), ly + 1.5), 2.3, Color(0.74, 0.77, 0.80, 0.90))
			draw_circle(Vector2(w * clampf(p_prog, 0.0, 1.0), ly + 1.5), 2.8, COL_ACCENT)
			next_y = 43.0

		if pacenote_txt != "":
			var pcol := COL_WARN if pacenote_warn else (COL_GOOD if pacenote_good else COL_TEXT_SUB)
			draw_string(font, Vector2(0.0, next_y), pacenote_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, pcol)


## 3) Radar bản đồ bầu dục bo góc (cache hình học 0 cấp phát mỗi frame).
class MinimapCtrl extends Control:
	var bo_truoc_uv := Vector2.ZERO
	var bo_sau_uv := Vector2.ZERO
	var bo_truoc_dir := Vector2(1, 0)
	var bo_sau_dir := Vector2(1, 0)
	var nguoi_uv := Vector2.ZERO
	var cam_dir_uv := Vector2(0, -1)
	var dang_di_bo := false
	var vai_doi_sau := true
	var la_mobile := false

	var _cached_sz := Vector2.ZERO
	var _oval_pts := PackedVector2Array()

	func _uv_to_px(uv: Vector2) -> Vector2:
		var nx := clampf((uv.x + 148.0) / 252.0, 0.06, 0.94)
		var ny := clampf((uv.y + 90.0) / 148.0, 0.08, 0.92)
		return Vector2(nx * size.x, ny * size.y)

	func _rebuild_oval_cache() -> void:
		_cached_sz = size
		_oval_pts.clear()
		var hx := 56.0 - 13.0
		var hz := 20.0 - 13.0
		var r := 13.0
		var corners := [
			[Vector2(hx, -hz), -PI * 0.5, 0.0],
			[Vector2(hx, hz), 0.0, PI * 0.5],
			[Vector2(-hx, hz), PI * 0.5, PI],
			[Vector2(-hx, -hz), PI, PI * 1.5],
		]
		for c in corners:
			var center: Vector2 = c[0]
			var a0: float = float(c[1])
			var a1: float = float(c[2])
			for k in 11:
				var a := lerpf(a0, a1, float(k) / 10.0)
				_oval_pts.append(_uv_to_px(center + Vector2(cos(a), sin(a)) * r))
		if not _oval_pts.is_empty():
			_oval_pts.append(_oval_pts[0])

	func _draw_chevron(pos: Vector2, dir: Vector2, r: float, col: Color) -> void:
		var d := dir.normalized() if dir.length_squared() > 1e-4 else Vector2(1, 0)
		var n := Vector2(-d.y, d.x)
		draw_colored_polygon(PackedVector2Array([
			pos + d * (r * 1.35),
			pos - d * (r * 0.85) + n * (r * 0.85),
			pos - d * (r * 0.40),
			pos - d * (r * 0.85) - n * (r * 0.85),
		]), col)

	func _draw() -> void:
		if _cached_sz != size or _oval_pts.is_empty():
			_rebuild_oval_cache()
		var font: Font = FONT_UI_BOLD

		draw_rect(Rect2(Vector2.ZERO, size), Color(0.038, 0.042, 0.048, 0.72), true)

		var p_tl := _uv_to_px(Vector2(-75.0, -30.0))
		var p_br := _uv_to_px(Vector2(75.0, 30.0))
		draw_rect(Rect2(p_tl, p_br - p_tl), Color(0.14, 0.13, 0.11, 0.45), true)
		draw_rect(Rect2(p_tl, p_br - p_tl), Color(1.0, 1.0, 1.0, 0.09), false, 1.0)

		draw_polyline(_oval_pts, Color(0.28, 0.25, 0.21, 0.88), 5.0, true)
		draw_polyline(_oval_pts, Color(0.92, 0.90, 0.85, 0.18), 1.0, true)

		var sf1 := _uv_to_px(Vector2(-10.0, 14.0))
		var sf2 := _uv_to_px(Vector2(-10.0, 26.0))
		draw_line(sf1, sf2, Color(0.94, 0.94, 0.90, 0.78), 1.6)

		var kd_tl := _uv_to_px(Vector2(-18.0, -39.0))
		var kd_br := _uv_to_px(Vector2(18.0, -33.0))
		draw_rect(Rect2(kd_tl, kd_br - kd_tl), Color(0.76, 0.74, 0.68, 0.36), true)

		var p_chua := _uv_to_px(Vector2(-86.0, -68.0))
		draw_colored_polygon(PackedVector2Array([
			p_chua + Vector2(0, -4.0), p_chua + Vector2(3.8, 3.0), p_chua + Vector2(-3.8, 3.0)
		]), Color(0.86, 0.73, 0.42, 0.78))
		draw_string(font, p_chua + Vector2(6.0, 3.0), "Miêu Tiên", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, COL_TEXT_MUTE)

		var p_xom := _uv_to_px(Vector2(-118.0, -48.0))
		draw_rect(Rect2(p_xom - Vector2(2.2, 2.2), Vector2(4.4, 4.4)), Color(0.70, 0.74, 0.72, 0.65), true)
		draw_string(font, p_xom + Vector2(5.0, 3.0), "Xóm Mèo", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, COL_TEXT_MUTE)

		var p_cb := _uv_to_px(Vector2(82.0, 46.0))
		draw_rect(Rect2(p_cb - Vector2(2.5, 2.2), Vector2(5.0, 4.4)), Color(0.90, 0.72, 0.36, 0.84), true)
		var cb_lbl_y := clampf(p_cb.y - 3.0, 12.0, size.y - 5.0)
		draw_string(font, Vector2(p_cb.x - 50.0, cb_lbl_y), "Chuồng Bò", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.92, 0.80, 0.48, 0.88))

		var pt := _uv_to_px(bo_truoc_uv)
		var ps := _uv_to_px(bo_sau_uv)
		var p_orig := _uv_to_px(nguoi_uv) if dang_di_bo else (ps if vai_doi_sau else pt)
		var cd := cam_dir_uv.normalized() if cam_dir_uv.length_squared() > 1e-4 else Vector2(0, -1)
		draw_colored_polygon(PackedVector2Array([
			p_orig, p_orig + cd.rotated(-0.40) * 16.0, p_orig + cd.rotated(0.40) * 16.0
		]), Color(1.0, 1.0, 1.0, 0.09))

		var p_ai := pt if vai_doi_sau else ps
		var p_pl := ps if vai_doi_sau else pt
		var d_pl := bo_sau_dir if vai_doi_sau else bo_truoc_dir
		draw_circle(p_ai, 3.2, Color(0.78, 0.80, 0.82, 0.90))
		draw_arc(p_ai, 3.2, 0.0, TAU, 14, Color(0.05, 0.05, 0.06, 0.9), 1.0, true)
		if dang_di_bo:
			draw_circle(p_pl, 3.0, Color(0.86, 0.73, 0.42, 0.75))
			_draw_chevron(p_orig, cd, 3.8, COL_TEXT)
		else:
			_draw_chevron(p_pl, d_pl, 4.2, COL_ACCENT)

		# Nhãn góc rõ nhẹ [M] (ẩn trên Mobile cảm ứng)
		if not la_mobile:
			var tag := "[M]"
			var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			draw_string(font, Vector2(size.x - tw - 4.0, 10.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.76, 0.79, 0.82, 0.78))


## 4) Cụm Telemetry Chuyên Sâu chuẩn Steam Racing Sim (Sơ đồ sống 2 Bò + Giàn Bừa trượt + Tốc/Bùn/Bền/Trượt/Xà-lul).
class TelemetryClusterCtrl extends Control:
	var dang_di_bo := false
	var tu_lai := false
	var kmh := 0.0
	var acc_doc := 0.0
	var suc_ben := 1.0
	var can_bang := 1.0
	var slip_deg := 0.0
	var max_slip_deg := 8.0
	var mat_bun := "Bùn sình nhão"
	var drag_ratio := 0.35
	var lan_m := 0.0
	var in_turn := false
	var whip_ready := 1.0
	var cadence_gold_min := 0.68
	var nhip_vang_mo := false
	var combo_nhip := 0
	var lech_nhip_t := 0.0
	var dong_bo_bo := 1.0
	var truot_t := 0.0
	var mud_draft_mode := 0
	var optimal_window := false
	var perfect_flash := 0.0
	var perfect_count := 0
	var dang_ghim := false
	var thuc_trai := 0.0
	var thuc_phai := 0.0
	# Chế độ đi bộ
	var walk_stamina := 1.0
	var walk_mud := 0.0
	var walk_muddy := false
	var walk_sprint := false
	var la_mobile := false

	func _gait_tag() -> String:
		if dang_ghim:
			return "GHÌM CUA"
		if kmh < 1.2:
			return "CHỜ LỆNH"
		if kmh < 7.0:
			return "BƯỚC BÙN"
		if kmh < 18.0:
			return "CHẠY KIỆU"
		if kmh < 33.0:
			return "PHI ĐẠI"
		return "NƯỚC RÚT"

	## Vẽ sơ đồ sống 2 con bò + ách gỗ + cán bừa + giàn bừa xoay theo góc trượt thực (đảm bảo luôn cách đường kẻ >= 6px ngay cả khi trượt ±30°!).
	func _draw_ox_rig_schematic(origin: Vector2, slip_ok: bool) -> void:
		var cx := origin.x + 19.0
		var y_ox := origin.y + 1.0
		var base_ox := Color(0.74, 0.77, 0.80, 0.76) if suc_ben > 0.35 else (COL_WARN if suc_ben > 0.22 else COL_DANGER)
		var col_l := base_ox.lerp(COL_ACCENT, clampf(thuc_trai, 0.0, 1.0))
		var col_r := base_ox.lerp(COL_ACCENT, clampf(thuc_phai, 0.0, 1.0))

		# Thân 2 con bò (trái / phải) gọn cân đối
		draw_rect(Rect2(cx - 10.5, y_ox, 6.0, 12.0), col_l, true)
		draw_rect(Rect2(cx + 4.5, y_ox, 6.0, 12.0), col_r, true)
		# Ách nối ngang vai 2 bò
		draw_line(Vector2(cx - 11.5, y_ox + 3.0), Vector2(cx + 11.5, y_ox + 3.0), Color(0.92, 0.90, 0.85, 0.58), 1.4)

		# Thanh cán bừa & giàn bừa xoay theo đúng bua_slip_angle (bán kính gọn, không bao giờ chạm viền trái hay đường kẻ y=41!)
		var pivot := Vector2(cx, y_ox + 3.5)
		var ang := clampf(deg_to_rad(slip_deg) * 1.35, -0.58, 0.58)
		var dir_b := Vector2(-sin(ang), cos(ang))
		var n_b := Vector2(dir_b.y, -dir_b.x)
		var bua_c := pivot + dir_b * 18.5
		draw_line(pivot, bua_c, Color(0.84, 0.84, 0.80, 0.50), 1.3)
		var bua_col := COL_TEXT if slip_ok else COL_DANGER
		draw_line(bua_c - n_b * 8.5, bua_c + n_b * 8.5, bua_col, 2.8)
		draw_circle(bua_c, 2.0, COL_ACCENT if tu_lai else COL_TEXT_SUB)

	func _draw() -> void:
		var w := size.x
		var font: Font = FONT_UI_BOLD

		if dang_di_bo:
			var spd_s := "%.1f" % kmh
			draw_string(font, Vector2(0.0, 26.0), spd_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_TEXT)
			var tw_s := font.get_string_size(spd_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
			draw_string(font, Vector2(tw_s + 6.0, 14.0), "KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_TEXT_MUTE)
			var st_tag := "LỘI BÙN" if walk_muddy else ("CHẠY NHANH" if walk_sprint else "ĐI BỘ")
			draw_string(font, Vector2(tw_s + 6.0, 25.0), st_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_ACCENT if walk_sprint else COL_TEXT_SUB)

			var y1 := 38.0
			draw_string(font, Vector2(0.0, y1), "THỂ LỰC", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_TEXT_MUTE)
			var tl_txt := "%d%%" % int(round(walk_stamina * 100.0))
			var tw_tl := font.get_string_size(tl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			draw_string(font, Vector2(w - tw_tl, y1), tl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_TEXT_SUB)
			draw_rect(Rect2(0.0, y1 + 4.0, w, 3.5), COL_BG_WELL, true)
			draw_rect(Rect2(0.0, y1 + 4.0, w * clampf(walk_stamina, 0.0, 1.0), 3.5), COL_TEXT if walk_stamina > 0.28 else COL_WARN, true)

			var y2 := 58.0
			draw_string(font, Vector2(0.0, y2), "BÙN BÁM", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_TEXT_MUTE)
			var bm_txt := "%d%%" % int(round(walk_mud * 100.0))
			var tw_bm := font.get_string_size(bm_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			draw_string(font, Vector2(w - tw_bm, y2), bm_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_TEXT_MUTE)
			draw_rect(Rect2(0.0, y2 + 4.0, w, 2.5), COL_BG_WELL, true)
			draw_rect(Rect2(0.0, y2 + 4.0, w * clampf(walk_mud, 0.0, 1.0), 2.5), Color(0.62, 0.52, 0.36, 0.85), true)
			return

		var slip_ok := absf(slip_deg) < max_slip_deg

		# 1) Hàng trên: Sơ đồ sống 2 Bò + Bừa (trái) | Tốc độ + Dáng chạy (giữa) | Mặt sân bùn + Làn (phải)
		_draw_ox_rig_schematic(Vector2(0.0, 1.0), slip_ok)
		draw_line(Vector2(42.0, 3.0), Vector2(42.0, 35.0), COL_BORDER, 1.0)

		var sx := 50.0
		var spd_str := "%.1f" % kmh
		draw_string(font, Vector2(sx, 27.0), spd_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_TEXT)
		var tw_spd := font.get_string_size(spd_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		var gx := sx + tw_spd + 6.0
		draw_string(font, Vector2(gx, 14.0), "KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_TEXT_MUTE)
		var gait := _gait_tag()
		var gait_col := COL_ACCENT if (kmh >= 30.0 or perfect_flash > 0.15) else (COL_WARN if dang_ghim else COL_TEXT_SUB)
		draw_string(font, Vector2(gx, 25.0), gait, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, gait_col)

		# Thanh gia tốc dọc siêu mảnh dưới số km/h
		var acc_n := clampf(acc_doc / 5.5, -1.0, 1.0)
		var acc_w := 60.0
		draw_rect(Rect2(sx, 32.0, acc_w, 2.0), COL_BG_WELL, true)
		if acc_n >= 0.0:
			draw_rect(Rect2(sx + acc_w * 0.5, 32.0, acc_w * 0.5 * acc_n, 2.0), COL_GOOD, true)
		else:
			draw_rect(Rect2(sx + acc_w * 0.5 + acc_w * 0.5 * acc_n, 32.0, -acc_w * 0.5 * acc_n, 2.0), COL_WARN, true)

		# Phải: Địa hình thủy động + Làn + thanh sức cản
		var tw_mat := font.get_string_size(mat_bun, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(font, Vector2(w - tw_mat, 13.0), mat_bun, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_TEXT)
		var lan_str := "LÀN %+.1fm · BÒ %d%%" % [lan_m, int(round(dong_bo_bo * 100.0))]
		var tw_lan := font.get_string_size(lan_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var lan_col := COL_GOOD if dong_bo_bo >= 0.80 else (COL_WARN if dong_bo_bo < 0.58 else COL_TEXT_MUTE)
		draw_string(font, Vector2(w - tw_lan, 25.0), lan_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, lan_col)
		var dw := 64.0
		draw_rect(Rect2(w - dw, 32.0, dw, 2.5), COL_BG_WELL, true)
		var drag_col := COL_GOOD if drag_ratio < 0.36 else (COL_WARN if drag_ratio < 0.68 else COL_DANGER)
		draw_rect(Rect2(w - dw, 32.0, dw * clampf(drag_ratio, 0.05, 1.0), 2.5), drag_col, true)

		draw_line(Vector2(0.0, 41.0), Vector2(w, 41.0), COL_BORDER, 1.0)

		# 2) Sức bền đôi bò + vạch 16% / 35%
		var y_sb := 53.0
		draw_string(font, Vector2(0.0, y_sb), "SỨC BỀN", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_TEXT_MUTE)
		var sb_pct := "%d%%" % int(round(suc_ben * 100.0))
		var tw_sb := font.get_string_size(sb_pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var sb_col := COL_TEXT if suc_ben > 0.35 else (COL_WARN if suc_ben > 0.22 else COL_DANGER)
		draw_string(font, Vector2(w - tw_sb, y_sb), sb_pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, sb_col)
		var sb_by := y_sb + 4.0
		draw_rect(Rect2(0.0, sb_by, w, 4.5), COL_BG_WELL, true)
		var sb_fill := Color(0.84, 0.86, 0.84, 0.90) if suc_ben > 0.35 else (COL_WARN if suc_ben > 0.22 else COL_DANGER)
		draw_rect(Rect2(0.0, sb_by, w * clampf(suc_ben, 0.0, 1.0), 4.5), sb_fill, true)
		draw_line(Vector2(w * 0.16, sb_by - 1.0), Vector2(w * 0.16, sb_by + 5.5), Color(0.88, 0.34, 0.28, 0.55), 1.0)
		draw_line(Vector2(w * 0.35, sb_by - 1.0), Vector2(w * 0.35, sb_by + 5.5), Color(0.86, 0.73, 0.42, 0.55), 1.0)

		# 3) Trục Trượt Bừa & Thăng Bằng 2 chiều
		var y_bl := 73.0
		draw_string(font, Vector2(0.0, y_bl), "TRƯỢT BỪA · THĂNG BẰNG", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_TEXT_MUTE)
		var bl_txt := "%+.1f° · %d%%" % [slip_deg, int(round(can_bang * 100.0))]
		var tw_bl := font.get_string_size(bl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var bl_col := COL_DANGER if (can_bang < 0.42 or not slip_ok) else COL_TEXT
		draw_string(font, Vector2(w - tw_bl, y_bl), bl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, bl_col)

		var ax_y := y_bl + 4.0
		var ax_h := 6.0
		var ax_cx := w * 0.5
		var max_range := 24.0
		draw_rect(Rect2(0.0, ax_y, w, ax_h), COL_BG_WELL, true)
		var safe_half := clampf(max_slip_deg / max_range, 0.12, 0.85) * (w * 0.5)
		draw_rect(Rect2(ax_cx - safe_half, ax_y, safe_half * 2.0, ax_h), Color(1.0, 1.0, 1.0, 0.09), true)
		draw_line(Vector2(ax_cx - safe_half, ax_y), Vector2(ax_cx - safe_half, ax_y + ax_h), Color(1.0, 1.0, 1.0, 0.24), 1.0)
		draw_line(Vector2(ax_cx + safe_half, ax_y), Vector2(ax_cx + safe_half, ax_y + ax_h), Color(1.0, 1.0, 1.0, 0.24), 1.0)
		draw_line(Vector2(ax_cx, ax_y - 1.0), Vector2(ax_cx, ax_y + ax_h + 1.0), Color(1.0, 1.0, 1.0, 0.36), 1.0)

		var slip_px := clampf(slip_deg / max_range, -1.0, 1.0) * (w * 0.5)
		var needle_col := COL_TEXT if slip_ok else COL_DANGER
		if slip_px >= 0.0:
			draw_rect(Rect2(ax_cx, ax_y + 1.0, slip_px, ax_h - 2.0), Color(needle_col.r, needle_col.g, needle_col.b, 0.46), true)
		else:
			draw_rect(Rect2(ax_cx + slip_px, ax_y + 1.0, -slip_px, ax_h - 2.0), Color(needle_col.r, needle_col.g, needle_col.b, 0.46), true)
		var nx := clampf(ax_cx + slip_px, 1.5, w - 1.5)
		draw_line(Vector2(nx, ax_y - 1.0), Vector2(nx, ax_y + ax_h + 1.0), needle_col, 2.0)

		draw_rect(Rect2(0.0, ax_y + ax_h + 2.0, w, 2.0), COL_BG_WELL, true)
		var cb_col := Color(0.72, 0.76, 0.78, 0.80) if can_bang > 0.52 else (COL_WARN if can_bang > 0.38 else COL_DANGER)
		draw_rect(Rect2(0.0, ax_y + ax_h + 2.0, w * clampf(can_bang, 0.0, 1.0), 2.0), cb_col, true)

		# 4) Nhịp Vàng Xà-lul (vùng vàng nổi bật + Combo + Trượt bừa / Bùn bắn!)
		var y_wh := 99.0
		var wh_status := "NẠP NHỊP XÀ-LUL"
		var wh_col := COL_TEXT_MUTE
		if truot_t > 0.0:
			wh_status = "⚠ TRƯỢT BỪA · GHÌM [S]!"
			wh_col = COL_DANGER
		elif lech_nhip_t > 0.0:
			wh_status = "LỆCH NHỊP · ĐỢI VÙNG VÀNG"
			wh_col = COL_WARN
		elif perfect_flash > 0.15:
			wh_status = "★ THÚC CHUẨN ×%d · BỨT TỐC!" % maxi(combo_nhip, 1)
			wh_col = COL_ACCENT
		elif not tu_lai:
			wh_status = "XÀ-LUL · AI TỰ ĐỘNG"
			wh_col = COL_TEXT_MUTE
		elif nhip_vang_mo:
			wh_status = "★ NHỊP VÀNG · CHẠM THÚC!" if la_mobile else "★ NHỊP VÀNG [SPACE / Q / X]!"
			wh_col = COL_ACCENT
		elif mud_draft_mode == -1:
			wh_status = "BÙN BẮN MẶT · LÁCH LÀN!"
			wh_col = COL_WARN
		elif mud_draft_mode == 1:
			wh_status = "✦ LƯỚT VỆT NƯỚC (+ĐÀ)"
			wh_col = COL_GOOD
		elif in_turn:
			wh_status = "VÀO CUA · GIỮ LÁI / GHÌM" if la_mobile else "VÀO CUA · GIỮ LÁI / GHÌM [S]"
			wh_col = COL_TEXT_SUB
		elif suc_ben <= 0.24:
			wh_status = "SỨC THẤP · CHẠM GHÌM HỒI LỰC" if la_mobile else "SỨC THẤP · GHÌM [S] HỒI LỰC"
			wh_col = COL_WARN
		elif can_bang <= 0.44 or not slip_ok:
			wh_status = "ỔN ĐỊNH BỪA TRƯỚC KHI THÚC"
			wh_col = COL_WARN
		draw_string(font, Vector2(0.0, y_wh), wh_status, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, wh_col)

		if combo_nhip > 0 or perfect_count > 0:
			var pc_txt := "COMBO ×%d" % combo_nhip if combo_nhip > 0 else "×%d" % perfect_count
			var tw_pc := font.get_string_size(pc_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			draw_string(font, Vector2(w - tw_pc, y_wh), pc_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_ACCENT if combo_nhip > 0 else COL_TEXT_SUB)

		var wh_by := y_wh + 4.0
		draw_rect(Rect2(0.0, wh_by, w, 5.0), COL_BG_WELL, true)
		var wh_gx := w * clampf(cadence_gold_min, 0.45, 0.85)
		draw_rect(Rect2(wh_gx, wh_by, w - wh_gx, 5.0), Color(0.92, 0.78, 0.34, 0.32), true)
		draw_line(Vector2(wh_gx, wh_by - 1.5), Vector2(wh_gx, wh_by + 6.5), Color(0.96, 0.84, 0.44, 0.85), 1.2)
		var wh_fill := COL_DANGER if truot_t > 0.0 else (COL_WARN if lech_nhip_t > 0.0 else (COL_ACCENT if (nhip_vang_mo or perfect_flash > 0.15) else Color(0.58, 0.62, 0.68, 0.78)))
		draw_rect(Rect2(0.0, wh_by, w * clampf(whip_ready, 0.0, 1.0), 5.0), wh_fill, true)


## 5) Dải phím ngữ cảnh chuẩn game Steam PC (nền kính mờ tinh gọn chống chói trên mặt nước, tự đổi theo trạng thái chơi).
class KeycapHintBar extends Control:
	var items: Array = []   # [[key, desc], ...]
	var pill_w := 0.0

	func tinh_rong() -> float:
		if items.is_empty():
			pill_w = 0.0
			return 0.0
		var font: Font = FONT_UI_BOLD
		var total_w := 0.0
		for it in items:
			var kw := font.get_string_size(str(it[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 8.0
			var dw := font.get_string_size(str(it[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			total_w += kw + 4.0 + dw + 12.0
		total_w = maxf(total_w - 12.0, 0.0)
		pill_w = total_w + 20.0
		return pill_w

	func _draw() -> void:
		if items.is_empty():
			return
		var font: Font = FONT_UI_BOLD
		var total_w := 0.0
		var widths: Array = []
		for it in items:
			var kw := font.get_string_size(str(it[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 8.0
			var dw := font.get_string_size(str(it[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			widths.append([kw, dw])
			total_w += kw + 4.0 + dw + 12.0
		total_w = maxf(total_w - 12.0, 0.0)
		pill_w = total_w + 20.0

		var x := (size.x - total_w) * 0.5
		var cy := size.y * 0.5
		# Nền kính mảnh ôm sát dải phím để đọc rõ trên cả phản xạ nước sáng
		var pill_r := Rect2(x - 10.0, cy - 11.0, total_w + 20.0, 22.0)
		draw_rect(pill_r, Color(0.045, 0.049, 0.055, 0.72), true)
		draw_rect(pill_r, Color(1.0, 1.0, 1.0, 0.11), false, 1.0)
		for i in items.size():
			var k_txt := str(items[i][0])
			var d_txt := str(items[i][1])
			var kw: float = float(widths[i][0])
			var dw: float = float(widths[i][1])
			var kr := Rect2(x, cy - 7.0, kw, 14.0)
			draw_rect(kr, Color(0.11, 0.12, 0.14, 0.90), true)
			draw_rect(kr, Color(0.88, 0.75, 0.44, 0.42), false, 1.0)
			draw_string(font, Vector2(x + 4.0, cy + 3.2), k_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_ACCENT)
			var dx := x + kw + 4.0
			draw_string(font, Vector2(dx, cy + 3.2), d_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.88, 0.90, 0.91, 0.94))
			x = dx + dw + 12.0


## 6) Tâm ngắm tối giản + chỉ báo góc ngẩng/cúi (chỉ hiện khi ĐÃ TẮT TRỎ CHUỘT để căn hướng xoay Lên/Xuống 360° siêu mượt).
class CrosshairCtrl extends Control:
	var pitch_deg := 0.0

	func _draw() -> void:
		var c := size * 0.5
		# Vòng viền tối mảnh + chấm ngà vàng trung tâm (nổi rõ trên cả mây sáng lẫn bùn tối)
		draw_circle(c, 3.8, Color(0.02, 0.025, 0.035, 0.62))
		draw_circle(c, 2.0, Color(0.96, 0.90, 0.72, 0.92))
		# Hai vạch chân trời siêu mảnh + số độ ngẩng/cúi khi người chơi quay chuột lên/xuống > 12°
		if absf(pitch_deg) > 12.0:
			var col_t := Color(0.92, 0.79, 0.46, 0.78)
			draw_line(c + Vector2(-12.0, 0.0), c + Vector2(-6.5, 0.0), col_t, 1.3, true)
			draw_line(c + Vector2(6.5, 0.0), c + Vector2(12.0, 0.0), col_t, 1.3, true)
			var txt := "%+d°" % int(round(pitch_deg))
			draw_string(FONT_UI_BOLD, c + Vector2(15.0, 3.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.02, 0.025, 0.035, 0.85))
			draw_string(FONT_UI_BOLD, c + Vector2(14.0, 2.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, col_t)


var cau_hinh: Node3D
var anh_sang: AnhSang
var camera: Camera3D
var san_dua: Node3D

var _root_ui: Control
var _cam_ung_mobile: Control
var _la_mobile := false
var _last_safe_area := Rect2i()
var _btn_hien_ui: Button
var _an_ui := false
var _tap_trung := false          # Chế độ Tập Trung Đua [F6] (chỉ giữ Telemetry + Truy đuổi)
var _che_do_2p := false
var _drawer_open := false
var _drawer_tab := 0             # 0: Đua & AI, 1: Cam & Map, 2: Hệ thống
var _touch_pad_on := false

# Top-Center
var _box_compass: VBoxContainer
var _la_ban: LaBanCtrl
var _lbl_khu_vuc: Label

# Top-Left
var _lbl_che_do: Label
var _lbl_vong_pill: Label
var _pursuit: PursuitBarCtrl
var _panel_minimap: PanelContainer
var _panel_status_left: PanelContainer
var _minimap: MinimapCtrl
var _minimap_user_on := true

# Top-Right Pill & 3-Tab Quick-Hub Drawer [O]
var _box_top_right: VBoxContainer
var _lbl_fps: Label
var _lbl_gio: Label
var _btn_drawer: Button
var _btn_mua_giai_top: Button
var _btn_che_do_top: Button
var _panel_drawer: PanelContainer
var _btns_drawer_tabs: Array[Button] = []
var _drawer_pages: Array[Control] = []
var _btns_do_hoa: Array[Button] = []
var _btns_buoi: Array[Button] = []
var _btns_do_kho: Array[Button] = []
var _btns_mat_san: Array[Button] = []
var _btns_ai_tc: Array[Button] = []
var _btns_goc_cam: Array[Button] = []
var _btn_tua: Button
var _btn_am_thanh: Button
var _lbl_nhac_cur: Label
var _btn_giong_noi: Button
var _btn_phu_de: Button
var _btn_vol_nhac: Button
var _btn_vol_giong: Button
var _btn_vol_sfx: Button
var _btn_slowmo: Button
var _btn_minimap: Button
var _btn_qa: Button
var _btn_may_khoi: Button
var _btn_vai: Button
var _btn_cam_1: Button
var _btn_cam_3: Button
var _btn_khoa_chuot: Button
var _btn_touch_pad: Button
var _btn_hud_full: Button
var _btn_hud_focus: Button
var _btn_drawer_lai: Button
var _btn_drawer_di_bo: Button
var _btn_cutscene_auto: Button
var _btn_chuong_bo: Button
var _btn_native_1080: Button
var _btn_cas_sharp: Button
var _lbl_sens_val: Label
var _lbl_pitch_val: Label
var _btn_invert_y: Button
var _btn_smooth_m: Button
var _btn_auto_center: Button
var _dang_cutscene := false

# Bottom-Left Quick Action Bar (đầy đủ nút cốt lõi, gọn 1 hàng)
var _panel_quick: PanelContainer
var _btn_dua_ngay: Button
var _btn_lai: Button
var _btn_len_xuong: Button
var _btn_cam_quick: Button
var _btn_cu_chi_quick: Button
var _btn_chuot_quick: Button
var _btn_map_quick: Button
var _btn_am_quick: Button

# Bottom-Left Character Action & Gesture Bar (bật/tắt [J], tự đổi nút Đi Bộ <-> Đứng Bừa!)
var _panel_hanh_dong: PanelContainer
var _hb_hd_di_bo: HBoxContainer
var _hb_hd_dua_bo: HBoxContainer
var _hanh_dong_bar_on := true
var _hd_last_di_bo := -1
var _btn_hd_cui: Button
var _btn_hd_luot: Button
var _btns_hd_walk_cc: Array[Button] = []
var _btns_hd_race_cc: Array[Button] = []
var _btn_hd_nup_gio: Button

# Bottom-Center Context Keycap Bar
var _keycap_bar: KeycapHintBar
var _last_hint_mode := -1

# Bottom-Right Telemetry Pod + Optional Mouse Pad
var _panel_tele: PanelContainer
var _tele: TelemetryClusterCtrl
var _box_nut_lai: HBoxContainer
var _box_nut_di_bo: HBoxContainer
var _btn_chay_nhanh: Button

# Center Overlays & Modals
var _lbl_dem_nguoc: Label
var _panel_callout: PanelContainer
var _lbl_ky_nang: Label
var _btn_tuong_tac: Button
var _panel_toast: PanelContainer
var _lbl_toast: Label
var _toast_t := 0.0
var _panel_phu_de: PanelContainer
var _lbl_pd_spk: Label
var _lbl_pd_txt: Label
var _phu_de_t := 0.0
var _am_da_ket_noi := false
var _panel_chuot_guide: PanelContainer
var _lbl_chuot_guide: Label
var _crosshair: CrosshairCtrl
var _last_pitch_draw := -999.0

var _panel_ket_qua: PanelContainer
var _lbl_kq_tieu_de: Label
var _lbl_kq_sao: Label
var _lbl_kq_chi_tiet: Label
var _btn_kq_dua_lai: Button
var _btn_kq_phu: Button
var _kq_la_2p := false
var _kq_la_mg := false
var _kq_che_do := 0
var _kq_bo3_xong := true

var _panel_mua_giai: PanelContainer
var _lbl_mg_status: Label
var _lbl_mg_giong_desc: Label
var _lbl_mg_muc_tieu: Label
var _lbl_mg_changs: Array[Label] = []
var _lbl_mg_stats: Array[Label] = []
var _btns_mg_up: Array[Button] = []
var _btns_mg_giong: Array[Button] = []
var _btns_mg_cham: Array[Button] = []
var _btns_mg_long: Array[Button] = []
var _btns_mg_ao: Array[Button] = []
var _btn_mg_thi_dau: Button

var _panel_che_do: PanelContainer
var _cd_tab := 0
var _btns_cd_tabs: Array[Button] = []
var _cd_pages: Array[Control] = []
var _lbl_tt_rows: Array[Label] = []
var _lbl_ld_info: Label
var _lbl_ld_perks: Label
var _btn_ld_start: Button
var _btn_ld_cont: Button
var _lbl_th_rows: Array[Label] = []

var _panel_perk: PanelContainer
var _lbl_perk_hdr: Label
var _btns_perk_choice: Array[Button] = []
var _lbls_perk_desc: Array[Label] = []

var _panel_help: PanelContainer
var _panel_qa: PanelContainer
var _lbl_qa_noi_dung: Label
var _modal_scrim: ColorRect
var _bbc_hud: BackBufferCopy
var _bbc_modal: BackBufferCopy
var _vb_left: VBoxContainer
var _sanh_vao: CanvasLayer
var _hud_glass_items: Array[Dictionary] = []
var _vp_w := 1920.0

# StyleBoxes (khởi tạo 1 lần)
var _st_panel: StyleBoxFlat
var _st_modal: StyleBoxFlat
var _st_well: StyleBoxFlat
var _st_btn: StyleBoxFlat
var _st_btn_hover: StyleBoxFlat
var _st_btn_active: StyleBoxFlat
var _st_btn_chinh: StyleBoxFlat
var _st_btn_chinh_h: StyleBoxFlat
var _st_btn_ghost: StyleBoxFlat
var _st_btn_ghost_h: StyleBoxFlat

# Nhịp cập nhật tối ưu CPU + bộ đệm la bàn 0 cấp phát
var _t_fast := 0.0
var _t_slow := 0.0
var _t_qa := 0.0
var _prev_gap := -1.0
var _closing_mps_smooth := 0.0
var _last_yaw := -999.0
var _moc_static_ready := false
var _moc_static_w: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _moc_pool: Array[Dictionary] = [
	{"ten": "Bò", "goc": 0.0, "dist": 0.0, "chinh": true},
	{"ten": "Miêu Tiên", "goc": 0.0, "dist": 0.0, "chinh": false},
	{"ten": "Khán đài", "goc": 0.0, "dist": 0.0, "chinh": false},
	{"ten": "Xóm Mèo", "goc": 0.0, "dist": 0.0, "chinh": false},
	{"ten": "Chuồng Bò", "goc": 0.0, "dist": 0.0, "chinh": false},
]
var _moc_active: Array = []
var _last_lb_origin := Vector3(1e9, 0.0, 0.0)
var _last_lb_ox := Vector3(1e9, 0.0, 0.0)
const _PACE_LENS := [86.0, 20.420352, 14.0, 20.420352, 86.0, 20.420352, 14.0, 20.420352]
const _PACE_TURN := [false, true, false, true, false, true, false, true]


func khoi_tao(cfg: Node3D, as_ref: AnhSang, cam_ref: Camera3D, san_ref: Node3D, mo_sanh := false) -> void:
	cau_hinh = cfg
	anh_sang = as_ref
	camera = cam_ref
	san_dua = san_ref
	layer = 10
	_tao_styles()
	_dung_giao_dien()
	if san_dua:
		if san_dua.has_signal("trang_thai_doi"):
			san_dua.connect("trang_thai_doi", _hien_toast)
		if san_dua.has_signal("ket_thuc_luot_dua"):
			san_dua.connect("ket_thuc_luot_dua", _hien_ket_qua)
		if san_dua.has_signal("doi_che_do_2p"):
			san_dua.connect("doi_che_do_2p", _khi_doi_2p)
		if san_dua.has_signal("bat_dau_luot_dua_moi"):
			san_dua.connect("bat_dau_luot_dua_moi", _khi_bat_dau_luot_moi)
		if san_dua.has_signal("trang_thai_cutscene"):
			san_dua.connect("trang_thai_cutscene", _khi_doi_cutscene)
		if san_dua.has_signal("hien_chon_perk_loi_dai"):
			san_dua.connect("hien_chon_perk_loi_dai", _hien_bang_chon_perk)
		_ket_noi_am_thanh()
		call_deferred("_ket_noi_am_thanh")
	if camera:
		if camera.has_signal("khoa_chuot_doi"):
			camera.connect("khoa_chuot_doi", _khi_doi_khoa_chuot)
		if camera.has_signal("cai_dat_chuot_doi"):
			camera.connect("cai_dat_chuot_doi", _cap_nhat_cham)
	_sanh_vao = ManHinhVaoGame.new()
	_sanh_vao.name = "ManHinhVaoGame"
	add_child(_sanh_vao)
	_sanh_vao.call("khoi_tao", cfg, as_ref, san_ref)
	_sanh_vao.connect("chon_vao_dua", func() -> void:
		_khi_dong_sanh()
		if san_dua and san_dua.has_method("bat_dau_luot_dua"):
			san_dua.call("bat_dau_luot_dua")
	)
	_sanh_vao.connect("chon_mua_giai", func() -> void:
		_khi_dong_sanh()
		_chuyen_bang_mua_giai()
	)
	_sanh_vao.connect("chon_che_do_mo_rong", func(tab_i: int) -> void:
		_khi_dong_sanh()
		_mo_bang_che_do(tab_i)
	)
	_sanh_vao.connect("chon_2_nguoi", func() -> void:
		_khi_dong_sanh()
		if san_dua and san_dua.has_method("chuyen_2_nguoi_choi"):
			san_dua.call("chuyen_2_nguoi_choi")
	)
	_sanh_vao.connect("chon_kham_pha", func() -> void:
		_khi_dong_sanh()
		if san_dua and san_dua.has_method("xuong_bo_di_map"):
			san_dua.call("xuong_bo_di_map")
	)
	_sanh_vao.connect("chon_chuong_bo", func() -> void:
		_khi_dong_sanh()
		if san_dua and san_dua.has_method("chuyen_tham_quan_chuong_bo"):
			san_dua.call("chuyen_tham_quan_chuong_bo")
	)
	_sanh_vao.connect("chon_dat_bo_ra_san", func() -> void:
		_khi_dong_sanh()
		if san_dua and san_dua.has_method("bat_dau_dat_bo_chuong"):
			san_dua.call("bat_dau_dat_bo_chuong")
	)
	_sanh_vao.connect("chon_cutscene", func() -> void:
		_khi_dong_sanh()
		if san_dua and san_dua.has_method("phat_cutscene_intro"):
			san_dua.call("phat_cutscene_intro")
	)
	_sanh_vao.connect("chon_phim_tat", func() -> void:
		_khi_dong_sanh()
		_chuyen_bang_phim_tat()
	)
	_sanh_vao.connect("dong_sanh", _khi_dong_sanh)
	_cap_nhat_cham()
	var vp := get_viewport()
	if vp:
		_vp_w = vp.get_visible_rect().size.x
		vp.size_changed.connect(func() -> void:
			if is_instance_valid(vp):
				_vp_w = vp.get_visible_rect().size.x
				_dong_bo_kich_thuoc_kinh_hud()
		)
	if mo_sanh:
		_mo_sanh_vao(0)


func _nha_khoa_chuot() -> void:
	if camera and bool(camera.get("khoa_chuot")) and camera.has_method("dat_khoa_chuot"):
		camera.call("dat_khoa_chuot", false, true)


func _khi_doi_khoa_chuot(bat: bool, tam_mo_alt: bool) -> void:
	if _la_mobile:
		bat = false
		tam_mo_alt = false
	if _panel_chuot_guide:
		_panel_chuot_guide.visible = bat
		if bat and _lbl_chuot_guide:
			if tam_mo_alt:
				_set_lbl(_lbl_chuot_guide, "◎ ĐANG TẠM HIỆN TRỎ [ALT] · Bấm nút HUD rồi thả [ALT] để ẩn lại trỏ")
				_set_lbl_col(_lbl_chuot_guide, COL_TEXT)
			else:
				_set_lbl(_lbl_chuot_guide, "◉ ĐÃ TẮT TRỎ CHUỘT · Di chuột xoay Lên/Xuống 360° · [TAB] / [ESC] Hiện lại trỏ · Giữ [ALT] bấm HUD")
				_set_lbl_col(_lbl_chuot_guide, COL_ACCENT)
			_panel_chuot_guide.reset_size()
	if _panel_toast:
		_panel_toast.offset_top = 112 if bat else 80
	if _crosshair:
		_crosshair.visible = bat and not tam_mo_alt
	if _btn_chuot_quick:
		_btn_chuot_quick.text = "Hiện trỏ [Tab]" if bat else "Ẩn trỏ [Tab]"
		_style_nut(_btn_chuot_quick, "active" if bat else "thuong", 10)
	_last_hint_mode = -1
	_cap_nhat_cham()


func _sfx_ui(loai := "click") -> void:
	if san_dua == null:
		return
	var am: Variant = san_dua.get("am_thanh")
	if is_instance_valid(am) and am.has_method("phat_ui"):
		am.call("phat_ui", loai)


func _doi_nhac_le_hoi() -> void:
	if san_dua == null:
		return
	var am: Variant = san_dua.get("am_thanh")
	if is_instance_valid(am) and am.has_method("doi_bai_nhac_ke_tiep"):
		var ten: String = str(am.call("doi_bai_nhac_ke_tiep"))
		_hien_toast("♪ Nhạc lễ hội [L]: %s" % ten)


func _reset_ui_lai_inputs() -> void:
	if san_dua == null:
		return
	for d_key in ["doi_sau", "doi_truoc"]:
		var d: Variant = san_dua.get(d_key)
		if is_instance_valid(d):
			d.set("ui_steer", 0.0)
			d.set("ui_thuc", false)
			d.set("ui_ghim", false)
	var nv: Variant = san_dua.get("nguoi_choi")
	if is_instance_valid(nv):
		nv.set("ui_chay", false)
		nv.set("ui_nhay", false)


func _dong_bo_kich_thuoc_kinh_hud() -> void:
	for gi in _hud_glass_items:
		var h: Control = gi["host"]
		var m: ShaderMaterial = gi["mat"]
		if is_instance_valid(h) and h.visible and m != null:
			var sz := h.size
			if sz.x > 2.0 and sz.y > 2.0 and sz != gi["last_sz"]:
				gi["last_sz"] = sz
				m.set_shader_parameter(&"rect_size", sz)


func _dam_bao_hien_hud() -> void:
	if _an_ui:
		_an_ui = false
		if _root_ui: _root_ui.visible = true
		if _bbc_hud: _bbc_hud.visible = true
		if _btn_hien_ui:
			_btn_hien_ui.visible = _tap_trung
			_btn_hien_ui.text = _loc_nhan_mobile("HUD đầy đủ [F6]")
			_btn_hien_ui.reset_size()


func _khi_bat_dau_luot_moi() -> void:
	if _panel_ket_qua and _panel_ket_qua.visible:
		_panel_ket_qua.visible = false
	_cap_nhat_scrim()


func _khi_doi_cutscene(dang_chay: bool) -> void:
	_dang_cutscene = dang_chay
	if dang_chay:
		_dong_panel_dang_mo()
		_reset_ui_lai_inputs()
		_nha_khoa_chuot()
		if _root_ui: _root_ui.visible = false
		if _bbc_hud: _bbc_hud.visible = false
		if _btn_hien_ui: _btn_hien_ui.visible = false
	elif not _che_do_2p and not (_sanh_vao != null and bool(_sanh_vao.get("dang_mo"))):
		if _root_ui: _root_ui.visible = not _an_ui
		if _bbc_hud: _bbc_hud.visible = not _an_ui
		if _btn_hien_ui: _btn_hien_ui.visible = _an_ui or _tap_trung
		_cap_nhat_cham()
		_dong_bo_kich_thuoc_kinh_hud()
	_cap_nhat_chan_ui()


func _cap_nhat_chan_ui() -> void:
	if san_dua == null:
		return
	var hub_mo: bool = _sanh_vao != null and (_sanh_vao.get("dang_mo") == true)
	var co_modal := (_panel_mua_giai != null and _panel_mua_giai.visible) \
			or (_panel_che_do != null and _panel_che_do.visible) \
			or (_panel_perk != null and _panel_perk.visible) \
			or (_panel_help != null and _panel_help.visible) \
			or (_panel_ket_qua != null and _panel_ket_qua.visible)
	san_dua.set("chan_dieu_khien_ui", hub_mo or co_modal or (_la_mobile and _drawer_open))


func _mo_sanh_vao(banner_idx := -1) -> void:
	if _sanh_vao == null or _che_do_2p:
		return
	if san_dua != null and san_dua.has_method("dang_cutscene") and bool(san_dua.call("dang_cutscene")):
		var cs_n: Variant = san_dua.get("cutscene")
		if is_instance_valid(cs_n) and cs_n.has_method("bo_qua"):
			cs_n.call("bo_qua")
	_dong_panel_dang_mo()
	_reset_ui_lai_inputs()
	_nha_khoa_chuot()
	if _root_ui:
		_root_ui.visible = false
	if _bbc_hud:
		_bbc_hud.visible = false
	if _btn_hien_ui:
		_btn_hien_ui.visible = false
	_sanh_vao.call("bat", banner_idx)
	_cap_nhat_chan_ui()


func _khi_dong_sanh() -> void:
	if _che_do_2p:
		_cap_nhat_chan_ui()
		return
	if _root_ui:
		_root_ui.visible = not _an_ui
	if _bbc_hud:
		_bbc_hud.visible = not _an_ui
	if _btn_hien_ui:
		_btn_hien_ui.visible = _an_ui or _tap_trung
	_cap_nhat_cham()
	_dong_bo_kich_thuoc_kinh_hud()
	_cap_nhat_chan_ui()
	if camera and camera.has_method("tu_dong_bat_khoa_chuot") and not _dang_cutscene:
		camera.call_deferred("tu_dong_bat_khoa_chuot")


## Gắn nền kính mờ GPU (Frosted Glass) đúng chuẩn Godot 4:
## PanelContainer đặt 0-margin để lớp kính mờ phủ trọn 100% viền ngoài; trả về MarginContainer con để đặt nội dung có lề đều 4 phía!
func _gan_nen_kinh_mo(pc: PanelContainer, rad := 5.0, blur := 1.9, px := 10, py := 7, tint_t := Color(0.052, 0.060, 0.074, 0.72), tint_b := Color(0.036, 0.042, 0.054, 0.82)) -> MarginContainer:
	var emp := StyleBoxEmpty.new()
	pc.add_theme_stylebox_override("panel", emp)
	var bg := ColorRect.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SH_GLASS_MOBILE if _la_mobile else SH_GLASS
	mat.set_shader_parameter("blur_lod", blur)
	mat.set_shader_parameter("blur_radius", 2.0)
	mat.set_shader_parameter("corner_radius", rad)
	mat.set_shader_parameter("tint_top", tint_t)
	mat.set_shader_parameter("tint_bottom", tint_b)
	mat.set_shader_parameter("rim_color", Color(0.95, 0.89, 0.74, 0.22))
	mat.set_shader_parameter("sheen_color", Color(0.96, 0.88, 0.72, 0.06))
	mat.set_shader_parameter("sheen_speed", 0.04)
	bg.material = mat
	pc.add_child(bg)
	_hud_glass_items.append({"host": pc, "mat": mat, "last_sz": Vector2.ZERO})

	var mc := MarginContainer.new()
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.add_theme_constant_override("margin_left", px)
	mc.add_theme_constant_override("margin_right", px)
	mc.add_theme_constant_override("margin_top", py)
	mc.add_theme_constant_override("margin_bottom", py)
	pc.add_child(mc)
	return mc


## Mở sẵn 1 panel cụ thể (hỗ trợ kiểm thử giao diện tự động).
func mo_panel_kiem_thu(ten: String) -> void:
	match ten:
		"hub":
			_mo_sanh_vao(0)
		"hub_1":
			_mo_sanh_vao(1)
		"hub_2":
			_mo_sanh_vao(2)
		"hub_3":
			_mo_sanh_vao(3)
		"hub_3d":
			_mo_sanh_vao(4)
		"drawer":
			_dat_drawer(true)
			_chon_tab_drawer(0)
		"drawer_cam":
			_dat_drawer(true)
			_chon_tab_drawer(1)
		"drawer_sys":
			_dat_drawer(true)
			_chon_tab_drawer(2)
		"drawer_qa":
			_dat_drawer(true)
			_chon_tab_drawer(0)
			if _panel_qa:
				_panel_qa.visible = true
				_cap_nhat_vi_tri_qa()
		"muagiai":
			_chuyen_bang_mua_giai()
		"chedo":
			_mo_bang_che_do(0)
		"chedo_ld":
			_mo_bang_che_do(1)
		"chedo_th":
			_mo_bang_che_do(2)
		"help":
			if _panel_help:
				_panel_help.visible = true
				_panel_help.reset_size()
				_dong_bo_kich_thuoc_kinh_hud()
				_cap_nhat_scrim()
		"focus":
			_dat_che_do_tap_trung(true)
		"2p":
			if san_dua and san_dua.has_method("chuyen_2_nguoi_choi"):
				san_dua.call("chuyen_2_nguoi_choi")
		"fp_drive":
			if san_dua and san_dua.has_method("chuyen_tu_lai"):
				san_dua.call("chuyen_tu_lai")
			if camera and camera.has_method("bat_thu_1_hien_tai"):
				camera.call("bat_thu_1_hien_tai")
		"tp_drive":
			if san_dua and san_dua.has_method("chuyen_tu_lai"):
				san_dua.call("chuyen_tu_lai")
			if camera and camera.has_method("bat_thu_3_hien_tai"):
				camera.call("bat_thu_3_hien_tai")
		"fp_walk":
			if san_dua and san_dua.has_method("xuong_bo_di_map"):
				san_dua.call("xuong_bo_di_map")
			if camera and camera.has_method("bat_thu_1_hien_tai"):
				camera.call("bat_thu_1_hien_tai")
		"tp_walk":
			if san_dua and san_dua.has_method("xuong_bo_di_map"):
				san_dua.call("xuong_bo_di_map")
			if camera and camera.has_method("bat_thu_3_hien_tai"):
				camera.call("bat_thu_3_hien_tai")
		"chuong_bo":
			if san_dua and san_dua.has_method("chuyen_tham_quan_chuong_bo"):
				san_dua.call("chuyen_tham_quan_chuong_bo")
		"cutscene":
			if san_dua and san_dua.has_method("phat_cutscene_intro"):
				san_dua.call("phat_cutscene_intro")


func _tao_box(bg: Color, border: Color, bw := 1, rad := 5, pad_x := 8, pad_y := 5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


func _tao_styles() -> void:
	_st_panel = _tao_box(COL_BG, COL_BORDER, 1, 5, 10, 7)
	_st_modal = _tao_box(COL_BG_DEEP, Color(1.0, 1.0, 1.0, 0.16), 1, 6, 14, 12)
	_st_well = _tao_box(COL_BG_WELL, Color(1.0, 1.0, 1.0, 0.08), 1, 4, 10, 7)
	_st_btn = _tao_box(Color(0.065, 0.075, 0.092, 0.90), Color(1.0, 1.0, 1.0, 0.15), 1, 4, 8, 4)
	_st_btn_hover = _tao_box(Color(0.17, 0.185, 0.205, 0.92), Color(1.0, 1.0, 1.0, 0.24), 1, 4, 8, 4)
	_st_btn_active = _tao_box(Color(0.20, 0.175, 0.12, 0.94), COL_BORDER_HI, 1, 4, 8, 4)
	_st_btn_chinh = _tao_box(Color(0.36, 0.27, 0.125, 0.97), COL_ACCENT, 1, 4, 10, 5)
	_st_btn_chinh_h = _tao_box(Color(0.45, 0.34, 0.16, 1.0), Color(0.98, 0.86, 0.56, 1.0), 1, 4, 10, 5)
	_st_btn_ghost = _tao_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 4, 6, 3)
	_st_btn_ghost_h = _tao_box(Color(1.0, 1.0, 1.0, 0.09), Color(1.0, 1.0, 1.0, 0.16), 1, 4, 6, 3)


func _style_nut(btn: Button, loai := "thuong", fsz := 11) -> void:
	if btn == null:
		return
	var eff_fsz := maxi(fsz, 12) if _la_mobile else fsz
	if btn.has_meta("st_loai") and str(btn.get_meta("st_loai")) == loai and btn.has_meta("st_fsz") and int(btn.get_meta("st_fsz")) == eff_fsz:
		return
	btn.set_meta("st_loai", loai)
	btn.set_meta("st_fsz", eff_fsz)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.add_theme_font_override("font", FONT_UI_BOLD)
	btn.add_theme_font_size_override("font_size", eff_fsz)
	match loai:
		"chinh":
			btn.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.92))
			btn.add_theme_color_override("font_pressed_color", COL_ACCENT)
			btn.add_theme_stylebox_override("normal", _st_btn_chinh)
			btn.add_theme_stylebox_override("hover", _st_btn_chinh_h)
			btn.add_theme_stylebox_override("pressed", _st_btn_active)
		"active":
			btn.add_theme_color_override("font_color", COL_ACCENT)
			btn.add_theme_color_override("font_hover_color", Color(0.98, 0.88, 0.60))
			btn.add_theme_color_override("font_pressed_color", COL_ACCENT)
			btn.add_theme_stylebox_override("normal", _st_btn_active)
			btn.add_theme_stylebox_override("hover", _st_btn_chinh_h)
			btn.add_theme_stylebox_override("pressed", _st_btn_active)
		"ghost":
			btn.add_theme_color_override("font_color", COL_TEXT_SUB)
			btn.add_theme_color_override("font_hover_color", COL_TEXT)
			btn.add_theme_color_override("font_pressed_color", COL_ACCENT)
			btn.add_theme_stylebox_override("normal", _st_btn_ghost)
			btn.add_theme_stylebox_override("hover", _st_btn_ghost_h)
			btn.add_theme_stylebox_override("pressed", _st_btn_active)
		_:
			btn.add_theme_color_override("font_color", COL_TEXT)
			btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
			btn.add_theme_color_override("font_pressed_color", COL_ACCENT)
			btn.add_theme_stylebox_override("normal", _st_btn)
			btn.add_theme_stylebox_override("hover", _st_btn_hover)
			btn.add_theme_stylebox_override("pressed", _st_btn_active)


func _loc_nhan_mobile(txt: String) -> String:
	if not _la_mobile:
		return txt
	if txt == "Phím [H]":
		return "Hướng dẫn"
	var s := txt.replace(" ( [ )", "").replace(" ( ] )", "")
	var lb := s.find(" [")
	if lb >= 0:
		var rb := s.find("]", lb)
		if rb > lb:
			s = (s.substr(0, lb) + s.substr(rb + 1)).strip_edges()
	return s


func _tao_nut(text: String, cb: Callable, loai := "thuong", fsz := 11, tip := "") -> Button:
	var b := Button.new()
	b.text = _loc_nhan_mobile(text)
	b.tooltip_text = tip
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if _la_mobile:
		b.custom_minimum_size = Vector2(0, 32)
	_style_nut(b, loai, fsz)
	if cb.is_valid():
		b.pressed.connect(func() -> void:
			_sfx_ui("chon" if loai == "chinh" else "click")
			cb.call()
		)
	return b


func _tao_lbl(txt: String, fsz := 11, col := COL_TEXT, dam := false) -> Label:
	var l := Label.new()
	l.text = txt
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", FONT_UI_BOLD if dam else FONT_UI)
	l.add_theme_font_size_override("font_size", maxi(fsz, 11) if _la_mobile else fsz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.72))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


func _tao_muc_hdr(txt: String) -> Label:
	var l := _tao_lbl(txt, 11 if _la_mobile else 9, COL_TEXT_MUTE, _la_mobile)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	return l


func _set_lbl(l: Label, txt: String) -> void:
	if l != null and l.text != txt:
		l.text = txt


func _set_lbl_col(l: Label, col: Color) -> void:
	if l == null:
		return
	if l.has_meta("c_cur"):
		var cur: Variant = l.get_meta("c_cur")
		if cur is Color and (cur as Color).is_equal_approx(col):
			return
	l.set_meta("c_cur", col)
	l.add_theme_color_override("font_color", col)


func _chuan_hoa_mat_bun(s: String) -> String:
	return s.replace("Ranh sin ", "Rãnh sình ").replace("Nuoc sau ", "Nước sâu ").replace("Bun sin nhao", "Bùn sình nhão").replace("Go bun dac", "Gò bùn đặc")


## Tính cảnh báo khúc cua Rally Pacenote chính xác theo tham số s trên đường đua (A=56, B=20, R=13, 0 cấp phát mảng tạm!).
func _tinh_pacenote(doi: Node3D) -> Array:
	var cv: float = doi.chu_vi
	if cv <= 1.0:
		return ["", false, false]
	var rem := fposmod(doi.s, cv)
	for i in 8:
		var slen: float = _PACE_LENS[i]
		if rem <= slen:
			var left_m := maxf(slen - rem, 0.0)
			if _PACE_TURN[i]:
				return ["↰ ĐANG VÀO CUA · RA THẲNG %.0fm" % left_m, true, false]
			elif left_m <= 22.0:
				return ["↰ CUA TRÁI %.0fm · CHUẨN BỊ GHÌM [S]" % left_m, true, false]
			else:
				return ["↑ ĐOẠN THẲNG %.0fm · THÚC CHUẨN" % left_m, false, true]
		rem -= slen
	return ["↰ ĐANG VÀO CUA", true, false]


func _dung_giao_dien() -> void:
	_la_mobile = _la_mobile_ui()
	_root_ui = Control.new()
	_root_ui.name = "RootUI"
	_root_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root_ui)
	_ap_dung_safe_area_mobile()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_ap_dung_safe_area_mobile):
		get_viewport().size_changed.connect(_ap_dung_safe_area_mobile)

	# 1 BackBufferCopy duy nhất làm nền kính mờ cho toàn bộ HUD (TẮT HOÀN TOÀN trên Mobile TBDR -> 0 copy backbuffer!)
	_bbc_hud = BackBufferCopy.new()
	_bbc_hud.copy_mode = BackBufferCopy.COPY_MODE_DISABLED if _la_mobile else BackBufferCopy.COPY_MODE_VIEWPORT
	_root_ui.add_child(_bbc_hud)

	_dung_la_ban_giua_tren()
	_dung_cum_tren_trai_va_minimap()
	_dung_cum_tren_phai()
	_dung_cum_duoi_trai()
	_dung_cum_duoi_giua_keycaps()
	_dung_cum_duoi_phai()
	_dung_tuong_tac_va_dem_nguoc()

	# Bộ điều khiển cảm ứng đa điểm 2 ngón + Gyro cho Note 20 Ultra (tự bật khi chạy Android / --mobile!)
	if _la_mobile:
		_cam_ung_mobile = DieuKhienCamUng.new()
		_cam_ung_mobile.set_anchors_preset(Control.PRESET_FULL_RECT)
		_cam_ung_mobile.call("khoi_tao", san_dua, camera)
		_root_ui.add_child(_cam_ung_mobile)
		_hanh_dong_bar_on = false
		if _keycap_bar:
			_keycap_bar.visible = false
		if _panel_hanh_dong:
			_panel_hanh_dong.visible = false
		if _panel_quick:
			_panel_quick.visible = false
		if _panel_tele:
			_panel_tele.offset_bottom = -346
			_panel_tele.offset_top = -456
		if _btn_tuong_tac:
			_btn_tuong_tac.offset_top = -84
			_btn_tuong_tac.offset_bottom = -44

	# Lớp làm tối nhẹ toàn màn hình khi mở modal trung tâm (Mùa giải / Phím tắt / Kết quả)
	_modal_scrim = ColorRect.new()
	_modal_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_scrim.color = Color(0.0, 0.0, 0.0, 0.44)
	_modal_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_scrim.visible = false
	_modal_scrim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_dong_panel_dang_mo()
	)
	_root_ui.add_child(_modal_scrim)

	# BackBufferCopy thứ 2 CHỈ bật khi modal đang mở -> tiết kiệm 1 full-screen Vulkan copy + mipmap mỗi khung khi đua!
	_bbc_modal = BackBufferCopy.new()
	_bbc_modal.copy_mode = BackBufferCopy.COPY_MODE_DISABLED if _la_mobile else BackBufferCopy.COPY_MODE_VIEWPORT
	_bbc_modal.visible = false
	_root_ui.add_child(_bbc_modal)

	_dung_bang_mua_giai()
	_dung_bang_che_do_mo_rong()
	_dung_bang_chon_perk()
	_dung_bang_ket_qua()
	_dung_bang_phim_tat()
	_dung_bang_kiem_tra_qa()

	_btn_hien_ui = _tao_nut("Hiện HUD [U]", _khi_bam_nut_hien_ui, "thuong", 11, "Mở lại giao diện [U / F6]")
	_btn_hien_ui.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_btn_hien_ui.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_btn_hien_ui.offset_left = -14
	_btn_hien_ui.offset_right = -14
	_btn_hien_ui.offset_top = 12
	_btn_hien_ui.offset_bottom = 36
	_btn_hien_ui.visible = false
	add_child(_btn_hien_ui)


## Tự động đệm lề an toàn tránh nốt ruồi camera & cạnh cong 19.3:9 trên Samsung Galaxy Note 20 Ultra!
func _ap_dung_safe_area_mobile() -> void:
	if not _la_mobile or _root_ui == null:
		return
	if not (OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS"):
		return
	var scr := DisplayServer.screen_get_size()
	var safe := DisplayServer.get_display_safe_area()
	_last_safe_area = safe
	if scr.x <= 0 or scr.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return
	var vp_sz := get_viewport().get_visible_rect().size
	if vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		return
	var sx := vp_sz.x / float(scr.x)
	var sy := vp_sz.y / float(scr.y)
	var pad_l := clampf(maxf(float(safe.position.x) * sx, 16.0), 0.0, 72.0)
	var pad_r := clampf(maxf(float(scr.x - (safe.position.x + safe.size.x)) * sx, 16.0), 0.0, 72.0)
	var pad_t := clampf(float(safe.position.y) * sy, 0.0, 44.0)
	var pad_b := clampf(maxf(float(scr.y - (safe.position.y + safe.size.y)) * sy, 10.0), 0.0, 44.0)
	_root_ui.offset_left = pad_l
	_root_ui.offset_right = -pad_r
	_root_ui.offset_top = pad_t
	_root_ui.offset_bottom = -pad_b


func _dung_la_ban_giua_tren() -> void:
	_box_compass = VBoxContainer.new()
	_box_compass.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_box_compass.offset_left = -180
	_box_compass.offset_right = 180
	_box_compass.offset_top = 12
	_box_compass.offset_bottom = 74
	_box_compass.add_theme_constant_override("separation", 3)
	_box_compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ui.add_child(_box_compass)

	_la_ban = LaBanCtrl.new()
	_la_ban.custom_minimum_size = Vector2(360, 40)
	_la_ban.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box_compass.add_child(_la_ban)

	_lbl_khu_vuc = _tao_lbl("Thung Lũng Sương Tiên · 8 Núi, Tỉnh Mèo", 11, Color(0.97, 0.96, 0.93, 0.98))
	_lbl_khu_vuc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_khu_vuc.add_theme_constant_override("outline_size", 4)
	_lbl_khu_vuc.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.88))
	_box_compass.add_child(_lbl_khu_vuc)


func _dung_cum_tren_trai_va_minimap() -> void:
	_vb_left = VBoxContainer.new()
	_vb_left.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_vb_left.offset_left = 14
	_vb_left.offset_top = 12
	_vb_left.offset_right = 266
	_vb_left.add_theme_constant_override("separation", 6)
	_vb_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ui.add_child(_vb_left)

	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_status_left = p
	_vb_left.add_child(p)
	var p_mc := _gan_nen_kinh_mo(p, 5.0, 1.8, 10, 8)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_mc.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hdr)

	_lbl_che_do = _tao_lbl("AI BIỂU DIỄN", 10, COL_TEXT_SUB)
	_lbl_che_do.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_lbl_che_do)

	_lbl_vong_pill = _tao_lbl("ĐÔI SAU", 10, COL_ACCENT)
	_lbl_vong_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hdr.add_child(_lbl_vong_pill)

	_pursuit = PursuitBarCtrl.new()
	_pursuit.custom_minimum_size = Vector2(230, 36)
	_pursuit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_pursuit)

	_panel_minimap = PanelContainer.new()
	_panel_minimap.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_panel_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vb_left.add_child(_panel_minimap)
	var mm_mc := _gan_nen_kinh_mo(_panel_minimap, 5.0, 1.6, 4, 4)

	_minimap = MinimapCtrl.new()
	_minimap.la_mobile = _la_mobile
	_minimap.custom_minimum_size = Vector2(160, 88) if _la_mobile else Vector2(174, 98)
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mm_mc.add_child(_minimap)

	# Thanh nhanh 4 nút Mobile ngay dưới Minimap (đủ 100% phím [G] Đua, [R] Lại, [P] Lái/AI, [C] 5 góc Cam!)
	if _la_mobile:
		var mq_p := PanelContainer.new()
		mq_p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		mq_p.mouse_filter = Control.MOUSE_FILTER_STOP
		_vb_left.add_child(mq_p)
		var mq_mc := _gan_nen_kinh_mo(mq_p, 4.0, 1.5, 6, 4)
		var mq_hb := HBoxContainer.new()
		mq_hb.add_theme_constant_override("separation", 4)
		mq_mc.add_child(mq_hb)
		mq_hb.add_child(_tao_nut("Đua", func() -> void:
			_dong_panel_dang_mo()
			if san_dua and san_dua.has_method("bat_dau_luot_dua"):
				san_dua.call("bat_dau_luot_dua")
				_cap_nhat_cham()
		, "chinh", 11))
		mq_hb.add_child(_tao_nut("Lại", func() -> void:
			_dong_panel_dang_mo()
			if san_dua and san_dua.has_method("dat_lai_luot_dua"):
				san_dua.call("dat_lai_luot_dua")
				_cap_nhat_cham()
		, "thuong", 11))
		mq_hb.add_child(_tao_nut("Lái/AI", func() -> void:
			if san_dua and san_dua.has_method("chuyen_tu_lai"):
				san_dua.call("chuyen_tu_lai")
				_cap_nhat_cham()
		, "thuong", 11))
		mq_hb.add_child(_tao_nut("Cam", func() -> void:
			if camera and camera.has_method("dat_goc"):
				var next_g := 0 if int(camera.get("che_do")) != 0 else (int(camera.get("_goc")) + 1)
				camera.call("dat_goc", next_g)
				_cap_nhat_cham()
		, "thuong", 11))


func _dung_cum_tren_phai() -> void:
	_box_top_right = VBoxContainer.new()
	_box_top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_box_top_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_box_top_right.offset_left = -540
	_box_top_right.offset_right = -14
	_box_top_right.offset_top = 12
	_box_top_right.add_theme_constant_override("separation", 6)
	_box_top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ui.add_child(_box_top_right)

	# Thanh hệ thống 1 hàng rõ ràng (đủ nhãn phím Steam PC, lề kính 12px không bao giờ cắt chữ)
	var pill := PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	pill.mouse_filter = Control.MOUSE_FILTER_STOP
	_box_top_right.add_child(pill)
	var pill_mc := _gan_nen_kinh_mo(pill, 5.0, 1.8, 12, 5)

	var r_top := HBoxContainer.new()
	r_top.add_theme_constant_override("separation", 6)
	pill_mc.add_child(r_top)

	_lbl_fps = _tao_lbl("60 FPS", 11, COL_TEXT_SUB)
	r_top.add_child(_lbl_fps)
	r_top.add_child(_tao_lbl("·", 10, COL_TEXT_MUTE))
	_lbl_gio = _tao_lbl("16:30", 11, COL_TEXT_SUB)
	r_top.add_child(_lbl_gio)

	var sep1 := VSeparator.new()
	sep1.modulate = Color(1, 1, 1, 0.22)
	r_top.add_child(sep1)

	r_top.add_child(_tao_nut("Sảnh" if _la_mobile else "Sảnh [F5]", func() -> void: _mo_sanh_vao(-1), "ghost", 11, "Mở Sảnh Banner Kính Mờ 8 Núi · Tỉnh Mèo [F5]"))

	_btn_mua_giai_top = _tao_nut("Mùa giải" if _la_mobile else "Mùa giải [F7]", _chuyen_bang_mua_giai, "ghost", 11, "Mùa Giải 8 Núi · 4 Vòng · Giống bò & Chăm bò [F7]")
	r_top.add_child(_btn_mua_giai_top)

	_btn_che_do_top = _tao_nut("Chế độ" if _la_mobile else "Chế độ [F4]", func() -> void: _chuyen_bang_che_do(), "ghost", 11, "Bấm Giờ Ghost · Lôi Đài Bất Bại · 4 Thử Thách Kỹ Năng [F4]")
	r_top.add_child(_btn_che_do_top)

	if not _la_mobile:
		r_top.add_child(_tao_nut("2P [F8]", func() -> void:
			if san_dua and san_dua.has_method("chuyen_2_nguoi_choi"):
				san_dua.call("chuyen_2_nguoi_choi")
		, "ghost", 11, "Chế độ 2 Người Chơi chia đôi màn hình [F8]"))

	_btn_drawer = _tao_nut("Cài đặt" if _la_mobile else "Điều khiển [O]", _chuyen_drawer, "ghost", 11, "Mở bảng Điều Khiển 3 Tab: Đua & AI · Cam & Map · Hệ thống [O]")
	r_top.add_child(_btn_drawer)

	r_top.add_child(_tao_nut("Ẩn" if _la_mobile else "Ẩn [U]", _chuyen_an_ui, "ghost", 11, "Ẩn toàn bộ HUD để chụp ảnh sạch [U]"))
	if _la_mobile:
		r_top.add_child(_tao_nut("?", _chuyen_bang_phim_tat, "ghost", 12, "Hướng dẫn cảm ứng đa điểm"))

	# Ngăn kéo Điều Khiển 3 Tab [O] (340px, siêu gọn, 0 tràn chữ, đủ 100% nút; Mobile cuộn mượt 1 ngón vừa khít 783px!)
	_panel_drawer = PanelContainer.new()
	_panel_drawer.custom_minimum_size = Vector2(368 if _la_mobile else 344, 0)
	_panel_drawer.size_flags_horizontal = Control.SIZE_SHRINK_END
	_panel_drawer.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_drawer.visible = false
	_box_top_right.add_child(_panel_drawer)
	var drw_mc := _gan_nen_kinh_mo(_panel_drawer, 6.0, 2.3, 14, 12, Color(0.048, 0.056, 0.072, 0.80), Color(0.032, 0.038, 0.050, 0.90))

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	drw_mc.add_child(dv)

	# Thanh 3 Tab + nút đóng
	var tab_bar := HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 4)
	dv.add_child(tab_bar)
	_btns_drawer_tabs.clear()
	var tab_names := ["Đua & AI", "Cam & Map", "Hệ thống"]
	for i in 3:
		var idx := i
		var bt := _tao_nut(tab_names[i], func() -> void: _chon_tab_drawer(idx), "active" if i == 0 else "thuong", 11)
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btns_drawer_tabs.append(bt)
		tab_bar.add_child(bt)
	tab_bar.add_child(_tao_nut("✕", func() -> void: _dat_drawer(false), "ghost", 11, "Đóng [O / Esc]"))

	var drw_host: Control = dv
	if _la_mobile:
		var drw_sc := ScrollContainer.new()
		drw_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		drw_sc.custom_minimum_size = Vector2(342, 510)
		dv.add_child(drw_sc)
		var drw_inner := VBoxContainer.new()
		drw_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		drw_sc.add_child(drw_inner)
		drw_host = drw_inner

	_drawer_pages.clear()

	# --- TAB 0: ĐUA & AI ---
	var p0 := VBoxContainer.new()
	p0.add_theme_constant_override("separation", 7)
	drw_host.add_child(p0)
	_drawer_pages.append(p0)

	p0.add_child(_tao_muc_hdr("HÀNH ĐỘNG NHANH"))
	var p0_r1 := HBoxContainer.new()
	p0_r1.add_theme_constant_override("separation", 5)
	p0.add_child(p0_r1)
	var b_d1 := _tao_nut("Đua 2 vòng [G]", func() -> void:
		if san_dua and san_dua.has_method("bat_dau_luot_dua"):
			san_dua.call("bat_dau_luot_dua")
			_dat_drawer(false)
	, "chinh", 11)
	b_d1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p0_r1.add_child(b_d1)
	var b_d2 := _tao_nut("Đua lại [R]", func() -> void:
		if san_dua and san_dua.has_method("dat_lai_luot_dua"):
			san_dua.call("dat_lai_luot_dua")
			_dat_drawer(false)
	, "thuong", 11)
	b_d2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p0_r1.add_child(b_d2)

	var p0_r2 := HBoxContainer.new()
	p0_r2.add_theme_constant_override("separation", 5)
	p0.add_child(p0_r2)
	_btn_drawer_lai = _tao_nut("Tự cầm lái [P]", func() -> void:
		if san_dua and san_dua.has_method("chuyen_tu_lai"):
			san_dua.call("chuyen_tu_lai")
			_cap_nhat_cham()
	, "thuong", 11)
	_btn_drawer_lai.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p0_r2.add_child(_btn_drawer_lai)
	_btn_drawer_di_bo = _tao_nut("Xuống đi bộ [E]", func() -> void:
		if san_dua and san_dua.has_method("chuyen_doi_len_xuong"):
			san_dua.call("chuyen_doi_len_xuong")
			_cap_nhat_cham()
	, "thuong", 11)
	_btn_drawer_di_bo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p0_r2.add_child(_btn_drawer_di_bo)

	p0.add_child(_tao_muc_hdr("ĐỐI THỦ AI & VAI THI ĐẤU"))
	var d_ai := HBoxContainer.new()
	d_ai.add_theme_constant_override("separation", 5)
	p0.add_child(d_ai)
	var ten_dk := ["AI Dễ", "AI Vừa", "AI Khó"]
	for i in 3:
		var idx := i
		var b := _tao_nut(ten_dk[i], func() -> void:
			if san_dua and san_dua.has_method("dat_do_kho"):
				san_dua.call("dat_do_kho", idx)
				_cap_nhat_cham()
		, "thuong", 11)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btns_do_kho.append(b)
		d_ai.add_child(b)

	_btn_vai = _tao_nut("Vai: Đôi Sau (Đuổi chạm bừa)", func() -> void:
		if san_dua and san_dua.has_method("doi_vai_doi_bo"):
			san_dua.call("doi_vai_doi_bo")
			_cap_nhat_cham()
	, "thuong", 11)
	p0.add_child(_btn_vai)

	p0.add_child(_tao_muc_hdr("MẶT SÂN & CÁ TÍNH AI"))
	var d_mat_san := HBoxContainer.new()
	d_mat_san.add_theme_constant_override("separation", 4)
	p0.add_child(d_mat_san)
	_btns_mat_san.clear()
	var ten_ms := ["Chuẩn", "Bùn Đặc", "Mưa Sâu"]
	for i in 3:
		var idx := i
		var bms := _tao_nut(ten_ms[i], func() -> void:
			if san_dua and san_dua.has_method("dat_mat_san"):
				san_dua.call("dat_mat_san", idx)
				_cap_nhat_cham()
		, "thuong", 10)
		bms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btns_mat_san.append(bms)
		d_mat_san.add_child(bms)

	var d_ai_tc := HBoxContainer.new()
	d_ai_tc.add_theme_constant_override("separation", 4)
	p0.add_child(d_ai_tc)
	_btns_ai_tc.clear()
	var ten_tc := ["Cân Bằng", "Ôm Cua", "Bứt Phá", "Huyền Thoại"]
	for i in 4:
		var idx := i
		var btc := _tao_nut(ten_tc[i], func() -> void:
			if san_dua and san_dua.has_method("dat_ai_tinh_cach"):
				san_dua.call("dat_ai_tinh_cach", idx)
				_cap_nhat_cham()
		, "thuong", 9)
		btc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btns_ai_tc.append(btc)
		d_ai_tc.add_child(btc)

	p0.add_child(_tao_muc_hdr("HỖ TRỢ LÁI & HIỆU ỨNG"))
	var p0_r3 := HBoxContainer.new()
	p0_r3.add_theme_constant_override("separation", 5)
	p0.add_child(p0_r3)
	_btn_slowmo = _tao_nut("Quay chậm 0.35x [Z]", func() -> void:
		if san_dua and san_dua.has_method("chuyen_quay_cham"):
			san_dua.call("chuyen_quay_cham")
			_cap_nhat_cham()
	, "thuong", 11)
	_btn_slowmo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p0_r3.add_child(_btn_slowmo)
	_btn_touch_pad = _tao_nut("Nút lái chuột", func() -> void:
		_touch_pad_on = not _touch_pad_on
		_cap_nhat_hien_thi_touch_pad()
		_cap_nhat_cham()
	, "thuong", 11, "Hiện/ẩn hàng nút bấm A / Thúc / Ghìm / D bằng chuột")
	_btn_touch_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p0_r3.add_child(_btn_touch_pad)

	var p0_r4 := HBoxContainer.new()
	p0_r4.add_theme_constant_override("separation", 5)
	p0.add_child(p0_r4)
	var b_cs_play := _tao_nut("Cutscene [K]", func() -> void:
		_dat_drawer(false)
		if san_dua and san_dua.has_method("phat_cutscene_intro"):
			san_dua.call("phat_cutscene_intro")
	, "thuong", 11, "Phát Cutscene điện ảnh từ Chuồng Bò ra vạch xuất phát [K]")
	b_cs_play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p0_r4.add_child(b_cs_play)
	_btn_cutscene_auto = _tao_nut("Tự Cutscene", func() -> void:
		if san_dua and san_dua.has_method("chuyen_bat_cutscene"):
			san_dua.call("chuyen_bat_cutscene")
			_cap_nhat_cham()
	, "active", 11, "Bật/tắt tự phát Cutscene khi vào đua, sang Vòng Thả & đăng quang")
	_btn_cutscene_auto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p0_r4.add_child(_btn_cutscene_auto)

	# --- TAB 1: CAMERA & DỊCH CHUYỂN ---
	var p1 := VBoxContainer.new()
	p1.add_theme_constant_override("separation", 7)
	p1.visible = false
	drw_host.add_child(p1)
	_drawer_pages.append(p1)

	p1.add_child(_tao_muc_hdr("GÓC NHÌN TRỰC TIẾP"))
	var d_cam1 := HBoxContainer.new()
	d_cam1.add_theme_constant_override("separation", 5)
	p1.add_child(d_cam1)
	_btn_cam_1 = _tao_nut("Thứ 1 [V]", func() -> void:
		if camera and camera.has_method("bat_thu_1_hien_tai"):
			camera.call("bat_thu_1_hien_tai")
			_hien_toast("Góc nhìn thứ nhất · [V] về Thứ 3")
			_cap_nhat_cham()
	, "thuong", 11)
	_btn_cam_1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_cam1.add_child(_btn_cam_1)
	_btn_cam_3 = _tao_nut("Thứ 3", func() -> void:
		if camera and camera.has_method("bat_thu_3_hien_tai"):
			camera.call("bat_thu_3_hien_tai")
			_cap_nhat_cham()
	, "thuong", 11)
	_btn_cam_3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_cam1.add_child(_btn_cam_3)
	_btn_khoa_chuot = _tao_nut("Ẩn trỏ [Tab]", func() -> void:
		if camera and camera.has_method("dat_khoa_chuot"):
			var se_bat: bool = not bool(camera.get("khoa_chuot"))
			if se_bat:
				_dat_drawer(false)
			camera.call("dat_khoa_chuot", se_bat, false, true)
			_cap_nhat_cham()
	, "thuong", 11, "Ẩn/Hiện trỏ chuột để xoay 360° Lên/Xuống tự do [Tab] · [Esc] hiện lại · Giữ [Alt] tạm hiện bấm HUD")
	_btn_khoa_chuot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_cam1.add_child(_btn_khoa_chuot)

	var d_cam_adj := HBoxContainer.new()
	d_cam_adj.add_theme_constant_override("separation", 5)
	p1.add_child(d_cam_adj)
	var b_zm := _tao_nut("Zoom －", func() -> void:
		if camera and camera.has_method("zoom_buoc"): camera.call("zoom_buoc", 0.9)
	, "thuong", 11)
	b_zm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_cam_adj.add_child(b_zm)
	var b_zp := _tao_nut("Zoom ＋", func() -> void:
		if camera and camera.has_method("zoom_buoc"): camera.call("zoom_buoc", -0.9)
	, "thuong", 11)
	b_zp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_cam_adj.add_child(b_zp)
	var b_cf := _tao_nut("Căn giữa [F]", func() -> void:
		if camera and camera.has_method("can_giua"): camera.call("can_giua")
	, "thuong", 11, "Đưa góc nhìn về chuẩn (hoặc bấm Chuột giữa)")
	b_cf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_cam_adj.add_child(b_cf)

	p1.add_child(_tao_muc_hdr("CHUỘT LÊN/XUỐNG & TẮT TRỎ [TAB]"))
	var d_ms_cam := HBoxContainer.new()
	d_ms_cam.add_theme_constant_override("separation", 4)
	p1.add_child(d_ms_cam)
	d_ms_cam.add_child(_tao_nut("Nhạy －", func() -> void:
		if camera and camera.has_method("chinh_do_nhay_chuot"): camera.call("chinh_do_nhay_chuot", -0.0005)
	, "thuong", 10, "Giảm độ nhạy xoay chuột"))
	_lbl_sens_val = _tao_lbl("100%", 10, COL_ACCENT)
	_lbl_sens_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_sens_val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_ms_cam.add_child(_lbl_sens_val)
	d_ms_cam.add_child(_tao_nut("＋", func() -> void:
		if camera and camera.has_method("chinh_do_nhay_chuot"): camera.call("chinh_do_nhay_chuot", 0.0005)
	, "thuong", 10, "Tăng độ nhạy xoay chuột"))
	var s_m := VSeparator.new()
	s_m.modulate = Color(1, 1, 1, 0.18)
	d_ms_cam.add_child(s_m)
	d_ms_cam.add_child(_tao_nut("Dọc －", func() -> void:
		if camera and camera.has_method("chinh_ty_le_doc_y"): camera.call("chinh_ty_le_doc_y", -0.10)
	, "thuong", 10, "Giảm tốc độ quay chuột Lên/Xuống (trục Y)"))
	_lbl_pitch_val = _tao_lbl("90%", 10, COL_ACCENT)
	_lbl_pitch_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_pitch_val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_ms_cam.add_child(_lbl_pitch_val)
	d_ms_cam.add_child(_tao_nut("＋", func() -> void:
		if camera and camera.has_method("chinh_ty_le_doc_y"): camera.call("chinh_ty_le_doc_y", 0.10)
	, "thuong", 10, "Tăng tốc độ quay chuột Lên/Xuống (trục Y)"))

	var d_mopt := HBoxContainer.new()
	d_mopt.add_theme_constant_override("separation", 4)
	p1.add_child(d_mopt)
	_btn_invert_y = _tao_nut("Đảo Y", func() -> void:
		if camera and camera.has_method("chuyen_dao_truc_y"): camera.call("chuyen_dao_truc_y")
	, "thuong", 10, "Đảo chiều quay chuột Lên/Xuống (Invert Y)")
	_btn_invert_y.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_mopt.add_child(_btn_invert_y)
	_btn_smooth_m = _tao_nut("Mượt 34Hz", func() -> void:
		if camera and camera.has_method("chuyen_muot_chuot"): camera.call("chuyen_muot_chuot")
	, "active", 10, "Làm mượt chuột 34 Hz chống rung chuột thường / Tắt để 1:1 raw")
	_btn_smooth_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_mopt.add_child(_btn_smooth_m)
	_btn_auto_center = _tao_nut("Tự căn giữa", func() -> void:
		if camera and camera.has_method("chuyen_tu_can_giua"): camera.call("chuyen_tu_can_giua")
	, "active", 10, "Tự trả góc nhìn về phía trước sau 2.6s khi lái bò không tắt trỏ")
	_btn_auto_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_mopt.add_child(_btn_auto_center)

	var m_tip := PanelContainer.new()
	m_tip.add_theme_stylebox_override("panel", _tao_box(Color(0.055, 0.065, 0.082, 0.72), Color(0.88, 0.75, 0.44, 0.28), 1, 4, 8, 4))
	p1.add_child(m_tip)
	var lbl_mtip := _tao_lbl("• [Tab] Tắt/Bật trỏ xoay 360° Lên/Xuống mượt không chạm mép.\n• [Esc] Hiện trỏ · Giữ [Alt] tạm hiện bấm HUD · [Chuột giữa] Căn giữa.", 9, COL_TEXT_SUB)
	lbl_mtip.autowrap_mode = TextServer.AUTOWRAP_WORD
	m_tip.add_child(lbl_mtip)

	p1.add_child(_tao_muc_hdr("5 GÓC MÁY ĐIỆN ẢNH [C]"))
	var g_cam := GridContainer.new()
	g_cam.columns = 3
	g_cam.add_theme_constant_override("h_separation", 4)
	g_cam.add_theme_constant_override("v_separation", 4)
	p1.add_child(g_cam)
	_btns_goc_cam.clear()
	var ten_goc := ["Ven đường", "Rượt đuổi", "Ngược nắng", "Toàn cảnh", "Flycam"]
	for i in ten_goc.size():
		var idx := i
		var bg := _tao_nut(ten_goc[i], func() -> void:
			if camera and camera.has_method("dat_goc"):
				camera.call("dat_goc", idx)
				_cap_nhat_cham()
		, "thuong", 10)
		bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btns_goc_cam.append(bg)
		g_cam.add_child(bg)

	_btn_chuong_bo = _tao_nut("Chuồng Bò [B]", func() -> void:
		if san_dua and san_dua.has_method("chuyen_tham_quan_chuong_bo"):
			san_dua.call("chuyen_tham_quan_chuong_bo")
			_cap_nhat_cham()
	, "thuong", 10, "Ngắm Chuồng Bò 8 Núi sống động 5 góc máy [B] · Q/E đổi góc · Space đổi pha")
	_btn_chuong_bo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_cam.add_child(_btn_chuong_bo)

	var d_cb_ctrl := HBoxContainer.new()
	d_cb_ctrl.add_theme_constant_override("separation", 5)
	p1.add_child(d_cb_ctrl)
	var b_cbg := _tao_nut("Đổi góc chuồng" if _la_mobile else "Đổi góc chuồng [Q/E]", func() -> void:
		if camera:
			if not (camera.has_method("dang_o_chuong_bo") and bool(camera.call("dang_o_chuong_bo"))):
				if san_dua and san_dua.has_method("chuyen_tham_quan_chuong_bo"):
					san_dua.call("chuyen_tham_quan_chuong_bo")
			elif camera.has_method("doi_goc_chuong"):
				camera.call("doi_goc_chuong", 1)
			_cap_nhat_cham()
	, "thuong", 10)
	b_cbg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_cb_ctrl.add_child(b_cbg)
	var b_cbp := _tao_nut("Đổi pha bò" if _la_mobile else "Đổi pha bò [Space]", func() -> void:
		if camera:
			if not (camera.has_method("dang_o_chuong_bo") and bool(camera.call("dang_o_chuong_bo"))):
				if san_dua and san_dua.has_method("chuyen_tham_quan_chuong_bo"):
					san_dua.call("chuyen_tham_quan_chuong_bo")
			if camera.has_method("chuyen_pha_chuong"):
				camera.call("chuyen_pha_chuong")
			_cap_nhat_cham()
	, "thuong", 10)
	b_cbp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_cb_ctrl.add_child(b_cbp)
	var b_dat_cb := _tao_nut("Dắt đôi bò ra sân" if _la_mobile else "Dắt đôi bò ra sân [F]", func() -> void:
		if san_dua and san_dua.has_method("bat_dau_dat_bo_chuong"):
			san_dua.call("bat_dau_dat_bo_chuong")
			_dat_drawer(false)
			_cap_nhat_cham()
	, "chinh", 10, "Xuống Chuồng Bò cầm dây mũi dắt trực tiếp đôi bò kéo bừa qua cổng bờ đê xuống lòng sân đua [F]")
	b_dat_cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p1.add_child(b_dat_cb)

	p1.add_child(_tao_muc_hdr("DỊCH CHUYỂN NHANH ĐỊA DANH"))
	var d_dc := GridContainer.new()
	d_dc.columns = 3
	d_dc.add_theme_constant_override("h_separation", 4)
	d_dc.add_theme_constant_override("v_separation", 4)
	p1.add_child(d_dc)
	var ds_dc := [
		["Về Bò", "bo"], ["Chuồng Bò", "chuong_bo"], ["Chùa Miêu Tiên", "chua"],
		["Xóm Mèo Trắng", "xom_lang"], ["Khán Đài", "khan_dai"], ["Bờ Nam", "bo_nam"],
	]
	for item in ds_dc:
		var id_d: String = item[1]
		var bn := _tao_nut(String(item[0]), func() -> void:
			if san_dua and san_dua.has_method("dich_chuyen_nhanh"):
				san_dua.call("dich_chuyen_nhanh", id_d)
				_dat_drawer(false)
		, "thuong", 10)
		bn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_dc.add_child(bn)

	# --- TAB 2: HỆ THỐNG & ĐỒ HỌA ---
	var p2 := VBoxContainer.new()
	p2.add_theme_constant_override("separation", 7)
	p2.visible = false
	drw_host.add_child(p2)
	_drawer_pages.append(p2)

	p2.add_child(_tao_muc_hdr("ĐỒ HỌA MOBILE · MSAA 2×" if _la_mobile else "ĐỒ HỌA & FSR2"))
	var d_dh := HBoxContainer.new()
	d_dh.add_theme_constant_override("separation", 5)
	p2.add_child(d_dh)
	var ten_dh := ["Thấp", "Vừa", "Cao"] if _la_mobile else ["Thấp [F1]", "Vừa [F2]", "Cao [F3]"]
	for i in 3:
		var idx := i
		var b := _tao_nut(ten_dh[i], func() -> void:
			if cau_hinh and cau_hinh.has_method("ap_dung"):
				cau_hinh.call("ap_dung", idx)
				_hien_toast("Đồ họa: %s" % ["Thấp", "Vừa", "Cao"][idx])
				_cap_nhat_cham()
		, "thuong", 11)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btns_do_hoa.append(b)
		d_dh.add_child(b)

	var d_dh2 := HBoxContainer.new()
	d_dh2.add_theme_constant_override("separation", 5)
	p2.add_child(d_dh2)
	_btn_native_1080 = _tao_nut("Auto-DRS: Bật" if _la_mobile else "Native 1080p [F10]", func() -> void:
		if _la_mobile and cau_hinh:
			var on_d: bool = not (cau_hinh.get("drs_mobile_bat") == true)
			cau_hinh.set("drs_mobile_bat", on_d)
			_hien_toast("Auto-DRS giữ mượt ≥60 FPS: BẬT" if on_d else "Auto-DRS giữ mượt: TẮT")
			_cap_nhat_cham()
		elif cau_hinh and cau_hinh.has_method("chuyen_native_1080p"):
			cau_hinh.call("chuyen_native_1080p")
			var on_n := bool(cau_hinh.get("che_do_native_1080p"))
			_hien_toast("Hiển thị: Native 1080p + TAA [F10]" if on_n else "Hiển thị: AMD FSR2 Tối Ưu [F10]")
			_cap_nhat_cham()
	, "active" if _la_mobile else "thuong", 10, "Tự động giữ ổn định >=60 FPS khi máy nóng" if _la_mobile else "Chuyển đổi giữa AMD FSR2 và Native 1080p + TAA [F10]")
	_btn_native_1080.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_dh2.add_child(_btn_native_1080)
	_btn_cas_sharp = _tao_nut("Mục tiêu: 60 FPS" if _la_mobile else "CAS Nét [F11]", func() -> void:
		if _la_mobile and cau_hinh:
			var cur_f := int(cau_hinh.get("target_fps_mobile"))
			var nxt_f := 90 if cur_f <= 65 else 60
			cau_hinh.set("target_fps_mobile", nxt_f)
			if OS.has_feature("mobile") or OS.get_name() == "Android":
				Engine.max_fps = nxt_f
			_hien_toast("Mục tiêu khung hình: %d FPS" % nxt_f)
			_cap_nhat_cham()
		elif cau_hinh and cau_hinh.has_method("dat_cas"):
			var on_c: bool = not bool(cau_hinh.get("bat_cas"))
			cau_hinh.call("dat_cas", on_c, 0.42)
			_hien_toast("AMD FidelityFX CAS: BẬT [F11]" if on_c else "AMD FidelityFX CAS: TẮT [F11]")
			_cap_nhat_cham()
	, "thuong" if _la_mobile else "active", 10, "Chuyển mục tiêu 60 FPS mát máy / 90 FPS siêu mượt" if _la_mobile else "Bật/tắt lọc làm nét AMD FidelityFX CAS [F11]")
	_btn_cas_sharp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_dh2.add_child(_btn_cas_sharp)

	p2.add_child(_tao_muc_hdr("ÁNH SÁNG 8 NÚI · TỈNH MÈO"))
	var d_bu := HBoxContainer.new()
	d_bu.add_theme_constant_override("separation", 5)
	p2.add_child(d_bu)
	var ten_b := ["Sáng [1]", "Trưa [2]", "Chiều [3]"]
	for i in 3:
		var idx := i
		var b := _tao_nut(ten_b[i], func() -> void:
			if anh_sang:
				anh_sang.chon_buoi(idx as AnhSang.Buoi)
				_cap_nhat_cham()
		, "thuong", 10)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btns_buoi.append(b)
		d_bu.add_child(b)
	_btn_tua = _tao_nut("Tua [T]", func() -> void:
		if anh_sang:
			anh_sang.set("_tua", not bool(anh_sang.get("_tua")))
			_cap_nhat_cham()
	, "thuong", 10)
	d_bu.add_child(_btn_tua)

	var d_gio := HBoxContainer.new()
	d_gio.add_theme_constant_override("separation", 5)
	p2.add_child(d_gio)
	var b_gl := _tao_nut("◀ -15p ( [ )", func() -> void:
		if anh_sang:
			anh_sang.dat_gio(anh_sang.gio - 0.25)
			_cap_nhat_cham()
	, "thuong", 10, "Lùi thời gian 15 phút [ [ ]")
	b_gl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_gio.add_child(b_gl)
	var b_gr := _tao_nut("+15p ( ] ) ▶", func() -> void:
		if anh_sang:
			anh_sang.dat_gio(anh_sang.gio + 0.25)
			_cap_nhat_cham()
	, "thuong", 10, "Tiến thời gian 15 phút [ ] ]")
	b_gr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_gio.add_child(b_gr)

	p2.add_child(_tao_muc_hdr("CHẾ ĐỘ HIỂN THỊ HUD"))
	var d_hud := HBoxContainer.new()
	d_hud.add_theme_constant_override("separation", 5)
	p2.add_child(d_hud)
	_btn_hud_full = _tao_nut("Đầy đủ", func() -> void:
		_dat_che_do_tap_trung(false)
	, "active", 11)
	_btn_hud_full.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_hud.add_child(_btn_hud_full)
	_btn_hud_focus = _tao_nut("Tập trung [F6]", func() -> void:
		_dat_che_do_tap_trung(true)
	, "thuong", 11, "Chỉ giữ đồng hồ Telemetry & Truy đuổi khi đua [F6]")
	_btn_hud_focus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_hud.add_child(_btn_hud_focus)

	p2.add_child(_tao_muc_hdr("TIỆN ÍCH & CHẨN ĐOÁN"))
	var d_ut1 := HBoxContainer.new()
	d_ut1.add_theme_constant_override("separation", 5)
	p2.add_child(d_ut1)
	_btn_am_thanh = _tao_nut("Âm [N]", func() -> void:
		if san_dua and san_dua.has_method("chuyen_am_thanh"):
			san_dua.call("chuyen_am_thanh")
			_cap_nhat_cham()
	, "active", 10)
	_btn_am_thanh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_ut1.add_child(_btn_am_thanh)
	_btn_minimap = _tao_nut("Radar [M]", func() -> void:
		_chuyen_minimap()
	, "active", 10)
	_btn_minimap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_ut1.add_child(_btn_minimap)
	_btn_qa = _tao_nut("Live QA [F9]", func() -> void:
		_panel_qa.visible = not _panel_qa.visible
		_cap_nhat_vi_tri_qa()
		_cap_nhat_cham()
	, "thuong", 10)
	_btn_qa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_ut1.add_child(_btn_qa)

	var d_ut2 := HBoxContainer.new()
	d_ut2.add_theme_constant_override("separation", 5)
	p2.add_child(d_ut2)
	_btn_may_khoi = _tao_nut("Mây khói", func() -> void:
		if cau_hinh and cau_hinh.has_method("dat_may_khoi_bay"):
			var on: bool = not (cau_hinh.get("bat_may_khoi") == true)
			cau_hinh.call("dat_may_khoi_bay", on)
			_cap_nhat_cham()
			_hien_toast("Mây khói bay 8 Núi: %s" % ("Bật" if on else "Tắt"))
	, "active", 10, "Bật/tắt mây vờn 8 Núi, sương thung lũng & khói hương bay")
	_btn_may_khoi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_ut2.add_child(_btn_may_khoi)
	var b_nhac := _tao_nut("Nhạc [L]", _doi_nhac_le_hoi, "thuong", 10, "Đổi qua 12 bài nhạc Việt & Ngũ Âm Khmer [L]")
	b_nhac.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_ut2.add_child(b_nhac)
	var b_shot := _tao_nut("Chụp [F12]", func() -> void:
		if cau_hinh and cau_hinh.has_method("_luu_anh"):
			cau_hinh.call("_luu_anh", "user://chup_%d.png" % Time.get_unix_time_from_system())
			_hien_toast("Đã lưu ảnh chụp màn hình [F12]")
	, "thuong", 10)
	b_shot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_ut2.add_child(b_shot)
	var b_hlp := _tao_nut("Phím [H]", func() -> void:
		_chuyen_bang_phim_tat()
	, "thuong", 10)
	b_hlp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_ut2.add_child(b_hlp)

	p2.add_child(_tao_muc_hdr("NHẠC VIỆT & LỒNG TIẾNG (12 BÀI · 93 CÂU)"))
	_lbl_nhac_cur = _tao_lbl("♪ Đang phát: Sương Sớm Bát Sơn (Tự động)", 10, COL_ACCENT)
	_lbl_nhac_cur.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	p2.add_child(_lbl_nhac_cur)

	var d_av1 := HBoxContainer.new()
	d_av1.add_theme_constant_override("separation", 5)
	p2.add_child(d_av1)
	_btn_giong_noi = _tao_nut("Giọng: Bật", func() -> void:
		if san_dua == null: return
		var am_v: Variant = san_dua.get("am_thanh")
		if is_instance_valid(am_v) and am_v.has_method("dat_bat_giong_noi"):
			var on_v := not bool(am_v.get("bat_giong_noi"))
			am_v.call("dat_bat_giong_noi", on_v)
			_cap_nhat_cham()
			_hien_toast("Lồng tiếng Việt (6 tuyến giọng): %s" % ("Bật" if on_v else "Tắt"))
	, "active", 10, "Bật/tắt toàn bộ lồng tiếng Việt (MC, Thuyết minh, Ông Hai, Nài bò, Khán giả)")
	_btn_giong_noi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_av1.add_child(_btn_giong_noi)
	_btn_phu_de = _tao_nut("Phụ đề: Bật", func() -> void:
		if san_dua == null: return
		var am_v: Variant = san_dua.get("am_thanh")
		if is_instance_valid(am_v) and am_v.has_method("dat_bat_phu_de"):
			var on_p := not bool(am_v.get("bat_phu_de"))
			am_v.call("dat_bat_phu_de", on_p)
			if not on_p and _panel_phu_de:
				_panel_phu_de.visible = false
				_phu_de_t = 0.0
			_cap_nhat_cham()
			_hien_toast("Phụ đề bình luận tiếng Việt: %s" % ("Bật" if on_p else "Tắt"))
	, "active", 10, "Hiện/ẩn phụ đề tiếng Việt cho MC, Thuyết minh & Ông Hai")
	_btn_phu_de.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_av1.add_child(_btn_phu_de)
	var b_sene := _tao_nut("Sene Dolta", func() -> void:
		if san_dua == null: return
		var am_v: Variant = san_dua.get("am_thanh")
		if is_instance_valid(am_v) and am_v.has_method("phat_thuyet_minh_van_hoa"):
			am_v.call("phat_thuyet_minh_van_hoa", "sene")
	, "thuong", 10, "Nghe Nữ Thuyết Minh giới thiệu lễ hội Sene Dolta Bảy Núi")
	b_sene.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_av1.add_child(b_sene)
	var b_luat := _tao_nut("Luật đua", func() -> void:
		if san_dua == null: return
		var am_v: Variant = san_dua.get("am_thanh")
		if is_instance_valid(am_v) and am_v.has_method("phat_thuyet_minh_van_hoa"):
			am_v.call("phat_thuyet_minh_van_hoa", "luat")
	, "thuong", 10, "Nghe Nữ Thuyết Minh giải thích luật Vòng Hô & Vòng Thả")
	b_luat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_av1.add_child(b_luat)

	var d_av2 := HBoxContainer.new()
	d_av2.add_theme_constant_override("separation", 5)
	p2.add_child(d_av2)
	_btn_vol_nhac = _tao_nut("Nhạc 100%", func() -> void:
		_xoay_am_luong("nhac")
	, "thuong", 10, "Bấm để xoay mức âm lượng Nhạc Việt (100% → 70% → 40% → 0%)")
	_btn_vol_nhac.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_av2.add_child(_btn_vol_nhac)
	_btn_vol_giong = _tao_nut("Giọng 100%", func() -> void:
		_xoay_am_luong("giong")
	, "thuong", 10, "Bấm để xoay mức âm lượng Lồng tiếng Việt (100% → 70% → 40% → 0%)")
	_btn_vol_giong.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_av2.add_child(_btn_vol_giong)
	_btn_vol_sfx = _tao_nut("SFX 100%", func() -> void:
		_xoay_am_luong("sfx")
	, "thuong", 10, "Bấm để xoay mức âm lượng Hiệu ứng 3D & Đám đông (100% → 70% → 40% → 0%)")
	_btn_vol_sfx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_av2.add_child(_btn_vol_sfx)


func _dung_cum_duoi_trai() -> void:
	# Thanh thao tác nhanh 1 hàng đầy đủ nút thiết yếu cho người dùng chuột & bàn phím
	_panel_quick = PanelContainer.new()
	_panel_quick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_panel_quick.offset_left = 14
	_panel_quick.offset_bottom = -14
	_panel_quick.offset_top = -46
	_panel_quick.offset_right = 648
	_panel_quick.grow_horizontal = Control.GROW_DIRECTION_END
	_panel_quick.mouse_filter = Control.MOUSE_FILTER_STOP
	_root_ui.add_child(_panel_quick)
	var q_mc := _gan_nen_kinh_mo(_panel_quick, 5.0, 1.8, 8, 5, Color(0.036, 0.044, 0.058, 0.88), Color(0.024, 0.030, 0.042, 0.94))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	q_mc.add_child(hb)

	_btn_dua_ngay = _tao_nut("Đua [G]", func() -> void:
		_dong_panel_dang_mo()
		if san_dua and san_dua.has_method("bat_dau_luot_dua"):
			san_dua.call("bat_dau_luot_dua")
			_cap_nhat_cham()
	, "chinh", 11, "Bắt đầu lượt đua 2 vòng chuẩn luật 8 Núi · Tỉnh Mèo [G]")
	hb.add_child(_btn_dua_ngay)

	_btn_lai = _tao_nut("Lái [P]", func() -> void:
		if san_dua and san_dua.has_method("chuyen_tu_lai"):
			san_dua.call("chuyen_tu_lai")
			_cap_nhat_cham()
	, "thuong", 11, "Tự cầm lái / Bật AI [P]")
	hb.add_child(_btn_lai)

	_btn_len_xuong = _tao_nut("Đi bộ [E]", func() -> void:
		_reset_ui_lai_inputs()
		if san_dua and san_dua.has_method("chuyen_doi_len_xuong"):
			san_dua.call("chuyen_doi_len_xuong")
			_cap_nhat_cham()
	, "thuong", 11, "Xuống bừa đi bộ khám phá / Lên lại bừa [E]")
	hb.add_child(_btn_len_xuong)

	_btn_cu_chi_quick = _tao_nut("Cử chỉ [J]", _chuyen_thanh_hanh_dong, "active", 10, "Bật/tắt thanh Hành Động & Cử Chỉ nhân vật [J] · Phím 4–8, Ctrl, X")
	hb.add_child(_btn_cu_chi_quick)

	var s1 := VSeparator.new()
	s1.modulate = Color(1, 1, 1, 0.20)
	hb.add_child(s1)

	_btn_cam_quick = _tao_nut("Góc 1 [V]", func() -> void:
		if camera and camera.has_method("chuyen_goc_nhin_1_3"):
			camera.call("chuyen_goc_nhin_1_3")
			_cap_nhat_cham()
	, "thuong", 11, "Đổi Góc Thứ 1 <-> Thứ 3 [V]")
	hb.add_child(_btn_cam_quick)

	hb.add_child(_tao_nut("Cam [C]", func() -> void:
		if camera and camera.has_method("dat_goc"):
			var next_g := 0 if int(camera.get("che_do")) != 0 else (int(camera.get("_goc")) + 1)
			camera.call("dat_goc", next_g)
			_cap_nhat_cham()
	, "thuong", 11, "Đổi 5 góc máy điện ảnh [C]"))

	_btn_chuot_quick = _tao_nut("Ẩn trỏ [Tab]", func() -> void:
		if camera and camera.has_method("dat_khoa_chuot"):
			_dat_drawer(false)
			camera.call("dat_khoa_chuot", not bool(camera.get("khoa_chuot")), false, true)
	, "thuong", 10, "Ẩn/Hiện trỏ chuột xoay 360° Lên/Xuống [Tab] · [Esc] hiện lại · Giữ [Alt] tạm hiện bấm HUD")
	hb.add_child(_btn_chuot_quick)

	hb.add_child(_tao_nut("Lại [R]", func() -> void:
		_dong_panel_dang_mo()
		if san_dua and san_dua.has_method("dat_lai_luot_dua"):
			san_dua.call("dat_lai_luot_dua")
			_cap_nhat_cham()
	, "thuong", 11, "Đua lại từ vạch xuất phát [R]"))

	var s2 := VSeparator.new()
	s2.modulate = Color(1, 1, 1, 0.20)
	hb.add_child(s2)

	_btn_map_quick = _tao_nut("Radar [M]", _chuyen_minimap, "active", 10, "Ẩn/hiện Radar bản đồ [M]")
	hb.add_child(_btn_map_quick)

	_btn_am_quick = _tao_nut("Âm [N]", func() -> void:
		if san_dua and san_dua.has_method("chuyen_am_thanh"):
			san_dua.call("chuyen_am_thanh")
			_cap_nhat_cham()
	, "active", 10, "Bật/tắt âm thanh lễ hội [N]")
	hb.add_child(_btn_am_quick)

	hb.add_child(_tao_nut("? [H]", _chuyen_bang_phim_tat, "ghost", 10, "Bảng hướng dẫn phím tắt [H]"))

	# Thanh Hành Động & Cử Chỉ nhân vật (kính mờ gọn ngay phía trên thanh thao tác nhanh, bật/tắt bằng [J])
	_panel_hanh_dong = PanelContainer.new()
	_panel_hanh_dong.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_panel_hanh_dong.offset_left = 14
	_panel_hanh_dong.offset_bottom = -52
	_panel_hanh_dong.offset_top = -82
	_panel_hanh_dong.offset_right = 620
	_panel_hanh_dong.grow_horizontal = Control.GROW_DIRECTION_END
	_panel_hanh_dong.mouse_filter = Control.MOUSE_FILTER_STOP
	_root_ui.add_child(_panel_hanh_dong)
	var hd_mc := _gan_nen_kinh_mo(_panel_hanh_dong, 5.0, 1.8, 8, 4)

	var hd_wrap := VBoxContainer.new()
	hd_wrap.add_theme_constant_override("separation", 0)
	hd_mc.add_child(hd_wrap)

	# 1) Hàng nút chế độ ĐI BỘ: Gậy [Q], Cúi [Ctrl], Lướt [X], 5 cử chỉ biểu cảm [4–8]
	_hb_hd_di_bo = HBoxContainer.new()
	_hb_hd_di_bo.add_theme_constant_override("separation", 3)
	_hb_hd_di_bo.visible = false
	hd_wrap.add_child(_hb_hd_di_bo)
	_hb_hd_di_bo.add_child(_tao_nut("Gậy [Q]", func() -> void:
		var nv: Node3D = san_dua.get("nguoi_choi") if san_dua else null
		if is_instance_valid(nv) and nv.has_method("kich_hoat_danh_gay"):
			nv.call("kich_hoat_danh_gay")
	, "chinh", 10, "Vung/chọc cây xà-lul vật lý [Q / Click trái]"))
	_btn_hd_cui = _tao_nut("Cúi [Ctrl]", func() -> void:
		var nv: Node3D = san_dua.get("nguoi_choi") if san_dua else null
		if is_instance_valid(nv) and nv.has_method("chuyen_cui_thap"):
			nv.call("chuyen_cui_thap")
			_cap_nhat_cham()
	, "thuong", 10, "Cúi thấp / rón rén [Ctrl] (tự đứng dậy khi Chạy/Nhảy/Lướt)")
	_hb_hd_di_bo.add_child(_btn_hd_cui)
	_btn_hd_luot = _tao_nut("Lướt [X]", func() -> void:
		var nv: Node3D = san_dua.get("nguoi_choi") if san_dua else null
		if is_instance_valid(nv) and nv.has_method("kich_hoat_luot"):
			nv.call("kich_hoat_luot")
			_cap_nhat_cham()
	, "thuong", 10, "Lướt né / bứt tốc ngắn trên ruộng bùn [X]")
	_hb_hd_di_bo.add_child(_btn_hd_luot)
	var sep_w := VSeparator.new()
	sep_w.modulate = Color(1, 1, 1, 0.22)
	_hb_hd_di_bo.add_child(sep_w)
	var walk_ccs := [
		["Chào [4]", 1, "Vẫy tay chào khán giả lễ hội [4]"],
		["Mừng [5]", 2, "Giơ xà-lul nhún ăn mừng chiến thắng [5]"],
		["Lau trán [6]", 3, "Lau mồ hôi trán & thở phào dưới nắng 8 Núi [6]"],
		["Múa gậy [7]", 4, "Múa khởi động cây xà-lul hình số 8 [7]"],
		["Vuốt/Lễ [8]", 5, "Vuốt cổ bò khi đứng gần bò · Cúi chào lễ hội khi đứng xa [8]"],
	]
	for wc in walk_ccs:
		var cc_id: int = int(wc[1])
		var bw := _tao_nut(String(wc[0]), func() -> void:
			var nv: Node3D = san_dua.get("nguoi_choi") if san_dua else null
			if is_instance_valid(nv) and nv.has_method("kich_hoat_cu_chi"):
				nv.call("kich_hoat_cu_chi", cc_id)
				_cap_nhat_cham()
		, "thuong", 10, String(wc[2]))
		_btns_hd_walk_cc.append(bw)
		_hb_hd_di_bo.add_child(bw)

	# 2) Hàng nút chế độ ĐỨNG TRÊN BỪA ĐUA: Chọc T/P [Q/X], 4 cử chỉ xà-lul [4–7], Hạ trọng tâm [8/Ctrl]
	_hb_hd_dua_bo = HBoxContainer.new()
	_hb_hd_dua_bo.add_theme_constant_override("separation", 3)
	hd_wrap.add_child(_hb_hd_dua_bo)
	_hb_hd_dua_bo.add_child(_tao_nut("Chọc Trái [Q]", func() -> void:
		if san_dua == null:
			return
		var d: Node3D = san_dua.call("doi_cua_nguoi_choi")
		if is_instance_valid(d):
			if bool(d.get("nguoi_choi_lai")):
				d.call("kich_hoat_thuc_chuot", 0)
			elif d.has_method("bat_dau_danh_bo"):
				d.call("bat_dau_danh_bo", 0, false)
	, "chinh", 10, "Chọc xà-lul mông bò TRÁI để đẩy mũi rẽ phải [Q]"))
	_hb_hd_dua_bo.add_child(_tao_nut("Chọc Phải [X]", func() -> void:
		if san_dua == null:
			return
		var d: Node3D = san_dua.call("doi_cua_nguoi_choi")
		if is_instance_valid(d):
			if bool(d.get("nguoi_choi_lai")):
				d.call("kich_hoat_thuc_chuot", 1)
			elif d.has_method("bat_dau_danh_bo"):
				d.call("bat_dau_danh_bo", 1, false)
	, "chinh", 10, "Chọc xà-lul mông bò PHẢI để đẩy mũi rẽ trái [X]"))
	var sep_r := VSeparator.new()
	sep_r.modulate = Color(1, 1, 1, 0.22)
	_hb_hd_dua_bo.add_child(sep_r)
	var race_ccs := [
		["Chào [4]", 1, "Giơ xà-lul vẫy chào khán giả (tay trái vẫn khóa dây cương) [4]"],
		["Mừng [5]", 2, "Vung xà-lul nhún ăn mừng chiến thắng trên bừa [5]"],
		["Hô Hây [6]", 3, "Hô vang khí thế kích đồng bộ đôi bò (+6% đồng bộ) [6]"],
		["Gõ gậy [7]", 4, "Múa gõ nhịp xà-lul hình số 8 bên hông [7]"],
	]
	for rc in race_ccs:
		var r_id: int = int(rc[1])
		var br := _tao_nut(String(rc[0]), func() -> void:
			if san_dua == null:
				return
			var d: Node3D = san_dua.call("doi_cua_nguoi_choi")
			if is_instance_valid(d) and d.has_method("kich_hoat_cu_chi"):
				d.call("kich_hoat_cu_chi", r_id)
				_cap_nhat_cham()
		, "thuong", 10, String(rc[2]))
		_btns_hd_race_cc.append(br)
		_hb_hd_dua_bo.add_child(br)
	_btn_hd_nup_gio = _tao_nut("Núp gió [8]", func() -> void:
		if san_dua == null:
			return
		var d: Node3D = san_dua.call("doi_cua_nguoi_choi")
		if is_instance_valid(d) and d.has_method("chuyen_nup_gio"):
			d.call("chuyen_nup_gio")
			_cap_nhat_cham()
	, "thuong", 10, "Hạ trọng tâm khí động học (giữ Ctrl hoặc bật/tắt [8]) · +32% ổn định khi ôm cua!")
	_hb_hd_dua_bo.add_child(_btn_hd_nup_gio)


func _dung_cum_duoi_giua_keycaps() -> void:
	_keycap_bar = KeycapHintBar.new()
	_keycap_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_keycap_bar.offset_left = 760
	_keycap_bar.offset_right = 1280
	_keycap_bar.offset_top = -34
	_keycap_bar.offset_bottom = -12
	_keycap_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ui.add_child(_keycap_bar)


func _can_chinh_keycap_bar() -> void:
	if _keycap_bar == null:
		return
	if _la_mobile:
		_keycap_bar.visible = false
		return
	var pw := _keycap_bar.pill_w
	if pw <= 1.0:
		pw = _keycap_bar.tinh_rong()
	var x_min := 14.0
	if _panel_quick != null and _panel_quick.visible:
		x_min = maxf(_panel_quick.position.x + _panel_quick.size.x + 14.0, 14.0)
	var x_max := _vp_w - 14.0
	if _panel_tele != null and _panel_tele.visible and _panel_tele.position.x > 100.0:
		x_max = minf(x_max, _panel_tele.position.x - 14.0)
	var avail := x_max - x_min
	var show_kc := (not _tap_trung) and pw > 1.0 and (avail >= pw + 8.0)
	if _keycap_bar.visible != show_kc:
		_keycap_bar.visible = show_kc
	if not show_kc:
		return
	var bw := pw + 8.0
	var cx := (x_min + x_max) * 0.5
	var new_l := roundf(cx - bw * 0.5)
	var new_r := roundf(cx + bw * 0.5)
	if absf(_keycap_bar.offset_left - new_l) > 1.0 or absf(_keycap_bar.offset_right - new_r) > 1.0:
		_keycap_bar.offset_left = new_l
		_keycap_bar.offset_right = new_r
		_keycap_bar.queue_redraw()


func _dung_cum_duoi_phai() -> void:
	_panel_tele = PanelContainer.new()
	_panel_tele.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_panel_tele.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel_tele.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel_tele.offset_right = -14
	_panel_tele.offset_bottom = -14
	_panel_tele.offset_left = -316
	_panel_tele.offset_top = -134
	_panel_tele.mouse_filter = Control.MOUSE_FILTER_STOP
	_root_ui.add_child(_panel_tele)
	var t_mc := _gan_nen_kinh_mo(_panel_tele, 6.0, 2.0, 12, 10)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	t_mc.add_child(vb)

	_tele = TelemetryClusterCtrl.new()
	_tele.la_mobile = _la_mobile
	_tele.custom_minimum_size = Vector2(278, 109)
	_tele.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_tele)

	# Hàng nút lái chuột (tùy chọn trong Điều khiển [O] -> Đua & AI -> Nút lái chuột)
	_box_nut_lai = HBoxContainer.new()
	_box_nut_lai.add_theme_constant_override("separation", 4)
	_box_nut_lai.visible = false
	vb.add_child(_box_nut_lai)

	var b_trai := _tao_nut("◀ A", Callable(), "thuong", 10, "Giữ rẽ trái")
	b_trai.button_down.connect(func() -> void: _dat_ui_lai(-1.0))
	b_trai.button_up.connect(func() -> void: _dat_ui_lai(0.0))
	_box_nut_lai.add_child(b_trai)

	var b_thuc := _tao_nut("Thúc [Space]", Callable(), "chinh", 10, "Thúc xà-lul tăng tốc")
	b_thuc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_thuc.button_down.connect(func() -> void: _dat_ui_thuc(true))
	b_thuc.button_up.connect(func() -> void: _dat_ui_thuc(false))
	_box_nut_lai.add_child(b_thuc)

	var b_ghim := _tao_nut("Ghìm [S]", Callable(), "thuong", 10, "Ghìm bò hồi sức & giữ cua")
	b_ghim.button_down.connect(func() -> void: _dat_ui_ghim(true))
	b_ghim.button_up.connect(func() -> void: _dat_ui_ghim(false))
	_box_nut_lai.add_child(b_ghim)

	var b_phai := _tao_nut("D ▶", Callable(), "thuong", 10, "Giữ rẽ phải")
	b_phai.button_down.connect(func() -> void: _dat_ui_lai(1.0))
	b_phai.button_up.connect(func() -> void: _dat_ui_lai(0.0))
	_box_nut_lai.add_child(b_phai)

	_box_nut_di_bo = HBoxContainer.new()
	_box_nut_di_bo.add_theme_constant_override("separation", 4)
	_box_nut_di_bo.visible = false
	vb.add_child(_box_nut_di_bo)

	_btn_chay_nhanh = _tao_nut("Chạy", func() -> void:
		if san_dua and is_instance_valid(san_dua.get("nguoi_choi")):
			var nv: Node3D = san_dua.get("nguoi_choi")
			nv.set("ui_chay", not bool(nv.get("ui_chay")))
	, "thuong", 10)
	_btn_chay_nhanh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box_nut_di_bo.add_child(_btn_chay_nhanh)

	_box_nut_di_bo.add_child(_tao_nut("Nhảy", func() -> void:
		if san_dua and is_instance_valid(san_dua.get("nguoi_choi")):
			san_dua.get("nguoi_choi").set("ui_nhay", true)
	, "thuong", 10))

	_box_nut_di_bo.add_child(_tao_nut("Gậy [Q]", func() -> void:
		if san_dua and is_instance_valid(san_dua.get("nguoi_choi")) and san_dua.get("nguoi_choi").has_method("kich_hoat_danh_gay"):
			san_dua.get("nguoi_choi").call("kich_hoat_danh_gay")
	, "thuong", 10))

	_box_nut_di_bo.add_child(_tao_nut("Dắt [F]", func() -> void:
		if san_dua and san_dua.has_method("chuyen_doi_dat_bo"):
			san_dua.call("chuyen_doi_dat_bo")
	, "thuong", 10, "Cầm / thả dây mũi dắt đôi bò từ Chuồng Bò ra sân [F]"))

	_box_nut_di_bo.add_child(_tao_nut("Lên [E]", func() -> void:
		if san_dua and san_dua.has_method("len_bua_lai"):
			san_dua.call("len_bua_lai", true)
	, "chinh", 10))


func _cap_nhat_hien_thi_touch_pad() -> void:
	var di_bo := san_dua != null and bool(san_dua.get("dang_di_bo"))
	if _box_nut_lai:
		_box_nut_lai.visible = _touch_pad_on and not di_bo
	if _box_nut_di_bo:
		_box_nut_di_bo.visible = _touch_pad_on and di_bo
	if _tele:
		_tele.custom_minimum_size = Vector2(226, 66) if di_bo else Vector2(278, 109)
	if _panel_tele:
		_panel_tele.reset_size()


func _dung_tuong_tac_va_dem_nguoc() -> void:
	_lbl_dem_nguoc = _tao_lbl("", 78, COL_TEXT)
	_lbl_dem_nguoc.add_theme_font_override("font", FONT_INK)
	_lbl_dem_nguoc.set_anchors_preset(Control.PRESET_CENTER)
	_lbl_dem_nguoc.offset_left = -220
	_lbl_dem_nguoc.offset_right = 220
	_lbl_dem_nguoc.offset_top = -120
	_lbl_dem_nguoc.offset_bottom = 0
	_lbl_dem_nguoc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_dem_nguoc.add_theme_constant_override("outline_size", 7)
	_lbl_dem_nguoc.add_theme_color_override("font_outline_color", Color(0.02, 0.022, 0.03, 0.94))
	_lbl_dem_nguoc.visible = false
	_root_ui.add_child(_lbl_dem_nguoc)

	_panel_callout = PanelContainer.new()
	_panel_callout.set_anchors_preset(Control.PRESET_CENTER)
	_panel_callout.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel_callout.offset_left = -130
	_panel_callout.offset_right = 130
	_panel_callout.offset_top = 56
	_panel_callout.offset_bottom = 82
	_panel_callout.add_theme_stylebox_override("panel", _tao_box(Color(0.05, 0.055, 0.06, 0.80), COL_BORDER_HI, 1, 4, 12, 4))
	_panel_callout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_callout.visible = false
	_root_ui.add_child(_panel_callout)

	_lbl_ky_nang = _tao_lbl("", 12, COL_ACCENT)
	_lbl_ky_nang.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel_callout.add_child(_lbl_ky_nang)

	_btn_tuong_tac = _tao_nut("[E] Lên bừa cầm cương", func() -> void:
		if san_dua == null:
			return
		var dang_cb_now := camera != null and camera.has_method("dang_o_chuong_bo") and bool(camera.call("dang_o_chuong_bo"))
		if dang_cb_now and san_dua.has_method("bat_dau_dat_bo_chuong"):
			san_dua.call("bat_dau_dat_bo_chuong")
		elif (not bool(san_dua.get("dang_di_bo"))) and bool(san_dua.get("vua_dat_bo_len_bua")) and int(san_dua.get("trang_thai_dua")) == 0 and san_dua.has_method("bat_dau_luot_dua"):
			san_dua.call("bat_dau_luot_dua", false, false)
		elif san_dua.has_method("bo_chuong_da_vao_san") and bool(san_dua.call("bo_chuong_da_vao_san")) and san_dua.has_method("co_the_len_bua") and bool(san_dua.call("co_the_len_bua")):
			san_dua.call("len_bua_lai", true)
		elif san_dua.has_method("dang_dat_bo_ra_san") and bool(san_dua.call("dang_dat_bo_ra_san")):
			san_dua.call("chuyen_doi_dat_bo")
		elif san_dua.has_method("co_the_dat_bo_chuong") and bool(san_dua.call("co_the_dat_bo_chuong")):
			san_dua.call("chuyen_doi_dat_bo")
		elif san_dua.has_method("len_bua_lai"):
			san_dua.call("len_bua_lai", true)
	, "chinh", 12, "Nhấn F để cầm/thả dây dắt bò · Nhấn E để lên bừa cầm lái")
	_btn_tuong_tac.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_btn_tuong_tac.offset_left = -182
	_btn_tuong_tac.offset_right = 182
	_btn_tuong_tac.offset_top = -78
	_btn_tuong_tac.offset_bottom = -46
	_btn_tuong_tac.visible = false
	_root_ui.add_child(_btn_tuong_tac)

	# Toast nằm sạch dưới la bàn (offset_top = 80)
	_panel_toast = PanelContainer.new()
	_panel_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_panel_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel_toast.offset_left = -200
	_panel_toast.offset_right = 200
	_panel_toast.offset_top = 80
	_panel_toast.add_theme_stylebox_override("panel", _tao_box(COL_BG_DEEP, COL_BORDER, 1, 4, 14, 5))
	_panel_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_toast.visible = false
	_root_ui.add_child(_panel_toast)

	_lbl_toast = _tao_lbl("", 11, COL_TEXT)
	_lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel_toast.add_child(_lbl_toast)

	# Dải Phụ Đề Tiếng Việt trực tiếp (trên Mobile đặt gọn ngay dưới La bàn phía trên -> 0 che mặt bừa & chân nài bò!)
	_panel_phu_de = PanelContainer.new()
	if _la_mobile:
		_panel_phu_de.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_panel_phu_de.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_panel_phu_de.grow_vertical = Control.GROW_DIRECTION_END
		_panel_phu_de.offset_left = -280
		_panel_phu_de.offset_right = 280
		_panel_phu_de.offset_top = 78
		_panel_phu_de.offset_bottom = 118
	else:
		_panel_phu_de.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_panel_phu_de.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_panel_phu_de.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_panel_phu_de.offset_left = -310
		_panel_phu_de.offset_right = 310
		_panel_phu_de.offset_top = -126
		_panel_phu_de.offset_bottom = -84
	_panel_phu_de.add_theme_stylebox_override("panel", _tao_box(Color(0.036, 0.044, 0.058, 0.84), Color(0.88, 0.74, 0.42, 0.56), 1, 6, 16, 6))
	_panel_phu_de.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_phu_de.visible = false
	_root_ui.add_child(_panel_phu_de)

	var pd_vb := VBoxContainer.new()
	pd_vb.add_theme_constant_override("separation", 2)
	pd_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_phu_de.add_child(pd_vb)

	_lbl_pd_spk = _tao_lbl("MC SÂN ĐẤU", 10, COL_ACCENT)
	_lbl_pd_spk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pd_vb.add_child(_lbl_pd_spk)

	_lbl_pd_txt = _tao_lbl("", 12, COL_TEXT)
	_lbl_pd_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_pd_txt.autowrap_mode = TextServer.AUTOWRAP_WORD
	_lbl_pd_txt.custom_minimum_size = Vector2(560, 0)
	pd_vb.add_child(_lbl_pd_txt)

	# Thanh hướng dẫn Tắt Trỏ Chuột cố định gọn dưới La bàn (chỉ hiện khi ĐÃ TẮT TRỎ CHUỘT -> 0 lỗi quên cách mở!)
	_panel_chuot_guide = PanelContainer.new()
	_panel_chuot_guide.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_panel_chuot_guide.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel_chuot_guide.offset_left = -280
	_panel_chuot_guide.offset_right = 280
	_panel_chuot_guide.offset_top = 80
	_panel_chuot_guide.add_theme_stylebox_override("panel", _tao_box(Color(0.045, 0.055, 0.072, 0.84), Color(0.88, 0.75, 0.44, 0.52), 1, 4, 14, 4))
	_panel_chuot_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_chuot_guide.visible = false
	_root_ui.add_child(_panel_chuot_guide)

	_lbl_chuot_guide = _tao_lbl("◉ ĐÃ TẮT TRỎ CHUỘT · Di chuột xoay Lên/Xuống 360° · [TAB] / [ESC] Hiện lại trỏ · Giữ [ALT] bấm HUD", 10, COL_ACCENT)
	_lbl_chuot_guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel_chuot_guide.add_child(_lbl_chuot_guide)

	# Tâm ngắm tối giản ở chính giữa màn hình (chỉ hiện khi đang tắt trỏ chuột xoay 360°)
	_crosshair = CrosshairCtrl.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.offset_left = -36
	_crosshair.offset_right = 36
	_crosshair.offset_top = -18
	_crosshair.offset_bottom = 18
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.visible = false
	_root_ui.add_child(_crosshair)


func _dung_bang_mua_giai() -> void:
	_panel_mua_giai = PanelContainer.new()
	_panel_mua_giai.set_anchors_preset(Control.PRESET_CENTER)
	_panel_mua_giai.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel_mua_giai.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel_mua_giai.offset_left = -318
	_panel_mua_giai.offset_right = 318
	_panel_mua_giai.offset_top = -312
	_panel_mua_giai.offset_bottom = 312
	_panel_mua_giai.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_mua_giai.visible = false
	_root_ui.add_child(_panel_mua_giai)
	var mg_mc := _gan_nen_kinh_mo(_panel_mua_giai, 8.0, 2.5, 14, 11, Color(0.050, 0.058, 0.076, 0.84), Color(0.032, 0.038, 0.050, 0.92))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	mg_mc.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var title := _tao_lbl("Mùa Giải 8 Núi · Cúp Sene Dolta", 20, COL_ACCENT)
	title.add_theme_font_override("font", FONT_INK)
	title.add_theme_constant_override("outline_size", 4)
	title.add_theme_color_override("font_outline_color", Color(0.02, 0.024, 0.034, 0.92))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	hdr.add_child(_tao_nut("Chế độ khác" if _la_mobile else "Chế độ khác [F4]", func() -> void: _mo_bang_che_do(0), "ghost", 10))
	hdr.add_child(_tao_nut("✕", func() -> void: _panel_mua_giai.visible = false; _cap_nhat_scrim(), "ghost", 11))

	_lbl_mg_status = _tao_lbl("Cúp: 0  ·  Điểm: 280 đ  ·  Phong độ 100%  ·  Mệt 0%", 11, COL_ACCENT)
	vb.add_child(_lbl_mg_status)

	var mg_body: VBoxContainer = vb
	if _la_mobile:
		var mg_sc := ScrollContainer.new()
		mg_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		mg_sc.custom_minimum_size = Vector2(616, 460)
		vb.add_child(mg_sc)
		mg_body = VBoxContainer.new()
		mg_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mg_body.add_theme_constant_override("separation", 6)
		mg_sc.add_child(mg_body)

	# 1) Sơ đồ 4 Vòng Đấu Giải + Mục tiêu phụ
	var p_ch := PanelContainer.new()
	p_ch.add_theme_stylebox_override("panel", _st_well)
	mg_body.add_child(p_ch)
	var v_ch := VBoxContainer.new()
	v_ch.add_theme_constant_override("separation", 3)
	p_ch.add_child(v_ch)
	v_ch.add_child(_tao_muc_hdr("NHÁNH ĐẤU 4 VÒNG (8 ĐỘI LOẠI TRỰC TIẾP)"))
	_lbl_mg_changs.clear()
	for i in 4:
		var lc := _tao_lbl("", 10, COL_TEXT_SUB)
		_lbl_mg_changs.append(lc)
		v_ch.add_child(lc)
	_lbl_mg_muc_tieu = _tao_lbl("Mục tiêu phụ: ...", 10, COL_GOOD)
	v_ch.add_child(_lbl_mg_muc_tieu)

	# 2) Chọn 3 Giống Bò Đặc Hữu & Chăm Bò Chuồng Bò Trước Trận
	var p_gb := PanelContainer.new()
	p_gb.add_theme_stylebox_override("panel", _st_well)
	mg_body.add_child(p_gb)
	var v_gb := VBoxContainer.new()
	v_gb.add_theme_constant_override("separation", 4)
	p_gb.add_child(v_gb)
	v_gb.add_child(_tao_muc_hdr("3 GIỐNG BÒ ĐẶC HỮU & CHĂM BÒ CHUỒNG TRƯỚC TRẬN"))
	var r_gb := HBoxContainer.new()
	r_gb.add_theme_constant_override("separation", 4)
	v_gb.add_child(r_gb)
	_btns_mg_giong.clear()
	var ten_gb := ["Bò Trắng Khmer (Lướt)", "Bò Vàng Bảy Núi (Bùn)", "Bò Nâu Ô Lâm (Bền)"]
	for i in 3:
		var idx := i
		var bg := _tao_nut(ten_gb[i], func() -> void:
			if san_dua and san_dua.has_method("chon_giong_bo_mua_giai"):
				san_dua.call("chon_giong_bo_mua_giai", idx)
				_cap_nhat_bang_mua_giai()
		, "thuong", 10)
		bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btns_mg_giong.append(bg)
		r_gb.add_child(bg)
	_lbl_mg_giong_desc = _tao_lbl("", 10, COL_TEXT_SUB)
	v_gb.add_child(_lbl_mg_giong_desc)

	var r_cham := HBoxContainer.new()
	r_cham.add_theme_constant_override("separation", 4)
	v_gb.add_child(r_cham)
	_btns_mg_cham.clear()
	var cham_defs := [
		["tam_bun", "Tắm Bùn (80đ)", "Giảm -35% mệt · +14% phong độ"],
		["co_non", "Cỏ Non (95đ)", "+12% sức bền trận kế"],
		["tap_nhip", "Tập Nhịp (95đ)", "+22% Nhịp Vàng & +8% cua trận kế"],
	]
	for cd in cham_defs:
		var act_id: String = str(cd[0])
		var bc := _tao_nut(str(cd[1]), func() -> void:
			if san_dua and san_dua.has_method("cham_bo_mua_giai"):
				san_dua.call("cham_bo_mua_giai", act_id)
				_cap_nhat_bang_mua_giai()
		, "thuong", 10, str(cd[2]))
		bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btns_mg_cham.append(bc)
		r_cham.add_child(bc)

	# 3) Huấn luyện nâng cấp 3 chỉ số vật lý
	var p_up := PanelContainer.new()
	p_up.add_theme_stylebox_override("panel", _st_well)
	mg_body.add_child(p_up)
	var v_up := VBoxContainer.new()
	v_up.add_theme_constant_override("separation", 4)
	p_up.add_child(v_up)
	v_up.add_child(_tao_muc_hdr("HUẤN LUYỆN ĐÔI BÒ (CHỈ SỐ VẬT LÝ)"))
	_lbl_mg_stats.clear()
	_btns_mg_up.clear()
	var keys_up := ["toc_do", "suc_ben", "can_bang"]
	for i in 3:
		var key_s: String = keys_up[i]
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 8)
		v_up.add_child(r)
		var ls := _tao_lbl("", 10, COL_TEXT)
		ls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_lbl_mg_stats.append(ls)
		r.add_child(ls)
		var bu := _tao_nut("Nâng (200đ)", func() -> void:
			if san_dua and san_dua.has_method("nang_cap_mua_giai"):
				san_dua.call("nang_cap_mua_giai", key_s)
				_cap_nhat_bang_mua_giai()
		, "thuong", 10)
		bu.custom_minimum_size = Vector2(108, 0)
		_btns_mg_up.append(bu)
		r.add_child(bu)

	# 4) Ngoại hình màu lông & áo nài
	var p_cus := PanelContainer.new()
	p_cus.add_theme_stylebox_override("panel", _st_well)
	mg_body.add_child(p_cus)
	var v_cus := VBoxContainer.new()
	v_cus.add_theme_constant_override("separation", 4)
	p_cus.add_child(v_cus)
	var r_long := HBoxContainer.new()
	r_long.add_theme_constant_override("separation", 4)
	v_cus.add_child(r_long)
	var l_l := _tao_lbl("Lông:", 10, COL_TEXT_MUTE)
	l_l.custom_minimum_size = Vector2(42, 0)
	r_long.add_child(l_l)
	var ten_long := ["Trắng Mây", "Vàng Kim", "Nâu Đỏ", "Đen Vũ"]
	_btns_mg_long.clear()
	for i in 4:
		var idx := i
		var bl := _tao_nut(ten_long[i], func() -> void:
			if san_dua and is_instance_valid(san_dua.get("mua_giai")):
				var ao_cur := int(san_dua.get("mua_giai").get("mau_ao_idx"))
				san_dua.call("doi_ngoai_hinh_mua_giai", idx, ao_cur)
				_cap_nhat_bang_mua_giai()
		, "thuong", 10)
		bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btns_mg_long.append(bl)
		r_long.add_child(bl)

	var r_ao := HBoxContainer.new()
	r_ao.add_theme_constant_override("separation", 4)
	v_cus.add_child(r_ao)
	var l_a := _tao_lbl("Áo nài:", 10, COL_TEXT_MUTE)
	l_a.custom_minimum_size = Vector2(42, 0)
	r_ao.add_child(l_a)
	var ten_ao := ["Xanh Lam", "Đỏ Son", "Vàng Nghệ", "Xanh Lục"]
	_btns_mg_ao.clear()
	for i in 4:
		var idx := i
		var ba := _tao_nut(ten_ao[i], func() -> void:
			if san_dua and is_instance_valid(san_dua.get("mua_giai")):
				var lg_cur := int(san_dua.get("mua_giai").get("mau_long_idx"))
				san_dua.call("doi_ngoai_hinh_mua_giai", lg_cur, idx)
				_cap_nhat_bang_mua_giai()
		, "thuong", 10)
		ba.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btns_mg_ao.append(ba)
		r_ao.add_child(ba)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	vb.add_child(foot)
	_btn_mg_thi_dau = _tao_nut("Thi đấu Vòng 1/4", func() -> void:
		_panel_mua_giai.visible = false
		_cap_nhat_scrim()
		if san_dua and san_dua.has_method("bat_dau_chang_mua_giai"):
			san_dua.call("bat_dau_chang_mua_giai")
	, "chinh", 12)
	_btn_mg_thi_dau.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_btn_mg_thi_dau)

	foot.add_child(_tao_nut("Đặt lại", func() -> void:
		if san_dua and san_dua.has_method("dat_lai_mua_giai"):
			san_dua.call("dat_lai_mua_giai")
			_cap_nhat_bang_mua_giai()
	, "thuong", 11, "Đặt lại Mùa Giải về Vòng 1/4"))
	foot.add_child(_tao_nut("Đóng" if _la_mobile else "Đóng [F7]", func() -> void: _panel_mua_giai.visible = false; _cap_nhat_scrim(), "thuong", 11))


func _dung_bang_che_do_mo_rong() -> void:
	_panel_che_do = PanelContainer.new()
	_panel_che_do.set_anchors_preset(Control.PRESET_CENTER)
	_panel_che_do.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel_che_do.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel_che_do.offset_left = -310
	_panel_che_do.offset_right = 310
	_panel_che_do.offset_top = -238
	_panel_che_do.offset_bottom = 238
	_panel_che_do.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_che_do.visible = false
	_root_ui.add_child(_panel_che_do)
	var cd_mc := _gan_nen_kinh_mo(_panel_che_do, 8.0, 2.5, 16, 14, Color(0.050, 0.058, 0.076, 0.84), Color(0.032, 0.038, 0.050, 0.92))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	cd_mc.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var title := _tao_lbl("Chế Độ Chuyên Sâu · 8 Núi", 20, COL_ACCENT)
	title.add_theme_font_override("font", FONT_INK)
	title.add_theme_constant_override("outline_size", 4)
	title.add_theme_color_override("font_outline_color", Color(0.02, 0.024, 0.034, 0.92))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	hdr.add_child(_tao_nut("✕", func() -> void: _panel_che_do.visible = false; _cap_nhat_scrim(), "ghost", 11))

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 5)
	vb.add_child(tabs)
	_btns_cd_tabs.clear()
	var t_names := ["⏱ Bấm Giờ & Ghost", "⚔ Lôi Đài Bất Bại", "✦ 4 Thử Thách Kỹ Năng"]
	for i in 3:
		var idx := i
		var bt := _tao_nut(t_names[i], func() -> void: _chon_tab_che_do(idx), "active" if i == 0 else "thuong", 11)
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btns_cd_tabs.append(bt)
		tabs.add_child(bt)

	var cd_host: VBoxContainer = vb
	if _la_mobile:
		var cd_sc := ScrollContainer.new()
		cd_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		cd_sc.custom_minimum_size = Vector2(604, 410)
		vb.add_child(cd_sc)
		cd_host = VBoxContainer.new()
		cd_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cd_host.add_theme_constant_override("separation", 6)
		cd_sc.add_child(cd_host)

	_cd_pages.clear()

	# TAB 0: TIME TRIAL & GHOST REPLAY
	var pg0 := VBoxContainer.new()
	pg0.add_theme_constant_override("separation", 6)
	cd_host.add_child(pg0)
	_cd_pages.append(pg0)
	pg0.add_child(_tao_lbl("Đua 2 vòng phá kỷ lục · Tự lưu Bóng Ma (Ghost) 0ms GPU để bạn đua so kè chính mình!", 11, COL_TEXT_SUB))
	_lbl_tt_rows.clear()
	var ms_names := ["Chuẩn Sene Dolta", "Nắng Gắt · Bùn Đặc", "Mưa Rào · Nước Sâu"]
	for i in 3:
		var idx := i
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", _st_well)
		pg0.add_child(pc)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		pc.add_child(hb)
		var lv := VBoxContainer.new()
		lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(lv)
		lv.add_child(_tao_lbl(ms_names[i], 12, COL_TEXT, true))
		var lr := _tao_lbl("Chưa có kỷ lục · Chạy để tạo Ghost!", 10, COL_TEXT_SUB)
		_lbl_tt_rows.append(lr)
		lv.add_child(lr)
		var b_go := _tao_nut("Bấm Giờ", func() -> void:
			_panel_che_do.visible = false
			_cap_nhat_scrim()
			if san_dua and san_dua.has_method("bat_dau_time_trial"):
				san_dua.call("bat_dau_time_trial", idx)
		, "chinh", 11)
		b_go.custom_minimum_size = Vector2(96, 0)
		hb.add_child(b_go)

	# TAB 1: LÔI ĐÀI BẤT BẠI (ENDLESS GAUNTLET)
	var pg1 := VBoxContainer.new()
	pg1.add_theme_constant_override("separation", 8)
	pg1.visible = false
	cd_host.add_child(pg1)
	_cd_pages.append(pg1)
	pg1.add_child(_tao_lbl("Đấu chuỗi sinh tồn vô hạn! Xoay tua Đuổi/Dẫn, Mặt Sân, Cá Tính AI & chọn 1 trong 3 Phúc Lợi sau mỗi trận thắng.", 11, COL_TEXT_SUB))
	var p_ld := PanelContainer.new()
	p_ld.add_theme_stylebox_override("panel", _st_well)
	pg1.add_child(p_ld)
	var v_ld := VBoxContainer.new()
	v_ld.add_theme_constant_override("separation", 5)
	p_ld.add_child(v_ld)
	_lbl_ld_info = _tao_lbl("Chuỗi hiện tại: 0 · Kỷ lục: 0", 12, COL_ACCENT, true)
	v_ld.add_child(_lbl_ld_info)
	_lbl_ld_perks = _tao_lbl("Phúc lợi đang giữ: Chưa có", 10, COL_TEXT_SUB)
	_lbl_ld_perks.autowrap_mode = TextServer.AUTOWRAP_WORD
	v_ld.add_child(_lbl_ld_perks)
	var r_ld := HBoxContainer.new()
	r_ld.add_theme_constant_override("separation", 6)
	pg1.add_child(r_ld)
	_btn_ld_start = _tao_nut("Bắt Đầu Chuỗi Lôi Đài Mới", func() -> void:
		_panel_che_do.visible = false
		_cap_nhat_scrim()
		if san_dua and san_dua.has_method("bat_dau_loi_dai"):
			san_dua.call("bat_dau_loi_dai", false)
	, "chinh", 12)
	_btn_ld_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_ld.add_child(_btn_ld_start)
	_btn_ld_cont = _tao_nut("Tiếp Tục Vòng Kế", func() -> void:
		_panel_che_do.visible = false
		_cap_nhat_scrim()
		if san_dua == null:
			return
		var cdm_r: Variant = san_dua.get("che_do_mo_rong")
		if is_instance_valid(cdm_r) and bool(cdm_r.get("ld_cho_chon_perk")):
			var pks: Array = cdm_r.get("ld_lua_chon_perk")
			_hien_bang_chon_perk(pks, {
				"chuoi": int(cdm_r.get("ld_chuoi")),
				"diem_vong": 0,
				"ky_luc": int(cdm_r.get("ld_ky_luc")),
			})
		elif san_dua.has_method("bat_dau_loi_dai"):
			san_dua.call("bat_dau_loi_dai", true)
	, "active", 12)
	_btn_ld_cont.visible = false
	r_ld.add_child(_btn_ld_cont)

	# TAB 2: 4 THỬ THÁCH KỸ NĂNG
	var pg2 := VBoxContainer.new()
	pg2.add_theme_constant_override("separation", 5)
	pg2.visible = false
	cd_host.add_child(pg2)
	_cd_pages.append(pg2)
	pg2.add_child(_tao_lbl("Hoàn thành 4 bài luyện nài bò chuyên sâu để nhận Huy Chương & điểm thưởng Mùa Giải!", 10, COL_TEXT_SUB))
	_lbl_th_rows.clear()
	var th_titles := [
		"1. Cổng Trống Xuất Phát (100m < 11.2s)",
		"2. Nhịp Vàng Xà-lul (Combo ≥ ×5 trong 34s)",
		"3. Vũ Điệu Ôm Cua Bùn (1 vòng Mưa Sâu < 34s · 0 trượt)",
		"4. Áp Sát Chạm Bừa 18s (Vòng Thả 15m)",
	]
	for i in 4:
		var idx := i
		var pt := PanelContainer.new()
		pt.add_theme_stylebox_override("panel", _st_well)
		pg2.add_child(pt)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		pt.add_child(hb)
		var lv := VBoxContainer.new()
		lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(lv)
		lv.add_child(_tao_lbl(th_titles[i], 11, COL_TEXT, true))
		var l_st := _tao_lbl("Chưa hoàn thành", 10, COL_TEXT_MUTE)
		_lbl_th_rows.append(l_st)
		lv.add_child(l_st)
		var b_th := _tao_nut("Thử Thách", func() -> void:
			_panel_che_do.visible = false
			_cap_nhat_scrim()
			if san_dua and san_dua.has_method("bat_dau_thu_thach"):
				san_dua.call("bat_dau_thu_thach", idx)
		, "chinh", 10)
		b_th.custom_minimum_size = Vector2(92, 0)
		hb.add_child(b_th)

	var foot_cd := HBoxContainer.new()
	foot_cd.alignment = BoxContainer.ALIGNMENT_END
	vb.add_child(foot_cd)
	foot_cd.add_child(_tao_nut("Đóng" if _la_mobile else "Đóng [F4]", func() -> void: _panel_che_do.visible = false; _cap_nhat_scrim(), "thuong", 11))


func _dung_bang_chon_perk() -> void:
	_panel_perk = PanelContainer.new()
	_panel_perk.set_anchors_preset(Control.PRESET_CENTER)
	_panel_perk.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel_perk.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel_perk.custom_minimum_size = Vector2(596, 0)
	_panel_perk.offset_left = -298
	_panel_perk.offset_right = 298
	_panel_perk.offset_top = -175
	_panel_perk.offset_bottom = 175
	_panel_perk.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_perk.visible = false
	_root_ui.add_child(_panel_perk)
	var pk_mc := _gan_nen_kinh_mo(_panel_perk, 8.0, 2.5, 16, 14, Color(0.052, 0.060, 0.078, 0.88), Color(0.032, 0.038, 0.052, 0.94))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	pk_mc.add_child(vb)

	var t := _tao_lbl("Chiến Thắng Lôi Đài · Chọn 1 Phúc Lợi", 21, COL_ACCENT)
	t.add_theme_font_override("font", FONT_INK)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)

	_lbl_perk_hdr = _tao_lbl("Chuỗi thắng: 1 · Chọn 1 trong 3 Phúc Lợi cộng dồn cho vòng tiếp theo:", 11, COL_TEXT_SUB)
	_lbl_perk_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_lbl_perk_hdr)

	_btns_perk_choice.clear()
	_lbls_perk_desc.clear()
	for i in 3:
		var idx := i
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", _st_well)
		vb.add_child(box)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		box.add_child(hb)
		var ld := _tao_lbl("", 11, COL_TEXT)
		ld.custom_minimum_size = Vector2(370, 0)
		ld.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ld.autowrap_mode = TextServer.AUTOWRAP_WORD
		_lbls_perk_desc.append(ld)
		hb.add_child(ld)
		var bp := _tao_nut("Chọn & Đấu [%d]" % (idx + 1), func() -> void:
			_panel_perk.visible = false
			_cap_nhat_scrim()
			if san_dua and san_dua.has_method("chon_perk_loi_dai"):
				san_dua.call("chon_perk_loi_dai", idx)
		, "chinh", 11)
		bp.custom_minimum_size = Vector2(150, 0)
		_btns_perk_choice.append(bp)
		hb.add_child(bp)
	var pk_hint := _tao_lbl("Phím tắt [1]/[2]/[3] chọn nhanh · [ESC] tạm ẩn (mở lại qua [F4] → Lôi Đài)", 10, COL_TEXT_MUTE)
	pk_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(pk_hint)


func _hien_bang_chon_perk(perks: Array, info: Dictionary) -> void:
	if _panel_perk == null:
		return
	_dam_bao_hien_hud()
	_lbl_perk_hdr.text = "★ Chuỗi %d trận thắng (+%dđ · Kỷ lục %d) · Chọn 1 Phúc Lợi cho Vòng %d:" % [
		int(info.get("chuoi", 1)), int(info.get("diem_vong", 0)), int(info.get("ky_luc", 1)), int(info.get("chuoi", 1)) + 1
	]
	for i in mini(3, _lbls_perk_desc.size()):
		if i < perks.size():
			var pk: Dictionary = perks[i]
			_lbls_perk_desc[i].text = "✦ %s\n%s" % [str(pk.get("ten", "")), str(pk.get("mo_ta", ""))]
			_btns_perk_choice[i].visible = true
		else:
			_lbls_perk_desc[i].text = ""
			_btns_perk_choice[i].visible = false
	if _panel_mua_giai: _panel_mua_giai.visible = false
	if _panel_che_do: _panel_che_do.visible = false
	if _panel_help: _panel_help.visible = false
	if _panel_ket_qua: _panel_ket_qua.visible = false
	_dat_drawer(false)
	_reset_ui_lai_inputs()
	_nha_khoa_chuot()
	_panel_perk.visible = true
	_panel_perk.reset_size()
	_dong_bo_kich_thuoc_kinh_hud()
	_cap_nhat_scrim()


func _mo_bang_che_do(tab_i := 0) -> void:
	if _che_do_2p or _panel_che_do == null:
		return
	_dam_bao_hien_hud()
	_panel_che_do.visible = true
	if _panel_mua_giai: _panel_mua_giai.visible = false
	if _panel_perk: _panel_perk.visible = false
	if _panel_help: _panel_help.visible = false
	if _panel_ket_qua: _panel_ket_qua.visible = false
	_dat_drawer(false)
	_reset_ui_lai_inputs()
	_nha_khoa_chuot()
	_chon_tab_che_do(tab_i)
	_cap_nhat_bang_che_do()
	_panel_che_do.reset_size()
	_dong_bo_kich_thuoc_kinh_hud()
	_cap_nhat_scrim()


func _chuyen_bang_che_do() -> void:
	if _che_do_2p or _panel_che_do == null:
		return
	if _panel_che_do.visible:
		_panel_che_do.visible = false
		_cap_nhat_scrim()
	else:
		_mo_bang_che_do(_cd_tab)


func _chon_tab_che_do(idx: int) -> void:
	_cd_tab = clampi(idx, 0, _cd_pages.size() - 1)
	for i in _cd_pages.size():
		_cd_pages[i].visible = (i == _cd_tab)
		if i < _btns_cd_tabs.size():
			_style_nut(_btns_cd_tabs[i], "active" if i == _cd_tab else "thuong", 11)
	_cap_nhat_bang_che_do()


func _cap_nhat_bang_che_do() -> void:
	if _panel_che_do == null or san_dua == null:
		return
	var cdm: Variant = san_dua.get("che_do_mo_rong")
	if not is_instance_valid(cdm):
		return
	var hc_names: Array = cdm.get("TEN_HUY_CHUONG")
	var tt_medals: Array = cdm.get("TT_MEDAL_SEC")
	for i in mini(3, _lbl_tt_rows.size()):
		var rec: Dictionary = cdm.call("tt_lay_ky_luc", i)
		if rec.is_empty():
			var ng_i: Array = tt_medals[i] if i < tt_medals.size() else [68.0, 62.5, 58.0, 53.5]
			_lbl_tt_rows[i].text = "Chưa có kỷ lục · Đồng <%.0fs · Vàng <%.0fs · Huyền Thoại <%.1fs" % [float(ng_i[0]), float(ng_i[2]), float(ng_i[3])]
			_set_lbl_col(_lbl_tt_rows[i], COL_TEXT_MUTE)
		else:
			var m_i := clampi(int(rec.get("medal", 0)), 0, hc_names.size() - 1)
			var co_g := bool(cdm.call("tt_co_ghost", i))
			_lbl_tt_rows[i].text = "Kỷ lục: %.2fs (V1 %.2fs · V2 %.2fs) · HC %s%s" % [
				float(rec.get("best_time", 0.0)), float(rec.get("best_s1", 0.0)), float(rec.get("best_s2", 0.0)),
				str(hc_names[m_i]), " · Có Ghost!" if co_g else ""
			]
			_set_lbl_col(_lbl_tt_rows[i], COL_ACCENT if m_i >= 3 else COL_GOOD)

	var ld_on := bool(cdm.get("ld_dang_chay"))
	var ld_c := int(cdm.get("ld_chuoi"))
	var ld_kl := int(cdm.get("ld_ky_luc"))
	var ld_d := int(cdm.get("ld_diem"))
	_lbl_ld_info.text = "Chuỗi hiện tại: %d trận  ·  Kỷ lục Lôi Đài: %d trận  ·  Điểm: %d" % [ld_c, ld_kl, ld_d]
	_lbl_ld_perks.text = "Phúc lợi đang giữ: %s" % str(cdm.call("ld_tom_tat_perks"))
	var cho_perk := bool(cdm.get("ld_cho_chon_perk"))
	_btn_ld_cont.visible = ld_on
	_btn_ld_cont.text = "Chọn Phúc Lợi ★" if cho_perk else "Tiếp Tục Vòng Kế"

	for i in mini(4, _lbl_th_rows.size()):
		var td: Dictionary = cdm.call("th_lay_tien_do", i)
		var mi := clampi(int(td.get("medal", 0)), 0, hc_names.size() - 1)
		var bv := float(td.get("best_val", 0.0))
		if mi > 0:
			var val_s := ("Combo ×%d" % int(round(bv))) if i == 1 else ("%.2fs" % bv)
			_lbl_th_rows[i].text = "★ Đã đạt Huy Chương %s · Tốt nhất: %s" % [str(hc_names[mi]), val_s]
			_set_lbl_col(_lbl_th_rows[i], COL_ACCENT if mi >= 3 else COL_GOOD)
		else:
			_lbl_th_rows[i].text = "Chưa đạt · Thưởng điểm Huấn Luyện cho Mùa Giải khi vượt qua!"
			_set_lbl_col(_lbl_th_rows[i], COL_TEXT_MUTE)


func _chuyen_bang_mua_giai() -> void:
	if _che_do_2p or _panel_mua_giai == null:
		return
	var se_mo := not _panel_mua_giai.visible
	if se_mo:
		_dam_bao_hien_hud()
	_panel_mua_giai.visible = se_mo
	if se_mo:
		if _panel_che_do: _panel_che_do.visible = false
		if _panel_perk: _panel_perk.visible = false
		if _panel_help: _panel_help.visible = false
		if _panel_ket_qua: _panel_ket_qua.visible = false
		_dat_drawer(false)
		_reset_ui_lai_inputs()
		_nha_khoa_chuot()
		_cap_nhat_bang_mua_giai()
		_panel_mua_giai.reset_size()
		_dong_bo_kich_thuoc_kinh_hud()
	_cap_nhat_scrim()


func _chuyen_bang_phim_tat() -> void:
	if _che_do_2p or _panel_help == null:
		return
	var se_mo := not _panel_help.visible
	if se_mo:
		_dam_bao_hien_hud()
	_panel_help.visible = se_mo
	if se_mo:
		if _panel_mua_giai: _panel_mua_giai.visible = false
		if _panel_che_do: _panel_che_do.visible = false
		if _panel_perk: _panel_perk.visible = false
		if _panel_ket_qua: _panel_ket_qua.visible = false
		_dat_drawer(false)
		_nha_khoa_chuot()
		_panel_help.reset_size()
		_dong_bo_kich_thuoc_kinh_hud()
	_cap_nhat_scrim()


func _cap_nhat_bang_mua_giai() -> void:
	if _panel_mua_giai == null or san_dua == null:
		return
	var mg: Variant = san_dua.get("mua_giai")
	if not is_instance_valid(mg):
		return
	var chang: int = int(mg.get("chang_hien_tai"))
	var cup: int = int(mg.get("so_cup_vo_dich"))
	var diem: int = int(mg.get("diem_thuong"))
	var pd: int = int(mg.get("phong_do"))
	var met: int = int(mg.get("met_moi"))
	var buff_k: String = str(mg.get("buff_tran_ke"))
	var buff_s := (" · Buff: %s" % buff_k.to_upper()) if buff_k != "" else ""
	_lbl_mg_status.text = "Cúp: %d  ·  Điểm: %d đ  ·  Vòng %d/4  ·  Phong độ %d%%  ·  Mệt %d%%%s" % [cup, diem, chang + 1, pd, met, buff_s]

	var ds_chang: Array = mg.get("CHANG_DAU")
	var ten_buoi := ["Sáng", "Trưa", "Chiều"]
	var ten_ms := ["Chuẩn", "Bùn Đặc", "Mưa Sâu"]
	var ten_tc := ["Cân Bằng", "Ôm Cua", "Bứt Phá", "Huyền Thoại"]
	for i in mini(ds_chang.size(), _lbl_mg_changs.size()):
		var c: Dictionary = ds_chang[i]
		var tag := "ĐANG ĐẤU" if i == chang else ("ĐÃ QUA" if i < chang else "CHỜ MỞ")
		var vai_s := "Đuổi" if bool(c.get("vai_doi_sau", true)) else "Dẫn"
		_lbl_mg_changs[i].text = "[%s] %s · %s (%s · Sân %s · AI %s · %s · +%dđ)" % [
			tag, str(c["ten"]), str(c["doi_thu"]),
			ten_buoi[clampi(int(c["buoi"]), 0, 2)],
			ten_ms[clampi(int(c.get("mat_san", 0)), 0, 2)],
			ten_tc[clampi(int(c.get("ai_tinh_cach", 0)), 0, 3)],
			vai_s, int(c["thuong_thang"]),
		]
		var col := COL_ACCENT if i == chang else (COL_GOOD if i < chang else COL_TEXT_MUTE)
		_set_lbl_col(_lbl_mg_changs[i], col)
	if _lbl_mg_muc_tieu and chang < ds_chang.size():
		_lbl_mg_muc_tieu.text = "✦ Mục tiêu phụ vòng này: %s" % str(ds_chang[chang].get("muc_tieu_ten", ""))

	var gb_cur: int = int(mg.get("giong_bo_idx"))
	for i in _btns_mg_giong.size():
		_style_nut(_btns_mg_giong[i], "active" if i == gb_cur else "thuong", 10)
	if _lbl_mg_giong_desc and mg.has_method("giong_bo_hien_tai"):
		var gbi: Dictionary = mg.call("giong_bo_hien_tai")
		_lbl_mg_giong_desc.text = "✦ %s (%s): %s" % [str(gbi["ten"]), str(gbi["biet_danh"]), str(gbi["mo_ta"])]

	var cham_ids := ["tam_bun", "co_non", "tap_nhip"]
	for i in mini(cham_ids.size(), _btns_mg_cham.size()):
		_style_nut(_btns_mg_cham[i], "active" if buff_k == cham_ids[i] else "thuong", 10)

	var c_td: int = int(mg.get("cap_toc_do"))
	var c_sb: int = int(mg.get("cap_suc_ben"))
	var c_cb: int = int(mg.get("cap_can_bang"))
	var caps := [c_td, c_sb, c_cb]
	var labels_u := [
		"Cơ bắp & Tốc độ · Lv %d/5  (Tổng %+.0f%% kéo)" % [c_td, (float(mg.call("he_so_toc_do")) - 1.0) * 100.0],
		"Thể lực & Sức bền · Lv %d/5  (Tổng %+.0f%% bền)" % [c_sb, (float(mg.call("he_so_suc_ben")) - 1.0) * 100.0],
		"Luyện bừa & Giữ cua · Lv %d/5  (Tổng %+.0f%% bám)" % [c_cb, (float(mg.call("he_so_can_bang")) - 1.0) * 100.0],
	]
	for i in 3:
		_lbl_mg_stats[i].text = labels_u[i]
		var gia: int = int(mg.call("gia_nang_cap", caps[i]))
		if gia <= 0:
			_btns_mg_up[i].text = "TỐI ĐA"
			_style_nut(_btns_mg_up[i], "active", 10)
		else:
			_btns_mg_up[i].text = "Nâng (%dđ)" % gia
			_style_nut(_btns_mg_up[i], "chinh" if diem >= gia else "thuong", 10)

	var lg_cur: int = int(mg.get("mau_long_idx"))
	for i in _btns_mg_long.size():
		_style_nut(_btns_mg_long[i], "active" if i == lg_cur else "thuong", 10)
	var ao_cur: int = int(mg.get("mau_ao_idx"))
	for i in _btns_mg_ao.size():
		_style_nut(_btns_mg_ao[i], "active" if i == ao_cur else "thuong", 10)

	_btn_mg_thi_dau.text = "Thi đấu Vòng %d/4" % (chang + 1)


func _dung_bang_ket_qua() -> void:
	_panel_ket_qua = PanelContainer.new()
	_panel_ket_qua.set_anchors_preset(Control.PRESET_CENTER)
	_panel_ket_qua.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel_ket_qua.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel_ket_qua.custom_minimum_size = Vector2(460, 0)
	_panel_ket_qua.offset_left = -240
	_panel_ket_qua.offset_right = 240
	_panel_ket_qua.offset_top = -134
	_panel_ket_qua.offset_bottom = 134
	_panel_ket_qua.add_theme_stylebox_override("panel", _st_modal)
	_panel_ket_qua.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_ket_qua.visible = false
	add_child(_panel_ket_qua)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	_panel_ket_qua.add_child(vb)

	_lbl_kq_tieu_de = _tao_lbl("Chạm Bừa Tuyệt Đối", 26, COL_ACCENT)
	_lbl_kq_tieu_de.add_theme_font_override("font", FONT_INK)
	_lbl_kq_tieu_de.add_theme_constant_override("outline_size", 4)
	_lbl_kq_tieu_de.add_theme_color_override("font_outline_color", Color(0.02, 0.024, 0.034, 0.92))
	_lbl_kq_tieu_de.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_lbl_kq_tieu_de)

	_lbl_kq_sao = _tao_lbl("★ ★ ★", 20, COL_ACCENT)
	_lbl_kq_sao.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_lbl_kq_sao)

	_lbl_kq_chi_tiet = _tao_lbl("", 12, COL_TEXT_SUB)
	_lbl_kq_chi_tiet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_kq_chi_tiet.autowrap_mode = TextServer.AUTOWRAP_WORD
	vb.add_child(_lbl_kq_chi_tiet)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	vb.add_child(hb)
	_btn_kq_dua_lai = _tao_nut("Đua lại [R]", func() -> void:
		_panel_ket_qua.visible = false
		_cap_nhat_scrim()
		if san_dua == null: return
		if _kq_la_2p and san_dua.has_method("bat_dau_luot_dua_2p"):
			san_dua.call("bat_dau_luot_dua_2p", _kq_bo3_xong)
		elif _kq_la_mg and san_dua.has_method("bat_dau_chang_mua_giai"):
			san_dua.call("bat_dau_chang_mua_giai")
		elif san_dua.has_method("dat_lai_luot_dua"):
			san_dua.call("dat_lai_luot_dua")
		elif san_dua.has_method("bat_dau_luot_dua"):
			san_dua.call("bat_dau_luot_dua")
	, "chinh", 12)
	_btn_kq_dua_lai.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(_btn_kq_dua_lai)
	_btn_kq_phu = _tao_nut("Xuống bò", func() -> void:
		_panel_ket_qua.visible = false
		_cap_nhat_scrim()
		if san_dua == null: return
		if _kq_la_2p and san_dua.has_method("tat_2_nguoi_choi"):
			san_dua.call("tat_2_nguoi_choi")
		elif _kq_la_mg:
			_chuyen_bang_mua_giai()
		elif _kq_che_do == 2 or _kq_che_do == 3 or _kq_che_do == 4:
			_mo_bang_che_do(0 if _kq_che_do == 2 else (1 if _kq_che_do == 3 else 2))
		elif san_dua.has_method("xuong_bo_di_map"):
			san_dua.call("xuong_bo_di_map")
	, "thuong", 12)
	_btn_kq_phu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(_btn_kq_phu)
	hb.add_child(_tao_nut("Đóng", func() -> void: _panel_ket_qua.visible = false; _cap_nhat_scrim(), "ghost", 11))


func _hien_ket_qua(kq: Dictionary) -> void:
	if _panel_ket_qua == null:
		return
	var thang := bool(kq.get("thang", false))
	_kq_la_2p = bool(kq.get("che_do_2p", false))
	_kq_la_mg = bool(kq.get("mua_giai", false))
	_kq_che_do = int(kq.get("che_do", 0))
	_kq_bo3_xong = bool(kq.get("bo3_xong", true))
	_lbl_kq_tieu_de.text = str(kq.get("tieu_de", "HOÀN THÀNH"))
	_set_lbl_col(_lbl_kq_tieu_de, COL_ACCENT if thang else COL_DANGER)
	var sao := clampi(int(kq.get("sao", 1)), 1, 3)
	_lbl_kq_sao.text = "★ ".repeat(sao).strip_edges() + (" ☆".repeat(3 - sao))
	_lbl_kq_chi_tiet.text = "%s\n\nThời gian %.2fs · Max %.1f km/h · Combo ×%d\nThúc chuẩn ×%d · Trượt bừa: %d" % [
		str(kq.get("chi_tiet", "")),
		float(kq.get("thoi_gian", 0.0)),
		float(kq.get("vmax_kmh", 0.0)),
		int(kq.get("combo_max", 0)),
		int(kq.get("thuc_chuan", 0)),
		int(kq.get("so_lan_truot", 0)),
	]
	if _kq_la_2p:
		_btn_kq_dua_lai.text = "Loạt Bo3 Mới [R]" if _kq_bo3_xong else "Đua Ván Kế (Đổi Vai) [R]"
		_btn_kq_phu.text = "Thoát 2P [F8]"
	elif _kq_la_mg:
		var ch_cur := int(san_dua.get("mua_giai").get("chang_hien_tai")) + 1 if (san_dua and is_instance_valid(san_dua.get("mua_giai"))) else 1
		_btn_kq_dua_lai.text = "Đua Vòng %d/4 [R]" % ch_cur if thang else "Tái đấu Vòng %d/4 [R]" % ch_cur
		_btn_kq_phu.text = "Mùa giải & Chăm bò"
	elif _kq_che_do == 2:
		_btn_kq_dua_lai.text = "Đua lại Bấm Giờ [R]"
		_btn_kq_phu.text = "Bảng Bấm Giờ [F4]"
	elif _kq_che_do == 3:
		_btn_kq_dua_lai.text = "Lôi Đài Mới [R]"
		_btn_kq_phu.text = "Bảng Lôi Đài [F4]"
	elif _kq_che_do == 4:
		_btn_kq_dua_lai.text = "Thử lại [R]"
		_btn_kq_phu.text = "4 Thử Thách [F4]"
	else:
		_btn_kq_dua_lai.text = "Đua lại [R]"
		_btn_kq_phu.text = "Xuống bò đi bộ"
	if not _che_do_2p:
		_dam_bao_hien_hud()
	if _panel_mua_giai: _panel_mua_giai.visible = false
	if _panel_che_do: _panel_che_do.visible = false
	if _panel_perk: _panel_perk.visible = false
	if _panel_help: _panel_help.visible = false
	_dat_drawer(false)
	_reset_ui_lai_inputs()
	_nha_khoa_chuot()
	_panel_ket_qua.visible = true
	_panel_ket_qua.reset_size()
	_cap_nhat_scrim()


func _khi_doi_2p(bat: bool) -> void:
	_che_do_2p = bat
	_dong_panel_dang_mo()
	_reset_ui_lai_inputs()
	_nha_khoa_chuot()
	if bat:
		if _root_ui: _root_ui.visible = false
		if _bbc_hud: _bbc_hud.visible = false
		if _btn_hien_ui: _btn_hien_ui.visible = false
	else:
		if _root_ui: _root_ui.visible = not _an_ui
		if _bbc_hud: _bbc_hud.visible = not _an_ui
		if _btn_hien_ui:
			_btn_hien_ui.visible = _an_ui or _tap_trung
			_btn_hien_ui.text = _loc_nhan_mobile("HUD đầy đủ [F6]" if (_tap_trung and not _an_ui) else "Hiện HUD [U]")
			_btn_hien_ui.reset_size()
		_cap_nhat_cham()
		_dong_bo_kich_thuoc_kinh_hud()


func _dung_bang_phim_tat() -> void:
	_panel_help = PanelContainer.new()
	_panel_help.set_anchors_preset(Control.PRESET_CENTER)
	_panel_help.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel_help.grow_vertical = Control.GROW_DIRECTION_BOTH
	if _la_mobile:
		_panel_help.custom_minimum_size = Vector2(720, 0)
	_panel_help.offset_left = -360 if _la_mobile else -286
	_panel_help.offset_right = 360 if _la_mobile else 286
	_panel_help.offset_top = -255 if _la_mobile else -230
	_panel_help.offset_bottom = 255 if _la_mobile else 230
	_panel_help.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_help.visible = false
	_root_ui.add_child(_panel_help)
	var h_mc := _gan_nen_kinh_mo(_panel_help, 8.0, 2.5, 16, 14, Color(0.050, 0.058, 0.076, 0.82), Color(0.032, 0.038, 0.050, 0.92))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6 if _la_mobile else 4)
	h_mc.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	var t := _tao_lbl("HƯỚNG DẪN CẢM ỨNG ĐA ĐIỂM · ANDROID" if _la_mobile else "PHÍM · CHUỘT · TAY CẦM ĐIỀU KHIỂN", 13 if _la_mobile else 12, COL_TEXT, _la_mobile)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	top.add_child(_tao_nut("✕", func() -> void: _panel_help.visible = false; _cap_nhat_scrim(), "ghost", 11))

	var help_host: VBoxContainer = vb
	if _la_mobile:
		var h_sc := ScrollContainer.new()
		h_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		h_sc.custom_minimum_size = Vector2(688, 430)
		vb.add_child(h_sc)
		help_host = VBoxContainer.new()
		help_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		help_host.add_theme_constant_override("separation", 6)
		h_sc.add_child(help_host)

	var lines := [
		["Cần gạt trái", "Đua bò: kéo Trái/Phải chuyển làn · Đi bộ/Dắt bò: đi 360°, đẩy hết biên tự chạy nhanh"],
		["THÚC XÀ-LUL", "Bấm đúng lúc viền sáng vàng (Nhịp Vàng) để bứt tốc Combo · Bấm lúc HÂY để xuất phát hoàn hảo"],
		["CHỌC T / CHỌC P", "Chọc riêng mông bò Trái / Phải để đẩy mũi rẽ gấp và ép làn qua cua bùn"],
		["GHÌM / NÚP GIÓ", "Giữ GHÌM để hãm cua & hồi sức · Bật NÚP GIÓ hạ trọng tâm (+32% ổn định ôm cua)"],
		["CỬ CHỈ", "Xổ nhanh biểu cảm & Hô Hây (+6% đồng bộ đôi bò) · Đi bộ: Vuốt cổ bò, Múa gậy, Lau trán"],
		["ĐI BỘ / LÊN BỪA", "Xuống bừa khám phá bản đồ tự do, thăm Chùa Miêu Tiên · Chạm LÊN BỪA để cầm lái lại"],
		["DẮT BÒ / THẢ DÂY", "Cầm dây mũi dắt đôi bò kéo bừa từ Chuồng Bò qua dốc bờ đê xuống thẳng sân đua"],
		["NHẢY / GẬY / LƯỚT", "Nhảy vượt mô đất · Vung cây xà-lul vật lý · Lướt né bùn · Cúi rón rén · Khóa CHẠY"],
		["Vuốt phải / 2 ngón", "Vuốt vùng trống bên phải xoay Camera 360° · Chụm/mở 2 ngón Zoom gần xa · Chạm GÓC đổi góc 1/3"],
		["GYRO / Thanh nhanh", "Bật GYRO để nghiêng máy lái mượt · Dưới Radar có nút nhanh Đua · Lại · Lái/AI · 5 góc Cam"],
	] if _la_mobile else [
		["G / R", "Đua 2 vòng (Vòng Hô + Thả) · Đua lại nhanh"],
		["P / E", "Tự cầm lái ↔ AI  ·  Xuống bừa đi bộ / Lên bừa"],
		["A D / W Space / S", "Rẽ làn · Thúc xà-lul (hoàn hảo khi HÂY!) · Ghìm cua"],
		["Q / X / Click trái", "Chọc bò Trái / Phải · Đi bộ: Vung gậy [Q] · Lướt né bùn [X]"],
		["Ctrl / 4–8 / J", "Cúi thấp (Đi bộ) · Hạ trọng tâm ôm cua (Đua) · 5 cử chỉ FACS [4–8] · Ẩn/hiện thanh nút [J]"],
		["Kéo chuột / Cuộn", "Xoay góc máy Lên/Xuống 360° · Zoom gần/xa · Chuột giữa căn giữa"],
		["Tab / Esc / Giữ Alt", "Tắt/Bật trỏ chuột 360° · [Esc] hiện lại trỏ · Giữ [Alt] tạm hiện bấm HUD"],
		["Shift / Space", "Chạy nhanh / Nhảy (khi đi bộ khám phá)"],
		["V / C / F", "Góc Thứ 1 ↔ Thứ 3 · 5 góc máy (Flycam) · Căn giữa"],
		["B / Q E / Space", "Thăm Chuồng Bò 3D · Đổi 5 góc · Khóa 3 pha bò"],
		["K / Space Esc", "Phát Cutscene điện ảnh · Bỏ qua Cutscene"],
		["F5 / O / F6 / U", "Sảnh Hub · Điều khiển 3 Tab (chỉnh độ nhạy/đảo Y) · Tập trung · Ẩn HUD"],
		["M / N / L / Z", "Radar Minimap · Âm thanh · Đổi nhạc lễ hội · Quay chậm 0.35x"],
		["F4 / F7 / F8 / F9", "Chế độ mở rộng (Ghost · Lôi Đài · Thử Thách) · Mùa Giải 4 vòng · 2P Bo3 · Live QA"],
		["1-3 / [ ] / T", "Sáng-Trưa-Chiều · Lùi/Tiến 15 phút · Tua giờ"],
		["F1-F3 / F10-F12", "Đồ họa · Native 1080p · CAS Nét · Chụp màn hình"],
		["Tay cầm (1P/2P)", "Stick Trái/Phải · A/RT thúc · X chọc · B/LT ghìm · Y lên/xuống · LB/RB cam · Start Hub"],
	]
	for pair in lines:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var lk := _tao_lbl(str(pair[0]), 11 if _la_mobile else 10, COL_ACCENT, _la_mobile)
		lk.custom_minimum_size = Vector2(156 if _la_mobile else 134, 0)
		var ld := _tao_lbl(str(pair[1]), 11 if _la_mobile else 10, COL_TEXT_SUB)
		ld.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if _la_mobile:
			ld.custom_minimum_size = Vector2(500, 0)
			ld.autowrap_mode = TextServer.AUTOWRAP_WORD
		row.add_child(lk)
		row.add_child(ld)
		help_host.add_child(row)


func _dung_bang_kiem_tra_qa() -> void:
	# Gắn trực tiếp vào cột trái để tự động cách đều 6–8px ngay dưới Minimap & ôm khít nội dung (0 khoảng trống thừa!)
	_panel_qa = PanelContainer.new()
	_panel_qa.custom_minimum_size = Vector2(292, 0)
	_panel_qa.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_panel_qa.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_qa.visible = false
	_vb_left.add_child(_panel_qa)
	var qa_mc := _gan_nen_kinh_mo(_panel_qa, 5.0, 2.0, 12, 10, Color(0.048, 0.056, 0.072, 0.80), Color(0.032, 0.038, 0.050, 0.90))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	qa_mc.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var t := _tao_lbl("TELEMETRY KỸ THUẬT · LIVE QA [F9]", 10, COL_ACCENT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(t)
	hdr.add_child(_tao_nut("✕", func() -> void:
		_panel_qa.visible = false
		_cap_nhat_cham()
	, "ghost", 10))

	_lbl_qa_noi_dung = _tao_lbl("Đang thu thập thông số...", 10, COL_TEXT_SUB)
	vb.add_child(_lbl_qa_noi_dung)


func _cap_nhat_vi_tri_qa() -> void:
	if _panel_qa:
		_panel_qa.reset_size()


func _cap_nhat_scrim() -> void:
	var co_glass_modal := (_panel_mua_giai != null and _panel_mua_giai.visible) \
			or (_panel_che_do != null and _panel_che_do.visible) \
			or (_panel_perk != null and _panel_perk.visible) \
			or (_panel_help != null and _panel_help.visible)
	var co_scrim := co_glass_modal or (_panel_ket_qua != null and _panel_ket_qua.visible and not _che_do_2p)
	if _modal_scrim:
		_modal_scrim.visible = co_scrim
	# Chỉ bật BackBufferCopy thứ 2 khi có modal kính mờ đang hiển thị (TẮT HOÀN TOÀN trên Mobile TBDR!)
	if _bbc_modal:
		_bbc_modal.visible = co_glass_modal and (not _la_mobile)
	_cap_nhat_chan_ui()


func _chon_tab_drawer(idx: int) -> void:
	_drawer_tab = clampi(idx, 0, _drawer_pages.size() - 1)
	for i in _drawer_pages.size():
		_drawer_pages[i].visible = (i == _drawer_tab)
		if i < _btns_drawer_tabs.size():
			_style_nut(_btns_drawer_tabs[i], "active" if i == _drawer_tab else "thuong", 11)
	if _panel_drawer:
		_panel_drawer.reset_size()
	_cap_nhat_cham()
	_dong_bo_kich_thuoc_kinh_hud()


func _dat_drawer(mo: bool) -> void:
	_drawer_open = mo
	if _panel_drawer:
		_panel_drawer.visible = mo
		if mo:
			_nha_khoa_chuot()
			_panel_drawer.reset_size()
	if _btn_drawer:
		_style_nut(_btn_drawer, "active" if mo else "ghost", 11)
	if _la_mobile and _panel_tele:
		_panel_tele.visible = not mo
	_cap_nhat_chan_ui()
	if mo:
		_cap_nhat_cham()
		_dong_bo_kich_thuoc_kinh_hud()


func _chuyen_drawer() -> void:
	_dat_drawer(not _drawer_open)


func _chuyen_minimap() -> void:
	_minimap_user_on = not _minimap_user_on
	if _panel_minimap:
		_panel_minimap.visible = _minimap_user_on and not _tap_trung
	_cap_nhat_vi_tri_qa()
	_cap_nhat_cham()


func _chuyen_thanh_hanh_dong() -> void:
	_hanh_dong_bar_on = not _hanh_dong_bar_on
	if _panel_hanh_dong:
		_panel_hanh_dong.visible = _hanh_dong_bar_on and not _tap_trung and not _che_do_2p
		if _panel_hanh_dong.visible:
			_panel_hanh_dong.reset_size()
			_dong_bo_kich_thuoc_kinh_hud()
	if _btn_cu_chi_quick:
		_style_nut(_btn_cu_chi_quick, "active" if _hanh_dong_bar_on else "thuong", 10)
	_hien_toast("Đã hiện thanh Hành Động & Cử Chỉ [J]" if _hanh_dong_bar_on else "Đã thu gọn thanh Cử Chỉ (bấm [J] để mở lại)")


func _dat_che_do_tap_trung(bat: bool) -> void:
	_tap_trung = bat
	if bat:
		_dat_drawer(false)
	if _box_compass: _box_compass.visible = not bat
	if _box_top_right: _box_top_right.visible = not bat
	if _panel_quick: _panel_quick.visible = (not bat) and (not _la_mobile)
	if _panel_hanh_dong: _panel_hanh_dong.visible = _hanh_dong_bar_on and (not bat) and (not _che_do_2p) and (not _la_mobile)
	if _keycap_bar: _keycap_bar.visible = not bat
	if _panel_minimap: _panel_minimap.visible = _minimap_user_on and not bat
	if _btn_hien_ui:
		_btn_hien_ui.visible = bat or _an_ui
		_btn_hien_ui.text = _loc_nhan_mobile("HUD đầy đủ [F6]" if (bat and not _an_ui) else "Hiện HUD [U]")
		_btn_hien_ui.reset_size()
	_cap_nhat_vi_tri_qa()
	_cap_nhat_cham()
	_hien_toast(_loc_nhan_mobile("Chế độ Tập Trung Đua [F6] — Chỉ giữ Telemetry & Truy đuổi") if bat else "Đã bật lại HUD đầy đủ")


func _dat_ui_lai(val: float) -> void:
	if san_dua == null:
		return
	var doi_ban: Node3D = san_dua.call("doi_cua_nguoi_choi")
	if not is_instance_valid(doi_ban):
		return
	if not bool(doi_ban.get("nguoi_choi_lai")):
		san_dua.call("chuyen_tu_lai")
	doi_ban.set("ui_steer", val)


func _dat_ui_thuc(bat: bool) -> void:
	if san_dua == null:
		return
	if bat and int(san_dua.get("trang_thai_dua")) == 1 and san_dua.has_method("_xu_ly_xuat_phat_hoan_hao"):
		san_dua.call("_xu_ly_xuat_phat_hoan_hao")
		return
	var doi_ban: Node3D = san_dua.call("doi_cua_nguoi_choi")
	if not is_instance_valid(doi_ban):
		return
	if bat and not bool(doi_ban.get("nguoi_choi_lai")):
		san_dua.call("chuyen_tu_lai")
	doi_ban.set("ui_thuc", bat)


func _dat_ui_ghim(bat: bool) -> void:
	if san_dua == null:
		return
	var doi_ban: Node3D = san_dua.call("doi_cua_nguoi_choi")
	if not is_instance_valid(doi_ban):
		return
	if bat and not bool(doi_ban.get("nguoi_choi_lai")):
		san_dua.call("chuyen_tu_lai")
	doi_ban.set("ui_ghim", bat)


func _khi_bam_nut_hien_ui() -> void:
	if _an_ui:
		_chuyen_an_ui()
	elif _tap_trung:
		_dat_che_do_tap_trung(false)


func _chuyen_an_ui() -> void:
	_an_ui = not _an_ui
	_root_ui.visible = not _an_ui
	if _bbc_hud:
		_bbc_hud.visible = not _an_ui
	_btn_hien_ui.visible = _an_ui or _tap_trung
	_btn_hien_ui.text = _loc_nhan_mobile("Hiện HUD [U]" if _an_ui else "HUD đầy đủ [F6]")
	_btn_hien_ui.reset_size()


func _can_chinh_phu_de_mobile() -> void:
	if not _la_mobile or _panel_phu_de == null:
		return
	var top_y := (_panel_toast.offset_top + maxf(_panel_toast.size.y, 34.0) + 8.0) if (_panel_toast != null and _panel_toast.visible) else 80.0
	_panel_phu_de.offset_top = top_y
	_panel_phu_de.offset_bottom = top_y + 42.0


func _hien_toast(msg: String) -> void:
	if _lbl_toast == null or _panel_toast == null:
		return
	var clean_msg := msg
	if _la_mobile:
		clean_msg = _loc_nhan_mobile(clean_msg.replace("[SPACE]", "THÚC").replace("[S]", "GHÌM"))
	_lbl_toast.text = clean_msg
	_panel_toast.visible = true
	_panel_toast.reset_size()
	_toast_t = 2.8
	_can_chinh_phu_de_mobile()


func _ket_noi_am_thanh() -> void:
	if _am_da_ket_noi or san_dua == null:
		return
	var am_sig: Variant = san_dua.get("am_thanh")
	if not is_instance_valid(am_sig):
		return
	_am_da_ket_noi = true
	if am_sig.has_signal("phu_de_thoai") and not am_sig.is_connected("phu_de_thoai", _hien_phu_de):
		am_sig.connect("phu_de_thoai", _hien_phu_de)
	if am_sig.has_signal("nhac_doi") and not am_sig.is_connected("nhac_doi", _khi_nhac_doi):
		am_sig.connect("nhac_doi", _khi_nhac_doi)


func _hien_phu_de(nguoi_noi: String, noi_dung: String, thoi_luong: float) -> void:
	if _panel_phu_de == null or _lbl_pd_txt == null or _dang_cutscene or _an_ui:
		return
	if _sanh_vao != null and bool(_sanh_vao.get("dang_mo")):
		return
	if _lbl_pd_spk:
		_lbl_pd_spk.text = nguoi_noi if nguoi_noi != "" else "LỄ HỘI 8 NÚI"
	_lbl_pd_txt.text = noi_dung
	_panel_phu_de.visible = true
	_panel_phu_de.modulate.a = 1.0
	_panel_phu_de.reset_size()
	_can_chinh_phu_de_mobile()
	_phu_de_t = clampf(thoi_luong, 2.0, 9.5)


func _khi_nhac_doi(_id_nhac: String, ten_nhac: String, thu_cong: bool) -> void:
	if _lbl_nhac_cur:
		_lbl_nhac_cur.text = "♪ %s (%s)" % [ten_nhac, "Khóa tay" if thu_cong else "Tự động"]


func _xoay_am_luong(loai: String) -> void:
	if san_dua == null:
		return
	var am_v: Variant = san_dua.get("am_thanh")
	if not is_instance_valid(am_v):
		return
	var key := "vol_nhac" if loai == "nhac" else ("vol_giong" if loai == "giong" else "vol_sfx")
	var cur := float(am_v.get(key))
	var nxt := 0.70 if cur > 0.85 else (0.40 if cur > 0.55 else (0.0 if cur > 0.15 else 1.0))
	var fn := "dat_am_luong_nhac" if loai == "nhac" else ("dat_am_luong_giong" if loai == "giong" else "dat_am_luong_sfx")
	if am_v.has_method(fn):
		am_v.call(fn, nxt)
	_sfx_ui("click")
	_cap_nhat_cham()


func _dong_panel_dang_mo() -> bool:
	var dong := false
	if _panel_mua_giai and _panel_mua_giai.visible:
		_panel_mua_giai.visible = false
		dong = true
	if _panel_che_do and _panel_che_do.visible:
		_panel_che_do.visible = false
		dong = true
	if _panel_perk and _panel_perk.visible:
		_panel_perk.visible = false
		dong = true
	if _panel_help and _panel_help.visible:
		_panel_help.visible = false
		dong = true
	if _panel_qa and _panel_qa.visible:
		_panel_qa.visible = false
		dong = true
	if _panel_ket_qua and _panel_ket_qua.visible:
		_panel_ket_qua.visible = false
		dong = true
	if _drawer_open:
		_dat_drawer(false)
		dong = true
	_cap_nhat_scrim()
	return dong


func _unhandled_input(e: InputEvent) -> void:
	if _dang_cutscene:
		return
	if _sanh_vao != null and bool(_sanh_vao.get("dang_mo")):
		return
	if e is InputEventJoypadButton and e.pressed:
		if _che_do_2p:
			return
		var jb: int = (e as InputEventJoypadButton).button_index
		if jb == JOY_BUTTON_START:
			if not _dong_panel_dang_mo():
				_mo_sanh_vao(-1)
			get_viewport().set_input_as_handled()
		elif jb == JOY_BUTTON_BACK:
			_dam_bao_hien_hud()
			if _tap_trung:
				_dat_che_do_tap_trung(false)
			_chuyen_drawer()
			get_viewport().set_input_as_handled()
		return
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	var kc: int = (e as InputEventKey).keycode
	# Xử lý chuẩn bảng Kết Quả trong chế độ 2 Người Chơi Split-Screen (ESC đóng bảng / R tái đấu 2P / F8 thoát 2P!)
	if _che_do_2p:
		if _panel_ket_qua != null and _panel_ket_qua.visible:
			if kc == KEY_R:
				_btn_kq_dua_lai.emit_signal("pressed")
				get_viewport().set_input_as_handled()
			elif kc == KEY_ESCAPE:
				_panel_ket_qua.visible = false
				_cap_nhat_scrim()
				get_viewport().set_input_as_handled()
			elif kc != KEY_F8 and kc != KEY_F12:
				get_viewport().set_input_as_handled()
		return
	if kc == KEY_F4:
		_chuyen_bang_che_do()
		get_viewport().set_input_as_handled()
		return
	if kc == KEY_F5:
		_mo_sanh_vao(-1)
		get_viewport().set_input_as_handled()
		return
	if kc == KEY_F7:
		_chuyen_bang_mua_giai()
		get_viewport().set_input_as_handled()
		return
	if kc == KEY_H:
		_chuyen_bang_phim_tat()
		get_viewport().set_input_as_handled()
		return
	if kc == KEY_ESCAPE:
		var mouse_locked := camera != null and bool(camera.get("khoa_chuot"))
		if mouse_locked:
			return
		if _dong_panel_dang_mo():
			get_viewport().set_input_as_handled()
			return
		if camera != null and camera.has_method("dang_o_chuong_bo") and bool(camera.call("dang_o_chuong_bo")):
			camera.call("thoat_chuong_bo")
			_hien_toast("Đã quay lại sân đua chính")
			get_viewport().set_input_as_handled()
			return
		_mo_sanh_vao(-1)
		get_viewport().set_input_as_handled()
		return

	# Khi đang mở modal trung tâm (Mùa giải / Chế độ / Phúc lợi / Phím tắt / Kết quả), chặn phím gameplay phía sau (trừ R tái đấu & F12 chụp ảnh!)
	var co_modal := (_panel_mua_giai != null and _panel_mua_giai.visible) \
			or (_panel_che_do != null and _panel_che_do.visible) \
			or (_panel_perk != null and _panel_perk.visible) \
			or (_panel_help != null and _panel_help.visible) \
			or (_panel_ket_qua != null and _panel_ket_qua.visible)
	if co_modal:
		if _panel_perk != null and _panel_perk.visible and (kc == KEY_1 or kc == KEY_2 or kc == KEY_3):
			var p_i := 0 if kc == KEY_1 else (1 if kc == KEY_2 else 2)
			if p_i < _btns_perk_choice.size() and _btns_perk_choice[p_i].visible:
				_btns_perk_choice[p_i].emit_signal("pressed")
			get_viewport().set_input_as_handled()
		elif kc == KEY_R and _panel_ket_qua != null and _panel_ket_qua.visible:
			_btn_kq_dua_lai.emit_signal("pressed")
			get_viewport().set_input_as_handled()
		elif kc != KEY_F12:
			get_viewport().set_input_as_handled()
		return

	if kc == KEY_U:
		_chuyen_an_ui()
		get_viewport().set_input_as_handled()
	elif kc == KEY_L:
		_doi_nhac_le_hoi()
		get_viewport().set_input_as_handled()
	elif kc == KEY_F6:
		_dam_bao_hien_hud()
		_dat_che_do_tap_trung(not _tap_trung)
		get_viewport().set_input_as_handled()
	elif kc == KEY_O:
		_dam_bao_hien_hud()
		if _tap_trung:
			_dat_che_do_tap_trung(false)
		_chuyen_drawer()
		get_viewport().set_input_as_handled()
	elif kc == KEY_M:
		_chuyen_minimap()
		get_viewport().set_input_as_handled()
	elif kc == KEY_J:
		_dam_bao_hien_hud()
		if _tap_trung:
			_dat_che_do_tap_trung(false)
		_chuyen_thanh_hanh_dong()
		get_viewport().set_input_as_handled()
	elif kc >= KEY_4 and kc <= KEY_8:
		# Khi đang xem AI biểu diễn (chưa bật Tự Lái), phím 4–8 vẫn kích hoạt ngay cử chỉ & Hạ trọng tâm cho nài bò của bạn!
		if san_dua and not bool(san_dua.get("dang_di_bo")):
			var doi_ai_cc: Node3D = san_dua.call("doi_cua_nguoi_choi")
			if is_instance_valid(doi_ai_cc) and not bool(doi_ai_cc.get("nguoi_choi_lai")):
				if kc == KEY_8 and doi_ai_cc.has_method("chuyen_nup_gio"):
					doi_ai_cc.call("chuyen_nup_gio")
				elif doi_ai_cc.has_method("kich_hoat_cu_chi"):
					doi_ai_cc.call("kich_hoat_cu_chi", kc - KEY_4 + 1)
				_cap_nhat_cham()
				get_viewport().set_input_as_handled()
	elif kc == KEY_F9:
		if _panel_qa:
			if not _panel_qa.visible:
				_dam_bao_hien_hud()
			_panel_qa.visible = not _panel_qa.visible
			_cap_nhat_vi_tri_qa()
			_cap_nhat_cham()
			_dong_bo_kich_thuoc_kinh_hud()
		get_viewport().set_input_as_handled()


func _cap_nhat_keycap_bar(mode_id: int) -> void:
	if _keycap_bar == null or _last_hint_mode == mode_id:
		return
	_last_hint_mode = mode_id
	match mode_id:
		4:  # Đã TẮT trỏ chuột (360° mượt)
			_keycap_bar.items = [
				["DI CHUỘT", "Xoay ↑↓ 360°"],
				["TAB / ESC", "Hiện lại trỏ"],
				["GIỮ ALT", "Tạm bấm HUD"],
				["CUỘN", "Zoom"],
				["F / GIỮA", "Căn giữa"],
			]
		1:  # Đang tự lái / đang đua
			_keycap_bar.items = [
				["A/D", "Lái làn"],
				["SPACE", "Thúc xà-lul"],
				["S", "Ghìm cua"],
				["Q/X", "Chọc T/P"],
				["CTRL/8", "Núp gió"],
				["4-7", "Cử chỉ"],
			]
		2:  # Đang đi bộ
			_keycap_bar.items = [
				["WASD", "Di chuyển"],
				["SHIFT/X", "Chạy/Lướt"],
				["CTRL/SPC", "Cúi/Nhảy"],
				["Q", "Xà-lul"],
				["4-8", "Cử chỉ"],
			]
		3:  # Đang thăm quan Chuồng Bò 3D
			_keycap_bar.items = [
				["KÉO CHUỘT", "Xoay ↑↓"],
				["Q/E", "5 góc chuồng"],
				["SPACE", "3 pha bò"],
				["TAB", "Tắt trỏ"],
				["B/ESC", "Về sân"],
			]
		_:  # Xem AI / Tự do
			_keycap_bar.items = [
				["KÉO CHUỘT", "Xoay ↑↓"],
				["TAB", "Tắt trỏ 360°"],
				["CUỘN", "Zoom"],
				["B", "Chuồng Bò"],
				["K", "Cutscene"],
			]
	_keycap_bar.tinh_rong()
	_can_chinh_keycap_bar()
	_keycap_bar.queue_redraw()


func _cap_nhat_cham() -> void:
	if _root_ui == null:
		return
	if _la_mobile and (OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS"):
		var cur_sa := DisplayServer.get_display_safe_area()
		if cur_sa != _last_safe_area:
			_ap_dung_safe_area_mobile()
	var fps := Engine.get_frames_per_second()
	_set_lbl(_lbl_fps, "%d FPS" % fps)
	_set_lbl_col(_lbl_fps, COL_TEXT_SUB if fps >= 35 else (COL_WARN if fps >= 22 else COL_DANGER))

	if anh_sang:
		_set_lbl(_lbl_gio, "%02d:%02d" % [int(anh_sang.gio), int(fmod(anh_sang.gio, 1.0) * 60.0)])

	if _btn_mua_giai_top:
		_style_nut(_btn_mua_giai_top, "active" if (_panel_mua_giai and _panel_mua_giai.visible) else "ghost", 11)
	if _btn_che_do_top:
		_style_nut(_btn_che_do_top, "active" if (_panel_che_do and _panel_che_do.visible) else "ghost", 11)

	var am_on := false
	if san_dua:
		if not _am_da_ket_noi:
			_ket_noi_am_thanh()
		var am: Variant = san_dua.get("am_thanh")
		am_on = is_instance_valid(am) and bool(am.get("bat_am"))
	_style_nut(_btn_am_quick, "active" if am_on else "thuong", 10)
	_style_nut(_btn_map_quick, "active" if (_panel_minimap and _panel_minimap.visible) else "thuong", 10)

	if not _drawer_open:
		return

	if cau_hinh:
		var m_cur := int(cau_hinh.get("muc"))
		for i in _btns_do_hoa.size():
			_style_nut(_btns_do_hoa[i], "active" if i == m_cur else "thuong", 11)
		if _btn_native_1080:
			if _la_mobile:
				var drs_on: bool = (cau_hinh.get("drs_mobile_bat") == true)
				_btn_native_1080.text = "Auto-DRS: Bật" if drs_on else "Auto-DRS: Tắt"
				_style_nut(_btn_native_1080, "active" if drs_on else "thuong", 10)
			else:
				var nat_on: bool = bool(cau_hinh.get("che_do_native_1080p"))
				_btn_native_1080.text = "Native 1080p: Bật" if nat_on else "FSR2 [F10]"
				_style_nut(_btn_native_1080, "active" if nat_on else "thuong", 10)
		if _btn_cas_sharp:
			if _la_mobile:
				var tfps := int(cau_hinh.get("target_fps_mobile"))
				_btn_cas_sharp.text = "Mục tiêu: %d FPS" % tfps
				_style_nut(_btn_cas_sharp, "active" if tfps >= 90 else "thuong", 10)
			else:
				var cas_on: bool = bool(cau_hinh.get("bat_cas"))
				_btn_cas_sharp.text = "CAS: Bật [F11]" if cas_on else "CAS: Tắt [F11]"
				_style_nut(_btn_cas_sharp, "active" if cas_on else "thuong", 10)
	if anh_sang:
		var b_cur := int(anh_sang.buoi)
		for i in _btns_buoi.size():
			_style_nut(_btns_buoi[i], "active" if i == b_cur else "thuong", 10)
		_style_nut(_btn_tua, "active" if bool(anh_sang.get("_tua")) else "thuong", 10)
	if san_dua and san_dua.get("do_kho_ai") != null:
		var dk := int(san_dua.get("do_kho_ai"))
		for i in _btns_do_kho.size():
			_style_nut(_btns_do_kho[i], "active" if i == dk else "thuong", 11)
		var ms_cur := int(san_dua.get("mat_san_idx"))
		for i in _btns_mat_san.size():
			_style_nut(_btns_mat_san[i], "active" if i == ms_cur else "thuong", 10)
		var tc_cur := int(san_dua.get("ai_tinh_cach_tu_chon"))
		for i in _btns_ai_tc.size():
			_style_nut(_btns_ai_tc[i], "active" if i == tc_cur else "thuong", 9)
		var v_sau: bool = bool(san_dua.get("vai_doi_sau"))
		_btn_vai.text = "Vai: Đôi Sau (Đuổi chạm bừa)" if v_sau else "Vai: Đôi Trước (Dẫn về đích)"
		_style_nut(_btn_slowmo, "active" if bool(san_dua.get("quay_cham")) else "thuong", 11)
		_style_nut(_btn_am_thanh, "active" if am_on else "thuong", 10)
		var am_d: Variant = san_dua.get("am_thanh")
		if is_instance_valid(am_d):
			if _lbl_nhac_cur:
				var tn := str(am_d.get("ten_nhac_hien_tai"))
				var tc := bool(am_d.get("khoa_nhac_thu_cong"))
				if tn != "":
					_lbl_nhac_cur.text = "♪ %s (%s)" % [tn, "Khóa tay" if tc else "Tự động"]
			if _btn_giong_noi:
				var gv := bool(am_d.get("bat_giong_noi"))
				_btn_giong_noi.text = "Giọng: Bật" if gv else "Giọng: Tắt"
				_style_nut(_btn_giong_noi, "active" if gv else "thuong", 10)
			if _btn_phu_de:
				var pd := bool(am_d.get("bat_phu_de"))
				_btn_phu_de.text = "Phụ đề: Bật" if pd else "Phụ đề: Tắt"
				_style_nut(_btn_phu_de, "active" if pd else "thuong", 10)
			if _btn_vol_nhac:
				var vn := int(round(float(am_d.get("vol_nhac")) * 100.0))
				_btn_vol_nhac.text = "Nhạc %d%%" % vn
				_style_nut(_btn_vol_nhac, "active" if vn > 0 else "thuong", 10)
			if _btn_vol_giong:
				var vg := int(round(float(am_d.get("vol_giong")) * 100.0))
				_btn_vol_giong.text = "Giọng %d%%" % vg
				_style_nut(_btn_vol_giong, "active" if vg > 0 else "thuong", 10)
			if _btn_vol_sfx:
				var vs := int(round(float(am_d.get("vol_sfx")) * 100.0))
				_btn_vol_sfx.text = "SFX %d%%" % vs
				_style_nut(_btn_vol_sfx, "active" if vs > 0 else "thuong", 10)
		var di_bo: bool = bool(san_dua.get("dang_di_bo"))
		var doi_ban: Node3D = san_dua.call("doi_cua_nguoi_choi") if san_dua.has_method("doi_cua_nguoi_choi") else null
		var tu_lai: bool = is_instance_valid(doi_ban) and bool(doi_ban.get("nguoi_choi_lai"))
		_btn_drawer_lai.text = _loc_nhan_mobile("Bật AI [P]" if tu_lai else "Tự cầm lái [P]")
		_style_nut(_btn_drawer_lai, "active" if tu_lai else "thuong", 11)
		_btn_drawer_di_bo.text = _loc_nhan_mobile("Lên bừa [E]" if di_bo else "Xuống đi bộ [E]")
		_style_nut(_btn_drawer_di_bo, "active" if di_bo else "thuong", 11)
		if _btn_cutscene_auto:
			var cs_on: bool = bool(san_dua.get("bat_cutscene"))
			_btn_cutscene_auto.text = "Tự Cutscene: Bật" if cs_on else "Tự Cutscene: Tắt"
			_style_nut(_btn_cutscene_auto, "active" if cs_on else "thuong", 11)
	if camera:
		var cd_cam := int(camera.get("che_do"))
		_style_nut(_btn_cam_1, "active" if (cd_cam == 3 or cd_cam == 4) else "thuong", 11)
		_style_nut(_btn_cam_3, "active" if (cd_cam == 1 or cd_cam == 2) else "thuong", 11)
		if _btn_chuong_bo:
			_style_nut(_btn_chuong_bo, "active" if cd_cam == 5 else "thuong", 10)
		var kc_on: bool = bool(camera.get("khoa_chuot"))
		_btn_khoa_chuot.text = _loc_nhan_mobile("Hiện trỏ [Tab]" if kc_on else "Ẩn trỏ [Tab]")
		_style_nut(_btn_khoa_chuot, "active" if kc_on else "thuong", 11)
		if _lbl_sens_val:
			_set_lbl(_lbl_sens_val, "%d%%" % int(round(float(camera.get("do_nhay_chuot")) / 0.0030 * 100.0)))
		if _lbl_pitch_val:
			_set_lbl(_lbl_pitch_val, "%d%%" % int(round(float(camera.get("ty_le_doc_y")) * 100.0)))
		if _btn_invert_y:
			var inv_y: bool = bool(camera.get("dao_truc_y"))
			_btn_invert_y.text = "Đảo Y: Bật" if inv_y else "Đảo Y: Tắt"
			_style_nut(_btn_invert_y, "active" if inv_y else "thuong", 10)
		if _btn_smooth_m:
			var sm_m: bool = bool(camera.get("muot_chuot"))
			_btn_smooth_m.text = "Mượt: Bật" if sm_m else "Mượt: Raw"
			_style_nut(_btn_smooth_m, "active" if sm_m else "thuong", 10)
		if _btn_auto_center:
			var ac_m: bool = bool(camera.get("tu_can_giua"))
			_btn_auto_center.text = "Tự giữa: Bật" if ac_m else "Tự giữa: Tắt"
			_style_nut(_btn_auto_center, "active" if ac_m else "thuong", 10)
		var goc_cur := int(camera.get("_goc")) if cd_cam == 0 else -1
		for i in _btns_goc_cam.size():
			_style_nut(_btns_goc_cam[i], "active" if i == goc_cur else "thuong", 10)
	_style_nut(_btn_minimap, "active" if (_panel_minimap and _panel_minimap.visible) else "thuong", 10)
	_style_nut(_btn_qa, "active" if (_panel_qa and _panel_qa.visible) else "thuong", 10)
	if _btn_may_khoi and cau_hinh:
		var mk_on: bool = (cau_hinh.get("bat_may_khoi") == true)
		_style_nut(_btn_may_khoi, "active" if mk_on else "thuong", 10)
	_style_nut(_btn_touch_pad, "active" if _touch_pad_on else "thuong", 11)
	_style_nut(_btn_hud_full, "active" if not _tap_trung else "thuong", 11)
	_style_nut(_btn_hud_focus, "active" if _tap_trung else "thuong", 11)


func _process(dt: float) -> void:
	var real_dt := dt / maxf(Engine.time_scale, 0.05)
	if _toast_t > 0.0:
		_toast_t -= real_dt
		if _toast_t <= 0.0 and _panel_toast:
			_panel_toast.visible = false
			_can_chinh_phu_de_mobile()
	if _phu_de_t > 0.0:
		_phu_de_t -= real_dt
		if _panel_phu_de:
			if _phu_de_t <= 0.0 or _dang_cutscene or _an_ui:
				_panel_phu_de.visible = false
				_phu_de_t = 0.0
			elif _phu_de_t < 0.45:
				_panel_phu_de.modulate.a = clampf(_phu_de_t / 0.45, 0.0, 1.0)

	if _an_ui or _che_do_2p or _dang_cutscene or _root_ui == null:
		return
	if _sanh_vao != null and bool(_sanh_vao.get("dang_mo")):
		return

	_t_slow += real_dt
	if _t_slow >= 0.20:
		_t_slow = 0.0
		_dong_bo_kich_thuoc_kinh_hud()
		_cap_nhat_cham()

	_t_fast += real_dt
	if _t_fast < (0.066 if _la_mobile else 0.032):
		return
	var dt_sample := _t_fast
	_t_fast = 0.0

	var di_bo: bool = san_dua != null and san_dua.dang_di_bo
	var doi_ban: Node3D = san_dua.doi_cua_nguoi_choi() if san_dua != null else null
	var doi_ai: Node3D = san_dua.doi_cua_ai() if san_dua != null else null
	var doi_s: Node3D = san_dua.doi_sau if san_dua != null else null
	var doi_t: Node3D = san_dua.doi_truoc if san_dua != null else null
	var tt_dua: int = int(san_dua.trang_thai_dua) if san_dua != null else 0
	var vai_sau: bool = san_dua != null and san_dua.vai_doi_sau
	var nv_ref: Node3D = san_dua.nguoi_choi if san_dua != null else null

	if _panel_quick and _panel_quick.visible:
		var hover_q := _panel_quick.get_global_rect().has_point(get_viewport().get_mouse_position())
		var target_a := 0.42 if ((tt_dua == 1 or tt_dua == 2) and not hover_q) else 1.0
		if absf(_panel_quick.modulate.a - target_a) > 0.005:
			_panel_quick.modulate.a = lerpf(_panel_quick.modulate.a, target_a, 0.25)

	# 1) La bàn & Radar Minimap (cache mốc thế giới tĩnh 1 lần + tái dùng 4 Dictionary pool -> 0 cấp phát ở 30 Hz!)
	if camera and camera.is_inside_tree():
		var cf := -camera.global_basis.z
		if not _tap_trung:
			var yaw := atan2(cf.x, -cf.z)
			_la_ban.yaw_cam = yaw
			var origin_p := camera.global_position
			if di_bo and is_instance_valid(nv_ref):
				origin_p = nv_ref.global_position
			var ox_p: Vector3 = (doi_ban.vi_tri_bua() as Vector3) if is_instance_valid(doi_ban) else (san_dua.global_position if san_dua else Vector3.ZERO)
			var lb_dirty: bool = absf(yaw - _last_yaw) > 0.0015 or origin_p.distance_squared_to(_last_lb_origin) > 0.01 or ox_p.distance_squared_to(_last_lb_ox) > 0.01
			if lb_dirty and san_dua and san_dua.is_inside_tree():
				if not _moc_static_ready:
					_moc_static_w[0] = san_dua.to_global(Vector3(-86.0, 0.0, -68.0))
					_moc_static_w[1] = san_dua.to_global(Vector3(0.0, 0.0, -34.0))
					_moc_static_w[2] = san_dua.to_global(Vector3(-118.0, 0.0, -48.0))
					_moc_static_w[3] = san_dua.to_global(Vector3(82.0, 0.0, 46.0))
					_moc_static_ready = true
				_moc_active.clear()
				var d0: Vector3 = ox_p - origin_p
				var l0 := sqrt(d0.x * d0.x + d0.z * d0.z)
				if l0 > 4.5:
					var m0 := _moc_pool[0]
					m0["goc"] = atan2(d0.x, -d0.z); m0["dist"] = l0
					_moc_active.append(m0)
				for mi in 4:
					var dp := _moc_static_w[mi] - origin_p
					var d2 := sqrt(dp.x * dp.x + dp.z * dp.z)
					if d2 > 4.5:
						var md := _moc_pool[mi + 1]
						md["goc"] = atan2(dp.x, -dp.z); md["dist"] = d2
						_moc_active.append(md)
				_la_ban.diem_moc = _moc_active
				_last_yaw = yaw
				_last_lb_origin = origin_p
				_last_lb_ox = ox_p
				_la_ban.queue_redraw()

		if _panel_minimap.visible and san_dua and san_dua.is_inside_tree():
			var san_binv := san_dua.global_transform.basis.inverse()
			if is_instance_valid(doi_t):
				var lt: Vector3 = san_dua.to_local(doi_t.vi_tri_bua())
				_minimap.bo_truoc_uv = Vector2(lt.x, lt.z)
				var ft: Vector3 = san_binv * doi_t.huong_chay()
				_minimap.bo_truoc_dir = Vector2(ft.x, ft.z)
			if is_instance_valid(doi_s):
				var ls: Vector3 = san_dua.to_local(doi_s.vi_tri_bua())
				_minimap.bo_sau_uv = Vector2(ls.x, ls.z)
				var fs: Vector3 = san_binv * doi_s.huong_chay()
				_minimap.bo_sau_dir = Vector2(fs.x, fs.z)
			if di_bo and is_instance_valid(nv_ref):
				var lnv := san_dua.to_local(nv_ref.global_position)
				_minimap.nguoi_uv = Vector2(lnv.x, lnv.z)
			var cf_loc := san_binv * cf
			_minimap.cam_dir_uv = Vector2(cf_loc.x, cf_loc.z)
			_minimap.dang_di_bo = di_bo
			_minimap.vai_doi_sau = vai_sau
			_minimap.queue_redraw()

		var la_fp := camera.has_method("dang_o_thu_1") and bool(camera.call("dang_o_thu_1"))
		var cd_c := int(camera.get("che_do"))
		var cam_t := "Góc 1 [V]" if la_fp else ("Cam AI [V]" if cd_c == 0 else "Góc 3 [V]")
		if _btn_cam_quick.text != cam_t:
			_btn_cam_quick.text = cam_t
			_btn_cam_quick.tooltip_text = "Đang ở Góc 1 · Bấm [V] sang Góc 3" if la_fp else "Đang ở Góc 3 · Bấm [V] sang Góc 1"
			_style_nut(_btn_cam_quick, "active" if la_fp else "thuong", 11)

	# 2) Đếm ngược & Callout kỹ năng (ẩn sạch trong chế độ tham quan Chuồng Bò 3D!)
	var dang_cb_cam := camera != null and camera.has_method("dang_o_chuong_bo") and bool(camera.call("dang_o_chuong_bo"))
	if tt_dua == 1 and not dang_cb_cam:
		var dn := float(san_dua.get("dem_nguoc_t"))
		_lbl_dem_nguoc.visible = true
		if dn > 0.35:
			_set_lbl(_lbl_dem_nguoc, "%d" % maxi(1, int(ceilf(dn))))
			_set_lbl_col(_lbl_dem_nguoc, COL_TEXT)
		else:
			_set_lbl(_lbl_dem_nguoc, "HÂY!")
			_set_lbl_col(_lbl_dem_nguoc, COL_ACCENT)
	else:
		_lbl_dem_nguoc.visible = false
	if _panel_status_left:
		var show_st := (not _tap_trung) and (not _che_do_2p) and (not dang_cb_cam)
		if _panel_status_left.visible != show_st:
			_panel_status_left.visible = show_st
	if _panel_tele:
		var show_tl := (not _tap_trung) and (not _che_do_2p) and (not dang_cb_cam) and (not (_la_mobile and _drawer_open))
		if _panel_tele.visible != show_tl:
			_panel_tele.visible = show_tl

	if not di_bo and is_instance_valid(doi_ban) and bool(doi_ban.get("nguoi_choi_lai")):
		if float(doi_ban.get("truot_bua_t")) > 0.0:
			_panel_callout.visible = true
			_set_lbl(_lbl_ky_nang, "⚠ TRƯỢT BỪA · GHÌM [S] GIỮ THĂNG BẰNG!")
			_set_lbl_col(_lbl_ky_nang, COL_DANGER)
		elif float(doi_ban.get("pham_quy_t")) > 0.0:
			_panel_callout.visible = true
			_set_lbl(_lbl_ky_nang, "⚑ VÒNG HÔ · GIỮ ĐỘI HÌNH CHỜ VÒNG THẢ!")
			_set_lbl_col(_lbl_ky_nang, COL_WARN)
		elif float(doi_ban.get("thuc_chuan_vua_roi")) > 0.18:
			_panel_callout.visible = true
			var cb_n := maxi(int(doi_ban.get("combo_nhip")), 1)
			_set_lbl(_lbl_ky_nang, "★ THÚC CHUẨN ×%d · BỨT TỐC!" % cb_n)
			_set_lbl_col(_lbl_ky_nang, COL_ACCENT)
		elif float(doi_ban.get("lech_nhip_t")) > 0.08:
			_panel_callout.visible = true
			_set_lbl(_lbl_ky_nang, "LỆCH NHỊP · ĐỢI VÙNG VÀNG XÀ-LUL!")
			_set_lbl_col(_lbl_ky_nang, COL_WARN)
		elif float(doi_ban.get("can_bang")) < 0.38:
			_panel_callout.visible = true
			_set_lbl(_lbl_ky_nang, "MẤT THĂNG BẰNG · GHÌM CUA [S]")
			_set_lbl_col(_lbl_ky_nang, COL_DANGER)
		else:
			_panel_callout.visible = false
	else:
		_panel_callout.visible = false

	# 3) Đồng bộ Đi Bộ vs Đua Bò vs Thăm Chuồng Bò + Tâm ngắm & Keycap ngữ cảnh (tự ẩn ở màn nhỏ <1380px để không đè thanh dưới trái)
	var tu_lai := is_instance_valid(doi_ban) and bool(doi_ban.get("nguoi_choi_lai"))
	var khoa_that := camera != null and (bool(camera.call("dang_khoa_chuot_that")) if camera.has_method("dang_khoa_chuot_that") else bool(camera.get("khoa_chuot")))
	if _crosshair and _crosshair.visible and camera != null and camera.has_method("goc_ngang_doc_deg"):
		var pd: float = float(camera.call("goc_ngang_doc_deg"))
		if absf(pd - _last_pitch_draw) > 0.6:
			_last_pitch_draw = pd
			_crosshair.pitch_deg = pd
			_crosshair.queue_redraw()
	_cap_nhat_keycap_bar(4 if khoa_that else (3 if dang_cb_cam else (2 if di_bo else (1 if (tu_lai or tt_dua == 2) else 0))))
	_can_chinh_keycap_bar()
	if _panel_hanh_dong:
		var show_hd := _hanh_dong_bar_on and (not _tap_trung) and (not _che_do_2p) and (not dang_cb_cam) and (not _la_mobile)
		if _panel_hanh_dong.visible != show_hd:
			_panel_hanh_dong.visible = show_hd
		var mode_hd_i := 1 if di_bo else 0
		if _hd_last_di_bo != mode_hd_i:
			_hd_last_di_bo = mode_hd_i
			if _hb_hd_di_bo: _hb_hd_di_bo.visible = di_bo
			if _hb_hd_dua_bo: _hb_hd_dua_bo.visible = not di_bo
			_panel_hanh_dong.reset_size()
			_dong_bo_kich_thuoc_kinh_hud()
		if _btn_cu_chi_quick:
			_style_nut(_btn_cu_chi_quick, "active" if _hanh_dong_bar_on else "thuong", 10)
		if show_hd:
			if di_bo:
				var nv_hd: Node3D = san_dua.get("nguoi_choi")
				var w_cui := is_instance_valid(nv_hd) and bool(nv_hd.get("dang_cui"))
				var w_luot := is_instance_valid(nv_hd) and bool(nv_hd.get("dang_luot"))
				var w_cc := int(nv_hd.get("cu_chi_hien_tai")) if is_instance_valid(nv_hd) else 0
				if _btn_hd_cui: _style_nut(_btn_hd_cui, "active" if w_cui else "thuong", 10)
				if _btn_hd_luot: _style_nut(_btn_hd_luot, "active" if w_luot else "thuong", 10)
				for wi in _btns_hd_walk_cc.size():
					_style_nut(_btns_hd_walk_cc[wi], "active" if (w_cc == wi + 1) else "thuong", 10)
			else:
				var r_cc := int(doi_ban.get("cu_chi_hien_tai")) if is_instance_valid(doi_ban) else 0
				var r_ng := is_instance_valid(doi_ban) and bool(doi_ban.get("dang_nup_gio"))
				for ri in _btns_hd_race_cc.size():
					_style_nut(_btns_hd_race_cc[ri], "active" if (r_cc == ri + 1) else "thuong", 10)
				if _btn_hd_nup_gio: _style_nut(_btn_hd_nup_gio, "active" if r_ng else "thuong", 10)

	if _tele.dang_di_bo != di_bo:
		_tele.dang_di_bo = di_bo
		_cap_nhat_hien_thi_touch_pad()

	if di_bo:
		var nv: Node3D = san_dua.get("nguoi_choi")
		var khu: String = str(nv.call("ten_khu_vuc")) if (is_instance_valid(nv) and nv.has_method("ten_khu_vuc")) else "Sân Lễ Hội"
		var tag_cam := "FP" if (camera and camera.has_method("dang_o_thu_1") and bool(camera.call("dang_o_thu_1"))) else "TP"
		_set_lbl(_lbl_khu_vuc, "%s · Đi bộ (%s)" % [khu, tag_cam])
		_set_lbl(_lbl_che_do, "ĐI BỘ KHÁM PHÁ")
		_set_lbl_col(_lbl_che_do, COL_TEXT)
		_set_lbl(_lbl_vong_pill, tag_cam)
		_set_lbl_col(_lbl_vong_pill, COL_TEXT_SUB)

		var dang_dat_p := san_dua.has_method("dang_dat_bo_ra_san") and bool(san_dua.call("dang_dat_bo_ra_san"))
		var vao_san_p := san_dua.has_method("bo_chuong_da_vao_san") and bool(san_dua.call("bo_chuong_da_vao_san"))
		var kc_bo := float(san_dua.call("khoang_cach_toi_bo"))
		_pursuit.custom_mode = false
		_pursuit.dang_di_bo = true
		_pursuit.dang_dua = false
		if dang_dat_p:
			var cb_p: Node3D = san_dua.call("lay_chuong_bo") if san_dua.has_method("lay_chuong_bo") else null
			var kc_s := float(cb_p.call("khoang_cach_toi_san_dua")) if (is_instance_valid(cb_p) and cb_p.has_method("khoang_cach_toi_san_dua")) else 0.0
			_pursuit.walk_label = "LÒNG SÂN BÙN" if vao_san_p else "CÁCH LÒNG SÂN BÙN"
			_pursuit.walk_done = vao_san_p
			_pursuit.walk_max_m = 24.0
			_pursuit.gap_m = kc_s
		else:
			_pursuit.walk_label = "CÁCH ĐÔI BÒ"
			_pursuit.walk_done = false
			_pursuit.walk_max_m = 60.0
			_pursuit.gap_m = kc_bo
		_pursuit.pacenote_txt = ""
		_pursuit.custom_minimum_size.y = 24.0
		_pursuit.queue_redraw()
		_prev_gap = -1.0

		if _btn_lai.text != "Lái [P]":
			_btn_lai.text = "Lái [P]"
		_style_nut(_btn_lai, "thuong", 11)
		if _btn_len_xuong.text != "Lên bừa [E]":
			_btn_len_xuong.text = "Lên bừa [E]"
		_style_nut(_btn_len_xuong, "active", 11)

		if is_instance_valid(nv):
			_tele.kmh = float(nv.get("toc_do_ngang")) * 3.6
			_tele.walk_stamina = float(nv.get("the_luc"))
			_tele.walk_mud = float(nv.get("do_bun"))
			_tele.walk_muddy = bool(nv.get("dang_loi_bun"))
			_tele.walk_sprint = bool(nv.get("ui_chay")) or bool(nv.get("dang_chay_nhanh"))
			_tele.queue_redraw()
			if _touch_pad_on:
				_style_nut(_btn_chay_nhanh, "active" if _tele.walk_sprint else "thuong", 10)

		var dang_dat := san_dua.has_method("dang_dat_bo_ra_san") and bool(san_dua.call("dang_dat_bo_ra_san"))
		var vao_san_dat := san_dua.has_method("bo_chuong_da_vao_san") and bool(san_dua.call("bo_chuong_da_vao_san"))
		var gan_dat_cb := san_dua.has_method("co_the_dat_bo_chuong") and bool(san_dua.call("co_the_dat_bo_chuong"))
		var gan_bo := bool(san_dua.call("co_the_len_bua"))

		if dang_dat:
			var cb_n: Node3D = san_dua.call("lay_chuong_bo") if san_dua.has_method("lay_chuong_bo") else null
			var kc_san := float(cb_n.call("khoang_cach_toi_san_dua")) if (is_instance_valid(cb_n) and cb_n.has_method("khoang_cach_toi_san_dua")) else 0.0
			_set_lbl(_lbl_che_do, "ĐÃ VÀO SÂN · SẴN SÀNG LÊN BỪA!" if vao_san_dat else "ĐANG DẮT ĐÔI BÒ RA SÂN")
			_set_lbl_col(_lbl_che_do, COL_ACCENT)
			_btn_tuong_tac.visible = true
			if vao_san_dat:
				var tt_txt := "Chạm LÊN BỪA cầm lái ngay!  ·  THẢ DÂY" if _la_mobile else "[E] Lên bừa cầm lái ngay!  ·  [F] Thả dây"
				if _btn_tuong_tac.text != tt_txt:
					_btn_tuong_tac.text = tt_txt
				_style_nut(_btn_tuong_tac, "chinh", 12)
			else:
				var tt_txt := ("Đang dắt bò  ·  Dẫn qua cổng xuống sân (còn %.0fm)" if _la_mobile else "[F] Thả dây  ·  Dẫn qua cổng xuống sân (còn %.0fm)") % kc_san
				if _btn_tuong_tac.text != tt_txt:
					_btn_tuong_tac.text = tt_txt
				_style_nut(_btn_tuong_tac, "active", 12)
		elif gan_dat_cb:
			_btn_tuong_tac.visible = true
			if vao_san_dat:
				var tt_txt := "Chạm LÊN BỪA cầm lái  ·  DẮT BÒ" if _la_mobile else "[E] Lên bừa cầm lái  ·  [F] Dắt tiếp đôi bò"
				if _btn_tuong_tac.text != tt_txt:
					_btn_tuong_tac.text = tt_txt
				_style_nut(_btn_tuong_tac, "chinh", 12)
			else:
				var tt_txt := "Chạm DẮT BÒ để dẫn đôi bò ra sân đua" if _la_mobile else "[F] Dắt đôi bò ra sân đua"
				if _btn_tuong_tac.text != tt_txt:
					_btn_tuong_tac.text = tt_txt
				_style_nut(_btn_tuong_tac, "chinh", 12)
		else:
			_btn_tuong_tac.visible = gan_bo
			if gan_bo:
				var tt_txt := ("Chạm LÊN BỪA cầm cương  (%.1fm)" if _la_mobile else "[E] Lên bừa cầm cương  (%.1fm)") % kc_bo
				if _btn_tuong_tac.text != tt_txt:
					_btn_tuong_tac.text = tt_txt
				_style_nut(_btn_tuong_tac, "chinh", 12)
	else:
		if dang_cb_cam:
			# Trên Mobile nút "Dắt bò ra sân" nằm nổi bật ngay trên thanh _box_chuong_bo -> ẩn nút đáy giữa tránh đè trên màn 16:9!
			_btn_tuong_tac.visible = not _la_mobile
			if not _la_mobile:
				var tt_txt := "[F] Xuống Chuồng Bò dắt đôi bò ra sân!"
				if _btn_tuong_tac.text != tt_txt:
					_btn_tuong_tac.text = tt_txt
				_style_nut(_btn_tuong_tac, "chinh", 12)
		elif tt_dua == 0 and bool(san_dua.get("vua_dat_bo_len_bua")):
			_btn_tuong_tac.visible = true
			var tt_txt := "★ Chạm KHAI CUỘC ĐUA 2 VÒNG NGAY!" if _la_mobile else "★ [G] Khai cuộc Đua 2 Vòng ngay với đôi bò vừa dắt!"
			if _btn_tuong_tac.text != tt_txt:
				_btn_tuong_tac.text = tt_txt
			_style_nut(_btn_tuong_tac, "chinh", 12)
		else:
			_btn_tuong_tac.visible = false
		if tt_dua == 2:
			var cd_cur := int(san_dua.get("che_do_choi"))
			var vong := int(san_dua.call("vong_hien_tai"))
			var t_dua := float(san_dua.get("thoi_gian_dua"))
			var ms_short: String = ["Chuẩn", "Bùn Đặc", "Mưa Sâu"][clampi(int(san_dua.get("mat_san_idx")), 0, 2)]
			if cd_cur == 2:
				_set_lbl(_lbl_khu_vuc, "BẤM GIỜ V%d/2 (%s)  ·  %.2fs" % [vong, ms_short, t_dua])
				_set_lbl_col(_lbl_khu_vuc, COL_ACCENT)
				_set_lbl(_lbl_che_do, "BẤM GIỜ · %s" % ("VS GHOST" if bool(san_dua.get("tt_co_ghost_dang_chay")) else "LẬP KỶ LỤC"))
				_set_lbl_col(_lbl_che_do, COL_ACCENT)
				_set_lbl(_lbl_vong_pill, "V%d/2 · %.2fs" % [vong, t_dua])
				_set_lbl_col(_lbl_vong_pill, COL_TEXT)
			elif cd_cur == 4:
				_set_lbl(_lbl_khu_vuc, "THỬ THÁCH KỸ NĂNG · %.1fs" % t_dua)
				_set_lbl_col(_lbl_khu_vuc, COL_ACCENT)
				_set_lbl(_lbl_che_do, "THỬ THÁCH #%d" % (int(san_dua.get("thu_thach_idx")) + 1))
				_set_lbl_col(_lbl_che_do, COL_ACCENT)
				_set_lbl(_lbl_vong_pill, ms_short)
				_set_lbl_col(_lbl_vong_pill, COL_TEXT_SUB)
			else:
				var ten_v := "VÒNG 1/2 · VÒNG HÔ" if vong == 1 else "VÒNG 2/2 · VÒNG THẢ"
				_set_lbl(_lbl_khu_vuc, "%s (%s)  ·  %.1fs" % [ten_v, ms_short, t_dua])
				_set_lbl_col(_lbl_khu_vuc, COL_ACCENT if vong == 2 else COL_TEXT)
				var mode_tag := "LÔI ĐÀI" if cd_cur == 3 else ("MÙA GIẢI" if cd_cur == 1 else "ĐANG ĐUA")
				_set_lbl(_lbl_che_do, "%s · %s" % [mode_tag, "ĐÔI SAU" if vai_sau else "ĐÔI TRƯỚC"])
				_set_lbl_col(_lbl_che_do, COL_ACCENT)
				_set_lbl(_lbl_vong_pill, "V%d/2 · %.1fs" % [vong, t_dua])
				_set_lbl_col(_lbl_vong_pill, COL_TEXT)
		else:
			if dang_cb_cam and camera != null:
				_set_lbl(_lbl_khu_vuc, "Chuồng Bò 8 Núi · %s (%s)" % [str(camera.call("ten_goc_chuong")), str(camera.call("ten_pha_chuong"))])
				_set_lbl_col(_lbl_khu_vuc, COL_ACCENT)
			else:
				_set_lbl(_lbl_khu_vuc, "Thung Lũng Sương Tiên · 8 Núi, Tỉnh Mèo")
				_set_lbl_col(_lbl_khu_vuc, Color(0.92, 0.92, 0.90, 0.90))
			_set_lbl(_lbl_che_do, "TỰ CẦM LÁI" if tu_lai else "AI BIỂU DIỄN")
			_set_lbl_col(_lbl_che_do, COL_ACCENT if tu_lai else COL_TEXT_SUB)
			_set_lbl(_lbl_vong_pill, "ĐÔI SAU" if vai_sau else "ĐÔI TRƯỚC")
			_set_lbl_col(_lbl_vong_pill, COL_TEXT_MUTE)

		var lai_t := "Bật AI [P]" if tu_lai else "Lái [P]"
		if _btn_lai.text != lai_t:
			_btn_lai.text = lai_t
		_style_nut(_btn_lai, "active" if tu_lai else "thuong", 11)
		if _btn_len_xuong.text != "Đi bộ [E]":
			_btn_len_xuong.text = "Đi bộ [E]"
		_style_nut(_btn_len_xuong, "thuong", 11)

		if is_instance_valid(doi_ban) and is_instance_valid(doi_t) and is_instance_valid(doi_s):
			var gap: float = doi_s.vi_tri_bua().distance_to(doi_t.vi_tri_bua())
			if _prev_gap >= 0.0 and dt_sample > 0.005:
				var raw_dv := clampf((gap - _prev_gap) / dt_sample, -12.0, 12.0)
				_closing_mps_smooth = lerpf(_closing_mps_smooth, raw_dv, 1.0 - exp(-dt_sample * 4.5))
			else:
				_closing_mps_smooth = 0.0
			_prev_gap = gap

			var pn := _tinh_pacenote(doi_ban)
			var cd_now := int(san_dua.get("che_do_choi"))
			_pursuit.dang_di_bo = false
			_pursuit.dang_dua = (tt_dua == 2)
			_pursuit.vai_doi_sau = vai_sau
			_pursuit.gap_m = gap
			_pursuit.closing_mps = _closing_mps_smooth
			_pursuit.pacenote_txt = str(pn[0])
			_pursuit.pacenote_warn = bool(pn[1])
			_pursuit.pacenote_good = bool(pn[2])
			if tt_dua == 2 and (cd_now == 2 or cd_now == 4):
				_pursuit.custom_mode = true
				if cd_now == 2:
					var dich_tt := maxf(float(doi_ban.get("chu_vi")) * 2.0, 1.0)
					_pursuit.p_prog = clampf(float(doi_ban.get("quang_duong_tich_luy")) / dich_tt, 0.0, 1.0)
					var dt_g := float(san_dua.get("tt_delta_hien_tai"))
					var co_g := bool(san_dua.get("tt_co_ghost_dang_chay"))
					_pursuit.custom_top = "BẤM GIỜ  %.2fs" % float(san_dua.get("thoi_gian_dua"))
					_pursuit.custom_right = ("%+.2fs" % dt_g) if co_g else "GHOST MỚI"
					_pursuit.custom_right_good = co_g and dt_g <= 0.0
					_pursuit.custom_right_warn = co_g and dt_g > 0.0
					var s1_g := float(san_dua.get("tt_s1_ghi"))
					_pursuit.custom_sub = ("Sector 1: %.2fs" % s1_g) if s1_g > 0.1 else "Vòng 1 · Giữ nhịp vàng tối ưu!"
				else:
					var th_i_hud := int(san_dua.get("thu_thach_idx"))
					match th_i_hud:
						0: _pursuit.p_prog = clampf(float(doi_ban.get("quang_duong_tich_luy")) / 100.0, 0.0, 1.0)
						1: _pursuit.p_prog = clampf(float(doi_ban.get("combo_toi_da")) / 7.0, 0.0, 1.0)
						2: _pursuit.p_prog = clampf(float(doi_ban.get("quang_duong_tich_luy")) / maxf(float(doi_ban.get("chu_vi")), 1.0), 0.0, 1.0)
						3: _pursuit.p_prog = clampf(1.0 - gap / 15.5, 0.0, 1.0)
					_pursuit.custom_top = "THỬ THÁCH #%d" % (th_i_hud + 1)
					_pursuit.custom_right = "%.1fs" % float(san_dua.get("thoi_gian_dua"))
					_pursuit.custom_right_good = false
					_pursuit.custom_right_warn = false
					_pursuit.custom_sub = str(san_dua.call("tom_tat_thu_thach"))
				_pursuit.custom_minimum_size.y = 48.0
			else:
				_pursuit.custom_mode = false
				if tt_dua == 2:
					var dich := maxf(float(doi_ban.get("chu_vi")) * 2.0, 1.0)
					_pursuit.p_prog = clampf(float(doi_ban.get("quang_duong_tich_luy")) / dich, 0.0, 1.0)
					_pursuit.ai_prog = clampf(float(doi_ai.get("quang_duong_tich_luy")) / dich, 0.0, 1.0) if is_instance_valid(doi_ai) else 0.0
					_pursuit.custom_minimum_size.y = 48.0
				else:
					_pursuit.custom_minimum_size.y = 36.0
			_pursuit.queue_redraw()

			var sb: float = doi_ban.suc_ben
			var cb: float = doi_ban.can_bang
			var slip_rad: float = doi_ban.bua_slip_angle
			var he_cb := maxf(doi_ban.he_so_can_bang, 0.5)
			var max_slip_ok := 0.155 * he_cb
			var in_turn: bool = doi_ban._tr_kappa > 0.01
			var water_d: float = doi_ban.do_sau_nuoc_hien_tai
			var rut_d: float = doi_ban.do_lun_ranh_hien_tai

			_tele.tu_lai = tu_lai
			_tele.kmh = doi_ban.v * 3.6
			_tele.acc_doc = doi_ban.gia_toc_doc
			_tele.suc_ben = sb
			_tele.can_bang = cb
			_tele.slip_deg = rad_to_deg(slip_rad)
			_tele.max_slip_deg = rad_to_deg(max_slip_ok)
			_tele.mat_bun = _chuan_hoa_mat_bun(doi_ban.ten_mat_bun())
			_tele.drag_ratio = clampf((water_d + 0.018) / 0.095 * 0.72 + rut_d * 0.35, 0.08, 1.0)
			_tele.lan_m = doi_ban.lan_hien_tai
			_tele.in_turn = in_turn
			_tele.whip_ready = float(doi_ban.cadence_u)
			_tele.cadence_gold_min = float(doi_ban.cadence_gold_min)
			_tele.nhip_vang_mo = bool(doi_ban.nhip_vang_mo)
			_tele.combo_nhip = int(doi_ban.combo_nhip)
			_tele.lech_nhip_t = float(doi_ban.lech_nhip_t)
			_tele.dong_bo_bo = float(doi_ban.dong_bo_bo)
			_tele.truot_t = float(doi_ban.truot_bua_t)
			_tele.mud_draft_mode = int(doi_ban.mud_draft_mode)
			_tele.optimal_window = bool(doi_ban.nhip_vang_mo)
			_tele.perfect_flash = doi_ban.thuc_chuan_vua_roi
			_tele.perfect_count = doi_ban.so_lan_thuc_chuan
			_tele.dang_ghim = tu_lai and (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or doi_ban.ui_ghim)
			_tele.thuc_trai = doi_ban._thuc_trai
			_tele.thuc_phai = doi_ban._thuc_phai
			_tele.queue_redraw()

	if _panel_qa and _panel_qa.visible:
		_t_qa += dt_sample
		if _t_qa >= 0.25:
			_t_qa = 0.0
			_cap_nhat_bao_cao_qa(Engine.get_frames_per_second(), di_bo, doi_ban, doi_t, doi_s)


func _cap_nhat_bao_cao_qa(fps: int, di_bo: bool, doi_ban: Node3D, doi_t: Node3D, doi_s: Node3D) -> void:
	var rid := get_viewport().get_viewport_rid()
	var vis_tris := RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	var sh_tris := RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	var dc := RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var vram := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
	var ms := 1000.0 / maxf(float(fps), 1.0)
	var cam_str: String = str(camera.call("ten_che_do_cam")) if (camera and camera.has_method("ten_che_do_cam")) else "?"

	var gpu_name := RenderingServer.get_video_adapter_name()
	if gpu_name.length() > 26:
		gpu_name = gpu_name.substr(0, 26)
	var txt := "RENDER · %s\n" % (gpu_name if gpu_name != "" else "VULKAN FSR2")
	txt += "  %d FPS (%.1f ms) · Mức %s\n" % [fps, ms, str(cau_hinh.get("muc")) if cau_hinh else "?"]
	txt += "  Tris %.2fM/3.0M · Shd %.2fM\n" % [vis_tris / 1e6, sh_tris / 1e6]
	txt += "  Draw %d/1500 · VRAM %.0f/3200 MB\n" % [dc, vram]
	txt += "CAMERA · %s (FOV %.0f°)\n" % [cam_str, camera.fov if camera else 0.0]
	if di_bo and san_dua and is_instance_valid(san_dua.get("nguoi_choi")):
		var nv: Node3D = san_dua.get("nguoi_choi")
		txt += "ĐI BỘ · Y=%.2fm · Lội bùn=%s · Thể lực %d%%\n" % [
			nv.global_position.y, "CÓ" if bool(nv.get("dang_loi_bun")) else "KHÔNG", int(float(nv.get("the_luc")) * 100.0)
		]
	elif is_instance_valid(doi_ban) and is_instance_valid(doi_t) and is_instance_valid(doi_s):
		var gap: float = doi_s.vi_tri_bua().distance_to(doi_t.vi_tri_bua())
		txt += "VẬT LÝ BÒ · %.1f km/h · a=%+.1f m/s²\n" % [float(doi_ban.get("v")) * 3.6, float(doi_ban.get("gia_toc_doc"))]
		txt += "  Bền %d%% · Cân bằng %d%% · Trượt %+.1f°\n" % [
			int(float(doi_ban.get("suc_ben")) * 100.0),
			int(float(doi_ban.get("can_bang")) * 100.0),
			rad_to_deg(float(doi_ban.get("bua_slip_angle"))),
		]
		txt += "  Nước %.1fcm · Rãnh %.0f%% · Cách bừa %.2fm" % [
			maxf(float(doi_ban.get("do_sau_nuoc_hien_tai")), 0.0) * 100.0,
			float(doi_ban.get("do_lun_ranh_hien_tai")) * 100.0,
			gap,
		]
	_lbl_qa_noi_dung.text = txt
