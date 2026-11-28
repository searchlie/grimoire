## LCA（アメジスト）からゴーストへ「エネルギーを送る」動く破線。
## from → to の向きに破線が流れる。賑やかすぎるときは dash / gap / speed を調整する。
extends Node2D

## 破線 1 本の長さ（px）
@export var dash_length := 6.0
## 破線どうしの隙間（px）
@export var gap_length := 10.0
## 流れる速さ（px/秒）。0 で止まる
@export var speed := 24.0
## ブランチの色（にじみの色。芯もこの色を白に寄せて作る）
@export var color := Color(1, 1, 1, 0.5)
@export_group("Glow")
## 芯（明るい細線）の太さ（px）
@export var width := 2.0
## 芯をどれだけ白に寄せるか（0 = ブランチ色そのまま、1 = 真っ白）
@export_range(0.0, 1.0) var core_whiteness := 0.6
## にじみ（太い薄線）の太さ（px）。0 でにじみなし
@export var glow_width := 6.0
## にじみの不透明度
@export_range(0.0, 1.0) var glow_alpha := 0.3
## 破線の後端の明るさ（先端を 1 とした割合）。1 で彗星効果なし
@export_range(0.0, 1.0) var tail_alpha := 0.15
@export_group("")
## ゴーストに重ならないよう、終点（ゴースト側）の手前で線を止める距離（px）。
## 横線は x 方向、縦線は y 方向の値を使う（線は見た目の中心どうしを結ぶ）。
## ゴーストの胴体は線の高さで中心から左右 8px、上下は 14〜16px まで描かれているので、その少し外で止める
@export var end_margin_x := 11.0
@export var end_margin_y := 18.0

var from := Vector2.ZERO
var to := Vector2.ZERO
var _phase := 0.0


func set_points(a: Vector2, b: Vector2) -> void:
	from = a
	var d := b - a
	var length := d.length()
	# ゴーストを囲む箱（中心から左右 end_margin_x・上下 end_margin_y）に入る手前で止める。
	# 真横なら end_margin_x、真縦なら end_margin_y、斜めなら先に当たる辺までの距離になる
	var margin := INF
	if length > 0.0:
		if absf(d.x) > 0.0:
			margin = minf(margin, end_margin_x * length / absf(d.x))
		if absf(d.y) > 0.0:
			margin = minf(margin, end_margin_y * length / absf(d.y))
	to = a + d * maxf(length - margin, 0.0) / length if length > 0.0 else a
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	var period := dash_length + gap_length
	if period <= 0.0:
		return
	_phase = fmod(_phase + speed * delta, period)
	queue_redraw()


func _draw() -> void:
	var length := from.distance_to(to)
	var period := dash_length + gap_length
	if length <= 0.0 or period <= 0.0:
		return
	var dir := (to - from) / length
	# _phase だけ先へずらして描くことで from → to へ流れて見える
	var start := _phase - period
	while start < length:
		var a := clampf(start, 0.0, length)
		var b := clampf(start + dash_length, 0.0, length)
		if b > a:
			# 先端（to 側）ほど明るい。端で切れた破線も本来の位置で明るさを決める
			var ta := lerpf(tail_alpha, 1.0, (a - start) / dash_length)
			var tb := lerpf(tail_alpha, 1.0, (b - start) / dash_length)
			_draw_dash(from + dir * a, from + dir * b, ta, tb)
		start += period


## にじみ → 芯の順に、後端 ta・先端 tb の明るさで 1 本の破線を描く
func _draw_dash(pa: Vector2, pb: Vector2, ta: float, tb: float) -> void:
	var points := PackedVector2Array([pa, pb])
	if glow_width > 0.0:
		var g := Color(color, glow_alpha)
		draw_polyline_colors(points, PackedColorArray([Color(g, g.a * ta), Color(g, g.a * tb)]), glow_width)
	var c := Color(color.lerp(Color.WHITE, core_whiteness), 1.0)
	draw_polyline_colors(points, PackedColorArray([Color(c, ta), Color(c, tb)]), width)
