extends GutTest
## a_09（一方通行）の解法スクリプト。左上の入口から入り、右下の縦穴（下の出口）に落ちればクリア。
## マージを 5 回使い、ポーズメニューのコミットグラフで過去のコミットへ戻る（reset）。
## reset はグラフの操作の代わりに main.reset_to(id) を直接呼ぶ（グラフの Enter → 確認 OK と同じ処理）。
##
## 地形：上の通路（床 y=64）→ 縦穴（x≈300）→ 広間（床 y=192, x 128〜512）。広間には
##   真下の穴（x 192〜224, 底 y=256）と、上向きのくぼみ（x 416〜448, 天井 y=96）がある。
##   どこからも歩いて行けない区画が 3 つ：右上 P（x 480〜576, 床 y=128）、
##   左下 Q（x 128〜160 の底 y=320 ほか）、右下 G（x 512〜608, 下の出口へ抜ける）。
##
##   ほかに 1 マスの小部屋が 2 つ：右上 R（x 544〜576, 床 y=64）、左下 L（x 64〜96, 床 y=320）。
##
## マージの規則：軸ごとに、片側が LCA から動いていなければもう一方の値を採る。
## 想定の解法（壁の中に入らない）は room_steps.gd の a09_to_left_room の上に書いた。
## 別解（岩の中を経由する。座標は x, y）：
##   1. 穴の右の縁 (220,192) で分岐。一方は穴を跳び越えて (144,192)=s1、もう一方は穴の底 (220,256)。
##      マージ → (144,256) で Q へ。底に落ちて (144,320)=d をコミット。
##   2. s1 へ reset。くぼみの下 (432,192) で分岐。一方は跳んだ頂点 (432,≈125)=sA、
##      もう一方は広間の右端 (500,192)。マージ → (500,≈125) で P へ。着地して分岐（=mp）。
##   3. 一方を sA へ reset し、広間の右端 (500,192) へ歩いてコミット。mp とマージすると
##      LCA は sA なので → (500,192)。「P の子孫で広間にいる」コミットになる。
##   4. そこで分岐し、一方を d へ reset してマージ。LCA は s1 なので → (500,320)＝岩の中（=y）。
##   5. mp へ reset し、P を右端 (560,128) まで歩いて分岐。一方を y へ reset し、もう一方へ切り替えて
##      マージ。LCA は mp なので → (560,320)＝G。下の出口へ落ちる。
## 想定の解法の手順は room_steps.gd の a09_to_left_room() と a09_upper_right_then_goal()（a_04 から回る通しのテストと共通）。

const RoomSteps = preload("res://test/integration/room_steps.gd")

var main: Node
var s: RoomSteps

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = RoomSteps.A09
	main.start_entrance = &"left"
	add_child_autofree(main)
	s = RoomSteps.new(self, main)
	await wait_physics_frames(2)

func after_each():
	for a in ["move_left", "move_right", "move_up", "jump"]:
		Input.action_release(a)

