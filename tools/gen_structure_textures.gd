extends SceneTree
## 구조물 결 텍스처를 만들어 assets/textures/structure/에 저장한다(게임 시작 때 만드는 시간을 없앤다).
##   godot --headless --script res://tools/gen_structure_textures.gd


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/textures/structure"))
	for k in StructureTextures.KINDS:
		var t0 := Time.get_ticks_msec()
		var img := StructureTextures.make_image(k)
		var path := StructureTextures.path_of(k)
		img.save_png(path)
		print("저장: ", path, " (", Time.get_ticks_msec() - t0, "ms)")
	quit()
