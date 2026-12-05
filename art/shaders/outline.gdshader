// Inverted-hull outline (works in the Compatibility renderer).
// The push direction is baked into UV/UV2 by MeshKit so hard-edged boxes and
// cylinders get a closed outline.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform vec3 outline_color : source_color = vec3(0.227, 0.149, 0.086);
uniform float width = 0.03;
uniform float sway = 0.0;

void vertex() {
	if (sway > 0.0) {
		vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float s = sin(TIME * 3.0 + origin.x * 1.7 + origin.z * 2.3) * sway;
		VERTEX.y *= 1.0 + s;
		VERTEX.xz *= 1.0 - s * 0.6;
	}
	VERTEX += vec3(UV.x, UV.y, UV2.x) * width;
}

void fragment() {
	ALBEDO = outline_color;
}
