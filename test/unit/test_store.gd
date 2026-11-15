extends GutTest

const Store = preload("res://addons/pmap/store.gd")
const Hamt = preload("res://addons/pmap/hamt.gd")
const PMapResult = preload("res://addons/pmap/result.gd")

var _tmp_counter: int = 0

func _tmp_path() -> String:
	_tmp_counter += 1
	return OS.get_temp_dir().path_join("pmap_store_test_" + str(Time.get_ticks_msec()) + "_" + str(_tmp_counter) + ".json")


func test_add_commit_and_get():
	var store = Store.new()
	var id = store.add_commit({"a": 1}, [])
	assert_eq(id, 0)
	var res = store.get_commit(id)
	assert_true(res.ok, res.error)
	var commit = res.value
	assert_eq(commit.size, 1)
	assert_eq(commit.parents, [])
	assert_eq(commit.message, "")

func test_create_branch():
	var store = Store.new()
	var id = store.add_commit({"x": 10}, [])
	var res = store.create_branch("main", id)
	assert_true(res.ok, res.error)
	assert_eq(store.branches["main"], id)

func test_create_branch_duplicate():
	var store = Store.new()
	var id = store.add_commit({}, [])
	store.create_branch("main", id)
	var res = store.create_branch("main", id)
	assert_false(res.ok)

func test_create_branch_stale():
	var store = Store.new()
	var res = store.create_branch("main", 999)
	assert_false(res.ok)

func test_update_branch():
	var store = Store.new()
	var id1 = store.add_commit({"a": 1}, [])
	var id2 = store.add_commit({"a": 2}, [id1])
	store.create_branch("main", id1)
	var res = store.update_branch("main", id2)
	assert_true(res.ok, res.error)
	assert_eq(store.branches["main"], id2)

func test_update_branch_missing():
	var store = Store.new()
	var id = store.add_commit({}, [])
	var res = store.update_branch("main", id)
	assert_false(res.ok)

func test_delete_branch():
	var store = Store.new()
	var id = store.add_commit({}, [])
	store.create_branch("main", id)
	var res = store.delete_branch("main")
	assert_true(res.ok, res.error)
	assert_false("main" in store.branches)

func test_delete_branch_missing():
	var store = Store.new()
	var res = store.delete_branch("main")
	assert_false(res.ok)

func test_list_branches():
	var store = Store.new()
	var id = store.add_commit({}, [])
	store.create_branch("main", id)
	store.create_branch("dev", id)
	var branches = store.list_branches()
	assert_eq(branches.size(), 2)
	assert_true("main" in branches)
	assert_true("dev" in branches)

func test_gc_removes_unreachable():
	var store = Store.new()
	var id0 = store.add_commit({"a": 1}, [])
	var id1 = store.add_commit({"a": 1, "b": 2}, [id0])
	var id2 = store.add_commit({"a": 1, "c": 3}, [id0])
	store.create_branch("main", id2)
	var res = store.gc()
	assert_true(res.ok, res.error)
	var dead = res.value
	assert_true(id1 in dead)
	assert_false(id1 in store.commits)
	assert_true(id0 in store.commits)
	assert_true(id2 in store.commits)

func test_gc_dry_run():
	var store = Store.new()
	var id0 = store.add_commit({"a": 1}, [])
	var id1 = store.add_commit({"b": 2}, [id0])
	store.create_branch("main", id0)
	var res = store.gc([], true)
	assert_true(res.ok, res.error)
	var dead = res.value
	assert_true(id1 in dead)
	assert_true(id1 in store.commits)

func test_gc_with_roots():
	var store = Store.new()
	var id0 = store.add_commit({"a": 1}, [])
	var id1 = store.add_commit({"b": 2}, [id0])
	store.create_branch("main", id0)
	var res = store.gc([id1], false)
	assert_true(res.ok, res.error)
	var dead = res.value
	assert_false(id1 in dead)
	assert_true(id1 in store.commits)

func test_save_load_empty():
	var store = Store.new()
	var path = _tmp_path()
	var sres = store.save(path)
	assert_true(sres.ok, sres.error)
	var lres = Store.load(path)
	assert_true(lres.ok, lres.error)
	var s2 = lres.value
	assert_eq(s2._next_id, 0)
	assert_eq(s2.commits.size(), 0)
	assert_eq(s2.branches.size(), 0)

func test_save_load_roundtrip():
	var store = Store.new()
	var id0 = store.add_commit({"a": 1}, [], "init")
	var id1 = store.add_commit({"a": 1, "b": 2}, [id0], "add b")
	store.create_branch("main", id1)
	var path = _tmp_path()
	var sres = store.save(path)
	assert_true(sres.ok)
	var lres = Store.load(path)
	assert_true(lres.ok)
	var s2 = lres.value
	assert_eq(s2._next_id, store._next_id)
	assert_eq(s2.branches, store.branches)
	var c0 = s2.get_commit(id0)
	assert_true(c0.ok)
	assert_eq(c0.value.message, "init")
	var c1 = s2.get_commit(id1)
	assert_true(c1.ok)
	assert_eq(c1.value.parents, [id0])
	assert_eq(c1.value.message, "add b")

func test_load_version_error():
	var path = _tmp_path()
	var f = FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(f)
	f.store_string(JSON.stringify({"version": 99, "commits": {}, "branches": {}, "next_id": 0}))
	f.close()
	var res = Store.load(path)
	assert_false(res.ok)

func test_checkout():
	var store = Store.new()
	var id = store.add_commit({"x": 1}, [])
	store.create_branch("main", id)
	var res = store.checkout("main")
	assert_true(res.ok, res.error)
	var pm = res.value
	assert_eq(pm["x"], 1)
	assert_eq(pm.commit_id, id)

func test_checkout_missing():
	var store = Store.new()
	var res = store.checkout("main")
	assert_false(res.ok)

func test_stale_commit_error():
	var store = Store.new()
	var id0 = store.add_commit({"a": 1}, [])
	var id1 = store.add_commit({"b": 2}, [id0])
	store.create_branch("main", id0)
	store.gc()
	var res = store.get_commit(id1)
	assert_false(res.ok)


func test_checkout_commit_returns_that_commits_data():
	var store = Store.new()
	var id0 = store.add_commit({"x": 1}, [])
	store.add_commit({"x": 2}, [id0])
	var res = store.checkout_commit(id0)
	assert_true(res.ok, res.error)
	assert_eq(res.value["x"], 1)
	assert_eq(res.value.commit_id, id0)

func test_checkout_commit_fails_for_unknown_id():
	var store = Store.new()
	var res = store.checkout_commit(42)
	assert_false(res.ok)

func test_rename_branch():
	var store = Store.new()
	var id = store.add_commit({}, [])
	store.create_branch("amethyst", id)
	var res = store.rename_branch("amethyst", "ruby")
	assert_true(res.ok, res.error)
	assert_eq(store.list_branches(), {"ruby": id})

func test_rename_branch_missing():
	var store = Store.new()
	assert_false(store.rename_branch("amethyst", "ruby").ok)

func test_rename_branch_to_existing():
	var store = Store.new()
	var id = store.add_commit({}, [])
	store.create_branch("ruby", id)
	store.create_branch("sapphire", id)
	assert_false(store.rename_branch("ruby", "sapphire").ok)
	assert_eq(store.list_branches(), {"ruby": id, "sapphire": id})
