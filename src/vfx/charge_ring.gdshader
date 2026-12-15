shader_type spatial;
// Flat ring under a Warden showing ability charge. Fills clockwise; pulses
// when the ability is ready. Unshaded so it reads in any lighting.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform float ready = 0.0;
uniform vec4 ring_color : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform vec4 back_color : source_color = vec4(0.0, 0.0, 0.0, 0.45);
uniform float inner = 0.84;
uniform float outer = 0.98;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r < inner || r > outer) {
		discard;
	}
	float angle = atan(p.x, -p.y) / 6.2831853 + 0.5;
	bool filled = angle <= fill;
	float pulse = ready > 0.5 ? 0.65 + 0.35 * sin(TIME * 6.0) : 1.0;
	vec4 c = filled ? vec4(ring_color.rgb * (1.0 + ready * 1.5) * pulse, ring_color.a) : back_color;
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
