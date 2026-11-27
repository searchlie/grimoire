# タイトルロゴの作り方

- G・I・T の字形は、フォント **Super Bubble**（fsuarez913、dafont、"Free for personal use & commercial use."）から取った。
  https://www.dafont.com/super-bubble.font
- `.ttf` はリポジトリに入れていない（再配布の条件が書かれていないため）。作り直すときは上の URL から手元にダウンロードする。
- 手順：各文字を高さ 35px で描いて 2 値化 → 今の配色（輪郭 `#1b0d30`、明 `#fbe8b0`、地 `#f3c678`、影 `#c2793b`）で
  上の縁を明るく、下と右を影にする → Aseprite で `title_logo.aseprite` に描き込み、下のコミットグラフはそのまま残す。
- 以前は pngtree の画像から切り出していたが、ライセンスの都合で 2026-11-27 に差し替えた（Issue #9）。
