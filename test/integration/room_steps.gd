extends RefCounted
## 解法スクリプトの共通の操作と、部屋ごとの解き方。部屋の解き方はここにだけ書く（正本）。
## 各部屋の test_aXX_solution.gd も、a_04 から部屋を回る通しのテストも、ここの関数を呼ぶ。
## 部屋の手順を変えたら、ここを直せば両方に効く（別々に書くと片方だけ古くなる）。
## solve_aXX() は部屋に入った直後から、出口を出て次の部屋に着くまで。どれもブランチが 1 本（amethyst）の
## 状態で始まり、1 本の状態で終わる。部屋の中だけの手順は aXX_to_...() に分けてある。
## 地形の説明・座標の根拠・別解は各部屋の test_aXX_solution.gd の頭にある。

const A01 := "res://levels/rooms/a/a_01.tscn"
const A02 := "res://levels/rooms/a/a_02.tscn"
const A03 := "res://levels/rooms/a/a_03.tscn"
const A04 := "res://levels/rooms/a/a_04.tscn"
const A05 := "res://levels/rooms/a/a_05.tscn"
const A06 := "res://levels/rooms/a/a_06.tscn"
const A07 := "res://levels/rooms/a/a_07.tscn"
const A08 := "res://levels/rooms/a/a_08.tscn"
const A09 := "res://levels/rooms/a/a_09.tscn"
const A10 := "res://levels/rooms/a/a_10.tscn"
const P02 := "res://levels/rooms/p/p_02.tscn"
const X02 := "res://levels/rooms/x/x_02.tscn"

var t: GutTest
var main: Node
var player: CharacterBody2D

func _init(test: GutTest, main_node: Node) -> void:
	t = test
	main = main_node
	player = main.player

## テストで押しっぱなしにしうるキー。after_each で release_keys() がまとめて離す
const HELD_ACTIONS := ["move_left", "move_right", "move_up", "jump", "delete_branch"]

## main.tscn を作って部屋 room の入口 entrance から始め、操作用の RoomSteps を返す（before_each 用）。
## main.tscn の開始部屋は試作中に変わるので、テストは必ず部屋を指定して始める。
## settle は始めてから待つ物理フレーム数
static func start(test: GutTest, room: String, entrance: StringName, settle := 2):
	var m: Node = load("res://main/main.tscn").instantiate()
	m.start_room = room
	m.start_entrance = entrance
	test.add_child_autofree(m)
	# テストでは current_scene が null なので、Dialogue Manager は吹き出しを root の最後の子（main の外）に置く。
	# すると main を消しても吹き出しが残り、後のテストで言語を変えたときに SCRIPT ERROR が出る（#39）。
	# 吹き出しを main の子に置き、main と一緒に消えるようにする
	# main は weakref で持つ（消えた main をラムダが直接掴むとエラーになる）
	var main_ref: WeakRef = weakref(m)
	DialogueManager.get_current_scene = func() -> Node:
		var node: Node = main_ref.get_ref()
		if node:
			return node
		var tree: SceneTree = Engine.get_main_loop()
		return tree.current_scene if tree.current_scene else tree.root.get_child(tree.root.get_child_count() - 1)
	await test.wait_physics_frames(settle)
	return load("res://test/integration/room_steps.gd").new(test, m)

## 押しっぱなしのキーを全部離す（after_each 用）
static func release_keys() -> void:
	for a in HELD_ACTIONS:
		Input.action_release(a)

## タイルに当たり判定があるか
static func solid(layer: TileMapLayer, c: Vector2i) -> bool:
	var td := layer.get_cell_tile_data(c)
	return td != null and td.get_collision_polygons_count(0) > 0

# ---- 共通の操作 ----

func trace(label: String) -> void:
	t.gut.p("%s pos=%s floor=%s wall=%s room=%s branch=%s" % [label, player.position, player.is_on_floor(),
		player.in_wall, main.room.scene_file_path.get_file(), main.current_branch])

func frames(n: int) -> void:
	await t.wait_physics_frames(n)

## C・切替・マージ・決定（ui_accept）などの操作をキー入力と同じ経路（main._input）で送る。
## 押した後・離した後にそれぞれ wait フレーム待つ
func press(action: StringName, wait := 1) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(wait)
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await frames(wait)

## ↑ を hold フレーム押して離す（扉を開ける・鍵を使う・水晶玉と話す）。離した後 2 フレーム待つ
func press_up(hold := 1) -> void:
	Input.action_press("move_up")
	await frames(hold)
	Input.action_release("move_up")
	await frames(2)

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
# 地形と正解の説明は test_a03_solution.gd。

## シャッターの柱の中心 x（左右の地形はこの x で左右対称）
const A03_MID_X := 320.0
## 下がった出っ張りから外側の床へ跳ぶ踏み切り位置（右側の値）。出っ張りの端は 384 で、プレイヤーの半幅 6.5 を
## 足した 390.5 までは床の上に立っている。389 で跳べば届く（402 では落ちる）
const A03_LEDGE_TAKEOFF := 389.0
## 外側の床から内側の床へ跳ぶ踏み切り位置（右側の値）。床の内側の端 480 を踏み外してから跳ぶ
const A03_OUTER_TAKEOFF := 470.0

func a03_plank(i: int) -> BreakableFloor:
	return main.room.get_node("BreakableFloor%d" % i)

