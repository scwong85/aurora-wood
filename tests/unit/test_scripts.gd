extends GutTest
## Every project script must compile, including ones no other test touches.


func test_all_scripts_compile() -> void:
	var folders: Array[String] = ["res://scripts"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for sub: String in DirAccess.get_directories_at(folder):
			folders.append(folder + "/" + sub)
		for file: String in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				var script: GDScript = load(folder + "/" + file)
				assert_true(script != null and script.can_instantiate(), folder + "/" + file)
