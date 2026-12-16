extends Node
## Hệ vẽ vết lún bùn & sóng nước động 3 kênh (GPU SubViewport 1024x512) cho ruộng đua Tri Tôn:
## - Dùng cọ Gaussian mềm 32x32 + nội suy nét vẽ liên tục giữa khung trước và khung hiện tại
##   để rãnh 10 răng bừa & vết móng bò tạo thành luống bùn mịn liền mạch, tuyệt đối không bị đốm chấm tròn!
## - Kênh R: rãnh lún móng bò & răng bừa (lưu giữ vĩnh viễn suốt lượt đua).
## - Kênh G: sóng nước rẽ chữ V & bọt phù sa (tự tan sau ~3.5s nhờ lớp trừ BLEND_MODE_SUB chỉ kênh G).
## - Kênh B: gờ bùn đùn nổi mềm mại hai bên mép bừa (mạnh hơn ở mép ngoài khi bừa trượt cua).

@export var ruong: MeshInstance3D
@export var kich_san := Vector2(154.0, 64.0)

const TEX_W := 1024
const TEX_H := 512
const GRID_W := 128
const GRID_H := 64

var _vp: SubViewport
var _fade_rect: ColorRect
var _canvas: _VetCanvas
var _nguon: Array[Dictionary] = []
var _doi_ds: Array[Node3D] = []
var _nguoi_choi_ds: Array[Node3D] = []
var _chuong_bo_ref: Node3D = null
var _base_tex: ImageTexture
var _brush_tex: ImageTexture
var _prev_harrow_p := {}             ## doi_id -> Vector2 vị trí bừa khung trước để nội suy luống liền mạch
var _rut_grid := PackedFloat32Array() ## gương CPU 128x64 lưu độ sâu rãnh cày (0..1) — tra cứu O(1) không đọc ngược GPU!
var _rut_grid_goc := PackedFloat32Array()
var _berm_grid := PackedFloat32Array() ## gương CPU 128x64 lưu gờ bùn đùn nổi kênh B (0..1) — đồng bộ 100% với GPU bun_ruong!
var _berm_grid_goc := PackedFloat32Array()
var _san_dua: Node = null
var _san_co_lay_bun := false
var _song_active_t := 0.0            ## >0 khi còn sóng nước kênh G cần tan dần -> ngủ đông SubViewport khi nghỉ!
var _la_mobile := false
var _vp_w := TEX_W
var _vp_h := TEX_H
var _mob_tick := 0
var _hoof_buf := PackedVector4Array()
var _hoof_wf := PackedFloat32Array()
var _harrow_p := PackedVector4Array()
var _harrow_m := PackedVector4Array()
var _harrow_pen := PackedVector2Array()
var _legacy_buf: Array[Dictionary] = []


func _ready() -> void:
	_la_mobile = OS.has_feature("mobile") or OS.get_name() == "Android" or str(RenderingServer.get_current_rendering_method()) in ["mobile", "gl_compatibility"]
	# Giữ đủ 1024x512 trên cả Mobile (chỉ 2 MB VRAM, vẫn cập nhật nhịp 30Hz) để luống răng bừa sắc nét như PC, hết viền đen nhòe!
	_vp_w = TEX_W
	_vp_h = TEX_H
	_san_dua = get_parent()
	_san_co_lay_bun = _san_dua != null and _san_dua.has_method("lay_mat_bun")
	_rut_grid.resize(GRID_W * GRID_H)
	_rut_grid.fill(0.0)
	_berm_grid.resize(GRID_W * GRID_H)
	_berm_grid.fill(0.0)
	_tao_co_gaussian()
	_tao_vet_nen()
	_tao_viewport()
	if ruong:
		var mat := ruong.get_active_material(0) as ShaderMaterial
		if mat:
			mat.set_shader_parameter("vet_lun", _vp.get_texture())
			mat.set_shader_parameter("kich_san", kich_san)


