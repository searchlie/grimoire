extends GutTest
## a_04（足し算の記号）の解法スクリプト。a_03 の解法から続けて、a_04 の右上の区画に着けばクリア。
## reset はグラフの操作の代わりに main.reset_to(id) を直接呼ぶ（グラフの Enter → 確認 OK と同じ処理）。
##
## a_04 は「＋」の壁で 4 区画に分かれる。上の区画の床は y=128、下の区画の床は y=320。
##   左下：左の出口 → a_06、床の穴（x 192〜256）→ a_03 の行き止まりでない側の上
##   右下：右の出口 → a_05、床の穴 → a_03 の行き止まりの側の上
##   左上：左の出口 ← a_07 の右下の出口（a_07 の下の通路を歩くだけ）
##   右上（ゴール）：歩いては入れない
## 右上へは、左下のコミット L を LCA に、左上（L の真上、y だけ）と右下（x だけ）をマージしてワープする。
## 右下へは a_03 の行き止まりからしか入れないので、右下のコミットを L の子孫にする工夫が要る。
##
## 正解（座標は部屋ごとの x, y）：
##   1. a_03：左の床 B (240,320) で分岐。片方はシャッターの下をくぐって右側を登り、行き止まり＝a_04 の右下へ。
##      着いた所でコミット（=r）。切り替えて B へ戻り（シャッターも開く）、左側を登って a_04 の左下へ。コミット（=L）。
##   2. 右下側のブランチを削除。左下の穴を跳び越えて左の出口から a_06 へ。a_06 の解法（マージ 1）で上の出口から
##      a_07 へ。a_07 の下の通路を右へ歩いて a_04 の左上へ。L の真上 (272,128) でコミット（=U）。
##   3. 分岐し、片方を L へ reset。左下の穴に落ちて a_03 の左側の上へ出て、真下の B (240,320) に落ちてコミット（=X）。
##      もう片方を r へ reset してマージ（マージ 2）。LCA は B で、X は B から動いていないので、位置は r のまま。
##      こうして「右下にいて L を祖先に持つ」コミット m ができる。
##   4. m で分岐し、片方を U へ reset してマージ（マージ 3）。LCA は L なので → 右下の x と左上の y ＝右上。

const A03 := "res://levels/rooms/a/a_03.tscn"
const A04 := "res://levels/rooms/a/a_04.tscn"
const A06 := "res://levels/rooms/a/a_06.tscn"
const A07 := "res://levels/rooms/a/a_07.tscn"

## a_03：シャッターの柱の中心 x（左右の地形はこの x で左右対称）
const A03_MID_X := 320.0
## a_03：下がった出っ張りから外側の床へ跳ぶ踏み切り位置（右側の値）
const LEDGE_TAKEOFF := 389.0
## a_03：外側の床から内側の床へ跳ぶ踏み切り位置（右側の値）
const OUTER_TAKEOFF := 470.0
## a_03：分岐点 B の x。左の上の出口（x=240）の真下なので、a_04 の左下の穴から戻ると真下に落ちてくる
const B_X := 240.0
## a_06：中央のブロックの中心 x
const A06_MID_X := 368.0
## a_04：下の区画・上の区画の床の高さ
const LOWER_Y := 320.0
const UPPER_Y := 128.0

var main: Node
var player: CharacterBody2D

func before_each():
	# 行き止まりの決定は static なので、テストごとに消す
	RoomExit.dead_end_choice.clear()
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A03
	main.start_entrance = &"left"
	add_child_autofree(main)
	player = main.player
	await wait_physics_frames(2)

func after_each():
	for a in ["move_left", "move_right", "move_up", "jump", "delete_branch"]:
		Input.action_release(a)
	RoomExit.dead_end_choice.clear()

func _trace(label: String) -> void:
	gut.p("%s pos=%s floor=%s stone=%s room=%s branch=%s" % [label, player.position, player.is_on_floor(),
		player.in_stone, main.room.scene_file_path.get_file(), main.current_branch])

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

## ポーズメニューのグラフで cid を選んで戻るのと同じ（部屋が変われば移る）
func _reset(cid: int) -> void:
	main.reset_to(cid)
	for i in 120:
		if not main._transitioning:
			break
		await wait_physics_frames(1)
	await wait_physics_frames(5)

## 床に着くまで待つ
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
	for i in 300:
		if _past(x, dir):
			break
		await wait_physics_frames(1)
	Input.action_release(key)
	await wait_physics_frames(2)

## dir 方向へ歩き、x を越えたらジャンプ。空中で stop_x を越えたら横移動をやめて着地を待つ
func _jump(dir: float, x: float, stop_x: float) -> void:
	var key := "move_right" if dir > 0 else "move_left"
	Input.action_press(key)
	for i in 300:
		if _past(x, dir):
			break
		await wait_physics_frames(1)
	Input.action_press("jump")
	for i in 120:
		if _past(stop_x, dir):
			break
		await wait_physics_frames(1)
	Input.action_release(key)
	await _land()
	Input.action_release("jump")
	await wait_physics_frames(2)

