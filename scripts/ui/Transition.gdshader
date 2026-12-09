shader_type canvas_item;
// Ordered-dither fade: the screen dissolves in a 4x4 Bayer pattern of
// chunky (2x2 game-pixel) cells instead of a smooth alpha fade, so
// transitions stay pixel art.

uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float cell = 4.0; // screen pixels per dither cell

const float BAYER[16] = float[16](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
);

void fragment() {
	ivec2 p = ivec2(floor(FRAGCOORD.xy / cell));
	float threshold = (BAYER[(p.x % 4) + (p.y % 4) * 4] + 0.5) / 16.0;
	COLOR = tint;
	COLOR.a = progress >= 0.999 ? tint.a : (progress > threshold ? tint.a : 0.0);
}
