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

## 保存後に LCA が変わるケース：sapphire が B → C(=B+5px) と保存したあと、ruby を B へ reset して
## LCA を B にする。C は B 基準では吸着されていない
func _lca_changed_after_save() -> Vector2:
	var a := _branch_at_lca()  # 現在 sapphire
	main.player.position = a + Vector2(100, 0)
	var b_id: int = main.quick_save("sapphire")
	var b := _head_pos("sapphire")
	main.player.position = b + Vector2(5, 0)
	main.quick_save("sapphire")
	main.current_branch = "ruby"
	main.reset_to(b_id)  # LCA が b になる
	return b

func test_line_hidden_when_within_tolerance_of_new_lca():
	_lca_changed_after_save()
	main.player.position = _head_pos("ruby") + Vector2(-40, 0)
	main.quick_save("ruby")
	assert_false(main.lca_to_sapphire.visible, "新しい LCA から許容内なら動いていない扱い")
	assert_true(main.lca_to_ruby.visible)

func test_merge_succeeds_when_within_tolerance_of_new_lca():
	var b := _lca_changed_after_save()
	main.player.position = b + Vector2(-40, 0)
	main.quick_save("ruby")
	main.merge_branch()
	assert_eq(main.store.list_branches().keys(), ["amethyst"], "sapphire は新しい LCA から動いていない扱い")
	assert_eq(_head_pos("amethyst"), b + Vector2(-40, 0), "動いた側（ruby）の値を採る")

func test_merge_conflicts_when_both_moved_differently():
	_move_both_by(40.0, main.POS_TOLERANCE + 0.5)
	var commits_before: int = main.store.commits.size()
	main.merge_branch()
	assert_eq(main.store.list_branches().size(), 2, "許容外のずれはコンフリクト")
	assert_eq(main.store.commits.size(), commits_before, "失敗時に孤立コミットを作らない")

## エネルギーライン：座標がコンフリクトしないときだけ出す（A06 の説明）
func test_lines_shown_when_both_moved_same_dx():
	_move_both_by(40.0, 0.4)
	assert_true(main.lca_to_ruby.visible, "同じ Δx はコンフリクトしない")
	assert_true(main.lca_to_sapphire.visible)

func test_lines_hidden_when_both_moved_different_dx():
	_move_both_by(40.0, main.POS_TOLERANCE + 0.5)
	assert_false(main.lca_to_ruby.visible, "違う Δx はコンフリクト")
	assert_false(main.lca_to_sapphire.visible)
	assert_true(main.lca.visible, "分岐点のアメジストは出したまま")

func test_lines_shown_when_one_moved_x_other_moved_y():
	var lca := _branch_at_lca()  # 現在 sapphire
	main.player.position = lca + Vector2(40, 0)
	main.quick_save("ruby")
	main.player.position = lca + Vector2(0, -40)
	main.quick_save("sapphire")
	assert_true(main.lca_to_ruby.visible, "横と縦はコンフリクトしない")
	assert_true(main.lca_to_sapphire.visible)
