extends Room
## 分岐点の練習部屋。部屋そのものがコミットツリーの形をしている（地形は tools/build_practice_rooms.gd の図）。
## 分かれ道はどれも「縦穴を跳んで登る」か「そのまま歩く」か。縦穴の一方通行の床は上から降りられないので、
## 分かれた先から歩いては戻れない。戻るにはポーズメニューを使う。
## 水晶玉に話しかけると始まり、段階が進むたびに学院長が次の一言を話す。
##   1. A でコミット → 縦穴を登った上の段の B で分岐 → 二人で通路 1（植木鉢）と通路 2（壺）の奥でコミット。分岐点は B
##   2. ポーズメニューで片方を A のコミットへ戻す。分岐点が A へ移る
##   3. Delete 長押しで上の段のほうを消し、地上を歩いて C で分岐し直す。分岐点は C
##   4. 一人は C の縦穴を登って通路 3 の奥、もう一人は地上を通路 4 の奥（出口の手前の宝石の山）まで歩いてコミット
##   5. ポーズメニューで植木鉢のコミットを選ぶ。選んでいるコミット（今のブランチの色の輪）は植木鉢、破線の菱形（移したときの
##      分岐点）は A と分かれて見えるので、菱形の意味が分かる。そこへ移すと分岐点は A へ
## 「ポーズメニューを開いて」と言ったら会話を区切り、続きはメニューを開いたときに水晶玉が話す（台詞の do queue_menu）
## 終わったあと話しかけると、もう一度練習するか尋ねられる（はい → practice_again）。出口は通路 4 の右端

## 小物の足元の位置（p_02.tscn の配置と同じ）
const A := Vector2(144, 320)
const B := Vector2(400, 160)
const C := Vector2(368, 320)
const END1 := Vector2(560, 96)
const END2 := Vector2(560, 160)
## 通路 3・通路 4 の床の高さと、奥とみなす x（通路 3 の奥にはコインの山を目印に置いている）
const END3_Y := 256.0
const END4_Y := 320.0
const END_X := 496.0
const NEAR_X := 16.0
const NEAR_Y := 8.0

const Merge = preload("res://addons/pmap/merge.gd")

enum Step { IDLE, COMMIT_A, SPLIT_B, ENDS, ENDS2, OPEN, RESET, DELETE, LOWER, SPLIT_C, SPLIT_C2, PICK, RESET2, FREE }

## 段階ごとに、↑で話しかけたときにくり返す説明
const REPEAT := {
	Step.IDLE: "p02_intro", Step.COMMIT_A: "p02_commit", Step.SPLIT_B: "p02_split", Step.ENDS: "p02_ends", Step.ENDS2: "p02_ends2",
	Step.OPEN: "p02_open", Step.RESET: "p02_reset", Step.DELETE: "p02_delete", Step.LOWER: "p02_lower",
	Step.SPLIT_C: "p02_split_c", Step.SPLIT_C2: "p02_split_c2", Step.PICK: "p02_pick", Step.RESET2: "p02_pick",
	Step.FREE: "p02_free",
}

var _step := Step.IDLE
var _heads := {}
## 植木鉢（通路 1 の奥）のコミット。終盤にポーズメニューで選ばせる
var _pot_cid := -1

@onready var _ball: CrystalBall = $CrystalBall

func _ready() -> void:
	super()
	_ball.title = REPEAT[_step]
	_ball.extra_states = [self]
	var main := _main()
	var graph: Node = main.get_node_or_null("CanvasLayer2/pauseMenu/CommitGraph") if main else null
	if graph:
		graph.commit_focused.connect(_on_commit_focused)

## ポーズメニューで植木鉢のコミットを選んだら、メニューの中で破線の菱形の意味を話す
## （選んでいるコミットは植木鉢、破線の菱形＝移したときの分岐点は砂時計、と分かれて見える）
func _on_commit_focused(cid: int) -> void:
	if _step != Step.PICK or cid != _pot_cid:
		return
	_step = Step.RESET2
	_ball.title = REPEAT[_step]
	var p := _player()
	if p != null:
		_ball.speak_in_menu("p02_focus", p)

func _main() -> Node:
	return get_tree().current_scene

func _player() -> CharacterBody2D:
	return _main().get("player")

func _physics_process(_delta: float) -> void:
	var main := _main()
	if main == null or not main.has_method("head_commit"):
		return
	var branches: Dictionary = main.store.list_branches()
	if _step == Step.IDLE:
		_heads = branches.duplicate()
		if CrystalBall.talking and _ball._talking:
			_step = Step.COMMIT_A
			_ball.title = REPEAT[_step]
		return
	if CrystalBall.talking:
		return
	if branches == _heads:
		return
	var was_split := _heads.size() == 2
	_heads = branches.duplicate()
	if branches.size() == 1:
		_on_single(branches.values()[0], was_split)
	else:
		_on_split_change()

