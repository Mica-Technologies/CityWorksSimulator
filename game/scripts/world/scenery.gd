class_name Scenery
extends RefCounted
## What a map's `style` changes in how the game draws it: the ground, plaster or lap siding, the air and the weather.
## What is built and what grows there is the builder's part (tools/world/styles.mjs), under the same names.

## dry: desert ground and sky, 0 or 1. haze: of the fog, by the weather. cover: of the clouds. sun: its strength.
## dust: the color of the air when it is dull without rain, or null. weather: what the days are drawn from.
const LOOKS := {
	"newengland": {"dry": 0.0, "haze": [0.00030, 0.00040, 0.0011, 0.0019], "cover": [0.42, 0.80, 1.0, 1.15], "sun": 1.0, "dust": null, "weather": [0, 0, 0, 1, 1, 2, 2, 3]},
	"southwest": {"dry": 1.0, "haze": [0.00007, 0.00042, 0.0009, 0.0016], "cover": [0.16, 0.50, 1.0, 1.15], "sun": 1.0, "dust": Color(0.66, 0.56, 0.44), "weather": [0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 2, 3]},
}
const FIRST := "newengland"


static func style() -> String:
	return str(Maps.here().get("style", FIRST))


static func look() -> Dictionary:
	return LOOKS.get(style(), LOOKS[FIRST])


static func dry() -> bool:
	return look().dry > 0.0


## The weather that comes next.
static func roll() -> int:
	var l: Array = look().weather
	return l[randi() % l.size()]
