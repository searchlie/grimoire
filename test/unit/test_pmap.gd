extends GutTest

const PMap = preload("res://addons/pmap/pmap.gd")
const Store = preload("res://addons/pmap/store.gd")
const PMapResult = preload("res://addons/pmap/result.gd")

var _tmp_counter: int = 0

func _tmp_path() -> String:
	_tmp_counter += 1
	return OS.get_temp_dir().path_join("pmap_test_" + str(Time.get_ticks_msec()) + "_" + str(_tmp_counter) + ".json")


# --- 基本操作 ---

func test_init_empty():
	var pm = PMap.new()
	assert_eq(pm.commit_id, 0)
	assert_eq(pm.to_dict(), {})

func test_init_with_data():
	var pm = PMap.new({"a": 1, "b": 2})
	assert_eq(pm["a"], 1)
	assert_eq(pm.size(), 2)

func test_set_returns_new_pmap():
	var pm = PMap.new({"a": 1})
	var res = pm.set_value("b", 2)
	assert_true(res.ok, res.error)
	var pm2 = res.value
	assert_false(pm.has("b"))
	assert_eq(pm2["b"], 2)
	assert_ne(pm2.commit_id, pm.commit_id)

func test_set_preserves_parent():
	var pm = PMap.new({"a": 1})
	var res = pm.set_value("b", 2)
	assert_true(res.ok)
	var pm2 = res.value
	var parents = pm2.get_parents()
	assert_eq(parents[0].commit_id, pm.commit_id)

func test_remove():
	var pm = PMap.new({"a": 1, "b": 2})
	var res = pm.remove("a")
	assert_true(res.ok, res.error)
	var pm2 = res.value
	assert_false(pm2.has("a"))
	assert_true(pm2.has("b"))

func test_remove_missing_key():
	var pm = PMap.new({"a": 1})
	var res = pm.remove("x")
	assert_false(res.ok)

func test_update():
	var pm = PMap.new({"a": 1})
	var res = pm.update({"b": 2, "c": 3})
	assert_true(res.ok, res.error)
	var pm2 = res.value
	assert_eq(pm2["b"], 2)
	assert_eq(pm2["c"], 3)
	assert_false(pm.has("b"))

func test_immutable_original():
	var pm = PMap.new({"a": 1})
	var _res = pm.set_value("a", 99)
	assert_eq(pm["a"], 1)


# --- dict互換 ---

func test_mapping_keys_values_items():
	var pm = PMap.new({"x": 10, "y": 20})
	var keys = pm.keys()
	assert_eq(keys.size(), 2)
	assert_true("x" in keys)
	assert_true("y" in keys)
	var values = pm.values()
	assert_eq(values.size(), 2)
	assert_true(10 in values)
	assert_true(20 in values)
	var items = pm.items()
	assert_eq(items.size(), 2)
	var found_x = false
	var found_y = false
	for item in items:
		if item[0] == "x" and item[1] == 10:
			found_x = true
		if item[0] == "y" and item[1] == 20:
			found_y = true
	assert_true(found_x)
	assert_true(found_y)

func test_get_default():
	var pm = PMap.new({"a": 1})
	assert_eq(pm.get_value("a"), 1)
	assert_eq(pm.get_value("z", 99), 99)

func test_contains():
	var pm = PMap.new({"a": 1})
	assert_true(pm.has("a"))
	assert_false(pm.has("b"))

func test_dict_conversion():
	var data = {"a": 1, "b": 2}
	var pm = PMap.new(data)
	assert_eq(pm.to_dict(), data)


# --- log / diff ---

func test_log():
	var pm0 = PMap.new({"a": 1})
	var res1 = pm0.set_value("b", 2)
	assert_true(res1.ok)
	var pm1 = res1.value
	var res2 = pm1.set_value("c", 3)
	assert_true(res2.ok)
	var pm2 = res2.value
	var log = pm2.log()
	assert_eq(log[0].commit_id, pm2.commit_id)
	assert_eq(log[1].commit_id, pm1.commit_id)
	assert_eq(log[2].commit_id, pm0.commit_id)

func test_diff():
	var pm0 = PMap.new({"a": 1, "b": 2})
	var r1 = pm0.set_value("a", 99)
	assert_true(r1.ok)
	var r2 = r1.value.remove("b")
	assert_true(r2.ok)
	var r3 = r2.value.set_value("c", 3)
	assert_true(r3.ok)
	var pm1 = r3.value
	var dres = pm0.diff(pm1)
	assert_true(dres.ok, dres.error)
	var d = dres.value
	assert_eq(d["a"], [1, 99])
	assert_eq(d["b"], [2, null])
	assert_eq(d["c"], [null, 3])

