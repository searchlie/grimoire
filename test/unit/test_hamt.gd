extends GutTest

const Hamt = preload("res://addons/pmap/hamt.gd")

func test_hamt_empty_get():
	var node = Hamt.EMPTY
	var caught = false
	# hamt_get should fail; we call via wrapper to avoid crash
	var res = Hamt.hamt_get(node, Hamt._hash("missing"), "missing")
	assert_null(res)  # returns null on error (KeyError equivalent)

func test_hamt_set_and_get():
	var root = Hamt.EMPTY
	var r = Hamt.hamt_set(root, Hamt._hash("a"), "a", 1)
	assert_true(r[1])  # is_new
	root = r[0]
	assert_eq(Hamt.hamt_get(root, Hamt._hash("a"), "a"), 1)

func test_hamt_overwrite():
	var root = Hamt.EMPTY
	var r1 = Hamt.hamt_set(root, Hamt._hash("a"), "a", 1)
	var r2 = Hamt.hamt_set(r1[0], Hamt._hash("a"), "a", 2)
	assert_false(r2[1])  # not new key
	assert_eq(Hamt.hamt_get(r2[0], Hamt._hash("a"), "a"), 2)

func test_hamt_remove():
	var root = Hamt.EMPTY
	var r1 = Hamt.hamt_set(root, Hamt._hash("a"), "a", 1)
	var r2 = Hamt.hamt_remove(r1[0], Hamt._hash("a"), "a")
	assert_true(r2[1])  # was_found
	var v = Hamt.hamt_get(r2[0], Hamt._hash("a"), "a")
	assert_null(v)  # KeyError -> null

func test_hamt_remove_missing():
	var root = Hamt.EMPTY
	var r = Hamt.hamt_remove(root, Hamt._hash("x"), "x")
	assert_false(r[1])

func test_hamt_iter_empty():
	var items = Hamt.hamt_iter(Hamt.EMPTY)
	assert_eq(items.size(), 0)

func test_hamt_iter_multiple():
	var root = Hamt.EMPTY
	root = Hamt.hamt_set(root, Hamt._hash("a"), "a", 1)[0]
	root = Hamt.hamt_set(root, Hamt._hash("b"), "b", 2)[0]
	root = Hamt.hamt_set(root, Hamt._hash("c"), "c", 3)[0]
	var items = Hamt.hamt_iter(root)
	assert_eq(items.size(), 3)
	var dict = {}
	for item in items:
		dict[item[0]] = item[1]
	assert_eq(dict, {"a": 1, "b": 2, "c": 3})

func test_hamt_from_dict():
	var res = Hamt.hamt_from_dict({"x": 10, "y": 20})
	var root = res[0]
	assert_eq(res[1], 2)  # size
	assert_eq(Hamt.hamt_get(root, Hamt._hash("x"), "x"), 10)
	assert_eq(Hamt.hamt_get(root, Hamt._hash("y"), "y"), 20)

func test_hamt_large_correctness():
	var root = Hamt.EMPTY
	var n = 1000
	for i in range(n):
		var r = Hamt.hamt_set(root, Hamt._hash("k" + str(i)), "k" + str(i), i * 2)
		root = r[0]
	assert_eq(Hamt.hamt_iter(root).size(), n)
	for i in range(n):
		assert_eq(Hamt.hamt_get(root, Hamt._hash("k" + str(i)), "k" + str(i)), i * 2)

func test_hamt_remove_all_large():
	var root = Hamt.EMPTY
	var n = 100
	for i in range(n):
		var r = Hamt.hamt_set(root, Hamt._hash("k" + str(i)), "k" + str(i), i)
		root = r[0]
	for i in range(n):
		var r = Hamt.hamt_remove(root, Hamt._hash("k" + str(i)), "k" + str(i))
		assert_true(r[1])
		root = r[0]
	assert_eq(Hamt.hamt_iter(root).size(), 0)
