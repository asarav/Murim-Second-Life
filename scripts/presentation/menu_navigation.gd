class_name MenuNavigation
extends RefCounted

## Shared keyboard focus movement for menus. WASD and the arrow keys are both
## bound to the ui_* actions, so every panel gets the same controls.


static func enabled(buttons: Array) -> Array:
	var result: Array = []
	for button in buttons:
		if button is Button and button.is_visible_in_tree() and not button.disabled:
			result.append(button)
	return result


static func focus_first(buttons: Array) -> void:
	var available := enabled(buttons)
	if not available.is_empty():
		var target := available[0] as Button
		target.grab_focus()
		_pop(target)


## Small focus pop for keyboard and gamepad movement; skipped headless.
static func _pop(control: Control) -> void:
	if control == null or DisplayServer.get_name() == "headless" \
			or not control.is_inside_tree():
		return
	control.pivot_offset = control.size * 0.5
	control.scale = Vector2(1.04, 1.04)
	var tween := control.create_tween()
	tween.tween_property(control, "scale", Vector2.ONE, 0.12) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Keeps focus on an enabled control. If the current owner became hidden or
## disabled, focus moves to the preferred control or the first enabled one.
static func ensure_focus(owner: Control, buttons: Array, preferred: Control = null) -> void:
	var available := enabled(buttons)
	if available.is_empty():
		return
	var current: Control = owner.get_viewport().gui_get_focus_owner()
	if current != null and available.has(current):
		return
	if preferred != null and available.has(preferred):
		preferred.grab_focus()
		_pop(preferred)
		return
	var first := available[0] as Button
	first.grab_focus()
	_pop(first)


static func move(owner: Control, buttons: Array, delta: int) -> bool:
	var available := enabled(buttons)
	if available.is_empty():
		return false
	var current: Control = owner.get_viewport().gui_get_focus_owner()
	var index := available.find(current)
	if index < 0:
		index = 0 if delta >= 0 else available.size() - 1
	else:
		index = posmod(index + delta, available.size())
	var target := available[index] as Button
	target.grab_focus()
	_pop(target)
	return true


static func handle(owner: Control, buttons: Array, event: InputEvent) -> bool:
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left"):
		return move(owner, buttons, -1)
	if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right"):
		return move(owner, buttons, 1)
	return false
