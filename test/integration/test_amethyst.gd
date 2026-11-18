extends GutTest
## ブランチが 1 本のときは amethyst。分岐で ruby（元の側）/ sapphire（新しい側）、マージで amethyst に戻る

var main: Node

func before_each():
	main = load("res://main/main.tscn").instantiate()
	# main.tscn の開始部屋は試作中に変わるので、テストは a_01 から始める
	main.start_room = "res://levels/rooms/a/a_01.tscn"
	main.start_entrance = &"start"
	add_child_autofree(main)
	await wait_physics_frames(2)

func test_starts_as_amethyst():
	assert_eq(main.current_branch, "amethyst")
	assert_eq(main.store.list_branches().keys(), ["amethyst"])

func test_branch_renames_origin_to_ruby_and_moves_to_sapphire():
	main.switch_branch()
	assert_eq(main.current_branch, "sapphire")
	var branches: Dictionary = main.store.list_branches()
	assert_eq(branches.keys().size(), 2)
	assert_true(branches.has("ruby"))
	assert_true(branches.has("sapphire"))

func test_switch_after_branch_goes_to_ruby():
	main.switch_branch()
	main.switch_branch()
	assert_eq(main.current_branch, "ruby")

func test_merge_returns_to_amethyst():
	main.switch_branch()
	main.merge_branch()
	assert_eq(main.current_branch, "amethyst")
	assert_eq(main.store.list_branches().keys(), ["amethyst"])

func test_branch_again_after_merge():
	main.switch_branch()
	main.merge_branch()
	main.switch_branch()
	assert_eq(main.current_branch, "sapphire")
	assert_true(main.store.list_branches().has("ruby"))

## もう一方のブランチを消す（ポーズメニューから）。残った側が amethyst になり、位置もコミットもそのまま
func test_delete_other_branch_returns_to_amethyst():
	main.switch_branch()
	# ruby にだけコミットを足してから sapphire に戻る
	main.switch_branch()
	main.try_commit()
	main.switch_branch()
	var head: int = main.store.list_branches()["sapphire"]
	var ruby_head: int = main.store.list_branches()["ruby"]
	assert_ne(ruby_head, head)
	var pos: Vector2 = main.player.position
	main.delete_other_branch()
	assert_eq(main.current_branch, "amethyst")
	assert_eq(main.store.list_branches(), {"amethyst": head})
	assert_eq(main.player.position, pos)
	# 消したブランチのコミットは GC までは残る
	assert_true(main.store.commits.has(ruby_head))

func test_delete_other_branch_from_ruby():
	main.switch_branch()
	main.switch_branch()
	var head: int = main.store.list_branches()["ruby"]
	main.delete_other_branch()
	assert_eq(main.current_branch, "amethyst")
	assert_eq(main.store.list_branches(), {"amethyst": head})

func test_delete_other_branch_does_nothing_with_one_branch():
	var before: Dictionary = main.store.list_branches()
	main.delete_other_branch()
	assert_eq(main.current_branch, "amethyst")
	assert_eq(main.store.list_branches(), before)

func test_branch_again_after_delete():
	main.switch_branch()
	main.delete_other_branch()
	main.switch_branch()
	assert_eq(main.current_branch, "sapphire")
	assert_true(main.store.list_branches().has("ruby"))
