extends GutTest

const Layout = preload("res://ui/graph/commit_graph_layout.gd")


## 親リストの配列からストアを作る（i 番目の要素がコミット i の親）
func _store(parents_list: Array) -> Store:
	var store := Store.new()
	for parents in parents_list:
		store.add_commit({}, parents)
	return store


func test_linear_history_stays_in_lane_0():
	var store := _store([[], [0], [1]])
	var layout := Layout.compute(store.commits)
	assert_eq(layout, {0: Vector2i(0, 0), 1: Vector2i(1, 0), 2: Vector2i(2, 0)})


func test_second_child_branches_to_next_lane():
	# 0 ─ 1 ─ 3
	#  └─ 2
	var store := _store([[], [0], [0], [1]])
	var layout := Layout.compute(store.commits)
	assert_eq(layout, {
		0: Vector2i(0, 0), 1: Vector2i(1, 0), 2: Vector2i(2, 1), 3: Vector2i(3, 0)})


func test_lane_is_reused_after_its_tip():
	# 0 ─ 1 ─ 3 ─ 4
	#  └─ 2  └──── 5   ← 5 は 2（先端）より右なのでレーン1を再利用
	var store := _store([[], [0], [0], [1], [3], [3]])
	var layout := Layout.compute(store.commits)
	assert_eq(layout[5], Vector2i(5, 1))


func test_new_lane_when_no_lane_is_free():
	# 0 ─ 1 ─ 3
	#  ├─ 2
	#  └──── 4   ← 0 より右に何もないレーンがないので新レーン
	var store := _store([[], [0], [0], [1], [0]])
	var layout := Layout.compute(store.commits)
	assert_eq(layout[4], Vector2i(4, 2))


func test_merge_commit_follows_first_parent():
	# 0 ─ 1 ─ 3(merge 1,2)
	#  └─ 2 ─┘
	var store := _store([[], [0], [0], [1, 2]])
	var layout := Layout.compute(store.commits)
	assert_eq(layout[3], Vector2i(3, 0))


func test_adding_commits_does_not_move_existing_nodes():
	var parents_list := [[], [0], [0], [1], [2], [3], [0], [5, 4], [6]]
	var before := Layout.compute(_store(parents_list).commits)
	var after := Layout.compute(_store(parents_list + [[2], [7], [4]]).commits)
	for cid in before:
		assert_eq(after[cid], before[cid], "commit %d moved" % cid)


func test_gc_compacts_columns():
	# 0 ─ 1 ─ 2(orphan) ; main は 1 → 3 へ
	var store := _store([[], [0], [1], [1]])
	store.create_branch("main", 3)
	store.gc()
	var layout := Layout.compute(store.commits)
	assert_eq(layout, {0: Vector2i(0, 0), 1: Vector2i(1, 0), 3: Vector2i(2, 0)})
