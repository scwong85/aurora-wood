class_name Switches
extends RefCounted
## Choices the web version looks up on GitHub each time it starts, so they change without publishing again: switches.json
## on the main branch. All other versions always offer everything.

const ADDRESS: String = "https://raw.githubusercontent.com/scwong85/aurora-wood/main/switches.json"

static var test_hero: bool = not OS.has_feature("web")


## Without an answer the web version stays as it is for everybody: no test heroes.
static func ask(host: Node) -> void:
	if not OS.has_feature("web"):
		return
	var request: HTTPRequest = HTTPRequest.new()
	request.timeout = 10.0
	host.add_child(request)
	request.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			read(body.get_string_from_utf8())
		request.queue_free())
	request.request(ADDRESS)


static func read(text: String) -> void:
	var json: JSON = JSON.new()
	var found: Variant = json.data if json.parse(text) == OK else null
	test_hero = found is Dictionary and found.get("web_test_hero") is bool and found["web_test_hero"]