## Đặt lại toàn bộ vết lún & gương CPU về trạng thái luống nền đầu lượt đua mới!
func dat_lai_vet_lun() -> void:
	_prev_harrow_p.clear()
	if not _rut_grid_goc.is_empty():
		_rut_grid = _rut_grid_goc.duplicate()
	if not _berm_grid_goc.is_empty():
		_berm_grid = _berm_grid_goc.duplicate()
	if _canvas:
		_canvas.da_ve_nen = false
		_canvas.queue_redraw()
	if _fade_rect:
		_fade_rect.visible = false
	_song_active_t = 0.25
	if _vp:
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _dong_dau_grid(p_local: Vector2, rad_m: float, add_r: float, add_b := 0.0) -> void:
	var gx_f := (p_local.x / kich_san.x + 0.5) * float(GRID_W - 1)
	var gy_f := (p_local.y / kich_san.y + 0.5) * float(GRID_H - 1)
	var rx := maxi(1, int(ceil(rad_m / kich_san.x * float(GRID_W))))
	var ry := maxi(1, int(ceil(rad_m / kich_san.y * float(GRID_H))))
	var cx := int(round(gx_f))
	var cy := int(round(gy_f))
	var x0 := clampi(cx - rx, 0, GRID_W - 1)
	var x1 := clampi(cx + rx, 0, GRID_W - 1)
	var y0 := clampi(cy - ry, 0, GRID_H - 1)
	var y1 := clampi(cy + ry, 0, GRID_H - 1)
	for gy in range(y0, y1 + 1):
		var dy := (float(gy) - gy_f) / maxf(float(ry), 1.0)
		var row := gy * GRID_W
		for gx in range(x0, x1 + 1):
			var dx := (float(gx) - gx_f) / maxf(float(rx), 1.0)
			var w := maxf(1.0 - (dx * dx + dy * dy), 0.0)
			if w > 0.0:
				var ww := w * w
				if add_r > 0.0:
					_rut_grid[row + gx] = minf(_rut_grid[row + gx] + add_r * ww, 1.0)
				if add_b > 0.0:
					_berm_grid[row + gx] = minf(_berm_grid[row + gx] + add_b * ww, 1.0)


func _lay_grid(grid: PackedFloat32Array, p_local: Vector2) -> float:
	if grid.is_empty():
		return 0.0
	var fx := clampf((p_local.x / kich_san.x + 0.5) * float(GRID_W - 1), 0.0, float(GRID_W - 1.001))
	var fy := clampf((p_local.y / kich_san.y + 0.5) * float(GRID_H - 1), 0.0, float(GRID_H - 1.001))
	var x0 := int(fx)
	var y0 := int(fy)
	var tx := fx - float(x0)
	var ty := fy - float(y0)
	var i00 := y0 * GRID_W + x0
	var i10 := i00 + 1
	var i01 := i00 + GRID_W
	var i11 := i01 + 1
	var top := lerpf(grid[i00], grid[i10], tx)
	var bot := lerpf(grid[i01], grid[i11], tx)
	return lerpf(top, bot, ty)


## Tra cứu gộp 1 lần độ sâu rãnh cày (x) & gờ bùn nổi (y) tại tọa độ cục bộ sân đua (tính chỉ số song tuyến 1 lần thay vì 2!).
func lay_lun_va_go(p_local: Vector2) -> Vector2:
	if _rut_grid.is_empty():
		return Vector2.ZERO
	var fx := clampf((p_local.x / kich_san.x + 0.5) * float(GRID_W - 1), 0.0, float(GRID_W - 1.001))
	var fy := clampf((p_local.y / kich_san.y + 0.5) * float(GRID_H - 1), 0.0, float(GRID_H - 1.001))
	var x0 := int(fx)
	var y0 := int(fy)
	var tx := fx - float(x0)
	var ty := fy - float(y0)
	var i00 := y0 * GRID_W + x0
	var i10 := i00 + 1
	var i01 := i00 + GRID_W
	var i11 := i01 + 1
	var rut := lerpf(lerpf(_rut_grid[i00], _rut_grid[i10], tx), lerpf(_rut_grid[i01], _rut_grid[i11], tx), ty)
	var berm := lerpf(lerpf(_berm_grid[i00], _berm_grid[i10], tx), lerpf(_berm_grid[i01], _berm_grid[i11], tx), ty)
	return Vector2(rut, berm)


## Tra cứu nội suy song tuyến độ sâu rãnh cày hiện tại (0..1) tại tọa độ cục bộ sân đua (O(1) trên CPU).
func lay_do_lun(p_local: Vector2) -> float:
	return _lay_grid(_rut_grid, p_local)


## Tra cứu nội suy song tuyến chiều cao gờ bùn đùn nổi kênh B (0..1) tại tọa độ cục bộ sân đua (O(1) trên CPU).
func lay_do_go_bun(p_local: Vector2) -> float:
	return _lay_grid(_berm_grid, p_local)


## Gradient hướng rãnh sâu lân cận (dùng tính lực kéo lệch bánh/răng bừa khi cắt chéo rãnh cày cũ!).
func lay_grad_lun(p_local: Vector2) -> Vector2:
	var eps := 1.1
	var gx := (lay_do_lun(p_local + Vector2(eps, 0.0)) - lay_do_lun(p_local - Vector2(eps, 0.0))) / (2.0 * eps)
	var gz := (lay_do_lun(p_local + Vector2(0.0, eps)) - lay_do_lun(p_local - Vector2(0.0, eps))) / (2.0 * eps)
	return Vector2(gx, gz)


