extends Room
## 水晶玉が実際に Shift（ブランチの作成）をさせる部屋。
## 分岐していないときに話しかけると「Shift を押して」と頼まれる（台詞の do split_asked）。
## ブランチが 1 本から 2 本に増えたら、学院長が続き（ブランチの説明と分岐点のアメジスト）を話す。
## 分岐してから話しかけたときは、台詞の if branched で続きへ飛ぶ

## 頼まれてから分岐するまでの間か
var _asked := false
var _count := 0

@onready var _ball: CrystalBall = $CrystalBall

func _ready() -> void:
	super()
	_ball.extra_states = [self]

## 台詞から呼ぶ：Shift を頼んだ
func split_asked() -> void:
	_asked = true
	_ball.title = "a03_split"

func _physics_process(_delta: float) -> void:
	var main := get_tree().current_scene
	if main == null or not main.get("store"):
		return
	if CrystalBall.talking:
		return
	var count: int = main.store.list_branches().size()
	var was := _count
	_count = count
	if _asked and was == 1 and count == 2:
		_asked = false
		# 次に話しかけたときは、ふだんの a03（分岐済みなら「もう分岐していましたか」）に戻す
		_ball.title = "a03"
		var p: CharacterBody2D = main.get("player")
		if p != null:
			_ball.speak("a03_branched", p)
