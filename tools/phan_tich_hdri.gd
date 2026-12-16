extends SceneTree
## Phân tích HDRI bầu trời: tìm hướng mặt trời và độ sáng nền trời, ghi ra hdri.json.
## Chạy: tools/bin/godot --headless --path game --script ../tools/phan_tich_hdri.gd
## Ánh xạ panorama giống Godot: u = atan(x, -z) / 2π, v = acos(y) / π.

const THU_MUC := "res://assets/map/bau_troi/"


func _init() -> void:
	var ket_qua := {}
	for ten in DirAccess.get_files_at(THU_MUC):
		if not ten.ends_with(".hdr"):
			continue
		var img := Image.load_from_file(ProjectSettings.globalize_path(THU_MUC + ten))
		if img == null:
			push_error("Không đọc được " + ten)
			continue
		img.convert(Image.FORMAT_RGBF)
		img.resize(1024, 512, Image.INTERPOLATE_BILINEAR)
		var w := img.get_width()
		var h := img.get_height()
		# 1) Pixel sáng nhất = mặt trời.
		var max_l := -1.0
		var sun_uv := Vector2.ZERO
		for y in h / 2 + 8:
			for x in w:
				var c := img.get_pixel(x, y)
				var l := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
				if l > max_l:
					max_l = l
					sun_uv = Vector2((x + 0.5) / w, (y + 0.5) / h)
		var phi := sun_uv.x * TAU
		var cao := PI * 0.5 - sun_uv.y * PI
		var sun_dir := Vector3(cos(cao) * sin(phi), sin(cao), -cos(cao) * cos(phi))
		# 2) Độ sáng trung bình nền trời (cao > 8°, cách mặt trời > 25°).
		var tong := Color(0, 0, 0)
		var dem := 0.0
		for y in range(0, h / 2, 2):
			var theta := (y + 0.5) / h * PI
			if PI * 0.5 - theta < deg_to_rad(8.0):
				continue
			for x in range(0, w, 2):
				var ph := (x + 0.5) / w * TAU
				var d := Vector3(sin(theta) * sin(ph), cos(theta), -sin(theta) * cos(ph))
				if d.dot(sun_dir) > cos(deg_to_rad(25.0)):
					continue
				var c := img.get_pixel(x, y)
				var wgt := sin(theta)
				tong += c * wgt
				dem += wgt
		tong /= dem
		var l_troi := tong.r * 0.2126 + tong.g * 0.7152 + tong.b * 0.0722
		ket_qua[ten] = {
			"phi": phi, "cao": cao, "cao_do": rad_to_deg(cao),
			"sang_troi": l_troi, "mau_troi": [tong.r, tong.g, tong.b], "sang_mat_troi": max_l,
		}
		print("%s: mặt trời phi=%.1f° cao=%.1f°, nền trời L=%.3f" % [ten, rad_to_deg(phi), rad_to_deg(cao), l_troi])
	var f := FileAccess.open(THU_MUC + "hdri.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(ket_qua, "\t"))
	f.close()
	quit()
