# BGM 生成メモ（ACE-Step 1.5）

作成：2026-11-19（ステージ用 BGM の試作から）

## 環境

- ComfyUI（`E:\ComfyUI_windows_portable\ComfyUI`、`127.0.0.1:8188`）
- テンプレート：「ACE-Step 1.5 Music Generation AIO」（`audio_ace_step_1_5_checkpoint`、ローカル実行・無料）
- モデル：`models/checkpoints/ace_step_1.5_turbo_aio.safetensors`（導入済み）
- GPU：RTX 3060 12GB。90 秒の曲 1 本で問題なく生成できた
- 出力：`output/audio/<filename_prefix>_00001.flac`

## 設定する項目（comfy-mcp の slot アドレス）

| 項目 | アドレス | 今回の値 |
|---|---|---|
| タグ | `94.tags` | 下記 |
| 歌詞 | `94.lyrics` | `[instrumental]`（インストのとき） |
| BPM | `94.bpm` | 80 |
| キー | `94.keyscale` | C major |
| 長さ | `94.duration` と `98.seconds`（両方そろえる） | 90 |
| シード | `94.seed` と `3.seed`（両方そろえる） | 1〜3 |
| 出力名 | `106.filename_prefix` | `audio/stage_bgm_v5_s1` など |

## 決定版：ステージ BGM（v5）

```
chiptune, PC-98, FM synthesis, YM2608, OPNA, FM bass, FM electric piano, SSG square, FM drums, 90s Japanese computer game, instrumental, seamless loop, puzzle game, slow, arpeggio, minimalist, repetitive, steady pulse, looping arpeggio, background music, consistent dynamics, low energy, unobtrusive, clean, soft, gentle
```

BPM 80 / C major / 90 秒 / `[instrumental]`。評価：「すごい良くなった」。

## 試行の経緯

| 版 | 変更 | 結果 |
|---|---|---|
| v1 | NES チップチューン＋`video game music`、雰囲気語（calm, thoughtful, mysterious）、100 BPM、A minor | 悪くないが音の種類がリッチすぎる |
| v2 | `video game music` を外す、80 BPM | 音数が減った、テンポも遅くなった |
| v3 | 雰囲気語を外し、反復・起伏なしのタグ（minimalist, repetitive, hypnotic, no build-up, no drop など）を追加 | 悲しすぎる、ノイズ・歪みが混ざる |
| v4 | C major に変更、`minor key`・`no build-up`・`no drop`・`hypnotic` を外し、`clean, soft, gentle` を追加 | ほぼ文句なし、何か足りない |
| v5 | NES 系のタグを PC-98 の FM 音源系に置き換え | すごく良くなった |

## わかったこと

- **`video game music` は音数を増やす。** 範囲が広すぎて、今どきの豪華な音色まで呼び込む。
- **雰囲気を表す言葉（calm, mysterious など）より、構造を表す言葉（minimalist, repetitive, steady pulse）のほうが、音を増やさずに曲調を変えられる。**
- **否定形のタグは逆効果になりうる。** `no drop`、`no build-up` は EDM の言葉に反応して歪んだ音を招いたと考えられる。外したら直った。
- **短調のタグとマイナーのキーが重なると暗くなりすぎる。** 集中向けなら長調（C major）で `soft, gentle` くらいがちょうどよかった。
- **テンポは BPM で指定し、タグの `mid-tempo` などと食い違わないようにする。**
- **PC-98 の FM 音源のタグ（FM bass, FM electric piano, SSG square など）は効く。** NES 系のタグ（NES, 8-bit, triangle bass, noise percussion）とは音がぶつかるので入れ替える。
- **比べ方：** シードを 1〜3 に固定し、1 回に変えるのはなるべく 1 か所にする。版ごとに出力名を `v<番号>_s<シード>` で分ける。

ゲームではシード 1（`stage_bgm_v5_s1_00001.flac`）を採用し、`assets/bgm/stage.ogg` にした。

## ループの作り方

- **生成した曲は最後まで鳴っているとは限らない。** v5_s1 は 80.47 秒で曲が終わり、90 秒までは無音だった（ファイルの破損ではない）。頭にも約 0.8 秒の無音がある。
- **拍の計算だけで切ると、つなぎ目が不自然になる。** 小節の頭で切っても、その前後の音が違えば違和感が出る。
- **曲の中の似た 2 点 A・B を探して B→A でつなぐ。** スペクトルの類似度で候補を探し、波形の相互相関でサンプル単位に合わせ、B の直前 20ms を A の直前の音へクロスフェードする。v5_s1 では A=5.45 秒、B=65.45 秒（ちょうど 20 小節）で、類似度 0.996、波形相関 0.983 だった。
- **イントロは残し、Godot の `loop_offset` で A へ戻す。** `stage.ogg` は曲の出だし（0.806 秒）から B までで、`.import` に `loop=true`、`loop_offset=4.643991` を設定している。
- **ループ長は 30 秒以上にした。** 曲の最後の 1 秒は使わない。

## 決定版：タイトル画面 BGM（title v1、シード 1）