func dang_ky(node: Node3D, loai: String) -> void:
	_nguon.append({"node": node, "loai": loai})


func dang_ky_doi(doi: Node3D) -> void:
	if doi and not _doi_ds.has(doi):
		_doi_ds.append(doi)


func dang_ky_nguoi_choi(nv: Node3D) -> void:
	if nv and not _nguoi_choi_ds.has(nv):
		_nguoi_choi_ds.append(nv)


func dang_ky_chuong_bo(cb: Node3D) -> void:
	if is_instance_valid(cb):
		_chuong_bo_ref = cb


## Tạo cọ hình tròn tán Gaussian mềm (pow(1 - r^2, 2)) giúp mọi vết lún/gờ bùn chuyển tiếp êm tự nhiên.
func _tao_co_gaussian() -> void:
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var half := float(n - 1) * 0.5
	for y in n:
		for x in n:
			var dx := (float(x) - half) / half
			var dy := (float(y) - half) / half
			var r2 := dx * dx + dy * dy
			var v := pow(maxf(1.0 - r2, 0.0), 2.2)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, v))
	_brush_tex = ImageTexture.create_from_image(img)


func _tao_viewport() -> void:
	_vp = SubViewport.new()
	_vp.name = "VetLunVP"
	_vp.size = Vector2i(_vp_w, _vp_h)
	_vp.disable_3d = true
	_vp.transparent_bg = false
	_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE if _la_mobile else SubViewport.UPDATE_ALWAYS
	add_child(_vp)

	# Lớp trừ chỉ kênh G (sóng nước tan dần ~3.5s, trong khi kênh R rãnh lún & B gờ bùn giữ nguyên suốt lượt đua!)
	_fade_rect = ColorRect.new()
	_fade_rect.name = "TanSongNuoc"
	_fade_rect.size = Vector2(_vp_w, _vp_h)
	_fade_rect.color = Color(0.0, 0.015 if _la_mobile else 0.008, 0.0, 1.0)
	var sub_mat := CanvasItemMaterial.new()
	sub_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_SUB
	_fade_rect.material = sub_mat
	_fade_rect.visible = false
	_vp.add_child(_fade_rect)

	_canvas = _VetCanvas.new()
	_canvas.base_tex = _base_tex
	_canvas.brush_tex = _brush_tex
	_canvas.kich_san = kich_san
	_canvas.tex_size = Vector2(_vp_w, _vp_h)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_canvas.material = add_mat
	_vp.add_child(_canvas)


func _lay_water_f(p_local: Vector2) -> float:
	if _san_co_lay_bun and is_instance_valid(_san_dua):
		var mb: Vector4 = _san_dua.lay_mat_bun(p_local)
		return clampf((mb.y + 0.012) / 0.085, 0.0, 1.0)
	return 0.65


