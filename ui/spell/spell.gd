## 時間魔法の詠唱：操作に対応する git コマンドを、呪文のように頭上へ一瞬出す。
## 記号の羅列が左から順に本当の文字へ変わり（詠唱から正体が見える）、少し留まってから浮かんで消える。
## 連打したときは前の詠唱を上書きする（積み重ねない）。
## 失敗したとき（fizzle）は、詠唱が途中で止まって赤く明滅し、文字が割れて落ち、跡に本物の git のエラー文が出る
class_name Spell
extends Label

const FONT := preload("res://assets/fonts/alagard.ttf")
## 詠唱中の文字（alagard にある記号。alagard は ASCII＋¢£¥€ のみ）
const RUNES := "#$%&*+@?~¢£¥€"
## 1 文字が本当の文字に変わるまでの間隔（秒）
const REVEAL_STEP := 0.025 #0.018
## 全部の文字が出そろうまでの上限（秒）。長い詠唱（ブランチ作成の 2 行など）はこれに収まるよう速める
const REVEAL_MAX := 0.6
## 全部読めるようになってから消え始めるまで（秒）
const HOLD_TIME := 0.7
const FADE_TIME := 0.35
## プレイヤーの足元からの高さ（頭の少し上）
const HEAD_OFFSET := 44.0
## 失敗の色
const FAIL_COLOR := Color(1.0, 0.25, 0.25)
## 失敗：止まってから割れるまでの明滅（秒）
const FLICKER_TIME := 0.3
## 失敗：割れた文字が落ちて消えるまで（秒）と重力（px/s²）
const FALL_TIME := 0.6
const GRAVITY := 900.0
## 失敗：割れてからエラー文を出すまで（秒。破片と重ならないように）
const ERROR_DELAY := 0.15
## 失敗：エラー文を出しておく時間（秒）
const ERROR_HOLD := 1.0

var _tween: Tween
var _command := ""
## 失敗で割れて落ちている文字（部屋を移ったら消すため）
var _pieces: Array[Label] = []
## 1 文字ずつ色を変えたエラー文の文字（子の Label）
var _colored: Array[Label] = []

func _init() -> void:
	var ls := LabelSettings.new()
	ls.font = FONT
	ls.font_size = 16
	ls.font_color = Color(1, 1, 1)
	ls.outline_size = 4
	ls.shadow_size = 6
	ls.shadow_offset = Vector2.ZERO
	label_settings = ls
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	z_index = 20
	modulate.a = 0.0

## feet：プレイヤーの足元（Stage のローカル座標）。color：ブランチの色（縁取りと光に使う）
func cast(command: String, feet: Vector2, color: Color) -> void:
	_start(command, feet, color)
	_tween.tween_method(_reveal, 0.0, float(command.length()), _reveal_time(command.length()))
	_tween.tween_interval(HOLD_TIME)
	# 待ち終わってから、消えるのと浮かぶのを同時に
	_tween.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	_tween.parallel().tween_property(self, "position:y", position.y - 12.0, FADE_TIME)

## 詠唱の失敗。error は崩れた跡に出す本物の git のエラー文。
## 文字が割れるまでの秒数を返す（ブザーをその瞬間に合わせるため）
## error_colors を渡すと、エラー文を 1 文字ずつその色で順に塗る（空白は数えない。criss-cross の赤・青交互）
func fizzle(command: String, error: String, feet: Vector2, color: Color, error_colors: Array = []) -> float:
	_start(command, feet, color)
	# サブコマンド（merge など）までは読ませて、そこで止まる。引数があれば引数は記号のまま崩れる
	var sub_end := command.find(" ", command.find(" ") + 1)
	var stop_at := float(command.length() if sub_end < 0 else sub_end)
	var reveal_time := _reveal_time(int(stop_at))
	_tween.tween_method(_reveal, 0.0, stop_at, reveal_time)
	# 止まって赤く明滅（記号はそのまま震える）
	var flicker := FLICKER_TIME / 6.0
	for i in 3:
		_tween.tween_property(self, "modulate", FAIL_COLOR, flicker)
		_tween.tween_property(self, "modulate", Color.WHITE, flicker)
	_tween.tween_callback(_shatter)
	# 破片が少し散ってから、跡に本物のエラー文
	_tween.tween_interval(ERROR_DELAY)
	_tween.tween_callback(_show_error.bind(error, feet, error_colors))
	_tween.tween_interval(ERROR_HOLD)
	_tween.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	return reveal_time + FLICKER_TIME

## 詠唱（成功・失敗とも、エラー文が消えるまで）を表示中か
func is_showing() -> bool:
	return _tween != null and _tween.is_running()

## 置き直して表示を始める（前の詠唱は打ち切る）
func _start(command: String, feet: Vector2, color: Color) -> void:
	if _tween:
		_tween.kill()
	_command = command
	_clear_colored()
	label_settings.font_color = Color.WHITE
	label_settings.outline_color = color.darkened(0.6)
	label_settings.shadow_color = Color(color, 0.55)
	modulate = Color.WHITE
	_place(command, feet)
	_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

