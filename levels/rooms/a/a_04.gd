extends Room
## 水晶玉が Delete（もう一方のブランチの削除）を実際にやらせる部屋。
## 話しかけると「Delete を長押しして」と頼まれる（台詞の do delete_asked）。ブランチが 2 本から 1 本に減ったら
## 学院長が続きを話し、ポーズメニューを開くとメニューの中でコミットグラフの見方を話す（do queue_menu("a04_graph")）。
## 消さなくても先へは進める（左下を通る解き方は 1 本で足りる）

## 頼まれる前 → 頼まれた（消すのを待つ）→ 消した
enum Step { IDLE, ASKED, DELETED }

var _step := Step.IDLE
var _heads := {}
## 消したブランチの先頭が、どのブランチからも届かなくなった（グラフに半透明で残る）か。台詞の if で読む
var left_behind := false

@onready var _ball: CrystalBall = $CrystalBall

func _ready() -> void:
	super()
	_ball.extra_states = [self]

## 台詞から呼ぶ：Delete を頼んだ
func delete_asked() -> void:
	if _step == Step.IDLE:
		_step = Step.ASKED
		_ball.title = "a04_delete"

func _physics_process(_delta: float) -> void:
	var main := get_tree().current_scene
	if main == null or not main.get("store"):
		return
	var branches: Dictionary = main.store.list_branches()
	if CrystalBall.talking or branches == _heads:
		return
	var was_split := _heads.size() == 2
	var old := _heads
	_heads = branches.duplicate()
	if _step == Step.ASKED and was_split and branches.size() == 1:
		var kept: int = branches.values()[0]
		var dead: Array = main.store.gc([], true).value
		left_behind = false
		for cid in old.values():
			if cid != kept and cid in dead:
				left_behind = true
		_step = Step.DELETED
		_ball.title = "a04_deleted"
		var p: CharacterBody2D = main.get("player")
		if p != null:
			_ball.speak("a04_deleted", p)
