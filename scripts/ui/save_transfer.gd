class_name SaveTransfer
extends RefCounted
## Export and import of save files: browser download/upload on web, file dialogs on desktop.

static var _web_callback: JavaScriptObject = null


static func export_slot(parent: Node, slot: int) -> void:
	var hero: CharacterData = SaveManager.load_slot(slot)
	if hero == null:
		return
	var text: String = SaveManager.encode(hero)
	var file_name: String = "aurora_wood_%s.json" % hero.name.validate_filename().to_lower()
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(), file_name, "application/json")
		return
	var dialog: FileDialog = _dialog(parent, FileDialog.FILE_MODE_SAVE_FILE)
	dialog.current_file = file_name
	dialog.file_selected.connect(func(path: String) -> void:
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			Game.toast("Could not write that file")
			return
		file.store_string(text))


static func import_slot(parent: Node, slot: int, done: Callable) -> void:
	var finish: Callable = func(text: String) -> void: done.call(SaveManager.import_text(slot, text))
	if OS.has_feature("web"):
		_web_callback = JavaScriptBridge.create_callback(func(args: Array) -> void: finish.call(str(args[0])))
		JavaScriptBridge.get_interface("window").auroraImport = _web_callback
		JavaScriptBridge.eval("""
			(() => {
				const input = document.createElement('input');
				input.type = 'file';
				input.accept = '.json,application/json';
				input.onchange = () => { if (input.files[0]) input.files[0].text().then((t) => window.auroraImport(t)); };
				input.click();
			})();
		""", true)
		return
	var dialog: FileDialog = _dialog(parent, FileDialog.FILE_MODE_OPEN_FILE)
	dialog.file_selected.connect(func(path: String) -> void: finish.call(FileAccess.get_file_as_string(path)))


static func _dialog(parent: Node, mode: FileDialog.FileMode) -> FileDialog:
	var dialog: FileDialog = FileDialog.new()
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = mode
	dialog.use_native_dialog = not Settings.using_gamepad  # a pad cannot drive the system's own dialog
	dialog.filters = ["*.json;Aurora Wood save"]
	parent.add_child(dialog)
	dialog.popup_centered(Vector2i(800, 520))
	return dialog
