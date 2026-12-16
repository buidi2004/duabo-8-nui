extends SceneTree
## Nhập địa hình vùng gần (3x3 km @1 m) vào Terrain3D và lưu dữ liệu + bộ texture.
## Chạy (sau khi đã chạy tools/map/sinh_ban_do.py và godot --import):
##   tools/bin/godot --headless --path game --script res://scripts/ban_do/nhap_dia_hinh.gd

const DIR := "res://assets/map/dia_hinh/"
const DATA_DIR := DIR + "terrain3d_data"
const LOPS := ["bun_uot", "dat_bo", "co", "da_granite", "dat_rung", "dat_do", "bun_kho"]
# uv_scale: số lần lặp / mét (texture Poly Haven 2K ~ 2-4 m)
const UV := [0.32, 0.28, 0.4, 0.09, 0.22, 0.25, 0.3]
const NORMAL_DEPTH := [1.0, 1.0, 0.8, 1.2, 1.0, 1.0, 1.0]

var _frame := 0
var _terrain: Node3D


func _initialize() -> void:
	_terrain = ClassDB.instantiate("Terrain3D")
	_terrain.name = "Terrain3D"
	root.add_child(_terrain)


func _process(_d: float) -> bool:
	_frame += 1
	if _frame < 3:
		return false
	_dung()
	return true


func _doc_r32(path: String, n: int) -> Image:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f, "Không mở được " + path)
	var buf := f.get_buffer(n * n * 4)
	return Image.create_from_data(n, n, false, Image.FORMAT_RF, buf)


func _dung() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "ban_do.json"))
	var half := int(meta.gan.half)
	var n := half * 2
	print("Terrain3D: vùng gần %d x %d m" % [n, n])

	# --- texture ---
	var assets = ClassDB.instantiate("Terrain3DAssets")
	for i in LOPS.size():
		var ta = ClassDB.instantiate("Terrain3DTextureAsset")
		ta.name = LOPS[i]
		ta.id = i
		ta.albedo_texture = load(DIR + "tex/%d_%s_albedo_height.png" % [i, LOPS[i]])
		ta.normal_texture = load(DIR + "tex/%d_%s_normal_rough.png" % [i, LOPS[i]])
		ta.uv_scale = UV[i]
		ta.normal_depth = NORMAL_DEPTH[i]
		ta.detiling_rotation = 0.25
		ta.detiling_shift = 0.25
		if LOPS[i] == "bun_uot":
			ta.roughness = -0.25
		assets.set_texture_asset(i, ta)
	ResourceSaver.save(assets, DIR + "terrain3d_assets.tres")

	var mat = ClassDB.instantiate("Terrain3DMaterial")
	mat.world_background = 0          # NONE: ngoài vùng gần là mesh nền xa
	mat.auto_shader_enabled = false
	mat.macro_variation_enabled = true
	mat.dual_scaling_enabled = false
	ResourceSaver.save(mat, DIR + "terrain3d_material.tres")

	# --- dữ liệu độ cao / control / màu ---
	_terrain.set("region_size", 512)
	_terrain.vertex_spacing = 1.0
	var h := _doc_r32(DIR + "nguon/gan_height.r32", n)
	var c := _doc_r32(DIR + "nguon/gan_control.r32", n)
	var col := Image.load_from_file(ProjectSettings.globalize_path(DIR + "nguon/gan_color.png"))
	col.convert(Image.FORMAT_RGBA8)
	_terrain.data.import_images([h, c, col], Vector3(-half, 0, -half), 0.0, 1.0)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DATA_DIR))
	for f in DirAccess.get_files_at(DATA_DIR):
		if f.ends_with(".res"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(DATA_DIR + "/" + f))
	_terrain.data.save_directory(DATA_DIR)
	print("Đã lưu ", DirAccess.get_files_at(DATA_DIR).size(), " region vào ", DATA_DIR)
	print("Độ cao thử tại tâm sân: ", _terrain.data.get_height(Vector3(0, 0, 0)),
		"  tại (300,0,300): ", _terrain.data.get_height(Vector3(300, 0, 300)))