func _process(dt: float) -> void:
	if _canvas == null or not is_instance_valid(ruong):
		return
	if _la_mobile:
		_mob_tick = (_mob_tick + 1) & 1
		if _mob_tick == 1:
			if _vp and _song_active_t <= 0.0:
				_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			return
	var inv := ruong.global_transform.affine_inverse()
	_hoof_buf.clear()
	_hoof_wf.clear()
	_harrow_p.clear()
	_harrow_m.clear()
	_harrow_pen.clear()
	_legacy_buf.clear()

	for doi in _doi_ds:
		if not is_instance_valid(doi):
			continue
		var spd: float = doi.v
		if spd < 0.15:
			continue
		var spd_k := clampf(spd / 9.5, 0.25, 1.35)
		var ds_bo: Array = doi.bo
		for b in ds_bo:
			if not is_instance_valid(b):
				continue
			var b_node: Node3D = b
			var hpos: PackedVector3Array = b_node.hoof_world_pos
			var htd: PackedFloat32Array = b_node.hoof_touchdown
			var hlo: PackedFloat32Array = b_node.hoof_liftoff
			var himp: PackedFloat32Array = b_node.hoof_impacts
			var hst: PackedFloat32Array = b_node.hoof_stance
			var b_fwd: Vector3 = inv.basis * (-b_node.global_basis.z)
			var b_ang := atan2(b_fwd.z, b_fwd.x)
			for hi in 4:
				var is_td := htd.size() > hi and htd[hi] > 0.5
				var is_lo := hlo.size() > hi and hlo[hi] > 0.5
				var is_shear := (not is_td) and (not is_lo) and spd > 1.2 and hst[hi] > 0.5 and himp[hi] > 0.54
				if not (is_td or is_lo or is_shear):
					continue
				var lp: Vector3 = inv * hpos[hi]
				var p_h := Vector2(lp.x, lp.z)
				var base_imp := 0.85 if is_td else (0.58 if is_lo else clampf(himp[hi] * dt * 4.5, 0.04, 0.22))
				var imp_v := clampf(base_imp * spd_k, 0.05, 1.0)
				_hoof_buf.append(Vector4(p_h.x, p_h.y, b_ang, imp_v))
				_hoof_wf.append(_lay_water_f(p_h))
				_dong_dau_grid(p_h, 0.42, 0.14 * imp_v)

		var cbua: Node3D = doi.cum_bua
		if is_instance_valid(cbua):
			# Đóng dấu đúng tại tâm dầm 10 răng bừa (z_local = -0.10 trong KT.bua()), không lệch tâm ván!
			var tooth_bar_w: Vector3 = cbua.to_global(Vector3(0.0, 0.0, -0.10))
			var lp: Vector3 = inv * tooth_bar_w
			var p2 := Vector2(lp.x, lp.z)
			var key := doi.get_instance_id()
			var p_prev: Vector2 = _prev_harrow_p.get(key, p2)
			var seg_dist := p_prev.distance_to(p2)
			if seg_dist > 4.5:
				p_prev = p2
				seg_dist = 0.0
			_prev_harrow_p[key] = p2
			if seg_dist >= 0.025:
				var fwd: Vector3 = inv.basis * (-cbua.global_basis.z)
				var ang := atan2(fwd.z, fwd.x)
				var move_k := clampf(seg_dist / 0.16, 0.18, 1.0)
				var wf_bua := _lay_water_f(p2)
				var pen_l := clampf(doi.bua_tooth_pen_L, 0.08, 1.0)
				var pen_r := clampf(doi.bua_tooth_pen_R, 0.08, 1.0)
				var slip_v: float = doi.bua_slip_angle
				_harrow_p.append(Vector4(p_prev.x, p_prev.y, p2.x, p2.y))
				_harrow_m.append(Vector4(ang, slip_v, spd_k * move_k, wf_bua))
				_harrow_pen.append(Vector2(pen_l, pen_r))
				# Cày bất đối xứng trái/phải theo độ nghiêng bừa (chuẩn hóa thẳng fwd2 -> bỏ cos/sin roundtrip!)
				var f2_raw := Vector2(fwd.x, fwd.z)
				var fwd2 := f2_raw.normalized() if f2_raw.length_squared() > 1e-8 else Vector2.RIGHT
				var perp2 := Vector2(-fwd2.y, fwd2.x)
				var carve_l := clampf(0.28 * seg_dist * pen_l * (1.0 + absf(slip_v) * 0.8), 0.004, 0.14)
				var carve_r := clampf(0.28 * seg_dist * pen_r * (1.0 + absf(slip_v) * 0.8), 0.004, 0.14)
				_dong_dau_grid(p2 - perp2 * 0.34, 0.56, carve_l, 0.0)
				_dong_dau_grid(p2 + perp2 * 0.34, 0.56, carve_r, 0.0)
				var berm_k := (1.18 - 0.35 * wf_bua)
				var berm_r := clampf(0.22 * seg_dist * pen_r * berm_k * clampf(1.0 + slip_v * 2.2, 0.55, 1.65), 0.003, 0.12)
				var berm_l := clampf(0.22 * seg_dist * pen_l * berm_k * clampf(1.0 - slip_v * 2.2, 0.55, 1.65), 0.003, 0.12)
				_dong_dau_grid(p2 + perp2 * 0.88 - fwd2 * 0.10, 0.48, 0.0, berm_r)
				_dong_dau_grid(p2 - perp2 * 0.88 - fwd2 * 0.10, 0.48, 0.0, berm_l)

	# Dấu chân & gợn sóng nước thực của nhân vật người chơi khi lội bùn trong lòng ruộng đua!
	for nv in _nguoi_choi_ds:
		if not is_instance_valid(nv) or not nv.dang_hoat_dong or not nv.dang_loi_bun:
			continue
		var spd_nv: float = nv.toc_do_ngang
		if spd_nv < 0.22:
			continue
		var fpos: PackedVector3Array = nv.get("foot_world_pos")
		var fst: PackedFloat32Array = nv.get("foot_stance")
		var ftd: PackedFloat32Array = nv.get("foot_touchdown")
		var fimp: PackedFloat32Array = nv.get("foot_impact")
		if fpos.size() < 2 or fst.size() < 2:
			continue
		var nv_fwd: Vector3 = inv.basis * (-nv.global_basis.z)
		var nv_ang := atan2(nv_fwd.z, nv_fwd.x)
		var nv_k := clampf(spd_nv / 4.5, 0.28, 1.0)
		for fi in 2:
			if ftd[fi] > 0.5:
				var lp_f: Vector3 = inv * fpos[fi]
				var p_f := Vector2(lp_f.x, lp_f.z)
				var iv := clampf(maxf(fimp[fi], 0.45) * 0.62 * nv_k, 0.14, 0.68)
				_hoof_buf.append(Vector4(p_f.x, p_f.y, nv_ang, iv))
				_hoof_wf.append(_lay_water_f(p_f))
				_dong_dau_grid(p_f, 0.30, 0.09 * iv)

	# Dấu 8 móng bò & rãnh 10 răng bừa THẬT khi người chơi dắt đôi bò từ Chuồng Bò xuống lòng sân bùn!
	if is_instance_valid(_chuong_bo_ref) and _chuong_bo_ref.has_method("da_vao_san_dua") and bool(_chuong_bo_ref.call("da_vao_san_dua")):
		var spd_cb := float(_chuong_bo_ref.call("lay_toc_do_dat"))
		if spd_cb > 0.14:
			var spd_k_cb := clampf(spd_cb / 4.2, 0.25, 0.95)
			var bo_cb: Array = _chuong_bo_ref.call("lay_bo_dat")
			for b_it in bo_cb:
				var b_node := b_it as Node3D
				if not is_instance_valid(b_node) or not b_node.visible:
					continue
				var hpos: PackedVector3Array = b_node.get("hoof_world_pos")
				var htd: PackedFloat32Array = b_node.get("hoof_touchdown")
				var hlo: PackedFloat32Array = b_node.get("hoof_liftoff")
				var b_fwd: Vector3 = inv.basis * (-b_node.global_basis.z)
				var b_ang := atan2(b_fwd.z, b_fwd.x)
				for hi in 4:
					var is_td := htd.size() > hi and htd[hi] > 0.5
					var is_lo := hlo.size() > hi and hlo[hi] > 0.5
					if not (is_td or is_lo):
						continue
					var lp: Vector3 = inv * hpos[hi]
					var p_h := Vector2(lp.x, lp.z)
					var imp_v := clampf((0.82 if is_td else 0.54) * spd_k_cb, 0.12, 0.85)
					_hoof_buf.append(Vector4(p_h.x, p_h.y, b_ang, imp_v))
					_hoof_wf.append(_lay_water_f(p_h))
					_dong_dau_grid(p_h, 0.40, 0.12 * imp_v)
			var bua_cb: Node3D = _chuong_bo_ref.call("lay_bua_dat")
			if is_instance_valid(bua_cb) and bua_cb.visible:
				var tooth_bar_w: Vector3 = bua_cb.to_global(Vector3(0.0, 0.0, -0.10))
				var lp_b: Vector3 = inv * tooth_bar_w
				var p2 := Vector2(lp_b.x, lp_b.z)
				var key_cb := _chuong_bo_ref.get_instance_id()
				var p_prev: Vector2 = _prev_harrow_p.get(key_cb, p2)
				var seg_dist := p_prev.distance_to(p2)
				if seg_dist > 3.5:
					p_prev = p2
					seg_dist = 0.0
				_prev_harrow_p[key_cb] = p2
				if seg_dist >= 0.025:
					var fwd_b: Vector3 = inv.basis * (-bua_cb.global_basis.z)
					var ang_b := atan2(fwd_b.z, fwd_b.x)
					var move_k := clampf(seg_dist / 0.16, 0.18, 1.0)
					var wf_b := _lay_water_f(p2)
					_harrow_p.append(Vector4(p_prev.x, p_prev.y, p2.x, p2.y))
					_harrow_m.append(Vector4(ang_b, 0.0, spd_k_cb * move_k, wf_b))
					_harrow_pen.append(Vector2(0.55, 0.55))
					var f2_raw := Vector2(fwd_b.x, fwd_b.z)
					var fwd2 := f2_raw.normalized() if f2_raw.length_squared() > 1e-8 else Vector2.RIGHT
					var perp2 := Vector2(-fwd2.y, fwd2.x)
					var carve := clampf(0.20 * seg_dist, 0.004, 0.09)
					_dong_dau_grid(p2 - perp2 * 0.34, 0.52, carve, 0.0)
					_dong_dau_grid(p2 + perp2 * 0.34, 0.52, carve, 0.0)
					_dong_dau_grid(p2 + perp2 * 0.85, 0.44, 0.0, carve * 0.72)
					_dong_dau_grid(p2 - perp2 * 0.85, 0.44, 0.0, carve * 0.72)

	if _doi_ds.is_empty():
		for s in _nguon:
			var n: Node3D = s.node
			if not is_instance_valid(n):
				continue
			var lp: Vector3 = inv * n.global_position
			var fwd: Vector3 = inv.basis * (-n.global_basis.z)
			var ang := atan2(fwd.z, fwd.x)
			_legacy_buf.append({"p": Vector2(lp.x, lp.z), "ang": ang, "loai": s.loai})

	var co_dau := (not _hoof_buf.is_empty()) or (not _harrow_p.is_empty()) or (not _legacy_buf.is_empty())
	if co_dau:
		_song_active_t = 4.2
	elif _song_active_t > 0.0:
		_song_active_t = maxf(_song_active_t - dt, 0.0)

	# Tự động ngủ đông SubViewport khi không có dấu mới & sóng nước đã tan hết -> tiết kiệm 100% pass 2D lúc nghỉ!
	# Trên Mobile dùng UPDATE_ONCE chuẩn nhịp 30Hz (không bao giờ render thừa vào khung lẻ!)
	var can_ve := (not _canvas.da_ve_nen) or co_dau or _song_active_t > 0.0
	if _vp:
		var target_mode := (SubViewport.UPDATE_ONCE if _la_mobile else SubViewport.UPDATE_ALWAYS) if can_ve else SubViewport.UPDATE_DISABLED
		if _la_mobile and can_ve:
			_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		elif _vp.render_target_update_mode != target_mode:
			_vp.render_target_update_mode = target_mode
	if not can_ve:
		return

	if _canvas.da_ve_nen and _fade_rect:
		_fade_rect.visible = true
		var dg := maxf(1.0 / 255.0, clampf(dt * 0.28, 0.004, 0.045))
		_fade_rect.color = Color(0.0, dg, 0.0, 1.0)

	_canvas.cap_nhat(_hoof_buf, _hoof_wf, _harrow_p, _harrow_m, _harrow_pen, _legacy_buf)


