class_name MedicKit
extends RefCounted
## What the ambulance crew knows and carries: the calls, how each condition goes, what may be done about it by the
## standing orders, what to ask, and the pages of the guide. All of it is a game's own simple version. It is not
## medical training.

const WOMEN := ["Ada", "Beth", "Carla", "Dolores", "Edith", "Farah", "Gwen", "Hana", "Ines", "Joan", "Leona", "Marisol", "Nadia", "Opal", "Ruth", "Tamsin"]
const MEN := ["Amos", "Bertrand", "Cedric", "Desmond", "Elliot", "Felix", "Gordon", "Hector", "Isaac", "Jonah", "Kenji", "Lamar", "Milo", "Omar", "Pascal", "Walter"]
const LAST := ["Abernall", "Brackett", "Corvane", "Dunmere", "Eastlow", "Fennick", "Garrowby", "Hollis", "Ivory", "Jessup", "Kettering", "Lowden", "Marchetti", "Novask", "Orlend", "Pellam", "Quarles", "Rendell", "Sowerby", "Tolland"]

## kind: [title, what the caller says, minutes allowed, pay, level, the working diagnosis]
const KINDS := {
	"chest": ["Chest pain", ["My chest hurts. It feels like somebody is standing on it.", "{He} went gray and sat down. {He} says {his} chest is tight."], 40, 420, 0, "Heart attack"],
	"asthma": ["Trouble breathing", ["{He} can't catch {his} breath. {His} inhaler ran out.", "{He}'s wheezing and {he} can hardly talk."], 40, 330, 0, "Asthma attack"],
	"sugar": ["Diabetic emergency", ["{He}'s diabetic and {he}'s talking nonsense. {He}'s all sweaty.", "{He} took {his} insulin and then never had lunch. {He}'s not {him}self."], 35, 300, 0, "Low blood sugar"],
	"fall": ["Fall", ["I slipped on the step. My ankle went the wrong way and I can't stand on it.", "{He} fell off the curb. {His} ankle is swelling up."], 40, 280, 0, "Broken ankle"],
	"lift": ["Help getting up", ["I'm not hurt. I just can't get up off the floor.", "My neighbor slid out of {his} chair. {He} says {he}'s fine, but I can't lift {him}."], 35, 160, 0, "Not hurt, needed a hand up"],
	"allergy": ["Allergic reaction", ["{He} ate something with nuts in it. {His} lips are swelling.", "{He} got stung and now {he} has hives and {he}'s wheezing."], 35, 430, 1, "Severe allergic reaction"],
	"worker": ["Worker hurt", ["One of our crew cut {his} arm on a sheet of steel. It won't stop bleeding.", "We have a cut hand and arm here in the yard. There's a towel on it, but it's soaking through."], 40, 380, 1, "Deep cut, bleeding"],
	"heat": ["Overcome by the heat", ["{He} was out in the sun all afternoon and now {he}'s confused.", "{He} stopped sweating and sat down on the sidewalk. {He}'s burning hot."], 40, 350, 1, "Heat stroke"],
	"cold": ["Overcome by the cold", ["There's somebody by the crossing. {He}'s shivering and {he} can't tell me {his} name.", "{He}'s been outside all night. {He}'s ice cold."], 40, 350, 1, "Hypothermia"],
	"crash": ["Crash with injuries", ["Two cars. One driver is holding {his} neck and {his} leg is hurt.", "There's been a crash. Somebody's hurt, they can't get up."], 40, 460, 1, "Neck pain and a broken lower leg"],
	"standby": ["Fire standby", ["The engine company asks for an ambulance to stand by, and to look over one of the crew."], 40, 260, 1, "Hot and worn out from the work"],
	"stroke": ["Possible stroke", ["{His} face is drooping on one side and I can't understand {him}.", "{He} dropped {his} cup and {he} can't lift that arm."], 32, 480, 2, "Stroke"],
	"overdose": ["Not waking up", ["I can't wake {him}. {He}'s hardly breathing.", "{He}'s slumped over and {his} lips are blue. I think {he} took something."], 35, 470, 2, "Opioid overdose"],
	"arrest": ["Not breathing", ["{He} just went down! {He}'s not breathing!", "{He} collapsed. I don't think {he} has a pulse. Please hurry."], 40, 650, 2, "Cardiac arrest"],
	"rig": ["Rig check", ["Start of the shift. Go through the ambulance before the first call."], 15, 60, 0, "Start of shift"],
}
## Which could be taken for each other.
const ALIKE := [["chest", "asthma", "allergy", "stroke"], ["sugar", "stroke", "overdose", "heat"], ["fall", "crash", "worker", "lift"], ["cold", "sugar", "stroke", "overdose"], ["arrest", "overdose", "sugar", "stroke"], ["allergy", "asthma", "chest", "heat"], ["standby", "heat", "asthma", "chest"]]

