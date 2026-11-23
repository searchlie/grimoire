extends GutTest
## a_01 の左の入口（戻れない入口）：入ると独り言が出て、閉じると右へ引き返す

var main: Node
var player: CharacterBody2D

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = "res://levels/rooms/a/a_01.tscn"
	main.start_entrance = &"start"
	add_child_autofree(main)
	player = main.player
	await wait_physics_frames(2)

func after_each():
	Input.action_release("move_left")
	CrystalBall.talking = false

func _accept() -> void:
	var ev := InputEventAction.new()
	ev.action = &"ui_accept"
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait_physics_frames(2)
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await wait_physics_frames(2)

func test_left_entrance_turns_back():
	Input.action_press("move_left")
	for i in 120:
		if CrystalBall.talking:
			break
		await wait_physics_frames(1)
	Input.action_release("move_left")
	assert_true(CrystalBall.talking, "左へ進むと独り言が出る（操作は止まる）")
	var stopped_x := player.position.x
	assert_eq(main.room.scene_file_path.get_file(), "a_01.tscn", "部屋は移らない")

	# 文字送り → 閉じる（タイプ中のスキップを含めて数回送る）
	for i in 10:
		if not CrystalBall.talking:
			break
		await _accept()
		await wait_physics_frames(20)
	await wait_physics_frames(30)
	assert_false(CrystalBall.talking, "閉じると操作が戻る")
	assert_gt(player.position.x, stopped_x + 16.0, "右へ引き返している")
	assert_true(player.is_physics_processing(), "プレイヤーが動ける")
