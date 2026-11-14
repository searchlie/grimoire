shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform float scanline_strength : hint_range(0.0, 1.0) = 0.3;
uniform float raster_strength : hint_range(0.0, 0.1) = 0.01;
uniform float aberration_strength : hint_range(0.0, 0.05) = 0.005;
uniform float time_offset : hint_range(0.0, 100.0) = 0.0;

// ランダム値生成（ラスターずれに使う）
float rand(float x) {
    return fract(sin(x * 127.1) * 43758.5453);
}

void fragment() {
    vec2 uv = UV;

    // --- 横ラスターずれ ---
    // 行ごとにX方向をランダムにずらす
    float row = floor(uv.y * 120.0);  // 画面を120行に分割
    float shift = (rand(row + floor(time_offset)) - 0.5) * 2.0 * raster_strength;
    // たまに大きくずれる（VHSのブレっぽさ）
    if (rand(row + time_offset * 0.1) > 0.97) {
        shift *= 8.0;
    }
    uv.x += shift * intensity;

    // --- 色収差（RGB分離）---
    float ab = aberration_strength * intensity;
    float r = texture(TEXTURE, uv + vec2(ab, 0.0)).r;
    float g = texture(TEXTURE, uv).g;
    float b = texture(TEXTURE, uv - vec2(ab, 0.0)).b;
    vec4 color = vec4(r, g, b, texture(TEXTURE, uv).a);

    // --- 走査線 ---
    float scanline = sin(uv.y * 800.0) * 0.5 + 0.5;  // 800本の走査線
    color.rgb -= scanline * scanline_strength * intensity;

    COLOR = color;
}