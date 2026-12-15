shader_type spatial;
// Sandstone board tile with a carved diamond in the middle and a bevelled
// edge. UV covers one tile top (box mesh: the top face uses the full UV).

uniform vec4 base_color : source_color = vec4(0.72, 0.48, 0.28, 1.0);
uniform vec4 groove_color : source_color = vec4(0.46, 0.28, 0.14, 1.0);
uniform float alt = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = fract(UV * vec2(3.0, 2.0));
	vec2 p = uv * 2.0 - 1.0;
	float edge = max(abs(p.x), abs(p.y));
	// Grain and mottling.
	float grain = noise(uv * vec2(40.0, 6.0)) * 0.5 + noise(uv * 9.0) * 0.5;
	vec3 col = base_color.rgb * (0.9 + grain * 0.18) * (1.0 + alt * 0.06);
	// Bevelled rim.
	float bevel = smoothstep(0.82, 0.97, edge);
	col = mix(col, col * 0.72, bevel);
	col = mix(col, col * 1.12, smoothstep(0.78, 0.84, edge) * (1.0 - smoothstep(0.84, 0.9, edge)));
	// Carved diamond and inner swirl lines.
	float diamond = abs(p.x) + abs(p.y);
	float line = 1.0 - smoothstep(0.0, 0.045, abs(diamond - 0.55));
	float line2 = 1.0 - smoothstep(0.0, 0.03, abs(diamond - 0.3));
	float corner = 1.0 - smoothstep(0.0, 0.035, abs(max(abs(p.x), abs(p.y)) - 0.7));
	col = mix(col, groove_color.rgb, clamp(line * 0.75 + line2 * 0.45 + corner * 0.35, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = 0.8;
}
