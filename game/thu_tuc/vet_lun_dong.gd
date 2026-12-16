extends SubViewport
## Render-target 512x512 + gương lưới CPU 128x64 lưu vết lún 8 MÓNG BÒ THẬT (sau IK) và luống 10 RĂNG BỪA liên tục:
## - Cọ Gaussian mềm 24x24 + BLEND_MODE_ADD tạo luống cày liền mạch mịn màng (không đốm chấm cứng!).
## - Bộ đệm phẳng không cấp phát bộ nhớ tạm (zero-allocation Packed*Array) ở 60 Hz.
## - Kênh R = độ lún bùn; Kênh G = gờ bùn bị đẩy nổi sang hai bên rãnh (dồn mạnh sang mép ngoài khi trượt cua!).
## - Nạp sẵn lớp luống cày dịu quanh vòng oval để cả GPU & CPU `_rut_grid` đồng bộ ngay từ khung hình đầu.

const RECT := Vector4(-75.0, -35.0, 150.0, 70.0) # x0, z0, rộng, dài (mét)
const TEX_W := 1024
const TEX_H := 512
const GRID_W := 256
const GRID_H := 128
const INV_RECT_X := 1.0 / 150.0
const INV_RECT_Z := 1.0 / 70.0
const PX_SCALE_X := 1024.0 / 150.0
const PX_SCALE_Z := 512.0 / 70.0
const GRID_SCALE_X := 255.0 / 150.0
const GRID_SCALE_Z := 127.0 / 70.0

var _canvas: _VeVet
var _brush_tex: ImageTexture
var _base_tex: ImageTexture
var _prev_bua := {}
var _rut_grid := PackedFloat32Array()
var _berm_grid := PackedFloat32Array()
var _base_rut_grid := PackedFloat32Array()
var _base_berm_grid := PackedFloat32Array()

# Bộ đệm phẳng dùng lại mỗi khung (0 cấp phát mảng tạm trong vòng lặp 60 Hz!)
var _pos_buf := PackedVector2Array()
var _rad_buf := PackedFloat32Array()
var _col_buf := PackedColorArray()
var _count := 0


func _ready() -> void:
	_rut_grid.resize(GRID_W * GRID_H)
	_rut_grid.fill(0.0)
	_berm_grid.resize(GRID_W * GRID_H)
	_berm_grid.fill(0.0)
	_pos_buf.resize(160)
	_rad_buf.resize(160)
	_col_buf.resize(160)
	_tao_co_gaussian()
	_tao_vet_nen()

	size = Vector2i(TEX_W, TEX_H)
	render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	transparent_bg = false
	disable_3d = true

	_canvas = _VeVet.new()
	_canvas.host = self
	_canvas.brush_tex = _brush_tex
	_canvas.base_tex = _base_tex
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_canvas.material = add_mat
	add_child(_canvas)
	_canvas.queue_redraw()


func _tao_co_gaussian() -> void:
	var n := 24
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var half := float(n - 1) * 0.5
	for y in n:
		var dy := (float(y) - half) / half
		for x in n:
			var dx := (float(x) - half) / half
			var v := pow(maxf(1.0 - (dx * dx + dy * dy), 0.0), 2.1)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, v))
	_brush_tex = ImageTexture.create_from_image(img)


