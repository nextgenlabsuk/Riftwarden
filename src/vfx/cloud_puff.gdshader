shader_type spatial;
// A soft camera-facing cloud made of a few overlapping blobs.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shade : source_color = vec4(0.78, 0.86, 0.97, 1.0);
uniform float seed = 0.0;
uniform float opacity = 0.9;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

float blob(vec2 p, vec2 c, float r) {
	return smoothstep(r, r * 0.45, length(p - c));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	float s = seed;
	float a = blob(p, vec2(-0.45, -0.15), 0.45 + 0.05 * sin(s));
	a = max(a, blob(p, vec2(0.0, 0.1), 0.58));
	a = max(a, blob(p, vec2(0.48, -0.1), 0.45 + 0.05 * cos(s * 1.7)));
	a = max(a, blob(p, vec2(-0.15 + 0.1 * sin(s * 2.3), -0.3), 0.5));
	a = max(a, blob(p, vec2(0.25, -0.32), 0.42));
	a *= smoothstep(-0.62, -0.38, p.y);
	float light = smoothstep(-0.4, 0.5, p.y);
	ALBEDO = mix(shade.rgb, tint.rgb, light);
	ALPHA = a * opacity;
}