## シャッターの真下から side 側（-1 左 / 1 右）を登り、上の出口から a_04 へ出る。
## x はすべて右側の値で書き、左側は A03_MID_X で折り返す
func a03_climb(side: float) -> void:
	var m := func(x: float) -> float: return A03_MID_X + side * (x - A03_MID_X)
	var planks: Array = [0, 1, 2, 6] if side < 0 else [3, 4, 5, 7]
	# 柱の下から出て、外側から出っ張りへ跳び乗る（シャッターが下りる）
	await walk(1 if m.call(410.0) > player.position.x else -1, m.call(410.0))
	await jump(-side, m.call(410.0), m.call(372.0))
	await frames(30)  # シャッターが下りきる（出っ張りも 32px 下がる）
	t.assert_almost_eq(player.position.y, 288.0, 2.0, "a_03：出っ張りに乗った")
	# 出っ張り → 外側の床（中心 496）の内側の端へ
	await jump(side, m.call(A03_LEDGE_TAKEOFF), m.call(484.0))
	t.assert_almost_eq(player.position.y, 224.0, 2.0, "a_03：床%dに着地" % planks[0])
	# 外側の床 → 内側の床（中心 368）の外側の端へ
	await jump(-side, m.call(A03_OUTER_TAKEOFF), m.call(380.0))
	t.assert_almost_eq(player.position.y, 160.0, 2.0, "a_03：床%dに着地" % planks[1])
	# 内側の床 → 外側の床
	await jump(side, m.call(380.0), m.call(484.0))
	t.assert_almost_eq(player.position.y, 128.0, 2.0, "a_03：床%dに着地" % planks[2])
	# 外側の床 → 一番上の内側の床
	await jump(-side, m.call(A03_OUTER_TAKEOFF), m.call(380.0))
	t.assert_almost_eq(player.position.y, 64.0, 2.0, "a_03：床%dに着地" % planks[3])
	for i in planks:
		t.assert_false(a03_plank(i).broken, "a_03：床%dは壊れていない" % i)
	# 真上に跳んで出口へ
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
# 地形と正解の説明は test_a06_solution.gd。

## 中央のブロックの中心 x（分岐点。コミットもこの真下で行う）
const A06_MID_X := 368.0

func a06_key(n: String) -> Key:
	return main.room.get_node("Key" + n)

## 扉の前で ↑ を押して開ける
func _a06_unlock(n: String) -> void:
	var door: KeyDoor = main.room.get_node("KeyDoor" + n)
	await walk(-1, door.position.x + 4.0)
	await press_up(2)
	await frames(28)
	t.assert_true(door.opened, "a_06：扉%sが開いた" % n)

## 右の入口から、上の出口で部屋を出るまで（出た先は見ない）
func a06_to_exit() -> void:
	await land()
	await jump(-1, 509.0, 400.0)
	await walk(-1, A06_MID_X)
	t.assert_almost_eq(player.position.y, 128.0, 2.0, "a_06：中央のブロックの上にいる")
	await press(&"switch_branch")  # 分岐（ruby が分岐点に残り、sapphire で進む）
	# sapphire：右の穴で KeyA を取り、分岐点の真下でコミット
	await walk(1, 462.0)
	await land()
	t.assert_eq(a06_key("A").state, Key.State.HELD, "a_06：KeyA を拾った")
	t.assert_eq(a06_key("B").state, Key.State.FLOOR, "a_06：KeyB は取れない")
	await walk(-1, A06_MID_X)
	await press(&"quick_save")
	# ruby：分岐点へ戻り、左の穴で KeyB を取り、分岐点の真下でコミット
	await press(&"switch_branch")
	await frames(30)
	t.assert_eq(a06_key("A").state, Key.State.FLOOR, "a_06：ruby では KeyA はまだ床")
	await walk(-1, 272.0)
	await land()
	t.assert_eq(a06_key("B").state, Key.State.HELD, "a_06：KeyB を拾った")
	await walk(1, A06_MID_X)
	await press(&"quick_save")
	# マージで鍵が 2 つになる
	await merge("a_06")
	t.assert_eq(Key.held_keys(t.get_tree()).size(), 2, "a_06：鍵を 2 つ持っている")
	# 扉 2 枚を開け、左の縦穴を足場づたいに登る（足場は左右交互：左 x 32〜64 / 右 x 96〜128）
	await _a06_unlock("A")
	await _a06_unlock("B")
	await walk(-1, 108.0)
	var tops := [256.0, 192.0, 128.0, 64.0]
	for i in tops.size():
		if i % 2 == 0:
			await jump(-1, 108.0, 52.0)
		else:
			await jump(1, 48.0, 108.0)
		t.assert_almost_eq(player.position.y, tops[i], 2.0, "a_06：%d 段目の足場に乗った" % (i + 1))
	# 一番上の足場から真上の出口へ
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
	t.assert_ne(main.room.scene_file_path, A06, "a_06：上の出口から部屋を出た")

func solve_a06() -> void:
	await a06_to_exit()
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

## 右端のコミット位置（水晶玉の手前）
const A07_RIGHT_X := 540.0
## 上の足場・右上の小部屋の床の高さ
const A07_TOP_Y := 128.0

