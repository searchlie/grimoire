shader_type canvas_item;

// プレイヤーの紫（帽子・服・靴）だけを、現在のブランチの色相に回す（Issue: ブランチの見分け）。
// 明度・彩度は保つので陰影はそのまま残る。目の薄紫は明るいので対象外。

/// 置き換え先の色相（0〜1）。ruby ≒ 1.0（=0.0）, sapphire ≒ 0.61
uniform float target_hue = 0.79;
/// 0 で元の紫、1 で target_hue（切り替え時のフェード用）
uniform float amount : hint_range(0.0, 1.0) = 1.0;
/// 置き換えた色の明度に掛ける倍率
uniform float value_boost : hint_range(0.5, 2.0) = 0.8;
/// 置き換えた色の彩度に掛ける倍率
uniform float sat_scale : hint_range(0.0, 1.5) = 1.0;

/// ノードの modulate（頂点色）。fragment の COLOR は既に「テクスチャ×modulate」なので、
/// texture() の結果に COLOR を掛けると色が 2 乗されて暗くなる。頂点色だけを別に渡す。
varying vec4 vertex_modulate;

void vertex() {
	vertex_modulate = COLOR;
}

const float SRC_HUE = 0.79;      // 元の紫（約 284°）
const float HUE_MIN = 0.69;      // 250°
const float HUE_MAX = 0.82;      // 295°
const float MAX_VALUE = 0.7;     // これより明るい色（目など）は対象外
const float MIN_SAT = 0.25;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void fragment() {
	vec4 col = texture(TEXTURE, UV);
	vec3 hsv = rgb2hsv(col.rgb);
	if (hsv.x >= HUE_MIN && hsv.x <= HUE_MAX && hsv.z <= MAX_VALUE && hsv.y >= MIN_SAT) {
		// 元の紫からのずれ（暗い紫 260° など）を保ったまま回す
		float shifted = fract(hsv.x - SRC_HUE + target_hue);
		vec3 rgb = hsv2rgb(vec3(shifted, min(hsv.y * sat_scale, 1.0), min(hsv.z * value_boost, 1.0)));
		col.rgb = mix(col.rgb, rgb, amount);
	}
	COLOR = col * vertex_modulate;
}
