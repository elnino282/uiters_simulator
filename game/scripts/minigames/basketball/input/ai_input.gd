class_name AIInput
extends RefCounted
## An input source driven by BasketballAI (G8, PD-045): the same interface as LocalInput.

var ai: BasketballAI


func _init(ai_params: AIParams, seat: int, rng_seed: int) -> void:
	ai = BasketballAI.new(ai_params, seat, rng_seed)


func intent(sim: MatchSim) -> Intent:
	return ai.decide(sim)