## 別解：岩の中を経由する
func test_five_merges_via_wall():
	await s.land()
	s.trace("start")
	assert_almost_eq(s.player.position.y, RoomSteps.A09_CORRIDOR_Y, 2.0, "上の通路にいる")

	# 上の通路から縦穴を落ちて広間へ
	await s.walk(1, RoomSteps.A09_SHAFT_X)
	await s.land()
	s.trace("hall")
	assert_almost_eq(s.player.position.y, RoomSteps.A09_HALL_Y, 2.0, "広間に降りた")

	# --- 1. 左下 Q へ ---
	await s.walk(-1, RoomSteps.A09_PIT_EDGE_X + 20.0)
	await s.nudge(-1, RoomSteps.A09_PIT_EDGE_X)
	assert_true(s.player.is_on_floor(), "穴の右の縁に立っている")
	var pit_edge_x := s.player.position.x
	s.trace("pit edge")
	await s.press(&"switch_branch")
	assert_eq(main.current_branch, "sapphire")
	# sapphire：穴を跳び越えて左の Q の真上へ（x だけ変える）
	await s.a09_walk_over_pit(-1, RoomSteps.A09_Q_X)
	s.trace("s1")
	assert_almost_eq(s.player.position.y, RoomSteps.A09_HALL_Y, 2.0, "広間の左にいる")
	await s.press(&"quick_save")
	var s1 := s.head("sapphire")
	# ruby：穴の底へ降りる（y だけ変える）
	await s.press(&"switch_branch")
	assert_eq(main.current_branch, "ruby")
	await s.step_off(-1)
	s.trace("pit bottom")
	assert_almost_eq(s.player.position.y, RoomSteps.A09_PIT_Y, 2.0, "穴の底にいる")
	assert_almost_eq(s.player.position.x, pit_edge_x, main.POS_TOLERANCE, "分岐位置の真下")
	await s.press(&"quick_save")
	await s.press(&"merge_branch")  # マージ 1
	assert_eq(main.current_branch, "amethyst", "マージ 1")
	assert_false(s.player.in_wall)
	await s.land()
	s.trace("Q")
	assert_almost_eq(s.player.position.y, RoomSteps.A09_Q_Y, 2.0, "Q の底にいる")
	await s.press(&"quick_save")
	var d := s.head("amethyst")

	# --- 2. 右上 P へ ---
	await s.reset(s1)
	await s.land()
	s.trace("reset s1")
	assert_almost_eq(s.player.position.y, RoomSteps.A09_HALL_Y, 2.0, "s1（広間の左）に戻った")
	await s.a09_walk_over_pit(1, RoomSteps.A09_NOOK_X)
	s.trace("under nook")
	await s.press(&"switch_branch")
	assert_eq(main.current_branch, "sapphire")
	# sapphire：くぼみへ跳び、頂点（天井 y=96 に頭が当たる高さ）でコミット（y だけ変える）
	Input.action_press("jump")
	for i in 60:
		if s.player.position.y <= RoomSteps.A09_P_Y:
			break
		await wait_physics_frames(1)
	await s.press(&"quick_save")
	var s_a := s.head("sapphire")
	var s_a_y: float = main.store.checkout_commit(s_a).value["player_pos_y"] - main.room.world_offset.y
	s.trace("sA y=%s" % s_a_y)
	assert_between(s_a_y, RoomSteps.A09_P_Y - 7.0, RoomSteps.A09_P_Y, "頂点は P の床の高さ（体が P の 1 マスに収まる）")
	await s.land()
	Input.action_release("jump")
	# ruby：広間の右端へ（x だけ変える）
	await s.press(&"switch_branch")
	assert_eq(main.current_branch, "ruby")
	await s.walk(1, RoomSteps.A09_EAST_X)
	var east_x := s.player.position.x
	s.trace("east")
	await s.press(&"quick_save")
	await s.press(&"merge_branch")  # マージ 2
	assert_eq(main.current_branch, "amethyst", "マージ 2")
	assert_false(s.player.in_wall)
	await s.land()
	s.trace("P")
	assert_almost_eq(s.player.position.y, RoomSteps.A09_P_Y, 2.0, "P の床にいる")

	# --- 3. P の子孫のまま広間へ戻る ---
	await s.press(&"switch_branch")  # 分岐のコミット = mp
	var mp := s.head("ruby")
	assert_eq(main.current_branch, "sapphire")
	await s.reset(s_a)
	await s.land()
	s.trace("reset sA")
	await s.walk(1, east_x)
	s.trace("east again")
	assert_almost_eq(s.player.position.x, east_x, main.POS_TOLERANCE, "広間の右端（2 と同じ x）")
	await s.press(&"quick_save")
	await s.press(&"merge_branch")  # マージ 3
	assert_eq(main.current_branch, "amethyst", "マージ 3")
	await s.land()
	s.trace("hall from P")
	assert_almost_eq(s.player.position.y, RoomSteps.A09_HALL_Y, 2.0, "広間の右端にいる")

	# --- 4. 岩の中 (east, 320) を作る ---
	await s.press(&"switch_branch")
	assert_eq(main.current_branch, "sapphire")
	await s.reset(d)
	s.trace("reset d")
	assert_almost_eq(s.player.position.y, RoomSteps.A09_Q_Y, 2.0, "d（Q の底）に戻った")
	await s.press(&"merge_branch")  # マージ 4
	assert_eq(main.current_branch, "amethyst", "マージ 4")
	s.trace("in wall")
	assert_true(s.player.in_wall, "岩の中にいる")
	var y := s.head("amethyst")

	# --- 5. G へ ---
	await s.reset(mp)
	await s.land()
	s.trace("reset mp")
	assert_false(s.player.in_wall, "P に戻って岩から出た")
	assert_almost_eq(s.player.position.y, RoomSteps.A09_P_Y, 2.0, "P の床にいる")
	await s.walk(1, RoomSteps.A09_GOAL_X)
	s.trace("P right")
	await s.press(&"switch_branch")
	assert_eq(main.current_branch, "sapphire")
	await s.reset(y)
	assert_true(s.player.in_wall, "y（岩の中）に戻った")
	await s.press(&"switch_branch")  # 岩の中でも切り替えはできる
	assert_eq(main.current_branch, "ruby")
	assert_false(s.player.in_wall)
	await s.press(&"merge_branch")  # マージ 5
	assert_eq(main.current_branch, "amethyst", "マージ 5")
	s.trace("merged")
	assert_false(s.player.in_wall, "石の中に入っていない")
	assert_almost_eq(s.player.position.x, RoomSteps.A09_GOAL_X, main.POS_TOLERANCE, "G の上にいる")

	# G を落ちて下の出口から出る
	for i in 120:
		if main.room.scene_file_path != RoomSteps.A09:
			break
		await wait_physics_frames(1)
	s.trace("goal")
	assert_ne(main.room.scene_file_path, RoomSteps.A09, "右下の下の出口から出た")

