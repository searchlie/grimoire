# GUT e2eスターター — 解法スクリプト再生ランナー（2026-11-13作成）

リポジトリ版について：2026-11-15、Issue #19（4.5節と石シナリオへの参照）と Issue #6（全レベルの詰み確認）から参照できるよう `docs/` に掲載。変更があればマネージャー（Muse）が手元版と同期する。

目的：README.md の「e2eテスト方針」を、そのまま動かせる形にしたもの。
LLMは日常の検証に関与しない。解法スクリプト（データ）＋ GUT の再生＋状態ベースの
assert だけで、全レベルをヘッドレスで一括実行する。

## 前提（READMEと会話の決定どおり）

- 画面：内部640×352、タイル32px、キャラ32px（横20×縦11マス）。キー：移動＝矢印（WASD可）、
  ジャンプ＝Space、ブランチ切替＝Shift、コミット＝C、ロード（reset）＝R、マージ＝Enter。
  （2026-11-15更新：#15クローズで640×352・32pxに確定。旧B案640×360・24pxは置き換え。
  キー配置は#16で確定したものと一致しており書き換え不要。）
- 入力は `GutInputSender`（`Input`宛て）で送る。`Input.parse_input_event` 経由なので、
  ゲーム側からは本物のキー入力と区別がつかない。`Input.action_press()` 単体では
  `_input()` に届かない点に注意。
- assert はピクセル座標ではなく状態で書く（タイル座標・鍵・ブランチ／コミット・
  コンフリクト・クリアフラグ）。待ちはフレーム数か条件（「接地するまで」型）。
- GUT の API は GUT 9.6.0 の公式ドキュメントで確認済み：
  `GutInputSender.new(Input)`、`key_down(KEY_RIGHT).hold_frames(n)`、
  `wait_frames(n)`、`await sender.idle`、`release_all()`、
  `set_auto_flush_input(true)`。テスト側の `await wait_physics_frames(n)` も
  GUT のテスト用ヘルパーとして実例で確認済み。

## 差し替え点（実装側で埋める部分。ここだけ埋めれば動く）

1. `test_solution.gd` の `before_each()`：レベルシーンの読み込み方
   （シーンのパスと、プレイヤー／ゲーム状態への参照の取り方）。
2. 同ファイルの `_state()`：ゲームの状態を辞書で返す関数。
   返すキー：`tile`（Vector2i）、`has_key`（bool）、`branch`（String）、
   `conflict`（bool）、`cleared`（bool）、`grounded`（bool）。
   座標はタイル座標で返すこと。ピクセル座標で assert を書かない。
3. キー名の対応表 `KEY_BY_NAME`：物理キーで送っているので、プロジェクトの
   InputMap のアクション名には依存しない。アクション名で送りたい場合は
   `key_down(KEY_...)` を `action_down("アクション名")` に置き換える。

## 1. ランナー：`res://test/test_solution.gd`

```gdscript
extends GutTest

var _sender: GutInputSender

# READMEのキー配置どおり。物理キーで送るので InputMap の名前には依存しない。
const KEY_BY_NAME := {
	"right": KEY_RIGHT,
	"left": KEY_LEFT,
	"up": KEY_UP,
	"down": KEY_DOWN,
	"jump": KEY_SPACE,
	"branch": KEY_SHIFT,
	"commit": KEY_C,
	"reset": KEY_R,
	"merge": KEY_ENTER,
}

func before_each() -> void:
	_sender = GutInputSender.new(Input)
	_sender.set_auto_flush_input(true)
	# TODO(差し替え点1): レベルシーンを読み込んで add_child する。
	# 例: var level = load("res://levels/level01.tscn").instantiate()
	#     add_child(level)
	await wait_physics_frames(2)

func after_each() -> void:
	_sender.release_all()

# TODO(差し替え点2): ゲームの状態を辞書で返す。座標はタイル座標で。
func _state() -> Dictionary:
	# 例: return {
	#   "tile": _player.tile_pos(),
	#   "has_key": _player.has_key(),
	#   "branch": _game.current_branch(),
	#   "conflict": _game.is_conflict(),
	#   "cleared": _game.is_cleared(),
	#   "grounded": _player.is_on_floor(),
	# }
	return {}

func _key(step_key: String) -> Key:
	assert_true(KEY_BY_NAME.has(step_key), "unknown key: " + step_key)
	return KEY_BY_NAME[step_key]

func _assert_state(expected: Dictionary) -> void:
	var s := _state()
	for k in expected.keys():
		if k == "tile":
			var want := Vector2i(expected["tile"][0], expected["tile"][1])
			assert_eq(s.get("tile"), want, "tile should be %s, got %s" % [want, s.get("tile")])
		else:
			assert_eq(s.get(k), expected[k], "%s should be %s, got %s" % [k, expected[k], s.get(k)])

func _await_until(cond_key: String, max_frames: int) -> void:
	for i in max_frames:
		if _state().get(cond_key, false):
			return
		await wait_physics_frames(1)
	assert_true(_state().get(cond_key, false), "timed out waiting for " + cond_key)

func _run_steps(steps: Array) -> void:
	for step in steps:
		var d := step as Dictionary
		if d.has("hold"):
			_sender.key_down(_key(d["hold"])).hold_frames(int(d.get("frames", 30)))
			await _sender.idle
		elif d.has("press"):
			_sender.key_down(_key(d["press"])).hold_frames(1)
			await _sender.idle
			await wait_physics_frames(2)
		elif d.has("wait_frames"):
			await wait_physics_frames(int(d["wait_frames"]))
		elif d.has("wait_until"):
			await _await_until(d["wait_until"], int(d.get("max_frames", 120)))
		elif d.has("assert"):
			_assert_state(d["assert"])
		else:
			fail("unknown step: " + str(d))

func _load_solution(path: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f, "cannot open " + path)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	return data.get("steps", [])

func test_level01_solution() -> void:
	_run_steps(_load_solution("res://test/data/level01_solution.json"))

func test_level01_stuck_then_recover() -> void:
	_run_steps(_load_solution("res://test/data/level01_stuck.json"))
	# 復旧できたら、解法スクリプトがそのまま通る（＝詰みなしの証明）
	_run_steps(_load_solution("res://test/data/level01_solution.json"))
```

