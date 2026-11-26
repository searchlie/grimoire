extends RefCounted
## 複数の部屋にまたがる解法スクリプト用の、部屋ごとの解き方（各部屋の解法スクリプトと同じ手順）。
## 部屋に入った直後から、その部屋の出口を出て次の部屋に着くまでを 1 つの関数にしてある。
## どの関数も、ブランチが 1 本（amethyst）の状態で始まり、1 本の状態で終わる。
## 1 部屋だけの解法は各部屋の test_aXX_solution.gd にある（説明や座標の根拠もそちら）。

const A03 := "res://levels/rooms/a/a_03.tscn"
const A04 := "res://levels/rooms/a/a_04.tscn"
const A05 := "res://levels/rooms/a/a_05.tscn"
const A06 := "res://levels/rooms/a/a_06.tscn"
const A07 := "res://levels/rooms/a/a_07.tscn"
const A08 := "res://levels/rooms/a/a_08.tscn"
const A09 := "res://levels/rooms/a/a_09.tscn"
const A10 := "res://levels/rooms/a/a_10.tscn"

var t: GutTest
var main: Node
var player: CharacterBody2D

func _init(test: GutTest, main_node: Node) -> void:
	t = test
	main = main_node
	player = main.player

# ---- 共通の操作 ----

func trace(label: String) -> void:
	t.gut.p("%s pos=%s floor=%s wall=%s room=%s branch=%s" % [label, player.position, player.is_on_floor(),
		player.in_wall, main.room.scene_file_path.get_file(), main.current_branch])

func frames(n: int) -> void:
	await t.wait_physics_frames(n)

## C・切替・マージなどの操作をキー入力と同じ経路（main._input）で送る
func press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(1)
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await frames(1)

func head(branch: String) -> int:
	return main.store.list_branches()[branch]

## ポーズメニューのグラフで cid を選んで戻るのと同じ（部屋が変われば移る）
func reset(cid: int) -> void:
	main.reset_to(cid)
	for i in 120:
		if not main._transitioning:
			break
		await frames(1)
	await frames(5)

func land(n := 180) -> void:
	await frames(2)
	for i in n:
		if player.is_on_floor():
			return
		await frames(1)

func past(x: float, dir: float) -> bool:
	return player.position.x * dir >= x * dir

func _key(dir: float) -> String:
	return "move_right" if dir > 0 else "move_left"

## dir 方向へ歩き、x を越えたら止まる
func walk(dir: float, x: float) -> void:
	Input.action_press(_key(dir))
	for i in 600:
		if past(x, dir):
			break
		await frames(1)
	Input.action_release(_key(dir))
	await frames(2)

## dir 方向へ歩き、x を越えたらジャンプ。空中で stop_x を越えたら横移動をやめて着地を待つ
func jump(dir: float, x: float, stop_x: float) -> void:
	Input.action_press(_key(dir))
	for i in 300:
		if past(x, dir):
			break
		await frames(1)
	Input.action_press("jump")
	for i in 120:
		if past(stop_x, dir):
			break
		await frames(1)
	Input.action_release(_key(dir))
	await land()
	Input.action_release("jump")
	await frames(2)

## 1 フレームずつ dir 方向へ寄せ、x を越えたら止まる（縁から落ちないよう少しずつ）
func nudge(dir: float, x: float) -> void:
	for i in 120:
		if past(x, dir):
			break
		Input.action_press(_key(dir))
		await frames(1)
		Input.action_release(_key(dir))
		await frames(3)
	await frames(5)

## 縁から 1 フレームずつ dir 方向へ寄せ、床から離れたら止まる（x をなるべく変えずに降りる）
func step_off(dir: float) -> void:
	for i in 60:
		if not player.is_on_floor():
			break
		Input.action_press(_key(dir))
		await frames(1)
		Input.action_release(_key(dir))
		await frames(1)
	await land()

