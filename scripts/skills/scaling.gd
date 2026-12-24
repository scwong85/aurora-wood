class_name Scaling
extends RefCounted
## Resolves a skill value that may be a constant, a per-level array or an
## expression such as "150 + 5*lvl".

static var _cache: Dictionary = {}


static func value(source: Variant, level: int, fallback: float = 0.0) -> float:
	if source == null:
		return fallback
	if source is Array:
		var list: Array = source
		return fallback if list.is_empty() else float(list[clampi(level - 1, 0, list.size() - 1)])
	if source is String:
		return _evaluate(source, level, fallback)
	return float(source)


static func _evaluate(text: String, level: int, fallback: float) -> float:
	if not _cache.has(text):
		var parsed: Expression = Expression.new()
		if parsed.parse(text, ["lvl"]) != OK:
			push_error("Bad skill expression: " + text)
			return fallback
		_cache[text] = parsed
	var expression: Expression = _cache[text]
	var result: Variant = expression.execute([float(level)])
	return fallback if expression.has_execute_failed() else float(result)
