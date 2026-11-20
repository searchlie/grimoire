extends GutTest
## Issue #25: 石の中では鍵の取得と鍵扉の開錠を受け付けない（仕様書 項目9・16）
## 死亡状態は未実装のため、死亡中のテストは死亡を実装したときに追加する（項目13）

const KEY_SCENE := preload("res://levels/objects/key.tscn")
const DOOR_SCENE := preload("res://levels/objects/key_door.tscn")

var main: Node

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = "res://levels/rooms/a/a_01.tscn"
	main.start_entrance = &"start"
	add_child_autofree(main)
	await wait_physics_frames(2)

func after_each():
	Input.action_release("move_up")
	main._close_stone_dialogue()

func _solid(layer: TileMapLayer, c: Vector2i) -> bool:
	var td := layer.get_cell_tile_data(c)
	return td != null and td.get_collision_polygons_count(0) > 0

## プレイヤーを本物のブロックの内側へ動かして石の中にする。
## ウィンドウは閉じておく（会話中で拾えないのではなく、石の中だから拾えないことを確かめる）
func _enter_stone() -> void:
	var layer: TileMapLayer = main.room.get_node("TerrainLayer")
	for c in layer.get_used_cells():
		var ok := _solid(layer, c)
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not _solid(layer, c + d):
				ok = false
		if ok:
			main.player.position = layer.to_global(layer.map_to_local(c)).snapped(Vector2(10, 10))
			break
	main.update_stone()
	main._close_stone_dialogue()
	assert_true(main.player.in_stone, "前提：石の中")
	assert_false(CrystalBall.talking, "前提：会話中ではない")

## プレイヤーの足元に置く（Area2D の重なり判定が効くよう物理フレームを待つ）
func _place_at_player(scene: PackedScene) -> Node2D:
	var n: Node2D = scene.instantiate()
	main.room.add_child(n)
	n.global_position = main.player.global_position
	await wait_physics_frames(3)
	return n

func _press_up() -> void:
	Input.action_press("move_up")
	await wait_physics_frames(1)
	Input.action_release("move_up")
	await wait_physics_frames(2)

func test_key_is_not_picked_up_in_stone():
	_enter_stone()
	var key: Key = await _place_at_player(KEY_SCENE)
	await _press_up()
	assert_eq(key.state, Key.State.FLOOR, "石の中では拾えない")

func test_key_door_does_not_open_in_stone():
	var key: Key = await _place_at_player(KEY_SCENE)
	assert_eq(key.state, Key.State.HELD, "前提：鍵を持っている")
	_enter_stone()
	key.global_position = main.player.global_position
	var door: KeyDoor = await _place_at_player(DOOR_SCENE)
	await _press_up()
	assert_false(door.opened, "石の中では扉が開かない")
	assert_eq(key.state, Key.State.HELD, "鍵は使われない")

func test_key_door_opens_outside_stone():
	var key: Key = await _place_at_player(KEY_SCENE)
	var door: KeyDoor = await _place_at_player(DOOR_SCENE)
	await _press_up()
	assert_true(door.opened, "石の外なら開く（対照）")
	assert_eq(key.state, Key.State.USED)
