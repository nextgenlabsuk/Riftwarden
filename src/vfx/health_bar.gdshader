shader_type spatial;
// Billboarded health bar: a quad that always faces the camera and fills
// from the left. Unshaded so it reads clearly against any lighting.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform vec4 fill_color : source_color = vec4(0.95, 0.3, 0.25, 1.0);
uniform vec4 back_color : source_color = vec4(0.05, 0.05, 0.08, 0.85);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	bool inside = UV.x > 0.04 && UV.x < 0.96 && UV.y > 0.15 && UV.y < 0.85;
	float x = (UV.x - 0.04) / 0.92;
	vec4 color = (inside && x <= fill) ? fill_color : back_color;
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
