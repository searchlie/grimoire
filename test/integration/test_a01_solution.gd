extends GutTest
## レベル1（a_01）の解法スクリプト。出口から a_02 へ移ればクリア（ゴールのオブジェクトは無い）。
## 地形：左の入口から入って足場1に立つ（左へ戻ろうとすると引き返す：test_no_return.gd）。足場は 1-2 / 6-7 / 11・壊れる床(12) / 16（セル x）。
## 足場16から右上の出口へ跳ぶ。下の床に落ちると戻れない高さ。

const A02 := "res://levels/rooms/a/a_02.tscn"

var main: Node
var player: CharacterBody2D

func before_each():
	main = load("res://main/main.tscn").instantiate()
	# main.tscn の開始部屋は試作中に変わるので、テストは a_01 から始める
	main.start_room = "res://levels/rooms/a/a_01.tscn"
	main.start_entrance = &"start"
	add_child_autofree(main)
	player = main.player
	await wait_physics_frames(2)

func after_each():
	for a in ["move_left", "move_right", "jump"]:
		Input.action_release(a)

func _trace(label: String) -> void:
	gut.p("%s pos=%s floor=%s room=%s" % [label, player.position, player.is_on_floor(), main.room.scene_file_path.get_file()])

## C・R などの操作をキー入力と同じ経路（main._input）で送る
func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait_physics_frames(1)
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await wait_physics_frames(1)

## 床に着くまで待つ（最大 frames フレーム）
func _land(frames := 180) -> void:
	await wait_physics_frames(2)
	for i in frames:
		if player.is_on_floor():
			return
		await wait_physics_frames(1)

## 右へ歩き、x が edge 以上になったらジャンプ（右は押したまま）。着地したら右を離す
func _hop_right(edge: float) -> void:
	Input.action_press("move_right")
	for i in 300:
		if player.position.x >= edge:
			break
		await wait_physics_frames(1)
	Input.action_press("jump")
	await _land()
	Input.action_release("jump")
	Input.action_release("move_right")
	await wait_physics_frames(2)

## 足場16の上から右上の出口まで進む
func _exit_over_wall() -> void:
	Input.action_press("move_right")
	Input.action_press("jump")
	for i in 300:
		if main.room.scene_file_path == A02:
			break
		await wait_physics_frames(1)
	Input.action_release("jump")
	Input.action_release("move_right")

## 正解手順：壊れる床の中心を踏まずに、足場を跳んで出口へ（C・R は使わない）
func test_clean_route_reaches_exit():
	var floor_node: BreakableFloor = main.room.get_node("BreakableFloorRight")
	await _land()
	await _hop_right(90)    # 足場1 → 足場6-7
	await _hop_right(250)   # 足場6-7 → 足場11
	_trace("on 11")
	await _hop_right(387)   # 壊れる床の左端（中心から 6px より外）で踏み切って足場16へ
	assert_false(floor_node.broken, "中心を踏まなければ壊れない")
	assert_almost_eq(player.position.x, 520.0, 16.0, "足場16に着地")
	await _exit_over_wall()
	assert_eq(main.room.scene_file_path, A02, "出口から次の部屋へ移った（クリア）")

## 事故手順：足場11で C → 壊れる床を踏んで下へ落ちる → 戻れない → R で足場11へ戻り、床も直っている → クリア
func test_fall_then_reset_and_clear():
	await _land()
	await _hop_right(90)
	await _hop_right(250)
	await _press(&"quick_save")  # C
	var saved := player.position
	var floor_node: BreakableFloor = main.room.get_node("BreakableFloorRight")

	# 壊れる床の中心へ歩く
	Input.action_press("move_right")
	for i in 120:
		if floor_node.broken:
			break
		await wait_physics_frames(1)
	Input.action_release("move_right")
	assert_true(floor_node.broken, "中心まで来て壊れた")
	await _land()
	_trace("fell")
	assert_gt(player.position.y, 272.0, "下の床まで落ちた")

	# 下の床からは出口へ行けない（右へ走りながら跳び続けても a_01 のまま）
	Input.action_press("move_right")
	for i in 4:
		Input.action_press("jump")
		await wait_physics_frames(50)
		Input.action_release("jump")
		await wait_physics_frames(10)
	Input.action_release("move_right")
	assert_eq(main.room.scene_file_path.get_file(), "a_01.tscn", "下の床からは出られない")

	await _press(&"quick_load")  # R
	assert_eq(player.position, saved, "R で足場11へ戻る")
	assert_false(floor_node.broken, "R で壊れる床も元に戻る")
	await wait_physics_frames(30)  # 巻き戻しの演出が終わるまで

	await _hop_right(387)
	await _exit_over_wall()
	assert_eq(main.room.scene_file_path, A02, "やり直してクリア")
