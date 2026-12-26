// The first map's look: wooden houses, brick mills, maples and pines. How its lots are laid out is still in build.mjs, which is
// what `lots: null` means; so are its woods and its trees from far off.
import { NEWENGLAND, HOUSES } from '../prefabs.mjs';
import { smooth, noise } from '../util.mjs';

const wood = ([x, z], D) => D === 'rural' ? smooth(0.26, 0.36, noise(x / 210, z / 210, 33)) : D === 'suburb' ? smooth(0.42, 0.5, noise(x / 210, z / 210, 33)) * 0.8 : 0;
const town = (D) => D === 'downtown' ? 1 : D === 'mill' ? 0.7 : 0;

export default {
	id: 'newengland', prefabs: NEWENGLAND, homes: HOUSES,
	siding: [[0.8, 0.8, 0.77], [0.78, 0.74, 0.62], [0.42, 0.5, 0.56], [0.32, 0.38, 0.34], [0.55, 0.52, 0.46], [0.62, 0.57, 0.36], [0.3, 0.34, 0.4], [0.5, 0.18, 0.13], [0.7, 0.72, 0.72], [0.45, 0.4, 0.33]],
	shops: ['Granite State Pizza', 'Elm City Bakery', 'Quillfeather Books', 'Mill Yard Cafe', 'Mortar Row Pharmacy', 'Latchpin Hardware', 'Treadwick Tire', 'Lucky Noodle', 'Harbor Fish Fry', 'Corner Laundromat', 'Incisory Dental', 'Summit Insurance', 'Tandoor House', 'Olde Town Barber', 'Quick Lube', 'Union Credit', 'Sprinklewick Donuts', 'Pine Tree Realty', 'Stone Arch Tavern', 'Stitch & Sew', 'Squintwell Eye Care', 'Puffinmoor Vapor', 'Paws & Claws', 'Seven Stars Market', 'Cedar Florist', 'Kettlemoor Kitchen', 'City Music', 'Falcon Gym', 'Pho Palace', 'Groovemoor Records'],
	big: ['Homethistle', 'ValueBarn', 'Fair Basket', 'Gluepot Crafts', 'Big Lake Sports', 'Market Square', 'Sofamoor', 'Voltwhistle'],
	facades: [0, 1, 2, 3, 4, 5, 6], roof: (style) => style === 5 || style === 6 ? [0.52, 0.52, 0.5] : [0.17, 0.165, 0.16], fill: [0, 0, 1],
	tones: {},
	trees: { street: ['tree_maple_a', 'tree_maple_b', 'tree_oak', 'tree_maple_a'], wood: ['tree_maple_a', 'tree_maple_b', 'tree_oak', 'tree_pine', 'tree_birch', 'tree_pine', 'tree_oak'], town: ['tree_maple_a', 'tree_maple_b'] },
	resort: { low: 1, high: 2 }, site: [0.45, 0.25, 0.18],
	lots: null, inside: null, alley: ['bin'], avenue: null, wild: null, far: null, backdrop: null, walls: null,
	soil: (p, D) => [wood(p, D), town(D)], verge: () => [0, 0],
	overview: { town: [205, 198, 188], wood: [150, 173, 140], field: [186, 199, 165], suburb: [204, 212, 190], rest: [208, 206, 198] },
};
