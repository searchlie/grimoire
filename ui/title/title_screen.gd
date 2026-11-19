extends Control
## タイトル画面。背景・エヴェレッタ・ロゴは2倍で表示する（どれも 1 ドット = 2px にそろえてある）。
## メニューは上下キーで選び、決定キーで実行する。

## 「Start」で始めるシーン
@export_file("*.tscn") var game_scene := "res://main/main.tscn"

const COLOR_SELECTED := Color("#fbe8b0")
const COLOR_NORMAL := Color(1, 1, 1, 0.6)

@onready var _items: Array[Label] = [$Menu/Start, $Menu/Quit]
var _index := 0


func _ready() -> void:
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		_index = posmod(_index - 1, _items.size())
		_refresh()
	elif event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		_index = posmod(_index + 1, _items.size())
		_refresh()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("jump"):
		_activate()
	else:
		return
	get_viewport().set_input_as_handled()


func _activate() -> void:
	match _items[_index].name:
		"Start":
			get_tree().change_scene_to_file(game_scene)
		"Quit":
			get_tree().quit()


func _refresh() -> void:
	for i in _items.size():
		var item := _items[i]
		var selected := i == _index
		item.text = ("▶ " if selected else "  ") + String(item.name)
		item.add_theme_color_override("font_color", COLOR_SELECTED if selected else COLOR_NORMAL)
