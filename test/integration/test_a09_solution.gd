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
## マージの規則：軸ごとに、片側が LCA から動いていなければもう一方の値を採る。
## 正解（座標は x, y）：
##   1. 穴の右の縁 (220,192) で分岐。一方は穴を跳び越えて (144,192)=s1、もう一方は穴の底 (220,256)。
##      マージ → (144,256) で Q へ。底に落ちて (144,320)=d をコミット。
##   2. s1 へ reset。くぼみの下 (432,192) で分岐。一方は跳んだ頂点 (432,≈125)=sA、
##      もう一方は広間の右端 (500,192)。マージ → (500,≈125) で P へ。着地して分岐（=mp）。
##   3. 一方を sA へ reset し、広間の右端 (500,192) へ歩いてコミット。mp とマージすると
##      LCA は sA なので → (500,192)。「P の子孫で広間にいる」コミットになる。
##   4. そこで分岐し、一方を d へ reset して、広間の側からマージ。LCA は s1 なので → (500,320)＝岩の中（=y）。
##   5. mp へ reset し、P を右端 (560,128) まで歩いて分岐。一方を y へ reset し、もう一方へ切り替えて
##      マージ。LCA は mp なので → (560,320)＝G。下の出口へ落ちる。

const A09 := "res://levels/rooms/a/a_09.tscn"
## 上の通路から広間へ落ちる縦穴の x（x 288〜320）
const SHAFT_X := 304.0
## 広間の真下の穴（x 192〜224）の右の縁で分岐する x。半幅 6.5px ぶん x=217.5 まで立っていられるが、
## 1 回寄せると数 px 進むので余裕を見る。穴に降りると x≈217.5 になり、差は POS_TOLERANCE（8px）以内
const PIT_EDGE_X := 225.0
## Q の x（左下の縦の通り道 x 128〜160）
const Q_X := 144.0
## くぼみの下（x 416〜448）
const NOOK_X := 432.0
## 広間の右端（右の壁は x=512。立てるのは x=505.5 まで）
const EAST_X := 500.0
## P の右寄り（下が G の x 512〜608 に入る x）
const GOAL_X := 560.0
const CORRIDOR_Y := 64.0
const HALL_Y := 192.0
const PIT_Y := 256.0
const Q_Y := 320.0
const P_Y := 128.0

var main: Node
var player: CharacterBody2D

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A09
	main.start_entrance = &"left"
	add_child_autofree(main)
	player = main.player
	await wait_physics_frames(2)

func after_each():
	for a in ["move_left", "move_right", "move_up", "jump"]:
		Input.action_release(a)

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

## ポーズメニューのグラフで cid を選んで戻るのと同じ
func _reset(cid: int) -> void:
	main.reset_to(cid)
	await wait_physics_frames(2)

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

## 広間で真下の穴（x 192〜224）を跳び越えながら dir 方向へ歩き、x を越えたら止まる。
## 穴の縁（左の縁は x=198.5、右の縁は x=217.5 まで立てる）の手前で踏み切る
func _walk_over_pit(dir: float, x: float) -> void:
	var key := "move_right" if dir > 0 else "move_left"
	var takeoff := 194.0 if dir > 0 else 222.0
	Input.action_press(key)
	for i in 600:
		if _past(takeoff, dir):
			break
		await wait_physics_frames(1)
	Input.action_press("jump")
	await wait_physics_frames(10)
	Input.action_release("jump")
	for i in 600:
		if _past(x, dir) and player.is_on_floor():
			break
		await wait_physics_frames(1)
	Input.action_release(key)
	await _land()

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

