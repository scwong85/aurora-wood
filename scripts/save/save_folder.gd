class_name SaveFolder
extends RefCounted
## The web version can keep its saves in a real folder. The browser asks the player for it once; after that every save
## also goes there as a file. The browser's own storage stays the first place, so a missing folder never stops a save.
## Browsers without this feature, such as Safari and Firefox, only have their own storage.

enum { OFF, WAITING, ASK, READY, LOST }

const FILES: String = "^(slot_\\d+|storage_[a-z]+)\\.json$"
## window.auroraFolder: remembers the folder in a small database of its own and writes one file after the other.
const PAGE: String = """
(() => {
	if (window.auroraFolder) { return; }
	const NAME = 'Aurora Wood', OURS = /^(slot_\\d+|storage_[a-z]+)\\.json$/;
	let folder = null, label = '', state = 'waiting', files = null, waiting = new Map(), busy = false, again = 0, visits = 0, problem = '';
	const kept = (mode, run) => new Promise((done, fail) => {
		const open = indexedDB.open('aurora_folder', 1);
		open.onupgradeneeded = () => open.result.createObjectStore('kept');
		open.onerror = () => fail(open.error);
		open.onsuccess = () => {
			const deal = open.result.transaction('kept', mode), ask = run(deal.objectStore('kept'));
			deal.oncomplete = () => { open.result.close(); done(ask.result); };
			deal.onerror = () => { open.result.close(); fail(deal.error); };
		};
	});
	const read = async () => {
		const found = {};
		for await (const [name, file] of folder.entries()) {
			if (file.kind === 'file' && OURS.test(name)) { found[name] = await (await file.getFile()).text(); }
		}
		return found;
	};
	const enter = async () => { waiting.clear(); files = await read(); visits += 1; state = 'ready'; };
	const flush = async () => {
		if (busy || !folder) { return; }
		busy = true;
		clearTimeout(again);
		while (waiting.size) {
			const [name, text] = waiting.entries().next().value;
			try {
				if (text === null) {
					await folder.removeEntry(name).catch((error) => { if (error.name !== 'NotFoundError') { throw error; } });
				} else {
					const out = await (await folder.getFileHandle(name, { create: true })).createWritable();
					await out.write(text);
					await out.close();
				}
				if (waiting.get(name) === text) { waiting.delete(name); }
				state = 'ready';
			} catch (error) {
				console.warn('Save folder:', error);
				state = 'lost';
				again = setTimeout(flush, 5000);
				break;
			}
		}
		busy = false;
	};
	window.auroraFolder = {
		possible: () => {
			try { return !!window.showDirectoryPicker && (window.self === window.top || !!window.top.location.href); } catch (error) { return false; }
		},
		start: async () => {
			try {
				const had = await kept('readonly', (store) => store.get('folder'));
				folder = had ? had.folder || had : null;  // 0.24.0 kept the folder alone
				label = had ? had.label || had.name : '';
				if (!folder) { state = 'off'; return; }
				if (await folder.queryPermission({ mode: 'readwrite' }) !== 'granted') { state = 'ask'; return; }
				await enter();
			} catch (error) { console.warn('Save folder:', error); state = folder ? 'ask' : 'off'; }
		},
		resume: async () => {
			state = 'waiting';
			try {
				problem = '';
				if (await folder.requestPermission({ mode: 'readwrite' }) !== 'granted') { problem = 'closed'; state = 'ask'; return; }
				await enter();
			} catch (error) { console.warn('Save folder:', error); problem = error.name + ': ' + error.message; state = 'ask'; }
		},
		pick: async () => {
			const before = state, last = folder, lastLabel = label;
			state = 'waiting';
			problem = '';
			try {
				let chosen = await window.showDirectoryPicker({ id: 'aurora-wood', mode: 'readwrite', startIn: 'documents' });
				let ours = chosen.name === NAME;
				if (!ours) { for await (const name of chosen.keys()) { if (OURS.test(name)) { ours = true; break; } } }
				label = chosen.name;
				if (!ours) {
					chosen = await chosen.getDirectoryHandle(NAME, { create: true });
					label += ' / ' + NAME;
				}
				folder = chosen;
				// Before anything else: a phone may drop the page while its folder window is open.
				await kept('readwrite', (store) => store.put({ folder: folder, label: label }, 'folder')).catch((error) => console.warn('Save folder:', error));
				await enter();
			} catch (error) {
				console.warn('Save folder:', error);
				// Closing the window and pressing Don't Allow look the same from here.
				problem = error.name === 'AbortError' ? 'closed' : error.name + ': ' + error.message;
				state = before === 'waiting' ? 'off' : before;
				folder = last;
				label = lastLabel;
			}
		},
		forget: () => {
			folder = null; state = 'off'; waiting.clear();
			kept('readwrite', (store) => store.delete('folder')).catch(() => {});
		},
		write: (name, text) => { if (folder && OURS.test(name.replace('.before', ''))) { waiting.set(name, text); flush(); } },
		remove: (name) => { if (folder && OURS.test(name)) { waiting.set(name, null); flush(); } },
		state: () => state,
		visits: () => visits,
		problem: () => problem,
		name: () => folder ? label : '',
		files: () => JSON.stringify(files || {}),
		waiting: () => waiting.size,
		protect: () => { if (navigator.storage && navigator.storage.persist) { navigator.storage.persist().catch(() => {}); } },
	};
	window.auroraFolder.start();
})();
"""