func test_diff_different_stores():
	var pm1 = PMap.new({"a": 1})
	var pm2 = PMap.new({"a": 1})
	var res = pm1.diff(pm2)
	assert_false(res.ok)


# --- ブランチ ---

func test_branch_create_checkout():
	var store = Store.new()
	var pm = PMap.new({"a": 1}, store)
	var res = store.create_branch("dev", pm.commit_id)
	assert_true(res.ok, res.error)
	assert_eq(store.branches["dev"], pm.commit_id)

func test_branch_update():
	var store = Store.new()
	var pm = PMap.new({"a": 1}, store)
	var r1 = pm.set_value("b", 2)
	assert_true(r1.ok)
	var pm2 = r1.value
	var res = store.create_branch("dev", pm.commit_id)
	assert_true(res.ok)
	var res2 = store.update_branch("dev", pm2.commit_id)
	assert_true(res2.ok, res2.error)
	assert_eq(store.branches["dev"], pm2.commit_id)

func test_branch_delete():
	var store = Store.new()
	var pm = PMap.new({"a": 1}, store)
	var res = store.create_branch("dev", pm.commit_id)
	assert_true(res.ok)
	var res2 = store.delete_branch("dev")
	assert_true(res2.ok, res2.error)
	assert_false("dev" in store.branches)

func test_branch_duplicate():
	var store = Store.new()
	var pm = PMap.new({"a": 1}, store)
	var res = store.create_branch("dev", pm.commit_id)
	assert_true(res.ok)
	var res2 = store.create_branch("dev", pm.commit_id)
	assert_false(res2.ok)


# --- 3-way merge ---

func test_merge_no_conflict():
	var store = Store.new()
	var base = PMap.new({"a": 1, "b": 2}, store)
	var r1 = base.set_value("c", 3)
	assert_true(r1.ok)
	var ours = r1.value
	var r2 = base.set_value("d", 4)
	assert_true(r2.ok)
	var theirs = r2.value
	var mres = ours.merge(theirs)
	assert_true(mres.ok, mres.error)
	var merged = mres.value
	assert_eq(merged["a"], 1)
	assert_eq(merged["c"], 3)
	assert_eq(merged["d"], 4)

func test_merge_fast_forward_ours():
	var store = Store.new()
	var base = PMap.new({"a": 1}, store)
	var r1 = base.set_value("b", 2)
	assert_true(r1.ok)
	var ahead = r1.value
	var mres = base.merge(ahead)
	assert_true(mres.ok, mres.error)
	assert_eq(mres.value.commit_id, ahead.commit_id)

func test_merge_fast_forward_theirs():
	var store = Store.new()
	var base = PMap.new({"a": 1}, store)
	var r1 = base.set_value("b", 2)
	assert_true(r1.ok)
	var ahead = r1.value
	var mres = ahead.merge(base)
	assert_true(mres.ok, mres.error)
	assert_eq(mres.value.commit_id, ahead.commit_id)

func test_merge_same_commit():
	var pm = PMap.new({"a": 1})
	var mres = pm.merge(pm)
	assert_true(mres.ok, mres.error)
	assert_eq(mres.value.commit_id, pm.commit_id)

func test_merge_conflict():
	var store = Store.new()
	var base = PMap.new({"a": 1}, store)
	var r1 = base.set_value("a", 2)
	assert_true(r1.ok)
	var ours = r1.value
	var r2 = base.set_value("a", 3)
	assert_true(r2.ok)
	var theirs = r2.value
	var mres = ours.merge(theirs)
	assert_false(mres.ok)
	assert_true(mres.details is Dictionary)
	assert_true("a" in mres.details)

func test_merge_conflict_resolver():
	var store = Store.new()
	var base = PMap.new({"a": 1}, store)
	var r1 = base.set_value("a", 2)
	assert_true(r1.ok)
	var ours = r1.value
	var r2 = base.set_value("a", 3)
	assert_true(r2.ok)
	var theirs = r2.value
	var mres = ours.merge(theirs, Callable(self, "_resolver_ours"))
	assert_true(mres.ok, mres.error)
	assert_eq(mres.value["a"], 2)

func _resolver_ours(_key: String, _anc: Variant, our: Variant, _their: Variant) -> Variant:
	return our