```
chiptune, PC-98, FM synthesis, YM2608, OPNA, FM bass, FM electric piano, SSG square, FM drums, 90s Japanese computer game, instrumental, seamless loop, clean, title theme, memorable melody, fantasy, magical, whimsical, adventurous, hopeful, FM bell, FM brass, clock-like arpeggio
```

BPM 110 / D major / 90 秒 / `[instrumental]`。初回の 3 本（シード 1〜3）から、ゲームではシード 1（`title_bgm_v1_s1_00001.flac`）を採用し、`assets/bgm/title.ogg` にした（当初はシード 2 を候補にしていた）。

ループはステージ曲と同じ作り方。86.07 秒で曲が終わり、頭の無音はない。候補は 3 つで、どれもステージ曲ほど波形が重ならなかった（相関 0.50〜0.61）。

| A → B | ループの長さ | スペクトル類似度 | 波形相関 | 中身 |
|---|---|---|---|---|
| **2.70 → 78.31 秒（採用）** | 75.6 秒 | 0.833 | 0.50 | 曲のほぼ全部。終盤の盛り上がりから冒頭のテーマへ戻る |
| 20.45 → 55.01 秒 | 34.6 秒 | 0.890 | 0.61 | 60〜80 秒の盛り上がりが鳴らない |
| 10.75 → 45.31 秒 | 34.6 秒 | 0.895 | 0.55 | 同上 |

波形の重なりが弱いので、B の直前のクロスフェードはステージ曲の 20ms より長い 40ms にした。`title.ogg` は頭から B まで、`.import` に `loop=true`、`loop_offset=2.7`。つなぎ目が耳につくようなら、下の 2 つの候補を試す。

ステージ曲の PC-98 系のタグ（音色）を引き継ぎ、集中向けのタグ（minimalist, low energy, unobtrusive など）を外して、メロディと世界観のタグを足した。

## 決定版：オープニング BGM（案B、シード 3）

作成：2026-11-20〜21

```
chiptune, PC-98, FM synthesis, YM2608, OPNA, FM bass, FM electric piano, SSG square, FM drums, 90s Japanese computer game, instrumental, clean, story intro, cinematic, mysterious beginning, hopeful ending, gradual build-up, slow, FM bell, FM strings, clock-like arpeggio, soft, gentle
```

BPM 80 / D minor / 90 秒 / `[instrumental]`。オープニングは暗い場面（スチル1〜5）から旅立ち（スチル6〜7）へ移るので、曲も暗いところから明るくなるように狙った。`seamless loop` は外した。

比べた案：

| 案 | 曲調のタグ | BPM / キー | 結果 |
|---|---|---|---|
| **B（採用）** | 上記（mysterious beginning, hopeful ending, gradual build-up） | 80 / D minor | シード 3 が良かった |
| C | story intro, fantasy, magical, mysterious, slow, arpeggio, minimalist, repetitive, steady pulse, FM bell, clock-like ticking, soft, gentle | 75 / C major | 不採用 |

- 時間の魔導書のモチーフとして、タイトル曲と同じく `clock-like` を入れた。
- 出力名は `audio/opening_bgm_<案>_s<シード>`。`b_s2` はファイルが小さく（約 2.5MB）、無音が長いと思われる。
- `b_s3` は 83.28 秒で曲が終わり、そのあと 90 秒までは無音だった。83.3 秒で切り、最後の 2 秒をフェードアウトにして `assets/bgm/opening.ogg` にした（ffmpeg、libvorbis `-q:a 6`）。ループはさせず、1 回だけ流す。
- `ui/opening/opening.tscn` に AudioStreamPlayer `Bgm`（autoplay）として置いた。オープニングが 83 秒より長くなる場合は、ステージ曲と同じやり方でループ点を探す。

## 決定版：エンディング BGM（案C、シード 3）

作成：2026-11-21

```
chiptune, PC-98, FM synthesis, YM2608, OPNA, FM bass, FM electric piano, SSG square, FM drums, 90s Japanese computer game, instrumental, clean, ending theme, lighthearted, whimsical, cheerful, playful, bouncy, FM bell, FM marimba, steady pulse, soft, gentle
```

BPM 100 / C major / 90 秒 / `[instrumental]`。案A（`ending theme, peaceful, warm, heartfelt, nostalgic, gentle melody, memorable melody, FM bell, FM strings, clock-like arpeggio, soft, gentle`、90 / F major）と 3 本ずつ比べて、`c_s3` を採用した。

- 冒頭 0〜0.5 秒にノイズと無音がある。0.52 秒から使う（0.52〜1.25 秒の音は曲の出だしなので残す。1.52 秒から切った版は出だしが欠けた）。
- 曲は 90 秒近くまで鳴っている。最後の 2 秒をフェードアウトにして `assets/bgm/ending.ogg`（89.3 秒、libvorbis `-q:a 6`）にした。ループはさせない。

## ほかの場面用のタグ案（未検証）

上の決定版の「puzzle game 〜 gentle」の部分を入れ替える。

- 水晶玉（学院長との会話）：`mystical, slow, ambient, ethereal`（80 BPM 前後）
- 山場（十字の部屋）：`tense, driving, energetic`（140 BPM 前後）

雰囲気を表す言葉は音を増やしやすいので、`minimalist` などの絞り込むタグは残しておく。
