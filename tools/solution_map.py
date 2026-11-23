"""解法マップ（部屋のスクリーンショットに点と矢印を描き込んだ図）を作る。

使い方:
    python tools/solution_map.py docs/solutions/a_09.json

JSON（部屋ごとの点・線・手順の説明）と、同じフォルダの部屋のスクリーンショット（640×352）から、
（複数の部屋にまたがる解法は "rooms" に部屋を並べ、要素の "room" でどの部屋の座標かを指定する）
同じ名前の .html を書き出し、Chrome のヘッドレスモードで .png にする。
JSON の書き方は README の「解法マップの作り方」を参照。標準ライブラリだけで動く。
"""
import base64
import html
import json
import subprocess
import sys
from pathlib import Path

# マージの段階ごとの色（0 は準備・スタートからの移動）
STAGE_COLORS = {0: "#ffffff", 1: "#ffb347", 2: "#5fd3e0", 3: "#f5e663", 4: "#ff7eb6",
                5: "#7dff9a", 6: "#c9a6ff", 7: "#ff9f6b", 8: "#9ad1ff"}
DASH = {"walk": "", "merge": 'stroke-dasharray="6 3"', "reset": 'stroke-dasharray="1.5 3"'}
CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"


def _color(stage: int) -> str:
    return STAGE_COLORS[stage % len(STAGE_COLORS)]


ROOM_W, ROOM_H = 640, 352


def _rooms(spec: dict, folder: Path) -> list:
    """並べる部屋の一覧 [{png, at, label}]。"rooms" がなければ room_png の 1 部屋を (0, 0) に置く"""
    if "rooms" in spec:
        return [dict(r, png=folder / r["png"]) for r in spec["rooms"]]
    return [{"png": folder / spec["room_png"], "at": [0, 0]}]


def _size(rooms: list) -> tuple:
    return (max(r["at"][0] for r in rooms) + ROOM_W, max(r["at"][1] for r in rooms) + ROOM_H)


def _svg(spec: dict, rooms: list) -> str:
    w, h = _size(rooms)
    stages = sorted({e.get("stage", 0) for e in spec["elements"]})
    markers = "".join(
        f'<marker id="a{s}" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="5" markerHeight="5" '
        f'orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="{_color(s)}"/></marker>'
        for s in stages)
    els = []
    for e in spec["elements"]:
        c = _color(e.get("stage", 0))
        ox, oy = rooms[e.get("room", 0)]["at"]
        if e["type"] == "line":
            d = "M" + " L".join(f"{x + ox},{y + oy}" for x, y in e["pts"])
            els.append(f'<path d="{d}" fill="none" stroke="{c}" stroke-width="2" {DASH[e["kind"]]} '
                       f'marker-end="url(#a{e.get("stage", 0)})" stroke-linecap="round"/>')
        elif e["type"] == "point":
            x, y = e["at"][0] + ox, e["at"][1] + oy
            els.append(f'<circle cx="{x}" cy="{y}" r="3.5" fill="{c}" stroke="#000" stroke-width="1"/>')
            if e.get("label"):
                dx, dy = e.get("offset", [6, -6])
                els.append(f'<text x="{x + dx}" y="{y + dy}" fill="{c}" text-anchor="{e.get("anchor", "start")}" '
                           f'class="lb">{html.escape(e["label"])}</text>')
    imgs = []
    for r in rooms:
        x, y = r["at"]
        img = base64.b64encode(r["png"].read_bytes()).decode()
        imgs.append(f'<image href="data:image/png;base64,{img}" x="{x}" y="{y}" width="{ROOM_W}" height="{ROOM_H}" '
                    f'style="image-rendering:pixelated" opacity="0.72"/>')
        if r.get("label"):
            imgs.append(f'<text x="{x + ROOM_W - 6}" y="{y + 16}" fill="#ece8f6" text-anchor="end" '
                        f'class="lb rl">{html.escape(r["label"])}</text>')
    return (f'<svg viewBox="0 0 {w} {h}" xmlns="http://www.w3.org/2000/svg" role="img" '
            f'aria-label="{html.escape(spec["title"])}"><defs>{markers}</defs>'
            f'{"".join(imgs)}{"".join(els)}</svg>')


