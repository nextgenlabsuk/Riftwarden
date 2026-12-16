shader_type canvas_item;
render_mode blend_add;
// The Home courtyard's rift: a slowly turning violet vortex with a pulse,
// added over the painted portal. The mask is an arch (round top, straight
// sides) that fades at its rim, so it sits inside the stone frame.

uniform float motion = 1.0;
uniform float strength = 0.55;
uniform vec4 core : source_color = vec4(0.62, 0.32, 1.0, 1.0);
uniform vec4 rim : source_color = vec4(0.95, 0.6, 1.0, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	float t = TIME * motion;
	// Arch mask: UV x 0..1, y 0..1; the top half-width circle, then straight.
	vec2 q = vec2(UV.x * 2.0 - 1.0, UV.y);
	float top = 0.5;  // the arch's round part covers the top half
	float d;
	if (q.y < top) {
		vec2 c = vec2(q.x, (q.y - top) / top);
		d = length(c);
	} else {
		d = abs(q.x);
	}
	float mask = smoothstep(1.0, 0.72, d) * smoothstep(1.0, 0.9, UV.y);
	// Vortex around the centre of the opening.
	vec2 p = (UV - vec2(0.5, 0.52)) * vec2(1.0, 1.7);
	float r = length(p);
	float a = atan(p.y, p.x);
	float swirl = a + t * 0.9 - r * 7.0;
	float arms = 0.5 + 0.5 * sin(swirl * 3.0);
	float grain = noise(vec2(swirl * 1.3, r * 6.0 - t * 1.5));
	float pulse = 0.82 + 0.18 * sin(t * 2.2);
	float glow = (arms * 0.6 + grain * 0.5) * (1.0 - smoothstep(0.0, 0.9, r)) + 0.35 * smoothstep(0.55, 1.0, d);
	vec3 color = mix(core.rgb, rim.rgb, smoothstep(0.4, 1.0, arms * grain + 0.3 * d));
	COLOR = vec4(color * glow * pulse * strength * mask, 1.0);
}
