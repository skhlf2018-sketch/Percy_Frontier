extends SceneTree
## 세디아(사막) 결 텍스처를 만들어 assets/textures/desert/에 저장한다(게임 시작 때 만드는 시간을 없앤다).
##   godot --headless --script res://tools/gen_desert_textures.gd


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/textures/desert"))
	for k in DesertTextures.KINDS:
		var img := DesertTextures.make_image(k)
		var path := DesertTextures.path_of(k)
		img.save_png(path)
		print("저장: ", path)
	quit()