## 下の入口から、縦穴を登った頂点と通路の右端をマージして右上の小部屋に着くまで（出口へは出ない）
func a07_to_upper_room() -> void:
	await land()
	var start := player.position
	await press(&"switch_branch")  # 分岐（ruby が開始位置に残り、sapphire で進む）
	await frames(30)
	# sapphire：縦穴を登り、開始位置の真上でコミット（y だけ変わる）
	# 開始の足場（x 64〜96）→ 左の足場（x 32〜64）→ 右の足場（x 96〜128）→ 上の足場（x 64〜96）
	var steps := [[256.0, 48.0], [192.0, 112.0], [A07_TOP_Y, start.x]]
	for i in steps.size():
		await hop(steps[i][0], steps[i][1])
		t.assert_almost_eq(player.position.y, steps[i][0], 2.0, "a_07：%d 段目の足場に乗った" % (i + 1))
	t.assert_almost_eq(player.position.x, start.x, main.POS_TOLERANCE, "a_07：開始位置の真上にいる")
	await press(&"quick_save")
	# ruby：開始の足場から廊下の床へ跳び移り（間は縦穴）、右端まで歩いてコミット（x だけ変わる）
	await press(&"switch_branch")
	await frames(30)
	await hop(start.y - 32.0, 140.0)
	await walk(1, A07_RIGHT_X)
	t.assert_almost_eq(player.position.y, start.y, main.POS_TOLERANCE, "a_07：廊下の床にいる")
	await press(&"quick_save")
	# マージで右上の小部屋へワープ
	await merge("a_07")
	await land()
	t.assert_almost_eq(player.position.y, A07_TOP_Y, 2.0, "a_07：右上の小部屋に着いた")

func solve_a07() -> void:
	await a07_to_upper_room()
	await walk_out(1, A07)
	t.assert_eq(main.room.scene_file_path, A08, "a_07：右上の出口から a_08 へ")

# ---- a_08（左の入口 → 右の出口 → p_02 → a_09）----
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
	# a_08 と a_09 の間に分岐点の練習部屋 p_02 がある。地上をまっすぐ歩けば右の出口へ抜ける
	t.assert_eq(main.room.scene_file_path, P02, "a_08：右の出口から p_02 へ")
	await walk_out(1, P02)
	t.assert_eq(main.room.scene_file_path, A09, "p_02：右の出口から a_09 へ")

# ---- a_09（左の入口 → 下の出口 → a_10。想定の解法）----
# 地形・別解の説明は test_a09_solution.gd。

## 上の通路から広間へ落ちる縦穴の x（x 288〜320）
const A09_SHAFT_X := 304.0
## 広間の真下の穴（x 192〜224）の右の縁で分岐する x。半幅 6.5px ぶん x=217.5 まで立っていられるが、
## 1 回寄せると数 px 進むので余裕を見る。穴に降りると x≈217.5 になり、差は POS_TOLERANCE（8px）以内
const A09_PIT_EDGE_X := 225.0
## Q の x（左下の縦の通り道 x 128〜160）
const A09_Q_X := 144.0
## くぼみの下（x 416〜448）
const A09_NOOK_X := 432.0
## 広間の右端（右の壁は x=512。立てるのは x=505.5 まで）
const A09_EAST_X := 500.0
## P の右寄り（下が G の x 512〜608 に入る x）
const A09_GOAL_X := 560.0
const A09_CORRIDOR_Y := 64.0
const A09_HALL_Y := 192.0
const A09_PIT_Y := 256.0
const A09_Q_Y := 320.0
const A09_P_Y := 128.0
## 右上 P の床から真上の縦穴（x 480〜512）で跳び、頂点が R の高さに入るのを待つ。R に収まる足元の y
const A09_R_Y := 64.0
## 上の通路で最初に分岐する x（穴の右の縁から降りた x≈217.5 と 8px 以内）
const A09_CORRIDOR_BRANCH_X := 214.0
## 左下の小部屋 L の x（x 64〜96）
const A09_L_X := 80.0
## Q の左の段（x 64〜128, 床 y=256）の右端。半幅 6.5px ぶん x=134.5 まで立っていられる
## 寄せる目標はその手前。底へ落ちると x≈137 になるので、差を POS_TOLERANCE（8px）以内に収める
const A09_Q_LEDGE_X := 133.5

## 広間で真下の穴（x 192〜224）を跳び越えながら dir 方向へ歩き、x を越えたら止まる。
## 穴の縁（左の縁は x=198.5、右の縁は x=217.5 まで立てる）の手前で踏み切る
func a09_walk_over_pit(dir: float, x: float) -> void:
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

