extends SceneTree
## Runner mínimo de testes headless (ADR-10).
##
##   godot --headless --path game --script res://tests/run_all.gd
##   … run_all.gd -- 2/4   (só a 2ª de 4 partes: dá para rodar as quatro ao mesmo tempo)
##
## Descobre todos os arquivos `test_*.gd` sob `res://tests/`, executa os métodos
## `test_*` de cada um e encerra com código 1 se houver qualquer falha.
## Erros de script durante um teste (que interrompem o método) também contam como falha.

const TESTS_ROOT := "res://tests"


## Captura erros do motor e de script para o runner saber que um teste quebrou.
class ErrorCounter extends Logger:
	var messages: PackedStringArray = []
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		_mutex.lock()
		messages.append("%s (%s:%d %s)" % [rationale if rationale != "" else code, file.get_file(), line, function])
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass



func _initialize() -> void:
	var total := 0
	var seen := 0
	var part := 0
	var parts := 1
	for arg in OS.get_cmdline_user_args():
		if arg.contains("/"):
			part = arg.get_slice("/", 0).to_int() - 1
			parts = maxi(1, arg.get_slice("/", 1).to_int())
	var failed := 0
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var paths := _find_test_files(TESTS_ROOT)
	paths.sort()
	for path: String in paths:
		var script := load(path) as GDScript
		if script == null or not script.can_instantiate():
			printerr("FALHOU  %s: não foi possível carregar o script" % path)
			failed += 1
			continue
		var case: Object = script.new()
		for method: Dictionary in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_"):
				continue
			seen += 1
			if (seen - 1) % parts != part:
				continue
			total += 1
			case.call("reset_failures")
			var errors_before := errors.messages.size()
			case.call(method_name)
			var failures: PackedStringArray = case.call("get_failures")
			for i in range(errors_before, errors.messages.size()):
				failures.append("erro durante o teste: " + errors.messages[i])
			if failures.is_empty():
				print("ok      %s :: %s" % [path.get_file(), method_name])
			else:
				failed += 1
				for message: String in failures:
					printerr("FALHOU  %s :: %s — %s" % [path.get_file(), method_name, message])
	print("\n%d testes, %d falhas" % [total, failed])
	if total == 0:
		printerr("Nenhum teste encontrado.")
		failed = 1
	OS.remove_logger(errors)
	quit(1 if failed > 0 else 0)


func _find_test_files(dir_path: String) -> PackedStringArray:
	var found: PackedStringArray = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return found
	for sub: String in dir.get_directories():
		found.append_array(_find_test_files(dir_path.path_join(sub)))
	for file: String in dir.get_files():
		if file.begins_with("test_") and file.ends_with(".gd"):
			found.append(dir_path.path_join(file))
	return found