## How each one goes. s: how bad at first; worse: how fast it grows, a minute; worst: the numbers at the very worst;
## fx: treatment -> [change a minute, minutes until it works]; harm: what a wrong one does at once; needs: groups of
## which one is wanted; okay: allowed, but not asked for; exam: checks that find it; gear: bags to bring; go: where
## they should end up, the best first; tell: whom the hospital should have ready; pri: how fast to come.
const CONDITIONS := {
	"chest": {"s": 0.5, "worse": 0.015, "floor": 0.3, "age": [48, 82], "breath": true, "worst": {"hr": 116.0, "sys": 92.0, "dia": 58.0, "rr": 27.0, "spo2": 89.0, "pain": 9.5, "awake": 0.75},
		"fx": {"aspirin": [-0.03, 3.0], "oxygen": [-0.01, 2.0]}, "harm": {"epi": 0.18, "neb": 0.05}, "needs": [["sit_up"], ["aspirin"]], "okay": ["iv"], "exam": ["twelve"], "gear": ["airway", "monitor", "drugs"], "go": ["hot"], "tell": "heart", "pri": 1, "pose": "sit", "where": ["house", "inside"]},
	"asthma": {"s": 0.6, "worse": 0.03, "floor": 0.12, "age": [19, 58], "breath": true, "worst": {"hr": 134.0, "sys": 142.0, "rr": 37.0, "spo2": 83.0, "awake": 0.6},
		"fx": {"neb": [-0.15, 1.5], "oxygen": [-0.02, 1.0], "sit_up": [-0.01, 0.5], "epi": [-0.05, 1.5]}, "harm": {"flat": 0.08}, "needs": [["sit_up"], ["neb"]], "okay": ["iv"], "exam": ["breathing"], "gear": ["airway", "monitor", "drugs"], "go": ["cold", "hot"], "tell": "none", "pri": 1, "pose": "sit", "where": ["house", "inside"]},
	"sugar": {"s": 0.55, "worse": 0.02, "floor": 0.0, "age": [24, 76], "worst": {"hr": 118.0, "sys": 138.0, "rr": 20.0, "sugar": -5.0, "awake": 0.12},
		"fx": {"glucose": [-0.16, 1.5], "dextrose": [-0.35, 0.6]}, "harm": {}, "needs": [["glucose", "dextrose"]], "okay": ["snack", "sit_up"], "exam": ["sugar"], "gear": ["monitor", "drugs"], "go": ["release", "cold"], "tell": "none", "pri": 2, "pose": "sit", "where": ["house", "inside"]},
	"fall": {"s": 0.45, "worse": 0.004, "floor": 0.15, "age": [31, 84], "worst": {"hr": 118.0, "sys": 152.0, "rr": 23.0, "pain": 10.0},
		"fx": {"splint": [-0.05, 0.8], "cold": [-0.02, 2.0]}, "harm": {"stand": 0.2}, "needs": [["splint"]], "okay": ["cold", "sit_up", "blanket"], "exam": ["look"], "gear": ["monitor", "splints"], "go": ["cold"], "tell": "none", "pri": 2, "pose": "sit", "where": ["house", "street"]},
	"lift": {"s": 0.0, "worse": 0.0, "age": [68, 91], "worst": {}, "fx": {}, "harm": {}, "needs": [["stand"]], "okay": ["blanket"], "exam": ["look"], "gear": ["monitor"], "go": ["release"], "tell": "none", "pri": 3, "pose": "ground", "where": ["house"]},
	"allergy": {"s": 0.6, "worse": 0.05, "floor": 0.12, "age": [19, 61], "breath": true, "worst": {"hr": 142.0, "sys": 74.0, "dia": 42.0, "rr": 34.0, "spo2": 85.0, "awake": 0.45},
		"fx": {"epi": [-0.2, 1.2], "oxygen": [-0.01, 1.0], "iv": [-0.01, 3.0]}, "harm": {}, "needs": [["epi"]], "okay": ["iv", "neb", "sit_up", "flat"], "exam": ["look"], "gear": ["airway", "monitor", "drugs"], "go": ["hot"], "tell": "none", "pri": 1, "pose": "sit", "where": ["inside", "house"]},
	"worker": {"s": 0.35, "worse": 0.035, "floor": 0.18, "bleeds": true, "age": [22, 61], "worst": {"hr": 138.0, "sys": 78.0, "dia": 46.0, "rr": 28.0, "spo2": 95.0, "pain": 8.0, "awake": 0.5},
		"fx": {"dressing": [-0.06, 0.4], "iv": [-0.01, 3.0]}, "harm": {}, "needs": [["dressing"]], "okay": ["iv", "blanket", "flat"], "exam": ["look"], "gear": ["monitor", "splints"], "go": ["cold", "hot"], "tell": "none", "pri": 2, "pose": "sit", "where": ["yard"]},
	"heat": {"s": 0.6, "worse": 0.02, "floor": 0.15, "age": [26, 80], "worst": {"hr": 146.0, "sys": 90.0, "dia": 52.0, "rr": 29.0, "temp": 107.5, "awake": 0.3},
		"fx": {"cool": [-0.12, 1.5], "iv": [-0.02, 3.0]}, "harm": {"blanket": 0.12}, "needs": [["cool"]], "okay": ["iv", "flat", "cold"], "exam": ["temp"], "gear": ["monitor", "drugs", "splints"], "go": ["hot"], "tell": "none", "pri": 1, "pose": "sit", "where": ["street"]},
	"cold": {"s": 0.55, "worse": 0.01, "floor": 0.2, "age": [28, 77], "worst": {"hr": 40.0, "sys": 88.0, "dia": 54.0, "rr": 8.0, "spo2": 94.0, "temp": 84.0, "awake": 0.2},
		"fx": {"blanket": [-0.07, 2.0]}, "harm": {"cool": 0.2, "cold": 0.1}, "needs": [["blanket"]], "okay": ["iv", "flat"], "exam": ["temp"], "gear": ["monitor", "splints"], "go": ["cold", "hot"], "tell": "none", "pri": 2, "pose": "sit", "where": ["street"]},
	"crash": {"s": 0.45, "worse": 0.01, "floor": 0.22, "age": [19, 72], "worst": {"hr": 128.0, "sys": 100.0, "dia": 62.0, "rr": 26.0, "spo2": 95.0, "pain": 10.0, "awake": 0.8},
		"fx": {"splint": [-0.05, 0.8], "collar": [-0.02, 0.5]}, "harm": {"stand": 0.25, "sit_up": 0.05}, "needs": [["collar"], ["splint"]], "okay": ["iv", "blanket", "cold", "flat"], "exam": ["look"], "gear": ["monitor", "splints"], "go": ["hot", "cold"], "tell": "trauma", "pri": 1, "pose": "ground", "where": ["crash"], "neck": true},
	"standby": {"s": 0.3, "worse": 0.0, "floor": 0.02, "age": [22, 54], "worst": {"hr": 172.0, "sys": 156.0, "rr": 32.0, "temp": 102.5},
		"fx": {"snack": [-0.05, 1.0], "cool": [-0.06, 1.0]}, "harm": {}, "needs": [["snack"]], "okay": ["cool", "sit_up"], "exam": ["temp"], "gear": ["monitor", "drugs", "splints"], "go": ["release"], "tell": "none", "pri": 2, "pose": "sit", "where": ["lot"]},
	"stroke": {"s": 0.55, "worse": 0.008, "floor": 0.5, "age": [55, 86], "rhythm": "afib", "worst": {"hr": 104.0, "sys": 212.0, "dia": 118.0, "rr": 19.0, "spo2": 95.0, "awake": 0.45},
		"fx": {}, "harm": {"aspirin": 0.1, "glucose": 0.04, "dextrose": 0.05, "epi": 0.15}, "needs": [], "okay": ["iv", "sit_up"], "exam": ["sugar", "fast"], "gear": ["airway", "monitor"], "go": ["hot"], "tell": "stroke", "pri": 1, "pose": "sit", "where": ["house", "inside"]},
	"overdose": {"s": 0.8, "worse": 0.02, "floor": 0.1, "age": [21, 57], "worst": {"hr": 54.0, "sys": 92.0, "dia": 54.0, "rr": 1.0, "spo2": 72.0, "awake": 0.0},
		"fx": {"naloxone": [-0.3, 0.8]}, "harm": {}, "needs": [["naloxone"], ["bvm"]], "okay": ["iv", "flat"], "exam": ["breathing"], "gear": ["airway", "monitor", "drugs"], "go": ["cold", "hot"], "tell": "none", "pri": 1, "pose": "lie", "where": ["street", "house"]},
	"arrest": {"s": 0.6, "stopped": true, "rhythm": "vf", "worse": 0.0, "age": [46, 79], "worst": {}, "fx": {}, "harm": {}, "needs": [["cpr"], ["pads"], ["bvm"]], "okay": ["epi", "iv", "flat"], "exam": ["pulse"], "gear": ["airway", "monitor", "drugs"], "go": ["hot"], "tell": "heart", "pri": 1, "pose": "lie", "where": ["house", "inside"]},
}

