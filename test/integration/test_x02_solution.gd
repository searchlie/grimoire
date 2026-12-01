extends GutTest
## x_02（置き去りの鍵、試作）の解法スクリプト。鍵で扉を開けて右上の出口から出ればクリア。
##
## 地形：スタートの床（y=224、x 32〜128）の右に、跳び越えられない 4 マスの穴（x 128〜256）。
##   穴の下は鍵の部屋（床 y=320、x 32〜288、鍵は x=224）で、落ちると戻れない。
##   スタートの真上に 1 マス幅の縦穴（x 64〜96）。一方通行床（上面 160 / 96）を登ると上の通路（床 y=96）に出る。
##   上の通路は右へ続き、扉（x=560）と右上の出口がある。通路の床には x 320〜448 に跳び越えられない 4 マスの穴があり、
##   落ちると中段の右側（床 y=224）に着く。右側から上の通路へは戻れない。
##   右側の床の x 416〜448 は一方通行床で、その下がマージ先の穴（底 y=320）。上からは入れず、
##   中からは一方通行床（上面 256 / 224）を登って右側へ出られる。
## 正解（座標は x, y）：
##   0. 縦穴の真下 P (80,224) でコミット。縦穴を登って上の通路 T (80,96) でコミット。P へ reset。
##   1. P で分岐。片方は鍵の穴に落ちて鍵を取り、P の真下 (80,320) でコミット（y と鍵）。
##      もう片方は縦穴を登り、上の通路の穴から落ち、右へ歩いて (≈426,224) でコミット（x だけ）。
##      マージ → (≈426,320) のマージ先の穴へ、鍵を持ったまま。登って右側を K (536,224) まで歩いてコミット。
##   2. K で分岐し、片方を T へ reset。マージすると LCA は P なので (536,96)、鍵を持って扉の前へ。
## 正解の手順は room_steps.gd の x02_to_exit()。

const RoomSteps = preload("res://test/integration/room_steps.gd")

var main: Node
var s: RoomSteps

func before_each():
	s = await RoomSteps.start(self, RoomSteps.X02, &"start")
	main = s.main

func after_each():
	RoomSteps.release_keys()

func test_route_to_exit():
	await s.x02_to_exit()
	Input.action_press("move_right")
	for i in 300:
		if main.room.scene_file_path != RoomSteps.X02:
			break
		await wait_physics_frames(1)
	Input.action_release("move_right")
	s.trace("goal")
	assert_ne(main.room.scene_file_path, RoomSteps.X02, "右上の出口から出た")
