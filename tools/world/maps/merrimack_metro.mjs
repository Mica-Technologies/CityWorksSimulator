// The metro of Merrimack Valley: two lines, their stations and the depot. Each line is a string of points it
// bends between, laid under the streets of the plan; tools/world/metro.mjs works out everything else.
// `f` holds the plan's own curves: nsX(road, z), ewZ(road, x) and railX(z).
export function metro({ NS, EW, nsX, ewZ, railX }) {
	const webster = EW[1], millCity = EW[6], belcourt = NS[6];
	const under = (road, x) => [x, ewZ(road, x)], down = (road, z) => [nsX(road, z), z];
	// The open stretch runs beside the railroad, on the river side of it.
	const beside = (z) => [railX(z) + 16, z];
	let corner = [1960, 2200];
	for (let k = 0; k < 12; k++) corner = [nsX(belcourt, corner[1]), ewZ(millCity, corner[0])];
	return {
		name: 'Spindle', agency: 'Spindle Rapid Transit', headway: 450,
		// What the operator's texts call the part where the power goes. See docs/maps.md for what else can be named here.
		texts: { power: 'south of the river' },
		// Stations with elevators, and which of their ways in has the one to the street: 1 right of the line, -1 left of it.
		// The others have no room for one without moving something.
		lifts: { belcourt: -1, union: -1, webster: 1, bridge: -1, loom: -1, valley: -1, canal: 1, quarry: 1, shuttle: 1, second: 1, canalw: 1, carder: 1, valleye: 1, turnpike: -1 },
		lines: [
			{
				id: 'warp', name: 'Warp Line', letter: 'A', color: '#c2304a',
				pts: [under(webster, 2190), under(webster, 1500), under(webster, 860), [0, -3300], [0, 900], [beside(1610)[0], 1610], beside(2350), beside(3300), beside(4000), beside(4720)],
				stations: [
					{ id: 'belcourt', name: 'Belcourt Road', near: [1960, -3370], street: 'Webster Street', kind: 'island', end: 'start' },
					{ id: 'union', name: 'Union Street', near: [960, -3300], street: 'Webster Street', kind: 'side' },
					{ id: 'webster', name: 'Webster Street', near: [0, -2890], street: 'Elm Street', kind: 'side' },
					{ id: 'bridge', name: 'Bridge Street', near: [0, -2140], street: 'Elm Street', kind: 'side' },
					{ id: 'lowell', name: 'Lowell Street', near: [0, -1190], street: 'Elm Street', kind: 'island' },
					{ id: 'loom', name: 'Loom Square', near: [0, -590], street: 'Elm Street', kind: 'side' },
					{ id: 'crossing', name: 'Granite Crossing', near: [0, 0], street: 'Elm Street', kind: 'island' },
					{ id: 'valley', name: 'Valley Street', near: [0, 610], street: 'Elm Street', kind: 'side' },
					{ id: 'canal', name: 'Canal Landing', near: beside(2030), street: 'Canal Street', kind: 'island', tight: true },
					{ id: 'brickyard', name: 'Brickyard', near: beside(2990), street: 'Canal Street', kind: 'island', open: true },
					{ id: 'coopers', name: 'Coopers Landing', near: beside(3620), street: 'Canal Street', kind: 'island', open: true },
					{ id: 'southbank', name: 'South Bank', near: beside(4290), street: 'Canal Street', kind: 'island', open: true, end: 'finish', yard: true },
				],
			},
			{
				id: 'weft', name: 'Weft Line', letter: 'B', color: '#1f8f95',
				pts: [[-4560, 0], [1960, 0], down(belcourt, 1200), corner, under(millCity, 2700), under(millCity, 3690)],
				stations: [
					{ id: 'quarry', name: 'Quarry Road', near: [-4330, 0], street: 'Granite Street', kind: 'island', end: 'start' },
					{ id: 'mast', name: 'Mast Road', near: [-3250, 0], street: 'Granite Street', kind: 'side' },
					{ id: 'shuttle', name: 'Shuttle Hill', near: [-2690, 0], street: 'Granite Street', kind: 'side' },
					{ id: 'second', name: 'Second Street', near: [-2090, 0], street: 'Granite Street', kind: 'island' },
					{ id: 'canalw', name: 'Canal Street', near: [-1400, 0], street: 'Granite Street', kind: 'side' },
					{ id: 'crossingw', name: 'Granite Crossing', near: [0, 0], street: 'Granite Street', kind: 'island', below: 'crossing' },
					{ id: 'unionsq', name: 'Union Square', near: [900, 0], street: 'Granite Street', kind: 'island' },
					{ id: 'carder', name: 'Carder Street', near: [1960, 480], street: 'Belcourt Road', kind: 'side' },
					{ id: 'valleye', name: 'Valley East', near: [1960, 1140], street: 'Belcourt Road', kind: 'side' },
					{ id: 'turnpike', name: 'Turnpike', near: [2430, 2230], street: 'Mill City Avenue', kind: 'side' },
					{ id: 'merchants', name: 'Merchants Way', near: [3450, 2210], street: 'Mill City Avenue', kind: 'island', end: 'finish' },
				],
			},
		],
	};
}