## a_09 の想定の解法（座標は x, y）：
##   0. 上の通路の (80,64)=b でコミットしておく（最後のマージの LCA になる）。
##   1. 縦穴から広間へ降り、穴の右の縁 (225,192) で分岐。一方は穴を跳び越えて広間の左 (132,192)、
##      もう一方は穴の底 (217,256) へ。マージ → (135,256)。段の右端より右なので縦の通り道の底 (135,320) へ落ちる。
##      跳んで左の段へ乗り、段の右端 (≈133,256) へ寄せる。
##   2. 右上の小部屋への行き方を 180 度回したもの：段の右端で分岐し、一方は右へ一歩出て
##      縦の通り道の底 (135,320) へ落ち（y だけ）、もう一方は段を左 (80,256) へ歩く（x だけ）。
##      マージ → (80,320)＝左下の小部屋 L（=l）。
##   3. b へ reset。縦穴から広間へ降り、くぼみの下 (432,192) で分岐。一方は跳んだ頂点 (432,≈125)、
##      もう一方は広間の右端 (500,192)。マージ → (500,≈125) で P へ。
##   4. P の床 (500,128) で分岐。一方は真上の縦穴で跳んだ頂点 (500,≈60)（y だけ）、もう一方は P の右
##      (560,128)（x だけ）。マージ → (560,≈60)＝右上の小部屋 R（=r）。
##   5. r で分岐し、一方を l へ reset。もう一方へ切り替えてマージ。LCA は b なので → (560,320)＝G。
## 0〜2 を行い、[b, l]（最後のマージの LCA、左下の小部屋のコミット）を返す
func a09_to_left_room() -> Array:
	await land()
	trace("start")

	# --- 0. 最後のマージの LCA ---
	await walk(1, A09_L_X)
	trace("b")
	await press(&"quick_save")
	var b := head("amethyst")

	# --- 1. Q の左の段の右端へ ---
	await walk(1, A09_SHAFT_X)
	await land()
	t.assert_almost_eq(player.position.y, A09_HALL_Y, 2.0, "広間に降りた")
	await walk(-1, A09_PIT_EDGE_X + 20.0)
	await nudge(-1, A09_PIT_EDGE_X)
	trace("hall branch")
	var branch_x := player.position.x
	await press(&"switch_branch")
	t.assert_eq(main.current_branch, "sapphire")
	# 広間の左の壁（x=128）で止まる。立てる左端は x≈135.07（実測）
	await a09_walk_over_pit(-1, 136.0)
	trace("c")
	t.assert_almost_eq(player.position.y, A09_HALL_Y, 2.0, "広間の左にいる")
	await press(&"quick_save")
	await press(&"switch_branch")
	t.assert_eq(main.current_branch, "ruby")
	await step_off(-1)
	trace("pit bottom")
	t.assert_almost_eq(player.position.y, A09_PIT_Y, 2.0, "穴の底にいる")
	t.assert_almost_eq(player.position.x, branch_x, main.POS_TOLERANCE, "分岐位置の真下")
	await press(&"quick_save")
	await press(&"merge_branch")  # マージ 1
	t.assert_eq(main.current_branch, "amethyst", "マージ 1")
	await land()
	trace("Q bottom after merge 1")
	t.assert_almost_eq(player.position.y, A09_Q_Y, 2.0, "縦の通り道の底に落ちた（広間の左の壁で x=135 より左へ行けないため）")
	# 跳んで左の段（床 y=256）へ乗り、段の右端へ寄せる
	Input.action_press("jump")
	for i in 60:
		if player.position.y <= A09_PIT_Y:
			break
		await frames(1)
	Input.action_press("move_left")
	await land()
	Input.action_release("move_left")
	Input.action_release("jump")
	await walk(1, A09_Q_LEDGE_X - 8.0)
	await nudge(1, A09_Q_LEDGE_X - 1.0)
	trace("Q ledge")
	t.assert_almost_eq(player.position.y, A09_PIT_Y, 2.0, "Q の左の段に立っている")
	t.assert_lt(player.position.x, 134.5, "段の右端（縦の通り道に落ちない位置）")

	# --- 2. 左下の小部屋 L へ（右上の小部屋への行き方を 180 度回したもの）---
	await press(&"switch_branch")
	t.assert_eq(main.current_branch, "sapphire")
	var ledge_x := player.position.x
	await step_off(1)  # 右へ一歩出て、縦の通り道の底へ（y だけ変える）
	trace("Q bottom")
	t.assert_almost_eq(player.position.y, A09_Q_Y, 2.0, "縦の通り道の底にいる")
	t.assert_almost_eq(player.position.x, ledge_x, main.POS_TOLERANCE, "段の右端の真下")
	await press(&"quick_save")
	await press(&"switch_branch")
	t.assert_eq(main.current_branch, "ruby")
	await walk(-1, A09_L_X)  # 段を左へ（x だけ変える）
	trace("left step")
	t.assert_almost_eq(player.position.y, A09_PIT_Y, 2.0, "段の上にいる")
	await press(&"quick_save")
	await press(&"merge_branch")  # マージ 2
	t.assert_eq(main.current_branch, "amethyst", "マージ 2")
	t.assert_false(player.in_wall, "石の中に入っていない")
	await land()
	trace("L")
	t.assert_almost_eq(player.position.y, A09_Q_Y, 2.0, "左下の小部屋の床にいる")
	t.assert_between(player.position.x, 70.5, 89.5, "左下の小部屋（x 64〜96）にいる")
	var l := head("amethyst")

	return [b, l]

