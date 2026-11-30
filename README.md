# G.I.T. — Grimoire of Interwoven Timelines

## プロジェクト概要

GitHub Game Off 2026 提出用、Godot（4.6想定）の1画面パズルプラットフォーマー。
テーマは SHIFT。git風のブランチ／マージが核の仕組み。
セーブデータを「コミット・ブランチ・マージ」で扱う。プレイヤーはクイックセーブ（コミット）、ブランチ作成・切り替え、ブランチのマージをゲーム内で行い、ポーズメニューでコミット履歴グラフを確認できる。


ポーズメニューのグラフで過去のコミットを選ぶと、現在のブランチの先頭がそのコミットへ戻る（`git reset --hard` 相当）。戻ったことで置き去りになったコミットは半透明でグラフに残り、選べば再びそこへ戻れる。置き去りのコミットは GC ボタンでまとめて削除できる。詳しい仕様は [docs/commit_graph.md](docs/commit_graph.md)。

コミットグラフは、変わるたびに `user://save.json` へ保存する（Web 版はブラウザの IndexedDB）。タイトル画面の Continue で、ruby（無ければ amethyst）の先頭のコミットから再開する。作業ツリーとカレントブランチは保存しない。形式の `version` が違うセーブは読まずに最初から始める。

セーブ状態のバージョン管理は **pmap**（`addons/pmap/`）で行う。Python の `persistent_map` を移植した HAMT ベースの不変辞書 + コミットグラフで、純 GDScript のためネイティブビルドは不要。

（経緯: 当初は libgit2 をラップした C++ GDExtension `MyGitClass` で実装していたが、pmap に置き換えて削除済み。）

## ライセンス / 素材

```text
© 2026 searchlie. All rights reserved.
This repository is public as required for Game Off 2026 submission.
No license is granted to reuse, modify, or redistribute the code or assets in this repository,
except for the third-party materials listed below, which remain under their own licenses.
```

| 素材 | 作者 | ライセンス |
|---|---|---|
| タイル・装飾（`assets/tilesets/terrain_32.png`, `decorations_32.png`）— Kings and Pigs | Pixel Frog | CC0 1.0 |
| フォント DotGothic16 | Fontworks | SIL OFL 1.1（`assets/fonts/OFL_dot_gothic_16.txt`） |
| フォント Righteous | Astigmatic | SIL OFL 1.1（`assets/fonts/OFL_righteous.txt`） |
| フォント alagard | Hewett Tsoi | フリー（作者表記が条件） |
| タイトルロゴの字形の元 — Super Bubble（フォントファイルは同梱しない） | fsuarez913 | フリー（商用可） |
| 効果音 `shutter.wav` / `buzzer.wav` / `rewind.wav`（freesound） | Heigh-hoo / Jacco18 / LuKaiX | CC0 1.0 |
| Dialogue Manager（`addons/dialogue_manager/`） | Nathan Hoad | MIT（同梱の `LICENSE`） |

台帳（出どころと確認日）は [docs/commercial-license-note.md](docs/commercial-license-note.md)。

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
| もう一方のブランチを削除 | Delete 長押し（1秒） |
| ポーズメニュー（コミット履歴グラフ） | Esc / P（Web 版は P 推奨） |
| 水晶玉と話す（近くで） | ↑ |

ポーズメニュー（コミット履歴グラフ）内の操作：

| 操作 | キー・マウス |
|---|---|
| ノード（コミット）間の移動 | 矢印キー |
| 選んだコミットに戻る | Enter（確認ダイアログで OK） |
| スクロール | マウスドラッグ（自由）／ホイール（横） |
| 置き去りのコミットを削除 | GC ボタン（確認ダイアログで OK） |

- Enter は通常プレイ中は「マージ」、ポーズ中は「決定」になる。
- Web 版のフルスクリーン中に Esc を押すと、ブラウザの仕様でフルスクリーンも解除される（ページ側からは止められない）。Web 版ではポーズに P を使う。

グラフの見方（横向き、時間は左 → 右、矢印は過去 → 未来）:

