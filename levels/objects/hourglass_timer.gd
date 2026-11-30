class_name HourglassTimer extends Node2D
## 扉の上に置く砂時計（Issue #43）。タイマー付きレバー（Lever）の残り時間を、砂の量で見せるだけの置物。
## 状態は持たず記録もしない。毎フレーム lever の remaining / duration_frames を読んでコマを選ぶ
## （ロード・マージの直後もすぐ正しい砂の量になる）。
## スプライトは hourglass_timer.png（9 コマ）：0 = 上が満杯 … 8 = 下に溜まった（止まっている）。
## プレイ中にレバーが倒されたときだけ、くびれを中心に 180° 回す（演出だけ）。
## 後ろに壁の断面（hourglass_niche.png、壁の中の空洞）を置き、砂時計はその中の棚（下から 4px）に立てる。
## くびれは絵の (16, 21)。Sprite2D の position をくびれに置き、offset で絵をずらしている（上下のガラスがくびれから同じ 11px なので、回しても位置は変わらない）。
##ロード・マージの直後は回さない。

## 残り時間を見せるレバー
@export var lever: NodePath
## ひっくり返す回転の秒数
@export var flip_seconds := 0.25

const LAST_FRAME := 8

var _tween: Tween

@onready var _sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	var l := _lever()
	if l:
		l.pulled.connect(_flip)
	_apply_sprite()

func _lever() -> Lever:
	return get_node_or_null(lever) as Lever

func _process(_delta: float) -> void:
	_apply_sprite()

## 下に溜まった絵（8）を 180° 回すと、上が満杯の絵（0）とほぼ同じになる。回し終えたら 0 に差し替える
func _flip() -> void:
	if _tween:
		_tween.kill()
	_sprite.frame = LAST_FRAME
	_sprite.rotation = 0.0
	_tween = create_tween()
	_tween.tween_property(_sprite, "rotation", PI, flip_seconds) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func() -> void:
		_sprite.rotation = 0.0
		_tween = null
		_apply_sprite())

## 残りの割合でコマを選ぶ（満杯 = 0、残りわずか = 7、止まっている = 8）
func _apply_sprite() -> void:
	if _tween:
		if _tween.is_running():
			return  # 回している途中は回し終えるまで絵を変えない
		_tween = null
	_sprite.rotation = 0.0
	var l := _lever()
	if l == null or l.remaining <= 0 or l.duration_frames <= 0:
		_sprite.frame = LAST_FRAME
	else:
		var r := float(l.remaining) / float(l.duration_frames)
		_sprite.frame = clampi(LAST_FRAME - ceili(r * LAST_FRAME), 0, LAST_FRAME - 1)
