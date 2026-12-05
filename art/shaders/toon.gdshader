// Flat cel shading with two light bands. Colour comes from vertex colours so
// every procedural mesh in the game can share one material (few draw calls).
shader_type spatial;
render_mode cull_back;

uniform float sway = 0.0;        // idle bounce for ripe crops
uniform float light_gain = 1.0;
uniform float ambient = 0.74;       // shade band brightness (added here, not by the engine)
uniform vec3 tint : source_color = vec3(1.0);   // e.g. gold for golden crops
uniform float tint_mix = 0.0;
uniform float vertex_gamma = 2.2;   // 1.0 when the renderer already linearises vertex colours

void vertex() {
	COLOR.rgb = pow(COLOR.rgb, vec3(vertex_gamma));
	COLOR.rgb = mix(COLOR.rgb, tint, tint_mix);
	if (sway > 0.0) {
		vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float s = sin(TIME * 3.0 + origin.x * 1.7 + origin.z * 2.3) * sway;
		VERTEX.y *= 1.0 + s;
		VERTEX.xz *= 1.0 - s * 0.6;
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * ambient;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	METALLIC = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(0.0, 0.05, ndl) * smoothstep(0.35, 0.55, ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR * band * light_gain / PI;
}