## 中央揃えで頭上へ。画面からはみ出さないよう左右を詰める
func _place(s: String, feet: Vector2) -> void:
	text = s
	reset_size()
	var screen := _screen_rect()
	var x := clampf(feet.x - size.x / 2.0, screen.position.x + 4.0, screen.end.x - 4.0 - size.x)
	position = Vector2(x, feet.y - HEAD_OFFSET - size.y)

## いま見えている文字を 1 文字ずつ別の Label にして、ばらばらに落とす
func _shatter() -> void:
	var font_size := label_settings.font_size
	var full_w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var left := position.x + (size.x - full_w) / 2.0
	for i in text.length():
		var c := text[i]
		if c == " ":
			continue
		var piece := Label.new()
		var ls: LabelSettings = label_settings.duplicate()
		ls.font_color = FAIL_COLOR
		ls.outline_color = FAIL_COLOR.darkened(0.7)
		ls.shadow_color = Color(FAIL_COLOR, 0.4)
		piece.label_settings = ls
		piece.text = c
		piece.z_index = z_index
		var x := left + FONT.get_string_size(text.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var from := Vector2(x, position.y)
		piece.position = from
		get_parent().add_child(piece)
		_pieces.append(piece)
		var v := Vector2(randf_range(-60.0, 60.0), randf_range(-140.0, -40.0))
		var spin := randf_range(-6.0, 6.0)
		piece.pivot_offset = Vector2(4, 8)
		var t := piece.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
		t.tween_method(func(s: float):
			piece.position = from + v * s + Vector2(0, 0.5 * GRAVITY * s * s)
			piece.rotation = spin * s, 0.0, FALL_TIME, FALL_TIME)
		t.tween_property(piece, "modulate:a", 0.0, FALL_TIME).set_ease(Tween.EASE_IN)
		t.chain().tween_callback(func(): _pieces.erase(piece); piece.queue_free())
	text = ""

func _show_error(error: String, feet: Vector2, colors: Array = []) -> void:
	label_settings.font_color = FAIL_COLOR
	label_settings.outline_color = FAIL_COLOR.darkened(0.7)
	label_settings.shadow_color = Color(FAIL_COLOR, 0.4)
	modulate = Color.WHITE
	_place(error, feet)
	if colors.is_empty():
		return
	# 1 文字ずつ子の Label にして色を変える。自分は大きさと位置だけ受け持ち、文字は透明にする
	# （子なので、最後の modulate のフェードで一緒に消える）
	label_settings.font_color = Color.TRANSPARENT
	label_settings.outline_color = Color.TRANSPARENT
	label_settings.shadow_color = Color.TRANSPARENT
	var font_size := label_settings.font_size
	var full_w := FONT.get_string_size(error, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var left := (size.x - full_w) / 2.0
	var k := 0
	for i in error.length():
		var c := error[i]
		if c == " ":
			continue
		var col: Color = colors[k % colors.size()]
		k += 1
		var piece := Label.new()
		var ls: LabelSettings = label_settings.duplicate()
		ls.font_color = col
		ls.outline_color = col.darkened(0.7)
		ls.shadow_color = Color(col, 0.4)
		piece.label_settings = ls
		piece.text = c
		piece.position = Vector2(left + FONT.get_string_size(error.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x, 0)
		add_child(piece)
		_colored.append(piece)

## 1 文字ずつ色を変えたエラー文の子 Label を消す
func _clear_colored() -> void:
	for p in _colored:
		if is_instance_valid(p):
			p.queue_free()
	_colored.clear()

## 左から n 文字は本当の文字、残りは記号（空白と改行はそのまま）
func _reveal(n: float) -> void:
	var shown := int(n)
	var s := _command.substr(0, shown)
	for i in range(shown, _command.length()):
		var c := _command[i]
		s += c if c == " " or c == "\n" else RUNES[randi() % RUNES.length()]
	text = s

## 見えている範囲（親のローカル座標）
func _screen_rect() -> Rect2:
	var to_parent: Transform2D = get_parent().get_global_transform().affine_inverse() \
		* get_viewport().get_canvas_transform().affine_inverse()
	return to_parent * get_viewport().get_visible_rect()

## 詠唱を打ち切って消す（部屋を移ったとき、前の部屋の位置に残らないように）
func cancel() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	modulate.a = 0.0
	text = ""
	_clear_colored()
	for p in _pieces:
		if is_instance_valid(p):
			p.queue_free()
	_pieces.clear()

## n 文字が出そろうまでの秒数（1 文字 REVEAL_STEP、ただし REVEAL_MAX まで）
func _reveal_time(n: int) -> float:
	return minf(REVEAL_STEP * n, REVEAL_MAX)
