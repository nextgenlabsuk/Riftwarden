shader_type spatial;
// Swirling violet and magenta Rift energy inside a portal arch.
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never;

uniform vec4 color_a : source_color = vec4(0.55, 0.2, 1.0, 1.0);
uniform vec4 color_b : source_color = vec4(1.0, 0.3, 0.75, 1.0);
uniform float speed = 0.6;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float a = atan(p.y, p.x);
	float swirl = sin(a * 3.0 + r * 9.0 - TIME * speed * 6.0) * 0.5 + 0.5;
	float swirl2 = sin(a * 5.0 - r * 14.0 + TIME * speed * 4.0) * 0.5 + 0.5;
	vec3 col = mix(color_a.rgb, color_b.rgb, swirl);
	float core = smoothstep(0.6, 0.0, r);
	float rim = smoothstep(0.75, 1.0, r) * smoothstep(1.0, 0.92, r);
	float glow = (0.35 + 0.65 * swirl * swirl2) * (1.0 - r * 0.5) + core * 0.8 + rim * 1.2;
	ALBEDO = col * glow * 1.6;
	ALPHA = clamp(glow, 0.0, 1.0);
}
