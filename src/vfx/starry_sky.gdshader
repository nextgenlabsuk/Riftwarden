shader_type sky;
// Deep twilight cosmos for the floating island: an indigo-to-violet
// gradient, soft nebula clouds and twinkling stars in every direction
// (the camera looks down past the island's edges, so stars appear below
// the horizon too).

uniform vec3 zenith_color : source_color = vec3(0.03, 0.03, 0.1);
uniform vec3 horizon_color : source_color = vec3(0.24, 0.12, 0.32);
uniform vec3 nebula_color : source_color = vec3(0.45, 0.2, 0.55);
uniform vec3 nebula_color_2 : source_color = vec3(0.12, 0.3, 0.5);
uniform float star_density = 0.9975;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = abs(d.y);
	vec3 col = mix(horizon_color, zenith_color, pow(h, 0.6));
	float n = noise(d * 3.0) * 0.6 + noise(d * 7.0) * 0.3 + noise(d * 15.0) * 0.1;
	col += nebula_color * smoothstep(0.55, 0.85, n) * 0.55;
	col += nebula_color_2 * smoothstep(0.6, 0.9, noise(d * 4.0 + 7.3)) * 0.4;
	vec3 cell = floor(d * 220.0);
	float star = hash(cell);
	if (star > star_density) {
		float twinkle = 0.6 + 0.4 * sin(TIME * (1.0 + star * 5.0) + star * 40.0);
		col += vec3(0.9, 0.9, 1.0) * twinkle * (star - star_density) / (1.0 - star_density) * 2.0;
	}
	COLOR = col;
}
