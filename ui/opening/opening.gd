extends Control
## オープニング。左にスチル（172×172を2倍）、右にナレーション（docs/opening.md）。
## 決定キーで次のカットへ進み、最後のカットの次でゲーム（最初の部屋）を始める。
## キャンセルキーで飛ばしてすぐゲームを始める。

## 終わったら始めるシーンと、最初に入る部屋・入口（main は _ready で start_room に入るので、木に入れる前に決める）
@export_file("*.tscn") var game_scene := "res://main/main.tscn"
@export_file("*.tscn") var start_room := "res://levels/rooms/a/a_01.tscn"
@export var start_entrance: StringName = &"start"

const STILL_SCALE := 2
const STILL_SIZE := Vector2i(172, 172)
const MARGIN := 4
const FONT_SIZE := 16
const FRAME_COLOR := Color("1a1626")
const BG_COLOR := Color("0b0a12")
const TEXT_COLOR := Color("e8e4f0")
const FADE_SEC := 0.4
## 一文字を出す間隔（秒）
const CHAR_SEC := 0.05

const CUTS := [
	["res://assets/stills/still1.png", "魔術学院の禁書庫から、空間を操る魔導書が盗まれた。盗んだのはデスカルテス。かつて学院に在籍しながら、禁じられた魔法に手を出し、追放された異端者だ。"],
	["res://assets/stills/still2.png", "デスカルテスにとって、壁も錠も意味をなさない。宝物庫も、屋敷も、王の寝室さえも。彼は空間を折り、欲しいものを欲しいだけ持ち去った。"],
	["res://assets/stills/still3.png", "やがてデスカルテスは、自ら居城を造り、そこに閉じ籠もった。扉に次ぐ扉。入口のない部屋。捻じ曲がった回廊。まさに難攻不落。"],
	["res://assets/stills/still4.png", "盗まれた空間の書と、残された時間の書。二冊はもともと対だった。空間を貫けるのは、時間だけ。"],
	["res://assets/stills/still5.png", "試したのは十三人。魔導書の光を浴び、発狂し、吐き、気を失った。魔導書に耐えられる人間は──学院には、いない。"],
	["res://assets/stills/still6.png", "ただ一人を除いて。魔導書の光が過ぎ去っても平気だった少女。遅刻魔。落ちこぼれ。エヴェレッタ。"],
	["res://assets/stills/still7.png", "学院は、彼女に時間の魔導書を託した。エヴェレッタは、落ちこぼれのまま、デスカルテスの居城へと旅立つ。"],
]

var _index := 0
## フェード中は入力を受け付けない（連打でカットが飛んだり、ゲームが二重に始まったりしないように）
var _busy := false
var _still: TextureRect
var _label: Label
var _content: Control
## 文字送り中か。経過時間から表示文字数を決める
var _typing := false
var _type_time := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = BG_COLOR
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_content = Control.new()
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_content)

	var view := Vector2(get_viewport_rect().size)
	var still_px := Vector2(STILL_SIZE * STILL_SCALE)
	var still_pos := Vector2(MARGIN, (view.y - still_px.y) / 2.0).floor()

	# 2ドット（拡大後の1ドット）の枠
	var frame := ColorRect.new()
	frame.color = FRAME_COLOR
	frame.position = still_pos - Vector2(STILL_SCALE, STILL_SCALE)
	frame.size = still_px + Vector2(STILL_SCALE, STILL_SCALE) * 2
	_content.add_child(frame)

	_still = TextureRect.new()
	_still.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_still.stretch_mode = TextureRect.STRETCH_SCALE
	_still.position = still_pos
	_still.size = still_px
	_content.add_child(_still)

	var font: FontFile = load("res://assets/fonts/dot_gothic_16_regular.ttf").duplicate()
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED

	var text_x := still_pos.x + still_px.x + MARGIN * 2
	_label = Label.new()
	_label.add_theme_font_override("font", font)
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_color_override("font_color", TEXT_COLOR)
	_label.add_theme_constant_override("line_spacing", 8)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# 文字送り中も全文の配置のまま隠す（行が増えるたびに上下へずれないように）
	_label.visible_characters_behavior = TextServer.VC_GLYPHS_LTR
	_label.position = Vector2(text_x, still_pos.y)
	_label.size = Vector2(view.x - text_x - MARGIN, still_px.y)
	_content.add_child(_label)

	_show(0)


func _show(i: int) -> void:
	_index = i
	_still.texture = load(CUTS[i][0])
	_label.text = Lang.quote(tr(CUTS[i][1]))
	# 折り返しは全文で決まったまま、見える文字数だけ増やす
	_label.visible_characters = 0
	_type_time = 0.0
	_typing = true


func _process(delta: float) -> void:
	if not _typing or _busy:
		return
	_type_time += delta
	var n := int(_type_time / CHAR_SEC)
	if n >= _label.get_total_character_count():
		_finish_typing()
	else:
		_label.visible_characters = n


func _finish_typing() -> void:
	_typing = false
	_label.visible_characters = -1


func _unhandled_input(event: InputEvent) -> void:
	if _busy:
		return
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		# 文字送り中なら、まず全文を出すだけ
		if _typing:
			_finish_typing()
			return
		_busy = true
		var tw := create_tween()
		tw.tween_property(_content, "modulate:a", 0.0, FADE_SEC)
		if _index + 1 >= CUTS.size():
			tw.tween_callback(_start_game)
			return
		tw.tween_callback(func() -> void: _show(_index + 1))
		tw.tween_property(_content, "modulate:a", 1.0, FADE_SEC)
		tw.tween_callback(func() -> void: _busy = false)
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_busy = true
		var tw := create_tween()
		tw.tween_property(_content, "modulate:a", 0.0, FADE_SEC)
		tw.tween_callback(_start_game)


func _start_game() -> void:
	var main: Node = load(game_scene).instantiate()
	main.start_room = start_room
	main.start_entrance = start_entrance
	main.save_path = main.SAVE_PATH
	var tree := get_tree()
	tree.root.add_child(main)
	tree.current_scene = main
	queue_free()
