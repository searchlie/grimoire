extends GutTest
## 壊れる床（仕様 項目14）：踏むと壊れ、R・reset・再入室で HEAD の状態に戻る

const A02 := "res://levels/rooms/a/a_02.tscn"

var main: Node
var floor_node: BreakableFloor

func before_each():
	main = load("res://main/main.tscn").instantiate()
	# main.tscn の開始部屋は試作中に変わるので、テストは a_01 から始める
	main.start_room = "res://levels/rooms/a/a_01.tscn"
	main.start_entrance = &"start"
	add_child_autofree(main)
	await wait_physics_frames(2)
	floor_node = main.room.get_node("BreakableFloorRight")

## 床の真上に落として踏ませる
func _step_on_floor() -> void:
	main.player.position = floor_node.position + Vector2(0, -60)
	main.player.velocity = Vector2.ZERO
	await wait_physics_frames(30)

func test_floor_breaks_when_stepped_on():
	assert_false(floor_node.broken)
	await _step_on_floor()
	assert_true(floor_node.broken, "上から乗ると壊れる")
	# 壊れた直後は落ち始めたばかりなので、床より下に出るまで待つ（固定フレームだと境目でぶれる）
	for i in 60:
		if main.player.position.y > floor_node.position.y:
			break
		await wait_physics_frames(1)
	assert_gt(main.player.position.y, floor_node.position.y, "床を抜けて下へ落ちる")

func test_quick_load_restores_floor():
	await _step_on_floor()
	main.quick_load(main.current_branch)
	assert_false(floor_node.broken, "R で床も HEAD の状態に戻る")

func test_commit_after_break_keeps_it_broken():
	await _step_on_floor()
	main.quick_save(main.current_branch)
	floor_node.broken = false
	main.quick_load(main.current_branch)
	assert_true(floor_node.broken, "壊れた後のコミットには壊れた状態が記録される")

func test_reset_to_first_commit_restores_floor():
	await _step_on_floor()
	main.quick_save(main.current_branch)
	main.reset_to(0)
	assert_false(floor_node.broken)

func test_reentry_keeps_uncommitted_room_state():
	await _step_on_floor()  # コミットせずに壊す
	main.enter_room(A02, &"left")
	main.enter_room("res://levels/rooms/a/a_01.tscn", &"right")
	var reentered: BreakableFloor = main.room.get_node("BreakableFloorRight")
	assert_true(reentered.broken, "再入室では退室時の部屋の状態（未コミットの変更を含む）に戻る")
	main.quick_load(main.current_branch)
	assert_false(reentered.broken, "R で HEAD の状態（壊れる前）に戻る")

func test_other_room_state_is_restored_by_reset():
	await _step_on_floor()
	main.quick_save(main.current_branch)  # a_01 の床が壊れた状態を記録
	main.enter_room(A02, &"left")
	main.reset_to(0)  # a_01 の最初のコミットへ（部屋も戻る）
	assert_eq(main.room.scene_file_path, "res://levels/rooms/a/a_01.tscn")
	assert_false(main.room.get_node("BreakableFloorRight").broken, "全部屋の状態が記録時点に戻る")

func test_edge_does_not_break_until_center():
	# 右端に乗るだけでは壊れない
	main.player.position = floor_node.position + Vector2(12, -60)
	main.player.velocity = Vector2.ZERO
	await wait_physics_frames(30)
	assert_false(floor_node.broken, "端に乗っただけでは壊れない")
	# 中心まで来たら壊れる
	main.player.position.x = floor_node.position.x
	await wait_physics_frames(3)
	assert_true(floor_node.broken, "中心まで来たら壊れる")

func test_touching_from_below_does_not_break():
	# 下から跳び上がって頂点で床の真ん中に重なった状態（速度 0）。踏んでいないので壊れない
	main.player.position = floor_node.position + Vector2(0, -4)
	main.player.velocity = Vector2.ZERO
	await wait_physics_frames(10)
	assert_false(floor_node.broken, "下から触れただけでは壊れない")
