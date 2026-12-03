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
@export_range(0, 5, 1) var vehicle_class: int = 0
@export_range(0, 3, 1) var window_tint: int = 1
@export var neon_enabled: bool = false
@export var neon_color: Color = Color("#20d8ff")
@export_range(0, 3, 1) var vinyl_style: int = 0
@export var vinyl_color: Color = Color("#f4f2e8")

func duplicate_for_editing() -> VehicleCustomization:
	return duplicate(true) as VehicleCustomization