func _tao_vet_nen() -> void:
	var w := 512
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 1.0))
	const A := 56.0
	const B := 20.0
	const R := 13.0
	var L1 := 2.0 * (A - R)
	var L2 := 2.0 * (B - R)
	var Q := PI * R * 0.5
	var chu_vi := 2.0 * L1 + 2.0 * L2 + 4.0 * Q
	for luot in 2:
		var off0 := -1.15 if luot == 0 else 1.25
		var sv := 0.0
		while sv < chu_vi:
			var pv := _oval_pos_dir(sv, A, B, R, L1, L2, Q)
			var p := Vector2(pv.x, pv.y)
			var perp := Vector2(-pv.w, pv.z)
			var wobble := sin(sv * 0.14 + float(luot) * 2.1) * 0.42
			var c := p + perp * (off0 + wobble)
			var w_mod := 0.78 + 0.22 * sin(sv * 0.19 + float(luot) * 1.7)
			for r_i in range(-2, 3):
				var q := c + perp * (float(r_i) * 0.30)
				_stamp_img(img, w, h, q, 0.22, (0.24 if (r_i & 1) == 0 else 0.15) * w_mod, 0.0)
			_stamp_img(img, w, h, c - perp * 0.84, 0.30, 0.0, 0.20 * w_mod)
			_stamp_img(img, w, h, c + perp * 0.84, 0.30, 0.0, 0.20 * w_mod)
			sv += 0.32
	_base_tex = ImageTexture.create_from_image(img)
	# Đồng bộ tức thì cả lưới rãnh lún `_rut_grid` lẫn lưới gờ bùn đẩy nổi `_berm_grid` (256x128) từ lớp rãnh nền ngay khung 0!
	for gy in GRID_H:
		var py := clampi(int(float(gy) / float(GRID_H - 1) * float(h - 1)), 0, h - 1)
		var row := gy * GRID_W
		for gx in GRID_W:
			var px := clampi(int(float(gx) / float(GRID_W - 1) * float(w - 1)), 0, w - 1)
			var pix := img.get_pixel(px, py)
			_rut_grid[row + gx] = pix.r
			_berm_grid[row + gx] = pix.g
	_base_rut_grid = _rut_grid.duplicate()
	_base_berm_grid = _berm_grid.duplicate()


## Làm mới toàn bộ vết lún & gờ bùn về trạng thái nền đầu trận (dùng khi bắt đầu lượt đua mới).
func dat_lai_vet_lun() -> void:
	_prev_bua.clear()
	_count = 0
	if not _base_rut_grid.is_empty():
		_rut_grid = _base_rut_grid.duplicate()
		_berm_grid = _base_berm_grid.duplicate()
	if _canvas:
		_canvas._da_ve_nen = false
		_canvas.queue_redraw()
		render_target_update_mode = SubViewport.UPDATE_ONCE


static func _oval_pos_dir(sv: float, A: float, B: float, R: float, L1: float, L2: float, Q: float) -> Vector4:
	if sv <= L1:
		return Vector4(-(A - R) + sv, B, 1.0, 0.0)
	sv -= L1
	if sv <= Q:
		var th := PI * 0.5 - sv / R
		return Vector4((A - R) + cos(th) * R, (B - R) + sin(th) * R, sin(th), -cos(th))
	sv -= Q
	if sv <= L2:
		return Vector4(A, (B - R) - sv, 0.0, -1.0)
	sv -= L2
	if sv <= Q:
		var th := -sv / R
		return Vector4((A - R) + cos(th) * R, -(B - R) + sin(th) * R, sin(th), -cos(th))
	sv -= Q
	if sv <= L1:
		return Vector4((A - R) - sv, -B, -1.0, 0.0)
	sv -= L1
	if sv <= Q:
		var th := -PI * 0.5 - sv / R
		return Vector4(-(A - R) + cos(th) * R, -(B - R) + sin(th) * R, sin(th), -cos(th))
	sv -= Q
	if sv <= L2:
		return Vector4(-A, -(B - R) + sv, 0.0, 1.0)
	sv -= L2
	var th := PI - sv / R
	return Vector4(-(A - R) + cos(th) * R, (B - R) + sin(th) * R, sin(th), -cos(th))


