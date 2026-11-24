class_name NightSky extends Polygon2D
## 窓の外の夜空。DecorationLayer の窓タイルのガラス部分の形をした多角形を紺で塗り、
## 子（星・月・雲）をその形で切り抜く（clip_children）。
## 壁タイル（TerrainLayer）の上・DecorationLayer の下に置くので、窓枠は夜空の手前に描かれる。

## 窓タイル（2×2）の左上の、decorations_32.png 上のアトラス座標 → その窓に出すもの。
## 見た目の窓枠は 4 つとも同じなので、TileMap で置くときはこの座標で選ぶ。星はどの窓にも出る
const WINDOW_VARIANTS := {
	Vector2i(2, 3): {"moon": true, "clouds": true},
	Vector2i(4, 3): {"moon": false, "clouds": true},
	Vector2i(2, 6): {"moon": true, "clouds": false},
	Vector2i(4, 6): {"moon": false, "clouds": false},
}
## 窓タイルのガラス部分の輪郭（窓の左上からのピクセル座標。上がアーチ状）
const GLASS_OUTLINE: Array[Vector2] = [
	Vector2(20, 14), Vector2(33, 14), Vector2(33, 15), Vector2(35, 15),
	Vector2(35, 16), Vector2(36, 16), Vector2(36, 41), Vector2(16, 41),
	Vector2(16, 16), Vector2(17, 16), Vector2(17, 15), Vector2(20, 15),
]
const GLASS_RECT := Rect2(16, 14, 20, 27)
const SKY_COLOR := Color("232a4e")
## 雲の流れる速さ（px/秒）
const CLOUD_SPEED := 1.5

const STARS := preload("res://assets/sprites/night_stars.png")
const MOON := preload("res://assets/sprites/night_moon.png")
const CLOUDS := preload("res://assets/sprites/night_clouds.png")
const CLOUD_SIZE := Vector2(32, 12)

## 雲ごとの [Sprite2D, 流れる範囲の左端 x, 範囲の幅, 経過位置]
var _clouds: Array = []

## decoration に窓が無ければ null を返す（部屋に何も足さない）
static func create_for(decoration: TileMapLayer, moon_color := Color.WHITE) -> NightSky:
	var origins: Array[Vector2] = []
	var variants: Array[Dictionary] = []
	for cell in decoration.get_used_cells():
		var atlas := decoration.get_cell_atlas_coords(cell)
		if WINDOW_VARIANTS.has(atlas):
			origins.append(decoration.position + Vector2(cell) * 32.0)
			variants.append(WINDOW_VARIANTS[atlas])
	if origins.is_empty():
		return null
	var sky := NightSky.new()
	sky.name = "NightSky"
	sky._build(origins, variants, moon_color)
	return sky

func _build(origins: Array[Vector2], variants: Array[Dictionary], moon_color: Color) -> void:
	color = SKY_COLOR
	clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var points := PackedVector2Array()
	var polys: Array = []
	for origin in origins:
		var idx := PackedInt32Array()
		for p in GLASS_OUTLINE:
			idx.append(points.size())
			points.append(origin + p)
		polys.append(idx)
	polygon = points
	polygons = polys

	# 星は部屋全体に敷き詰める（どの窓から見ても同じ空がつながって見える）
	var stars := Sprite2D.new()
	stars.texture = STARS
	stars.centered = false
	stars.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	stars.region_enabled = true
	var bounds := Rect2(origins[0], Vector2.ZERO)
	for o in origins:
		bounds = bounds.expand(o).expand(o + Vector2(64, 64))
	stars.position = bounds.position
	stars.region_rect = Rect2(bounds.position, bounds.size)
	add_child(stars)

	# 月はガラスの右上寄りに（雲より先に足して、雲が月の手前を通るようにする）
	for i in origins.size():
		if not variants[i].moon:
			continue
		var moon := Sprite2D.new()
		moon.texture = MOON
		moon.modulate = moon_color
		moon.centered = false
		moon.position = origins[i] + GLASS_RECT.position + Vector2(5, 2)
		add_child(moon)

	# 雲は窓ごとに 2 つ、ガラスの幅を横切ってゆっくり右へ流れ、左から戻ってくる
	for i in origins.size():
		if not variants[i].clouds:
			continue
		var glass := Rect2(origins[i] + GLASS_RECT.position, GLASS_RECT.size)
		var left := glass.position.x - CLOUD_SIZE.x
		var span := glass.size.x + CLOUD_SIZE.x
		for k in 2:
			var cloud := Sprite2D.new()
			cloud.texture = CLOUDS
			cloud.centered = false
			cloud.region_enabled = true
			cloud.region_rect = Rect2(Vector2(0, k * 12), CLOUD_SIZE)
			cloud.position.y = glass.position.y + (14.0 if k == 0 else 4.0) - (i % 2) * 2.0
			add_child(cloud)
			_clouds.append([cloud, left, span, span * (0.15 + 0.55 * k + 0.3 * i)])
	_place_clouds()

func _process(delta: float) -> void:
	for c in _clouds:
		c[3] = fmod(c[3] + CLOUD_SPEED * delta, c[2])
	_place_clouds()

func _place_clouds() -> void:
	for c in _clouds:
		# 小数座標だとピクセルがにじむので整数に丸める
		(c[0] as Sprite2D).position.x = roundf(c[1] + c[3])
