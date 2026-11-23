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

## 古い共通祖先へ近道があっても、新しい方（Git の merge-base と同じ）を返す
## s1 → mp → x、mp → c1 → c2 → y、s1 → d → y
func test_find_lca_prefers_newest_over_shortcut():
	var store = Store.new()
	var s1 = store.add_commit({"a": 0}, [])
	var mp = store.add_commit({"a": 1}, [s1])
	var x = store.add_commit({"a": 2}, [mp])
	var c1 = store.add_commit({"a": 3}, [mp])
	var c2 = store.add_commit({"a": 4}, [c1])
	var d = store.add_commit({"a": 5}, [s1])
	var y = store.add_commit({"a": 6}, [d, c2])
	assert_eq(Merge.find_lca(store, x, y), mp)
	assert_eq(Merge.find_lca(store, y, x), mp)

## マージの親の順で LCA が変わらない
func test_find_lca_independent_of_parent_order():
	var store = Store.new()
	var s1 = store.add_commit({"a": 0}, [])
	var mp = store.add_commit({"a": 1}, [s1])
	var x = store.add_commit({"a": 2}, [mp])
	var c = store.add_commit({"a": 3}, [mp])
	var m1 = store.add_commit({"a": 4}, [s1])
	var d = store.add_commit({"a": 5}, [m1])
	var c2 = store.add_commit({"a": 6}, [c])
	var y1 = store.add_commit({"a": 7}, [d, c2])
	var y2 = store.add_commit({"a": 7}, [c2, d])
	assert_eq(Merge.find_lca(store, x, y1), mp)
	assert_eq(Merge.find_lca(store, x, y2), mp)

## criss-cross：互いをマージし合い、最良の共通祖先が 2 つある
## base → a1, base → b1, m_a = merge(a1, b1), m_b = merge(b1, a1)
func _criss_cross_store() -> Array:
	var store = Store.new()
	var base = store.add_commit({"k": 0}, [])
	var a1 = store.add_commit({"k": 1}, [base])
	var b1 = store.add_commit({"k": 2}, [base])
	var m_a = store.add_commit({"k": 1}, [a1, b1])
	var m_b = store.add_commit({"k": 2}, [b1, a1])
	var a2 = store.add_commit({"k": 3}, [m_a])
	var b2 = store.add_commit({"k": 4}, [m_b])
	return [store, a1, b1, a2, b2]

func test_find_merge_bases_criss_cross():
	var t = _criss_cross_store()
	var bases = Merge.find_merge_bases(t[0], t[3], t[4])
	bases.sort()
	assert_eq(bases, [t[1], t[2]])
	assert_eq(Merge.find_lca(t[0], t[3], t[4]), Merge.CRISS_CROSS)

func test_three_way_merge_criss_cross_fails():
	var t = _criss_cross_store()
	var res = Merge.three_way_merge(t[0], t[3], t[4])
	assert_false(res.ok)
	assert_eq(res.error, Merge.CRISS_CROSS_ERROR)