func _stamp_img(img: Image, w: int, h: int, p: Vector2, rad_m: float, val_r: float, val_g: float) -> void:
	var cx := (p.x - RECT.x) * INV_RECT_X * float(w)
	var cy := (p.y - RECT.y) * INV_RECT_Z * float(h)
	var rx := maxf(1.1, rad_m * INV_RECT_X * float(w))
	var ry := maxf(1.1, rad_m * INV_RECT_Z * float(h))
	var x0 := clampi(int(cx - rx), 0, w - 1)
	var x1 := clampi(int(cx + rx), 0, w - 1)
	var y0 := clampi(int(cy - ry), 0, h - 1)
	var y1 := clampi(int(cy + ry), 0, h - 1)
	var inv_rx := 1.0 / rx
	var inv_ry := 1.0 / ry
	for y in range(y0, y1 + 1):
		var dy := (float(y) - cy) * inv_ry
		var dy2 := dy * dy
		for x in range(x0, x1 + 1):
			var dx := (float(x) - cx) * inv_rx
			var d2 := dx * dx + dy2
			if d2 >= 1.0:
				continue
			var f := (1.0 - d2) * (1.0 - d2)
			var cur := img.get_pixel(x, y)
			var nr := maxf(cur.r, val_r * f)
			var ng := maxf(cur.g, val_g * f)
			if nr > cur.r or ng > cur.g:
				img.set_pixel(x, y, Color(nr, ng, 0.0, 1.0))


func _push_stamp(p_xz: Vector2, rad_px: float, col: Color) -> void:
	if _count >= _pos_buf.size():
		var new_cap := _pos_buf.size() * 2
		_pos_buf.resize(new_cap)
		_rad_buf.resize(new_cap)
		_col_buf.resize(new_cap)
	_pos_buf[_count] = Vector2((p_xz.x - RECT.x) * PX_SCALE_X, (p_xz.y - RECT.y) * PX_SCALE_Z)
	_rad_buf[_count] = rad_px
	_col_buf[_count] = col
	_count += 1


func _dong_dau_grid(xz: Vector2, rad_m: float, add_r: float, add_g := 0.0) -> void:
	var gx_f := (xz.x - RECT.x) * GRID_SCALE_X
	var gy_f := (xz.y - RECT.y) * GRID_SCALE_Z
	var rx := maxi(1, int(ceil(rad_m * GRID_SCALE_X)))
	var ry := maxi(1, int(ceil(rad_m * GRID_SCALE_Z)))
	var cx := int(round(gx_f))
	var cy := int(round(gy_f))
	var x0 := clampi(cx - rx, 0, GRID_W - 1)
	var x1 := clampi(cx + rx, 0, GRID_W - 1)
	var y0 := clampi(cy - ry, 0, GRID_H - 1)
	var y1 := clampi(cy + ry, 0, GRID_H - 1)
	var inv_rx := 1.0 / maxf(float(rx), 1.0)
	var inv_ry := 1.0 / maxf(float(ry), 1.0)
	for gy in range(y0, y1 + 1):
		var dy := (float(gy) - gy_f) * inv_ry
		var dy2 := dy * dy
		var row := gy * GRID_W
		for gx in range(x0, x1 + 1):
			var dx := (float(gx) - gx_f) * inv_rx
			var w := 1.0 - (dx * dx + dy2)
			if w > 0.0:
				var w2 := w * w
				var idx := row + gx
				if add_r > 0.0:
					_rut_grid[idx] = minf(_rut_grid[idx] + add_r * w2, 1.0)
				if add_g > 0.0:
					_berm_grid[idx] = minf(_berm_grid[idx] + add_g * w2, 1.0)


## Tra cứu song tuyến O(1) cả độ lún rãnh (x) & độ cao gờ bùn đẩy nổi (y) đồng bộ 1:1 với GPU!
func lay_lun_va_go(xz: Vector2) -> Vector2:
	if _rut_grid.is_empty():
		return Vector2.ZERO
	var fx := clampf((xz.x - RECT.x) * GRID_SCALE_X, 0.0, float(GRID_W - 1.001))
	var fy := clampf((xz.y - RECT.y) * GRID_SCALE_Z, 0.0, float(GRID_H - 1.001))
	var x0 := int(fx)
	var y0 := int(fy)
	var tx := fx - float(x0)
	var ty := fy - float(y0)
	var i00 := y0 * GRID_W + x0
	var i10 := i00 + 1
	var i01 := i00 + GRID_W
	var i11 := i01 + 1
	var r := lerpf(lerpf(_rut_grid[i00], _rut_grid[i10], tx), lerpf(_rut_grid[i01], _rut_grid[i11], tx), ty)
	var g := lerpf(lerpf(_berm_grid[i00], _berm_grid[i10], tx), lerpf(_berm_grid[i01], _berm_grid[i11], tx), ty)
	return Vector2(r, g)


