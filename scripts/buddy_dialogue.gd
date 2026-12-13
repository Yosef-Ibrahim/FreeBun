class_name BuddyDialogue

## Lightweight, offline conversation layer for Bolt and Rusty.
## `parse()` turns typed/recognized text into an existing buddy intent;
## `reply()` picks a personality-correct answer from the current situation.
## No network, no language model: predictable lines that always fit the state.

const BOLT_LINES := {
	"follow": ["Bolt: Right behind you, boss!", "Bolt: Coming! My legs are faster than my brain.", "Bolt: On your six!"],
	"stay": ["Bolt: Guarding this spot. Aggressively.", "Bolt: Staying put. I will look brave.", "Bolt: I'll hold here and practise my stance."],
	"fetch": ["Bolt: On it! Which shiny thing?", "Bolt: Fetching! I promise to be careful. Mostly.", "Bolt: Grabby mode engaged!"],
	"energy": ["Bolt: Take a spark! Try not to melt.", "Bolt: Here, one hand-off, straight from my coil.", "Bolt: Charging you up. Teamwork!"],
	"energy_busy": ["Bolt: I'm holding the other side! One sec.", "Bolt: Chasing a monster right now!", "Bolt: Busy! Ask me when this is over."],
	"energy_far": ["Bolt: Walk closer, I can't stretch my arms that far.", "Bolt: Come over here and I'll zap you."],
	"energy_low": ["Bolt: My own battery is low. Give me a minute.", "Bolt: I'm running on fumes here."],
	"energy_full": ["Bolt: You're fully charged already!", "Bolt: Save it, you're glowing."],
	"energy_cooldown": ["Bolt: I need a moment to spin up again.", "Bolt: Give my coil a breather."],
	"distract": ["Bolt: HEY UGLY! Over here!", "Bolt: Distraction time! Wish me luck.", "Bolt: I'll go wave at the horrible thing."],
	"hello": ["Bolt: Hey boss! Ready when you are.", "Bolt: Hello! I've been practising being useful.", "Bolt: Hi! I counted the boxes. Twice."],
	"joke": ["Bolt: Why did the box cross the room? To get to the other pad!", "Bolt: I told the monster a joke. It honked. Tough crowd.", "Bolt: My favourite food is batteries. Crunchy."],
	"thanks": ["Bolt: Any time, boss!", "Bolt: That's what the union card is for.", "Bolt: Team FreeBun!"],
	"unknown": ["Bolt: I only understood 'come', 'stay', 'fetch', 'energy', 'distract' and 'regroup'.", "Bolt: Say that again? My ears are decorative.", "Bolt: Too many words. Try 'Bolt, come here'."],
}

const RUSTY_LINES := {
	"follow": ["Rusty: Yeah, yeah. Following.", "Rusty: I'm behind you. Try not to trip.", "Rusty: Coming, but I'm not happy about it."],
	"stay": ["Rusty: Fine. Guarding. Don't blame me if something eats the boxes.", "Rusty: I'll stay. This spot is mine now.", "Rusty: Guard duty. Thrilling."],
	"fetch": ["Rusty: Which one? Point at it.", "Rusty: Fine, I'll drag it over.", "Rusty: Fetching. If it breaks, it was already broken."],
	"energy": ["Rusty: Here, hold still. Don't fry your bolts.", "Rusty: One spark. Don't waste it.", "Rusty: I'm lending you charge. You owe me."],
	"energy_busy": ["Rusty: Both hands on something heavy. Later.", "Rusty: Running from a monster. Obviously.", "Rusty: Not now. I'm doing the brave thing."],
	"energy_far": ["Rusty: Get over here first.", "Rusty: I'm not walking across the room to zap you."],
	"energy_low": ["Rusty: I'm low too. We're both doomed.", "Rusty: My coil needs a break."],
	"energy_full": ["Rusty: You're full. Calm down.", "Rusty: Nothing to give. You're glowing."],
	"energy_cooldown": ["Rusty: Give me a second, I'm not a generator.", "Rusty: Recharging my patience too."],
	"distract": ["Rusty: Great. I'll go be bait.", "Rusty: Fine, I'll shout at it. Again.", "Rusty: If I die, keep my antenna."],
	"hello": ["Rusty: What.", "Rusty: Hello. Happy now?", "Rusty: Oh good, you're still alive."],
	"joke": ["Rusty: Knock knock. Who's there. Not you, apparently.", "Rusty: My joke is that we do this for money.", "Rusty: The monster laughed. That's worse."],
	"thanks": ["Rusty: Sure. Don't mention it. Ever.", "Rusty: Whatever. Buy me a battery.", "Rusty: I know. I'm great."],
	"unknown": ["Rusty: Try: come, stay, fetch, energy, distract, regroup.", "Rusty: That's not a command. That's a poem.", "Rusty: Say it simpler."],
}

const INTENTS := ["follow", "stay", "fetch", "energy", "distract", "regroup", "hello", "joke", "thanks"]

## `text` -> {intent, buddy}. buddy is 0 (Bolt), 1 (Rusty) or -1 (whoever).
static func parse(text: String) -> Dictionary:
	var t := text.to_lower().strip_edges()
	var buddy := -1
	if t.contains("bolt"):
		buddy = 0
	elif t.contains("rusty"):
		buddy = 1
	var intent := "unknown"
	if _has_any(t, ["energy", "charge", "spark", "battery", "power", "zap", "recharge"]):
		intent = "energy"
	elif _has_any(t, ["stay", "wait", "guard", "hold this", "hold here", "stop"]):
		intent = "stay"
	elif _has_any(t, ["fetch", "grab", "pick up", "pickup", "carry", "bring", "help me carry"]):
		intent = "fetch"
	elif _has_any(t, ["distract", "lure", "annoy", "get its attention", "bait"]):
		intent = "distract"
	elif _has_any(t, ["regroup", "come", "follow", "follow me", "here", "back to me", "with me"]):
		intent = "follow"
	elif _has_any(t, ["joke", "funny", "story"]):
		intent = "joke"
	elif _has_any(t, ["thank", "thanks", "cheers"]):
		intent = "thanks"
	elif _has_any(t, ["hi", "hello", "hey", "you there"]):
		intent = "hello"
	return {"intent": intent, "buddy": buddy}

static func _has_any(text: String, needles: Array) -> bool:
	for n in needles:
		if text.contains(str(n)):
			return true
	return false

## `context` keys (all optional): busy, distance, energy, can_give, cooldown,
## energy_full. Returns a line that already starts with the buddy's name.
static func reply(buddy_index: int, intent: String, context: Dictionary) -> String:
	var rust := buddy_index == 1
	var pool: Dictionary = RUSTY_LINES if rust else BOLT_LINES
	var key := intent
	if intent == "regroup":
		key = "follow"
	if intent == "energy":
		if bool(context.get("busy", false)):
			key = "energy_busy"
		elif float(context.get("distance", 0.0)) > float(context.get("range", 4.5)):
			key = "energy_far"
		elif bool(context.get("energy_full", false)):
			key = "energy_full"
		elif bool(context.get("cooldown", false)):
			key = "energy_cooldown"
		elif not bool(context.get("can_give", false)):
			key = "energy_low"
	if not pool.has(key):
		key = "unknown"
	var lines: Array = pool[key]
	return str(lines[randi() % lines.size()])

static func hint_text() -> String:
	return "Try: \"Bolt, come here\"  ·  \"Rusty, give me energy\"  ·  \"stay here\"  ·  \"fetch this\"  ·  \"distract it\""