## Vẽ sẵn lớp luống cày mềm mại + gờ bùn dịu từ các lượt đua trước quanh đường oval.
func _tao_vet_nen() -> void:
	var w := 512
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var A := 56.0
	var B := 20.0
	var R := 13.0
	var L1 := 2.0 * (A - R)
	var L2 := 2.0 * (B - R)
	var Q := PI * R * 0.5
	var chu_vi := 2.0 * L1 + 2.0 * L2 + 4.0 * Q
	for luot in 2:
		var offset_r := -1.1 if luot == 0 else 1.2
		var sv := 0.0
		while sv < chu_vi:
			var pt := _diem_oval(sv, A, B, R, chu_vi)
			var p: Vector2 = pt[0]
			var dir: Vector2 = pt[1]
			var perp := Vector2(-dir.y, dir.x)
			var wobble := sin(sv * 0.14 + luot * 2.1) * 0.45
			var c := p + perp * (offset_r + wobble)
			for r in range(-2, 3):
				var lat_j := sin(sv * 0.28 + r * 1.7 + luot * 3.1) * 0.05
				var q := c + perp * (r * 0.34 + lat_j)
				var depth_v := (0.26 if r % 2 == 0 else 0.18) * (0.82 + 0.36 * sin(sv * 0.17 + r))
				_ve_cham(img, q, 0.30, depth_v, 0.0)
			for side: float in [-0.95, 0.95]:
				_ve_cham(img, c + perp * side, 0.38, 0.0, 0.18)
			if rng.randf() < 0.24:
				for s_bo: float in [-0.55, 0.55]:
					var q2: Vector2 = c + perp * (s_bo + rng.randf_range(-0.24, 0.24)) + dir * rng.randf_range(-0.35, 0.35)
					_ve_cham(img, q2, rng.randf_range(0.20, 0.28), rng.randf_range(0.16, 0.26), 0.06)
			sv += 0.18
	_base_tex = ImageTexture.create_from_image(img)
	# Nạp cả rãnh cày nền (R) và gờ bùn nền (B) vào gương CPU để vật lý bừa đồng bộ 100% với GPU ngay khung hình đầu
	for gy in GRID_H:
		var py := clampi(int(float(gy) / float(GRID_H - 1) * float(h - 1)), 0, h - 1)
		var row := gy * GRID_W
		for gx in GRID_W:
			var px := clampi(int(float(gx) / float(GRID_W - 1) * float(w - 1)), 0, w - 1)
			var c_px := img.get_pixel(px, py)
			_rut_grid[row + gx] = c_px.r
			_berm_grid[row + gx] = c_px.b
	_rut_grid_goc = _rut_grid.duplicate()
	_berm_grid_goc = _berm_grid.duplicate()


