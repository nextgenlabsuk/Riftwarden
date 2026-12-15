shader_type spatial;
// Hand-painted casual-fantasy look for unit sprites: two hard light bands,
// shadows shifted toward a cool violet (not just darker), a soft painted
// highlight, a warm rim, and a gentle top-to-bottom colour gradient.
// Used by tools/render_sprite_sheets.gd; lights are expected to be one key
// light plus ambient.

render_mode cull_back, diffuse_toon;

uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 shadow_tint : source_color = vec4(0.46, 0.4, 0.72, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.93, 0.78, 1.0);
uniform float rim_strength = 0.28;
uniform float gloss = 0.35;          // 0 = cloth, 1 = polished metal
uniform float top_y = 2.2;            // figure height for the gradient
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;

varying float height;

void vertex() {
	height = clamp((MODEL_MATRIX * vec4(VERTEX, 1.0)).y / top_y, 0.0, 1.0);
}

void fragment() {
	// Painted gradient: slightly deeper at the feet, brighter toward the head.
	ALBEDO = albedo.rgb * mix(0.86, 1.08, height);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = emission_color * emission_energy;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// Three tones: core shadow, half tone, lit.
	float lit = smoothstep(-0.08, 0.02, ndl) * 0.55 + smoothstep(0.42, 0.5, ndl) * 0.45;
	// DIFFUSE_LIGHT is multiplied by ALBEDO afterwards, so tint, don't colour.
	vec3 colour = mix(shadow_tint.rgb, vec3(1.04), lit);
	DIFFUSE_LIGHT += colour * LIGHT_COLOR * ATTENUATION;
	// A soft-edged painted highlight blob.
	vec3 h = normalize(LIGHT + VIEW);
	float spec = smoothstep(0.94 - gloss * 0.05, 0.97, dot(NORMAL, h)) * (0.1 + gloss * 0.3);
	SPECULAR_LIGHT += vec3(1.0, 0.98, 0.92) * spec * ATTENUATION * LIGHT_COLOR;
	// Warm rim only on the side the light reaches.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5) * smoothstep(-0.2, 0.3, ndl);
	DIFFUSE_LIGHT += rim_color.rgb * rim * rim_strength * LIGHT_COLOR;
}
