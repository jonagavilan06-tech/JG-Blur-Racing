extends Resource
class_name VehicleCustomization
## Original, data-driven starter options for the future garage interface.

@export var paint_color: Color = Color(0.04, 0.48, 0.88)
@export_range(0.0, 1.0, 0.05) var paint_metallic: float = 0.45
@export_range(0.0, 1.0, 0.05) var paint_roughness: float = 0.32
@export var wheel_color: Color = Color(0.025, 0.025, 0.03)
@export_range(-0.1, 0.5, 0.01) var ride_height: float = 0.0
@export_range(0.85, 1.2, 0.01) var wheel_scale: float = 1.0

@export_range(0, 3, 1) var spoiler_style: int = 0
@export_range(0, 3, 1) var bumper_style: int = 0
@export_range(0, 3, 1) var skirt_style: int = 0
@export_range(0, 3, 1) var hood_style: int = 0
@export var accent_color: Color = Color("#20d8ff")

@export_range(0, 2, 1) var vehicle_style: int = 0
@export_range(0, 9, 1) var vehicle_class: int = 0
@export_range(0, 3, 1) var window_tint: int = 1
@export var neon_enabled: bool = false
@export var neon_color: Color = Color("#20d8ff")
@export_range(0, 3, 1) var vinyl_style: int = 0
@export var vinyl_color: Color = Color("#f4f2e8")

static func sanitize_number(value: Variant, fallback: float, minimum: float, maximum: float) -> float:
	var safe_minimum := minf(minimum, maximum)
	var safe_maximum := maxf(minimum, maximum)
	var safe_fallback := clampf(fallback, safe_minimum, safe_maximum) if is_finite(fallback) else safe_minimum
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return safe_fallback
	var number := float(value)
	if not is_finite(number):
		return safe_fallback
	return clampf(number, safe_minimum, safe_maximum)

static func sanitize_style_index(value: Variant, maximum: int, fallback: int = 0) -> int:
	var safe_maximum := maxi(0, maximum)
	var safe_fallback := clampi(fallback, 0, safe_maximum)
	if typeof(value) != TYPE_INT:
		return safe_fallback
	return clampi(int(value), 0, safe_maximum)

static func sanitize_color(value: Color, fallback: Color) -> Color:
	if not is_finite(value.r) or not is_finite(value.g) or not is_finite(value.b) or not is_finite(value.a):
		return fallback
	return Color(
		clampf(value.r, 0.0, 1.0),
		clampf(value.g, 0.0, 1.0),
		clampf(value.b, 0.0, 1.0),
		clampf(value.a, 0.0, 1.0)
	)

func sanitize() -> void:
	paint_color = sanitize_color(paint_color, Color(0.04, 0.48, 0.88))
	wheel_color = sanitize_color(wheel_color, Color(0.025, 0.025, 0.03))
	accent_color = sanitize_color(accent_color, Color("#20d8ff"))
	neon_color = sanitize_color(neon_color, Color("#20d8ff"))
	vinyl_color = sanitize_color(vinyl_color, Color("#f4f2e8"))
	paint_metallic = sanitize_number(paint_metallic, 0.45, 0.0, 1.0)
	paint_roughness = sanitize_number(paint_roughness, 0.32, 0.0, 1.0)
	ride_height = sanitize_number(ride_height, 0.0, -0.1, 0.5)
	wheel_scale = sanitize_number(wheel_scale, 1.0, 0.85, 1.2)
	spoiler_style = sanitize_style_index(spoiler_style, 3)
	bumper_style = sanitize_style_index(bumper_style, 3)
	skirt_style = sanitize_style_index(skirt_style, 3)
	hood_style = sanitize_style_index(hood_style, 3)
	vehicle_style = sanitize_style_index(vehicle_style, 2)
	vehicle_class = sanitize_style_index(vehicle_class, 9)
	window_tint = sanitize_style_index(window_tint, 3, 1)
	vinyl_style = sanitize_style_index(vinyl_style, 3)

func duplicate_for_editing() -> VehicleCustomization:
	var copy := duplicate(true) as VehicleCustomization
	if is_instance_valid(copy):
		copy.sanitize()
	return copy

