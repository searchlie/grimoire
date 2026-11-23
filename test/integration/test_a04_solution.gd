extends GutTest
## a_04（足し算の記号）の解法スクリプト。a_03 の解法から続けて、a_04 の右上の区画に着けばクリア。
## 各部屋の解き方は room_steps.gd（各部屋の test_aXX_solution.gd と同じ手順）。
## reset はグラフの操作の代わりに main.reset_to(id) を直接呼ぶ（グラフの Enter → 確認 OK と同じ処理）。
##
## a_04 は「＋」の壁で 4 区画に分かれる。上の区画の床は y=128、下の区画の床は y=320。
##   左下：左の出口 → a_06、床の穴（x 192〜256）→ a_03
##   右下：右の出口 ← a_05 の左下の出口
##   左上：左の出口 ← a_07 の右下の出口（a_07 の下の通路を歩くだけ）
##   右上（ゴール）：歩いては入れない
## 右上へは、左下のコミット L を LCA に、左上（L の真上、y だけ）と右下（x だけ）をマージしてワープする。
##
## 正解（座標は部屋ごとの x, y）：
##   1. a_03 の解法で a_04 の左下へ。行き止まり側のブランチを削除し、L (272,320) でコミット。
##   2. 右下へ：左下の穴を跳び越えて左の出口から a_06 → a_07 → a_08 → a_09 → a_10 → a_05 と各部屋の解法で進み、
##      a_05 の左下の出口から a_04 の右下へ。着いた所でコミット（=R）。
##   3. 左上へ：L へ reset（途中の部屋で分岐・マージするので、ブランチは 1 本のまま。R はグラフに残る）。
##      もう一度 a_06 を解いて a_07 の下の通路を歩き、a_04 の左上へ。L の真上 (272,128) でコミット（=U）。
##   4. U で分岐し、片方を R へ reset してマージ。LCA は L なので → 右下の x と左上の y ＝右上。

const RoomSteps = preload("res://test/integration/room_steps.gd")
const A04 := "res://levels/rooms/a/a_04.tscn"
const A06 := "res://levels/rooms/a/a_06.tscn"
const A05 := "res://levels/rooms/a/a_05.tscn"
const LOWER_Y := 320.0
const UPPER_Y := 128.0

var main: Node
var s

func before_each():
	# 行き止まりの決定は static なので、テストごとに消す
	RoomExit.dead_end_choice.clear()
	main = load("res://main/main.tscn").instantiate()
	main.start_room = RoomSteps.A03
	main.start_entrance = &"left"
	add_child_autofree(main)
	s = RoomSteps.new(self, main)
	await wait_physics_frames(2)

func after_each():
	for a in ["move_left", "move_right", "move_up", "jump", "delete_branch"]:
		Input.action_release(a)
	RoomExit.dead_end_choice.clear()

## 左下の穴（x 192〜256）を跳び越えて、左の出口から a_06 へ
func _lower_left_to_a06() -> void:
	await s.land()
	await s.frames(10)  # reset 直後は物理が数フレーム止まるので、落ち着いてから跳ぶ
	await s.jump(-1, 252.0, 180.0)
	assert_almost_eq(s.player.position.y, LOWER_Y, 2.0, "穴の左の床に着いた")
	await s.walk_out(-1, A04)
	assert_eq(main.room.scene_file_path, A06, "a_06 に着いた")

func test_reach_upper_right():
	# --- 1. a_03 → a_04 の左下 ---
	await s.solve_a03()
	await s.land()
	await s.delete_other_branch()
	s.trace("L")
	assert_lt(s.player.position.x, 288.0, "左下の区画")
	assert_almost_eq(s.player.position.y, LOWER_Y, 2.0, "下の区画の床")
	await s.press(&"quick_save")
	var l: int = s.head("amethyst")
	var l_x: float = s.player.position.x

	# --- 2. 右下へ（a_06 → a_07 → a_08 → a_09 → a_10 → a_05 → a_04 の右下）---
	await _lower_left_to_a06()
	await s.solve_a06()
	await s.solve_a07()
	await s.solve_a08()
	await s.solve_a09()
	await s.solve_a10()
	await s.solve_a05()
	s.trace("R")
	assert_gt(s.player.position.x, 352.0, "右下の区画")
	assert_almost_eq(s.player.position.y, LOWER_Y, 2.0, "下の区画の床")
	await s.press(&"quick_save")
	var r: int = s.head("amethyst")
	var r_x: float = s.player.position.x

	# --- 3. 左上へ（L へ戻って a_06 → a_07 の下の通路 → a_04 の左上）---
	# 途中の部屋で分岐・マージするので、ブランチは 1 本のまま L へ戻る（R はグラフに残る）
	await s.reset(l)
	s.trace("reset L")
	assert_eq(main.room.scene_file_path, A04, "L（a_04 の左下）に戻った")
	assert_almost_eq(s.player.position.y, LOWER_Y, 2.0, "下の区画の床")
	await _lower_left_to_a06()
	await s.solve_a06()
	await s.a07_to_a04()
	s.trace("upper left")
	assert_almost_eq(s.player.position.y, UPPER_Y, 2.0, "上の区画の床")
	await s.walk(1, l_x)
	s.trace("U")
	assert_almost_eq(s.player.position.x, l_x, main.POS_TOLERANCE, "L の真上")
	await s.press(&"quick_save")

	# --- 4. 右上へ ---
	await s.press(&"switch_branch")  # U で分岐
	assert_eq(main.current_branch, "sapphire")
	await s.reset(r)  # 片方を R へ
	s.trace("reset R")
	assert_gt(s.player.position.x, 352.0, "R（右下）に戻った")
	await s.merge("a_04")
	await s.land()
	s.trace("goal")
	assert_eq(main.room.scene_file_path, A04, "a_04 にいる")
	assert_almost_eq(s.player.position.x, r_x, main.POS_TOLERANCE, "右下と同じ x")
	assert_gt(s.player.position.x, 352.0, "右上の区画（x）")
	assert_almost_eq(s.player.position.y, UPPER_Y, 2.0, "右上の区画（上の区画の床）")