## 3〜5（想定の解法と、左下の小部屋への別の行き方で共通）：base へ reset して右上 P → 右上の小部屋 R へ行き、
## 左下の小部屋のコミット l とマージしてゴールへ。base は最後のマージの LCA（上の通路の x=80 のコミット）
func a09_upper_right_then_goal(base: int, l: int) -> void:
	# --- 3. 右上 P へ ---
	await reset(base)
	await land()
	trace("reset base")
	await walk(1, A09_SHAFT_X)
	await land()
	await walk(1, A09_NOOK_X)
	trace("under nook")
	await press(&"switch_branch")
	Input.action_press("jump")
	for i in 60:
		if player.position.y <= A09_P_Y:
			break
		await frames(1)
	await press(&"quick_save")
	trace("nook apex")
	await land()
	Input.action_release("jump")
	await press(&"switch_branch")
	await walk(1, A09_EAST_X)
	await press(&"quick_save")
	await press(&"merge_branch")  # マージ 3
	t.assert_eq(main.current_branch, "amethyst", "マージ 3")
	t.assert_false(player.in_wall)
	await land()
	trace("P")
	t.assert_almost_eq(player.position.y, A09_P_Y, 2.0, "P の床にいる")

	# --- 4. 右上の小部屋 R へ ---
	await press(&"switch_branch")
	t.assert_eq(main.current_branch, "sapphire")
	Input.action_press("jump")
	for i in 60:
		if player.position.y <= A09_R_Y:
			break
		await frames(1)
	await press(&"quick_save")
	var r_apex_y: float = main.store.checkout_commit(head("sapphire")).value["player/y"] - main.room.world_offset.y
	trace("P shaft apex y=%s" % r_apex_y)
	t.assert_between(r_apex_y, A09_R_Y - 7.0, A09_R_Y, "頂点は R の床の高さ（体が R の 1 マスに収まる）")
	await land()
	Input.action_release("jump")
	await press(&"switch_branch")
	t.assert_eq(main.current_branch, "ruby")
	await walk(1, A09_GOAL_X)
	trace("P right")
	await press(&"quick_save")
	await press(&"merge_branch")  # マージ 4
	t.assert_eq(main.current_branch, "amethyst", "マージ 4")
	t.assert_false(player.in_wall, "石の中に入っていない")
	await land()
	trace("R")
	t.assert_almost_eq(player.position.y, A09_R_Y, 2.0, "右上の小部屋の床にいる")

	# --- 5. G へ ---
	await press(&"switch_branch")
	t.assert_eq(main.current_branch, "sapphire")
	await reset(l)
	trace("reset l")
	await press(&"switch_branch")
	t.assert_eq(main.current_branch, "ruby")
	await press(&"merge_branch")  # マージ 5
	t.assert_eq(main.current_branch, "amethyst", "マージ 5")
	trace("merged")
	t.assert_false(player.in_wall, "石の中に入っていない")
	t.assert_almost_eq(player.position.x, A09_GOAL_X, main.POS_TOLERANCE, "G の上にいる")
	for i in 120:
		if main.room.scene_file_path != A09:
			break
		await frames(1)
	trace("goal")
	t.assert_ne(main.room.scene_file_path, A09, "右下の下の出口から出た")

func solve_a09() -> void:
	var bl := await a09_to_left_room()
	await a09_upper_right_then_goal(bl[0], bl[1])
	await wait_transition(A09)
	t.assert_eq(main.room.scene_file_path, A10, "a_09：下の出口から a_10 へ")

# ---- a_10（上の入口 → 右の出口 → a_05）----
# 地形と正解の説明は test_a10_solution.gd。

## 上の通路の小さな穴（x 192〜224）の右の縁で分岐する x。半幅 6.5px ぶん x=217.5 まで立っていられるが、
## 1 回寄せると数 px 進むので余裕を見る。穴に降りると x≈217.5 になり、差は POS_TOLERANCE（8px）以内
const A10_PIT_EDGE_X := 224.0
## 上の通路で鍵の小部屋の真上になる x（通路の右端の壁は x=288。鍵の小部屋は x 256〜352）
const A10_ABOVE_KEY_ROOM_X := 270.0
## 鍵の小部屋で鍵を取ったあとに立つ x（真上の縦の部分 x 320〜352 で跳べる位置）
const A10_KEY_X := 330.0
## 扉（x=435）の手前
const A10_DOOR_X := 415.0
const A10_CORRIDOR_Y := 96.0
const A10_PIT_Y := 160.0
const A10_BOTTOM_Y := 320.0
## 縦穴の右の壁（x=128）。これより左へ歩くと縦穴に落ちる
const A10_SHAFT_X := 110.0

## 上の通路の小さな穴を dir 方向へ越える。通路は高さ 1 マスでほとんど跳べないので、
## いったん穴の底に落ち、向こう側の壁に押し付けながら跳んで縁へ抜ける
func a10_cross_pit(dir: float) -> void:
	Input.action_press(_key(dir))
	for i in 300:
		if player.position.y > A10_CORRIDOR_Y + 30.0 and player.is_on_floor():
			break
		await frames(1)
	Input.action_press("jump")
	for i in 120:
		if player.is_on_floor() and player.position.y < A10_CORRIDOR_Y + 2.0:
			break
		await frames(1)
	Input.action_release("jump")
	Input.action_release(_key(dir))
	await land()

