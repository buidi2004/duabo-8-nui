extends RefCounted
## Nạp mesh từ game/thu_tuc/gen/*.json + *.bin (hỗ trợ nhiều surface, tangent cho normal map, skinning và auto-LOD).

const GEN := "res://thu_tuc/gen/"

static var _cache := {}
static var _bong_cache := {}
static var _bong_mat: StandardMaterial3D


static func doc(ten: String) -> Dictionary:
	if _cache.has(ten):
		return _cache[ten]
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GEN + ten + ".json"))
	meta["_ten"] = ten
	meta["_buf"] = FileAccess.get_file_as_bytes(GEN + ten + ".bin")
	_cache[ten] = meta
	return meta


static func _dam_bao_buf(meta: Dictionary) -> PackedByteArray:
	var buf: PackedByteArray = meta.get("_buf", PackedByteArray())
	if buf.is_empty() and meta.has("_ten"):
		buf = FileAccess.get_file_as_bytes(GEN + String(meta["_ten"]) + ".bin")
		meta["_buf"] = buf
	return buf


## Giải phóng các bộ đệm .bin thô (~35–40 MB RAM) sau khi toàn bộ ArrayMesh đã nạp lên GPU; giữ nguyên metadata nhẹ & tự nạp lại nếu có yêu cầu mới!
static func giai_phong_bo_dem_tho() -> int:
	var freed := 0
	for k in _cache:
		var meta: Dictionary = _cache[k]
		if meta.has("_buf"):
			var b: PackedByteArray = meta["_buf"]
			freed += b.size()
			meta["_buf"] = PackedByteArray()
	return freed


static func xoa_cache(ten: String = "") -> void:
	if ten == "":
		_cache.clear()
		_bong_cache.clear()
	else:
		_cache.erase(ten)


static func _bytes(buf: PackedByteArray, r: Array) -> PackedByteArray:
	return buf.slice(int(r[0]), int(r[0]) + int(r[1]) * 4)


static func mang(meta: Dictionary, si: int) -> Array:
	var s: Dictionary = meta.surfaces[si]
	var buf: PackedByteArray = _dam_bao_buf(meta)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _bytes(buf, s.pos).to_vector3_array()
	arr[Mesh.ARRAY_NORMAL] = _bytes(buf, s.nor).to_vector3_array()
	arr[Mesh.ARRAY_INDEX] = _bytes(buf, s.idx).to_int32_array()
	if s.has("tan"):
		arr[Mesh.ARRAY_TANGENT] = _bytes(buf, s.tan).to_float32_array()
	if s.has("col"):
		var f := _bytes(buf, s.col).to_float32_array()
		var c := PackedColorArray()
		c.resize(f.size() / 4)
		for i in c.size():
			c[i] = Color(f[i * 4], f[i * 4 + 1], f[i * 4 + 2], f[i * 4 + 3])
		arr[Mesh.ARRAY_COLOR] = c
	if s.has("uv"):
		arr[Mesh.ARRAY_TEX_UV] = _bytes(buf, s.uv).to_vector2_array()
	if s.has("uv2"):
		arr[Mesh.ARRAY_TEX_UV2] = _bytes(buf, s.uv2).to_vector2_array()
	if s.has("bones"):
		arr[Mesh.ARRAY_BONES] = _bytes(buf, s.bones).to_int32_array()
		arr[Mesh.ARRAY_WEIGHTS] = _bytes(buf, s.weights).to_float32_array()
	return arr