## 部屋の遷移演出が終わるまで待つ（演出中は切替を受け付けない）
func _wait_transition(from_room: String) -> void:
	for i in 300:
		if main.room.scene_file_path != from_room:
			break
		await wait_physics_frames(1)
	for i in 120:
		if not main._transitioning:
			break
		await wait_physics_frames(1)
	await wait_physics_frames(2)

## dir 方向へ歩き続けて、部屋を出るまで待つ
func _walk_out(dir: float, from_room: String) -> void:
	var key := "move_right" if dir > 0 else "move_left"
	Input.action_press(key)
	for i in 600:
		if main.room.scene_file_path != from_room:
			break
		await wait_physics_frames(1)
	Input.action_release(key)
	await _wait_transition(from_room)

# ---- a_03 ----

## a_03 で x=from_x から side 側（-1 左 / 1 右）を登り、上の出口から a_04 へ出る（test_a03_solution.gd と同じ）。
## x はすべて右側の値で書き、左側は A03_MID_X で折り返す
func _climb_a03(side: float) -> void:
	var m := func(x: float) -> float: return A03_MID_X + side * (x - A03_MID_X)
	# 柱の下を通って外側から出っ張りへ跳び乗る（シャッターが下りる）
	await _walk(1 if m.call(410.0) > player.position.x else -1, m.call(410.0))
	await _jump(-side, m.call(410.0), m.call(372.0))
	await wait_physics_frames(30)
	assert_almost_eq(player.position.y, 288.0, 2.0, "a_03：出っ張りに乗った")
	await _jump(side, m.call(LEDGE_TAKEOFF), m.call(484.0))
	await _jump(-side, m.call(OUTER_TAKEOFF), m.call(380.0))
	await _jump(side, m.call(380.0), m.call(484.0))
	await _jump(-side, m.call(OUTER_TAKEOFF), m.call(380.0))
	assert_almost_eq(player.position.y, 64.0, 2.0, "a_03：一番上の床に着いた")
	Input.action_press("jump")
	await _wait_transition(A03)
	Input.action_release("jump")
	await _land()

# ---- a_06（test_a06_solution.gd と同じ手順）----

func _a06_drop(dir: float, key_x: float) -> void:
	await _walk(dir, key_x)
	await _land()

func _a06_unlock(n: String) -> void:
	var door: KeyDoor = main.room.get_node("KeyDoor" + n)
	await _walk(-1, door.position.x + 4.0)
	Input.action_press("move_up")
	await wait_physics_frames(2)
	Input.action_release("move_up")
	await wait_physics_frames(30)
	assert_true(door.opened, "a_06：扉%sが開いた" % n)

## 右の入口から、鍵 2 つをマージで集め、扉 2 枚を開けて縦穴を登り、上の出口から a_07 へ
func _solve_a06() -> void:
	await _land()
	await _jump(-1, 509.0, 400.0)
	await _walk(-1, A06_MID_X)
	await _press(&"switch_branch")
	await _a06_drop(1, 462.0)
	await _walk(-1, A06_MID_X)
	await _press(&"quick_save")
	await _press(&"switch_branch")
	await wait_physics_frames(30)
	await _a06_drop(-1, 272.0)
	await _walk(1, A06_MID_X)
	await _press(&"quick_save")
	await _press(&"merge_branch")  # a_06 のマージ
	await wait_physics_frames(30)
	assert_eq(Key.held_keys(get_tree()).size(), 2, "a_06：鍵を 2 つ持っている")
	await _a06_unlock("A")
	await _a06_unlock("B")
	await _walk(-1, 108.0)
	for i in 4:
		if i % 2 == 0:
			await _jump(-1, 108.0, 52.0)
		else:
			await _jump(1, 48.0, 108.0)
	Input.action_press("move_left")
	Input.action_press("jump")
	for i in 120:
		if player.position.x <= 80.0:
			Input.action_release("move_left")
		if main.room.scene_file_path != A06:
			break
		await wait_physics_frames(1)
	Input.action_release("move_left")
	Input.action_release("jump")
	await _wait_transition(A06)

# ---- a_07 ----

## 下の入口の足場から、間の縦穴を跳び越えて下の通路へ（test_a07_solution.gd の _hop と同じ）
func _a07_hop_to_corridor() -> void:
	await _land()
	var top_y := player.position.y - 32.0
	Input.action_press("jump")
	var key := ""
	for i in 120:
		if key == "" and player.position.y < top_y - 2.0:
			key = "move_right"
			Input.action_press(key)
		if key != "" and player.position.x >= 140.0:
			break
		await wait_physics_frames(1)
	if key != "":
		Input.action_release(key)
	await _land()
	Input.action_release("jump")
	await wait_physics_frames(2)