## What the ambulance carries: [name, price, how many].
const PARTS := {
	"o2_mask": ["Oxygen mask", 4, 6], "bvm": ["Bag-valve mask", 22, 2], "neb": ["Nebulizer kit", 6, 4], "aspirin": ["Chewable aspirin", 1, 8], "epi": ["Epinephrine auto-injector", 180, 2],
	"glucose": ["Glucose gel", 5, 4], "dextrose": ["Dextrose, for the vein", 14, 3], "naloxone": ["Naloxone nasal spray", 40, 3], "iv": ["IV set and fluid", 12, 4], "splint": ["Splint and wrap", 9, 4],
	"dressing": ["Pressure dressing", 7, 4], "collar": ["Neck collar", 11, 3], "blanket": ["Warming blanket", 8, 3], "cold": ["Cold packs", 3, 8], "pads": ["Defibrillator pads", 45, 2],
	"snack": ["Juice and crackers", 2, 6], "strip": ["Blood sugar strip", 1, 10], "sheet": ["Clean stretcher sheet", 2, 6],
}
## Where each thing lives in the ambulance: cupboard -> [name, what is in it].
const CUPBOARDS := {
	"air": ["Airway and oxygen", ["o2_mask", "bvm", "neb"]], "drugs": ["Drug box", ["aspirin", "epi", "glucose", "dextrose", "naloxone", "iv", "snack"]], "monitor": ["Cardiac monitor", ["pads", "strip"]],
	"trauma": ["Splints and dressings", ["splint", "dressing", "collar", "cold"]], "linen": ["Blankets and sheets", ["blanket", "sheet"]],
}
## The bags that are carried to a patient.
const GEAR := {"airway": "airway bag and oxygen", "monitor": "cardiac monitor", "drugs": "drug box", "splints": "splint bag"}