## 正解手順
func test_five_merges_reach_lower_right():
	await _land()
	_trace("start")
	assert_almost_eq(player.position.y, CORRIDOR_Y, 2.0, "上の通路にいる")

	# 上の通路から縦穴を落ちて広間へ
	await _walk(1, SHAFT_X)
	await _land()
	_trace("hall")
	assert_almost_eq(player.position.y, HALL_Y, 2.0, "広間に降りた")

	# --- 1. 左下 Q へ ---
	await _walk(-1, PIT_EDGE_X + 20.0)
	await _nudge(-1, PIT_EDGE_X)
	assert_true(player.is_on_floor(), "穴の右の縁に立っている")
	var pit_edge_x := player.position.x
	_trace("pit edge")
	await _press(&"switch_branch")
	assert_eq(main.current_branch, "sapphire")
	# sapphire：穴を跳び越えて左の Q の真上へ（x だけ変える）
	await _walk_over_pit(-1, Q_X)
	_trace("s1")
	assert_almost_eq(player.position.y, HALL_Y, 2.0, "広間の左にいる")
	await _press(&"quick_save")
	var s1 := _head("sapphire")
	# ruby：穴の底へ降りる（y だけ変える）
	await _press(&"switch_branch")
	assert_eq(main.current_branch, "ruby")
	await _step_off(-1)
	_trace("pit bottom")
	assert_almost_eq(player.position.y, PIT_Y, 2.0, "穴の底にいる")
	assert_almost_eq(player.position.x, pit_edge_x, main.POS_TOLERANCE, "分岐位置の真下")
	await _press(&"quick_save")
	await _press(&"merge_branch")  # マージ 1
	assert_eq(main.current_branch, "amethyst", "マージ 1")
	assert_false(player.in_stone)
	await _land()
	_trace("Q")
	assert_almost_eq(player.position.y, Q_Y, 2.0, "Q の底にいる")
	await _press(&"quick_save")
	var d := _head("amethyst")

	# --- 2. 右上 P へ ---
	await _reset(s1)
	await _land()
	_trace("reset s1")
	assert_almost_eq(player.position.y, HALL_Y, 2.0, "s1（広間の左）に戻った")
	await _walk_over_pit(1, NOOK_X)
	_trace("under nook")
	await _press(&"switch_branch")
	assert_eq(main.current_branch, "sapphire")
	# sapphire：くぼみへ跳び、頂点（天井 y=96 に頭が当たる高さ）でコミット（y だけ変える）
	Input.action_press("jump")
	for i in 60:
		if player.position.y <= P_Y:
			break
		await wait_physics_frames(1)
	await _press(&"quick_save")
	var s_a := _head("sapphire")
	var s_a_y: float = main.store.checkout_commit(s_a).value["player_pos_y"] - main.room.world_offset.y
	_trace("sA y=%s" % s_a_y)
	assert_between(s_a_y, P_Y - 7.0, P_Y, "頂点は P の床の高さ（体が P の 1 マスに収まる）")
	await _land()
	Input.action_release("jump")
	# ruby：広間の右端へ（x だけ変える）
	await _press(&"switch_branch")
	assert_eq(main.current_branch, "ruby")
	await _walk(1, EAST_X)
	var east_x := player.position.x
	_trace("east")
	await _press(&"quick_save")
	await _press(&"merge_branch")  # マージ 2
	assert_eq(main.current_branch, "amethyst", "マージ 2")
	assert_false(player.in_stone)
	await _land()
	_trace("P")
	assert_almost_eq(player.position.y, P_Y, 2.0, "P の床にいる")

	# --- 3. P の子孫のまま広間へ戻る ---
	await _press(&"switch_branch")  # 分岐のコミット = mp
	var mp := _head("ruby")
	assert_eq(main.current_branch, "sapphire")
	await _reset(s_a)
	await _land()
	_trace("reset sA")
	await _walk(1, east_x)
	_trace("east again")
	assert_almost_eq(player.position.x, east_x, main.POS_TOLERANCE, "広間の右端（2 と同じ x）")
	await _press(&"quick_save")
	await _press(&"merge_branch")  # マージ 3
	assert_eq(main.current_branch, "amethyst", "マージ 3")
	await _land()
	_trace("hall from P")
	assert_almost_eq(player.position.y, HALL_Y, 2.0, "広間の右端にいる")

	# --- 4. 岩の中 (east, 320) を作る ---
	await _press(&"switch_branch")
	assert_eq(main.current_branch, "sapphire")
	await _reset(d)
	_trace("reset d")
	assert_almost_eq(player.position.y, Q_Y, 2.0, "d（Q の底）に戻った")
	# 広間の側（ruby）からマージする。マージのコミットの親が [広間の側, d] の順になり、
	# マージ 5 の LCA を探すとき（相手の先頭から幅優先で最初に見つかった共通の祖先）に
	# d 側の s1 より先に mp が見つかる。sapphire（d）からマージすると LCA が s1 になってコンフリクトする
	await _press(&"switch_branch")
	assert_eq(main.current_branch, "ruby")
	await _press(&"merge_branch")  # マージ 4
	assert_eq(main.current_branch, "amethyst", "マージ 4")
	_trace("in stone")
	assert_true(player.in_stone, "岩の中にいる")
	var y := _head("amethyst")

	# --- 5. G へ ---
	await _reset(mp)
	await _land()
	_trace("reset mp")
	assert_false(player.in_stone, "P に戻って岩から出た")
	assert_almost_eq(player.position.y, P_Y, 2.0, "P の床にいる")
	await _walk(1, GOAL_X)
	_trace("P right")
	await _press(&"switch_branch")
	assert_eq(main.current_branch, "sapphire")
	await _reset(y)
	assert_true(player.in_stone, "y（岩の中）に戻った")
	await _press(&"switch_branch")  # 岩の中でも切り替えはできる
	assert_eq(main.current_branch, "ruby")
	assert_false(player.in_stone)
	await _press(&"merge_branch")  # マージ 5
	assert_eq(main.current_branch, "amethyst", "マージ 5")
	_trace("merged")
	assert_false(player.in_stone, "石の中に入っていない")
	assert_almost_eq(player.position.x, GOAL_X, main.POS_TOLERANCE, "G の上にいる")

	# G を落ちて下の出口から出る
	for i in 120:
		if main.room.scene_file_path != A09:
			break
		await wait_physics_frames(1)
	_trace("goal")
	assert_ne(main.room.scene_file_path, A09, "右下の下の出口から出た")