## Tra cứu nội suy song tuyến độ sâu rãnh cày (0..1) trên CPU O(1).
func lay_do_lun(xz: Vector2) -> float:
	return lay_lun_va_go(xz).x


## Tra cứu độ cao gờ bùn đẩy nổi sang 2 bên rãnh (0..1) trên CPU O(1).
func lay_go_bun(xz: Vector2) -> float:
	return lay_lun_va_go(xz).y


## Gradient hướng rãnh cày + bờ gờ bùn thực (eps=0.58m sắc gấp 2x -> phản hồi cắt chéo rãnh & leo gờ bùn siêu nhạy!).
func lay_grad_ranh(xz: Vector2) -> Vector2:
	var eps := 0.58
	var pR := lay_lun_va_go(Vector2(xz.x + eps, xz.y))
	var pL := lay_lun_va_go(Vector2(xz.x - eps, xz.y))
	var pD := lay_lun_va_go(Vector2(xz.x, xz.y + eps))
	var pU := lay_lun_va_go(Vector2(xz.x, xz.y - eps))
	var inv2e := 0.5 / eps
	# Hàm thế địa hình rãnh: rãnh sâu (+rut) kéo vào, gờ bùn nổi (-0.36*berm) đẩy chống leo!
	var vR := pR.x - 0.36 * pR.y
	var vL := pL.x - 0.36 * pL.y
	var vD := pD.x - 0.36 * pD.y
	var vU := pU.x - 0.36 * pU.y
	return Vector2((vR - vL) * inv2e, (vD - vU) * inv2e)