## その場で真上に跳び、足元が top_y より上に出たら x へ寄せて足場に乗る
func hop(top_y: float, x: float) -> void:
	Input.action_press("jump")
	var key := ""
	for i in 120:
		if key == "" and player.position.y < top_y - 2.0:
			key = "move_right" if x > player.position.x else "move_left"
			Input.action_press(key)
		if key != "" and past(x, 1.0 if key == "move_right" else -1.0):
			break
		await frames(1)
	if key != "":
		Input.action_release(key)
	await land()
	Input.action_release("jump")
	await frames(2)

## 真上に跳び、足元が y 以下に来たらコミットする（頂点でのコミット）。着地まで待つ
func commit_at_apex(y: float) -> void:
	Input.action_press("jump")
	for i in 60:
		if player.position.y <= y:
			break
		await frames(1)
	await press(&"quick_save")
	await land()
	Input.action_release("jump")

## 部屋の遷移演出が終わるまで待つ（演出中は切替を受け付けない）
func wait_transition(from_room: String) -> void:
	for i in 600:
		if main.room.scene_file_path != from_room:
			break
		await frames(1)
	for i in 120:
		if not main._transitioning:
			break
		await frames(1)
	await frames(2)

## dir 方向へ歩き続けて、部屋を出るまで待つ
func walk_out(dir: float, from_room: String) -> void:
	Input.action_press(_key(dir))
	for i in 600:
		if main.room.scene_file_path != from_room:
			break
		await frames(1)
	Input.action_release(_key(dir))
	await wait_transition(from_room)

func merge(label: String) -> void:
	await press(&"merge_branch")
	await frames(10)
	t.assert_eq(main.current_branch, "amethyst", label + "：マージできた")
	t.assert_false(player.in_wall, label + "：石の中に入っていない")

func delete_other_branch() -> void:
	Input.action_press("delete_branch")
	for i in 120:
		if main.current_branch == "amethyst":
			break
		await frames(1)
	Input.action_release("delete_branch")
	t.assert_eq(main.current_branch, "amethyst", "もう一方のブランチを削除した")

# ---- a_03（左の入口 → a_04）----

const A03_MID_X := 320.0
const A03_LEDGE_TAKEOFF := 389.0
const A03_OUTER_TAKEOFF := 470.0

## a_03 で side 側（-1 左 / 1 右）を登り、上の出口から a_04 へ出る。x は右側の値で書き、左側は折り返す
func a03_climb(side: float) -> void:
	var m := func(x: float) -> float: return A03_MID_X + side * (x - A03_MID_X)
	await walk(1 if m.call(410.0) > player.position.x else -1, m.call(410.0))
	await jump(-side, m.call(410.0), m.call(372.0))
	await frames(30)
	t.assert_almost_eq(player.position.y, 288.0, 2.0, "a_03：出っ張りに乗った")
	await jump(side, m.call(A03_LEDGE_TAKEOFF), m.call(484.0))
	await jump(-side, m.call(A03_OUTER_TAKEOFF), m.call(380.0))
	await jump(side, m.call(380.0), m.call(484.0))
	await jump(-side, m.call(A03_OUTER_TAKEOFF), m.call(380.0))
	t.assert_almost_eq(player.position.y, 64.0, 2.0, "a_03：一番上の床に着いた")
	Input.action_press("jump")
	await wait_transition(A03)
	Input.action_release("jump")
	await land()

## a_03 の解法：シャッターの真下で分岐 → 右を登って行き止まり → 切替 → 左を登って a_04 の左下。
## 終わったときはブランチが 2 本（行き止まりの側も残る）
func solve_a03() -> void:
	await land()
	await walk(1, A03_MID_X)
	await press(&"switch_branch")
	await a03_climb(1)
	t.assert_eq(main.room.scene_file_path, A04, "a_03：先に通った出口は a_04 の行き止まりへ")
	await press(&"switch_branch")
	await wait_transition(A04)
	await frames(30)
	t.assert_eq(main.room.scene_file_path, A03, "a_03：分岐点へ戻った")
	await a03_climb(-1)
	t.assert_eq(main.room.scene_file_path, A04, "a_03：a_04 の左下に着いた")

