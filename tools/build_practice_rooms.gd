extends SceneTree
## マージ練習部屋（p_01〜p_03）を作る。地形は文字の図から作る（# = 壁、. = 空き、- = すり抜け足場）。
## 実行: Godot --headless --path . -s tools/build_practice_rooms.gd
## 作り直すと部屋の .tscn は上書きされる（エディタで手を入れたら、この図にも反映すること）

const BASE := "res://levels/room.tscn"
const EXIT := "res://levels/objects/room_exit.tscn"
const BALL := "res://levels/objects/crystal_ball.tscn"
const KEY := "res://levels/objects/key.tscn"
const KEY_DOOR := "res://levels/objects/key_door.tscn"

const ROOMS := [
	{
		"file": "p_01", "name": "練習：足し算",
		"map": [
			"####################",
			"#...################",
			"#...########........",
			"#...########........",
			"#...########........",
			"#.-.################",
			"#..-################",
			"#-...............###",
			"#..-.............###",
			"#.................##",
			"####################",
		],
		"entrances": {"left": Vector2(80, 320)},
		"exits": [[Vector2(649, 112), "p_02", &"left"]],
		"ball": Vector2(272, 320), "title": "p01",
	},
	{
		"file": "p_02", "name": "練習：矛盾",
		"map": [
			"####################",
			"#.......############",
			"#.......####........",
			"#.......####........",
			"#.......####........",
			"#----...############",
			"#.....-.############",
			"#.................##",
			"#....-............##",
			"#.................##",
			"####################",
		],
		"entrances": {"left": Vector2(48, 320)},
		"exits": [[Vector2(649, 112), "p_03", &"left"]],
		"ball": Vector2(304, 320), "title": "p02",
	},
	{
		"file": "p_03", "name": "練習：持ち帰る",
		"map": [
			"####################",
			"####################",
			"#..................#",
			"#..................#",
			"######.#####.#######",
			"######.#####.#######",
			"######.#####.#######",
			"...................#",
			"...................#",
			"...................#",
			"####################",
		],
		"entrances": {"left": Vector2(48, 128)},
		"exits": [[Vector2(-9, 288), "p_01", &"left"]],
		"ball": Vector2(560, 128), "title": "p03",
		"keys": [Vector2(208, 176), Vector2(400, 176)],
		"doors": [Vector2(144, 320), Vector2(80, 320)],
	},
]

func _init() -> void:
	for r in ROOMS:
		_build(r)
	quit(0)

func _build(r: Dictionary) -> void:
	var room: Node2D = (load(BASE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_MAIN_INHERITED)
	room.name = r.file.to_upper().replace("_", "")
	room.set("room_name", r.name)
	var terrain: TileMapLayer = room.get_node("TerrainLayer")
	var deco: TileMapLayer = room.get_node("DecorationLayer")
	terrain.clear()
	deco.clear()
	var map: Array = r.map
	var solid: Array[Vector2i] = []
	var back: Array[Vector2i] = []
	for y in range(-1, map.size() + 1):
		for x in range(-1, 21):
			var ch := "#"
			if y >= 0 and y < map.size() and x >= 0 and x < 20:
				ch = map[y][x]
			if ch == "#":
				# 外側の 1 マスは、隣の図の文字が空きなら空けておく（出口の通り道）
				if (x == -1 or x == 20) and y >= 0 and y < map.size() and map[y][clampi(x, 0, 19)] != "#":
					continue
				solid.append(Vector2i(x, y))
			else:
				back.append(Vector2i(x, y))
				if ch == "-":
					deco.set_cell(Vector2i(x, y), 2, Vector2i(5, 1))
	terrain.set_cells_terrain_connect(solid, 0, 0)
	# 空きのマスは奥の壁（terrain 1、当たり判定なし）
	terrain.set_cells_terrain_connect(back, 0, 1)
	var out := PackedStringArray()
	var ext := {"base": BASE, "exit": EXIT, "ball": BALL, "key": KEY, "door": KEY_DOOR}
	out.append("[gd_scene format=4]
")
	for id in ext:
		out.append('[ext_resource type="PackedScene" path="%s" id="%s"]' % [ext[id], id])
	out.append("")
	out.append('[node name="%s" instance=ExtResource("base")]' % room.name)
	out.append('room_name = "%s"
' % r.name)
	out.append('[node name="TerrainLayer" parent="." index="0"]')
	out.append('tile_map_data = %s
' % var_to_str(terrain.tile_map_data))
	out.append('[node name="DecorationLayer" parent="." index="1"]')
	out.append('tile_map_data = %s
' % var_to_str(deco.tile_map_data))
	for e in r.entrances:
		out.append('[node name="%s" type="Marker2D" parent="Entrances"]' % e)
		out.append('position = %s
' % var_to_str(r.entrances[e]))
	for i in r.exits.size():
		out.append('[node name="Exit%d" parent="Exits" instance=ExtResource("exit")]' % i)
		out.append('position = %s' % var_to_str(r.exits[i][0]))
		out.append('scale = Vector2(1.071, 1.5)')
		out.append('target_room = "res://levels/rooms/p/%s.tscn"' % r.exits[i][1])
		out.append('target_entrance = &"%s"
' % r.exits[i][2])
	out.append('[node name="CrystalBall" parent="." instance=ExtResource("ball")]')
	out.append('position = %s' % var_to_str(r.ball))
	out.append('title = "%s"
' % r.title)
	var keys: Array = r.get("keys", [])
	for i in keys.size():
		out.append('[node name="Key%s" parent="." instance=ExtResource("key")]' % ["A", "B"][i])
		out.append('position = %s
' % var_to_str(keys[i]))
	var doors: Array = r.get("doors", [])
	for i in doors.size():
		out.append('[node name="KeyDoor%s" parent="." instance=ExtResource("door")]' % ["A", "B"][i])
		out.append('position = %s
' % var_to_str(doors[i]))
	DirAccess.make_dir_recursive_absolute("res://levels/rooms/p")
	var path := "res://levels/rooms/p/%s.tscn" % r.file
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("
".join(out))
	f.close()
	print(path)
	room.free()