## 別解：a_03 の行き止まり（a_04 の右下）を使う。マージ 3 回（a_06 の中の 1 回を含む）
##   1. a_03：左の床 B (240,320)（左の上の出口の真下）で分岐。片方は右側を登って行き止まり＝a_04 の右下へ。
##      r (371,320) でコミット。切り替えて B へ戻り、左側を登って a_04 の左下へ。L (272,320) でコミット。
##   2. 右下側のブランチを削除。a_06 → a_07 の下の通路 → a_04 の左上。L の真上 U (274,128) でコミット。
##   3. 分岐し、片方を L へ reset。左下の穴に落ちて a_03 の左側の上へ出て、真下の B の位置に落ちてコミット（=X）。
##      もう片方を r へ reset してマージ。LCA は B で、X は B から動いていないので、位置は r のまま（=m）。
##      こうして「右下にいて L を祖先に持つ」コミットができる。
##   4. m で分岐し、片方を U へ reset してマージ。LCA は L なので → 右上。
const B_X := 240.0

func test_alt_via_a03_dead_end():
	# --- 1. a_03 ---
	await s.land()
	await s.walk(1, B_X)
	await s.press(&"switch_branch")  # 分岐点 B
	await s.a03_climb(1)  # 右側：先に通った出口は行き止まり＝a_04 の右下
	s.trace("r")
	assert_eq(main.room.scene_file_path, A04, "a_04 に着いた")
	assert_gt(s.player.position.x, 352.0, "右下の区画")
	await s.press(&"quick_save")
	var r: int = s.head("sapphire")
	var r_x: float = s.player.position.x
	await s.press(&"switch_branch")  # B へ戻る（シャッターも開く）
	await s.wait_transition(A04)
	await s.frames(30)
	assert_false(main.room.get_node("Shutter").closed, "シャッターは開いている")
	await s.a03_climb(-1)  # 左側：a_04 の左下へ
	s.trace("L")
	assert_lt(s.player.position.x, 288.0, "左下の区画")
	await s.press(&"quick_save")
	var l: int = s.head("ruby")
	var l_x: float = s.player.position.x

	# --- 2. 左上へ ---
	await s.delete_other_branch()
	await _lower_left_to_a06()
	await s.solve_a06()
	await s.a07_to_a04()
	await s.walk(1, l_x)
	s.trace("U")
	assert_almost_eq(s.player.position.y, UPPER_Y, 2.0, "上の区画の床")
	await s.press(&"quick_save")
	var u: int = s.head("amethyst")

	# --- 3. 右下にいて L を祖先に持つコミットを作る ---
	await s.press(&"switch_branch")
	await s.reset(l)
	await s.land()
	await s.walk(-1, 240.0)  # 足場から左の穴へ落ちる
	await s.wait_transition(A04)
	await s.land()
	s.trace("X")
	assert_eq(main.room.scene_file_path, RoomSteps.A03, "a_03 の左側へ出た")
	assert_almost_eq(s.player.position.x, B_X, main.POS_TOLERANCE, "B の真上から落ちてきた")
	await s.press(&"quick_save")
	await s.press(&"switch_branch")
	await s.wait_transition(RoomSteps.A03)
	await s.reset(r)
	s.trace("reset r")
	await s.merge("a_04 マージ 2")
	assert_almost_eq(s.player.position.x, r_x, main.POS_TOLERANCE, "位置は r のまま")

	# --- 4. 右上へ ---
	await s.press(&"switch_branch")
	await s.reset(u)
	await s.merge("a_04 マージ 3")
	await s.land()
	s.trace("goal")
	assert_eq(main.room.scene_file_path, A04, "a_04 にいる")
	assert_gt(s.player.position.x, 352.0, "右上の区画（x）")
	assert_almost_eq(s.player.position.y, UPPER_Y, 2.0, "右上の区画（上の区画の床）")
