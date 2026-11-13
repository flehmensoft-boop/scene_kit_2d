extends SceneTree
## Every language must have the same keys and placeholders as English.
## godot --headless --path . --script res://tests/test_i18n.gd

const I18n := preload("res://addons/scene_kit_2d/i18n.gd")

var _failures: int = 0


func _init() -> void:
	var english: Dictionary = I18n.STRINGS["en"]
	for language: String in I18n.STRINGS:
		var table: Dictionary = I18n.STRINGS[language]
		for key: String in english:
			_expect(table.has(key), "%s: missing key %s" % [language, key])
			if table.has(key):
				_expect(_placeholders(table[key]) == _placeholders(english[key]), "%s: placeholders differ in %s" % [language, key])
		for key: String in table:
			_expect(english.has(key), "%s: extra key %s" % [language, key])

	I18n.set_language("ja_JP")
	_expect(I18n.get_language() == "ja", "ja_JP falls back to ja")
	_expect(I18n.text("summary_none", {"sets": 2}).contains("2"), "placeholder is filled")
	I18n.set_language("xx")
	_expect(I18n.get_language() == "en", "unknown language falls back to en")

	if _failures == 0:
		print("PASS: test_i18n")
	else:
		printerr("FAIL: %d assertion(s) failed" % _failures)
	quit(1 if _failures > 0 else 0)


func _placeholders(template: String) -> Array[String]:
	var regex: RegEx = RegEx.create_from_string("\\{(\\w+)\\}")
	var names: Array[String] = []
	for match_result: RegExMatch in regex.search_all(template):
		names.append(match_result.get_string(1))
	names.sort()
	return names


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("  failed: " + label)
