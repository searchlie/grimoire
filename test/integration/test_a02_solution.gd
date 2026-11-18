extends GutTest
## a_02 の解法スクリプト。右上の出口から次の部屋へ移ればクリア。
## 地形：下の床（左の入口）から、DecorationLayer の木の足場を
##   右(18,8) → (15,7) → (10,7) → (5,7) → 左上(1,5) と左へ登り、
##   壊れる床 3 枚（中心 x=176 / 336 / 496）を右へ渡って右上の出口へ。
## 壊れる床は中心から 6px 以内に立つと壊れるので、
##   ・左端に着地 → 小ジャンプで中心を跳び越えて右端へ → 右端ギリギリから次の床へ跳ぶ
## の繰り返しで、一度も中心を踏まない。
## ジャンプは高さ約 85px・同じ高さでの飛距離は約 114px（離した瞬間に横移動が止まる）。

const A02 := "res://levels/rooms/a/a_02.tscn"
const PLANK_X := [176.0, 336.0, 496.0]

var main: Node
var player: CharacterBody2D

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A02
	main.start_entrance = &"left"
	add_child_autofree(main)
	player = main.player
	await wait_physics_frames(2)

func after_each():
	for a in ["move_left", "move_right", "jump"]:
		Input.action_release(a)

func _trace(label: String) -> void:
	gut.p("%s pos=%s floor=%s" % [label, player.position, player.is_on_floor()])

## 床に着くまで待つ
func _land(frames := 180) -> void:
	await wait_physics_frames(2)
	for i in frames:
		if player.is_on_floor():
			return
		await wait_physics_frames(1)

func _past(x: float, dir: float) -> bool:
	return player.position.x * dir >= x * dir

## dir 方向へ歩き、x を越えたらジャンプ。空中で stop_x を越えたら横移動をやめて着地を待つ
func _jump(dir: float, x: float, stop_x: float, small := false) -> void:
	var key := "move_right" if dir > 0 else "move_left"
	Input.action_press(key)
	for i in 300:
		if _past(x, dir):
			break
		await wait_physics_frames(1)
	Input.action_press("jump")
	if small:
		await wait_physics_frames(1)
		Input.action_release("jump")  # 小ジャンプ
	for i in 120:
		if _past(stop_x, dir):
			break
		await wait_physics_frames(1)
	Input.action_release(key)
	await _land()
	Input.action_release("jump")
	await wait_physics_frames(2)

func test_route_to_exit():
	await _land()
	# 下の床 → 右の足場(18,8)
	await _jump(1, 540, 590)
	_trace("on 18,8")
	assert_almost_eq(player.position.y, 256.0, 2.0)
	# → (15,7) → (10,7) → (5,7)
	await _jump(-1, 590, 500)
	_trace("on 15,7")
	await _jump(-1, 476, 340)
	_trace("on 10,7")
	await _jump(-1, 316, 180)
	_trace("on 5,7")
	assert_almost_eq(player.position.y, 224.0, 2.0)
	# → 左上の足場(1,5)
	await _jump(-1, 156, 50)
	_trace("on 1,5")
	assert_almost_eq(player.position.y, 160.0, 2.0)

	# 壊れる床を 1 枚ずつ：左端に着地 → 中心を小ジャンプで越えて右端へ
	var from_x := 66.0
	for i in PLANK_X.size():
		var c: float = PLANK_X[i]
		var plank: BreakableFloor = main.room.get_node("BreakableFloorSingle%s" % ("" if i == 0 else str(i)))
		await _jump(1, from_x, c - 12.0)
		_trace("plank%d left" % i)
		assert_almost_eq(player.position.y, 128.0, 2.0, "床%dに着地" % i)
		await _jump(1, c - 12.0, c + 12.0, true)
		_trace("plank%d right" % i)
		assert_false(plank.broken, "床%dは壊れていない" % i)
		from_x = c + 29.0  # 右端の外で踏み切る。床の上に立てる限界は c+22.5（床の半幅 16＋プレイヤーの半幅 6.5）。
		# 実測：床1→床2 は 357.95（床の上）で届かず、358.95（限界 358.5 の 0.45px 外）で届く。
		# 歩くと 1 フレームに約 4.67px 進むので、床の上の 0.55px の幅を狙うのは難しく、ここでは床の外から跳ぶ

	# 床3の右端から右上の出口へ。天井（y=32）に頭をぶつけると失速して出口の段差に届かないので、
	# 床3の右端を踏み外した直後に跳び、途中でジャンプを離して天井の手前で頂点にする
	Input.action_press("move_right")
	for i in 60:
		if player.position.x >= PLANK_X[2] + 29.0:
			break
		await wait_physics_frames(1)
	Input.action_press("jump")
	for i in 60:
		if player.position.y <= 80.0:
			break
		await wait_physics_frames(1)
	Input.action_release("jump")
	for i in 300:
		if main.room.scene_file_path != A02:
			break
		await wait_physics_frames(1)
	_trace("end")
	assert_ne(main.room.scene_file_path, A02, "右上の出口から次の部屋へ移った（クリア）")