## treatment: [what the button says, the part it uses, the bag it is in, what is said when it is done, seconds it takes, the dose line of the card]
const TREAT := {
	"oxygen": ["Give oxygen", "o2_mask", "airway", "The mask is on and the bag fills. Oxygen is flowing.", 12, "Mask, until the oxygen reads 94% or better"],
	"bvm": ["Breathe for them with the bag", "bvm", "airway", "Your partner squeezes the bag, slow and even.", 15, "One squeeze every 6 seconds"],
	"sit_up": ["Help them sit up", "", "", "They lean back, sitting up. It is easier to breathe that way.", 8, "For chest pain and trouble breathing"],
	"flat": ["Lay them flat", "", "", "They lie flat.", 8, "For low blood pressure"],
	"aspirin": ["Give aspirin to chew", "aspirin", "drugs", "They chew the aspirin.", 12, "4 small tablets, chewed, once"],
	"neb": ["Start a nebulizer", "neb", "airway", "The mist starts. It works in a minute or two.", 18, "One treatment, may be repeated"],
	"epi": ["Give epinephrine", "epi", "drugs", "The injector clicks. Hold it, count, and rub the spot.", 12, "One auto-injector, outer thigh, once"],
	"glucose": ["Give glucose gel", "glucose", "drugs", "They swallow the gel. Give it a few minutes.", 15, "One tube, only if they can swallow"],
	"dextrose": ["Give dextrose in a vein", "dextrose", "drugs", "The line is in and the dextrose goes in slowly.", 30, "One bag, when they cannot swallow"],
	"naloxone": ["Give naloxone", "naloxone", "drugs", "One spray. Keep breathing for them while it works.", 10, "One spray, repeat after 3 minutes if needed"],
	"iv": ["Start an IV with fluid", "iv", "drugs", "The line is in and the fluid is running.", 30, "One bag, for low blood pressure"],
	"splint": ["Splint it", "splint", "splints", "The splint is on. You check the toes are warm before and after.", 30, "Joint above and joint below"],
	"dressing": ["Pressure dressing", "dressing", "splints", "Firm pressure, and a tight wrap. The bleeding stops.", 20, "Press first, then wrap"],
	"collar": ["Hold the neck still and fit a collar", "collar", "splints", "Your partner holds the head still while the collar goes on.", 25, "Before anybody moves them"],
	"cold": ["Cold pack on the injury", "cold", "splints", "The cold pack is on.", 8, "20 minutes, over a cloth"],
	"cool": ["Cool them down", "cold", "splints", "Cold packs at the neck, armpits and groin, and the windows open.", 20, "Until they are under 102 °F"],
	"blanket": ["Warm them up", "blanket", "splints", "Wet jacket off, warm blanket around them. Gently.", 15, "Handle gently"],
	"snack": ["Give them something to drink and eat", "snack", "drugs", "They sip it slowly.", 15, "Only if they are wide awake"],
	"stand": ["Help them up", "", "", "Bend your knees, on three. They are up, and steady on their feet.", 15, "Only when nothing hurts"],
	"pads": ["Put the pads on", "pads", "monitor", "The pads are on the chest. The monitor looks at the rhythm.", 12, "One on the right, one on the left side"],
}
## What can't wait for questions and vital signs: severe bleeding, a throat that closes, somebody who hardly breathes.
const AT_ONCE := {"worker": "dressing", "allergy": "epi", "overdose": "bvm"}
const SOON := 75.0                   # seconds of checks and questions before it
## measurement: [what the button says, the name on the record, the part it uses, seconds]
const MEASURE := {"rhythm": ["Put the leads on", "Heart rhythm", "", 12], "bp": ["Take the blood pressure", "Blood pressure", "", 15], "spo2": ["Clip on the finger probe", "Oxygen", "", 5], "breaths": ["Count the breathing", "Breathing", "", 10], "sugar": ["Check the blood sugar", "Blood sugar", "strip", 15], "temp": ["Take the temperature", "Temperature", "", 6]}
const FIRST := ["rhythm", "bp", "spo2", "breaths"]      # the vital signs everybody gets

