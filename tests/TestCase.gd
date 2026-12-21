class_name TestCase
extends Node

## Base des tests : assertions simples. Chaque methode `test_*` d'un fichier
## `tests/test_*.gd` est jouee par TestRunner (before_each / after_each autour,
## les trois peuvent utiliser await).

var failures: Array[String] = []
var checks := 0


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func _fail(message: String) -> void:
	failures.append(message)


func assert_true(condition: bool, message := "") -> void:
	checks += 1
	if !condition:
		_fail("attendu vrai. %s" % message)


func assert_false(condition: bool, message := "") -> void:
	checks += 1
	if condition:
		_fail("attendu faux. %s" % message)


func assert_eq(actual: Variant, expected: Variant, message := "") -> void:
	checks += 1
	if actual != expected:
		_fail("attendu %s, obtenu %s. %s" % [str(expected), str(actual), message])


func assert_ne(actual: Variant, unexpected: Variant, message := "") -> void:
	checks += 1
	if actual == unexpected:
		_fail("valeur %s inattendue. %s" % [str(actual), message])


func assert_almost(actual: float, expected: float, epsilon := 0.001, message := "") -> void:
	checks += 1
	if absf(actual - expected) > epsilon:
		_fail("attendu ~%s, obtenu %s. %s" % [str(expected), str(actual), message])


func assert_between(value: float, low: float, high: float, message := "") -> void:
	checks += 1
	if value < low or value > high:
		_fail("%s hors de [%s, %s]. %s" % [str(value), str(low), str(high), message])


func assert_null(value: Variant, message := "") -> void:
	checks += 1
	if value != null:
		_fail("attendu null, obtenu %s. %s" % [str(value), message])


func assert_not_null(value: Variant, message := "") -> void:
	checks += 1
	if value == null:
		_fail("attendu non null. %s" % message)


## Attend n images (physique et rendu)
func frames(n := 1) -> void:
	for i in n:
		await get_tree().process_frame
