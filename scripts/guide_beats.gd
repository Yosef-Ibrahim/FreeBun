class_name GuideBeats

## The words for the first night's seven hints.
##
## One row per thing a beginner has to know, in the order the night teaches it.
## The controls are not here: `key_prompts.gd` teaches those one key at a time,
## on screen, at the moment the key is needed.
## `first_run_guide.gd` owns *when* each row fires; this file owns only what it
## says. Arabic leads, because that is the player's language and the tone the
## story is written in; the English line under it keeps the hint readable next to
## a HUD that is still English.
##
## `key` is the id written to the save when the row has been said. A row is said
## once in the life of a profile and never again.

const BEATS := [
	{
		"key": "pad",
		"kicker": "THE PAD",
		"ar": "البساط الأخضر بيستلم اللي بتحمله، والكوتة هي اللي الليلة كلها بتتحسب بيها.",
		"en": "The green pad takes what you carry. The quota is what the whole night is measured by.",
	},
	{
		"key": "clock",
		"kicker": "THE CLOCK",
		"ar": "الوقت قرب يخلص. اللي يفضل جوّه بعد الصفر، مبيطلعش.",
		"en": "The clock is nearly out. Whoever is still inside at zero does not come out.",
	},
	{
		"key": "light",
		"kicker": "THE LIGHT",
		"ar": "F بيولّع الكشاف. النور بيوريك الطريق... وبيوريهم انت فين.",
		"en": "[F] switches the lamp. It shows you the way, and it shows them where you are.",
	},
	{
		"key": "weight",
		"kicker": "THE WEIGHT",
		"ar": "الشيل بيتمهل. والتقيل محتاج إيدين: شيله وواحد من الولاد هيمسك الناحية التانية.",
		"en": "Carrying slows you down. Heavy pieces need two hands: grab it and a buddy takes the other side.",
	},
	{
		"key": "buddies",
		"kicker": "YOUR BUDDIES",
		"ar": "الولاد بيشيلوا لوحدهم. Z ابعتهم لحاجة، X خلّيهم يستنّوا، V ناديهم عليك.",
		"en": "They fetch on their own. [Z] sends them to what you aim at, [X] holds them here, [V] calls them back.",
	},
	{
		"key": "noise",
		"kicker": "THEY HEAR YOU",
		"ar": "بيسمعوا. الجري والكلام صوت. الصناديق دي مخبأ: E وانت جوّه، محدش شايفك.",
		"en": "They hear you: running and talking make noise. Crates open into hiding spots - [E] inside, and they cannot see you.",
	},
	{
		"key": "return",
		"kicker": "THE HALL AND THE BOARD",
		"ar": "اللي تطلّعه مش بيروح هدر: كل ليلة تخلصها ليها رف في الردهة. ولوحة العقود في الهب بتدفع زيادة.",
		"en": "What you carry out is not wasted: every cleared night gets a shelf in the hall. The contract board in the hub pays extra.",
	},
]

static func def(key: String) -> Dictionary:
	for row in BEATS:
		if str(row["key"]) == key:
			return row
	return {}
