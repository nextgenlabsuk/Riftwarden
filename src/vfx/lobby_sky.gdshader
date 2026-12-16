shader_type canvas_item;
// The lobby's animated night sky: a navy-to-violet gradient, slowly drifting
// nebula clouds, a soft aurora band and twinkling stars. Cheap enough for
// phones (a few noise taps per pixel, no textures).

uniform vec4 top_color : source_color = vec4(0.03, 0.04, 0.14, 1.0);
uniform vec4 mid_color : source_color = vec4(0.17, 0.09, 0.33, 1.0);
uniform vec4 low_color : source_color = vec4(0.05, 0.03, 0.12, 1.0);
uniform vec4 nebula_a : source_color = vec4(0.42, 0.2, 0.7, 1.0);
uniform vec4 nebula_b : source_color = vec4(0.15, 0.35, 0.8, 1.0);
uniform vec4 aurora_color : source_color = vec4(0.35, 0.95, 0.85, 1.0);
uniform float aspect = 0.5625;
uniform float motion = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * motion;
	// Base gradient: navy at the top, violet glow at 55 %, dark at the bottom.
	vec3 col = mix(top_color.rgb, mid_color.rgb, smoothstep(0.0, 0.55, uv.y));
	col = mix(col, low_color.rgb, smoothstep(0.6, 1.0, uv.y));
	vec2 p = vec2(uv.x / aspect, uv.y) * 2.2;
	// Nebula.
	float n = fbm(p + vec2(t * 0.012, -t * 0.006));
	float n2 = fbm(p * 1.7 - vec2(t * 0.009, 0.0) + 7.3);
	col += nebula_a.rgb * smoothstep(0.45, 0.85, n) * 0.35 * (1.0 - uv.y * 0.6);
	col += nebula_b.rgb * smoothstep(0.5, 0.9, n2) * 0.22;
	// Aurora: a wavy band across the upper third.
	float wave = 0.24 + 0.05 * sin(uv.x * 6.0 + t * 0.25) + 0.03 * sin(uv.x * 13.0 - t * 0.4);
	float band = exp(-pow((uv.y - wave) * 14.0, 2.0)) * (0.55 + 0.45 * noise(vec2(uv.x * 8.0, t * 0.2)));
	col += aurora_color.rgb * band * 0.22;
	// Stars: one per grid cell, twinkling, fewer near the horizon.
	vec2 grid = vec2(uv.x / aspect, uv.y) * 70.0;
	vec2 cell = floor(grid);
	float h = hash(cell);
	if (h > 0.9) {
		vec2 star = cell + vec2(hash(cell + 3.1), hash(cell + 5.7));
		float d = length(grid - star);
		float twinkle = 0.55 + 0.45 * sin(t * (1.5 + h * 3.0) + h * 40.0);
		col += vec3(0.9, 0.92, 1.0) * smoothstep(0.16, 0.0, d) * twinkle * (1.0 - smoothstep(0.35, 0.75, uv.y));
	}
	COLOR = vec4(col, 1.0);
}