def build(spec_path: Path) -> Path:
    spec = json.loads(spec_path.read_text(encoding="utf-8"))
    rooms = _rooms(spec, spec_path.parent)
    w, h = _size(rooms)
    # 1 部屋なら幅 980px、並べたら部屋 1 つあたり 640px 前後になるように広げる
    page_w = 980 if w <= ROOM_W else min(1400, w + 60)
    steps = "".join(
        f'<li style="--c:{_color(n)}"><span class="n">{n}</span><div><b>{html.escape(t)}</b>'
        f'<p>{html.escape(d)}</p></div></li>' for n, t, d in spec["steps"])
    page = f'''<!doctype html><meta charset="utf-8">
<title>{html.escape(spec["title"])}</title>
<style>
:root{{--bg:#1d1b2e;--panel:#26233b;--fg:#ece8f6;--muted:#a9a3c4;--line:#3a3655;--sans:"Noto Sans JP","Yu Gothic",system-ui,sans-serif;color-scheme:dark}}
body{{margin:0;background:var(--bg);color:var(--fg);font-family:var(--sans);padding:24px 16px}}
main{{max-width:{page_w}px;margin:0 auto;display:grid;gap:18px}}
h1{{font-size:1.3rem;margin:0}}
.sub{{color:var(--muted);margin:4px 0 0;font-size:.9rem}}
.map{{border:1px solid var(--line);border-radius:6px;background:#000;overflow-x:auto}}
.map svg{{display:block;width:100%;min-width:640px;height:auto}}
.lb{{font:bold 9px var(--sans);paint-order:stroke;stroke:#000;stroke-width:2.5px}}
.rl{{font-size:13px}}
.key{{display:flex;flex-wrap:wrap;gap:8px 20px;font-size:.85rem;color:var(--muted)}}
.key svg{{vertical-align:middle;margin-right:6px}}
ol{{list-style:none;padding:0;margin:0;display:grid;gap:10px}}
li{{display:grid;grid-template-columns:28px 1fr;gap:10px;background:var(--panel);border-radius:6px;padding:10px 12px}}
li .n{{width:24px;height:24px;border-radius:50%;background:var(--c);color:#111;font-weight:700;display:grid;place-items:center}}
li b{{color:var(--c)}} li p{{margin:3px 0 0;font-size:.9rem;line-height:1.6}}
</style>
<main>
<header><h1>{html.escape(spec["title"])}</h1><p class="sub">{html.escape(spec.get("subtitle", ""))}</p></header>
<div class="key">
<span><svg width="34" height="8"><line x1="0" y1="4" x2="34" y2="4" stroke="#ece8f6" stroke-width="2"/></svg>歩く・跳ぶ・落ちる</span>
<span><svg width="34" height="8"><line x1="0" y1="4" x2="34" y2="4" stroke="#ece8f6" stroke-width="2" stroke-dasharray="6 3"/></svg>マージ（2本の先頭 → 結果）</span>
<span><svg width="34" height="8"><line x1="0" y1="4" x2="34" y2="4" stroke="#ece8f6" stroke-width="2" stroke-dasharray="1.5 3"/></svg>グラフで reset</span>
</div>
<div class="map">{_svg(spec, rooms)}</div>
<ol>{steps}</ol>
</main>
'''
    out_html = spec_path.with_suffix(".html")
    out_html.write_text(page, encoding="utf-8", newline="\n")
    out_png = spec_path.with_suffix(".png")
    # 図の高さ（幅に合わせて縮む）＋見出し・凡例＋手順
    height = (700 if w <= ROOM_W else round(200 + page_w * h / w)) + 110 * len(spec["steps"])
    subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars",
                    "--force-device-scale-factor=2", f"--window-size={page_w + 20},{height}",
                    f"--screenshot={out_png.resolve()}", out_html.resolve().as_uri()],
                   check=True, capture_output=True)
    return out_png


if __name__ == "__main__":
    for arg in sys.argv[1:]:
        print(build(Path(arg)))
