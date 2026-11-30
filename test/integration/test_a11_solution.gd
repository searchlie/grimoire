extends GutTest
## 最終レベル（a_04 の右上・a_11 デスカルテスの寝室・a_12 宝物庫）の解法スクリプト。
## a_04 の右上から始め、a_11 の書見台の魔導書を調べてエンディングに入ればクリア。

const RoomSteps = preload("res://test/integration/room_steps.gd")
const A04 := "res://levels/rooms/a/a_04.tscn"
const A11 := "res://levels/rooms/a/a_11.tscn"
const A12 := "res://levels/rooms/a/a_12.tscn"
const ENDING := "res://ui/ending/ending.tscn"
const RING := "mirror_ring"
const UPPER_Y := 128.0
## a_04 の右上の床に落ちている鍵の x
const KEY_X := 407.0

var main: Node
var s

func before_each():
	RoomExit.dead_end_choice.clear()
	GrimoireTrap.deathcartes_gone = false
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A04
	main.start_entrance = &"up-right"
	# 宝箱・魔導書は get_tree().current_scene を main として見る（エンディングへは change_scene で移る）ので、
	# ゲームと同じく main を root 直下の current_scene にする
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	s = RoomSteps.new(self, main)
	await wait_physics_frames(2)

func after_each():
	RoomSteps.release_keys()
	CrystalBall.talking = false
	GrimoireTrap.deathcartes_gone = false
	RoomExit.dead_end_choice.clear()
	var cur := get_tree().current_scene
	if cur and is_instance_valid(cur):
		cur.queue_free()
	if is_instance_valid(main):
		main.queue_free()
	get_tree().current_scene = null
	await wait_physics_frames(2)

## 吹き出しを閉じるまで決定キーを送る
func _close_dialogue() -> void:
	for i in 20:
		await s.frames(30)
		if not CrystalBall.talking:
			break
		await s.press(&"ui_accept", 2)
	await s.frames(10)

## a_11・a_12 は同じ形：左下から入り、左右の足場を登って y=192 の通路へ、右へ歩いて鍵付き扉を開ける
func _climb_and_unlock() -> void:
	await _climb_to_corridor()
	await s.walk(1, 262.0)  # 扉の前（扉に当たって止まる）
	await s.press(&"move_up")
	await s.frames(90)
	assert_true(main.room.get_node("KeyDoor").opened, "%s の扉を開けた" % main.room.scene_file_path.get_file())

func _climb_to_corridor() -> void:
	await s.land()
	await s.walk(1, 110.0)  # 縦穴の中へ（左の通路の天井の下では跳べない）
	await s.hop(262.0, 80.0)  # 左の足場
	await s.hop(198.0, 150.0)  # 右の足場 → 通路

## a_04 の右上の足場から真上に跳んで a_11 へ
func _a04_to_a11() -> void:
	await s.hop(66.0, 370.0)
	Input.action_press("jump")
	await s.wait_transition(A04)
	Input.action_release("jump")
	assert_eq(main.room.scene_file_path, A11, "a_11 に着いた")

