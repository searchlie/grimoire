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
## 正解の手順は room_steps.gd の a10_to_exit()（a_04 から回る通しのテストと共通）。

const RoomSteps = preload("res://test/integration/room_steps.gd")

var main: Node
var s: RoomSteps

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = RoomSteps.A10
	main.start_entrance = &"up"
	add_child_autofree(main)
	s = RoomSteps.new(self, main)
	await wait_physics_frames(2)

func after_each():
	for a in ["move_left", "move_right", "move_up", "jump"]:
		Input.action_release(a)

func test_route_to_exit():
	await s.a10_to_exit()

## 別解：穴の底のコミット q へ reset して、下の通路から鍵を持ち込む
##   0. 上の通路に乗り、そのまま穴の底 (217,160) へ落ちてコミット（=q）。ブランチが 1 本のうちのコミットなので、
##      LCA への吸着が働かず穴の中の位置のまま記録される。
##   1. 穴を右へ抜けて右の縁で分岐し、マージで鍵の小部屋へ。鍵を取る（=k）。
##   2. k で分岐し、一方を q へ reset。穴を左へ抜けて左の縦穴を落ち、下の通路を q の真下 (217,320) まで歩く
##      （y だけ）。k とマージすると LCA は q なので → (333,320)、鍵を持ったまま下の通路へ。
func test_alt_reset_to_pit_bottom():
	Input.action_press("move_right")
	for i in 120:
		if s.player.is_on_floor() and i > 3:
			break
		await wait_physics_frames(1)
	Input.action_release("move_right")
	# --- 0. 穴の底でコミット ---
	Input.action_press("move_right")
	for i in 300:
		if s.player.position.y > RoomSteps.A10_CORRIDOR_Y + 30.0 and s.player.is_on_floor():
			break
		await wait_physics_frames(1)
	Input.action_release("move_right")
	await s.land()
	s.trace("q")
	assert_almost_eq(s.player.position.y, RoomSteps.A10_PIT_Y, 2.0, "穴の底にいる")
	await s.press(&"quick_save")
	var q := s.head("amethyst")
	var q_x := s.player.position.x
	# --- 1. 鍵の小部屋へ ---
	await s.a10_cross_pit(1)
	await s.nudge(-1, RoomSteps.A10_PIT_EDGE_X)
	await s.press(&"switch_branch")
	await s.walk(1, RoomSteps.A10_ABOVE_KEY_ROOM_X)
	await s.press(&"quick_save")
	await s.press(&"switch_branch")
	await s.step_off(-1)
	await s.press(&"quick_save")
	await s.press(&"merge_branch")  # マージ 1
	assert_eq(main.current_branch, "amethyst", "マージ 1")
	await s.land()
	await s.walk(1, RoomSteps.A10_KEY_X)
	await wait_physics_frames(30)
	s.trace("k")
	assert_eq(Key.held_keys(get_tree()).size(), 1, "鍵を持っている")
	# --- 2. q へ戻って下の通路へ ---
	await s.press(&"switch_branch")
	await s.reset(q)
	await wait_physics_frames(10)
	s.trace("reset q")
	assert_false(s.player.in_wall, "石の中に入っていない")
	assert_eq(Key.held_keys(get_tree()).size(), 0, "q では鍵を持っていない")
	await s.a10_cross_pit(-1)
	await s.walk(-1, RoomSteps.A10_SHAFT_X)
	await s.land()
	assert_almost_eq(s.player.position.y, RoomSteps.A10_BOTTOM_Y, 2.0, "下の通路に着いた")
	await s.walk(1, q_x)
	s.trace("under q")
	await s.press(&"quick_save")
	await s.press(&"switch_branch")
	await s.press(&"merge_branch")  # マージ 2
	assert_eq(main.current_branch, "amethyst", "マージ 2")
	assert_false(s.player.in_wall, "石の中に入っていない")
	await s.land()
	await wait_physics_frames(30)
	s.trace("bottom with key")
	assert_almost_eq(s.player.position.y, RoomSteps.A10_BOTTOM_Y, 2.0, "下の通路にいる")
	assert_eq(Key.held_keys(get_tree()).size(), 1, "鍵を持ったまま")
	# --- 3. 扉を開けて右の出口へ ---
	await s.walk(1, RoomSteps.A10_DOOR_X)
	Input.action_press("move_up")
	await wait_physics_frames(5)
	Input.action_release("move_up")
	await wait_physics_frames(90)
	assert_true(main.room.get_node("KeyDoor").opened, "扉が開いた")
	Input.action_press("move_right")
	for i in 300:
		if main.room.scene_file_path != RoomSteps.A10:
			break
		await wait_physics_frames(1)
	Input.action_release("move_right")
	s.trace("goal")
	assert_ne(main.room.scene_file_path, RoomSteps.A10, "右の出口から出た")
