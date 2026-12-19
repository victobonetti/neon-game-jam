extends RefCounted
## Classe-base dos testes (ADR-10).
## Um teste é um arquivo `test_*.gd` em `res://tests/` que herda deste script
## (`extends "res://tests/test_case.gd"`) e declara métodos `test_*`.

var _failures: PackedStringArray = []


## Usado pelo runner: limpa as falhas antes de cada método de teste.
func reset_failures() -> void:
	_failures = []


## Usado pelo runner: falhas registradas pelo último método executado.
func get_failures() -> PackedStringArray:
	return _failures


func fail(message: String) -> void:
	_failures.append(message)


func assert_true(condition: bool, message: String = "esperava verdadeiro") -> void:
	if not condition:
		fail(message)


func assert_false(condition: bool, message: String = "esperava falso") -> void:
	if condition:
		fail(message)


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if actual != expected:
		fail("%s (obtido: %s, esperado: %s)" % [message, var_to_str(actual), var_to_str(expected)])


func assert_almost_eq(actual: float, expected: float, tolerance: float, message: String = "") -> void:
	if absf(actual - expected) > tolerance:
		fail("%s (obtido: %f, esperado: %f ± %f)" % [message, actual, expected, tolerance])
