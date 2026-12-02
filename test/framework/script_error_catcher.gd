## Collects the script errors Godot reports while the suite runs (Godot 4.5+
## Logger). A runtime script error aborts the test function silently from the
## test's point of view; TestCase drains this after every step and turns each
## error into a failure of the test that raised it.
extends Logger

var _mutex := Mutex.new()
var _errors: Array = []


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type != ERROR_TYPE_SCRIPT:
		return  # engine errors (renderer, leaks...) are not test failures
	var text := code if rationale.is_empty() else "%s (%s)" % [code, rationale]
	_mutex.lock()
	_errors.append("%s at %s:%d in %s()" % [text, file, line, function])
	_mutex.unlock()


func _log_message(_message: String, _error: bool) -> void:
	pass


## The errors since the last call, oldest first.
func take() -> Array:
	_mutex.lock()
	var out := _errors
	_errors = []
	_mutex.unlock()
	return out
