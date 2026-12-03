extends RefCounted
class_name TrackCatalog
## Original lightweight track presets. Geometry and weather are data-driven.

const TRACKS := {
	"coast": {
		"name": "Costa Azul",
		"biome": "coast", "layout": "coastal",
		"weather": "clear",
		"radius_x": 36.0, "radius_z": 48.0, "width": 18.0,
		"ground": Color("#c7b58a"), "road": Color("#343b43"),
		"barrier": Color("#e85b42"), "grip": 1.0,
		"sky": Color("#72bde8"), "fog": 0.0
	},
	"forest": {
		"name": "Bosque Profundo",
		"biome": "forest", "layout": "forest",
		"weather": "mist",
		"radius_x": 39.0, "radius_z": 51.0, "width": 18.0,
		"ground": Color("#244b2b"), "road": Color("#30383a"),
		"barrier": Color("#d6c18b"), "grip": 0.96,
		"sky": Color("#849b9a"), "fog": 0.035
	},
	"metro": {
		"name": "Distrito Neón",
		"biome": "city", "layout": "metro",
		"weather": "rain",
		"radius_x": 34.0, "radius_z": 46.0, "width": 19.0,
		"ground": Color("#343943"), "road": Color("#202a35"),
		"barrier": Color("#23b9d4"), "grip": 0.82,
		"sky": Color("#53677f"), "fog": 0.012
	},
	"desert": {
		"name": "Desierto Solar",
		"biome": "desert", "layout": "desert",
		"weather": "sandstorm",
		"radius_x": 42.0, "radius_z": 54.0, "width": 18.0,
		"ground": Color("#c58a45"), "road": Color("#51463a"),
		"barrier": Color("#e6a64d"), "grip": 0.88,
		"sky": Color("#d99c62"), "fog": 0.025
	},
	"alien": {
		"name": "Planeta Violeta",
		"biome": "alien", "layout": "alien",
		"weather": "ion_storm",
		"radius_x": 37.0, "radius_z": 49.0, "width": 18.0,
		"ground": Color("#43265e"), "road": Color("#292333"),
		"barrier": Color("#c14de0"), "grip": 0.91,
		"sky": Color("#382c68"), "fog": 0.018
	},
	"galaxy": {
		"name": "Órbita Estelar",
		"biome": "space", "layout": "orbital",
		"weather": "low_gravity",
		"radius_x": 40.0, "radius_z": 52.0, "width": 18.0,
		"ground": Color("#11172e"), "road": Color("#30364d"),
		"barrier": Color("#63b7ff"), "grip": 0.94,
		"sky": Color("#080d20"), "fog": 0.0
	}
}

static func get_track(track_id: String = "coast") -> Dictionary:
	return TRACKS.get(track_id, TRACKS["coast"]).duplicate(true)

static func get_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for key in TRACKS.keys():
		ids.append(key)
	return ids
