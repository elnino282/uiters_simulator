class_name DrlMilestoneList
extends Resource
## The ĐRL road (G12b, PD-076): milestones in rising order (data/progression/drl_milestones.tres), so the numbers can be
## tuned without code. Read-only at runtime.

@export var milestones: Array[DrlMilestone] = []


## The milestones a total has reached, lowest first.
func reached(drl: int) -> Array[DrlMilestone]:
	return milestones.filter(func(step: DrlMilestone) -> bool: return step.drl <= drl)


## The first milestone not reached yet, or null at the end of the road.
func next_after(drl: int) -> DrlMilestone:
	for step in milestones:
		if step.drl > drl:
			return step
	return null


## Every reward item in road order (the titles' order for "the highest ĐRL title").
func reward_order() -> Array[StringName]:
	var out: Array[StringName] = []
	for step in milestones:
		out.append_array(step.rewards)
	return out