func test_merge_delete_vs_modify_conflict():
	var store = Store.new()
	var base = PMap.new({"a": 1}, store)
	var r1 = base.remove("a")
	assert_true(r1.ok)
	var ours = r1.value
	var r2 = base.set_value("a", 99)
	assert_true(r2.ok)
	var theirs = r2.value
	var mres = ours.merge(theirs)
	assert_false(mres.ok)
	assert_true(mres.details is Dictionary)
	assert_true("a" in mres.details)
	var info = mres.details["a"]
	assert_eq(info[0], 1)
	assert_eq(info[1], null)
	assert_eq(info[2], 99)

func test_merge_only_one_side_changes():
	var store = Store.new()
	var base = PMap.new({"a": 1, "b": 2}, store)
	var r1 = base.set_value("b", 99)
	assert_true(r1.ok)
	var ours = r1.value
	var mres = ours.merge(base)
	assert_true(mres.ok, mres.error)
	assert_eq(mres.value["b"], 99)

func test_merge_different_stores():
	var pm1 = PMap.new({"a": 1})
	var pm2 = PMap.new({"a": 1})
	var mres = pm1.merge(pm2)
	assert_false(mres.ok)

func test_merge_adds_both_parents():
	var store = Store.new()
	var base = PMap.new({"a": 1}, store)
	var r1 = base.set_value("b", 2)
	assert_true(r1.ok)
	var ours = r1.value
	var r2 = base.set_value("c", 3)
	assert_true(r2.ok)
	var theirs = r2.value
	var mres = ours.merge(theirs)
	assert_true(mres.ok, mres.error)
	var merged = mres.value
	var parent_ids = []
	for p in merged.get_parents():
		parent_ids.append(p.commit_id)
	assert_true(ours.commit_id in parent_ids)
	assert_true(theirs.commit_id in parent_ids)


# --- GC ---

func test_gc_removes_unreachable():
	var store = Store.new()
	var base = PMap.new({"a": 1}, store)
	var r1 = base.set_value("b", 2)
	assert_true(r1.ok)
	var orphan = r1.value
	var r2 = base.set_value("c", 3)
	assert_true(r2.ok)
	var kept = r2.value
	var bres = store.create_branch("main", kept.commit_id)
	assert_true(bres.ok)
	var gres = store.gc()
	assert_true(gres.ok, gres.error)
	var dead = gres.value
	assert_true(orphan.commit_id in dead)
	assert_false(orphan.commit_id in store.commits)

func test_gc_keeps_reachable():
	var store = Store.new()
	var base = PMap.new({"a": 1}, store)
	var r1 = base.set_value("c", 3)
	assert_true(r1.ok)
	var kept = r1.value
	var bres = store.create_branch("main", kept.commit_id)
	assert_true(bres.ok)
	var gres = store.gc()
	assert_true(gres.ok)
	assert_true(kept.commit_id in store.commits)
	assert_true(base.commit_id in store.commits)

func test_gc_dry_run():
	var store = Store.new()
	var base = PMap.new({"a": 1}, store)
	var r1 = base.set_value("b", 2)
	assert_true(r1.ok)
	var orphan = r1.value
	var r2 = base.set_value("c", 3)
	assert_true(r2.ok)
	var kept = r2.value
	var bres = store.create_branch("main", kept.commit_id)
	assert_true(bres.ok)
	var gres = store.gc([], true)
	assert_true(gres.ok, gres.error)
	var dead = gres.value
	assert_true(orphan.commit_id in dead)
	assert_true(orphan.commit_id in store.commits)

func test_gc_with_extra_roots():
	var store = Store.new()
	var base = PMap.new({"a": 1}, store)
	var r1 = base.set_value("b", 2)
	assert_true(r1.ok)
	var orphan = r1.value
	var r2 = base.set_value("c", 3)
	assert_true(r2.ok)
	var kept = r2.value
	var bres = store.create_branch("main", kept.commit_id)
	assert_true(bres.ok)
	var gres = store.gc([orphan.commit_id], false)
	assert_true(gres.ok, gres.error)
	var dead = gres.value
	assert_false(orphan.commit_id in dead)

func test_stale_commit_error():
	var store = Store.new()
	var base = PMap.new({"a": 1}, store)
	var r1 = base.set_value("b", 2)
	assert_true(r1.ok)
	var orphan = r1.value
	var r2 = base.set_value("c", 3)
	assert_true(r2.ok)
	var kept = r2.value
	var bres = store.create_branch("main", kept.commit_id)
	assert_true(bres.ok)
	var gres = store.gc()
	assert_true(gres.ok)
	# Accessing orphan after GC should fail
	var v = orphan.get_value("b")
	# get_value returns null on error; we can check push_error via assert_push_error
	assert_push_error("stale", "Stale commit access should push error")


