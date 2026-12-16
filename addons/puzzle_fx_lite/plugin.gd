@tool
extends EditorPlugin
## Registers the "PuzzleFXLite" autoload and the puzzle_fx/* project settings.

const AUTOLOAD := "PuzzleFXLite"

## name, default, type, hint, hint_string
const SETTINGS := [
	["puzzle_fx/effects/reduced", false, TYPE_BOOL, PROPERTY_HINT_NONE, ""],
	["puzzle_fx/effects/particle_scale", 1.0, TYPE_FLOAT, PROPERTY_HINT_RANGE, "0.1,3.0,0.1"],
	["puzzle_fx/effects/max_flashes_per_second", 3, TYPE_INT, PROPERTY_HINT_RANGE, "0,3"],
]


func _enable_plugin() -> void:
	add_autoload_singleton(AUTOLOAD, "res://addons/puzzle_fx_lite/fx_stage.gd")


func _disable_plugin() -> void:
	remove_autoload_singleton(AUTOLOAD)


func _enter_tree() -> void:
	for s in SETTINGS:
		if not ProjectSettings.has_setting(s[0]):
			ProjectSettings.set_setting(s[0], s[1])
		ProjectSettings.set_initial_value(s[0], s[1])
		ProjectSettings.add_property_info({"name": s[0], "type": s[2], "hint": s[3], "hint_string": s[4]})
		ProjectSettings.set_as_basic(s[0], true)
