extends SceneTree
## Xem thử nhân vật: godot --path game --script res://scripts/tao_hinh/xem_thu.gd -- <anh.png> <goc>

var _dem := 0
var _ra := "user://xem_thu.png"
var _bo: Bo
var _nai: NaiBo


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_ra = a[0]
	var goc := 0.6 if a.size() < 2 else float(a[1])
	var goc_nhin := Node3D.new()
	root.add_child(goc_nhin)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.6, 0.65)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.65, 0.7)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	we.environment = env
	goc_nhin.add_child(we)
	var l := DirectionalLight3D.new()
	l.rotation = Vector3(-0.7, 0.6, 0)
	l.light_energy = 2.2
	l.shadow_enabled = true
	goc_nhin.add_child(l)
	var san := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(20, 20)
	san.mesh = pm
	goc_nhin.add_child(san)
	_bo = Bo.new()
	_bo.mau_long = Color(0.82, 0.6, 0.36)
	goc_nhin.add_child(_bo)
	var bo2 := Bo.new()
	bo2.mau_long = Color(0.9, 0.87, 0.8)
	bo2.position = Vector3(-1.3, 0, 0)
	bo2.toc_do = 8.0
	goc_nhin.add_child(bo2)
	_nai = NaiBo.new()
	_nai.position = Vector3(1.4, 0, 0.3)
	goc_nhin.add_child(_nai)
	var cam := Camera3D.new()
	goc_nhin.add_child(cam)
	cam.look_at_from_position(Vector3(sin(goc) * 4.5, 1.3, cos(goc) * 4.5), Vector3(0, 0.85, -0.1))
	cam.fov = 50


func _process(_dt: float) -> bool:
	_dem += 1
	if _dem == 90:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(_ra)
		print("Da luu ", _ra)
		quit()
	return false