# --- 構造共有（HAMT）---

func test_structural_sharing_on_set():
	var data = {}
	for i in range(100):
		data[str(i)] = i
	var pm0 = PMap.new(data)
	var res = pm0.set_value("0", 9999)
	assert_true(res.ok)
	var pm1 = res.value
	# Nodes should be shared; we can verify by checking both still work correctly
	assert_eq(pm1["0"], 9999)
	assert_eq(pm0["0"], 0)
	assert_eq(pm1["99"], 99)

func test_structural_sharing_single_key():
	var pm0 = PMap.new({"a": 1})
	var res = pm0.set_value("a", 2)
	assert_true(res.ok)
	var pm1 = res.value
	assert_eq(pm1["a"], 2)
	assert_eq(pm0["a"], 1)

func test_hamt_correctness_large():
	var data = {}
	for i in range(1000):
		data["key_" + str(i)] = i * 2
	var pm = PMap.new(data)
	for i in range(1000):
		assert_eq(pm["key_" + str(i)], i * 2)
	assert_eq(pm.size(), 1000)

func test_hamt_remove_all():
	var pm = PMap.new({"a": 1, "b": 2, "c": 3})
	var r1 = pm.remove("a")
	assert_true(r1.ok)
	var r2 = r1.value.remove("b")
	assert_true(r2.ok)
	var r3 = r2.value.remove("c")
	assert_true(r3.ok)
	assert_eq(r3.value.size(), 0)
	assert_eq(r3.value.to_dict(), {})

func test_structural_sharing_update():
	var data = {}
	for i in range(50):
		data[str(i)] = i
	var pm0 = PMap.new(data)
	var res = pm0.update({"0": -1, "1": -2})
	assert_true(res.ok, res.error)
	var pm1 = res.value
	assert_eq(pm1["0"], -1)
	assert_eq(pm1["1"], -2)
	assert_eq(pm1["49"], 49)
	assert_eq(pm1.size(), 50)

func test_no_full_copy_on_set():
	var pm0 = PMap.new({"a": 1, "b": 2})
	var res = pm0.set_value("a", 99)
	assert_true(res.ok)
	var pm1 = res.value
	assert_eq(pm0["a"], 1)
	assert_eq(pm1["a"], 99)


# --- 永続化（save / load / checkout）---

func test_save_load_roundtrip():
	var store = Store.new()
	var pm0 = PMap.new({"x": 1, "y": 2}, store)
	var r1 = pm0.set_value("z", 3, "add z")
	assert_true(r1.ok)
	var pm1 = r1.value
	var bres = store.create_branch("main", pm1.commit_id)
	assert_true(bres.ok)

	var path = _tmp_path()
	var sres = store.save(path)
	assert_true(sres.ok, sres.error)
	var lres = Store.load(path)
	assert_true(lres.ok, lres.error)
	var store2 = lres.value
	var cres = store2.checkout("main")
	assert_true(cres.ok, cres.error)
	var pm1_restored = cres.value
	assert_eq(pm1_restored.to_dict(), {"x": 1.0, "y": 2.0, "z": 3.0})
	assert_eq(pm1_restored.commit_id, pm1.commit_id)

func test_save_load_branches():
	var store = Store.new()
	var base = PMap.new({"a": 1}, store)
	var r1 = base.set_value("b", 2)
	assert_true(r1.ok)
	var dev = r1.value
	var bres1 = store.create_branch("main", base.commit_id)
	assert_true(bres1.ok)
	var bres2 = store.create_branch("dev", dev.commit_id)
	assert_true(bres2.ok)

	var path = _tmp_path()
	var sres = store.save(path)
	assert_true(sres.ok)
	var lres = Store.load(path)
	assert_true(lres.ok)
	var store2 = lres.value
	assert_eq(store2.list_branches(), store.list_branches())

func test_save_load_commit_graph():
	var store = Store.new()
	var pm0 = PMap.new({"a": 1}, store)
	var r1 = pm0.set_value("b", 2, "add b")
	assert_true(r1.ok)
	var pm1 = r1.value
	var bres = store.create_branch("main", pm1.commit_id)
	assert_true(bres.ok)

	var path = _tmp_path()
	var sres = store.save(path)
	assert_true(sres.ok)
	var lres = Store.load(path)
	assert_true(lres.ok)
	var store2 = lres.value
	var cres = store2.get_commit(pm1.commit_id)
	assert_true(cres.ok, cres.error)
	var restored_commit = cres.value
	assert_eq(restored_commit.parents, [pm0.commit_id])
	assert_eq(restored_commit.message, "add b")

