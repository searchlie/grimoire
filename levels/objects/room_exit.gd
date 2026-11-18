class_name RoomExit extends Area2D
## 部屋の出口。プレイヤーが入ると、行き先の部屋の指定した入口へ移る。
## 入口（Marker2D）は出口の Area2D と重ならない位置に置くこと（着いた瞬間にまた出てしまうため）

## twisted：捻じ曲げられた遷移（左の出口から入ったのに右の入口に出る、またはその逆）。特殊演出に使う
signal reached(target_room: String, target_entrance: StringName, twisted: bool)

@export_file("*.tscn") var target_room: String
@export var target_entrance: StringName
## 行き止まりの仕掛け（3 面）。同じ dead_end_group を持つ出口のうち、最初に通った出口は
## 以後ずっと dead_end_entrance へ行く（残りは target_entrance）。空なら使わない
@export var dead_end_group: StringName
@export var dead_end_entrance: StringName
## この出口のすぐ下にある、この部屋の入口。行き先から戻ってくるときに使う
@export var back_entrance: StringName
## 戻る側の出口に設定する（dead_end_group も同じものを入れる）。
## true なら行き止まりに決まった出口の下へ、false ならもう片方の出口の下へ戻る
@export var return_to_dead_end := false
@export var is_return := false

## 行き止まりに決まった出口の back_entrance（グループ名 → 入口名）。
## コミットには入れない：R・Shift で戻っても決まったまま（戻して反対側へ行けば正解になる）
static var dead_end_choice := {}
## グループの出口の back_entrance の一覧（グループ名 → 入口名の配列）
static var _group_entrances := {}

func _ready() -> void:
	if dead_end_group != &"" and not is_return:
		var list: Array = _group_entrances.get_or_add(dead_end_group, [])
		if back_entrance not in list:
			list.append(back_entrance)
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		var entrance := _entrance()
		reached.emit(target_room, entrance, _is_twisted(entrance))

func _entrance() -> StringName:
	if dead_end_group == &"":
		return target_entrance
	if is_return:
		var dead: StringName = dead_end_choice.get(dead_end_group, &"")
		if dead == &"":
			return target_entrance
		if return_to_dead_end:
			return dead
		for e in _group_entrances.get(dead_end_group, []):
			if e != dead:
				return e
		return target_entrance
	if not dead_end_choice.has(dead_end_group):
		dead_end_choice[dead_end_group] = back_entrance
	return dead_end_entrance if dead_end_choice[dead_end_group] == back_entrance else target_entrance

## 行き止まりの仕掛けの出口で、出口の左右（部屋の中央より左か）と行き先の入口の左右が食い違うか
func _is_twisted(entrance: StringName) -> bool:
	if dead_end_group == &"":
		return false
	var exit_left := position.x < get_viewport_rect().size.x / 2.0
	return exit_left != String(entrance).ends_with("left")