const ASK := {"what": "What happened?", "where": "Where does it hurt?", "when": "When did it start?", "allergies": "Are you allergic to anything?", "medicines": "What medicines do you take?", "history": "Any health problems?", "eaten": "When did you last eat?"}
## Answers. Those of a condition come before the plain ones.
const SAYS := {
	"": {"what": "I'm not sure. I just don't feel right.", "where": "Nowhere really.", "when": "Maybe half an hour ago.", "allergies": "Not that I know of.", "medicines": "Only a vitamin.", "history": "Nothing much.", "eaten": "I had breakfast."},
	"chest": {"what": "I was carrying the groceries in and my chest went tight.", "where": "Right here in the middle, and down my left arm.", "when": "About forty minutes. It hasn't let up.", "medicines": "One for blood pressure.", "history": "High blood pressure. My father had heart trouble."},
	"asthma": {"what": "Can't... get... my breath.", "where": "My chest. It's just tight.", "when": "An hour. Getting worse.", "medicines": "An inhaler. It's empty.", "history": "Asthma, since school.", "allergies": "Cats. My friend has a cat."},
	"sugar": {"what": "I'm fine. Is it Tuesday?", "where": "Nothing hurts. I'm so hungry.", "when": "What? I don't know.", "medicines": "Insulin. I took it this morning.", "history": "Diabetes, for years.", "eaten": "I think I skipped lunch."},
	"fall": {"what": "My foot turned under me on the step. I didn't hit my head.", "where": "My ankle. Just the ankle.", "when": "Fifteen minutes ago.", "history": "Nothing. I walk every day."},
	"lift": {"what": "I slid down off the chair. I didn't fall, and I didn't hit anything.", "where": "Nothing hurts but my pride.", "when": "Ten minutes, maybe.", "history": "Bad knees."},
	"allergy": {"what": "I had a cookie. Then my mouth started to itch.", "where": "My throat feels tight.", "when": "Ten minutes ago.", "allergies": "Nuts. I didn't know it had nuts!", "history": "This happened once before.", "eaten": "Just now. The cookie."},
	"worker": {"what": "A sheet of steel slipped and caught my arm.", "where": "My forearm. It keeps bleeding.", "when": "Just before we called.", "history": "I'm healthy.", "medicines": "Nothing."},
	"heat": {"what": "So hot. I was working outside.", "where": "My head is pounding.", "when": "I don't know. It's too bright.", "eaten": "I haven't had anything to drink all day."},
	"cold": {"what": "I missed the last bus. I walked.", "where": "I can't feel my hands.", "when": "Last night.", "eaten": "Yesterday."},
	"crash": {"what": "They hit us. I was wearing my belt.", "where": "My neck, and my lower leg.", "when": "It just happened."},
	"standby": {"what": "I'm all right, just beat. Two bottles of air, up and down the stairs.", "where": "Nowhere. I'm hot.", "when": "Since the second trip in.", "eaten": "Coffee."},
	"stroke": {"what": "Words... won't... come right.", "where": "No. Arm. Heavy.", "when": "The family says {he} was fine at the top of the hour.", "medicines": "A blood pressure pill, and something for the heart.", "history": "An uneven heartbeat."},
	"overdose": {"what": "I found {him} like this. There were pills on the table.", "where": "{He} can't tell you.", "when": "I last talked to {him} an hour ago.", "medicines": "Strong pain pills, from an old back injury.", "history": "{He} hurt {his} back last year."},
	"arrest": {"what": "{He} grabbed the chair and just went down.", "where": "{He} can't answer.", "when": "I called right away. Four or five minutes.", "history": "{He} has had a heart attack before.", "medicines": "Heart pills."},
}
## What a look or a touch finds. "" is for anybody.
const FINDS := {
	"airway": {"": "The airway is clear.", "allergy": "The lips and tongue are swollen. Air still gets past.", "arrest": "The airway is clear once the head is tilted back.", "overdose": "The tongue is in the way. Tilting the head back opens it."},
	"breathing": {"": "Breathing evenly.", "chest": "Breathing fast and shallow.", "asthma": "Wheezing on both sides, and working hard for each breath.", "allergy": "Fast, with a wheeze.", "overdose": "Slow and very shallow, a breath every ten seconds or more.", "arrest": "Not breathing.", "heat": "Fast breathing.", "cold": "Slow breathing.", "crash": "Fast, but even on both sides."},
	"pulse": {"": "A strong, regular pulse at the wrist.", "chest": "A fast, weak pulse. The skin is cool and damp.", "allergy": "Fast and thready.", "stroke": "The pulse is uneven.", "worker": "A fast pulse. The skin is pale.", "sugar": "A quick pulse. The skin is cool and sweaty.", "heat": "Racing. The skin is hot and dry.", "cold": "Slow and hard to find. The skin is ice cold.", "overdose": "Slow, but it is there.", "arrest": "No pulse. Start compressions."},
	"look": {"": "Nothing else to find, head to toe.", "fall": "The ankle is swollen and crooked. The toes are warm and they can feel them.", "crash": "Sore along the back of the neck, and the lower leg is swollen. They can feel and move their feet.", "worker": "One deep cut on the forearm, under a soaked towel. They can move every finger.", "allergy": "Hives on the arms and chest.", "lift": "No bruises, nothing sore, hips and wrists fine.", "overdose": "Very small pupils.", "sugar": "A diabetic's bracelet on the wrist."},
	"fast": {"": "They smile evenly, hold both arms up and speak clearly.", "stroke": "One side of the smile droops, one arm drifts down, and the words are slurred."},
	"twelve": {"": "Nothing on the 12-lead points to a heart attack.", "chest": "The 12-lead shows raised ST segments across the front of the heart. That is a heart attack."},
}
const TEAMS := {"heart": "Heart team", "stroke": "Stroke team", "trauma": "Trauma team", "none": "No special team"}