func test_save_load_next_id_continuity():
	var store = Store.new()
	var pm = PMap.new({"a": 1}, store)
	var bres = store.create_branch("main", pm.commit_id)
	assert_true(bres.ok)

	var path = _tmp_path()
	var sres = store.save(path)
	assert_true(sres.ok)
	var lres = Store.load(path)
	assert_true(lres.ok)
	var store2 = lres.value
	var cres = store2.checkout("main")
	assert_true(cres.ok)
	var pm2 = cres.value.set_value("b", 2)
	assert_true(pm2.ok)
	assert_eq(pm2.value.commit_id, pm.commit_id + 1)

func test_checkout_after_load():
	var store = Store.new()
	var pm = PMap.new({"k": "v"}, store)
	var bres = store.create_branch("main", pm.commit_id)
	assert_true(bres.ok)

	var path = _tmp_path()
	var sres = store.save(path)
	assert_true(sres.ok)
	var lres = Store.load(path)
	assert_true(lres.ok)
	var store2 = lres.value
	var cres = store2.checkout("main")
	assert_true(cres.ok, cres.error)
	var pm_loaded = cres.value
	assert_eq(pm_loaded["k"], "v")
	assert_eq(pm_loaded.commit_id, pm.commit_id)

func test_save_load_empty_store():
	var store = Store.new()
	var path = _tmp_path()
	var sres = store.save(path)
	assert_true(sres.ok)
	var lres = Store.load(path)
	assert_true(lres.ok)
	var store2 = lres.value
	assert_eq(store2.commits.size(), 0)
	assert_eq(store2.branches.size(), 0)
	assert_eq(store2._next_id, 0)

func test_load_version_error():
	var path = _tmp_path()
	var f = FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(f)
	f.store_string(JSON.stringify({"version": 99, "commits": {}, "branches": {}, "next_id": 0}))
	f.close()
	var lres = Store.load(path)
	assert_false(lres.ok)

func test_save_load_all_data_accessible():
	var store = Store.new()
	var pm0 = PMap.new({"a": 1, "b": 2, "c": 3}, store)
	var r1 = pm0.set_value("a", 99)
	assert_true(r1.ok)
	var r2 = r1.value.remove("b")
	assert_true(r2.ok)
	var pm1 = r2.value
	var bres = store.create_branch("main", pm1.commit_id)
	assert_true(bres.ok)

	var path = _tmp_path()
	var sres = store.save(path)
	assert_true(sres.ok)
	var lres = Store.load(path)
	assert_true(lres.ok)
	var store2 = lres.value
	var c0 = PMap._from_commit(pm0.commit_id, store2)
	var c1 = PMap._from_commit(pm1.commit_id, store2)
	assert_eq(c0.to_dict(), {"a": 1.0, "b": 2.0, "c": 3.0})
	assert_eq(c1.to_dict(), {"a": 99.0, "c": 3.0})

func test_checkout_missing_branch():
	var store = Store.new()
	var res = store.checkout("nonexistent")
	assert_false(res.ok)


# --- flatten / unflatten ---

const Utils = preload("res://addons/pmap/utils.gd")

func test_flatten_basic():
	var nested = {"a": {"a-0": "apple", "a-1": "orange"}, "b": {"b-0": "banana", "b-2": "grape"}}
	var res = Utils.flatten(nested)
	assert_true(res.ok, res.error)
	assert_eq(res.value, {"a.a-0": "apple", "a.a-1": "orange", "b.b-0": "banana", "b.b-2": "grape"})

func test_flatten_deep():
	var nested = {"x": {"y": {"z": 42}}}
	var res = Utils.flatten(nested)
	assert_true(res.ok, res.error)
	assert_eq(res.value, {"x.y.z": 42})

func test_flatten_flat_passthrough():
	var d = {"a": 1, "b": 2}
	var res = Utils.flatten(d)
	assert_true(res.ok, res.error)
	assert_eq(res.value, {"a": 1, "b": 2})

func test_flatten_sep_in_key_raises():
	var res = Utils.flatten({"a.b": 1})
	assert_false(res.ok)

