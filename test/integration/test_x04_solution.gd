extends GutTest
## x_04（跳んだ高さ、試作）の解法スクリプト。レバーで扉を開け、右の出口から出ればクリア。
##
## 地形は p_02 と同じ（地上 y=320 から縦穴で上へ登るだけの、行き止まりの通路の木）。縦穴は一方通行で、上から降りられない。
##   地上は高さ 1 マスの通路で、跳ぶと天井に当たる。
##   S1（x 160〜192）で地上 → 2 段目（y=160、床は x 192 から）。2 段目の x=368 と x=400 に扉が 2 枚並び、右端 (560,160) に鍵 Key2。
##   扉の向こうの S2（x 448〜480）で一番上（y=96）へ。一番上に扉（x=592）と右の出口。
##   S3（x 416〜448）で地上 → 3 段目（y=256、行き止まり）。3 段目の鍵 Key はおとり。マージで S1 の中へ持ち出せるが、鍵 1 本では 2 段目の扉 2 枚を通れない。
## 正解（座標は x, y）：
##   0. 地上の S1 の真下 L (181,320) でコミット。
##   1. 分岐。片方は地上を右端 (560,320) まで歩く（x だけ）。
##      もう片方は S1 を登り、2 段目の左端のへり (≈187,160) に立つ（x は L と 8px 以内なので y だけ）。
##      マージ → (560,160)、2 段目の扉の向こうの鍵の上へ。鍵を拾う。
##   2. S2 を登って一番上へ。扉を開けて右の出口から出る。
## 正解の手順は room_steps.gd の x04_to_door()。

const RoomSteps = preload("res://test/integration/room_steps.gd")

var main: Node
var s: RoomSteps

func before_each():
	s = await RoomSteps.start(self, RoomSteps.X04, &"start")
	main = s.main

func after_each():
	RoomSteps.release_keys()

func test_route_to_exit():
	await s.x04_to_door()
	Input.action_press("move_right")
	for i in 300:
		if main.room.scene_file_path != RoomSteps.X04:
			break
		await wait_physics_frames(1)
	Input.action_release("move_right")
	s.trace("goal")
	assert_ne(main.room.scene_file_path, RoomSteps.X04, "右上の出口から出た")
