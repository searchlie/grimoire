# AGENTS.md

## プロジェクト概要

セーブデータを「コミット・ブランチ・マージ」で扱う Godot 4.6 の 2D アクションゲーム（`game/`）。プレイヤーはクイックセーブ（コミット）、ブランチ作成・切り替え、ブランチのマージをゲーム内で行い、ポーズメニューでコミット履歴グラフを確認できる。

セーブ状態のバージョン管理は **pmap**（`game/src/pmap/`）で行う。Python の `persistent_map` を移植した HAMT ベースの不変辞書 + コミットグラフで、純 GDScript のためネイティブビルドは不要。

（経緯: 当初は libgit2 をラップした C++ GDExtension `MyGitClass` で実装していたが、pmap に置き換えて削除済み。リポジトリ名 `git_extension` はその名残。）

## アーキテクチャ

```
game/                         — Godot 4.6 プロジェクト（ゲーム本体 + GUT テスト）
  scenes/main.tscn            — メインシーン（level / pause_menu を含む）
  scripts/main.gd             — 入力処理。Store を保持し、save / load / switch_branch / merge を実行
  scripts/pause_menu.gd       — ポーズメニュー。開くと GraphControl.refresh_graph() を呼ぶ
  scripts/graph_control.gd    — メインシーンの Store からコミット履歴グラフ（GraphEdit）とブランチポインタを描画
  scripts/save_load_pmap.gd   — main.gd の save/load 処理の旧コピー（未使用）
  dialogues/                  — Dialogue Manager アドオン用の会話データ
  test/unit/                  — GUT テスト（test_hamt / test_pmap / test_store / test_merge）
game/src/pmap/                — GDScript 移植: HAMT ベース不変辞書型ライブラリ (pmap)
  result.gd            — PMapResult（成否コンテナ）
  hamt.gd              — HAMT（Hash Array Mapped Trie）
  commit.gd            — Commit（コミットノード）
  store.gd             — Store（コミットグラフ・ブランチ・GC・永続化）
  merge.gd             — LCA 探索 / 3-way マージ
  utils.gd             — flatten / unflatten（ネスト辞書 ↔ フラット辞書変換）
  pmap.gd              — PMap（ユーザー向け不変辞書型 API）
thirdparty/pmap/              — サブモジュール: pmap の Python 原版（移植元）
```

## 初回セットアップ

```
git submodule update --init --recursive
```

`game/addons/` は **gitignore** されているため、以下のアドオンは各自 Godot AssetLib 等で `game/addons/` に配置し、プロジェクト設定で有効化する:
- `gut` — テストフレームワーク（設定は `game/.gutconfig.json`）
- `dialogue_manager` — 会話システム（autoload `DialogueManager`）
- `open_godot_mcp` — Open Godot MCP のエディタブリッジ（`open-godot-mcp` の uv キャッシュ内 `share/open_godot_mcp/addons/open_godot_mcp` からコピー）

## テストの実行

テストは **GUT** を使用し、`game/test/unit/` に配置されている。コンソールから実行:

```bash
/mnt/c/Godot/Godot_v4.6.2-stable_win64_console.exe --headless --path game \
  -s addons/gut/gut_cmdln.gd
```

Godot のパスは `.vscode/settings.json`（`gut-extension.godotOverridePath`）の設定と一致させること。`-gtest` オプションで特定のテストファイルを実行できる。

## 主な規約と注意点

- **GDScript のインデント**: タブ、スペース不可（`.vscode/settings.json`）
- **改行コード**: LF のみ（`.vscode/settings.json`）
- **Godot バージョン**: 4.6 ターゲット（`project.godot` の `config/features=PackedStringArray("4.6")`）
- **`.gitignore`** は `game/.godot` と `game/addons` を除外する
- **このリポジトリに CI ワークフローはない**

---
## GDScript ライブラリ移植（pmap）の規約と注意点

`game/src/pmap/` 配下は、Python の `persistent_map` を GDScript に移植した HAMT ベースの不変辞書型ライブラリ。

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
