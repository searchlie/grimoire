extends GutTest
## Issue #20-1: LCA との差が許容内なら LCA の値として記録する（キャラは動かさない）

var main: Node

func before_each():
	main = load("res://main/main.tscn").instantiate()
	# main.tscn の開始部屋は試作中に変わるので、テストは a_01 から始める
	main.start_room = "res://levels/rooms/a/a_01.tscn"
	main.start_entrance = &"start"
	add_child_autofree(main)
	await wait_physics_frames(2)
	main.player.set_physics_process(false)  # 物理で位置が動かないよう止める

func _head_pos(branch: String) -> Vector2:
	var pm: Variant = main.store.checkout(branch).value
	return Vector2(pm["player_pos_x"], pm["player_pos_y"])

func _branch_at_lca() -> Vector2:
	main.switch_branch()  # amethyst → ruby、sapphire を作成（この時点が LCA）
	return _head_pos("sapphire")

func test_commit_does_not_move_player():
	var p: Vector2 = main.player.position + Vector2(3.3, 0)
	main.player.position = p
	main.quick_save("amethyst")
	assert_eq(main.player.position, p)

func test_within_tolerance_records_lca_value():
	var lca := _branch_at_lca()
	main.player.position = lca + Vector2(main.POS_TOLERANCE, -main.POS_TOLERANCE)
	main.quick_save("sapphire")
	assert_eq(_head_pos("sapphire"), lca)

func test_outside_tolerance_records_raw_value():
	var lca := _branch_at_lca()
	var p := lca + Vector2(main.POS_TOLERANCE + 0.5, 2)
	main.player.position = p
	main.quick_save("sapphire")
	assert_eq(_head_pos("sapphire"), Vector2(p.x, lca.y))

func test_single_branch_records_raw_value():
	var p: Vector2 = main.player.position + Vector2(1, 1)
	main.player.position = p
	main.quick_save("amethyst")
	assert_eq(_head_pos("amethyst"), p)

## 両ブランチを同じ Δx だけ動かす（sapphire 側に許容内のずれ jitter を足す）
func _move_both_by(dx: float, jitter: float) -> Vector2:
	var lca := _branch_at_lca()  # 現在 sapphire
	main.player.position = lca + Vector2(dx, 0)
	main.quick_save("ruby")
	main.player.position = lca + Vector2(dx + jitter, 0)
	main.quick_save("sapphire")
	return lca

func test_merge_succeeds_when_both_moved_same_dx():
	var lca := _move_both_by(40.0, 0.4)
	main.merge_branch()
	assert_eq(main.store.list_branches().keys(), ["amethyst"], "同じ Δx ならマージできる")
	assert_eq(_head_pos("amethyst"), lca + Vector2(40.4, 0), "現在のブランチ（sapphire）の値を採る")

func test_merge_succeeds_when_both_moved_within_tolerance_of_each_other():
	_move_both_by(40.0, main.POS_TOLERANCE)
	main.merge_branch()
	assert_eq(main.store.list_branches().keys(), ["amethyst"])

func test_merge_conflicts_when_both_moved_differently():
	_move_both_by(40.0, main.POS_TOLERANCE + 0.5)
	var commits_before: int = main.store.commits.size()
	main.merge_branch()
	assert_eq(main.store.list_branches().size(), 2, "許容外のずれはコンフリクト")
	assert_eq(main.store.commits.size(), commits_before, "失敗時に孤立コミットを作らない")
