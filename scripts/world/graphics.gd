class_name Graphics
extends RefCounted
## Applies the "Graphics quality" setting (Low / Medium / High): shadows,
## outlines, anti-aliasing and particle count.


static func level() -> String:
	return ProfileManager.graphics()


## Call when a 3D scene starts and whenever the setting changes.
static func apply(root: Node) -> void:
	var lv := level()
	MeshKit.set_outlines(lv != "low")
	var vp := root.get_viewport()
	if vp != null:
		vp.msaa_3d = {"low": Viewport.MSAA_DISABLED, "medium": Viewport.MSAA_2X, "high": Viewport.MSAA_4X}[lv]
	# Play-test 20: phones filter the sun's shadows "hard" by default: every
	# shadow edge was a staircase of shadow-map texels that crawled as things
	# moved. The cheapest soft filter rounds it off.
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_LOW if lv == "high" else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	for light in root.find_children("*", "DirectionalLight3D", true, false):
		(light as DirectionalLight3D).shadow_enabled = lv != "low"


## Share of the particles that are emitted.
static func particle_scale() -> float:
	return {"low": 0.4, "medium": 0.7, "high": 1.0}[level()]
