extends GutTest
## 鍵を拾ったあと、拾う前のコミットへ戻すと鍵は床に戻る（持ったままにならない）。
## 所持中の鍵はプレイヤーの頭上で当たり判定が重なっているので、床へ戻した直後に
## 「床にあってプレイヤーが近い」と判定して拾い直さないこと。
## 一方、戻した先でプレイヤーが鍵の元の位置に立っているなら、そのまま拾う。

const A10 := "res://levels/rooms/a/a_10.tscn"

var main: Node
var player: CharacterBody2D
var key: Key

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A10
	main.start_entrance = &"right"
	add_child_autofree(main)
	player = main.player
	await wait_physics_frames(5)
	key = main.room.get_node("Key")

func _head() -> int:
	return main.store.list_branches()[main.current_branch]

## 鍵の元の位置へプレイヤーを置き、触れて拾わせる
func _touch_key() -> void:
	player.position = key.global_position + Vector2(0, 8)
	player.velocity = Vector2.ZERO
	await wait_physics_frames(5)

func test_reset_to_before_pickup_puts_key_back():
	main.quick_save(main.current_branch)
	var before := _head()
	await _touch_key()
	assert_eq(key.state, Key.State.HELD, "前提：鍵を拾った")
	main.reset_to(before)
	await wait_physics_frames(10)
	assert_eq(key.state, Key.State.FLOOR, "拾う前のコミットに戻すと鍵は床に戻る")

func test_quick_load_to_before_pickup_puts_key_back():
	main.quick_save(main.current_branch)
	await _touch_key()
	assert_eq(key.state, Key.State.HELD, "前提：鍵を拾った")
	main.quick_load(main.current_branch)
	await wait_physics_frames(10)
	assert_eq(key.state, Key.State.FLOOR, "R で拾う前に戻すと鍵は床に戻る")

func test_reset_onto_key_spot_picks_it_up():
	# 鍵の上に立った位置を、まだ拾っていない状態として記録する（拾えない石の中ではないので、すぐ拾う前に記録）
	main.quick_save(main.current_branch)
	var before := _head()
	await _touch_key()
	assert_eq(key.state, Key.State.HELD, "前提：鍵を拾った")
	# 鍵の上に立ったまま、床にある状態のコミットを作る
	var pm: Variant = main.store.checkout_commit(before).value
	var data: Dictionary = {}
	for k in pm.keys():
		data[k] = pm.get_value(k)
	data["player_pos_x"] = player.position.x + main.room.world_offset.x
	data["player_pos_y"] = player.position.y + main.room.world_offset.y
	var on_key: int = main.store.add_commit(data, [before], "on key")
	main.reset_to(on_key)
	await wait_physics_frames(10)
	assert_eq(key.state, Key.State.HELD, "戻した先で鍵の元の位置に立っていれば拾う")
