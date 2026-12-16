extends SceneTree
## Sinh trước toàn bộ mesh thủ tục (chạy: godot --headless --path game --script res://scripts/tao_hinh/tao_truoc.gd)


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	KhoAsset.mesh_bo()
	KhoAsset.mesh_nai()
	KhoAsset.mesh_khan_gia("nam")
	KhoAsset.mesh_khan_gia("nu")
	print("[tao_truoc] xong sau %d ms" % (Time.get_ticks_msec() - t0))
	quit()