const LESSONS := {
	"medic_rig": ["Check the ambulance", "Find out what is missing before a patient needs it.", "rig"], "medic_chest": ["Your first call: chest pain", "From the call to the hospital door, step by step.", "chest"], "medic_sugar": ["Low blood sugar", "One number explains it, and a small tube fixes it.", "sugar"],
	"medic_crash": ["A crash", "Traffic first, then the neck, then the leg.", "crash"], "medic_arrest": ["A heart that has stopped", "Compressions, a shock with everybody clear, and compressions again.", "arrest"],
}
const TELLS := {
	"chest": "Tight pain that spreads to the arm, cool damp skin, and raised ST segments on the 12-lead.", "asthma": "A wheeze on both sides, known asthma and an empty inhaler.", "sugar": "Insulin, no lunch, and a blood sugar under 60.",
	"fall": "One swollen, crooked ankle after a slip, and nothing else.", "lift": "Nothing hurts, and every number is normal.", "allergy": "Hives, swollen lips and a wheeze minutes after eating.", "worker": "One deep cut, and a pulse that climbs while it bleeds.",
	"heat": "Hot, dry skin, confusion, and a temperature over 103.", "cold": "Cold skin, a slow pulse, and a temperature under 93.", "crash": "A sore neck and a swollen lower leg after a hard hit.", "standby": "Hot and tired after hard work, wide awake, and better with a drink.",
	"stroke": "A drooping face, a weak arm, slurred words, and a normal blood sugar.", "overdose": "Very slow breathing and tiny pupils, and strong pain pills near by.", "arrest": "No breathing and no pulse.",
}


