# フォント

画面に出る文字のフォントの現状と、差し替え方のメモ。

## 現在の割り当て

| フォント | ファイル | 使っている場所 | 収録文字 |
|---|---|---|---|
| DotGothic16 | `assets/fonts/dot_gothic_16_regular.ttf` | プロジェクト既定（`project.godot` の `gui/theme/custom_font`）。下の表にない文字は全部これ | 日本語・英数字・記号 |
| Righteous | `assets/fonts/Righteous.ttf` | タイトル画面のサブタイトル、メニュー Start / Credits / Quit | 英数字・欧文記号のみ（日本語なし） |
| alagard | `assets/fonts/alagard.ttf` | 呪文の詠唱（`ui/spell/spell.gd` の `FONT`）、エンディングの「fin.」 | ASCII ＋ `¢£¥€` の100字のみ |

### DotGothic16（既定）のまま表示している主な英語

- コミットグラフ（ポーズ画面）：ブランチ名 ruby / sapphire / amethyst、「GC」ボタン、詳細行 `#12 メッセージ`、「◯◯ を削除」（`ui/graph/commit_graph.gd`）
- 変数テーブルのキー名と値（`ui/graph/var_table.gd`）
- ヒント「Pキー：ポーズ → …」（`main/main.gd`）

日本語が混ざる表示は、日本語のない Righteous / alagard にしないこと。和文がフォールバックで別の書体になり、ちぐはぐになる。

## タイトル画面（Righteous）

- `ui/title/title_screen.tscn` で、Subtitle・Menu/Start・Menu/Quit の3つのラベルに `theme_override_fonts/font = ExtResource("6_righteous")` を付けている。
- サイズは各ラベルの `theme_override_font_sizes/font_size`（現在は 8）。Righteous は字幅が広く、16 ではサブタイトルが画面右にはみ出した。
- 選択中の項目は色だけで示す（`title_screen.gd` の `COLOR_SELECTED` / `COLOR_NORMAL`）。以前あった ▶ カーソルと字下げは廃止した。字幅が変わって項目が左右に動いて見えたため。

## 呪文（alagard）

- `ui/spell/spell.gd`
  - `FONT`：詠唱の文字のフォント。文字ごとの位置も `FONT.get_string_size` で計算しているので、差し替えはこの定数1か所で済む。
  - `RUNES`：詠唱の途中で文字がランダムに化けるときに使う記号。**`FONT` に入っている文字だけを使うこと**（入っていない文字は既定フォントで出てしまう）。
    - 現在：`"#$%&*+@?~¢£¥€"`。線が太くて字面の詰まった記号を選び、`, . ' :` のような細い点状の記号は外している。

## 変更の仕方

### 新しいフォントを入れる

1. `.ttf` / `.otf` を `assets/fonts/` に置く。Godot エディタが `.import` を作る。
2. ライセンスを確認する（商用の扱いは `docs/commercial-license-note.md` も参照）。

### ラベルのフォントを替える

- エディタの場合：ラベルを選び、Theme Overrides → Fonts → Font にフォントを指定する。サイズは Font Sizes で指定する。
- スクリプトの場合：`label.add_theme_font_override("font", preload("res://assets/fonts/xxx.ttf"))`
- 変えたら、ゲームを起動してスクショで確認する。字幅で文字がはみ出すことがある。

### フォントに入っている文字を調べる

- 手軽な方法：ブラウザで fontdrop.info にフォントをドラッグするか、FontForge で開くと、収録文字を一覧で見られる。
- コマンドで調べる場合（Python の fonttools）：
  ```sh
  pip install fonttools
  python -c "from fontTools.ttLib import TTFont; cm=TTFont('assets/fonts/alagard.ttf').getBestCmap(); print(len(cm)); print(''.join(chr(c) for c in sorted(cm) if c>32))"
  ```
- Windows でフォントファイルをダブルクリックしても、サンプル文が出るだけで全部の文字は見られない。