func _ve_cham(img: Image, p: Vector2, rad_m: float, val_r: float, val_b: float) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var cx := (p.x / kich_san.x + 0.5) * w
	var cy := (p.y / kich_san.y + 0.5) * h
	var rx := maxf(1.2, rad_m / kich_san.x * w)
	var ry := maxf(1.2, rad_m / kich_san.y * h)
	var x0 := clampi(int(cx - rx), 0, w - 1)
	var x1 := clampi(int(cx + rx), 0, w - 1)
	var y0 := clampi(int(cy - ry), 0, h - 1)
	var y1 := clampi(int(cy + ry), 0, h - 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2((x - cx) / rx, (y - cy) / ry).length()
			if d >= 1.0:
				continue
			var f := pow(1.0 - d * d, 2.0)
			var cur := img.get_pixel(x, y)
			var nr := maxf(cur.r, val_r * f)
			var nb := maxf(cur.b, val_b * f)
			if nr > cur.r or nb > cur.b:
				img.set_pixel(x, y, Color(nr, 0.0, nb, 1.0))


static func _diem_oval(sv: float, A: float, B: float, R: float, chu_vi: float) -> Array:
	sv = fposmod(sv, chu_vi)
	var L1 := 2.0 * (A - R)
	var L2 := 2.0 * (B - R)
	var Q := PI * R * 0.5
	var segs := [
		["l", Vector2(-(A - R), B), Vector2(1, 0), L1],
		["a", Vector2(A - R, B - R), PI * 0.5, Q],
		["l", Vector2(A, B - R), Vector2(0, -1), L2],
		["a", Vector2(A - R, -(B - R)), 0.0, Q],
		["l", Vector2(A - R, -B), Vector2(-1, 0), L1],
		["a", Vector2(-(A - R), -(B - R)), -PI * 0.5, Q],
		["l", Vector2(-A, -(B - R)), Vector2(0, 1), L2],
		["a", Vector2(-(A - R), B - R), PI, Q],
	]
	for sg in segs:
		var l: float = sg[3]
		if sv <= l:
			if sg[0] == "l":
				return [sg[1] + sg[2] * sv, sg[2]]
			var th: float = sg[2] - sv / R
			return [sg[1] + Vector2(cos(th), sin(th)) * R, Vector2(sin(th), -cos(th))]
		sv -= l
	return [Vector2.ZERO, Vector2.RIGHT]


class _VetCanvas extends Node2D:
	var base_tex: Texture2D
	var brush_tex: Texture2D
	var kich_san := Vector2(154.0, 64.0)
	var tex_size := Vector2(1024.0, 512.0)
	var da_ve_nen := false
	var _hoof_buf := PackedVector4Array()
	var _hoof_wf := PackedFloat32Array()
	var _harrow_p := PackedVector4Array()
	var _harrow_m := PackedVector4Array()
	var _harrow_pen := PackedVector2Array()
	var _legacy: Array[Dictionary] = []

	func cap_nhat(hoof_buf: PackedVector4Array, hoof_wf: PackedFloat32Array, harrow_p: PackedVector4Array, harrow_m: PackedVector4Array, harrow_pen: PackedVector2Array, legacy: Array[Dictionary]) -> void:
		_hoof_buf = hoof_buf
		_hoof_wf = hoof_wf
		_harrow_p = harrow_p
		_harrow_m = harrow_m
		_harrow_pen = harrow_pen
		_legacy = legacy
		queue_redraw()

	func _to_px(p: Vector2) -> Vector2:
		return Vector2((p.x / kich_san.x + 0.5) * tex_size.x, (p.y / kich_san.y + 0.5) * tex_size.y)

	func _stamp(p_world: Vector2, rad_m: float, col: Color) -> void:
		var c := _to_px(p_world)
		var rx := rad_m * (tex_size.x / kich_san.x)
		var ry := rad_m * (tex_size.y / kich_san.y)
		draw_texture_rect(brush_tex, Rect2(c - Vector2(rx, ry), Vector2(rx * 2.0, ry * 2.0)), false, col)

	func _draw() -> void:
		if not da_ve_nen:
			draw_rect(Rect2(Vector2.ZERO, tex_size), Color(0, 0, 0, 1))
			if base_tex:
				draw_texture_rect(base_tex, Rect2(Vector2.ZERO, tex_size), false)
			da_ve_nen = true
			return
		if brush_tex == null:
			return

		# 1) Dấu 8 móng bò thật & dấu chân người bằng cọ Gaussian mềm (kênh G tỷ lệ theo độ ngập nước thực wf!)
		for hi in _hoof_buf.size():
			var hv := _hoof_buf[hi]
			var p := Vector2(hv.x, hv.y)
			var ang := hv.z
			var imp := hv.w
			var wf := _hoof_wf[hi] if hi < _hoof_wf.size() else 0.65
			var fwd := Vector2(cos(ang), sin(ang))
			if wf > 0.08:
				_stamp(p, 0.52 + 0.24 * imp, Color(0.0, 0.22 * imp * wf, 0.0, 1.0))
			_stamp(p - fwd * 0.22, 0.34, Color(0.0, 0.07 * imp * wf, 0.12 * imp * (1.15 - 0.35 * wf), 1.0))
			_stamp(p, 0.26, Color(0.28 * imp, 0.26 * imp * wf, 0.0, 1.0))

		# 2) Luống 10 răng bừa nội suy liên tục giữa p0 -> p1 (kênh G theo wf, gờ bùn B mạnh hơn khi cày bùn đặc!)
		for hri in _harrow_p.size():
			var hp := _harrow_p[hri]
			var hm := _harrow_m[hri]
			var p0 := Vector2(hp.x, hp.y)
			var p1 := Vector2(hp.z, hp.w)
			var ang := hm.x
			var slip := hm.y
			var spd := hm.z
			var wf := clampf(hm.w, 0.0, 1.0)
			var pen_pair := _harrow_pen[hri] if hri < _harrow_pen.size() else Vector2(0.72, 0.72)
			var pen_l := clampf(pen_pair.x, 0.08, 1.0)
			var pen_r := clampf(pen_pair.y, 0.08, 1.0)
			var fwd := Vector2(cos(ang), sin(ang))
			var perp := Vector2(-fwd.y, fwd.x)
			var dist := p0.distance_to(p1)
			var steps := clampi(int(ceil(dist / 0.18)), 1, 8)
			var w_step := 1.0 / float(steps)
			var slip_bias_r := clampf(1.0 + slip * 2.2, 0.55, 1.65)
			var slip_bias_l := clampf(1.0 - slip * 2.2, 0.55, 1.65)
			var berm_clay := 1.24 - 0.36 * wf
			for si in steps:
				var p := p0.lerp(p1, float(si + 1) / float(steps))
				# 7 luống răng sắc nét (rad = 0.13m < bước 0.20m) & sâu bất đối xứng trái/phải theo độ nghiêng bừa!
				for r in range(-3, 4):
					var u_side := float(r + 3) / 6.0
					var pen_loc := lerpf(pen_l, pen_r, u_side)
					var rut_k := 0.28 * spd * w_step * (0.24 + 0.76 * pen_loc)
					_stamp(p + perp * (r * 0.20), 0.135, Color(rut_k, 0.26 * spd * w_step * wf, 0.0, 1.0))
				# Gờ bùn đùn nổi rõ nét dọc hai mép ngoài bừa (mạnh hơn hẳn ở mép cắm sâu & ngoài cua!)
				_stamp(p + perp * 0.88 - fwd * 0.12, 0.40, Color(0.0, 0.15 * spd * w_step * wf, 0.17 * spd * w_step * slip_bias_r * berm_clay * (0.30 + 0.70 * pen_r), 1.0))
				_stamp(p - perp * 0.88 - fwd * 0.12, 0.40, Color(0.0, 0.15 * spd * w_step * wf, 0.17 * spd * w_step * slip_bias_l * berm_clay * (0.30 + 0.70 * pen_l), 1.0))
			if wf > 0.08:
				for side: float in [-1.05, 1.05]:
					_stamp(p1 + perp * side - fwd * 0.52, 0.72, Color(0.0, 0.25 * spd * wf, 0.0, 1.0))

		# 3) Fallback API cũ
		for st in _legacy:
			var p: Vector2 = st.p
			var ang: float = st.ang
			var fwd := Vector2(cos(ang), sin(ang))
			var perp := Vector2(-fwd.y, fwd.x)
			if st.loai == "bo":
				for side: float in [-0.46, 0.46]:
					for fb: float in [-0.45, 0.45]:
						_stamp(p + perp * side + fwd * fb, 0.28, Color(0.25, 0.30, 0.0, 1.0))
			else:
				for r in range(-3, 4):
					_stamp(p + perp * (r * 0.22), 0.22, Color(0.25, 0.28, 0.0, 1.0))