## A bag's name as the first words of a line.
static func bag_name(g: String) -> String:
	var s: String = GEAR[g]
	return s[0].to_upper() + s.substr(1)


static func guide() -> Array:
	return [
		["Standing orders: please read", "These orders are the game's own. They're kept simple so they can be played, and they aren't medical training. If somebody near you needs help, call your local emergency number."],
		["Stuck?", "Press {coach} on any call and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone.\n\"Skip the drive\" on the Jobs page takes you there. The bags are behind the doors of the ambulance, and what you use up is in the cupboards inside. {down} climbs out of the back.\nWith a patient, {keys} opens your bag and {meter} is the monitor. {hands} is your hands.\nThe hospital is on the Jobs page, and under Calls on your phone ({phone}).\nIf you can't get out of a spot, press Esc and choose \"Put me back by the ambulance\"."],
		["Every call", "1. Is the scene safe? Look before you walk in, and put gloves on.\n2. Airway, breathing, pulse. Fix what's wrong there before anything else.\n3. Ask what happened. Three good questions find most of it.\n4. Vital signs: heart rhythm, blood pressure, oxygen, breathing. Measure them again after you treat.\n5. Decide what it is, treat it by the orders below, then decide: hospital or home."],
		["Oxygen", "Give oxygen when it reads under 94%. At 94% or more it doesn't help anybody. If they're hardly breathing at all, a mask won't help: breathe for them with the bag."],
		["Chest pain", "Sit them up. Aspirin to chew, 4 small tablets, once. Take a 12-lead: raised ST segments mean a heart attack. Tell %s to have the heart team ready, and go with lights and siren." % MedicTrade.hospital()],
		["Trouble breathing", "Sit them up, never flat. A wheeze and known asthma: start the nebulizer. It works in a minute or two. Then the hospital, without the siren if they're better."],
		["Allergic reaction", "Hives with a swollen face, a wheeze or a low blood pressure is a severe one. Epinephrine, one auto-injector in the outer thigh, right away. It can come back when it wears off, so they always go to the hospital."],
		["Low blood sugar", "Under 70 is low. If they're awake enough to swallow: glucose gel, one tube. If not, never put anything in the mouth: dextrose in a vein. Once they're wide awake, over 70 and have eaten, they can stay home."],
		["Stroke", "Smile, both arms up, say a sentence. If any of the three is wrong, think stroke. Check the blood sugar, because low sugar looks the same. Find out when they were last well. Nothing in the box treats it, and aspirin can harm. Time is everything: lights and siren, stroke team ready."],
		["Overdose", "Very slow breathing and tiny pupils. Breathe for them with the bag, then naloxone, one spray. Take them in even if they wake up: it wears off before the pills do."],
		["Heart stopped", "No breathing and no pulse: compressions right away, hard and fast, and hardly ever stop. Pads on. If the monitor advises a shock, everybody lets go, then shock, then straight back to compressions for a minute and a half before you look again. Breathe for them with the bag. Nobody touches the patient when you shock."],
		["Injuries", "Press on bleeding, then wrap it tight. Splint a break as you find it, with the joints above and below. After a crash or a hard fall with a sore neck, hold the head still and fit a collar before anybody moves."],
		["Too hot, too cold", "Over 103 °F and confused is heat stroke: cool them now, cold packs and fluid. Under 95 °F: blanket, and gentle hands. Never mix those two up."],
		["Lights and siren", "{siren} in the cab goes from off to lights, to lights and siren. The emitter on the roof asks for the green at signals that have a detector, as the fire engines' do. A dark signal can't help you. Use them when minutes matter, and only then: most patients ride better without."],
		["The rig check", "Look through every cupboard, run the monitor's self-test and restock from the supply cart. Whatever is missing now is missing when somebody needs it."],
		["Standing by at a fire", "Firefighters come out hot and worn out. Look the one they send you over like any patient, and cool them down. Confused, or over 103 °F, is heat stroke."],
		["At the hospital", "Call ahead, so the right people are waiting. At the emergency entrance, roll the stretcher to the nurse and give your handover. Then clean the stretcher, put on a fresh sheet, restock from the cart, and file the patient care report."],
	]


## The one who treats: a uniform with no hat, so that nobody takes them for police.
static func crew(seed_: int) -> Human:
	var h := Human.make(seed_, "police")
	h.look.hat = ""
	h.look.top = Color.html(Maps.livery("medic_clothes", ["20404a"])[0])
	h.look.bottom = Color.html(Maps.livery("medic_clothes", ["", "1d2328"])[1])
	return h


static func finds(what: String, kind: String) -> String:
	return FINDS[what].get(kind, FINDS[what][""])


static func answer(what: String, kind: String, woman := false) -> String:
	return words(SAYS.get(kind, {}).get(what, SAYS[""][what]), woman)


## Words that go with who it is: {he}, {him}, {his}.
static func words(text: String, woman: bool) -> String:
	for q: Array in [["{He}", "He", "She"], ["{he}", "he", "she"], ["{him}", "him", "her"], ["{His}", "His", "Her"], ["{his}", "his", "her"]]:
		text = text.replace(q[0], q[2] if woman else q[1])
	return text