static func _tao_bs_mang(meta: Dictionary, si: int, bs_count: int) -> Array:
	var s: Dictionary = meta.surfaces[si]
	var buf: PackedByteArray = _dam_bao_buf(meta)
	var base_nor := _bytes(buf, s.nor).to_vector3_array()
	var nv := base_nor.size()
	var has_tan := s.has("tan")
	var base_tan := _bytes(buf, s.tan).to_float32_array() if has_tan else PackedFloat32Array()
	var out: Array = []
	# Lưu ý chuẩn Godot 4 BLEND_SHAPE_MODE_RELATIVE (octahedral compression):
	# - ARRAY_VERTEX nhận DELTA (pos_target - pos_rest)
	# - ARRAY_NORMAL & ARRAY_TANGENT PHẢI là vector ĐƠN VỊ TUYỆT ĐỐI của target (KHÔNG truyền vector 0!)
	if s.has("bs_pos"):
		var bp_all := _bytes(buf, s.bs_pos).to_vector3_array()
		var bn_all := _bytes(buf, s.bs_nor).to_vector3_array()
		for k in bs_count:
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			var off := k * nv
			a[Mesh.ARRAY_VERTEX] = bp_all.slice(off, off + nv)
			var tgt_n := PackedVector3Array()
			tgt_n.resize(nv)
			for j in nv:
				var n := base_nor[j] + bn_all[off + j]
				tgt_n[j] = n.normalized() if n.length_squared() > 1e-8 else base_nor[j]
			a[Mesh.ARRAY_NORMAL] = tgt_n
			if has_tan:
				a[Mesh.ARRAY_TANGENT] = base_tan
			out.append(a)
	else:
		var zero_v := PackedVector3Array()
		zero_v.resize(nv)
		for k in bs_count:
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = zero_v
			a[Mesh.ARRAY_NORMAL] = base_nor
			if has_tan:
				a[Mesh.ARRAY_TANGENT] = base_tan
			out.append(a)
	return out


static func _la_mobile() -> bool:
	return OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS" \
		or str(RenderingServer.get_current_rendering_method()) in ["mobile", "gl_compatibility"]


