extends Polygon2D


var vertices_count: int = 32
var radius: float = 15.0
	
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var points = PackedVector2Array()
	
	# 数学的に等間隔な頂点を計算
	for i in range(vertices_count):
		# 360度(2*PI)を頂点数で分割
		var angle = (PI * 2.0 / vertices_count) * i
		var x = cos(angle) * radius
		var y = sin(angle) * radius
		points.append(Vector2(x, y))
	
	# Polygon2Dの頂点データに流し込む
	self.polygon = points

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
