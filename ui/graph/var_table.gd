## コミットに記録された全変数の表。ROWS 行ごとに区切り、溢れたら右へ表を足していく。
## 各列の幅は GridContainer が列内で一番長い文字列に合わせる。
class_name VarTable
extends ScrollContainer

const ROWS := 5  # 画面高 352px の下半分に収まる行数
const PLAYER_PREFIX := "player/"
const ITEM_PREFIX := "item/"
const KEY_COLOR := Color(0.75, 0.75, 0.75)

var _hbox: HBoxContainer


func _init() -> void:
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_hbox = HBoxContainer.new()
	_hbox.add_theme_constant_override("separation", 24)
	add_child(_hbox)


## pm（コミットの値）の変数を一覧にする。null なら空にする
func show_vars(pm: Variant) -> void:
	for child in _hbox.get_children():
		child.queue_free()
	if pm == null:
		return
	var keys: Array = pm.keys()
	keys.sort_custom(_key_less)
	var grid: GridContainer
	for i in keys.size():
		if i % ROWS == 0:
			grid = GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 12)
			_hbox.add_child(grid)
		var name_label := Label.new()
		name_label.text = String(keys[i])
		name_label.add_theme_color_override("font_color", KEY_COLOR)
		grid.add_child(name_label)
		var value_label := Label.new()
		var value: Variant = pm.get_value(keys[i])
		value_label.text = format_value(value)
		grid.add_child(value_label)


## 小数は表示だけ第 1 位までに丸める（記録は元の精度のまま）
static func format_value(value: Variant) -> String:
	match typeof(value):
		TYPE_FLOAT:
			return "%.1f" % value
		TYPE_VECTOR2:
			return "(%.1f, %.1f)" % [value.x, value.y]
	return str(value)


## プレイヤー系（"player/…"）、所持品（"item/…"）、部屋の状態の順に、それぞれキー順で並べる
static func _key_less(a: Variant, b: Variant) -> bool:
	var ra := _rank(String(a))
	var rb := _rank(String(b))
	if ra != rb:
		return ra < rb
	return String(a) < String(b)

static func _rank(key: String) -> int:
	if key.begins_with(PLAYER_PREFIX):
		return 0
	if key.begins_with(ITEM_PREFIX):
		return 1
	return 2
