extends GutTest

const Classify = preload("res://ui/graph/commit_graph_classify.gd")


func test_classifies_by_reachable_branches():
	# 0 ─ 1 ─ 3(main)
	#  │   └─ 4(orphan)
	#  └─ 2(develop)
	var store := Store.new()
	for parents in [[], [0], [0], [1], [1]]:
		store.add_commit({}, parents)
	store.create_branch("main", 3)
	store.create_branch("develop", 2)
	var result := Classify.classify(store.commits, store.list_branches())
	assert_eq(result, {
		0: Classify.BOTH, 1: Classify.MAIN, 2: Classify.DEVELOP,
		3: Classify.MAIN, 4: Classify.ORPHAN})