## 上の入口から、鍵で扉を開けて右の出口を出るまで（出た先は見ない）
func a10_to_exit() -> void:
	# 落ちながら右へ寄り、上の通路に乗る
	Input.action_press("move_right")
	for i in 120:
		if player.is_on_floor() and i > 3:
			break
		await frames(1)
	Input.action_release("move_right")
	trace("corridor")
	t.assert_almost_eq(player.position.y, A10_CORRIDOR_Y, 2.0, "上の通路に乗った")

	# --- 1. 鍵の小部屋へ ---
	await a10_cross_pit(1)
	await nudge(-1, A10_PIT_EDGE_X)
	t.assert_true(player.is_on_floor(), "穴の右の縁に立っている")
	var edge_x := player.position.x
	trace("pit edge")
	await press(&"switch_branch")
	t.assert_eq(main.current_branch, "sapphire")
	await walk(1, A10_ABOVE_KEY_ROOM_X)  # x だけ変える
	trace("above key room")
	t.assert_almost_eq(player.position.y, A10_CORRIDOR_Y, 2.0, "上の通路にいる")
	await press(&"quick_save")
	await press(&"switch_branch")
	t.assert_eq(main.current_branch, "ruby")
	await step_off(-1)  # 穴の底へ（y だけ変える）
	trace("pit bottom")
	t.assert_almost_eq(player.position.y, A10_PIT_Y, 2.0, "穴の底にいる")
	t.assert_almost_eq(player.position.x, edge_x, main.POS_TOLERANCE, "分岐位置の真下")
	await press(&"quick_save")
	await press(&"merge_branch")  # マージ 1
	t.assert_eq(main.current_branch, "amethyst", "マージ 1")
	t.assert_false(player.in_wall, "石の中に入っていない")
	await land()
	trace("key room")
	t.assert_almost_eq(player.position.y, A10_PIT_Y, 2.0, "鍵の小部屋の床にいる")
	var key_room_x := player.position.x
	await walk(1, A10_KEY_X)
	await frames(30)
	trace("k")
	t.assert_eq(Key.held_keys(t.get_tree()).size(), 1, "鍵を持っている")

	# --- 2. 鍵を持ったまま上の通路へ戻る ---
	await press(&"switch_branch")
	t.assert_eq(main.current_branch, "sapphire")
	Input.action_press("jump")  # 真上の縦の部分で跳び、頂点が上の通路の床の高さに来たらコミット（y だけ）
	for i in 60:
		if player.position.y <= A10_CORRIDOR_Y:
			break
		await frames(1)
	await press(&"quick_save")
	var apex_y: float = main.store.checkout_commit(head("sapphire")).value["player/y"] - main.room.world_offset.y
	trace("apex y=%s" % apex_y)
	t.assert_between(apex_y, A10_CORRIDOR_Y - 7.0, A10_CORRIDOR_Y, "頂点は上の通路の床の高さ（体が通路の 1 マスに収まる）")
	await land()
	Input.action_release("jump")
	await press(&"switch_branch")
	t.assert_eq(main.current_branch, "ruby")
	await walk(-1, key_room_x)  # 小部屋を左へ（x だけ）
	trace("key room left")
	await press(&"quick_save")
	await press(&"merge_branch")  # マージ 2
	t.assert_eq(main.current_branch, "amethyst", "マージ 2")
	t.assert_false(player.in_wall, "石の中に入っていない")
	await land()
	await frames(30)
	trace("back on corridor")
	t.assert_almost_eq(player.position.y, A10_CORRIDOR_Y, 2.0, "上の通路に戻った")
	t.assert_eq(Key.held_keys(t.get_tree()).size(), 1, "鍵を持ったまま")

	# --- 3. 下の通路へ降りて扉を開け、右の出口へ ---
	await a10_cross_pit(-1)
	trace("left of pit")
	await walk(-1, A10_SHAFT_X)  # 縦穴に落ちる
	await land()
	trace("bottom")
	t.assert_almost_eq(player.position.y, A10_BOTTOM_Y, 2.0, "下の通路に着いた")
	t.assert_eq(Key.held_keys(t.get_tree()).size(), 1, "鍵を持ったまま")
	await walk(1, A10_DOOR_X)
	await press_up(5)
	await frames(88)
	trace("door")
	t.assert_true(main.room.get_node("KeyDoor").opened, "扉が開いた")
	Input.action_press("move_right")
	for i in 300:
		if main.room.scene_file_path != A10:
			break
		await frames(1)
	Input.action_release("move_right")
	trace("goal")
	t.assert_ne(main.room.scene_file_path, A10, "右の出口から出た")

func solve_a10() -> void:
	await a10_to_exit()
	await wait_transition(A10)
	t.assert_eq(main.room.scene_file_path, A05, "a_10：右の出口から a_05 へ")

# ---- a_05（左上の入口 → 左下の出口 → a_04 の右下）----
# 地形と正解の説明は test_a05_solution.gd。

## 分岐する x（上の廊下の穴の手前、かつ下の廊下では扉より右）
const A05_BRANCH_X := 400.0
## 穴の向こうまで歩く x（穴は x 480〜544）
const A05_HOLE_X := 512.0
## 穴の途中の段差（x 512〜、床 y=256）から下の廊下へ降りる x
const A05_LEDGE_OFF_X := 460.0
## 左端のコミット位置
const A05_LEFT_X := 40.0
## 上の廊下・下の廊下の床の高さ
const A05_TOP_Y := 128.0
const A05_BOTTOM_Y := 320.0