## 正解手順
func test_reach_upper_right():
	# --- 1. a_03 ---
	await _land()
	await _walk(1, B_X)
	_trace("a_03 B")
	await _press(&"switch_branch")  # 分岐点 B（ruby が残る）
	assert_eq(main.current_branch, "sapphire")
	await _climb_a03(1)  # 右側：先に通った出口は行き止まり＝a_04 の右下
	_trace("a_04 lower right")
	assert_eq(main.room.scene_file_path, A04, "a_04 に着いた")
	assert_gt(player.position.x, 352.0, "右下の区画")
	await _press(&"quick_save")
	var r := _head("sapphire")
	var r_x := player.position.x
	await _press(&"switch_branch")  # B へ戻る（シャッターも開く）
	await _wait_transition(A04)
	await wait_physics_frames(30)
	_trace("back to B")
	assert_eq(main.room.scene_file_path, A03, "B の部屋へ戻った")
	assert_false(main.room.get_node("Shutter").closed, "シャッターは開いている")
	await _climb_a03(-1)  # 左側：a_04 の左下へ
	_trace("a_04 lower left")
	assert_eq(main.room.scene_file_path, A04, "a_04 に着いた")
	assert_lt(player.position.x, 288.0, "左下の区画")
	assert_almost_eq(player.position.y, LOWER_Y, 2.0, "下の区画の床")
	await _press(&"quick_save")
	var l := _head("ruby")
	var l_x := player.position.x

	# --- 2. 左上へ（a_06 → a_07 → a_04 の左上）---
	Input.action_press("delete_branch")  # 右下側のブランチを削除（コミットはグラフに残る）
	for i in 120:
		if main.current_branch == "amethyst":
			break
		await wait_physics_frames(1)
	Input.action_release("delete_branch")
	assert_eq(main.current_branch, "amethyst", "右下側のブランチを削除した")
	await _jump(-1, 252.0, 180.0)  # 左下の穴（x 192〜256）を跳び越える
	_trace("over the hole")
	assert_almost_eq(player.position.y, LOWER_Y, 2.0, "穴の左の床に着いた")
	await _walk_out(-1, A04)
	_trace("a_06")
	assert_eq(main.room.scene_file_path, A06, "a_06 に着いた")
	await _solve_a06()
	_trace("a_07")
	assert_eq(main.room.scene_file_path, A07, "a_07 に着いた")
	await _a07_hop_to_corridor()
	await _walk_out(1, A07)
	await _land()
	_trace("a_04 upper left")
	assert_eq(main.room.scene_file_path, A04, "a_04 に戻った")
	assert_almost_eq(player.position.y, UPPER_Y, 2.0, "上の区画の床")
	await _walk(1, l_x)
	_trace("U")
	assert_almost_eq(player.position.x, l_x, main.POS_TOLERANCE, "L の真上")
	await _press(&"quick_save")
	var u := _head("amethyst")

	# --- 3. 右下にいて L を祖先に持つコミットを作る ---
	await _press(&"switch_branch")  # 左上で分岐
	assert_eq(main.current_branch, "sapphire")
	await _reset(l)
	_trace("reset L")
	assert_almost_eq(player.position.y, LOWER_Y, 2.0, "L（左下）に戻った")
	await _walk(-1, 240.0)  # 足場から左の穴へ落ちる
	await _wait_transition(A04)
	await _land()
	_trace("a_03 X")
	assert_eq(main.room.scene_file_path, A03, "a_03 の左側へ出た")
	assert_almost_eq(player.position.x, B_X, main.POS_TOLERANCE, "B の真上から落ちてきた")
	assert_almost_eq(player.position.y, LOWER_Y, 2.0, "下の床")
	await _press(&"quick_save")
	await _press(&"switch_branch")
	await _wait_transition(A03)
	assert_eq(main.current_branch, "ruby")
	await _reset(r)
	_trace("reset r")
	assert_eq(main.room.scene_file_path, A04, "r（a_04 の右下）に戻った")
	await _press(&"merge_branch")  # マージ 2
	await wait_physics_frames(10)
	_trace("m")
	assert_eq(main.current_branch, "amethyst", "マージ 2")
	assert_eq(main.room.scene_file_path, A04, "a_04 にいる")
	assert_almost_eq(player.position.x, r_x, main.POS_TOLERANCE, "位置は r のまま")
	assert_false(player.in_stone, "石の中に入っていない")

	# --- 4. 右上へ ---
	await _press(&"switch_branch")  # 右下で分岐
	assert_eq(main.current_branch, "sapphire")
	await _reset(u)
	_trace("reset U")
	assert_almost_eq(player.position.y, UPPER_Y, 2.0, "U（左上）に戻った")
	await _press(&"merge_branch")  # マージ 3
	await wait_physics_frames(10)
	await _land()
	_trace("goal")
	assert_eq(main.current_branch, "amethyst", "マージ 3")
	assert_eq(main.room.scene_file_path, A04, "a_04 にいる")
	assert_false(player.in_stone, "石の中に入っていない")
	assert_gt(player.position.x, 352.0, "右上の区画（x）")
	assert_almost_eq(player.position.y, UPPER_Y, 2.0, "右上の区画（上の区画の床）")
