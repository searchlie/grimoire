class_name Room extends Node2D
## 1 画面 = 1 部屋。タイルとギミック、入口（Entrances）と出口（Exits）を持つ。
## コミット履歴は部屋の中には持たない。履歴はワールドで 1 つ（main が持つ。仕様 項目12）。

## ワールド座標でのこの部屋の原点。コミットにはローカル座標 + world_offset を記録する。
## 実際の配置と対応させる必要はない。部屋をまたぐマージを必ずコンフリクトにするため、
## 部屋どうしで x・y とも ROOM_OFFSET_MIN_GAP 以上離す（test_room_offsets で検査）。
## 手入力はせず、ファイル名（<エリア>_<番号>.tscn）から offset_for_path で決める
var world_offset: Vector2:
	get:
		return offset_for_path(scene_file_path)
## world_offset の部屋どうしの最小の差（x・y それぞれ）。部屋の大きさ（640×352）より大きくする
const ROOM_OFFSET_MIN_GAP := 1000.0
## 同じエリアの部屋 1 つぶんの間隔
const ROOM_OFFSET_STEP := 10000.0
## エリア 1 つぶんの間隔（1 エリア 99 部屋まで）
const AREA_OFFSET_STEP := 1000000.0

## ファイル名から world_offset を決める。a_01 = (0, 0)、a_06 = (50000, 50000)、b_01 = (1000000, 1000000)。
## 部屋を足しても既存の部屋の値は変わらない（コミットに残ったワールド座標がずれない）。
## ファイル名を変えると値も変わるので、部屋の改名は避ける
static func offset_for_path(path: String) -> Vector2:
	var re := RegEx.create_from_string("^([a-z])_([0-9]{2})$")
	var m := re.search(path.get_file().get_basename())
	if m == null:
		push_error("部屋のファイル名が <エリア>_<番号> になっていない: %s" % path)
		return Vector2.ZERO
	var area := m.get_string(1).unicode_at(0) - "a".unicode_at(0)
	var n := m.get_string(2).to_int()
	var v := area * AREA_OFFSET_STEP + (n - 1) * ROOM_OFFSET_STEP
	return Vector2(v, v)

## 部屋の名前（入室時と画面左上に「A03  渦の書庫」のように出す）。空なら番号だけ
@export var room_name := ""

## ファイル名から部屋番号の表記を作る。"res://levels/rooms/a/a_03.tscn" → "A03"
static func id_for_path(path: String) -> String:
	if path.is_empty():
		return "?"
	return path.get_file().get_basename().replace("_", "").to_upper()

## 部屋の名前（コミットのキーに使う）。"res://levels/rooms/a/a_03.tscn" → "a_03"
static func name_for_path(path: String) -> String:
	return path.get_file().get_basename()

## 部屋の名前からシーンのパス。"a_03" → "res://levels/rooms/a/a_03.tscn"
static func path_for_name(room_name_: String) -> String:
	return "res://levels/rooms/%s/%s.tscn" % [room_name_.get_slice("_", 0), room_name_]

## 画面に出す表記（番号＋名前）
func display_title() -> String:
	var id := id_for_path(scene_file_path)
	return id if room_name.is_empty() else "%s  %s" % [id, tr(room_name)]

## 窓の外の月の色（月の絵に掛け合わせる）。白ならそのまま
@export var moon_color := Color.WHITE

## この部屋で流す曲。空なら main の DEFAULT_BGM（ステージ曲）。前の部屋と同じ曲なら途切れずに流れ続ける
@export var bgm: AudioStream

## プレイヤーが出口に触れた。main が受けて部屋を入れ替える
signal exit_reached(target_room: String, target_entrance: StringName, twisted: bool)

func _ready() -> void:
	# 窓の外の夜空。壁（TerrainLayer）の上、窓枠（DecorationLayer）の下に差し込む
	var decoration := get_node_or_null("DecorationLayer") as TileMapLayer
	if decoration != null:
		var sky := NightSky.create_for(decoration, moon_color)
		if sky != null:
			add_child(sky)
			move_child(sky, decoration.get_index())
	for exit in get_node("Exits").get_children():
		exit.reached.connect(func(room: String, entrance: StringName, twisted: bool):
			exit_reached.emit(room, entrance, twisted))

## 入口の位置（Entrances の子の Marker2D を名前で引く）
func entrance_position(entrance_name: StringName) -> Vector2:
	var marker := get_node_or_null(NodePath("Entrances/" + String(entrance_name))) as Marker2D
	if marker == null:
		push_error("入口が無い: %s / %s" % [scene_file_path, entrance_name])
		return Vector2.ZERO
	return marker.position