## ブランチが 1 本のときの変化（コミット・マージ・削除）
func _on_single(head: int, was_split: bool) -> void:
	var at_a := _near(_main().commit_local_position(head), A)
	if _step == Step.COMMIT_A and at_a:
		_go(Step.SPLIT_B)
	elif was_split and _step == Step.DELETE:
		# 上の段のほうのブランチを Delete で消した。本の山で分け直す
		_go(Step.LOWER, "p02_deleted")
	elif was_split and _step not in [Step.IDLE, Step.COMMIT_A, Step.FREE]:
		# 途中で 1 本に戻った（マージ・削除）。A のコミットからやり直す
		_go(Step.COMMIT_A)

## ブランチが 2 本のときの変化（分岐・コミット・ポーズメニューでの reset）
func _on_split_change() -> void:
	var lca: Variant = _lca_pos()
	var a: Variant = _head_pos("ruby")
	var b: Variant = _head_pos("sapphire")
	match _step:
		Step.SPLIT_B:
			if _near(lca, B) and _has_a_before_b():
				_go(Step.ENDS)
			else:
				_say(REPEAT[_step])
		Step.ENDS:
			# 指図は 1 回に 1 つ。片方が植木鉢でコミットしたら、もう一人の分を言う
			if _near(lca, B) and (_near(a, END1) or _near(b, END1)):
				_pot_cid = _heads["ruby"] if _near(a, END1) else _heads["sapphire"]
				_go(Step.ENDS2)
		Step.ENDS2:
			if _near(lca, B) and ((_near(a, END1) and _near(b, END2)) or (_near(b, END1) and _near(a, END2))):
				_go(Step.OPEN)
		Step.OPEN, Step.RESET:
			if _near(lca, A):
				_go(Step.DELETE, "p02_moved")
		Step.LOWER:
			# Delete で 1 本にしてから、本の山で Shift（分岐）した
			if _near(lca, C):
				_go(Step.SPLIT_C, "p02_split_c_first")
			else:
				_say(REPEAT[_step])
		Step.SPLIT_C:
			if _near(lca, C) and (_at_end(a, END3_Y) or _at_end(b, END3_Y)):
				_go(Step.SPLIT_C2)
		Step.SPLIT_C2:
			if _near(lca, C) and ((_at_end(a, END3_Y) and _at_end(b, END4_Y)) or (_at_end(b, END3_Y) and _at_end(a, END4_Y))):
				_go(Step.PICK)
		Step.PICK, Step.RESET2:
			# ポーズメニューで植木鉢のコミットへ移した。分岐点は砂時計へ
			if _near(lca, A):
				_go(Step.FREE, "p02_done")

## B の分岐点より前に、A のコミットがあるか（A でコミットしてから B へ来たか）。
## 分岐点の 1 つ前だけを見ると、B（燭台の前）や縦穴の途中でコミットしてから Shift で分けたときに外れるので、
## 祖先をさかのぼって探す（A のコミットが祖先にあれば、あとで片方を A へ戻して分岐点を A へ移せる）
func _has_a_before_b() -> bool:
	var main := _main()
	var lca: int = Merge.find_lca(main.store, _heads["ruby"], _heads["sapphire"])
	var seen := {}
	var queue: Array = [lca] if lca >= 0 else []
	while not queue.is_empty():
		var cid: int = queue.pop_back()
		if seen.has(cid):
			continue
		seen[cid] = true
		var commit = main.store.commits.get(cid)
		if commit == null:
			continue
		for parent in commit.parents:
			if _near(main.commit_local_position(parent), A):
				return true
			queue.append(parent)
	return false

## 終わったあとの「もう一度練習しますか？」で「はい」を選んだ（台詞の do から呼ばれる）
func practice_again() -> void:
	_step = Step.COMMIT_A
	_ball.title = REPEAT[_step]

func _go(step: Step, title_ := "") -> void:
	_step = step
	_ball.title = REPEAT[step]
	_say(title_ if title_ != "" else REPEAT[step])

func _say(title_: String) -> void:
	var p := _player()
	if p != null:
		_ball.speak(title_, p)

func _head_pos(branch: String) -> Variant:
	if not _heads.has(branch):
		return null
	return _main().commit_local_position(_heads[branch])

func _lca_pos() -> Variant:
	if _heads.size() != 2:
		return null
	var main := _main()
	var lca: int = Merge.find_lca(main.store, _heads["ruby"], _heads["sapphire"])
	return main.commit_local_position(lca) if lca >= 0 else null

func _near(pos: Variant, target: Vector2) -> bool:
	return pos != null and absf(pos.x - target.x) <= NEAR_X and absf(pos.y - target.y) <= NEAR_Y

## 通路 3・通路 4 の奥（床の高さが floor_y で、END_X より右）にいるか
func _at_end(pos: Variant, floor_y: float) -> bool:
	return pos != null and pos.x >= END_X and absf(pos.y - floor_y) <= NEAR_Y