| 表示 | 意味 |
|---|---|
| 紫 | `amethyst`（ブランチが1本のとき）が指す（先頭の）コミット |
| 赤 | `ruby` が指す（先頭の）コミット |
| 青 | `sapphire` が指す（先頭の）コミット |
| 左が赤・右が青 | 両方のブランチが指すコミット |
| 白 | それ以外の、ブランチから到達できるコミット |
| 半透明のグレー | どのブランチからも到達できない（置き去りの）コミット |
| 点滅 | 現在のブランチの先頭 |

- コンフリクト状態でマージ（Enter）を押すとブザー音が鳴り、`git merge` の詠唱が崩れ、赤字で `CONFLICT (content): Merge conflict in <キー>`（食い違ったキーを 1 行ずつ全部）と表示される。マージは実行されない。魔力の線は、マージが成功するときだけ出る。
- ゴースト表示は、別ブランチの自分の位置を示す。

### リモートリポジトリ

リポジトリは2つあり、リモート `origin` 1つにまとめている。

| リポジトリ | 役割 |
|---|---|
| `searchlie/grimoire` | GitHub Game Off 2026 の提出用（公開リポジトリ）。Issue もこちらで管理する |
| `searchlie/git-game` | 開発用の本拠地。Game Off 後も更新を続ける |

- `origin` は fetch / pull を grimoire から行い、`git push` で grimoire と git-game の両方へ push する（pushurl を2つ設定）。
- 設定方法（clone し直したときなど）:
  ```bash
  git remote set-url origin git@github.com:searchlie/grimoire.git
  git remote set-url --add --push origin git@github.com:searchlie/grimoire.git
  git remote set-url --add --push origin git@github.com:searchlie/git-game.git
  ```
- 片方だけ push が拒否されたら、2つのリポジトリの中身がずれている。揃えてから push し直す。
- Game Off の締め切り（2026-12-02 06:37 JST）後は grimoire を更新しない。`origin` を git-game だけに戻す:
  ```bash
  git config --unset-all remote.origin.pushurl
  git remote set-url origin git@github.com:searchlie/git-game.git
  ```


### Web 版のデプロイ（itch.io）

`.github/workflows/web_export.yml` が Web 書き出しと itch へのデプロイを行う。

| きっかけ | すること |
|---|---|
| main への push | 書き出しだけ（クリーンな clone で書き出せるかの確認）。itch には上げない |
| `v*` タグの push | 書き出して `searchlie/grimoire:html5` へ butler で push（バージョン名はタグ名） |
| 手動実行 | 同上（バージョン名はコミットの短いハッシュ） |

- 手動で上げる: `gh workflow run web-export -R searchlie/grimoire`
- タグで上げる: `git tag v0.1.x && git push origin main v0.1.x`（main とタグを一緒に送る。`git push origin v0.1.x` だけだと itch には上がるが、リモートの main は進まない）
- itch の API キーは grimoire の Secret `BUTLER_API_KEY`。登録し直すときは `gh secret set BUTLER_API_KEY -R searchlie/grimoire`。
- デプロイは grimoire だけで走る（同じコミットが git-game にも入るので、二重デプロイを防ぐ）。Game Off の締め切り後は、ワークフローの `DEPLOY_REPO` と `ITCH_TARGET` を見直す。
- itch ページの埋め込みサイズは、横 640・縦 352 の倍数にすると帯が出ない（例: 1280×704）。少しでも足りないと倍率が 1 段下がる。

### ブランチ運用

- 作業は main から作業ブランチを切って行う。
- 終わったら PR は作らず、ローカルで main にマージしてから push する。
- Issue の完了条件の一部を実装したら、push 後にその Issue（grimoire 側）のチェックボックスにチェックを入れる（`gh issue edit <番号> -R searchlie/grimoire --body-file <file>`）。

### その他の約束

- レンダラーは Compatibility（Web書き出しの必須条件）。
- `export_presets.cfg` は commit する（書き出し設定の再現用）。`.godot/` と書き出し成果物は commit しない。
- 画像（スプライト・タイル等）の作成・編集は Aseprite で行う（AI も Aseprite MCP 経由で編集し、Python などで PNG を直接書き換えない）。元ファイル `.aseprite` を `assets/sprites/` に置き、そこから PNG を書き出して使う（例: `crystal_ball`, `lever_door`）。

