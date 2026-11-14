extends RefCounted

## 操作の成否と結果をまとめて返すコンテナ。
## GDScript には raise/例外がないため、API は Result オブジェクト方式で統一している。
## ok == true なら value に結果が入る。
## ok == false なら error にメッセージ、details に追加情報が入る。
##
## @example:
##     var res = pm.set_value("a", 1)
##     if res.ok:
##         print(res.value)
##     else:
##         push_error(res.error)

## 操作が成功したかどうか（bool）。
var ok: bool

## 成功時の返り値（Variant）。失敗時は null のことが多い。
var value: Variant

## 失敗時のエラーメッセージ（String）。成功時は空文字。
var error: String

## 失敗時の追加情報（Variant）。コンフリクト詳細などが入ることがある。
var details: Variant

func _init(p_ok: bool, p_value: Variant = null, p_error: String = "", p_details: Variant = null):
	ok = p_ok
	value = p_value
	error = p_error
	details = p_details
