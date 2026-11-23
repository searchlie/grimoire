extends GutTest
## a_10（行きて帰りし物語）の解法スクリプト。上の入口から入り、鍵で扉を開けて右の出口から出ればクリア。
##
## 地形：左に縦穴（x 32〜128）があり、上の入口から下の通路（床 y=320）まで続く。
##   縦穴の途中から右へ上の通路（床 y=96、x 128〜288）が伸び、途中に小さな穴（x 192〜224、底 y=160）がある。
##   上の通路は高さ 1 マスでほとんど跳べず、穴は跳び越えられない。いったん穴の底に落ち、
##   向こう側の壁に押し付けながら跳べば反対側の縁へ抜けられる。
##   鍵（x=336）のある小部屋（x 256〜352、床 y=160）は上の通路とも下の通路ともつながっていない。
##   下の通路の扉（x=435）は鍵で開き、その先が右の出口。
## 正解（座標は x, y）：
##   1. 落ちながら右へ寄って上の通路に乗る。穴を右へ抜け、穴の右の縁 (221,96) で分岐。
##      一方は通路を (273,96) へ（x だけ）、もう一方は穴の底へ（y だけ）。
##      マージ → (273,160) で鍵の小部屋へ。右へ歩いて鍵を取る（=k (334,160)）。
##   2. k で分岐。一方は真上の縦の部分（x 320〜352）で跳び、頂点 (334,≈92) でコミット（y だけ）。
##      頂点の高さは上の通路の床（y=96）とほぼ同じ。もう一方は小部屋を左 (273,160) へ歩く（x だけ）。
##      マージ → (273,≈92) で鍵を持ったまま上の通路へ戻る。
##   3. 穴を左へ抜け、左の縦穴を下の通路まで落ちる。扉の前で ↑ を押して開け、右の出口から出る。
const A10 := "res://levels/rooms/a/a_10.tscn"
## 上の通路の小さな穴（x 192〜224）の右の縁で分岐する x。半幅 6.5px ぶん x=217.5 まで立っていられるが、
## 1 回寄せると数 px 進むので余裕を見る。穴に降りると x≈217.5 になり、差は POS_TOLERANCE（8px）以内
const PIT_EDGE_X := 224.0
## 上の通路で鍵の小部屋の真上になる x（通路の右端の壁は x=288。鍵の小部屋は x 256〜352）
const ABOVE_KEY_ROOM_X := 270.0
## 鍵の小部屋で鍵を取ったあとに立つ x（真上の縦の部分 x 320〜352 で跳べる位置）
const KEY_X := 330.0
## 扉（x=435）の手前
const DOOR_X := 415.0
const CORRIDOR_Y := 96.0
const PIT_Y := 160.0
const BOTTOM_Y := 320.0
## 縦穴の右の壁（x=128）。これより左へ歩くと縦穴に落ちる
const SHAFT_X := 110.0

var main: Node
var player: CharacterBody2D

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A10
	main.start_entrance = &"up"
	add_child_autofree(main)
	player = main.player
	await wait_physics_frames(2)

func after_each():
	for a in ["move_left", "move_right", "move_up", "jump"]:
		Input.action_release(a)

func _trace(label: String) -> void:
	gut.p("%s pos=%s floor=%s keys=%d room=%s branch=%s" % [label, player.position, player.is_on_floor(),
		Key.held_keys(get_tree()).size(), main.room.scene_file_path.get_file(), main.current_branch])

## C・切替・マージなどの操作をキー入力と同じ経路（main._input）で送る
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

func _head(branch: String) -> int:
	return main.store.list_branches()[branch]

## ポーズメニューのグラフで cid を選んで戻るのと同じ
func _reset(cid: int) -> void:
	main.reset_to(cid)
	await wait_physics_frames(2)

func _land(frames := 180) -> void:
	await wait_physics_frames(2)
	for i in frames:
		if player.is_on_floor():
			return
		await wait_physics_frames(1)

func _past(x: float, dir: float) -> bool:
	return player.position.x * dir >= x * dir

## dir 方向へ歩き、x を越えたら止まる
func _walk(dir: float, x: float) -> void:
	var key := "move_right" if dir > 0 else "move_left"
	Input.action_press(key)
	for i in 600:
		if _past(x, dir):
			break
		await wait_physics_frames(1)
	Input.action_release(key)
	await wait_physics_frames(2)

## 1 フレームずつ dir 方向へ寄せ、x を越えたら止まる（縁から落ちないよう少しずつ）
func _nudge(dir: float, x: float) -> void:
	var key := "move_right" if dir > 0 else "move_left"
	for i in 120:
		if _past(x, dir):
			break
		Input.action_press(key)
		await wait_physics_frames(1)
		Input.action_release(key)
		await wait_physics_frames(3)
	await wait_physics_frames(5)