## 想定の解法（手順と説明は room_steps.gd の a09_to_left_room）
func test_intended_solution():
	var bl := await s.a09_to_left_room()
	await s.a09_upper_right_then_goal(bl[0], bl[1])

## 別解：左下の小部屋 L へ、上の通路から入る（想定の解法の 1・2 の代わり。3〜5 は同じ）
##   1. 通路 (214,64) で分岐。一方は通路を (144,64)=c、もう一方は縦穴から広間へ降り、穴の底 (217,256) へ。
##      マージ → (144,256) で Q へ。底 (144,320) に落ちる。
##   2. そこで分岐し、一方を c へ reset して通路を (80,64)=e まで歩く。マージすると LCA は c なので
##      → (80,320)＝左下の小部屋 L。e が最後のマージの LCA になる。
func test_alt_left_room_via_corridor():
	await s.land()
	await s.walk(1, RoomSteps.A09_CORRIDOR_BRANCH_X)
	await s.press(&"switch_branch")
	assert_eq(main.current_branch, "sapphire")
	await s.walk(-1, RoomSteps.A09_Q_X)
	s.trace("c")
	await s.press(&"quick_save")
	var c := s.head("sapphire")
	await s.press(&"switch_branch")
	await s.walk(1, RoomSteps.A09_SHAFT_X)
	await s.land()
	await s.walk(-1, RoomSteps.A09_PIT_EDGE_X + 20.0)
	await s.nudge(-1, RoomSteps.A09_PIT_EDGE_X)
	await s.step_off(-1)
	s.trace("pit bottom")
	assert_almost_eq(s.player.position.x, RoomSteps.A09_CORRIDOR_BRANCH_X, main.POS_TOLERANCE, "分岐位置の真下")
	await s.press(&"quick_save")
	await s.press(&"merge_branch")  # マージ 1
	assert_eq(main.current_branch, "amethyst", "マージ 1")
	await s.land()
	s.trace("Q")
	assert_almost_eq(s.player.position.y, RoomSteps.A09_Q_Y, 2.0, "Q の底にいる")
	await s.press(&"switch_branch")
	await s.reset(c)
	s.trace("reset c")
	assert_almost_eq(s.player.position.y, RoomSteps.A09_CORRIDOR_Y, 2.0, "c（通路）に戻った")
	await s.walk(-1, RoomSteps.A09_L_X)
	await s.press(&"quick_save")
	var e := s.head("sapphire")
	await s.press(&"merge_branch")  # マージ 2
	assert_eq(main.current_branch, "amethyst", "マージ 2")
	assert_false(s.player.in_wall, "石の中に入っていない")
	await s.land()
	s.trace("L")
	assert_between(s.player.position.x, 70.5, 89.5, "左下の小部屋（x 64〜96）にいる")
	assert_almost_eq(s.player.position.y, RoomSteps.A09_Q_Y, 2.0, "左下の小部屋の床にいる")
	await s.a09_upper_right_then_goal(e, s.head("amethyst"))
