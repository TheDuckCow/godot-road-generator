extends Control

const MAIN_SCENE := "res://road_demos/demo_menu.tscn"

@onready var back: Button = %Back

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action("ui_cancel") and event.is_released():
		var focus_owner = get_viewport().gui_get_focus_owner()
		get_viewport().set_input_as_handled()
		if focus_owner == back:
			_on_back_pressed()
		elif is_instance_valid(focus_owner):
			focus_owner.release_focus()  # Give focus back to runtime scene
		else:
			back.grab_focus()

	if event is InputEventMouseButton and event.is_pressed() and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().gui_release_focus()


func _on_back_pressed() -> void:
	var error = get_tree().change_scene_to_file(MAIN_SCENE)
	if error != OK:
		print("Failed to change scene: ", error)


func _on_reload_pressed() -> void:
	get_tree().reload_current_scene()
