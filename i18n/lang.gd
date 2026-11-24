extends Node
## 表示言語（日本語 / 英語）の切り替え。autoload `Lang`。
##
## 翻訳の仕組み:
## - 原文は日本語。日本語のテキストをそのまま翻訳キーにし、英語は i18n/en.po に並べる（日英を同じファイルで見比べられる）。
## - Dialogue Manager のセリフ・キャラ名は、DM が tr(原文, "dialogue") で引くので、en.po では msgctxt "dialogue" を付ける。
## - コードの文字列は tr("原文") で引く（文脈なし）。
##
## 起動時の言語: 保存した設定があればそれ。無ければ OS（Web はブラウザ）の言語が日本語なら日本語、それ以外は英語。

signal changed

const SETTINGS_PATH := "user://settings.cfg"
const LOCALES := ["ja", "en"]


func _ready() -> void:
	var locale := _load_saved()
	if locale.is_empty():
		locale = "ja" if OS.get_locale_language() == "ja" else "en"
	TranslationServer.set_locale(locale)


func current() -> String:
	return "ja" if TranslationServer.get_locale().begins_with("ja") else "en"


func is_ja() -> bool:
	return current() == "ja"


## 日本語 ⇄ 英語を切り替えて保存する
func toggle() -> void:
	var next := "en" if is_ja() else "ja"
	TranslationServer.set_locale(next)
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("general", "locale", next)
	cfg.save(SETTINGS_PATH)
	changed.emit()


## 地の文を「」で囲む（英語では囲まない）
func quote(text: String) -> String:
	return "「%s」" % text if is_ja() else text


func _load_saved() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return ""
	var locale: String = cfg.get_value("general", "locale", "")
	return locale if locale in LOCALES else ""
