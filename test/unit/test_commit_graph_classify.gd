extends GutTest

const Classify = preload("res://ui/graph/commit_graph_classify.gd")


func _store(parents_list: Array) -> Store:
	var store := Store.new()
	for parents in parents_list:
		store.add_commit({}, parents)
	return store


func test_only_branch_heads_get_branch_colors():
	# 0 ─ 1 ─ 3(ruby)
	#  │   └─ 4(orphan)
	#  └─ 2(sapphire)
	var store := _store([[], [0], [0], [1], [1]])
	store.create_branch("ruby", 3)
	store.create_branch("sapphire", 2)
	var result := Classify.classify(store.commits, store.list_branches())
	assert_eq(result, {
		0: Classify.REACHABLE, 1: Classify.REACHABLE, 2: Classify.SAPPHIRE,
		3: Classify.RUBY, 4: Classify.ORPHAN})


func test_commit_pointed_by_both_branches():
	var store := _store([[], [0]])
	store.create_branch("ruby", 1)
	store.create_branch("sapphire", 1)
	var result := Classify.classify(store.commits, store.list_branches())
	assert_eq(result, {0: Classify.REACHABLE, 1: Classify.BOTH})


func test_amethyst_head():
	# 0 ─ 1(amethyst)
	var store := _store([[], [0]])
	store.create_branch("amethyst", 1)
	var result := Classify.classify(store.commits, store.list_branches())
	assert_eq(result, {0: Classify.REACHABLE, 1: Classify.AMETHYST})
