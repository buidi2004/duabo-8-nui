extends SceneTree
## Nhập lại CHỈ dữ liệu heightmap / control / color vào Terrain3D (terrain3d_data/*.res)
## mà GIỮ NGUYÊN 100% file terrain3d_assets.tres & terrain3d_material.tres đã tinh chỉnh!
## Chạy: tools/bin/godot --headless --path game --script res://scripts/ban_do/cap_nhat_heightmap.gd

const DIR := "res://assets/map/dia_hinh/"
const DATA_DIR := DIR + "terrain3d_data"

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
	_nhap()
	return true


func _doc_r32(path: String, n: int) -> Image:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f, "Không mở được " + path)
	var buf := f.get_buffer(n * n * 4)
	return Image.create_from_data(n, n, false, Image.FORMAT_RF, buf)


func _nhap() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "ban_do.json"))
	var half := int(meta.gan.half)
	var n := half * 2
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
	print("Đã cập nhật ", DirAccess.get_files_at(DATA_DIR).size(), " region vào ", DATA_DIR)
	print("Kiểm tra cao độ: tâm=(0,0)=", _terrain.data.get_height(Vector3(0, 0, 0)),
		" | nhà NE=(49,-49)=", _terrain.data.get_height(Vector3(49, 0, -49)),
		" | bờ Nam=(0,32)=", _terrain.data.get_height(Vector3(0, 0, 32)))
