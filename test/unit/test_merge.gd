extends GutTest

const Merge = preload("res://addons/pmap/merge.gd")
const Store = preload("res://addons/pmap/store.gd")
const Hamt = preload("res://addons/pmap/hamt.gd")

func test_find_lca_direct_parent():
	var store = Store.new()
	var id0 = store.add_commit({"a": 1}, [])
	var id1 = store.add_commit({"a": 2}, [id0])
	var lca = Merge.find_lca(store, id0, id1)
	assert_eq(lca, id0)

func test_find_lca_common_ancestor():
	var store = Store.new()
	var id0 = store.add_commit({"a": 1}, [])
	var id1 = store.add_commit({"b": 2}, [id0])
	var id2 = store.add_commit({"c": 3}, [id0])
	var lca = Merge.find_lca(store, id1, id2)
	assert_eq(lca, id0)

func test_find_lca_no_common():
	var store = Store.new()
	var id0 = store.add_commit({"a": 1}, [])
	var id1 = store.add_commit({"b": 2}, [])
	var lca = Merge.find_lca(store, id0, id1)
	assert_eq(lca, -1)

func test_three_way_merge_no_conflict():
	var store = Store.new()
	var id0 = store.add_commit({"a": 1, "b": 2}, [])
	var id1 = store.add_commit({"a": 1, "b": 2, "c": 3}, [id0])
	var id2 = store.add_commit({"a": 1, "b": 2, "d": 4}, [id0])
	var res = Merge.three_way_merge(store, id1, id2)
	assert_true(res.ok, res.error)
	var merged_id = res.value
	var cres = store.get_commit(merged_id)
	assert_true(cres.ok)
	var commit = cres.value
	assert_eq(commit.parents, [id1, id2])
	# Verify merged data via hamt_iter -> dict
	var d = {}
	for item in Hamt.hamt_iter(commit.root):
		d[item[0]] = item[1]
	assert_eq(d, {"a": 1, "b": 2, "c": 3, "d": 4})

func test_three_way_merge_fast_forward():
	var store = Store.new()
	var id0 = store.add_commit({"a": 1}, [])
	var id1 = store.add_commit({"b": 2}, [id0])
	var res = Merge.three_way_merge(store, id0, id1)
	assert_true(res.ok, res.error)
	assert_eq(res.value, id1)

func test_three_way_merge_same_commit():
	var store = Store.new()
	var id0 = store.add_commit({"a": 1}, [])
	var res = Merge.three_way_merge(store, id0, id0)
	assert_true(res.ok, res.error)
	assert_eq(res.value, id0)

func test_three_way_merge_conflict():
	var store = Store.new()
	var id0 = store.add_commit({"a": 1}, [])
	var id1 = store.add_commit({"a": 2}, [id0])
	var id2 = store.add_commit({"a": 3}, [id0])
	var res = Merge.three_way_merge(store, id1, id2)
	assert_false(res.ok)
	assert_true(res.details is Dictionary)
	assert_true("a" in res.details)

func test_three_way_merge_conflict_resolver():
	var store = Store.new()
	var id0 = store.add_commit({"a": 1}, [])
	var id1 = store.add_commit({"a": 2}, [id0])
	var id2 = store.add_commit({"a": 3}, [id0])
	var res = Merge.three_way_merge(store, id1, id2, Callable(self, "_resolver_ours"))
	assert_true(res.ok, res.error)
	var merged_id = res.value
	var cres = store.get_commit(merged_id)
	assert_true(cres.ok)
	var commit = cres.value
	var d = {}
	for item in Hamt.hamt_iter(commit.root):
		d[item[0]] = item[1]
	assert_eq(d["a"], 2)

func _resolver_ours(_key: String, _anc: Variant, our: Variant, _their: Variant) -> Variant:
	return our

func test_three_way_merge_delete_vs_modify():
	var store = Store.new()
	var id0 = store.add_commit({"a": 1}, [])
	# ours removes a
	var id1 = store.add_commit({}, [id0])
	# theirs modifies a
	var id2 = store.add_commit({"a": 99}, [id0])
	var res = Merge.three_way_merge(store, id1, id2)
	assert_false(res.ok)
	assert_true(res.details is Dictionary)
	assert_true("a" in res.details)
	var info = res.details["a"]
	assert_eq(info[0], 1)
	assert_eq(info[1], null)
	assert_eq(info[2], 99)

func test_three_way_merge_only_one_side_changes():
	var store = Store.new()
	var id0 = store.add_commit({"a": 1, "b": 2}, [])
	var id1 = store.add_commit({"a": 1, "b": 99}, [id0])
	var res = Merge.three_way_merge(store, id1, id0)
	assert_true(res.ok, res.error)
	var merged_id = res.value
	var cres = store.get_commit(merged_id)
	assert_true(cres.ok)
	var commit = cres.value
	var d = {}
	for item in Hamt.hamt_iter(commit.root):
		d[item[0]] = item[1]
	assert_eq(d["b"], 99)
