"""ブランチ演出用の効果音を合成して assets/sfx/ に .wav で書き出す（Issue #22）。

標準ライブラリだけで動く。音を調整したいときは下の定数を変えて再実行する:
    python tools/gen_sfx.py
"""
import math
import struct
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "sfx"


def tone(freq_fn, dur, attack=0.005, release=None, vol=0.3, harmonics=(1.0, 0.0, 0.25)):
	"""freq_fn(t) で音程が変わる音。harmonics は 1・2・3 倍音の強さ（ベル寄りの柔らかい音色）"""
	n = int(RATE * dur)
	release = dur if release is None else release
	out = []
	phase = 0.0
	for i in range(n):
		t = i / RATE
		phase += 2 * math.pi * freq_fn(t) / RATE
		s = sum(h * math.sin(phase * (k + 1)) for k, h in enumerate(harmonics) if h)
		env = min(t / attack, 1.0) * max(0.0, 1.0 - (t / release)) ** 2
		out.append(s * env * vol)
	return out


def mix(*tracks, offsets=None):
	offsets = offsets or [0.0] * len(tracks)
	n = max(int(o * RATE) + len(tr) for tr, o in zip(tracks, offsets))
	buf = [0.0] * n
	for tr, o in zip(tracks, offsets):
		start = int(o * RATE)
		for i, v in enumerate(tr):
			buf[start + i] += v
	return buf


def glide(f0, f1, dur, curve=1.0):
	return lambda t: f0 + (f1 - f0) * min(t / dur, 1.0) ** curve


def write(name, samples):
	peak = max(abs(v) for v in samples) or 1.0
	scale = min(1.0, 0.9 / peak)
	with wave.open(str(OUT / name), "wb") as w:
		w.setnchannels(1)
		w.setsampwidth(2)
		w.setframerate(RATE)
		w.writeframes(b"".join(struct.pack("<h", int(v * scale * 32767)) for v in samples))
	print("wrote", OUT / name)


# 作成：1 つの音（A5）が上下 2 つ（E6 / E5）に割れて離れていく
def branch():
	d = 0.35
	up = tone(glide(880, 1319, 0.18, 0.6), d)
	down = tone(glide(880, 659, 0.18, 0.6), d)
	return mix(up, down)


# 切替：短い「ピッ・ポン」（ruby / sapphire の違いはゲーム側の pitch_scale で出す）
def switch():
	a = tone(lambda t: 784, 0.08, release=0.08, vol=0.25)
	b = tone(lambda t: 1175, 0.16, release=0.16, vol=0.25)
	return mix(a, b, offsets=[0.0, 0.05])


# マージ：上下 2 つの音が近づき、C5 と G5 の和音で止まって響く
def merge():
	d = 0.7
	hi = tone(glide(1047, 784, 0.2, 0.5), d, release=d)
	lo = tone(glide(392, 523, 0.2, 0.5), d, release=d)
	ring = tone(lambda t: 1047, d, attack=0.01, release=d, vol=0.12)
	return mix(hi, lo, ring, offsets=[0.0, 0.0, 0.2])


# 捻じれた部屋の遷移（渦巻き＋裏返し）。前半 0.45 秒は音程が上がりながら揺れが速くなる（巻き込まれる）、
# 後半は逆に下がりながら揺れが遅くなる（ほどける）
TWIST_HALF = 0.45


def twist():
	d = TWIST_HALF * 2
	n = int(RATE * d)
	buf = [0.0] * n

	# 渦の音：少しずらした 2 つの音。音程と揺れ（ビブラート）の速さが中央で最大になる
	for detune in (1.0, 1.007):
		phase = 0.0
		for i in range(n):
			t = i / RATE
			k = 1.0 - abs(t - TWIST_HALF) / TWIST_HALF  # 0 → 1（中央）→ 0
			k = max(k, 0.0)
			freq = (300 + 900 * k ** 1.5) * detune
			vib_rate = 4 + 18 * k
			freq *= 1.0 + 0.04 * math.sin(2 * math.pi * vib_rate * t)
			phase += 2 * math.pi * freq / RATE
			env = min(t / 0.05, 1.0) * (k ** 0.7 if t < TWIST_HALF else max(k, 0.0) ** 1.2)
			buf[i] += (math.sin(phase) + 0.3 * math.sin(phase * 2)) * env * 0.12

	return buf


if __name__ == "__main__":
	OUT.mkdir(parents=True, exist_ok=True)
	write("branch.wav", branch())
	write("switch.wav", switch())
	write("merge.wav", merge())
	write("twist.wav", twist())
