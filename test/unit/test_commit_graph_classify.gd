extends GutTest

const Classify = preload("res://ui/graph/commit_graph_classify.gd")


func test_classifies_by_reachable_branches():
	# 0 ─ 1 ─ 3(ruby)
	#  │   └─ 4(orphan)
	#  └─ 2(sapphire)
	var store := Store.new()
	for parents in [[], [0], [0], [1], [1]]:
		store.add_commit({}, parents)
	store.create_branch("ruby", 3)
	store.create_branch("sapphire", 2)
	var result := Classify.classify(store.commits, store.list_branches())
	assert_eq(result, {
		0: Classify.BOTH, 1: Classify.RUBY, 2: Classify.SAPPHIRE,
		3: Classify.RUBY, 4: Classify.ORPHAN})
