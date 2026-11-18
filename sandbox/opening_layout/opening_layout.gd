extends Control
## オープニングの配置の試作。左にスチル（172×172を2倍）、右にナレーション。
## 決定キーで次のカットへ進む。

const STILL_SCALE := 2
const STILL_SIZE := Vector2i(172, 172)
const MARGIN := 4
const FONT_SIZE := 16
const FRAME_COLOR := Color("1a1626")
const BG_COLOR := Color("0b0a12")
const TEXT_COLOR := Color("e8e4f0")
const FADE_SEC := 0.4

const CUTS := [
	"魔術学院の禁書庫から、空間を操る魔導書が盗まれた。盗んだのはデスカルテス。かつて学院に在籍しながら、禁じられた魔法に手を出し、追放された異端者だ。",
	"彼は街を遊び場にした。盗んでも、悪戯しても、捕まりそうになったら空間ごと消える。誰も追えない。誰も捕えられない。",
	"やがて砦を根城にされた。空間ごと折り畳まれ、階段は天井に繋がり、扉を開けば扉がある。物理的な入口が存在しない。",
]

var _index := 0
var _still: TextureRect
var _label: Label
var _content: Control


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
	_still.texture = ImageTexture.create_from_image(
		Image.load_from_file("res://assets/stills/still1.png"))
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
	_label.position = Vector2(text_x, still_pos.y)
	_label.size = Vector2(view.x - text_x - MARGIN, still_px.y)
	_content.add_child(_label)

	_show(0)


func _show(i: int) -> void:
	_index = i
	_label.text = "「%s」" % CUTS[i]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		var tw := create_tween()
		tw.tween_property(_content, "modulate:a", 0.0, FADE_SEC)
		tw.tween_callback(func() -> void: _show((_index + 1) % CUTS.size()))
		tw.tween_property(_content, "modulate:a", 1.0, FADE_SEC)
