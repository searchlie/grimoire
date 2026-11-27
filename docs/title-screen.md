# タイトル画面の制作手順

タイトル画面（`ui/title/title_screen.tscn`）の一枚絵・ロゴ・演出・BGM の作り方の記録。タイトル名の決め方は [title.md](title.md)、スチル全般の手順は [stills-workflow.md](stills-workflow.md)、BGM は [bgm-workflow.md](bgm-workflow.md) を参照。

## 構成

画面は 640×352。絵はドット絵を 2 倍で表示する。

| レイヤー | ファイル | 実寸 | 表示位置 |
|---|---|---|---|
| 背景 | `assets/title/title_bg.png` | 320×176（32色） | 全面 |
| エヴェレッタ | `assets/title/title_chara.png` | 170×164（透過） | (310,24)〜(650,352) |
| ロゴ | `assets/title/title_logo.png` | 147×49 | (12,12)〜(306,110) |
| サブタイトル | Label（DotGothic16、16px） | — | (24,116) |
| メニュー | VBoxContainer（Start / Quit） | — | (100,236)。背景の黒い木の幹の上 |

- 左上にタイトル、左下（木の幹）にメニュー、右半分にエヴェレッタと魔導書。
- 元画像・作業ファイルは `assets/title/src/` にある（生成画像、`.aseprite`、プロンプト、ロゴの字形元画像）。

## キャラ絵（エヴェレッタ）

腰から上のエヴェレッタが、背表紙をこちらに向けた開いた魔導書を持ち、本から赤と青の光の筋が飛び出す。ジト目（眠そうな半目）。

1. ComfyUI の Z-Image Turbo ＋ pixel LoRA（0.7）で生成する。テンプレートは `tools/stills/zimage_pixel_640x352.json`。
2. プロンプト 9 案 → 良い案をシード 9 通り、の順で詰めた。採用はシード 401（深緑背景版）。
3. PixelSnapper（`pixel_size` 7.0）で 1024×1024 を約 170×164 ドットに落とす。
4. Aseprite で仕上げる:
   - 背景の緑 2 色（#153a2d / #236147）を消して透過にする。
   - リボンを範囲を限って色替え（#ab3c29→#d42a3c、#ee6f65→#ff6b74）。顔まわりの髪の影は戻す。
   - 口を足す（#ab3c29、x85〜87・y96 の 3px）。

### プロンプトで分かったこと

- 否定文は書かない（書いた要素が出やすくなる）。
- "sleepy" / "drowsy" は目を完全に閉じさせる。ジト目は "heavy upper eyelids covering the top half of her irises" で安定した。
- "in front of her chest" で本を持たせると腕が 4 本になった。
- 上半身だけにするには、全身を連想させる語を削る。
- 背景色を足すと、同じシードでも絵全体が変わる。背景色を決めるならシードを振り直す。
- 青い光があるので背景は青空に向かない。補色寄りの深緑にした。

## 背景

コミットグラフを木（tree）に見立て、深緑の背景の左側に大きな暗い木のシルエットを置く。

1. 木の配置違いのバリエーションを生成し、`bg4_l2_s077`（左に大木）を採用。プロンプトは `assets/title/src/title_bg_prompts.json`。
2. 640×352 の生成画像を 320×176 に縮小し、`tools/stills/quantize_keep_colors.py` で 32 色に減色する。
   - このスクリプトは numpy が要るので ComfyUI 同梱の python で動かす: `E:\ComfyUI_windows_portable\python_embeded\python.exe`

## ロゴ

- 「G.I.T.」を丸文字（バブル体）の 36px で作る。字形はフォント Super Bubble（fsuarez913、商用可）から取り、Aseprite で描き起こした（作り方は `assets/title/src/title_logo_notes.md`）。以前は pngtree の画像を使っていたが、ライセンスを確認できないため 2026-11-27 に差し替えた（[commercial-license-note.md](commercial-license-note.md)）。
- ピリオドはコミットの点にして、文字の下をコミットグラフの線（青）が通る。赤のブランチが分かれて合流する。
- 色: 文字 #f3c678、ハイライト #fbe8b0、影 #c2793b、輪郭 #1b0d30、青線 #4471dd、赤線 #d42a3c、点 #7eb4f5 / #ff6b74 / 白。
- 点の中心（ロゴの実寸座標）: (46,35)、(87,35)、(141,35)、赤 (93,44)。演出スクリプトの `COMMIT_DOTS` / `BRANCH_DOT` は画面座標（2 倍＋ロゴ位置）なので、ロゴを動かしたら一緒に直す。
- 最初の案は SF っぽいと言われ、丸文字に変えた。

## 演出（`ui/title/title_screen.gd`）

- 黒からのフェードイン（0.8 秒）→ ロゴの点が 1 つずつ光る。イントロ中は何かキーを押すと飛ばせる。
- 光った点は加算合成の円 3 重で、イントロ後はゆっくり脈打つ。
- エヴェレッタは 2px 刻みで上下にふわふわ浮く（振幅 2、周期 3.2 秒）。
- 蛍: CPUParticles2D、十字型 6×6 テクスチャ、加算合成。エヴェレッタの手前ではなく奥に置く。
- メニューのカーソル「▶」は点滅させない（出しっぱなし）。
- Start はオープニング（`ui/opening/opening.tscn`）へ移る。オープニングが終わると、オープニングが `main.tscn` を作り、`start_room = a_01`・入口 `start` を指定して始める（`main.tscn` 側の開始部屋が書き換えられていても a_01 から始まる）。詳しくは [opening-screen.md](opening-screen.md)。

## BGM

`assets/bgm/title.ogg`。`title_bgm_v1_s1_00001.flac`（シード 1）から作り、2.70 秒 → 78.31 秒でループ（クロスフェード 40ms）。詳細は [bgm-workflow.md](bgm-workflow.md)。

## 作業上の注意

- 新しい画像は Godot エディタが取り込むまで表示されない。MCP の `godot_project rescan` で取り込む。
- 確認は `godot_game play {"scene": "res://ui/title/title_screen.tscn"}` ＋スクリーンショットで行う。