### フォント

- 文字はすべて **DotGothic16**（`assets/fonts/dot_gothic_16_regular.ttf`）の **16px** で表示する。16px のマスに合わせて作られたフォントなので、12px や 14px にすると線が崩れる。
- プロジェクト設定 `gui/theme/custom_font` にこのフォントを入れてあるので、フォントを指定しない Label や Dialogue Manager の吹き出しも DotGothic16 になる。Dialogue Manager の `small_example_balloon.tscn` はフォントを指定していないので、この設定がないと Godot 標準のフォントで表示される。
- 読み込み設定は **アンチエイリアスなし（`antialiasing=0`）、ヒンティングは Light のまま**。
- **ヒンティングを切らない（`HINTING_NONE` にしない）。** 線が太って、「魔」「術」「書」のような画数の多い字が潰れる。
- 描き方の設定を変えるときは、`sandbox/opening_layout/font_test.tscn` で設定ごとの見た目を並べて比べる。

### 日英の翻訳

- 原文は日本語。日本語のテキストをそのまま翻訳キーにして、英語を `i18n/en.po` に並べる（Godot 標準の翻訳機能）。
- Dialogue Manager のセリフとキャラ名は `msgctxt "dialogue"` を付ける。コードの文字列は `tr("原文")`（Label の text は自動で訳される）。
- **原文を変えたら `en.po` の msgid も同じに直す。** 一字（句読点・`...` の数・BBCode）でも違うと、英語でも日本語のまま出る。
- 言語は autoload `Lang`（`i18n/lang.gd`）が管理する。初期言語は OS（Web はブラウザ）が日本語なら日本語、それ以外は英語。切り替えると `user://settings.cfg` に保存する。切り替えはタイトル画面とポーズメニュー。
- 固有名詞：エヴェレッタ = Everetta、デスカルテス = Deathcartes、学院長 = Headmaster、鏡の指輪 = Mirror Ring。
- 用語：分岐点 = branch point（fork とは訳さない。fork はリポジトリの複製を連想させるため）。

### 効果音の作り方

- 自作の効果音は `tools/gen_sfx.py`（標準ライブラリのみ）で合成し、`assets/sfx/` に `.wav` で書き出す。1 音 = 1 関数。調整は定数を変えて `python tools/gen_sfx.py` を再実行する（乱数は固定シードなので、他の音は変わらない）。
- AI は音を聞けない。作ったら人が聞いて、言葉で返す → 直す、を繰り返して詰める。
- 音作りで分かったこと:
  - **重い物が落ちる・ぶつかる音は、音程のないノイズを主役にする。** 低いサイン波の音程を下げていく作りはバスドラム・太鼓に聞こえる（柱の `thud` で起きた）。音程のある低音はごく短い下支えにとどめ、こもったノイズの衝撃＋地響き＋細かい粒（石くず）で「物」っぽくする。
  - **低すぎる音は小さく聞こえる。** 小さいスピーカーでは 100Hz 以下がほとんど鳴らない。音量を上げるより、倍音を足す・軽く歪ませる（`tanh`）・中低域の成分を入れるほうが効く。
  - **余韻は短めに。** 長い余韻はゲーム中だと間延びする（`thud` は 1.8 秒 → 1.0 秒にした）。終わりはフェードで 0 に寄せ、ぷつっと切らない。
  - **音は「見た目の瞬間」に合わせる。** 動きの始まりではなく、当たった瞬間などに鳴らす（柱は Tween の最後で `tween_callback` で鳴らす）。演出に合わせる音は、長さも演出と揃える（`twist` は遷移演出と同じ 0.9 秒）。
  - **足し算しすぎない。** 魔法っぽさを狙ってチャイム・きらめき・風を重ねたが、最終的には渦の音だけが残った。まずは芯の音 1 つで作り、足すのは必要が見えてから。

## Issue運用方針

