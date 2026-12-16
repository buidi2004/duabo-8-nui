extends SceneTree
## Nướng (pre-bake) địa hình nền xa toàn vùng Bảy Núi (~31x40 km từ SRTM) thành 16 mảng ArrayMesh (4x4)
## để cắt góc nhìn (frustum culling) trên GTX 1650 và tải tức thì.
## Chạy: tools/bin/godot --headless --path game --script res://scripts/ban_do/nuong_luoi_xa.gd

const DIR := "res://assets/map/dia_hinh/"
const OUT_DIR := DIR + "luoi_xa/"
const STRIDE := 4        # ~75 m/đỉnh -> nét toàn bộ dãy Núi Cấm, Núi Cô Tô, Núi Dài
const GRID := 4          # 4x4 = 16 mảnh


func _initialize() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "ban_do.json"))
	var xa: Dictionary = meta.xa
	var w := int(xa.w)
	var h := int(xa.h)
	var m_px := float(xa.m_px)
	var ox := float(xa.ox)
	var oz := float(xa.oz)
	var half := float(meta.gan.half)

	var f := FileAccess.open(DIR + "xa_height.r32", FileAccess.READ)
	assert(f, "Thiếu xa_height.r32")
	var raw := f.get_buffer(w * h * 4).to_float32_array()
	f.close()

	# Lưới lấy mẫu đều (bảo đảm khớp mép tuyệt đối giữa 16 mảnh)
	var xs := PackedInt32Array()
	var ys := PackedInt32Array()
	var x := 0
	while x < w - 1:
		xs.append(x)
		x += STRIDE
	xs.append(w - 1)
	var y := 0
	while y < h - 1:
		ys.append(y)
		y += STRIDE
	ys.append(h - 1)

	var nx := xs.size()
	var ny := ys.size()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var total_tris := 0

	for cy in GRID:
		var y0 := int(floor(float(cy) * (ny - 1) / GRID))
		var y1 := int(floor(float(cy + 1) * (ny - 1) / GRID))
		for cx in GRID:
			var x0 := int(floor(float(cx) * (nx - 1) / GRID))
			var x1 := int(floor(float(cx + 1) * (nx - 1) / GRID))
			var cw := x1 - x0 + 1
			var ch := y1 - y0 + 1

			var verts := PackedVector3Array()
			var norms := PackedVector3Array()
			var uvs := PackedVector2Array()
			verts.resize(cw * ch)
			norms.resize(cw * ch)
			uvs.resize(cw * ch)

			for j in ch:
				var py := ys[y0 + j]
				var wz := oz + py * m_px
				var v_uv := float(py) / float(h - 1)
				for i in cw:
					var px := xs[x0 + i]
					var wx := ox + px * m_px
					var u_uv := float(px) / float(w - 1)
					var hv := raw[py * w + px]
					var idx := j * cw + i
					verts[idx] = Vector3(wx, hv, wz)
					uvs[idx] = Vector2(u_uv, v_uv)
					# pháp tuyến thô cho frustum & bóng (fragment dùng normal map xa chi tiết)
					var hl := raw[py * w + max(0, px - 1)]
					var hr := raw[py * w + min(w - 1, px + 1)]
					var hu := raw[max(0, py - 1) * w + px]
					var hd := raw[min(h - 1, py + 1) * w + px]
					norms[idx] = Vector3((hl - hr) / (2.0 * m_px), 1.0, (hu - hd) / (2.0 * m_px)).normalized()

			var inds := PackedInt32Array()
			for j in ch - 1:
				for i in cw - 1:
					var i00 := j * cw + i
					var i10 := i00 + 1
					var i01 := i00 + cw
					var i11 := i01 + 1
					# bỏ các ô nằm sâu hẳn bên trong vùng Terrain3D (tiết kiệm fillrate)
					var p0 := verts[i00]
					var p3 := verts[i11]
					if maxf(absf(p0.x), absf(p0.z)) < half - 140.0 and maxf(absf(p3.x), absf(p3.z)) < half - 140.0:
						continue
					inds.append(i00); inds.append(i10); inds.append(i11)
					inds.append(i00); inds.append(i11); inds.append(i01)

			if inds.is_empty():
				continue
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = verts
			arr[Mesh.ARRAY_NORMAL] = norms
			arr[Mesh.ARRAY_TEX_UV] = uvs
			arr[Mesh.ARRAY_INDEX] = inds

			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
			im.generate_lods(25.0, 60.0, [])
			var mesh := im.get_mesh()
			var out_p := OUT_DIR + "xa_%d_%d.res" % [cx, cy]
			ResourceSaver.save(mesh, out_p, ResourceSaver.FLAG_COMPRESS)
			total_tris += inds.size() / 3

	print("Đã nướng 16 mảnh địa hình xa (%d tam giác tổng) vào %s" % [total_tris, OUT_DIR])
	quit()
