## 時間魔法の詠唱：操作に対応する git コマンドを、呪文のように頭上へ一瞬出す。
## 記号の羅列が左から順に本当の文字へ変わり（詠唱から正体が見える）、少し留まってから浮かんで消える。
## 連打したときは前の詠唱を上書きする（積み重ねない）
class_name Spell
extends Label

const FONT := preload("res://assets/fonts/dot_gothic_16_regular.ttf")
## 詠唱中の文字（DotGothic16 にある記号）
const RUNES := "◇◆○●△▽☆★※†‡"
## 1 文字が本当の文字に変わるまでの間隔（秒）
const REVEAL_STEP := 0.018
## 全部読めるようになってから消え始めるまで（秒）
const HOLD_TIME := 0.7
const FADE_TIME := 0.35
## プレイヤーの足元からの高さ。頭上に出る BRANCHED! などの文字（50px 浮かぶ）と重ならない高さ
const HEAD_OFFSET := 72.0

var _tween: Tween
var _command := ""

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
	if _tween:
		_tween.kill()
	_command = command
	label_settings.outline_color = color.darkened(0.6)
	label_settings.shadow_color = Color(color, 0.55)
	text = command
	reset_size()
	# 中央揃えで頭上へ。画面からはみ出さないよう左右を詰める
	var screen := _screen_rect()
	var x := clampf(feet.x - size.x / 2.0, screen.position.x + 4.0, screen.end.x - 4.0 - size.x)
	position = Vector2(x, feet.y - HEAD_OFFSET - size.y)
	modulate.a = 1.0
	_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_method(_reveal, 0.0, float(command.length()), REVEAL_STEP * command.length())
	_tween.tween_interval(HOLD_TIME)
	# 待ち終わってから、消えるのと浮かぶのを同時に
	_tween.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	_tween.parallel().tween_property(self, "position:y", position.y - 12.0, FADE_TIME)

## 左から n 文字は本当の文字、残りは記号（空白はそのまま）
func _reveal(n: float) -> void:
	var shown := int(n)
	var s := _command.substr(0, shown)
	for i in range(shown, _command.length()):
		var c := _command[i]
		s += c if c == " " else RUNES[randi() % RUNES.length()]
	text = s

## 見えている範囲（親のローカル座標）
func _screen_rect() -> Rect2:
	var to_parent: Transform2D = get_parent().get_global_transform().affine_inverse() \
		* get_viewport().get_canvas_transform().affine_inverse()
	return to_parent * get_viewport().get_visible_rect()
