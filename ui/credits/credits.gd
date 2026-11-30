extends Control
## クレジット。タイトル画面の「Credits」から開く。
## PAGES のページを1枚ずつフェードで切り替える。決定キーで次へ、最後のページの次とキャンセルキーでタイトルへ戻る。
## 内容を直すときは PAGES だけを書き換える（見出し＋行の並び）。

@export_file("*.tscn") var title_scene := "res://ui/title/title_screen.tscn"

const BG_COLOR := Color("0b0a12")
const HEAD_COLOR := Color("fbe8b0")
const TEXT_COLOR := Color("e8e4f0")
const HINT_COLOR := Color(1, 1, 1, 0.4)
const FADE_SEC := 0.4

## 1ページ = [見出し, 行, 行, ...]。行は空文字で1行あける
const PAGES := [
	["G.I.T. — Grimoire of Interwoven Timelines", "", "Made by searchlie", "with", "Code — Claude (Anthropic)", "Art — Z-Image Turbo + Pixel Art Style LoRA (tarn59)", "Portraits — Qwen-Image Rapid AIO + Pixel Portrait LoRA (svntax-dev)", "Music — ACE-Step 1.5", "Project Management — Muse (Meta)"],
	["Fonts", "", "DotGothic16 — Fontworks", "Righteous — Astigmatic", "alagard — Hewett Tsoi"],
	["Assets", "", "Tiles — Kings and Pigs by Pixel Frog (CC0)", "Logo lettering — based on Super Bubble by fsuarez913", "Sound effects — Heigh-hoo, Jacco18, LuKaiX (freesound, CC0)"],
	["Tools", "", "Godot Engine", "Dialogue Manager — Nathan Hoad", "Aseprite", "ComfyUI"],
	["Special Thanks — Playtesting", "", "ooxon", "seg"],
	["Thank you for playing!", "", "Made for GitHub Game Off 2026"],
]

## エンディングから持ち越した BGM の、ルートでの名前（ending.gd と同じ）
const CARRIED_BGM := "CarriedBgm"

var _index := 0
## エンディングから持ち越した BGM（タイトルから来たときは null）
var _carried_bgm: AudioStreamPlayer
var _busy := false
var _content: VBoxContainer


func _ready() -> void:
	# エンディングから来たときは、流れている BGM をそのまま使い、自分の BGM は鳴らさない
	_carried_bgm = get_tree().root.get_node_or_null(CARRIED_BGM)
	if _carried_bgm:
		$Bgm.autoplay = false
		$Bgm.stop()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = BG_COLOR
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_content = VBoxContainer.new()
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_theme_constant_override("separation", 4)
	add_child(_content)

	var hint := Label.new()
	hint.text = "Enter: Next   Esc / P: Back"
	hint.add_theme_color_override("font_color", HINT_COLOR)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.position = Vector2(0, 352 - 24)
	hint.size = Vector2(632, 16)
	add_child(hint)

	_show(0)
	_content.modulate.a = 0.0
	_busy = true
	var tw := create_tween()
	tw.tween_property(_content, "modulate:a", 1.0, FADE_SEC)
	tw.tween_callback(func() -> void: _busy = false)


func _show(i: int) -> void:
	_index = i
	for c in _content.get_children():
		c.queue_free()
	var page: Array = PAGES[i]
	for j in page.size():
		var label := Label.new()
		label.text = page[j]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", HEAD_COLOR if j == 0 else TEXT_COLOR)
		_content.add_child(label)


func _unhandled_input(event: InputEvent) -> void:
	if _busy:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("jump"):
		get_viewport().set_input_as_handled()
		_busy = true
		var tw := create_tween()
		tw.tween_property(_content, "modulate:a", 0.0, FADE_SEC)
		if _index + 1 >= PAGES.size():
			tw.tween_callback(_return_to_title)
			return
		tw.tween_callback(func() -> void: _show(_index + 1))
		tw.tween_property(_content, "modulate:a", 1.0, FADE_SEC)
		tw.tween_callback(func() -> void: _busy = false)
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_busy = true
		var tw := create_tween()
		tw.tween_property(_content, "modulate:a", 0.0, FADE_SEC)
		tw.tween_callback(_return_to_title)


func _return_to_title() -> void:
	if is_instance_valid(_carried_bgm):
		_carried_bgm.queue_free()
	get_tree().change_scene_to_file(title_scene)
