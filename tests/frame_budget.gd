extends SceneTree

const Budget = preload("res://frame_budget.gd")


func _initialize():
	var budget = Budget.new()
	for i in 12:
		budget.sample(200.)
		budget.sample(22.)
	assert(budget.level == Budget.NATIVE, "Isolated loads should not lower resolution")
	budget.sample(165.)
	budget.sample(153.)
	assert(budget.level == Budget.NATIVE, "A pair of loading frames is transient")
	budget.sample(158.)
	assert(budget.level == 1, "Persistent stalls need a faster response than the normal window")
	for i in 6:
		budget.sample(170.)
	assert(budget.level == 0, "Auto must stop at the minimum resolution")
	for i in 119:
		budget.sample(16.)
	assert(budget.level == 0, "Recovery waits for five complete windows")
	budget.sample(16.)
	assert(budget.level == 1, "Sustained fast frames restore one step")
	budget.sample(170.)
	budget.sample(170.)
	budget.reset()
	budget.sample(170.)
	assert(budget.level == Budget.NATIVE, "A reset clears the preceding run of stalls")
	print("Auto resolution handles isolated delays, sustained stalls and recovery")
	quit()