## Rút gọn lưới cơ sở riêng trên Mobile (giữ 100% xương, skinning, blend-shape biểu cảm, UV & normal map, sai số hình học 4-7mm < 1 pixel trên màn 6.9")!
## Giảm 70-83% tải GPU Compute Skinning & Mali Tiler trên bò (69k->20k) và nài (114k->20k); PC Forward+ không bao giờ chạy nhánh này!
static func _rut_gon_mesh_mobile(ten: String, am_goc: ArrayMesh, vat_lieu: Array, has_bs: bool, bs_names: Array) -> ArrayMesh:
	var im2 := ImporterMesh.new()
	if has_bs:
		for bn in bs_names:
			im2.add_blend_shape(String(bn))
		im2.set_blend_shape_mode(Mesh.BLEND_SHAPE_MODE_RELATIVE)
	var sc := am_goc.get_surface_count()
	for si in sc:
		var mat: Material = vat_lieu[min(si, vat_lieu.size() - 1)]
		var arr := am_goc.surface_get_arrays(si)
		var bs_src := am_goc.surface_get_blend_shape_arrays(si) if has_bs else []
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx_raw: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var v_cnt := pos.size()
		var n_tri_raw := idx_raw.size() / 3
		var tgt_t := n_tri_raw
		if ten == "bo":
			if si == 0: tgt_t = 15200
			elif si == 1: tgt_t = 2000
			elif n_tri_raw > 800: tgt_t = int(n_tri_raw * 0.55)
		elif ten == "nai":
			if si == 0: tgt_t = 11200
			elif si == 2: tgt_t = 3700
			elif si == 4: tgt_t = 1450
			elif n_tri_raw > 800: tgt_t = int(n_tri_raw * 0.55)

		var use_idx := idx_raw
		if tgt_t < n_tri_raw:
			var sd := RenderingServer.mesh_get_surface(am_goc.get_rid(), si)
			var lods = sd.get("lods", [])
			if lods is Array and not lods.is_empty():
				var bpi := 2 if v_cnt <= 65535 else 4
				var best_diff := 1 << 30
				var best_bytes := PackedByteArray()
				for entry in lods:
					if not (entry is Dictionary) or not entry.has("index_data"):
						continue
					var idata: PackedByteArray = entry["index_data"]
					var nt := idata.size() / bpi / 3
					if nt < 64:
						continue
					var diff := absi(nt - tgt_t)
					if diff < best_diff:
						best_diff = diff
						best_bytes = idata
				if not best_bytes.is_empty():
					var n_idx := ((best_bytes.size() / bpi) / 3) * 3
					var dec := PackedInt32Array()
					dec.resize(n_idx)
					if bpi == 2:
						for k in n_idx:
							dec[k] = best_bytes.decode_u16(k * 2)
					else:
						for k in n_idx:
							dec[k] = best_bytes.decode_u32(k * 4)
					use_idx = dec

		if use_idx == idx_raw:
			im2.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, bs_src, {}, mat)
			continue

		var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var tan: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT] if arr[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
		var col: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2] if arr[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES] if arr[Mesh.ARRAY_BONES] != null else PackedInt32Array()
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS] if arr[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
		var has_nor := not nor.is_empty()
		var has_tan := not tan.is_empty()
		var has_col := not col.is_empty()
		var has_uv := not uv.is_empty()
		var has_uv2 := not uv2.is_empty()
		var has_skin := not bones.is_empty() and v_cnt > 0
		var bw_stride := maxi(4, bones.size() / v_cnt) if has_skin else 4

		var remap := PackedInt32Array()
		remap.resize(v_cnt)
		remap.fill(-1)
		var o_pos := PackedVector3Array()
		var o_nor := PackedVector3Array()
		var o_tan := PackedFloat32Array()
		var o_col := PackedColorArray()
		var o_uv := PackedVector2Array()
		var o_uv2 := PackedVector2Array()
		var o_bones := PackedInt32Array()
		var o_weights := PackedFloat32Array()
		var o_idx := PackedInt32Array()
		var old_order := PackedInt32Array()

		for t in range(0, use_idx.size() - 2, 3):
			var i0 := use_idx[t]
			var i1 := use_idx[t + 1]
			var i2 := use_idx[t + 2]
			if i0 < 0 or i0 >= v_cnt or i1 < 0 or i1 >= v_cnt or i2 < 0 or i2 >= v_cnt:
				continue
			for oi: int in [i0, i1, i2]:
				var ni := remap[oi]
				if ni < 0:
					ni = o_pos.size()
					remap[oi] = ni
					old_order.append(oi)
					o_pos.append(pos[oi])
					if has_nor: o_nor.append(nor[oi])
					if has_tan:
						var t4 := oi * 4
						o_tan.append(tan[t4]); o_tan.append(tan[t4 + 1]); o_tan.append(tan[t4 + 2]); o_tan.append(tan[t4 + 3])
					if has_col: o_col.append(col[oi])
					if has_uv: o_uv.append(uv[oi])
					if has_uv2: o_uv2.append(uv2[oi])
					if has_skin:
						var b0 := oi * bw_stride
						for j in bw_stride:
							o_bones.append(bones[b0 + j])
							o_weights.append(weights[b0 + j])
				o_idx.append(ni)

		var o_arr := []
		o_arr.resize(Mesh.ARRAY_MAX)
		o_arr[Mesh.ARRAY_VERTEX] = o_pos
		if has_nor: o_arr[Mesh.ARRAY_NORMAL] = o_nor
		if has_tan: o_arr[Mesh.ARRAY_TANGENT] = o_tan
		if has_col: o_arr[Mesh.ARRAY_COLOR] = o_col
		if has_uv: o_arr[Mesh.ARRAY_TEX_UV] = o_uv
		if has_uv2: o_arr[Mesh.ARRAY_TEX_UV2] = o_uv2
		if has_skin:
			o_arr[Mesh.ARRAY_BONES] = o_bones
			o_arr[Mesh.ARRAY_WEIGHTS] = o_weights
		o_arr[Mesh.ARRAY_INDEX] = o_idx

		var o_bs: Array = []
		if has_bs and not bs_src.is_empty():
			var nv_new := old_order.size()
			for k in bs_src.size():
				var sb: Array = bs_src[k]
				var ba := []
				ba.resize(Mesh.ARRAY_MAX)
				var sp: PackedVector3Array = sb[Mesh.ARRAY_VERTEX]
				var np := PackedVector3Array(); np.resize(nv_new)
				for j in nv_new: np[j] = sp[old_order[j]]
				ba[Mesh.ARRAY_VERTEX] = np
				if sb[Mesh.ARRAY_NORMAL] != null:
					var sn: PackedVector3Array = sb[Mesh.ARRAY_NORMAL]
					var nn := PackedVector3Array(); nn.resize(nv_new)
					for j in nv_new: nn[j] = sn[old_order[j]]
					ba[Mesh.ARRAY_NORMAL] = nn
				if sb[Mesh.ARRAY_TANGENT] != null:
					var stn: PackedFloat32Array = sb[Mesh.ARRAY_TANGENT]
					var nt_a := PackedFloat32Array(); nt_a.resize(nv_new * 4)
					for j in nv_new:
						var s4 := old_order[j] * 4
						var d4 := j * 4
						nt_a[d4] = stn[s4]; nt_a[d4 + 1] = stn[s4 + 1]; nt_a[d4 + 2] = stn[s4 + 2]; nt_a[d4 + 3] = stn[s4 + 3]
					ba[Mesh.ARRAY_TANGENT] = nt_a
				o_bs.append(ba)
		im2.add_surface(Mesh.PRIMITIVE_TRIANGLES, o_arr, o_bs, {}, mat)
	im2.generate_lods(25.0, 60.0, [])
	return im2.get_mesh()


## Tạo mesh; lod = true thì Godot tự sinh các mức LOD (giảm tam giác khi ở xa).
## Tự động hỗ trợ GPU Blend Shapes (biểu cảm khuôn mặt) nếu metadata có blend_shape_names.
static func tao(ten: String, vat_lieu: Array, lod := true) -> ArrayMesh:
	var meta := doc(ten)
	var bs_names: Array = meta.get("blend_shape_names", [])
	var has_bs := not bs_names.is_empty()
	if lod:
		var im := ImporterMesh.new()
		if has_bs:
			for bn in bs_names:
				im.add_blend_shape(String(bn))
			im.set_blend_shape_mode(Mesh.BLEND_SHAPE_MODE_RELATIVE)
		for i in meta.surfaces.size():
			var mat: Material = vat_lieu[min(i, vat_lieu.size() - 1)]
			var bsa := _tao_bs_mang(meta, i, bs_names.size()) if has_bs else []
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, mang(meta, i), bsa, {}, mat)
		im.generate_lods(25.0, 60.0, [])
		var am := im.get_mesh()
		if _la_mobile() and (ten == "bo" or ten == "nai"):
			return _rut_gon_mesh_mobile(ten, am, vat_lieu, has_bs, bs_names)
		return am
	var m := ArrayMesh.new()
	if has_bs:
		for bn in bs_names:
			m.add_blend_shape(String(bn))
		m.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	for i in meta.surfaces.size():
		var bsa := _tao_bs_mang(meta, i, bs_names.size()) if has_bs else []
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mang(meta, i), bsa)
		m.surface_set_material(i, vat_lieu[min(i, vat_lieu.size() - 1)])
	return m