## 縁から 1 フレームずつ dir 方向へ寄せ、床から離れたら止まる（x をなるべく変えずに降りる）
func _step_off(dir: float) -> void:
	var key := "move_right" if dir > 0 else "move_left"
	for i in 60:
		if not player.is_on_floor():
			break
		Input.action_press(key)
		await wait_physics_frames(1)
		Input.action_release(key)
		await wait_physics_frames(1)
	await _land()

## 上の通路の小さな穴を dir 方向へ越える。通路は高さ 1 マスでほとんど跳べないので、
## いったん穴の底に落ち、向こう側の壁に押し付けながら跳んで縁へ抜ける
func _cross_pit(dir: float) -> void:
	var key := "move_right" if dir > 0 else "move_left"
	Input.action_press(key)
	for i in 300:
		if player.position.y > CORRIDOR_Y + 30.0 and player.is_on_floor():
			break
		await wait_physics_frames(1)
	Input.action_press("jump")
	for i in 120:
		if player.is_on_floor() and player.position.y < CORRIDOR_Y + 2.0:
			break
		await wait_physics_frames(1)
	Input.action_release("jump")
	Input.action_release(key)
	await _land()

func test_route_to_exit():
	# 落ちながら右へ寄り、上の通路に乗る
	Input.action_press("move_right")
	for i in 120:
		if player.is_on_floor() and i > 3:
			break
		await wait_physics_frames(1)
	Input.action_release("move_right")
	_trace("corridor")
	assert_almost_eq(player.position.y, CORRIDOR_Y, 2.0, "上の通路に乗った")

	# --- 1. 鍵の小部屋へ ---
	await _cross_pit(1)
	await _nudge(-1, PIT_EDGE_X)
	assert_true(player.is_on_floor(), "穴の右の縁に立っている")
	var edge_x := player.position.x
	_trace("pit edge")
	await _press(&"switch_branch")
	assert_eq(main.current_branch, "sapphire")
	await _walk(1, ABOVE_KEY_ROOM_X)  # x だけ変える
	_trace("above key room")
	assert_almost_eq(player.position.y, CORRIDOR_Y, 2.0, "上の通路にいる")
	await _press(&"quick_save")
	await _press(&"switch_branch")
	assert_eq(main.current_branch, "ruby")
	await _step_off(-1)  # 穴の底へ（y だけ変える）
	_trace("pit bottom")
	assert_almost_eq(player.position.y, PIT_Y, 2.0, "穴の底にいる")
	assert_almost_eq(player.position.x, edge_x, main.POS_TOLERANCE, "分岐位置の真下")
	await _press(&"quick_save")
	await _press(&"merge_branch")  # マージ 1
	assert_eq(main.current_branch, "amethyst", "マージ 1")
	assert_false(player.in_stone, "石の中に入っていない")
	await _land()
	_trace("key room")
	assert_almost_eq(player.position.y, PIT_Y, 2.0, "鍵の小部屋の床にいる")
	var key_room_x := player.position.x
	await _walk(1, KEY_X)
	await wait_physics_frames(30)
	_trace("k")
	assert_eq(Key.held_keys(get_tree()).size(), 1, "鍵を持っている")

	# --- 2. 鍵を持ったまま上の通路へ戻る ---
	await _press(&"switch_branch")
	assert_eq(main.current_branch, "sapphire")
	Input.action_press("jump")  # 真上の縦の部分で跳び、頂点が上の通路の床の高さに来たらコミット（y だけ）
	for i in 60:
		if player.position.y <= CORRIDOR_Y:
			break
		await wait_physics_frames(1)
	await _press(&"quick_save")
	var apex_y: float = main.store.checkout_commit(_head("sapphire")).value["player_pos_y"] - main.room.world_offset.y
	_trace("apex y=%s" % apex_y)
	assert_between(apex_y, CORRIDOR_Y - 7.0, CORRIDOR_Y, "頂点は上の通路の床の高さ（体が通路の 1 マスに収まる）")
	await _land()
	Input.action_release("jump")
	await _press(&"switch_branch")
	assert_eq(main.current_branch, "ruby")
	await _walk(-1, key_room_x)  # 小部屋を左へ（x だけ）
	_trace("key room left")
	await _press(&"quick_save")
	await _press(&"merge_branch")  # マージ 2
	assert_eq(main.current_branch, "amethyst", "マージ 2")
	assert_false(player.in_stone, "石の中に入っていない")
	await _land()
	await wait_physics_frames(30)
	_trace("back on corridor")
	assert_almost_eq(player.position.y, CORRIDOR_Y, 2.0, "上の通路に戻った")
	assert_eq(Key.held_keys(get_tree()).size(), 1, "鍵を持ったまま")

	# --- 3. 下の通路へ降りて扉を開け、右の出口へ ---
	await _cross_pit(-1)
	_trace("left of pit")
	await _walk(-1, SHAFT_X)  # 縦穴に落ちる
	await _land()
	_trace("bottom")
	assert_almost_eq(player.position.y, BOTTOM_Y, 2.0, "下の通路に着いた")
	assert_eq(Key.held_keys(get_tree()).size(), 1, "鍵を持ったまま")
	await _walk(1, DOOR_X)
	Input.action_press("move_up")
	await wait_physics_frames(5)
	Input.action_release("move_up")
	await wait_physics_frames(90)
	_trace("door")
	assert_true(main.room.get_node("KeyDoor").opened, "扉が開いた")
	Input.action_press("move_right")
	for i in 300:
		if main.room.scene_file_path != A10:
			break
		await wait_physics_frames(1)
	Input.action_release("move_right")
	_trace("goal")
	assert_ne(main.room.scene_file_path, A10, "右の出口から出た")

