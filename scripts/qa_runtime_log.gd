extends Logger
## Count engine and script diagnostics without storing configuration or response text.
var errors := 0
var warnings := 0

func _log_error(_function: String,_file: String,_line: int,_code: String,_rationale: String,
		_editor_notify: bool,error_type: int,_script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type==Logger.ERROR_TYPE_WARNING:
		warnings += 1
	else:
		errors += 1
