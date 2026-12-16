shader_type canvas_item;
// The lobby's bright daytime sky: a clear blue gradient, a warm sun glow with
// soft rays, slowly drifting cartoon clouds and a pale haze at the horizon.
// Cheap enough for phones (a few noise taps per pixel, no textures).

uniform vec4 top_color : source_color = vec4(0.16, 0.6, 0.88, 1.0);
uniform vec4 mid_color : source_color = vec4(0.42, 0.79, 0.93, 1.0);
uniform vec4 low_color : source_color = vec4(0.78, 0.93, 0.97, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.93, 0.62, 1.0);
uniform vec4 cloud_shade : source_color = vec4(0.74, 0.86, 0.98, 1.0);
uniform vec2 sun = vec2(0.82, 0.1);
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
	vec3 col = mix(top_color.rgb, mid_color.rgb, smoothstep(0.0, 0.5, uv.y));
	col = mix(col, low_color.rgb, smoothstep(0.5, 1.0, uv.y));
	// Sun glow and slowly turning rays.
	vec2 d = vec2((uv.x - sun.x) / aspect, uv.y - sun.y);
	float dist = length(d);
	float angle = atan(d.y, d.x);
	float rays = 0.5 + 0.5 * sin(angle * 12.0 + t * 0.15);
	col += sun_color.rgb * (exp(-dist * 4.0) * 0.55 + rays * exp(-dist * 2.2) * 0.12);
	// Two layers of puffy clouds drifting at different speeds.
	vec2 p = vec2(uv.x / aspect, uv.y * 2.6);
	float c1 = fbm(p * 1.4 + vec2(t * 0.015, 0.0));
	float c2 = fbm(p * 2.3 + vec2(t * 0.03, 3.7));
	float band = smoothstep(0.05, 0.3, uv.y) * (1.0 - smoothstep(0.75, 0.95, uv.y));
	float cloud = smoothstep(0.52, 0.66, c1) * band;
	float cloud2 = smoothstep(0.58, 0.7, c2) * band * 0.8;
	vec3 cloud_col = mix(vec3(1.0), cloud_shade.rgb, smoothstep(0.6, 0.85, c1));
	col = mix(col, cloud_col, max(cloud, cloud2) * 0.9);
	COLOR = vec4(col, 1.0);
}