func dong_dau_doi_bo(doi: Node3D) -> void:
	if doi == null or not is_instance_valid(doi):
		return
	var cbua: Node3D = doi.get("cum_bua")
	if cbua == null:
		return
	var spd: float = float(doi.get("v"))
	if spd < 0.05:
		return
	var spd_k := clampf(spd / 9.5, 0.25, 1.35)
	var slip: float = float(doi.get("bua_slip_angle"))
	var pen_L: float = clampf(float(doi.get("bua_tooth_pen_L")), 0.12, 1.0)
	var pen_R: float = clampf(float(doi.get("bua_tooth_pen_R")), 0.12, 1.0)
	var hydro: float = clampf(float(doi.get("bua_hydroplane")), 0.0, 1.0)
	var mud_soft: float = clampf(float(doi.get("do_sau_bun_hien_tai")), 0.20, 1.0)

	# 1) Đóng dấu CHÍNH XÁC 8 MÓNG THẬT SAU IK: độ lún tỷ lệ với độ nhão bùn từng móng (`hoof_mud_depth`) + đẩy nổi vành bùn quanh hố móng!
	var ds_bo: Array = doi.get("bo")
	for b in ds_bo:
		if not is_instance_valid(b):
			continue
		var hpos: PackedVector3Array = b.get("hoof_world_pos")
		var himp: PackedFloat32Array = b.get("hoof_impacts")
		var hst: PackedFloat32Array = b.get("hoof_stance")
		var hmud: PackedFloat32Array = b.get("hoof_mud_depth")
		for hi in 4:
			if hst[hi] > 0.45 or himp[hi] > 0.20:
				var p_xz := Vector2(hpos[hi].x, hpos[hi].z)
				var m_soft := clampf(hmud[hi], 0.20, 1.0) if hmud.size() > hi else mud_soft
				var imp_v := clampf(maxf(himp[hi], hst[hi] * 0.44) * spd_k * (0.58 + 0.68 * m_soft), 0.12, 1.0)
				_push_stamp(p_xz, 1.55 + 0.65 * imp_v, Color(0.38 * imp_v, 0.0, 0.0, 1.0))
				# Vành bùn nổi gọn sắc quanh dấu móng bò lún sâu
				if imp_v > 0.32:
					_push_stamp(p_xz, 2.55 + 0.65 * imp_v, Color(0.0, 0.16 * imp_v * m_soft, 0.0, 1.0))
				_dong_dau_grid(p_xz, 0.40, 0.17 * imp_v, 0.07 * imp_v * m_soft)

	# 2) Luống 10 răng bừa bất đối xứng trái/phải theo `bua_tooth_pen_L/R` & giảm độ đào khi lướt nước (`bua_hydroplane`)!
	var p_bua_w: Vector3 = cbua.global_position
	var p_cur := Vector2(p_bua_w.x, p_bua_w.z)
	var key := doi.get_instance_id()
	var p_prev: Vector2 = _prev_bua.get(key, p_cur)
	var dist := p_prev.distance_to(p_cur)
	if dist > 4.5:
		p_prev = p_cur
		dist = 0.0
	_prev_bua[key] = p_cur

	var right3: Vector3 = cbua.global_transform.basis.x
	var right2 := Vector2(right3.x, right3.z)
	var rl := right2.length()
	right2 = right2 / rl if rl > 1e-4 else Vector2.RIGHT
	var steps := clampi(int(ceil(dist / 0.26)), 1, 5)
	var inv_steps := 1.0 / float(steps)
	var hydro_atten := (1.0 - 0.50 * hydro) * (0.62 + 0.52 * mud_soft)
	var slip_bias := clampf(slip * 2.35, -0.80, 0.80)
	var berm_L := clampf((0.24 * pen_L - slip_bias * 0.13) * hydro_atten, 0.05, 0.42) * inv_steps
	var berm_R := clampf((0.24 * pen_R + slip_bias * 0.13) * hydro_atten, 0.05, 0.42) * inv_steps
	var berm_col_L := Color(0.0, berm_L, 0.0, 1.0)
	var berm_col_R := Color(0.0, berm_R, 0.0, 1.0)
	var pen_avg := 0.5 * (pen_L + pen_R)

	for st_i in range(1, steps + 1):
		var pc := p_prev.lerp(p_cur, float(st_i) * inv_steps)
		for ti in range(-3, 4):
			var u_lr := float(ti + 3) / 6.0
			var t_pen := lerpf(pen_L, pen_R, u_lr)
			var cut_r := 0.42 * t_pen * hydro_atten * inv_steps
			_push_stamp(pc + right2 * (float(ti) * 0.21), 1.38, Color(cut_r, 0.0, 0.0, 1.0))
		_push_stamp(pc - right2 * 0.80, 2.65, berm_col_L * 1.35)
		_push_stamp(pc + right2 * 0.80, 2.65, berm_col_R * 1.35)
		_dong_dau_grid(pc, 0.84, 0.20 * pen_avg * hydro_atten * spd_k * inv_steps, 0.0)
		_dong_dau_grid(pc - right2 * 0.80, 0.56, 0.0, berm_L * 1.55)
		_dong_dau_grid(pc + right2 * 0.80, 0.56, 0.0, berm_R * 1.55)

	if _canvas:
		_canvas.queue_redraw()


class _VeVet extends Node2D:
	var host: Node
	var brush_tex: Texture2D
	var base_tex: Texture2D
	var _da_ve_nen := false

	func _draw() -> void:
		if not _da_ve_nen:
			draw_rect(Rect2(0.0, 0.0, float(TEX_W), float(TEX_H)), Color(0.0, 0.0, 0.0, 1.0))
			if base_tex:
				draw_texture_rect(base_tex, Rect2(0.0, 0.0, float(TEX_W), float(TEX_H)), false)
			_da_ve_nen = true
		if host == null or brush_tex == null:
			return
		var n: int = host._count
		if n <= 0:
			return
		var pos_buf: PackedVector2Array = host._pos_buf
		var rad_buf: PackedFloat32Array = host._rad_buf
		var col_buf: PackedColorArray = host._col_buf
		for i in n:
			var c := pos_buf[i]
			var r := rad_buf[i]
			draw_texture_rect(brush_tex, Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0), false, col_buf[i])
		host._count = 0
