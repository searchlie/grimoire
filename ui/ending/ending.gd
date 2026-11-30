extends Control
## エンディング。左にスチル（172×172を2倍）、右にナレーション（docs/ending.md）。
## 決定キーで次のカットへ進み、最後のカットの次でクレジット（ui/credits/）へ移る。クレジットの最後でタイトル画面に戻る。
## キャンセルキーで飛ばしてすぐクレジットへ移る。

## クレジットへ持ち越す BGM の、ルートでの名前（credits.gd と同じ）
const CARRIED_BGM := "CarriedBgm"

## 終わったら移るシーン（クレジット）
@export_file("*.tscn") var next_scene := "res://ui/credits/credits.tscn"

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
	["res://assets/stills/ending1.png", "その日以来、デスカルテスの行方を知るものはいない。確かなのは、王国に平穏が訪れたことだけ。"],
	["res://assets/stills/ending2.png", "二つの魔導書は再び封印された。エヴェレッタはただの魔女見習いに戻った。でも、もう誰も、彼女を落ちこぼれとは呼ばない。"],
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
	_start_bgm()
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
			tw.tween_callback(_go_next)
			return
		tw.tween_callback(func() -> void: _show(_index + 1))
		tw.tween_property(_content, "modulate:a", 1.0, FADE_SEC)
		tw.tween_callback(func() -> void: _busy = false)
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_busy = true
		var tw := create_tween()
		tw.tween_property(_content, "modulate:a", 0.0, FADE_SEC)
		tw.tween_callback(_go_next)


## BGM を最初からルートに置いて鳴らす。シーンを替えても消えないので、クレジットへ途切れずに持ち越せる。
## 鳴っている途中で付け替えると一度止まり、play(位置) で鳴らし直すことになる。Web 版ではそこで途切れる
func _start_bgm() -> void:
	var old := get_tree().root.get_node_or_null(CARRIED_BGM)
	if old:
		old.queue_free()
		old.name = CARRIED_BGM + "_old"
	var bgm: AudioStreamPlayer = $Bgm
	remove_child(bgm)
	bgm.name = CARRIED_BGM
	# Web の既定（Sample 再生）は途中から鳴らし直しが苦手なので、main の BGM と同じく Stream 再生にする
	bgm.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	get_tree().root.add_child.call_deferred(bgm)


func _go_next() -> void:
	# BGM は _ready でルートに置いてあるので、止めずにクレジットへ持ち越す（クレジットが引き取る）
	get_tree().change_scene_to_file(next_scene)