# ---- a_06（右の入口 → 上の出口 → a_07）----

const A06_MID_X := 368.0

func _a06_unlock(n: String) -> void:
	var door: KeyDoor = main.room.get_node("KeyDoor" + n)
	await walk(-1, door.position.x + 4.0)
	Input.action_press("move_up")
	await frames(2)
	Input.action_release("move_up")
	await frames(30)
	t.assert_true(door.opened, "a_06：扉%sが開いた" % n)

func solve_a06() -> void:
	await land()
	await jump(-1, 509.0, 400.0)
	await walk(-1, A06_MID_X)
	await press(&"switch_branch")
	await walk(1, 462.0)  # 右の穴で KeyA
	await land()
	await walk(-1, A06_MID_X)
	await press(&"quick_save")
	await press(&"switch_branch")
	await frames(30)
	await walk(-1, 272.0)  # 左の穴で KeyB
	await land()
	await walk(1, A06_MID_X)
	await press(&"quick_save")
	await merge("a_06")
	t.assert_eq(Key.held_keys(t.get_tree()).size(), 2, "a_06：鍵を 2 つ持っている")
	await _a06_unlock("A")
	await _a06_unlock("B")
	await walk(-1, 108.0)
	for i in 4:
		if i % 2 == 0:
			await jump(-1, 108.0, 52.0)
		else:
			await jump(1, 48.0, 108.0)
	Input.action_press("move_left")
	Input.action_press("jump")
	for i in 120:
		if player.position.x <= 80.0:
			Input.action_release("move_left")
		if main.room.scene_file_path != A06:
			break
		await frames(1)
	Input.action_release("move_left")
	Input.action_release("jump")
	await wait_transition(A06)
	t.assert_eq(main.room.scene_file_path, A07, "a_06：上の出口から a_07 へ")

# ---- a_07（下の入口 → 右下の出口 → a_04 の左上 / 右上の出口 → a_08）----

## 下の入口の足場から、間の縦穴を跳び越えて下の通路へ
func a07_to_corridor() -> void:
	await land()
	await hop(player.position.y - 32.0, 140.0)

## 下の通路を右へ歩いて、右下の出口から a_04 の左上へ
func a07_to_a04() -> void:
	await a07_to_corridor()
	await walk_out(1, A07)
	await land()
	t.assert_eq(main.room.scene_file_path, A04, "a_07：右下の出口から a_04 へ")

## a_07 の解法：縦穴を登った頂点と通路の右端をマージして右上の小部屋へ → 右上の出口から a_08
func solve_a07() -> void:
	await land()
	var start := player.position
	await press(&"switch_branch")
	await frames(30)
	for step in [[256.0, 48.0], [192.0, 112.0], [128.0, start.x]]:
		await hop(step[0], step[1])
	t.assert_almost_eq(player.position.y, 128.0, 2.0, "a_07：縦穴の一番上に登った")
	await press(&"quick_save")
	await press(&"switch_branch")
	await frames(30)
	await hop(start.y - 32.0, 140.0)
	await walk(1, 540.0)
	await press(&"quick_save")
	await merge("a_07")
	await land()
	t.assert_almost_eq(player.position.y, 128.0, 2.0, "a_07：右上の小部屋に着いた")
	await walk_out(1, A07)
	t.assert_eq(main.room.scene_file_path, A08, "a_07：右上の出口から a_08 へ")

# ---- a_08（左の入口 → 右の出口 → a_09）----
# 説明と座標の根拠は test_a08_solution.gd。

## 右の床の左端で分岐する x
const A08_EDGE_X := 126.0
## 縦穴の手前で跳ぶ x
const A08_JUMP_X := 65.5
## 右の床で歩いていく x（右下の廊下の真上）
const A08_RIGHT_X := 560.0
## 縦穴を落ちながらコミットする高さ
const A08_FALL_COMMIT_Y := 312.0

