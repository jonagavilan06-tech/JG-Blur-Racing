extends RefCounted
class_name TrackCatalog
## Original lightweight track presets. Geometry and weather are data-driven.

const TRACKS := {
	"coast": {
		"name": "Costa Azul",
		"biome": "coast", "layout": "coastal",
		"weather": "clear",
		"radius_x": 220.0, "radius_z": 350.0, "width": 18.0,
		"ground": Color("#c7b58a"), "road": Color("#343b43"),
		"barrier": Color("#e85b42"), "grip": 1.0,
		"sky": Color("#72bde8"), "fog": 0.0
	},
	"forest": {
		"name": "Bosque Profundo",
		"biome": "forest", "layout": "forest",
		"weather": "mist",
		"radius_x": 230.0, "radius_z": 370.0, "width": 18.0,
		"ground": Color("#244b2b"), "road": Color("#30383a"),
		"barrier": Color("#d6c18b"), "grip": 0.96,
		"sky": Color("#849b9a"), "fog": 0.035
	},
	"metro": {
		"name": "Distrito Neón",
		"biome": "city", "layout": "metro",
		"weather": "night",
		"radius_x": 210.0, "radius_z": 330.0, "width": 19.0,
		"ground": Color("#343943"), "road": Color("#202a35"),
		"barrier": Color("#23b9d4"), "grip": 0.82,
		"sky": Color("#53677f"), "fog": 0.012
	},
	"desert": {
		"name": "Desierto Solar",
		"biome": "desert", "layout": "desert",
		"weather": "sandstorm",
		"radius_x": 240.0, "radius_z": 390.0, "width": 18.0,
		"ground": Color("#c58a45"), "road": Color("#51463a"),
		"barrier": Color("#e6a64d"), "grip": 0.88,
		"sky": Color("#d99c62"), "fog": 0.025
	},
	"alien": {
		"name": "Planeta Violeta",
		"biome": "alien", "layout": "alien",
		"weather": "ion_storm",
		"radius_x": 225.0, "radius_z": 360.0, "width": 18.0,
		"ground": Color("#43265e"), "road": Color("#292333"),
		"barrier": Color("#c14de0"), "grip": 0.91,
		"sky": Color("#382c68"), "fog": 0.018
	},
	"galaxy": {
		"name": "Órbita Estelar",
		"biome": "space", "layout": "orbital",
		"weather": "low_gravity",
		"radius_x": 235.0, "radius_z": 380.0, "width": 18.0,
		"ground": Color("#11172e"), "road": Color("#30364d"),
		"barrier": Color("#63b7ff"), "grip": 0.94,
		"sky": Color("#080d20"), "fog": 0.0
	},
	"mountain": {
		"name": "Cumbres Heladas",
		"biome": "mountain", "layout": "mountain",
		"weather": "snow",
		"radius_x": 245.0, "radius_z": 400.0, "width": 18.5,
		"ground": Color("#a9bac8"), "road": Color("#424e5b"),
		"barrier": Color("#dce8f0"), "grip": 0.86,
		"sky": Color("#91a9bf"), "fog": 0.028
	},
	"volcano": {
		"name": "Caldera de Fuego",
		"biome": "volcano", "layout": "volcanic",
		"weather": "ion_storm",
		"radius_x": 225.0, "radius_z": 365.0, "width": 19.0,
		"ground": Color("#382a2b"), "road": Color("#272326"),
		"barrier": Color("#d34b2f"), "grip": 0.88,
		"sky": Color("#4c2529"), "fog": 0.032
	},
	"canyon": {
		"name": "Cañón Rojo",
		"biome": "canyon", "layout": "canyon",
		"weather": "sandstorm",
		"radius_x": 250.0, "radius_z": 410.0, "width": 18.0,
		"ground": Color("#a95f3d"), "road": Color("#403b38"),
		"barrier": Color("#d18a56"), "grip": 0.91,
		"sky": Color("#c78a66"), "fog": 0.018
	}
}

static func sanitize_track_id(track_id: String) -> String:
	var normalized := track_id.strip_edges().to_lower()
	return normalized if TRACKS.has(normalized) else "coast"

static func has_track(track_id: String) -> bool:
	return TRACKS.has(track_id.strip_edges().to_lower())

static func get_track(track_id: String = "coast") -> Dictionary:
	var safe_id := sanitize_track_id(track_id)
	return TRACKS[safe_id].duplicate(true)

static func get_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for key in TRACKS.keys():
		ids.append(key)
	return ids
