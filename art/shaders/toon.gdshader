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
// Two colours of one mesh in the same plane would fight for every pixel
// (flicker). MeshKit gives each colour of a mesh a layer (255 - alpha), and a
// layer is drawn this much (metres) nearer the camera than the one before.
uniform float layer_step = 0.00008;
// Character palette: MeshKit stores a slot number (1..8) in UV2.y and the
// vertex colour is multiplied by that slot's colour, so one mesh can be worn
// in any colour (skin tone, hair, clothes) by changing material parameters.
uniform bool use_palette = false;
uniform vec3 pal_1 : source_color = vec3(1.0);
uniform vec3 pal_2 : source_color = vec3(1.0);
uniform vec3 pal_3 : source_color = vec3(1.0);
uniform vec3 pal_4 : source_color = vec3(1.0);
uniform vec3 pal_5 : source_color = vec3(1.0);
uniform vec3 pal_6 : source_color = vec3(1.0);
uniform vec3 pal_7 : source_color = vec3(1.0);
uniform vec3 pal_8 : source_color = vec3(1.0);

void vertex() {
	COLOR.rgb = pow(COLOR.rgb, vec3(vertex_gamma));
	if (use_palette) {
		int slot = int(UV2.y + 0.5);
		if (slot == 1) { COLOR.rgb *= pal_1; }
		else if (slot == 2) { COLOR.rgb *= pal_2; }
		else if (slot == 3) { COLOR.rgb *= pal_3; }
		else if (slot == 4) { COLOR.rgb *= pal_4; }
		else if (slot == 5) { COLOR.rgb *= pal_5; }
		else if (slot == 6) { COLOR.rgb *= pal_6; }
		else if (slot == 7) { COLOR.rgb *= pal_7; }
		else if (slot == 8) { COLOR.rgb *= pal_8; }
	}
	COLOR.rgb = mix(COLOR.rgb, tint, tint_mix);
	float layer = floor((1.0 - COLOR.a) * 255.0 + 0.5);
	if (layer > 0.5) {
		// Towards the camera: with its parallel view only the depth changes.
		VERTEX += inverse(mat3(MODEL_MATRIX)) * INV_VIEW_MATRIX[2].xyz * (layer * layer_step);
	}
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
