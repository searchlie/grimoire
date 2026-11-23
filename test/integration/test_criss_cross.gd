extends GutTest
## criss-cross（最良の共通祖先が 2 つある）のマージは成立しない。
## 分岐点 O から x だけ動かした a1 と y だけ動かした b1 を、向きを変えて 2 回マージする
## （m_a は a1 ← b1、m_b は b1 ← a1）。m_a と m_b の最良の共通祖先は a1 と b1 の 2 つになる。

const Merge = preload("res://addons/pmap/merge.gd")

var main: Node

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = "res://levels/rooms/a/a_01.tscn"
	main.start_entrance = &"start"
	add_child_autofree(main)
	await wait_physics_frames(2)

func _head(branch: String) -> int:
	return main.store.list_branches()[branch]

## 今のブランチで位置を offset だけずらしてコミット（物理で動く前に記録する）
func _commit_moved(offset: Vector2) -> int:
	main.player.position += offset
	main.quick_save(main.current_branch)
	return _head(main.current_branch)

## criss-cross の 2 本（ruby = m_b 側、sapphire = m_a）を作る
func _make_criss_cross() -> void:
	main.switch_branch()  # O で分岐、sapphire へ
	var a1 := _commit_moved(Vector2(20, 0))
	main.switch_branch()  # ruby（O）へ
	var b1 := _commit_moved(Vector2(0, -20))
	main.merge_branch()  # m_a（ruby の b1 に sapphire の a1 を取り込む）
	assert_eq(main.current_branch, "amethyst")
	var m_a := _head("amethyst")
	main.switch_branch()  # ruby = m_a の上のコミット、sapphire へ
	main.reset_to(a1)
	main.switch_branch()  # ruby へ
	main.reset_to(b1)
	main.merge_branch()  # m_b（もう一度、O を祖先に a1 と b1 を合わせる）
	assert_eq(main.current_branch, "amethyst")
	main.switch_branch()  # ruby = m_b の上のコミット、sapphire へ
	main.reset_to(m_a)
	var bases: Array[int] = Merge.find_merge_bases(main.store, _head("ruby"), _head("sapphire"))
	assert_eq(bases, [mini(a1, b1), maxi(a1, b1)], "最良の共通祖先が a1 と b1 の 2 つ")

func test_criss_cross_merge_is_refused():
	await _make_criss_cross()
	var before: Dictionary = main.store.list_branches()
	main.merge_branch()
	assert_eq(main.current_branch, "sapphire", "マージされず、今のブランチのまま")
	assert_eq(main.store.list_branches(), before, "ブランチは 2 本のまま変わらない")

func test_criss_cross_shows_its_own_error():
	await _make_criss_cross()
	main.merge_branch()
	await wait_seconds(1.5)
	assert_eq(main.spell.text, main.CRISS_CROSS_ERROR_TEXT, "criss-cross 専用のエラー文")
