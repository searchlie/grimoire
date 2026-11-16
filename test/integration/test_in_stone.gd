extends GutTest
## Issue #19: マージワープ先がブロック内だった場合（いしのなかにいる）

var main: Node
var _before_merge: int

func before_each():
	main = load("res://main/main.tscn").instantiate()
	# main.tscn の開始部屋は試作中に変わるので、テストは a_01 から始める
	main.start_room = "res://levels/rooms/a/a_01.tscn"
	main.start_entrance = &"start"
	add_child_autofree(main)
	await wait_physics_frames(2)

func after_each():
	main._close_stone_dialogue()

## 衝突のあるタイルか（背景タイルは衝突なし）
func _solid(layer: TileMapLayer, c: Vector2i) -> bool:
	var td := layer.get_cell_tile_data(c)
	return td != null and td.get_collision_polygons_count(0) > 0

## 衝突ブロックの内側（上下左右も衝突ブロック）にあるセルの中心を、10px 単位に丸めて返す
func _stone_position() -> Vector2:
	var layer: TileMapLayer = main.room.get_node("TerrainLayer")
	for c in layer.get_used_cells():
		var ok := _solid(layer, c)
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not _solid(layer, c + d):
				ok = false
		if ok:
			return layer.to_global(layer.map_to_local(c)).snapped(Vector2(10, 10))
	return Vector2.INF

## ruby(P0) と sapphire(P0+d) を作って、マージ結果が石の位置になるようにする
func _enter_stone() -> void:
	var p0: Vector2 = main.player.position
	var stone := _stone_position()
	assert_ne(stone, Vector2.INF, "内側のブロックが見つからない")
	main.switch_branch()            # amethyst → ruby に改名し、sapphire を P0 で作成
	main.player.position = stone
	main.quick_save("sapphire")     # sapphire: P0 + d
	main.switch_branch()            # ruby(P0) に戻る
	_before_merge = main.store.list_branches()["ruby"]
	assert_false(main._state().in_stone, "マージ前は石の外")
	main.merge_branch()             # LCA + 0 + d = stone

func test_merge_into_block_puts_player_in_stone():
	await _enter_stone()
	var s: Dictionary = main._state()
	assert_true(s.in_stone)
	assert_true(s.dialogue_open, "いしのなかにいる が表示される")
	assert_true(main._stone_hint.visible, "Rキーのヒントが表示される")

func test_player_does_not_move_in_stone():
	await _enter_stone()
	var pos: Vector2 = main.player.position
	await wait_physics_frames(10)
	assert_eq(main.player.position, pos)

func test_commit_is_disabled_in_stone():
	await _enter_stone()
	var head: int = main.store.list_branches()[main.current_branch]
	main._close_stone_dialogue()
	main.try_commit()
	assert_eq(main.store.list_branches()[main.current_branch], head, "コミットされない")
	assert_true(main._state().dialogue_open, "ウィンドウが再表示される")

func test_merge_is_disabled_in_stone():
	await _enter_stone()
	main._close_stone_dialogue()
	main.merge_branch()
	assert_true(main._state().in_stone)
	assert_true(main._state().dialogue_open)

func test_reset_to_past_commit_recovers_from_stone():
	await _enter_stone()
	main.reset_to(_before_merge)  # マージ前の ruby のコミット（石の外）へ reset
	var s: Dictionary = main._state()
	assert_false(s.in_stone)
	assert_false(s.dialogue_open, "石から出たらウィンドウは自動で閉じる")
	assert_false(main._stone_hint.visible)