## 左上の入口から、マージで左下の区画に着くまで（出口へは出ない）
func a05_to_lower_left() -> void:
	await land()
	t.assert_almost_eq(player.position.y, A05_TOP_Y, 2.0, "a_05：上の廊下にいる")
	# 上の廊下を穴の手前まで歩いて分岐（ruby が残り、sapphire で進む）
	await walk(1, A05_BRANCH_X)
	await land()
	var branch_x := player.position.x
	await press(&"switch_branch")
	await frames(30)
	# sapphire：穴に落ちて下の廊下を分岐位置の真下まで戻り、コミット（y だけ変わる）
	await walk(1, A05_HOLE_X)
	await land()
	await walk(-1, A05_LEDGE_OFF_X)  # 穴の途中の段差（床 y=256）から左へ降りる
	await land()
	t.assert_almost_eq(player.position.y, A05_BOTTOM_Y, 2.0, "a_05：下の廊下に落ちた")
	await walk(-1, branch_x)
	t.assert_almost_eq(player.position.x, branch_x, main.POS_TOLERANCE, "a_05：分岐位置の真下にいる")
	await press(&"quick_save")
	# ruby：上の廊下を左端まで戻ってコミット（x だけ変わる）
	await press(&"switch_branch")
	await frames(30)
	await walk(-1, A05_LEFT_X)
	t.assert_almost_eq(player.position.y, A05_TOP_Y, main.POS_TOLERANCE, "a_05：上の廊下にいる（左端）")
	await press(&"quick_save")
	# マージで左下へワープ
	await merge("a_05")
	await land()
	t.assert_eq(main.room.scene_file_path, A05, "a_05：まだ a_05 にいる")
	t.assert_almost_eq(player.position.y, A05_BOTTOM_Y, 2.0, "a_05：左下の区画に着いた")
	t.assert_lt(player.position.x, 300.0, "a_05：扉より左（左下の区画）にいる")

func solve_a05() -> void:
	await a05_to_lower_left()
	await walk_out(-1, A05)
	await land()
	t.assert_eq(main.room.scene_file_path, A04, "a_05：左下の出口から a_04 へ")

# ---- x_02（試作：スタート → 右上の出口）----
# 地形と正解の説明は test_x02_solution.gd。

## 扉への縦穴（1 マス幅、x 64〜96）の真ん中。P と T の x
const X02_SHAFT_X := 80.0
## 鍵の x
const X02_KEY_X := 222.0
## 上の通路の穴（x 320〜448、跳び越えられない）へ落ちるために歩く x
const X02_HOLE_X := 330.0
## マージ先の穴（x 416〜448）の真上。A のコミット位置
const X02_PIT_X := 426.0
## 扉の手前のコミット位置（扉は x=560）
const X02_DOOR_X := 536.0
const X02_TOP_Y := 96.0
const X02_MID_Y := 224.0
const X02_BOTTOM_Y := 320.0

## 1 マス幅の縦穴で、真上に跳んで一方通行床を 1 段ずつ登る。足元が y に着くまで
func x02_climb(y: float) -> void:
	for n in 6:
		if player.position.y <= y + 2.0:
			return
		Input.action_press("jump")
		await frames(20)
		Input.action_release("jump")
		await land()
		await frames(2)

func x02_to_exit() -> void:
	await land()
	# --- 0. P と T ---
	await walk(1, X02_SHAFT_X)
	await nudge(-1, X02_SHAFT_X + 0.5)
	trace("P")
	await press(&"quick_save")
	var p := head("amethyst")
	await x02_climb(X02_TOP_Y)
	t.assert_almost_eq(player.position.y, X02_TOP_Y, 2.0, "x_02：上の通路に登った")
	trace("T")
	await press(&"quick_save")
	var tc := head("amethyst")
	await reset(p)
	# --- 1. マージ 1：鍵を右側へ ---
	await press(&"switch_branch")
	await frames(30)
	# sapphire：鍵の穴に落ちて鍵を取り、P の真下へ（y と鍵）
	await walk(1, X02_KEY_X)
	await land()
	t.assert_almost_eq(player.position.y, X02_BOTTOM_Y, 2.0, "x_02：鍵の部屋に落ちた")
	await frames(30)
	t.assert_eq(Key.held_keys(t.get_tree()).size(), 1, "x_02：鍵を取った")
	await walk(-1, X02_SHAFT_X)
	trace("under P")
	await press(&"quick_save")
	# ruby：縦穴を登り、上の通路の穴から中段の右側へ落ちる（x だけ）
	await press(&"switch_branch")
	await frames(30)
	await x02_climb(X02_TOP_Y)
	await walk(1, X02_HOLE_X)
	await land()
	t.assert_almost_eq(player.position.y, X02_MID_Y, 2.0, "x_02：中段の右側に落ちた")
	await walk(1, X02_PIT_X)
	trace("A")
	await press(&"quick_save")
	await merge("x_02 マージ 1")
	await land()
	trace("pit")
	t.assert_almost_eq(player.position.y, X02_BOTTOM_Y, 2.0, "x_02：マージ先の穴に移った")
	t.assert_eq(Key.held_keys(t.get_tree()).size(), 1, "x_02：鍵を持ったまま")
	await x02_climb(X02_MID_Y)
	await walk(1, X02_DOOR_X)
	trace("K")
	await press(&"quick_save")
	# --- 2. マージ 2：T と合わせて扉の前へ ---
	await press(&"switch_branch")
	await frames(30)
	await reset(tc)
	await press(&"switch_branch")
	await frames(30)
	await merge("x_02 マージ 2")
	await land()
	trace("door")
	t.assert_almost_eq(player.position.y, X02_TOP_Y, 2.0, "x_02：上の通路に移った")
	t.assert_eq(Key.held_keys(t.get_tree()).size(), 1, "x_02：鍵を持ったまま")
	await press_up(5)
	await frames(88)
	t.assert_true(main.room.get_node("KeyDoor").opened, "x_02：扉が開いた")

