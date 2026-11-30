class_name TouchState
extends RefCounted

static var left := false
static var right := false
static var run := false
static var jump_held := false
static var blocking := false
static var _press := {}

static func press(a: String) -> void:
	_press[a] = true

static func take(a: String) -> bool:
	if _press.get(a, false):
		_press[a] = false
		return true
	return false
