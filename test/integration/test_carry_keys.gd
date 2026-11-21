extends GutTest
## Issue #26: 鍵は部屋をまたいで持ち越す（仕様書 項目12・16）
## 鍵の持ち越しがある部屋の組み合わせはまだ無いので、a_06 の鍵を持って a_01 へ移り、a_01 に鍵扉を置いて確かめる

const DOOR_SCENE := preload("res://levels/objects/key_door.tscn")
const A01 := "res://levels/rooms/a/a_01.tscn"
const A06 := "res://levels/rooms/a/a_06.tscn"

var main: Node

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A06
	main.start_entrance = &"right"
	add_child_autofree(main)
	await wait_physics_frames(2)

func after_each():
	Input.action_release("move_up")

## a_06 の KeyA を拾う
func _pick_key_a() -> Key:
	var key: Key = main.room.get_node("KeyA")
	key.pick_up(main.player)
	assert_eq(key.state, Key.State.HELD, "前提：鍵を持っている")
	return key

func _go(path: String, entrance: StringName) -> void:
	main.enter_room(path, entrance)
	await wait_physics_frames(3)

func _press_up() -> void:
	Input.action_press("move_up")
	await wait_physics_frames(1)
	Input.action_release("move_up")
	await wait_physics_frames(2)

func _use_on_new_door() -> KeyDoor:
	var door: KeyDoor = DOOR_SCENE.instantiate()
	main.room.add_child(door)
	door.global_position = main.player.global_position
	await wait_physics_frames(3)
	await _press_up()
	await wait_seconds(0.6)  # 鍵が鍵穴へ飛ぶ演出を待つ
	return door

func test_key_is_carried_to_next_room():
	_pick_key_a()
	await _go(A01, &"start")
	var held := Key.held_keys(get_tree())
	assert_eq(held.size(), 1, "次の部屋でも 1 本持っている")
	assert_true(held[0].visible and held[0].get_node("AnimatedSprite2D").visible, "頭上に見えている")

## 部屋に入った瞬間から頭上にいる（前の部屋の位置から飛んでくるように見えない）
func test_carried_key_starts_above_player():
	_pick_key_a()
	main.enter_room(A01, &"start")
	var held := Key.held_keys(get_tree())
	assert_eq(held.size(), 1)
	var d: Vector2 = held[0].global_position - (main.player.global_position + Key.HOLD_OFFSET)
	assert_lt(d.length(), Key.BOB_AMPLITUDE + 0.01, "入った直後から頭上にある: %s" % d)

func test_carried_key_opens_door():
	_pick_key_a()
	await _go(A01, &"start")
	var door := await _use_on_new_door()
	assert_true(door.opened, "持ち越した鍵で開く")
	assert_eq(Key.held_keys(get_tree()).size(), 0, "鍵は使われた")

func test_no_duplicate_when_returning():
	_pick_key_a()
	await _go(A01, &"start")
	await _go(A06, &"right")
	assert_eq(Key.held_keys(get_tree()).size(), 1, "元の部屋に戻っても 1 本のまま")
	assert_eq(main.room.get_node("KeyA").state, Key.State.HELD, "床に残っていない")

func test_used_carried_key_stays_used_in_origin_room():
	_pick_key_a()
	await _go(A01, &"start")
	await _use_on_new_door()
	await _go(A06, &"right")
	assert_eq(main.room.get_node("KeyA").state, Key.State.USED, "元の部屋でも使用済み")
	assert_eq(Key.held_keys(get_tree()).size(), 0)

func test_reset_restores_committed_key_state():
	_pick_key_a()
	await _go(A01, &"start")
	main.quick_save(main.current_branch)
	await _use_on_new_door()
	assert_eq(Key.held_keys(get_tree()).size(), 0, "前提：鍵を使った")
	main.quick_load(main.current_branch)
	await wait_physics_frames(3)
	assert_eq(Key.held_keys(get_tree()).size(), 1, "R でコミット時点（所持中）に戻る")
