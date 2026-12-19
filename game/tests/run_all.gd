extends SceneTree
## Runner mínimo de testes headless (ADR-10).
##
##   godot --headless --path game --script res://tests/run_all.gd
##
## Descobre todos os arquivos `test_*.gd` sob `res://tests/`, executa os métodos
## `test_*` de cada um e encerra com código 1 se houver qualquer falha.

const TESTS_ROOT := "res://tests"


func _initialize() -> void:
	var total := 0
	var failed := 0
	var paths := _find_test_files(TESTS_ROOT)
	paths.sort()
	for path: String in paths:
		var script := load(path) as GDScript
		if script == null:
			printerr("FALHOU  %s: não foi possível carregar o script" % path)
			failed += 1
			continue
		var case: Object = script.new()
		for method: Dictionary in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_"):
				continue
			total += 1
			case.call("reset_failures")
			case.call(method_name)
			var failures: PackedStringArray = case.call("get_failures")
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
