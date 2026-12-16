extends Node
## Vết lún mẫu để xem trước shader bùn khi chưa có hệ vẽ vết động (SubViewport).
## Vẽ vào một ảnh R8 phủ toàn ruộng: hai làn đua dọc trục X, mỗi làn có rãnh bừa (răng bừa
## cày thành luống) + dấu chân của đôi bò chạy phía trước, kèm vết trượt bùn.
## Khi hệ vết động xong thì thay texture "vet_lun" bằng ViewportTexture là xong.

@export var ruong: MeshInstance3D
@export var px_moi_met := 20.0

var _img: Image
var _rng := RandomNumberGenerator.new()
var _rect := Rect2(-75, -30, 150, 60)


func _ready() -> void:
	_rng.seed = 3
	var w := int(_rect.size.x * px_moi_met)
	var h := int(_rect.size.y * px_moi_met)
	_img = Image.create(w, h, false, Image.FORMAT_L8)
	for lan_z in [-7.0, 7.0]:
		_ve_lan(lan_z)
	var tex := ImageTexture.create_from_image(_img)
	var mat := ruong.mesh.surface_get_material(0) as ShaderMaterial
	mat.set_shader_parameter("vet_lun", tex)
	mat.set_shader_parameter("vet_lun_rect", Vector4(_rect.position.x, _rect.position.y, _rect.size.x, _rect.size.y))


func _ve_lan(z0: float) -> void:
	# Đường đi lượn nhẹ như bò thật: z theo từng cột pixel.
	var w := _img.get_width()
	var duong := PackedFloat32Array()
	duong.resize(w)
	var z := z0
	var huong := 0.0
	for xi in w:
		huong = clampf(huong + _rng.randf_range(-0.004, 0.004), -0.1, 0.1)
		z = clampf(z + huong / px_moi_met, z0 - 0.8, z0 + 0.8)
		duong[xi] = z
	# Bừa rộng ~1.9 m, 7 răng: lòng rãnh lún + luống do răng bừa cày.
	var nua := int(1.5 * px_moi_met)
	for xi in range(int(5 * px_moi_met), w - int(5 * px_moi_met)):
		var zc := (duong[xi] - _rect.position.y) * px_moi_met
		for yi in range(maxi(int(zc) - nua, 0), mini(int(zc) + nua, _img.get_height() - 1)):
			var dz := (yi - zc) / px_moi_met
			# Lòng lane bị bò giẫm + bừa kéo rộng ~2.8 m, sâu nhất ở giữa.
			var v := 0.32 * (1.0 - smoothstep(0.7, 1.4, absf(dz)))
			for r in 7:
				var d := absf(dz - (r - 3) * 0.27) / 0.075
				if d < 1.0:
					v = maxf(v, 0.55 * (1.0 - d * d))
			if v > _img.get_pixel(xi, yi).r:
				_img.set_pixel(xi, yi, Color(v, v, v))
	# Dấu chân: 2 con bò song song cách nhau ~1.2 m, bước ~0.9 m, móng chẻ đôi.
	for con in [-0.6, 0.6]:
		var xx := -68.0 + _rng.randf_range(0, 0.5)
		while xx < 70.0:
			var zc: float = duong[clampi(int((xx - _rect.position.x) * px_moi_met), 0, w - 1)]
			for chan in [[-0.16, 0.0], [0.16, 0.45]]:
				var p := Vector2(xx + chan[1], zc + con + chan[0] + _rng.randf_range(-0.05, 0.05))
				var sau := _rng.randf_range(0.6, 1.0)
				_dap(p + Vector2(0, -0.035), 0.05, sau)
				_dap(p + Vector2(0, 0.035), 0.05, sau)
				if _rng.randf() < 0.12:   # trượt chân: vệt kéo dài
					for k in 6:
						_dap(p + Vector2(k * 0.06, 0), 0.06, sau * 0.7)
			xx += _rng.randf_range(0.8, 1.0)


## Đóng dấu hình tròn mềm (bán kính mét), lấy max để vết sâu không bị ghi đè.
func _dap(p: Vector2, ban_kinh: float, sau: float) -> void:
	var c := (p - _rect.position) * px_moi_met
	var r := ban_kinh * px_moi_met
	var x0 := maxi(int(c.x - r), 0)
	var x1 := mini(int(c.x + r) + 1, _img.get_width() - 1)
	var y0 := maxi(int(c.y - r), 0)
	var y1 := mini(int(c.y + r) + 1, _img.get_height() - 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(x - c.x, y - c.y).length() / maxf(r, 0.5)
			if d >= 1.0:
				continue
			var v := sau * (1.0 - d * d)
			if v > _img.get_pixel(x, y).r:
				_img.set_pixel(x, y, Color(v, v, v))
