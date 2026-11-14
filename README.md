# grimoire

## プロジェクト概要

GitHub Game Off 2026 提出用、Godot（4.6想定）の1画面パズルプラットフォーマー。
テーマは SHIFT。git風のブランチ／マージが核の仕組み。

セーブデータを「コミット・ブランチ・マージ」で扱う。プレイヤーはクイックセーブ（コミット）、ブランチ作成・切り替え、ブランチのマージをゲーム内で行い、ポーズメニューでコミット履歴グラフを確認できる。

セーブ状態のバージョン管理は **pmap**（`addons/pmap/`）で行う。Python の `persistent_map` を移植した HAMT ベースの不変辞書 + コミットグラフで、純 GDScript のためネイティブビルドは不要。

（経緯: 当初は libgit2 をラップした C++ GDExtension `MyGitClass` で実装していたが、pmap に置き換えて削除済み。）

## 開発ルール

### ファイル名は全部小文字（重要）

- アセット、シーン、スクリプトなど、プロジェクト内のファイル名は **全部小文字** で統一する（単語の区切りは `_`）。
- 理由：Windows はファイル名の大文字小文字を区別しないので、`Player.png` を `player.png` と参照してもローカルでは動いてしまう。しかし itch.io のサーバや Linux は区別するため、Web版で素材が読み込めない事故になる。
- 参照する側（`res://` パス、preload/load の文字列）も、実際のファイル名と完全に一致させる。

### 画面仕様

- 内部解像度は **640×352**、表示はフルスクリーンで整数倍拡大（1920×1080 なら3倍で上下12pxずつ帯、1280×720 なら2倍で上下8pxずつ帯）。Godot の設定：viewport 640×352、window mode = フルスクリーン、stretch mode = viewport、aspect = keep、scale mode = integer。
- 縦を 352 にしているのは、タイルで縦横とも割り切るため（360 は 32 で割り切れない）。
- タイルは **32×32px**、キャラクターは **32px** の原画。
- フィールドは横20マス×縦11マス（枠なし）。
- 比率の根拠：キャラ高さ ÷ 画面高さ = 32/352 ≒ 9.1%（Toodee and Topdee の実測比率 約8.9% に近い）。

### キー配置

| 操作 | キー |
|---|---|
| 移動 | 矢印キー（WASDでも可） |
| ジャンプ | Space |
| ブランチ切り替え | Shift |
| コミット（クイックセーブ） | C |
| ロード（最後のコミットに戻る） | R |
| マージ | Enter |
| ポーズメニュー（コミット履歴グラフ） | Esc |

- コンフリクト状態でマージ（Enter）を押すとブザー音が鳴り、赤字で「CONFLICT！」と表示される。マージは実行されない。
- ゴースト表示は、別ブランチの自分の位置を示す。

### その他の約束

- レンダラーは Compatibility（Web書き出しの必須条件）。
- `export_presets.cfg` は commit する（書き出し設定の再現用）。`.godot/` と書き出し成果物は commit しない。

## アーキテクチャ

```
project.godot               — Godot 4.6 プロジェクト（リポジトリルート = プロジェクトルート）
main/main.tscn            — メインシーン（level / pause_menu を含む）
main/main.gd             — 入力処理。Store を保持し、save / load / switch_branch / merge を実行
ui/pause_menu/pause_menu.gd       — ポーズメニュー。開くと GraphControl.refresh_graph() を呼ぶ
ui/graph/graph_control.gd    — メインシーンの Store からコミット履歴グラフ（GraphEdit）とブランチポインタを描画
sandbox/save_load_pmap.gd   — main.gd の save/load 処理の旧コピー（未使用）
dialogues/                  — Dialogue Manager アドオン用の会話データ
test/unit/                  — GUT テスト（test_hamt / test_pmap / test_store / test_merge）
addons/pmap/                — GDScript 移植: HAMT ベース不変辞書型ライブラリ (pmap)
  result.gd            — PMapResult（成否コンテナ）
  hamt.gd              — HAMT（Hash Array Mapped Trie）
  commit.gd            — Commit（コミットノード）
  store.gd             — Store（コミットグラフ・ブランチ・GC・永続化）
  merge.gd             — LCA 探索 / 3-way マージ
  utils.gd             — flatten / unflatten（ネスト辞書 ↔ フラット辞書変換）
  pmap.gd              — PMap（ユーザー向け不変辞書型 API）
```

## 初回セットアップ