## 正解（ブランチ 2 本で扉を 1 つずつ開け、マージで両方開いた状態にする）：
##   1. a_04 の右上で鍵を拾い、K (409,128) でコミット。分岐する。
##   2. ruby：右の出口から a_12 へ。足場を登って宝物庫の扉を開け、宝箱から鏡の指輪を取る。
##      左へ歩いて下の出口から a_04 の右上へ戻り、K の位置でコミット（位置は K のまま）。
##   3. sapphire（K のまま）：足場から真上に跳んで a_11 へ。足場を登って寝室の扉を開け、コミット。
##   4. マージ。LCA は K。位置は sapphire の a_11、鍵は両方「使用済み」で同じ、扉 2 つと宝箱は片方ずつの変更
##      → 指輪を持って寝室の扉の内側にいる。
##   5. 書見台の魔導書を調べ、「魔導書を取り戻しますか？」に「はい」→ 罠が跳ね返り、エンディングへ。
func test_reach_ending():
	# --- 1. 鍵を拾って K ---
	await s.land()
	await s.walk(1, KEY_X)
	await s.land()
	s.trace("K")
	assert_eq(Key.held_keys(get_tree()).size(), 1, "鍵を拾った")
	await s.press(&"quick_save")
	var k_x: float = s.player.position.x
	await s.press(&"switch_branch")
	assert_eq(main.current_branch, "sapphire")
	await s.press(&"switch_branch")
	assert_eq(main.current_branch, "ruby")

	# --- 2. ruby：a_12 で指輪 ---
	await s.walk_out(1, A04)
	assert_eq(main.room.scene_file_path, A12, "a_12 に着いた")
	s.trace("a12")
	await _climb_and_unlock()
	await s.walk(1, 504.0)
	s.trace("chest")
	await s.press(&"move_up")
	await _close_dialogue()
	assert_true(TreasureChest.has_item(get_tree(), RING), "鏡の指輪を手に入れた")
	await s.walk_out(-1, A12)
	assert_eq(main.room.scene_file_path, A04, "a_04 に戻った")
	await s.land()
	await s.walk(-1, k_x)
	s.trace("K'")
	assert_almost_eq(s.player.position.x, k_x, main.POS_TOLERANCE, "K の位置")
	await s.press(&"quick_save")

	# --- 3. sapphire：a_11 の扉 ---
	await s.press(&"switch_branch")
	await s.wait_transition(A12)
	assert_eq(main.current_branch, "sapphire")
	assert_false(TreasureChest.has_item(get_tree(), RING), "sapphire は指輪を持っていない")
	await _a04_to_a11()
	s.trace("a11")
	await _climb_and_unlock()
	s.trace("door")
	await s.press(&"quick_save")

	# --- 4. マージ ---
	await s.merge("寝室")
	await s.frames(10)
	s.trace("merged")
	assert_eq(main.room.scene_file_path, A11, "a_11 にいる")
	assert_true(main.room.get_node("KeyDoor").opened, "寝室の扉は開いている")
	assert_true(TreasureChest.has_item(get_tree(), RING), "指輪を持っている")

	# --- 5. 魔導書 ---
	await s.walk(1, 519.0)
	s.trace("grimoire")
	await s.press(&"move_up")
	# 「魔導書を取り戻しますか？」→ 先頭の「はい」を選ぶ（決定キーで文字送り → 選択）
	for i in 40:
		var cur := get_tree().current_scene
		if cur and cur.scene_file_path == ENDING:
			break
		if is_instance_valid(main) and main.get_tree() and not GrimoireTrap.deathcartes_gone:
			await s.press(&"ui_accept", 2)
		await s.frames(30)
	assert_true(GrimoireTrap.deathcartes_gone, "デスカルテスが渦に消えた")
	assert_eq(get_tree().current_scene.scene_file_path, ENDING, "エンディングに入った")

## 魔導書を調べると選択肢が出る。「いいえ」なら何も起きず、もう一度調べられる
func test_grimoire_no():
	main.enter_room(A11, &"down")
	await s.wait_transition(A04)
	main.room.get_node("KeyDoor").set_opened(true)
	await _climb_to_corridor()
	await s.walk(1, 519.0)
	await s.press(&"move_up")
	await s.frames(30)
	assert_true(CrystalBall.talking, "問いが出た")
	await s.frames(60)  # 文字送りが終わり、選択肢が出るまで待つ
	var down := InputEventAction.new()
	down.action = &"ui_down"
	down.pressed = true
	Input.parse_input_event(down)
	await s.frames(2)
	down = down.duplicate()
	down.pressed = false
	Input.parse_input_event(down)
	await s.frames(10)
	await s.press(&"ui_accept", 2)  # 「いいえ」
	await _close_dialogue()
	assert_false(CrystalBall.talking, "会話が閉じた")
	assert_eq(main.room.scene_file_path, A11, "罠は動かない（部屋は a_11 のまま）")
	assert_true(main.player.visible, "エヴェレッタは吸い込まれていない")
	assert_false(GrimoireTrap.deathcartes_gone)
	await s.press(&"move_up")
	await s.frames(30)
	assert_true(CrystalBall.talking, "もう一度調べられる")
	await _close_dialogue()

## クリア後にタイトルから始め直すと、デスカルテスがベッドに戻っている（static のフラグが残ると、ベッドが空で指輪も効かない）
func test_restart_after_clear_resets_deathcartes():
	main.queue_free()
	await wait_physics_frames(2)
	GrimoireTrap.deathcartes_gone = true
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A11
	main.start_entrance = &"down"
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await wait_physics_frames(2)
	assert_false(GrimoireTrap.deathcartes_gone, "main に入るとフラグが戻る")
	var traps := main.find_children("*", "GrimoireTrap", true, false)
	assert_eq(traps.size(), 1)
	if traps.size() == 1:
		assert_eq(traps[0].bed.animation, &"sleep", "デスカルテスがベッドで寝ている")
