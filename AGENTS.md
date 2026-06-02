# AGENTS.md — git_extension

## プロジェクト概要

**libgit2** をラップした Godot 4.6 GDExtension（C++）。Git 操作を GDScript から利用可能にする。単一の `MyGitClass`（RefCounted）を登録する。`demo/` 配下のデモプロジェクトは Godot の「Save/Load」デモを改造したもので、セーブファイルのバージョン管理にこの拡張を使用している。併せて GUT によるテストハーネスとしても機能する。

## アーキテクチャ

```
src/register_types.*   — GDExtension エントリポイント (git_extension_init)
src/my_git_class.h     — MyGitClass 宣言
src/my_git_class.cpp   — _bind_methods + get_git_error
src/my_git_class_repo.cpp       — init_repository, get_repo_state
src/my_git_class_index.cpp      — add, restore
src/my_git_class_commit.cpp     — commit, add_and_commit
src/my_git_class_branch.cpp     — switch_branch, merge
src/my_git_class_config.cpp     — set_config
godot-cpp/             — サブモジュール: C++ バインディング (master/v10.x)
thirdparty/libgit2/    — サブモジュール: libgit2 C ライブラリ
demo/                  — Godot 4.6 プロジェクト (テストアプリ + GUT テスト)
demo/src/pmap/         — GDScript 移植: HAMT ベース不変辞書型ライブラリ (pmap)
  result.gd            — PMapResult（成否コンテナ）
  hamt.gd              — HAMT（Hash Array Mapped Trie）
  commit.gd            — Commit（コミットノード）
  store.gd             — Store（コミットグラフ・ブランチ・GC・永続化）
  merge.gd             — LCA 探索 / 3-way マージ
  utils.gd             — flatten / unflatten（ネスト辞書 ↔ フラット辞書変換）
  pmap.gd              — PMap（ユーザー向け不変辞書型 API）
```

## 初回セットアップ

```
git submodule update --init --recursive
```

### GUT テストフレームワーク

`demo/addons/` ディレクトリは **gitignore** されている — `.gdextension` ファイルのみが追跡対象。GUT は Godot AssetLib または手動で demo プロジェクトにインストールする。GUT が配置されれば `.gdextension` と `.gutconfig.json` は既に所定の位置にある。

## ビルド
- 注意！既にGDExtensionはビルド済みである(`demo/adons/git_extension`)。ビルドには時間がかかるため、`src`ディレクトリ内のソースコードを書き換えない限り、再ビルドは不要である。

### 1. libgit2 のビルド（静的ライブラリ、初回のみ）

WSL から、付属の CMake ツールチェーンを使用して Windows 向けにクロスコンパイル:

```bash
cmake -B thirdparty/libgit2/build-windows -S thirdparty/libgit2 \
  -DCMAKE_TOOLCHAIN_FILE=mingw-w64-x86_64.cmake \
  -DBUILD_SHARED_LIBS=OFF -DBUILD_CLI=OFF
cmake --build thirdparty/libgit2/build-windows
```

SConstruct はヘッダと静的ライブラリ (`git2`) のパスとして `thirdparty/libgit2/build-windows` をハードコードしている。

### 2. GDExtension のビルド

```bash
scons platform=windows target=template_debug
# または: target=template_release
```

SCons は `demo/addons/git_extension/bin/libgit_extension.dll` を出力する（MinGW クロスコンパイルのプレフィックスは `lib`）。

**重要な命名の不一致:** `.gdextension` ファイルはターゲットごとに **異なるファイル名** を期待している:
- `libgit_extension_debug.dll`
- `libgit_extension_release.dll`

SCons はターゲットに関わらず同じベース名で出力する。ビルド後に手動でリネームし、`.gdextension` のエントリに合わせること。

他のプラットフォームについては、`demo/addons/git_extension/git_extension.gdextension` のライブラリパスを参照し、適宜リネームすること（`.gdextension` ファイルがランタイムのライブラリ解決における信頼できる情報源である）。

## テストの実行

テストは **GUT** を使用し、`demo/test/unit/` に配置されている。コンソールから実行:

```bash
/mnt/c/Godot/Godot_v4.6.2-stable_win64_console.exe --headless --path demo \
  -s addons/gut/gut_cmdln.gd
```

Godot のパスは `.vscode/settings.json`（`gut-extension.godotOverridePath`）の設定と一致させること。Godot のインストール先が異なる場合は適宜調整する。

 `-gtest` オプションで特定のテストファイルを実行できる。

GUT の設定は `demo/.gutconfig.json` にある。

## 主な規約と注意点

- **GDScript のインデント**: タブ、スペース不可（`.vscode/settings.json:23`）
- **改行コード**: LF のみ（`.vscode/settings.json:17`）
- **Godot バージョン**: 4.6 ターゲット（`.gdextension` の `compatibility_minimum = "4.6"`、`project.godot` の `config/features=PackedStringArray("4.6")`）
- **すべてのメソッドが `git_libgit2_init()` / `git_libgit2_shutdown()` を個別に呼び出す** — これらはグローバルに参照カウントされない。各メソッドが自身のライフサイクルを管理する
- **`MyGitClass`** のメソッドは Godot の Error コードではなく `String`（"success" またはエラーメッセージ）を返す
- **`add(…, p_update=true)`** は `p_file_path` パラメータを完全に無視し、`git_index_update_all` を呼び出す（`git add --update` と同様）
- **`.gitignore`** は `demo/addons` 全体を除外する（GUT も含む）。サブディレクトリのファイルでも、ignore ルールが追加される前にコミットされていれば追跡可能 — `.gdextension` とその `.uid` は例外
- **Windows クロスコンパイル** が主な開発ワークフロー（WSL → MinGW）。SConscript のプラットフォーム条件と CMake ツールチェーンファイルにその設定が反映されている
- **このリポジトリに CI ワークフローはない**

---

## GDScript ライブラリ移植（pmap）の規約と注意点

`demo/src/pmap/` 配下は、Python の `persistent_map` を GDScript に移植した HAMT ベースの不変辞書型ライブラリ。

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