## 入口から、マージで右下の廊下に着くまで（出口へは出ない）
func a08_to_corridor() -> void:
	await land()
	# 縦穴を跳び越えて右の床へ
	Input.action_press("move_right")
	for i in 120:
		if player.position.x >= A08_JUMP_X:
			break
		await frames(1)
	Input.action_press("jump")
	await frames(1)
	for i in 120:
		if player.position.x > 180.0 or player.position.y > 136.0:
			break
		await frames(1)
	Input.action_release("jump")
	Input.action_release("move_right")
	await land()
	t.assert_almost_eq(player.position.y, 96.0, 2.0, "a_08：右の床に渡った")
	await walk(-1, 150.0)
	await nudge(-1, A08_EDGE_X)
	t.assert_true(player.is_on_floor(), "a_08：右の床の左端に立っている")
	var branch_x := player.position.x
	await press(&"switch_branch")
	await frames(30)
	# sapphire：縦穴へ飛び降り、廊下と同じ高さを通るときにコミット。そのまま a_04 へ落ちていく
	Input.action_press("move_left")
	for i in 60:
		if not player.is_on_floor():
			break
		await frames(1)
	Input.action_release("move_left")
	for i in 120:
		if player.position.y >= A08_FALL_COMMIT_Y:
			break
		await frames(1)
	await press(&"quick_save")
	t.assert_almost_eq(player.position.x, branch_x, main.POS_TOLERANCE, "a_08：分岐位置の真下にいる")
	await frames(120)
	# ruby：右の床を廊下の真上まで歩いてコミット
	await press(&"switch_branch")
	await frames(30)
	await walk(1, A08_RIGHT_X)
	await press(&"quick_save")
	await merge("a_08")
	await land()
	t.assert_eq(main.room.scene_file_path, A08, "a_08：まだ a_08 にいる")
	t.assert_almost_eq(player.position.y, 320.0, 2.0, "a_08：右下の廊下に着いた")
	t.assert_gt(player.position.x, 480.0, "a_08：右下の廊下にいる")

func solve_a08() -> void:
	await a08_to_corridor()
	await walk_out(1, A08)
	t.assert_eq(main.room.scene_file_path, A09, "a_08：右の出口から a_09 へ")

# ---- a_09（左の入口 → 下の出口 → a_10。想定の解法）----

func _a09_cross_pit(dir: float, x: float) -> void:
	var takeoff := 194.0 if dir > 0 else 222.0
	Input.action_press(_key(dir))
	for i in 600:
		if past(takeoff, dir):
			break
		await frames(1)
	Input.action_press("jump")
	await frames(10)
	Input.action_release("jump")
	for i in 600:
		if past(x, dir) and player.is_on_floor():
			break
		await frames(1)
	Input.action_release(_key(dir))
	await land()

func solve_a09() -> void:
	await land()
	await walk(1, 80.0)
	await press(&"quick_save")
	var b := head("amethyst")
	# 1. Q の左の段の右端へ
	await walk(1, 214.0)
	await press(&"switch_branch")
	await walk(-1, 141.5)
	await nudge(-1, 133.5)
	await press(&"quick_save")
	await press(&"switch_branch")
	await walk(1, 304.0)
	await land()
	await walk(-1, 245.0)
	await nudge(-1, 225.0)
	await step_off(-1)
	await press(&"quick_save")
	await merge("a_09 マージ 1")
	await land()
	# 2. 左下の小部屋 L へ
	await press(&"switch_branch")
	await step_off(1)
	await press(&"quick_save")
	await press(&"switch_branch")
	await walk(-1, 80.0)
	await press(&"quick_save")
	await merge("a_09 マージ 2")
	await land()
	var l := head("amethyst")
	# 3. 右上 P へ
	await reset(b)
	await land()
	await walk(1, 304.0)
	await land()
	await walk(1, 432.0)
	await press(&"switch_branch")
	await commit_at_apex(128.0)
	await press(&"switch_branch")
	await walk(1, 500.0)
	await press(&"quick_save")
	await merge("a_09 マージ 3")
	await land()
	# 4. 右上の小部屋 R へ
	await press(&"switch_branch")
	await commit_at_apex(64.0)
	await press(&"switch_branch")
	await walk(1, 560.0)
	await press(&"quick_save")
	await merge("a_09 マージ 4")
	await land()
	# 5. G へ
	await press(&"switch_branch")
	await reset(l)
	await press(&"switch_branch")
	await merge("a_09 マージ 5")
	await wait_transition(A09)
	t.assert_eq(main.room.scene_file_path, A10, "a_09：下の出口から a_10 へ")

