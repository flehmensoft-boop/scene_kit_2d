@tool
extends EditorPlugin

const Dock := preload("res://addons/scene_kit_2d/dock.gd")

var _dock: Dock


func _enter_tree() -> void:
	_dock = Dock.new()
	_dock.map_overlay.changed.connect(update_overlays)
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)
	set_force_draw_over_forwarding_enabled()


func _exit_tree() -> void:
	if _dock != null:
		remove_control_from_docks(_dock)
		_dock.map_overlay.clear()
		_dock.queue_free()
		_dock = null
		update_overlays()


## Draws on top of the 2D viewport whatever node is selected.
func _forward_canvas_force_draw_over_viewport(overlay: Control) -> void:
	if _dock != null:
		_dock.map_overlay.draw(overlay)