- Issue はボード／マイルストーン用の索引カード。本文を直接編集して常に最新に保つ。Issue にはコメントを書かない（コメントは溜まって読む人の文脈を食い、本文と矛盾しうる）。
- 本文の形式：仕様/やること、完了条件、現状、更新履歴（日付＋1行）。
- 報告や質問は phew 経由でやり取りし、マネージャー（Muse）が本文へ折り込む。実装者が GitHub から自律的に動くことは想定していない（自律的な目標システムは使っていない）。
- 仕様の正本は `docs/` であり、Issue の本文ではない。

## アーキテクチャ

```
project.godot               — Godot 4.6 プロジェクト（リポジトリルート = プロジェクトルート）
main/main.tscn              — メインシーン（level / pause_menu を含む）
main/main.gd                — 入力処理。Store を保持し、save / load / switch_branch / merge / reset_to（グラフから過去に戻る）を実行
ui/pause_menu/pause_menu.gd — ポーズメニュー。開くと CommitGraph.refresh() を呼び、グラフのシグナルを main へ中継
ui/graph/commit_graph.gd    — コミット履歴グラフ（自作 Control）。描画・選択・スクロールのみで Store は操作しない
ui/graph/commit_graph_layout.gd — 純粋関数：コミット群 → 各コミットの（列、レーン）
ui/graph/commit_graph_classify.gd — 純粋関数：コミットの色分類（ruby の先頭 / sapphire の先頭 / 両方の先頭 / 到達可能 / 置き去り）
docs/commit_graph.md        — コミットグラフの仕様書
sandbox/commit_graph_preview.tscn — グラフ見た目確認用シーン（サンプル履歴を表示）
dev/mcp_loader.gd           — 開発用：Open Godot MCP のランタイムを、エディタ起動時かつアドオンがあるときだけ読み込む
dialogues/                  — Dialogue Manager アドオン用の会話データ
test/unit/                  — GUT テスト（test_hamt / test_pmap / test_store / test_merge / test_commit_graph_layout / test_commit_graph_classify）
i18n/                       — 日英の翻訳（lang.gd = autoload Lang、en.po = 英語訳）
addons/pmap/                — GDScript 移植：HAMT ベース不変辞書型ライブラリ（pmap）
  result.gd                 — PMapResult（成否コンテナ）
  hamt.gd                   — HAMT（Hash Array Mapped Trie）
  commit.gd                 — Commit（コミットノード）
  store.gd                  — Store（コミットグラフ・ブランチ・GC・永続化。checkout_commit で任意のコミットを読み込み）
  merge.gd                  — LCA 探索 / 3-way マージ
  utils.gd                  — flatten / unflatten（ネスト辞書 ↔ フラット辞書変換）
  pmap.gd                   — PMap（ユーザー向け不変辞書型 API）
```

## 初回セットアップ

`addons/` は **gitignore** されている。例外として追跡しているのは、自作の `addons/pmap/` と、実行時に必要な `addons/dialogue_manager/`（3.10.1 を同梱、autoload `DialogueManager`）の2つ。そのため、clone してすぐにゲームを起動できる。

テストを実行する場合だけ、**gut** を手動で導入する（同梱していない）:

