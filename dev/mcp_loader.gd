extends Node

## 開発用の Open Godot MCP のランタイム（入力の送信・godot_exec・スクショ）を、
## 使えるときだけ読み込む。
## - addons/open_godot_mcp/ は gitignore されているので、clean clone には無い → 何もしない
## - 書き出したゲーム（itch 版）には "editor" フィーチャーが無い → 何もしない
## project.godot に McpRuntimeAutoload を直接書くと、実体の無い環境で起動エラーになるため、こうしている。
## プラグインが project.godot へ autoload を書き戻さないよう、エディタ設定
## open_godot_mcp/runtime/auto_inject を false にしておく（README 参照）。

const MCP_RUNTIME := "res://addons/open_godot_mcp/runtime/runtime_autoload.gd"


func _ready() -> void:
	if not OS.has_feature("editor"):
		return
	if not ResourceLoader.exists(MCP_RUNTIME):
		return
	var runtime: Node = load(MCP_RUNTIME).new()
	runtime.name = "McpRuntimeAutoload"
	get_tree().root.add_child.call_deferred(runtime)