static var _page: JavaScriptObject = null
static var _met: int = 0  # the visit to a folder whose files have been brought together with those of the browser


static func begin() -> void:
	if OS.has_feature("web") and _page == null:
		JavaScriptBridge.eval(PAGE, true)
		_page = JavaScriptBridge.get_interface("auroraFolder")


static func possible() -> bool:
	return _page != null and bool(_page.possible())


static func state() -> int:
	if _page == null:
		return OFF
	return {"waiting": WAITING, "ask": ASK, "ready": READY, "lost": LOST}.get(str(_page.state()), OFF)


## True when the folder is in use, so the title need not ask again in this session.
static func is_settled() -> bool:
	return _page != null and _met > 0 and _met == int(_page.visits())


## Why the last try did not work: "", "closed" if the player or the browser said no, or the words of the browser.
static func problem() -> String:
	return str(_page.problem()) if _page != null else ""


static func folder_name() -> String:
	return str(_page.name()) if _page != null else ""


## Both open a question of the browser, which only works right after a click.
static func pick() -> void:
	_page.pick()


static func resume() -> void:
	_page.resume()


static func forget() -> void:
	_met = 0
	if _page != null:
		_page.forget()


## Asks the browser not to clean up its own storage.
static func protect() -> void:
	if _page != null:
		_page.protect()


## Once the folder is open: brings its saves and those of the browser together. Returns what to tell the player.
static func open() -> String:
	if _page == null or state() != READY or is_settled():
		return ""
	var files: Variant = JSON.parse_string(str(_page.files()))
	var plan: Dictionary = meet(files if files is Dictionary else {})
	_met = int(_page.visits())
	for file: String in plan["send"]:
		_page.write(file, plan["send"][file])
	return plan["note"]


static func send(file: String, text: String) -> void:
	if is_settled():
		_page.write(file, text)


static func remove(file: String) -> void:
	if is_settled():
		_page.remove(file)


# --- Two places, one truth ------------------------------------------------------------------------

## Writes into the browser what only the folder has or has newer, and returns what the folder should get.
## Nothing is thrown away: an older copy stays beside the new one as "slot_0.before.json", and a different hero in the
## same slot moves to a free one.
static func meet(theirs: Dictionary) -> Dictionary:
	var send_back: Dictionary = {}
	var note: String = ""
	var ours: RegEx = RegEx.create_from_string(FILES)
	var mine: Dictionary = {}
	for file: String in DirAccess.get_files_at(SaveManager.root) if DirAccess.dir_exists_absolute(SaveManager.root) else PackedStringArray():
		if ours.search(file) != null:
			mine[file] = FileAccess.get_file_as_string("%s/%s" % [SaveManager.root, file])
	for file: String in theirs:
		if ours.search(file) == null or not theirs[file] is String or file.begins_with("slot_") and file.trim_prefix("slot_").trim_suffix(".json").to_int() >= SaveManager.SLOTS:
			continue
		var there: String = theirs[file]
		if not mine.has(file):
			SaveManager.write_safely("%s/%s" % [SaveManager.root, file], there, false)
			continue
		var here: String = mine[file]
		if here == there:
			continue
		var a: Dictionary = _read(here)
		var b: Dictionary = _read(there)
		if b.is_empty():
			send_back[file.replace(".json", ".before.json")] = there
			send_back[file] = here
		elif a.is_empty():
			SaveManager.write_safely("%s/%s" % [SaveManager.root, file], there, false)
		elif file.begins_with("slot_") and not same_hero(a["character"], b["character"]):
			send_back[file] = here
			var free: int = _free_slot(mine, theirs, send_back)
			if free < 0:
				send_back[file.replace(".json", ".before.json")] = there
				note = "%s from the folder found no free slot. The save is still in the folder, as %s." % [b["character"].get("name", "A hero"), file.replace(".json", ".before.json")]
			else:
				SaveManager.write_safely(SaveManager.slot_path(free), there, false)
				send_back["slot_%d.json" % free] = there
				note = "%s from the folder is now in slot %d." % [b["character"].get("name", "A hero"), free + 1]
		elif float(b.get("saved", 0.0)) > float(a.get("saved", 0.0)):
			SaveManager.write_safely("%s/%s" % [SaveManager.root, file], there, false)
			send_back[file.replace(".json", ".before.json")] = here
		else:
			send_back[file.replace(".json", ".before.json")] = there
			send_back[file] = here
	for file: String in mine:
		if not theirs.has(file):
			send_back[file] = mine[file]
	return {"send": send_back, "note": note}


static func _read(text: String) -> Dictionary:
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK or not parser.data is Dictionary or parser.data.get("game", "") != "aurora_wood":
		return {}
	return parser.data if parser.data.get("character") is Dictionary or parser.data.get("slots") is Array else {}


static func same_hero(a: Dictionary, b: Dictionary) -> bool:
	if str(a.get("born", "")) != "" and str(b.get("born", "")) != "":
		return a["born"] == b["born"]
	return a.get("name") == b.get("name") and a.get("difficulty") == b.get("difficulty")


static func _free_slot(mine: Dictionary, theirs: Dictionary, sent: Dictionary) -> int:
	for slot: int in SaveManager.SLOTS:
		var file: String = "slot_%d.json" % slot
		if not mine.has(file) and not theirs.has(file) and not sent.has(file):
			return slot
	return -1
