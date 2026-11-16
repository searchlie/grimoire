class_name BreakableFloor extends StaticBody2D
## 踏むと壊れる床（すり抜け床と同じ当たり判定）。
## 状態はコミットに記録されるので、R・reset・Shift・マージで元に戻る（仕様 項目14）。
## main はグループ "versioned" のノードの save_state / load_state を使う。

var broken := false:
	set(v):
		broken = v
		visible = not v
		$CollisionShape2D.set_deferred("disabled", v)

func _ready() -> void:
	add_to_group("versioned")
	$TopSensor.body_entered.connect(_on_top_body_entered)

## 上から乗ったときだけ壊れる（下からすり抜けて跳び上がる途中では壊れない）
func _on_top_body_entered(body: Node2D) -> void:
	if broken or not body is CharacterBody2D:
		return
	if (body as CharacterBody2D).velocity.y < 0.0:
		return
	broken = true

func save_state() -> Variant:
	return broken

func load_state(v: Variant) -> void:
	broken = bool(v)