## 別解：穴の底のコミット q へ reset して、下の通路から鍵を持ち込む
##   0. 上の通路に乗り、そのまま穴の底 (217,160) へ落ちてコミット（=q）。ブランチが 1 本のうちのコミットなので、
##      LCA への吸着が働かず穴の中の位置のまま記録される。
##   1. 穴を右へ抜けて右の縁で分岐し、マージで鍵の小部屋へ。鍵を取る（=k）。
##   2. k で分岐し、一方を q へ reset。穴を左へ抜けて左の縦穴を落ち、下の通路を q の真下 (217,320) まで歩く
##      （y だけ）。k とマージすると LCA は q なので → (333,320)、鍵を持ったまま下の通路へ。
func test_alt_reset_to_pit_bottom():
	Input.action_press("move_right")
	for i in 120:
		if player.is_on_floor() and i > 3:
			break
		await wait_physics_frames(1)
	Input.action_release("move_right")
	# --- 0. 穴の底でコミット ---
	Input.action_press("move_right")
	for i in 300:
		if player.position.y > CORRIDOR_Y + 30.0 and player.is_on_floor():
			break
		await wait_physics_frames(1)
	Input.action_release("move_right")
	await _land()
	_trace("q")
	assert_almost_eq(player.position.y, PIT_Y, 2.0, "穴の底にいる")
	await _press(&"quick_save")
	var q := _head("amethyst")
	var q_x := player.position.x
	# --- 1. 鍵の小部屋へ ---
	await _cross_pit(1)
	await _nudge(-1, PIT_EDGE_X)
	await _press(&"switch_branch")
	await _walk(1, ABOVE_KEY_ROOM_X)
	await _press(&"quick_save")
	await _press(&"switch_branch")
	await _step_off(-1)
	await _press(&"quick_save")
	await _press(&"merge_branch")  # マージ 1
	assert_eq(main.current_branch, "amethyst", "マージ 1")
	await _land()
	await _walk(1, KEY_X)
	await wait_physics_frames(30)
	_trace("k")
	assert_eq(Key.held_keys(get_tree()).size(), 1, "鍵を持っている")
	# --- 2. q へ戻って下の通路へ ---
	await _press(&"switch_branch")
	await _reset(q)
	await wait_physics_frames(10)
	_trace("reset q")
	assert_false(player.in_stone, "石の中に入っていない")
	assert_eq(Key.held_keys(get_tree()).size(), 0, "q では鍵を持っていない")
	await _cross_pit(-1)
	await _walk(-1, SHAFT_X)
	await _land()
	assert_almost_eq(player.position.y, BOTTOM_Y, 2.0, "下の通路に着いた")
	await _walk(1, q_x)
	_trace("under q")
	await _press(&"quick_save")
	await _press(&"switch_branch")
	await _press(&"merge_branch")  # マージ 2
	assert_eq(main.current_branch, "amethyst", "マージ 2")
	assert_false(player.in_stone, "石の中に入っていない")
	await _land()
	await wait_physics_frames(30)
	_trace("bottom with key")
	assert_almost_eq(player.position.y, BOTTOM_Y, 2.0, "下の通路にいる")
	assert_eq(Key.held_keys(get_tree()).size(), 1, "鍵を持ったまま")
	# --- 3. 扉を開けて右の出口へ ---
	await _walk(1, DOOR_X)
	Input.action_press("move_up")
	await wait_physics_frames(5)
	Input.action_release("move_up")
	await wait_physics_frames(90)
	assert_true(main.room.get_node("KeyDoor").opened, "扉が開いた")
	Input.action_press("move_right")
	for i in 300:
		if main.room.scene_file_path != A10:
			break
		await wait_physics_frames(1)
	Input.action_release("move_right")
	_trace("goal")
	assert_ne(main.room.scene_file_path, A10, "右の出口から出た")
