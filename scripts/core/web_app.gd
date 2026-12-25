class_name WebApp
## The web version as an app of its own: installing it, updating it, and landscape on phones.
## The page keeps the browser's offer to install, see html/head_include in export_presets.cfg.


static func can_install() -> bool:
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("!!window.auroraInstall", true))


## Opens the browser's own question. It can be asked once.
static func install() -> void:
	JavaScriptBridge.eval("var offer = window.auroraInstall; window.auroraInstall = null; if (offer) { offer.prompt(); }", true)


## An installed game keeps its files, so a new version waits until somebody asks for it.
static func has_update() -> bool:
	return OS.has_feature("web") and JavaScriptBridge.pwa_needs_update()


static func update() -> void:
	JavaScriptBridge.pwa_update()


## Phones can turn a page to landscape only in full screen. Safari on the iPhone cannot do either.
static func can_turn() -> bool:
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("!!(document.fullscreenEnabled && screen.orientation && screen.orientation.lock)", true))


static func turn() -> void:
	JavaScriptBridge.eval("document.documentElement.requestFullscreen().then(window.auroraLandscape).catch(function () {})", true)