## 2. 解法スクリプトの例：`res://test/data/level01_solution.json`

会話で挙げたレベル1の想定解法（右へ進んでコミット → 切替えて登ってコミット →
マージで斜め移動 → ゴール）の形そのまま。**タイル座標は会話の例の仮の数字なので、
実際のレベル1に合わせて書き換えること。** 枠組みと順番が合っていればよい。

```json
{
  "level": "level01",
  "steps": [
    { "hold": "right", "frames": 30 },
    { "assert": { "grounded": true } },
    { "press": "commit" },
    { "press": "branch" },
    { "hold": "up", "frames": 20 },
    { "hold": "right", "frames": 20 },
    { "wait_until": "grounded", "max_frames": 120 },
    { "assert": { "tile": [13, 5] } },
    { "press": "commit" },
    { "press": "merge" },
    { "assert": { "tile": [18, 3], "conflict": false } },
    { "hold": "right", "frames": 30 },
    { "assert": { "cleared": true } }
  ]
}
```

## 3. 詰みチェックの例：`res://test/data/level01_stuck.json`

「わざとコンフリクトを起こす → Rで戻れる → 解法が通る」の事故手順＋復旧。
レベルごとに1本足すと「詰みなし」の仕様が自動で守られる。

```json
{
  "level": "level01",
  "steps": [
    { "hold": "right", "frames": 30 },
    { "press": "commit" },
    { "press": "branch" },
    { "hold": "right", "frames": 30 },
    { "press": "commit" },
    { "press": "merge" },
    { "assert": { "conflict": true } },
    { "press": "reset" },
    { "assert": { "conflict": false } }
  ]
}
```

※ 上の2本の手順は、phewの実際のレベル1の配置に合わせて調整が必要。
とくに「両ブランチが同じ軸（x）を変更してコンフリクトになる」手順かどうかは、
レベル設計次第。コンフリクトにならない手順なら、このJSONの assert が落ちる
（＝手順のほうが間違っている）ので、手順側を直すこと。

## 4. 回し方（ヘッドレス一括実行）

```bash
godot --headless --path <プロジェクトのパス> -s addons/gut/gut_cmdln.gd -gdir res://test -gexit
```

- `-gdir` で `res://test` 以下のテストを全部流して `-gexit` で終了する、GUTの
  コマンドライン実行の形。手元の GUT のバージョンでフラグ名を確認すること。
- 新しいレベルは「データファイル（JSON）1個追加＋テスト関数1行追加」だけ。
  LLMに探索させるときも、このJSON形式で解法を吐かせればそのまま資産になる。
- 失敗したときの読み方：落ちた assert の直前のステップが「どこで・何がズレたか」。
  状態は `_state()` 経由で取れるので、失敗時にスナップショットを print する
  行を `_assert_state()` に足すと切り分けが速い。

## 4.5 追加（2026-11-14決定）：石マージの詰みチェック

仕様書の項目9「かべのなかにいる」の検証として、次を追加すること（実装時に座標・手順は実レベル1に合わせて書き換える）：

- `_state()` に `"in_stone"`（bool）を追加する。
- データ `res://test/data/level01_stone.json`（石へマージ → `in_stone: true` かつ `conflict: false` → コミットを押しても `in_stone` のまま → R（HEAD＝石の中）では `in_stone` のまま → ポーズのグラフからマージ前のコミットへ reset で `in_stone: false`）と、復旧後に解法スクリプトを通す `test_level01_stone_then_recover` を追加する。仕様の正は `docs/git-merge-platformer-spec.md` の項目9。
- 注記（2026-11-15）：Issue #19 では JSON シナリオは作らず、`test/integration/test_in_stone.gd` で代用した経緯がある。レベル単位の詰みチェックを増やすときは、この節の JSON 方式を正とする。

## 5. このスターターでやっていないこと

- Open-Godot-MCP（探索用）との接続は別レイヤー。日常の検証はこのGUTだけで完結する。
- レベルごとの具体的な解法・座標は phew のレベル設計次第で、このファイルにはない。
- ジャンプの気持ちよさや難易度の適正は測れない。人間の領分のまま。