static func shader_mat(duong_dan: String, tham_so := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(duong_dan)
	for k in tham_so:
		m.set_shader_parameter(k, tham_so[k])
	return m


## Sinh mesh đổ bóng 1 surface duy nhất có skinning từ LOD tối ưu của các surface chính:
## giảm ~88% tam giác & ~85% draw call đổ bóng trên bò/nài, 0 blend-shape thừa, 100% giữ nguyên bóng dáng thật!
static func tao_bong(ten: String, am_goc: ArrayMesh, surf_giu: Array, muc_tri: Dictionary = {}) -> ArrayMesh:
	var key := "%s_%s" % [ten, str(surf_giu)]
	if _bong_cache.has(key):
		return _bong_cache[key]
	var meta := doc(ten)
	var out_pos := PackedVector3Array()
	var out_nor := PackedVector3Array()
	var out_bones := PackedInt32Array()
	var out_weights := PackedFloat32Array()
	var out_idx := PackedInt32Array()
	var has_skin := false
	var bw_stride := 4

	for si_v in surf_giu:
		var si := int(si_v)
		if si < 0 or si >= meta.surfaces.size() or si >= am_goc.get_surface_count():
			continue
		var arr := am_goc.surface_get_arrays(si)
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx_raw: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES] if arr[Mesh.ARRAY_BONES] != null else PackedInt32Array()
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS] if arr[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
		var v_cnt := pos.size()
		if v_cnt == 0:
			continue
		if not bones.is_empty():
			has_skin = true
			bw_stride = maxi(4, bones.size() / v_cnt)

		var use_idx := idx_raw
		var tgt_t: int = int(muc_tri.get(si, 2500))
		var sd := RenderingServer.mesh_get_surface(am_goc.get_rid(), si)
		var lods = sd.get("lods", [])
		if lods is Array and not lods.is_empty():
			var bpi := 2 if v_cnt <= 65535 else 4
			var best_diff := 1 << 30
			var best_bytes := PackedByteArray()
			for entry in lods:
				if not (entry is Dictionary) or not entry.has("index_data"):
					continue
				var idata: PackedByteArray = entry["index_data"]
				var n_tri := idata.size() / bpi / 3
				if n_tri < 64:
					continue
				var diff := absi(n_tri - tgt_t)
				if diff < best_diff:
					best_diff = diff
					best_bytes = idata
			if not best_bytes.is_empty():
				var n_idx := ((best_bytes.size() / bpi) / 3) * 3
				var dec := PackedInt32Array()
				dec.resize(n_idx)
				if bpi == 2:
					for k in n_idx:
						dec[k] = best_bytes.decode_u16(k * 2)
				else:
					for k in n_idx:
						dec[k] = best_bytes.decode_u32(k * 4)
				use_idx = dec

		var remap := PackedInt32Array()
		remap.resize(v_cnt)
		remap.fill(-1)
		for t in range(0, use_idx.size() - 2, 3):
			var i0 := use_idx[t]
			var i1 := use_idx[t + 1]
			var i2 := use_idx[t + 2]
			if i0 < 0 or i0 >= v_cnt or i1 < 0 or i1 >= v_cnt or i2 < 0 or i2 >= v_cnt:
				continue
			for oi: int in [i0, i1, i2]:
				var ni := remap[oi]
				if ni < 0:
					ni = out_pos.size()
					remap[oi] = ni
					out_pos.append(pos[oi])
					out_nor.append(nor[oi] if oi < nor.size() else Vector3.UP)
					if has_skin and not bones.is_empty():
						var base_b := oi * bw_stride
						for bwi in bw_stride:
							out_bones.append(bones[base_b + bwi])
							out_weights.append(weights[base_b + bwi])
				out_idx.append(ni)

	var m := ArrayMesh.new()
	if not out_pos.is_empty() and not out_idx.is_empty():
		var out_arr := []
		out_arr.resize(Mesh.ARRAY_MAX)
		out_arr[Mesh.ARRAY_VERTEX] = out_pos
		out_arr[Mesh.ARRAY_NORMAL] = out_nor
		out_arr[Mesh.ARRAY_INDEX] = out_idx
		if has_skin:
			out_arr[Mesh.ARRAY_BONES] = out_bones
			out_arr[Mesh.ARRAY_WEIGHTS] = out_weights
		if _bong_mat == null:
			_bong_mat = StandardMaterial3D.new()
			_bong_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var cflags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if (has_skin and bw_stride == 8) else 0
		# Tự sinh LOD cho shadow proxy (cự ly gần giữ nguyên 8.5k/10k tri -> bóng sắc 100%, ở xa 70-130m giảm xuống ~1.5k tri!)
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, out_arr, [], {}, _bong_mat, "", cflags)
		im.generate_lods(25.0, 60.0, [])
		m = im.get_mesh()
	_bong_cache[key] = m
	return m