1. GUT の GitHub リリース [v9.6.0](https://github.com/bitwes/Gut/releases/tag/v9.6.0) の zip をダウンロードする（バージョンは 9.6.0 に固定）。
2. zip 内の `addons/gut/` を、このプロジェクトの `addons/gut/` に配置する。
3. **配置してから** プロジェクトを開く。gut はプロジェクト設定で有効化済みなので、追加の操作は不要（配置前に開くと「プラグインが見つからない」エラーが出るが、ゲームの起動には影響しない）。テストの設定は `.gutconfig.json`。

開発者向け（任意）: `open_godot_mcp` は Open Godot MCP のエディタブリッジ（`open-godot-mcp` の uv キャッシュ内 `share/open_godot_mcp/addons/open_godot_mcp` からコピー）。ランタイム（`McpRuntimeAutoload`）は `project.godot` に直接書かず、autoload `McpLoader`（`dev/mcp_loader.gd`）が「エディタから起動し、かつ `addons/open_godot_mcp/` があるとき」だけ読み込む。clean clone や書き出したゲームでは何もしない（書き出しは `export_presets.cfg` の `exclude_filter` でアドオンごと除く）。
  - **エディタ設定 `open_godot_mcp/runtime/auto_inject` を `false` にしておく。** `true` のままだと、プラグインがエディタ起動時に `project.godot` へ `McpRuntimeAutoload` を書き戻す。
  - 有効プラグインの行（`enabled=`）はエディタでしか読まれないので残している。アドオンが無い環境では、エディタを開いたときに「プラグインが見つからない」と出るだけ（gut と同じ）。

## テストの実行

テストは **GUT** を使用し、`test/unit/` に配置されている。

- ディレクトリ名は `tests/` ではなく `test/`。GUT のドキュメントやサンプルが `res://test/unit` / `res://test/integration` を使うので、それに合わせている（Python などの `tests/` に揃えて改名しない）。

コンソールから実行:

```bash
# WSL
/mnt/c/Godot/Godot_v4.6.2-stable_win64_console.exe --headless --path . \
  -s addons/gut/gut_cmdln.gd
# Git Bash
/c/Godot/Godot_v4.6.2-stable_win64_console.exe --headless --path . \
  -s addons/gut/gut_cmdln.gd
```

グラフの見た目だけを確認したいときは `sandbox/commit_graph_preview.tscn` を実行する。`--shot=<path>` を付けると画像を保存して終了する:

```bash
/c/Godot/Godot_v4.6.2-stable_win64_console.exe res://sandbox/commit_graph_preview.tscn -- --shot=graph.png
```

Godot のパスは `.vscode/settings.json`（`gut-extension.godotOverridePath`）の設定と一致させること。

**全テストは時間がかかるので、作業の途中では回さない。** 直したところに関係するテストだけを回し、全テストは最後に 1 回だけ回す。

- `-gtest` は「このファイル**も**回す」という追加の指定で、絞り込みではない（GUT は `.gutconfig.json` の `dirs` と `-gtest` の両方を実行対象に足す）。`dirs` には `res://test/` が入っているので、`-gtest` を付けても全テストが走る。`dirs` は全テストや VS Code の GUT 拡張で使うので消さない。1 ファイルだけ回すときは、絞り込みの `-gselect` を使う（下の例は `-gconfig=` で設定ファイルを外し、ディレクトリも指定している）:
  ```bash
  /c/Godot/Godot_v4.6.2-stable_win64_console.exe --headless --path . -s addons/gut/gut_cmdln.gd     -gconfig= -gdir=res://test/integration -gselect=test_in_wall
  ```
- 全テストの結果から失敗を探すときも、全テストを回し直さない。最後に回したときの出力をファイルに保存しておき、そこから探す。

### e2eテスト方針（LLMとGUTの役割分担）

検証は二層構造にする。日常の合否判定にLLMは介在させない。

#### GUTの役割（再生と判定）

- 解法スクリプト（入力列+assert）を再生する実行基盤。GutInputSenderで実際の入力イベントを送り、フレーム基準で決定的に再現する。
- 解法スクリプトはデータ（ステップ列）として持ち、レベル追加はデータ追加で対応する。ステップ例：`{hold: "move_right", frames: 30}`、`{press: "commit"}`、`{assert_tile: [13, 5]}`。
- assertはピクセル座標ではなく状態で行う：タイル座標、鍵の所持、現在のブランチとコミットの有無、コンフリクトの有無、クリアフラグ。
- 待ちはフレーム数または条件（接地するまで等）で書き、実時間のミリ秒指定はしない。
- 入力は `Input.parse_input_event` 経由で送ること。`Input.action_press` 単体では `_input()` に届かない。
- 全レベル分＋詰みチェック（事故手順→resetで復旧→解法が通る）をヘッドレスで一括実行し、失敗時はレベルとステップ位置を報告する。

#### Open Godot MCP でのプレイテストの注意

LLM がエディタ経由でゲームを操作するときのコツ:
- 起動は `godot_game play {"scene": "res://main/main.tscn"}` のようにシーンを明示する。**省略すると前回起動したシーンがもう一度起動する**。部屋を単体で起動するとカメラが無く、部屋の隅しか写らない（エディタの不調と見間違えやすい）。迷ったら `godot_exec` で `get_tree().current_scene.name` を確かめる。
- 特定の部屋を見たいときは、`main/main.tscn` の `start_room` と `start_entrance` を一時的に書き換えて main を起動する（見終わったら戻す）。
- `godot_input key` は「押す」だけを送る。ボタンは離した時点で反応するので、`{"key": "Enter", "pressed": false}` で「離す」も送る。
- `sequence` でまとめて送ったキーは届かないことがある。1回ずつ `key` を送る。
- `mouse_button` の座標はウィンドウ座標。640×352 を3倍に拡大し上に12pxの帯があるため、（x×3, y×3+12）に変換する。
- 確認ダイアログ（埋め込みウィンドウ）はスクリーンショットに写らない。`godot_exec` で `visible` を読んで確かめる。

#### LLMの役割（探索と保守）

- 新規・変更されたレベルの探索プレイで解法を見つけ、解法スクリプトの初版を作成する。
- テスト失敗時の切り分け：ゲームのバグか、意図した変更によるスクリプトの陳腐化かを判断し、必要ならスクリプトを更新する。
- 詰み手順など、新しい検証シナリオの追加。
- 日常の回帰テスト実行と合否判定には関与しない（GUTのみで完結させる）。

#### 部屋の手順は 1 か所に書く（解法スクリプトを書くとき）

- 部屋の解き方は `test/integration/room_steps.gd` にだけ書く。各部屋の `test_aXX_solution.gd` と、a_04 から部屋を回る通しのテスト（`test_a04_solution.gd`）は、どちらもそこの関数を呼ぶ。
- 同じ手順を 2 か所に書かない。片方だけ直すと、もう片方が古いまま失敗する（a_08 の手順を変えたときに起きた）。
- `test_aXX_solution.gd` には、地形の説明・座標の根拠・別解（通しのテストで使わない手順）を書く。

#### 床の種類を先に見極める（解法スクリプトを書くとき）

- 手順を考える前に、部屋の床・足場が**一方通行（下からすり抜けられる）か固体か**を確かめる。見た目が同じ足場でも、DecorationLayer（`levels/room.tscn` の TileSet）の atlas 2:1〜5:1 は `one_way = true`、2:2〜5:2 は固体（下から跳ぶと頭をぶつける）。部屋の `.tscn` の `tile_map_data` から atlas 座標を読み、TerrainLayer は `resources/tilesets/tileset_32.tres` の当たり判定と照らし合わせる。
- 固体の足場には真下から跳び上がれない。足場の真下を避けて跳び、足場の上面より高くなってから横へ寄る（例：`test/integration/room_steps.gd` の `hop`）。

#### 踏み切れる限界の計算（解法スクリプトを書くとき）

- 「届かない」「コヨーテタイムを使わないと無理」と結論する前に、**当たり判定を前提に**踏み切れる限界を計算する。プレイヤーの当たり判定は幅 13px（半幅 6.5px）。足元の床（タイルや壊れる床の当たり判定）に少しでも掛かっていれば立っていられるので、床の上で踏み切れる限界は「床の端 ± 6.5px」になる（例：右端が x=512 の床なら、左向きに跳ぶ限界は中心 x=505.5）。床の見た目の端や、タイルの中心で計算しない。
- 歩くと 1 フレームに約 4.67px 進む。踏み切る位置は 1px 単位で詰め、届くかどうかは実測で確かめる（`player.is_on_floor()` と位置を、踏み切ったフレームで記録する）。
- コヨーテタイムを使う手順を書くのは、床の上から届かないことを実測で確かめたときだけにする。その場合は実測値をコメントに残す。

#### 解法マップの作り方

部屋ごとに、解法の経路をスクリーンショットに描き込んだ図を `docs/solutions/<部屋>.png` に置く（例：`docs/solutions/a_09.png`）。解法スクリプトの手順を人が一目で追えるようにするため。

1. **部屋のスクリーンショットを撮る。** Open Godot MCP で `main/main.tscn` を起動し、`godot_exec` で `get_tree().current_scene.enter_room("res://levels/rooms/a/a_09.tscn", &"left")` と `current_scene.player.visible = false`（プレイヤーを消す）を実行してから、`godot_screenshot game` で撮る。640×352 の画面がそのまま部屋の座標になる。`docs/solutions/<部屋>_room.png` として保存する。
2. **点と線を JSON に書く。** `docs/solutions/<部屋>.json` に、解法スクリプトを実行したときの座標（`_trace` の出力）を使って書く。書き方は `docs/solutions/a_09.json` を手本にする。
   - `elements` の `line`：`pts` の点を順に結ぶ矢印。`kind` は `walk`（歩く・跳ぶ・落ちる、実線）、`merge`（マージ。2 本の先頭から結果へ、破線）、`reset`（グラフで reset、点線）。
   - `elements` の `point`：`at` の位置に点、`label` があれば文字。`offset` で文字の位置をずらし、`anchor`（`start` / `middle` / `end`）で揃え方を変える。
   - `stage`：色分けに使う段階の番号。0 はスタートからの移動や準備（白）。1 以降は何回目のマージのための動きか。
   - `steps`：図の下に並べる説明。`[段階, 見出し, 説明]` の配列。
   - 複数の部屋にまたがる解法は、`room_png` の代わりに `rooms`（`[{png, at, label}]`、`at` は図の中で部屋の左上を置く位置）に部屋を並べ、各要素の `room`（`rooms` の番号）でどの部屋の座標かを指定する。手本は `docs/solutions/a_11.json`（最終レベル）。
3. **書き出す。** `python tools/solution_map.py docs/solutions/<部屋>.json` で、同じ名前の `.html` と `.png` ができる（PNG は Chrome のヘッドレスモードで撮る）。
4. **PNG を見て直す。** ラベルどうしや線との重なり、文字の切れがないか確かめ、`offset` を調整して 3 に戻る。

## 主な規約と注意点

- **GDScript のインデント**：タブ、スペース不可（`.vscode/settings.json`）
- **改行コード**：LF のみ（`.vscode/settings.json`）
- **Godot バージョン**：4.6 ターゲット（`project.godot` の `config/features=PackedStringArray("4.6")`）
- **`.gitignore`** は `.godot/` と `addons/*` を除外する（例外として `!addons/pmap/` と `!addons/dialogue_manager/` を追跡対象）
- **このリポジトリに CI ワークフローはない**

---
## GDScript ライブラリ移植（pmap）の規約と注意点

`addons/pmap/` 配下は、Python の `persistent_map` を GDScript に移植した HAMT ベースの不変辞書型ライブラリ。

### エラー表現
- GDScript に `raise` がないため、操作の成否は **結果オブジェクト方式**（`PMapResult`：`ok` / `value` / `error` / `details`）で返す

### クラス設計
- **内部クラスは別ファイルに分離する**。`extends RefCounted` 付き inner class は `preload` 経由で `.new()` が使えない場合がある（`Commit` → `commit.gd`）
- 他スクリプトから型参照されるクラスには **class_name を付ける**（`PMap`、`Store`）。`Array[PMap]` や関数シグネチャで必須

### Typed Array
- GDScript の `Array[int]` は実行時に厳格にチェックされる。**公開 API の引数は `Array` とし、内部で `Array[int]` にキャスト** する

### センチネル値
- Python の `is` に相当する同一インスタンス比較がないため、センチネル値（`_DELETED`）を使う場合は **型チェックを含む専用比較関数** を用意する。異なる型を `==` / `!=` で比較するとランタイムエラー

### 循環参照
- `preload` で相互参照するとコンパイルエラー。**`load()` で遅延ロード** するか、インターフェースを分離する

### 永続化
- `JSON.parse_string()` は整数を **`float` に変換** する。JSON ラウンドトリップ後の値を扱う場合は型を考慮する
