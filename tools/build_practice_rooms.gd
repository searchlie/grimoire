extends SceneTree
## マージ練習部屋（p_01〜p_03）を作る。地形は文字の図から作る（# = 壁、. = 空き、- = すり抜け足場）。
## 実行: Godot --headless --path . -s tools/build_practice_rooms.gd
## 作り直すと部屋の .tscn は上書きされる（エディタで手を入れたら、この図にも反映すること）
## 注意：p_01 はその後エディタで出口・入口・小物の配置を変えたので、この図とは合っていない（skip にしてある。外すと変更が消える）。
## p_02 も、出口と右の入口（a_08 と a_09 の間につないだ）を .tscn に直接書いたので skip にしてある

const BASE := "res://levels/room.tscn"
const EXIT := "res://levels/objects/room_exit.tscn"
const BALL := "res://levels/objects/crystal_ball.tscn"
const KEY := "res://levels/objects/key.tscn"
const KEY_DOOR := "res://levels/objects/key_door.tscn"

const ROOMS := [
	{
		"file": "p_01", "name": "マージの練習", "skip": true,
		"map": [
			"####################",
			"#..................#",
			"#....---....---....#",
			"#..................#",
			"#.---....---....---#",
			"#..................#",
			"#....---....---....#",
			"#..................#",
			"#.---....---....---#",
			"#..................#",
			"####################",
		],
		"entrances": {"left": Vector2(48, 320)},
		"exits": [],
		"ball": Vector2(592, 320), "title": "p01",
		"script": "res://levels/rooms/p/p_01.gd",
		# 目印の小物（足元の位置）。practice_props.png の何番目の絵か
		# 砂時計 = 分岐、燭台 = 真上でコミット、本の山 = 右でコミット、植木鉢 = マージ先、壺 = コンフリクトになる場所
		"props": {"Hourglass": [0, Vector2(112, 320)], "Candle": [1, Vector2(112, 128)],
			"Books": [2, Vector2(336, 320)], "Pot": [3, Vector2(336, 128)], "Jar": [4, Vector2(208, 192)]},
	},
	{
		# 分岐点の練習：コミットツリーと同じ形の部屋。分かれ道はどれも「縦穴を跳んで登る」か「そのまま歩く」か。
		# 縦穴には一方通行の床（-）があり、下からは抜けて登れるが、上からは降りられない。だから分かれた先から戻れない。
		#   地上（入口〜出口）：A（砂時計）で縦穴を登れば上の段、歩けば C（本の山）へ。
		#   上の段：B（燭台）で縦穴を登れば通路 1（植木鉢）、歩けば通路 2（壺）。
		#   地上：C で縦穴を登れば通路 3、歩けば通路 4（右の出口。つなぎ先はエディタで設定する）
		"file": "p_02", "name": "分岐点の練習", "skip": true,
		"map": [
			"####################",
			"##############.....#",
			"##############.....#",
			"##############-#####",
			"#####..............#",
			"#####-##############",
			"#####-#######......#",
			"#####.#######......#",
			"#####-#######-######",
			"....................",
			"####################",
		],
		"entrances": {"left": Vector2(24, 320)},
		"exits": [],
		"ball": Vector2(80, 320), "title": "p02_intro",
		"script": "res://levels/rooms/p/p_02.gd",
		# A = 砂時計、B = 燭台、C = 本の山、通路 1 の奥 = 植木鉢、通路 2 の奥 = 壺
		"props": {"Hourglass": [0, Vector2(144, 320)], "Candle": [1, Vector2(400, 160)],
			"Books": [2, Vector2(368, 320)], "Pot": [3, Vector2(560, 96)], "Jar": [4, Vector2(560, 160)]},
	},
]

func _init() -> void:
	for r in ROOMS:
		if not r.get("skip", false):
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
					# すり抜け足場は 2:1（左端）・3:1（中）・5:1（右端）をつなげる
					var left: bool = x == 0 or map[y][x - 1] != "-"
					var right: bool = x == 19 or map[y][x + 1] != "-"
					var ax := 2 if left else (5 if right else 3)
					deco.set_cell(Vector2i(x, y), 2, Vector2i(ax, 1))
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
	if r.has("props"):
		out.insert(out.size() - 1, '[ext_resource type="Texture2D" path="res://assets/sprites/practice_props.png" id="props"]')
	if r.has("script"):
		out.insert(out.size() - 1, '[ext_resource type="Script" path="%s" id="script"]' % r.script)
	out.append('[node name="%s" instance=ExtResource("base")]' % room.name)
	if r.has("script"):
		out.append('script = ExtResource("script")')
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
	var props: Dictionary = r.get("props", {})
	for n in props:
		# 32x32 の絵の下端を足元に合わせる
		out.append('[node name="%s" type="Sprite2D" parent="."]' % n)
		out.append('position = %s' % var_to_str(props[n][1] - Vector2(0, 16)))
		out.append('texture = ExtResource("props")')
		out.append('region_enabled = true')
		out.append('region_rect = Rect2(%d, 0, 32, 32)
' % (props[n][0] * 32))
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