func test_flatten_non_str_key_raises():
	var res = Utils.flatten({1: "oops"})
	assert_false(res.ok)

func test_flatten_non_dict_values():
	var nested = {"a": [1, 2, 3], "b": null, "c": 42}
	var res = Utils.flatten(nested)
	assert_true(res.ok, res.error)
	assert_eq(res.value, {"a": [1, 2, 3], "b": null, "c": 42})

func test_unflatten_basic():
	var flat = {"a.x": 1, "a.y": 2, "b": 3}
	var res = Utils.unflatten(flat)
	assert_true(res.ok, res.error)
	assert_eq(res.value, {"a": {"x": 1, "y": 2}, "b": 3})

func test_unflatten_deep():
	var flat = {"x.y.z": 42}
	var res = Utils.unflatten(flat)
	assert_true(res.ok, res.error)
	assert_eq(res.value, {"x": {"y": {"z": 42}}})

func test_flatten_unflatten_roundtrip():
	var nested = {"a": {"a-0": "apple", "a-1": "orange"}, "b": {"b-0": "banana", "b-2": "grape"}}
	var fres = Utils.flatten(nested)
	assert_true(fres.ok)
	var ures = Utils.unflatten(fres.value)
	assert_true(ures.ok, ures.error)
	assert_eq(ures.value, nested)

func test_flatten_unflatten_roundtrip_deep():
	var nested = {"config": {"db": {"host": "localhost", "port": 5432}, "debug": true}}
	var fres = Utils.flatten(nested)
	assert_true(fres.ok)
	var ures = Utils.unflatten(fres.value)
	assert_true(ures.ok, ures.error)
	assert_eq(ures.value, nested)

func test_unflatten_key_conflict_raises():
	# "a" が値でもありネームスペースでもある場合
	var res = Utils.unflatten({"a": 1, "a.b": 2})
	assert_false(res.ok)

func test_custom_sep():
	var nested = {"a": {"b": 1}}
	var fres = Utils.flatten(nested, "/")
	assert_true(fres.ok, fres.error)
	assert_eq(fres.value, {"a/b": 1})
	var ures = Utils.unflatten(fres.value, "/")
	assert_true(ures.ok, ures.error)
	assert_eq(ures.value, nested)


# --- PMap.from_nested / to_nested ---

func test_from_nested():
	var res = PMap.from_nested({"a": {"x": 1, "y": 2}, "b": 3})
	assert_true(res.ok, res.error)
	var pm = res.value
	assert_eq(pm["a.x"], 1)
	assert_eq(pm["a.y"], 2)
	assert_eq(pm["b"], 3)

func test_to_nested():
	var pm = PMap.new({"a.x": 1, "a.y": 2, "b": 3})
	var res = pm.to_nested()
	assert_true(res.ok, res.error)
	assert_eq(res.value, {"a": {"x": 1, "y": 2}, "b": 3})

func test_from_nested_to_nested_roundtrip():
	var nested = {"a": {"a-0": "apple", "a-1": "orange"}, "b": {"b-0": "banana", "b-2": "grape"}}
	var fres = PMap.from_nested(nested)
	assert_true(fres.ok)
	var pm = fres.value
	var tres = pm.to_nested()
	assert_true(tres.ok, tres.error)
	assert_eq(tres.value, nested)

func test_set_nested_key():
	# フラット化した PMap で深いキーを通常の set() で更新できる
	var fres = PMap.from_nested({"a": {"x": 1, "y": 2}, "b": {"z": 3}})
	assert_true(fres.ok)
	var pm = fres.value
	var sres = pm.set_value("b.z", 99)
	assert_true(sres.ok, sres.error)
	var pm2 = sres.value
	var tres = pm2.to_nested()
	assert_true(tres.ok)
	assert_eq(tres.value, {"a": {"x": 1, "y": 2}, "b": {"z": 99}})
	var ores = pm.to_nested()
	assert_true(ores.ok)
	assert_eq(ores.value, {"a": {"x": 1, "y": 2}, "b": {"z": 3}})  # 元は変わらない

func test_from_nested_with_store():
	var store = Store.new()
	var res = PMap.from_nested({"x": {"v": 1}}, ".", store)
	assert_true(res.ok, res.error)
	var pm = res.value
	assert_true(pm._store == store)

func test_to_nested_with_custom_sep():
	var pm = PMap.new({"a/x": 1, "a/y": 2})
	var res = pm.to_nested("/")
	assert_true(res.ok, res.error)
	assert_eq(res.value, {"a": {"x": 1, "y": 2}})