# ---- x_03（渡る橋、壊す橋、試作） ----
const X03 := "res://levels/rooms/x/x_03.tscn"
## 橋の手前の S（帰り道の縦穴の真上、x 96〜128 の一方通行床の上）
const X03_S_X := 112.0
## 橋の中央（x 304〜336 を踏むと崩れる）を跳び越える踏み切り
const X03_TAKEOFF_X := 286.0
const X03_DOOR_X := 536.0
const X03_LEVER_X := 320.0
const X03_MID_Y := 224.0
const X03_BOTTOM_Y := 320.0

func x03_to_door() -> void:
	await land()
	# --- 0. 橋の手前 S でコミット ---
	await walk(1, X03_S_X - 6.0)
	await nudge(1, X03_S_X)
	trace("S")
	await press(&"quick_save")
	# --- 1. 分岐 ---
	await press(&"switch_branch")
	await frames(30)
	# sapphire：橋の中央を踏んで崩し、下でレバーを倒して、縦穴を登って S へ戻る（世界の状態だけ）
	await walk(1, X03_LEVER_X)
	await land()
	await frames(20)
	await land()
	t.assert_true(main.room.get_node("BreakableBridge").broken, "x_03：橋が崩れた")
	t.assert_almost_eq(player.position.y, X03_BOTTOM_Y, 2.0, "x_03：橋の下に落ちた")
	await press_up(5)
	await frames(10)
	t.assert_true(main.room.get_node("Lever").is_pulled(), "x_03：レバーを倒した")
	await walk(-1, X03_S_X + 6.0)
	await nudge(-1, X03_S_X)
	await x02_climb(X03_MID_Y)
	t.assert_almost_eq(player.position.y, X03_MID_Y, 2.0, "x_03：縦穴を登って戻った")
	trace("S again")
	await press(&"quick_save")
	# ruby：橋の中央を跳び越えて渡り、扉の前へ（位置だけ）
	await press(&"switch_branch")
	await frames(30)
	await jump(1, X03_TAKEOFF_X, 350)
	t.assert_false(main.room.get_node("BreakableBridge").broken, "x_03：橋を壊さずに渡った")
	t.assert_almost_eq(player.position.y, X03_MID_Y, 2.0, "x_03：向こう岸に着いた")
	await walk(1, X03_DOOR_X)
	trace("D")
	await press(&"quick_save")
	await merge("x_03 マージ")
	await frames(30)
	trace("door")
	t.assert_true(main.room.get_node("Lever").is_pulled(), "x_03：レバーは倒れている")
	t.assert_true(main.room.get_node("BreakableBridge").broken, "x_03：橋は崩れている")

# ---- x_04（跳んだ高さ、試作。p_02 の地形を流用） ----
const X04 := "res://levels/rooms/x/x_04.tscn"
## L：地上の、2 段目へ登る縦穴 S1（x 160〜192）の真下。右の壁寄りに立つ
const X04_L_X := 181.0
## 2 段目の左端のへり（床は x 192 から。L.x と 8px 以内）
const X04_EDGE_X := 187.0
## 地上の右端（真上が 2 段目の右端の鍵 Key2）
const X04_FAR_X := 560.0
## 2 段目から一番上へ登る縦穴 S2（x 448〜480）
const X04_S2_X := 464.0
const X04_DOOR_X := 566.0
const X04_TOP_Y := 96.0
const X04_MID_Y := 160.0
const X04_GROUND_Y := 320.0

func x04_to_door() -> void:
	await land()
	# --- 0. S1 の真下 L でコミット ---
	await walk(1, X04_L_X - 6.0)
	await nudge(1, X04_L_X)
	trace("L")
	await press(&"quick_save")
	# --- 1. 分岐 ---
	await press(&"switch_branch")
	await frames(30)
	# sapphire：地上を右端まで歩く（x だけ）
	await walk(1, X04_FAR_X)
	t.assert_almost_eq(player.position.y, X04_GROUND_Y, 2.0, "x_04：地上の右端")
	trace("K")
	await press(&"quick_save")
	# ruby：S1 を登り、2 段目の左端のへりに立つ（y だけ）
	await press(&"switch_branch")
	await frames(30)
	await x02_climb(X04_MID_Y + 32.0)
	Input.action_press("jump")
	Input.action_press("move_right")
	for i in 60:
		if player.position.x >= X04_EDGE_X - 1.0:
			Input.action_release("move_right")
		if player.position.y <= X04_MID_Y + 2.0 and player.is_on_floor():
			break
		await frames(1)
	Input.action_release("move_right")
	Input.action_release("jump")
	await land()
	t.assert_almost_eq(player.position.y, X04_MID_Y, 2.0, "x_04：2 段目に登った")
	trace("O")
	await press(&"quick_save")
	await merge("x_04 マージ")
	await land()
	await frames(30)
	trace("merged")
	t.assert_almost_eq(player.position.y, X04_MID_Y, 2.0, "x_04：2 段目の扉の向こうへ移った")
	t.assert_eq(Key.held_keys(t.get_tree()).size(), 1, "x_04：鍵を拾った")
	# --- 2. S2 を登って扉を開ける ---
	await walk(-1, X04_S2_X + 6.0)
	await nudge(-1, X04_S2_X)
	await x02_climb(X04_TOP_Y)
	t.assert_almost_eq(player.position.y, X04_TOP_Y, 2.0, "x_04：一番上に登った")
	await walk(1, X04_DOOR_X)
	await press_up(5)
	await frames(88)
	t.assert_true(main.room.get_node("KeyDoor").opened, "x_04：扉が開いた")
