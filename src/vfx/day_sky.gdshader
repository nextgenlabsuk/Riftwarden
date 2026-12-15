shader_type sky;
// Bright daytime sky for the card arena: azure overhead, a pale haze at the
// horizon, and soft white clouds both above and below the horizon (the
// camera looks down past the island, so most of what shows is the sky
// beneath it). Static, so the radiance map is built once.

uniform vec3 zenith_color : source_color = vec3(0.22, 0.52, 0.92);
uniform vec3 horizon_color : source_color = vec3(0.72, 0.88, 1.0);
uniform vec3 below_color : source_color = vec3(0.42, 0.68, 0.96);
uniform vec3 cloud_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cloud_shade : source_color = vec3(0.7, 0.8, 0.95);
uniform float cloud_cover = 0.5;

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

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec3(1.7, 9.2, 4.1);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col;
	if (h >= 0.0) {
		col = mix(horizon_color, zenith_color, pow(h, 0.55));
	} else {
		col = mix(horizon_color, below_color, pow(-h, 0.6));
	}
	// Clouds: flattened noise so they read as puffy banks, densest near the horizon.
	vec3 q = d * vec3(2.2, 5.5, 2.2);
	float n = fbm(q * 1.6);
	float band = 1.0 - smoothstep(0.0, 0.85, abs(h));
	float cover = cloud_cover + band * 0.25;
	float c = smoothstep(1.0 - cover, 1.0 - cover + 0.22, n);
	float shade = fbm(q * 3.1 + vec3(0.0, -0.3, 0.0));
	vec3 cloud = mix(cloud_shade, cloud_color, smoothstep(0.35, 0.75, shade));
	col = mix(col, cloud, c * 0.92);
	// Gentle sun glow.
	if (LIGHT0_ENABLED) {
		float sun = max(dot(d, LIGHT0_DIRECTION), 0.0);
		col += vec3(1.0, 0.95, 0.8) * pow(sun, 64.0) * 0.6;
	}
	COLOR = col;
}