# ---- a_10（上の入口 → 右の出口 → a_05）----

## 上の通路の小さな穴を dir 方向へ越える（いったん底に落ち、向こう側の壁に押し付けながら跳ぶ）
func _a10_cross_pit(dir: float) -> void:
	Input.action_press(_key(dir))
	for i in 300:
		if player.position.y > 126.0 and player.is_on_floor():
			break
		await frames(1)
	Input.action_press("jump")
	for i in 120:
		if player.is_on_floor() and player.position.y < 98.0:
			break
		await frames(1)
	Input.action_release("jump")
	Input.action_release(_key(dir))
	await land()

func solve_a10() -> void:
	# 落ちながら右へ寄って上の通路に乗る
	Input.action_press("move_right")
	for i in 120:
		if player.is_on_floor() and i > 3:
			break
		await frames(1)
	Input.action_release("move_right")
	t.assert_almost_eq(player.position.y, 96.0, 2.0, "a_10：上の通路に乗った")
	await _a10_cross_pit(1)
	await nudge(-1, 224.0)
	await press(&"switch_branch")
	await walk(1, 270.0)
	await press(&"quick_save")
	await press(&"switch_branch")
	await step_off(-1)
	await press(&"quick_save")
	await merge("a_10 マージ 1")
	await land()
	var key_room_x := player.position.x
	await walk(1, 330.0)
	await frames(30)
	await press(&"switch_branch")
	await commit_at_apex(96.0)
	await press(&"switch_branch")
	await walk(-1, key_room_x)
	await press(&"quick_save")
	await merge("a_10 マージ 2")
	await land()
	t.assert_eq(Key.held_keys(t.get_tree()).size(), 1, "a_10：鍵を持って上の通路へ戻った")
	await _a10_cross_pit(-1)
	await walk(-1, 110.0)
	await land()
	await walk(1, 415.0)
	Input.action_press("move_up")
	await frames(5)
	Input.action_release("move_up")
	await frames(90)
	t.assert_true(main.room.get_node("KeyDoor").opened, "a_10：扉が開いた")
	await walk_out(1, A10)
	t.assert_eq(main.room.scene_file_path, A05, "a_10：右の出口から a_05 へ")

# ---- a_05（左上の入口 → 左下の出口 → a_04 の右下）----

func solve_a05() -> void:
	await land()
	await walk(1, 400.0)
	await land()
	var branch_x := player.position.x
	await press(&"switch_branch")
	await frames(30)
	await walk(1, 512.0)
	await land()
	await walk(-1, 460.0)
	await land()
	await walk(-1, branch_x)
	await press(&"quick_save")
	await press(&"switch_branch")
	await frames(30)
	await walk(-1, 40.0)
	await press(&"quick_save")
	await merge("a_05")
	await land()
	t.assert_almost_eq(player.position.y, 320.0, 2.0, "a_05：左下の区画に着いた")
	await walk_out(-1, A05)
	await land()
	t.assert_eq(main.room.scene_file_path, A04, "a_05：左下の出口から a_04 へ")
