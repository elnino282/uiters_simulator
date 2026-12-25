extends SceneTreeTest
## godot --headless --path game --script res://tests/classroom_race_test.gd

var bank := QuestionBank.load_bank([&"practice"])
var rng := RandomNumberGenerator.new()


func run_tests() -> void:
	rng.seed = 71
	_reserve()


func _reserve() -> void:
	for i in 20:
		var deck := bank.draw(rng, {})
		var extra := bank.tiebreaker(rng, deck.back())
		check_eq(extra.difficulty, 15, "The playoff uses final difficulty")
		check(not deck.any(func(q: ClassQuestion) -> bool: return q.id == extra.id), "No repeat on the smallest bank")
