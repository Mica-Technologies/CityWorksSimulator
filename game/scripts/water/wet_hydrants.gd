class_name WetHydrants
## What is different about hydrants where it never freezes: they stand full of water up to the outlets, and each outlet
## has a valve of its own. A map asks for them with `water: { hydrants: 'wet' }`. The build then gives the thing called
## `hydrant` another shape, and the work on it has other words, parts and one more step.

const KINDS := {
	"hydrant_hit": ["Hydrant knocked over", ["A car took out the hydrant. There's a geyser in the street!", "Police dispatch: car against a hydrant, water forty feet up, nobody hurt."], 60, 1350, 0, "A vehicle had sheared the hydrant off at its bolts"],
	"hydrant_seat": ["Hydrant drips day and night", ["The hydrant on our corner never stops dripping. There's grass growing around it, and it hasn't rained since April."], 60, 520, 1, "The valve of one outlet was worn"],
	"leak": ["Missing water", ["The night flow in this district is up by ninety gallons a minute, and nobody has reported water.", "The meter reader hears hissing in this street, and it's dry as a bone."], 90, 2900, 2, "The dry ground had shrunk and pulled a joint of the main apart"],
}
const PARTS := {"flange_kit": ["Set of hydrant break-off bolts with a gasket", 145, 2], "hydrant_valve": ["Hydrant outlet valve", 128, 2]}
const GUIDE := ["Hydrants", "It never freezes here, so a hydrant stands full of water right up to its outlets, and each outlet has its own valve on the far side. You can open one outlet and leave the other alone. Knock one over, and it's a geyser until you close its valve in the street: nothing below stops the water. The bolts at its foot are hollow, so they snap and the pipe stays whole.\nBefore you take an outlet valve out, close the street valve and take a cap off to let the pressure go. Put a diffuser on before you flush, and close it slowly."]


static func here() -> bool:
	return Maps.here().get("water", {}).get("hydrants", "") == "wet"


static func fit(w: WaterTrade) -> void:
	w.parts = w.parts.merged(PARTS, true)
	w.guide = w.guide.map(func(q: Array) -> Array: return GUIDE if q[0] == "Hydrants" else q)