`addons/` は **gitignore** されている（自作の `addons/pmap/` のみ例外として追跡）ため、以下の外部アドオンは各自 Godot AssetLib 等で `addons/` に配置し、プロジェクト設定で有効化する:
- `gut` — テストフレームワーク（設定は `.gutconfig.json`）
- `dialogue_manager` — 会話システム（autoload `DialogueManager`）
- `open_godot_mcp` — Open Godot MCP のエディタブリッジ（`open-godot-mcp` の uv キャッシュ内 `share/open_godot_mcp/addons/open_godot_mcp` からコピー）

## テストの実行

テストは **GUT** を使用し、`test/unit/` に配置されている。コンソールから実行:

```bash
/mnt/c/Godot/Godot_v4.6.2-stable_win64_console.exe --headless --path . \
  -s addons/gut/gut_cmdln.gd
```

Godot のパスは `.vscode/settings.json`（`gut-extension.godotOverridePath`）の設定と一致させること。`-gtest` オプションで特定のテストファイルを実行できる。

### e2eテスト方針（LLMとGUTの役割分担）

検証は二層構造にする。日常の合否判定にLLMは介在させない。

#### GUTの役割（再生と判定）

- 解法スクリプト（入力列＋assert）を再生する実行基盤。GutInputSenderで実際の入力イベントを送り、フレーム基準で決定的に再現する。
- 解法スクリプトはデータ（ステップ列）として持ち、レベル追加はデータ追加で対応する。ステップ例：`{hold: "move_right", frames: 30}`、`{press: "commit"}`、`{assert_tile: [13, 5]}`。
- assertはピクセル座標ではなく状態で行う：タイル座標、鍵の所持、現在のブランチとコミットの有無、コンフリクトの有無、クリアフラグ。
- 待ちはフレーム数または条件（接地するまで等）で書き、実時間のミリ秒指定はしない。
- 入力は `Input.parse_input_event` 経由で送ること。`Input.action_press` 単体では `_input()` に届かない。
- 全レベル分＋詰みチェック（事故手順→resetで復旧→解法が通る）をヘッドレスで一括実行し、失敗時はレベルとステップ位置を報告する。

#### LLMの役割（探索と保守）

- 新規・変更されたレベルの探索プレイで解法を見つけ、解法スクリプトの初版を作成する。
- テスト失敗時の切り分け：ゲームのバグか、意図した変更によるスクリプトの陳腐化かを判断し、必要ならスクリプトを更新する。
- 詰み手順など、新しい検証シナリオの追加。
- 日常の回帰テスト実行と合否判定には関与しない（GUTのみで完結させる）。

## 主な規約と注意点

- **GDScript のインデント**: タブ、スペース不可（`.vscode/settings.json`）
- **改行コード**: LF のみ（`.vscode/settings.json`）
- **Godot バージョン**: 4.6 ターゲット（`project.godot` の `config/features=PackedStringArray("4.6")`）
- **`.gitignore`** は `.godot/` と `addons/*` を除外する（`!addons/pmap/` で pmap のみ追跡対象）
- **このリポジトリに CI ワークフローはない**

---
## GDScript ライブラリ移植（pmap）の規約と注意点

`addons/pmap/` 配下は、Python の `persistent_map` を GDScript に移植した HAMT ベースの不変辞書型ライブラリ。

### エラー表現
- GDScript に `raise` がないため、操作の成否は **結果オブジェクト方式**（`PMapResult`：`ok` / `value` / `error` / `details`）で返す

### クラス設計
- **内部クラスは別ファイルに分離する**。`extends RefCounted` 付き inner class は `preload` 経由で `.new()` が使えない場合がある（`Commit` → `commit.gd`）
- 他スクリプトから型参照されるクラスには **`class_name` を付ける**（`PMap`、`Store`）。`Array[PMap]` や関数シグネチャで必須

### Typed Array
- GDScript の `Array[int]` は実行時に厳格にチェックされる。**公開 API の引数は `Array` とし、内部で `Array[int]` にキャスト** する

### センチネル値
- Python の `is` に相当する同一インスタンス比較がないため、センチネル値（`_DELETED`）を使う場合は **型チェックを含む専用比較関数** を用意する。異なる型を `==` / `!=` で比較するとランタイムエラー

### 循環参照
- `preload` で相互参照するとコンパイルエラー。**`load()` で遅延ロード** するか、インターフェースを分離する

### 永続化
- `JSON.parse_string()` は整数を **float に変換** する。JSON ラウンドトリップ後の値を扱う場合は型を考慮する
