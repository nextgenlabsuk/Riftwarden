shader_type spatial;
// Falling water: scrolling streaks that fade out at the bottom into mist.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 water_color : source_color = vec4(0.55, 0.82, 1.0, 1.0);
uniform float speed = 1.4;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	float streak = noise(vec2(uv.x * 14.0, uv.y * 2.5 - TIME * speed));
	streak = streak * 0.6 + noise(vec2(uv.x * 30.0, uv.y * 5.0 - TIME * speed * 1.6)) * 0.4;
	float sides = smoothstep(0.0, 0.18, uv.x) * smoothstep(1.0, 0.82, uv.x);
	float fade = 1.0 - smoothstep(0.55, 1.0, uv.y);
	vec3 col = mix(water_color.rgb, vec3(1.0), smoothstep(0.45, 0.8, streak));
	ALBEDO = col;
	ALPHA = sides * (0.55 + streak * 0.45) * mix(1.0, 0.0, smoothstep(0.7, 1.0, uv.y)) * (0.4 + fade * 0.6);
}
