class_name NightCast

## Who is in the building tonight.
##
## The ladder used to hand every map the same two jobs: one watcher became the
## value hunter, the next became a patroller, the rest stayed watchers. That is
## the same fight eight times with a bigger number on it. This table is the fix:
## one row per night, in order, and the row changes the *kind* of threat instead
## of its speed.
##
## The first entries fill the level's own monster bodies (their authored spawn
## points are kept); any entry past the level's count is spawned at run start from
## the same scene. Role ids mirror `Monster.Role`, because monster.gd is a scene
## script and cannot be referenced as a class here.

const WATCHER := 0
const LISTENER := 1
const COLLECTOR := 2
const STALKER := 3
const PATROLLER := 4
const BRUTE := 5
const SWARM := 6
const MIMIC := 7

const NAMES := {
	WATCHER: "watcher",
	LISTENER: "listener",
	COLLECTOR: "collector",
	STALKER: "stalker",
	PATROLLER: "patroller",
	BRUTE: "brute",
	SWARM: "swarm",
	MIMIC: "mimic",
}

## The eight nights, in order. Every row is a different set of senses:
##
##   1  sight, then sound                        learn the room
##   2  sight, then sound with a longer ear      learn to be quiet
##   3  + the value hunter                       learn what the carry costs
##   4  + the patroller and the brute            learn to read a lamp and a noise
##   5  + the swarm                              learn to stop standing in the open
##   6  + the mimic                              learn not to trust a silhouette
##   7  the three that punish a full haul        the measured-quota night
##   8  everything at once                       the last night
const DEFS := [
	[
		{"role": WATCHER, "name": "EYES", "color": Color(0.46, 0.20, 0.15)},
		{"role": LISTENER, "name": "EARS", "color": Color(0.24, 0.28, 0.26)},
	],
	[
		{"role": WATCHER, "name": "GLARE", "color": Color(0.30, 0.26, 0.34)},
		{"role": LISTENER, "name": "WHISPER", "color": Color(0.22, 0.30, 0.30)},
	],
	[
		{"role": WATCHER, "name": "THE WARDEN", "color": Color(0.48, 0.22, 0.14)},
		{"role": STALKER, "name": "THE CROOK", "color": Color(0.42, 0.34, 0.18)},
		{"role": LISTENER, "name": "THE WHISPER", "color": Color(0.22, 0.28, 0.26)},
	],
	[
		{"role": PATROLLER, "name": "PIPEWORK", "color": Color(0.30, 0.32, 0.36)},
		{"role": BRUTE, "name": "THE STOKER", "color": Color(0.34, 0.20, 0.14)},
		{"role": LISTENER, "name": "CLANK", "color": Color(0.26, 0.24, 0.22)},
	],
	[
		{"role": PATROLLER, "name": "THE NANNY", "color": Color(0.34, 0.26, 0.42)},
		{"role": BRUTE, "name": "MR. GRIN", "color": Color(0.30, 0.20, 0.22)},
		{"role": LISTENER, "name": "TINY TIM", "color": Color(0.26, 0.28, 0.24)},
		{"role": SWARM, "name": "THE CHOIR", "color": Color(0.26, 0.22, 0.18)},
		{"role": SWARM, "name": "THE CHOIR", "color": Color(0.26, 0.22, 0.18)},
	],
	[
		{"role": STALKER, "name": "THE PHARAOH", "color": Color(0.44, 0.34, 0.16), "look": 1},
		{"role": PATROLLER, "name": "THE MUMMY", "color": Color(0.34, 0.32, 0.26), "look": 1},
		{"role": BRUTE, "name": "SPHINX", "color": Color(0.40, 0.30, 0.16), "look": 1},
		{"role": LISTENER, "name": "THE WHISPER", "color": Color(0.26, 0.26, 0.22), "look": 1},
		{"role": MIMIC, "name": "TOMB KING", "color": Color(0.62, 0.46, 0.20), "look": 1},
	],
	[
		{"role": STALKER, "name": "THE DROWNED", "color": Color(0.24, 0.34, 0.32)},
		{"role": BRUTE, "name": "SILT", "color": Color(0.26, 0.28, 0.24)},
		{"role": MIMIC, "name": "THE DRIP", "color": Color(0.60, 0.44, 0.22)},
	],
	[
		{"role": LISTENER, "name": "THE ROOT", "color": Color(0.24, 0.30, 0.20)},
		{"role": BRUTE, "name": "THE HUSK", "color": Color(0.30, 0.26, 0.18)},
		{"role": MIMIC, "name": "UNDERSTUDY", "color": Color(0.62, 0.48, 0.20)},
		{"role": SWARM, "name": "THE SEEDLINGS", "color": Color(0.22, 0.26, 0.18)},
		{"role": SWARM, "name": "THE SEEDLINGS", "color": Color(0.22, 0.26, 0.18)},
	],
]

## How many bodies are loose when the run starts. One on the opening nights, so
## the first minute is a room you can learn; more once the map is known.
static func initial_active(night: int) -> int:
	if night >= 6:
		return 2
	if night >= 3:
		return 2
	return 1


static func cast_for(night: int) -> Array:
	var index := clampi(night, 0, DEFS.size() - 1)
	return (DEFS[index] as Array).duplicate(true)


## Endless floors have no night number, so the cast walks the same list by depth:
## cycle 1 is sight-and-sound, and by the middle cycles everything is in the room.
static func cast_for_depth(depth: int, count: int) -> Array:
	var pool: Array = []
	var stages := [
		[WATCHER, LISTENER],
		[WATCHER, LISTENER, STALKER],
		[PATROLLER, BRUTE, LISTENER],
		[BRUTE, SWARM, LISTENER],
		[STALKER, BRUTE, MIMIC],
		[PATROLLER, BRUTE, SWARM, MIMIC],
	]
	var stage: Array = stages[clampi(depth - 1, 0, stages.size() - 1)]
	var colors := {
		WATCHER: Color(0.42, 0.20, 0.16),
		LISTENER: Color(0.24, 0.28, 0.26),
		STALKER: Color(0.40, 0.32, 0.18),
		PATROLLER: Color(0.30, 0.32, 0.36),
		BRUTE: Color(0.32, 0.22, 0.16),
		SWARM: Color(0.26, 0.22, 0.18),
		MIMIC: Color(0.62, 0.46, 0.20),
	}
	var labels := {
		WATCHER: "A WATCHER", LISTENER: "A LISTENER", STALKER: "A HUNTER",
		PATROLLER: "A PATROL", BRUTE: "A BRUTE", SWARM: "A BROOD",
		MIMIC: "A DOUBLE",
	}
	for i in count:
		var role_id: int = int(stage[i % stage.size()])
		pool.append({
			"role": role_id,
			"name": str(labels.get(role_id, "SOMETHING")),
			"color": colors.get(role_id, Color(0.4, 0.2, 0.2)),
		})
	return pool


## One line per night for the docs and the probes: what is in the building.
static func summary(night: int) -> String:
	var parts: Array[String] = []
	for entry in cast_for(night):
		parts.append("%s(%s)" % [str(entry["name"]), str(NAMES.get(int(entry["role"]), "?"))])
	return ", ".join(parts)


static func body_count(night: int) -> int:
	return cast_for(night).size()
