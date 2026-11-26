extends GutTest
## a_08（閃光少女）の解法スクリプト。左上の入口から入り、右下の廊下に着けばクリア
## （右の出口の接続先へは出ない）。
## 地形：上の床（y=96）は縦穴（x 64〜128）で左右に分かれ、縦穴は部屋の下の出口まで抜けている。
##   縦穴の途中に足場はない（下の出口から隣の部屋 a_04 へ落ちていく）。
##   右下には高さ 1 マスの廊下（床 y=320, x 480〜）があるが、上の床とも縦穴ともつながっていない。
## 正解：縦穴を跳び越えて右の床の左端で分岐
##   → 一方は縦穴に飛び降り、落ちている途中で廊下と同じ高さを通るときにコミット（y だけ変える）。
##     そのまま下の出口から a_04 へ落ちていくが、コミットは a_08 の中に残る
##   → 切替（ruby は a_08 の分岐位置に戻る）→ もう一方は右の床を廊下の真上まで歩いてコミット（x だけ変える）
##   → マージで (廊下の真上の x, 廊下の y) = 右下の廊下へワープする。

const A08 := "res://levels/rooms/a/a_08.tscn"
## 右の床の左端で分岐する x。床の端は x=128 で、半幅 6.5px ぶん先の x=121.5 まで立っていられる
const EDGE_X := 126.0
## 縦穴の手前で跳ぶ x。左の床の端は x=64 で、当たり判定の半幅 6.5px ぶん先の x=70.5 まで踏み切れる。
## 1 フレームに約 4.67px 進むので、この x を越えた次のフレームで跳ぶと限界の手前で踏み切れる
const JUMP_X := 65.5
## 右の床で歩いていく x（右下の廊下の真上）
const RIGHT_X := 560.0
## 上の床・右下の廊下の床の高さ
const TOP_Y := 96.0
const BOTTOM_Y := 320.0
## 縦穴を落ちながらコミットする高さ。これを越えた最初のフレームでコミットする
const FALL_COMMIT_Y := 312.0

var main: Node
var player: CharacterBody2D

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A08
	main.start_entrance = &"left"
	add_child_autofree(main)
	player = main.player
	await wait_physics_frames(2)

func after_each():
	for a in ["move_left", "move_right", "move_up", "jump"]:
		Input.action_release(a)

func _trace(label: String) -> void:
	gut.p("%s pos=%s floor=%s room=%s branch=%s" % [label, player.position, player.is_on_floor(),
		main.room.scene_file_path.get_file(), main.current_branch])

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

## 1 フレームずつ左へ寄せ、x 以下になったら止まる（縦穴に落ちないよう少しずつ）
func _nudge_left(x: float) -> void:
	for i in 120:
		if player.position.x <= x:
			break
		Input.action_press("move_left")
		await wait_physics_frames(1)
		Input.action_release("move_left")
		await wait_physics_frames(3)
	await wait_physics_frames(5)

## 正解手順
func test_merge_warps_to_lower_right():
	await _land()
	_trace("start")
	assert_almost_eq(player.position.y, TOP_Y, 2.0, "上の床にいる")

	# 縦穴を跳び越えて右の床へ渡り、左端へ寄せて分岐
	# 天井が低いので高くは跳べない。開始位置から助走し、縁の手前で跳ぶ
	Input.action_press("move_right")
	for i in 120:
		if player.position.x >= JUMP_X:
			break
		await wait_physics_frames(1)
	Input.action_press("jump")
	await wait_physics_frames(1)
	_trace("takeoff")
	for i in 120:
		if player.position.x > 180.0 or player.position.y > TOP_Y + 40.0:
			break
		await wait_physics_frames(1)
	Input.action_release("jump")
	Input.action_release("move_right")
	await _land()
	_trace("crossed")
	assert_almost_eq(player.position.y, TOP_Y, 2.0, "右の床に渡った")
	await _walk(-1, 150.0)
	await _nudge_left(EDGE_X)
	assert_true(player.is_on_floor(), "右の床の左端に立っている")
	var branch_x := player.position.x
	_trace("branch point")
	await _press(&"switch_branch")
	assert_eq(main.current_branch, "sapphire")
	await wait_physics_frames(30)

	# sapphire：縦穴へ飛び降り、落ちている途中で廊下と同じ高さを通るときにコミット（x はほぼ変えない）
	Input.action_press("move_left")
	for i in 60:
		if not player.is_on_floor():
			break
		await wait_physics_frames(1)
	Input.action_release("move_left")
	for i in 120:
		if player.position.y >= FALL_COMMIT_Y:
			break
		await wait_physics_frames(1)
	_trace("falling")
	await _press(&"quick_save")
	assert_almost_eq(player.position.x, branch_x, main.POS_TOLERANCE, "分岐位置の真下にいる")
	# そのまま下の出口から隣の部屋へ落ちていく。部屋の移り変わりが終わるのを待ってから切り替える
	await wait_physics_frames(120)
	_trace("fell out")

	# ruby：右の床を廊下の真上まで歩いてコミット（x だけ変わる）
	await _press(&"switch_branch")
	await wait_physics_frames(30)
	_trace("switched")
	assert_eq(main.current_branch, "ruby")
	await _walk(1, RIGHT_X)
	_trace("above corridor")
	assert_almost_eq(player.position.y, TOP_Y, main.POS_TOLERANCE, "右の床にいる")
	await _press(&"quick_save")

	# マージで右下の廊下へワープ
	await _press(&"merge_branch")
	await wait_physics_frames(30)
	_trace("merged")
	assert_eq(main.current_branch, "amethyst", "マージできた")
	assert_false(main.player.in_wall, "石の中に入っていない")
	await _land()
	_trace("goal")
	assert_eq(main.room.scene_file_path, A08, "まだ a_08 にいる")
	assert_almost_eq(player.position.y, BOTTOM_Y, 2.0, "右下の廊下の床にいる")
	assert_gt(player.position.x, 480.0, "右下の廊下にいる")
