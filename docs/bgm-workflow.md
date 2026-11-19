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

## ほかの場面用のタグ案（未検証）

上の決定版の「puzzle game 〜 gentle」の部分を入れ替える。

- タイトル／学院：`fantasy, magical, whimsical, academy, bright`（120 BPM 前後）
- 水晶玉（学院長との会話）：`mystical, slow, ambient, ethereal`（80 BPM 前後）
- 山場（十字の部屋）：`tense, driving, energetic`（140 BPM 前後）

雰囲気を表す言葉は音を増やしやすいので、`minimalist` などの絞り込むタグは残しておく。
