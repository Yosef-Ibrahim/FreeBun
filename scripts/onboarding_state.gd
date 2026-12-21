class_name OnboardingState

## What the game remembers about teaching a player: the opening story and the
## first night's hints.
##
## Both live in their own sections of `user://save.cfg` (`[intro]` and `[guide]`)
## so this file is the only thing that reads or writes them. That keeps the
## save/load code that owns money, museum, crew and endless untouched, and every
## write loads the file first - exactly like `Settings.save()` - so a key another
## system owns can never be dropped.
##
## Migration rule: a save that already exists when this code first runs belongs
## to someone who has played. It gets every beat marked as seen, so nothing fires
## on a night that player has already reached, and its progress is never touched.
## The opening story is a separate key and still plays once for that save, because
## the person asked to see it.

const SAVE_PATH := "user://save.cfg"
const INTRO_SECTION := "intro"
const GUIDE_SECTION := "guide"

## Beat ids in teaching order. `guide_beats.gd` owns the words, this owns the
## memory of whether they were said.
const BEAT_IDS := ["pad", "clock", "light", "weight", "buddies", "noise", "return"]

## Decided once, on the first run of this build, and then never recomputed:
## true only for a profile that had never written a save before this launch.
static var _fresh := false
static var _loaded := false

static func _load() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	return cfg

## Runs before anything in this build writes the save, so "the file does not
## exist yet" is a truthful answer to "has this player ever launched the game".
static func begin() -> void:
	var cfg := _load()
	if not cfg.has_section(GUIDE_SECTION):
		var fresh := not FileAccess.file_exists(SAVE_PATH)
		cfg.set_value(GUIDE_SECTION, "fresh", fresh)
		cfg.set_value(GUIDE_SECTION, "dismissed", false)
		# An old save gets every beat marked seen: it has already played.
		cfg.set_value(GUIDE_SECTION, "seen",
			PackedStringArray() if fresh else PackedStringArray(BEAT_IDS))
		if not cfg.has_section(INTRO_SECTION):
			cfg.set_value(INTRO_SECTION, "seen", false)
		cfg.save(SAVE_PATH)
	_fresh = bool(cfg.get_value(GUIDE_SECTION, "fresh", false))
	_loaded = true

static func is_fresh() -> bool:
	if not _loaded:
		var cfg := _load()
		_fresh = bool(cfg.get_value(GUIDE_SECTION, "fresh", false))
		_loaded = true
	return _fresh

# --- the opening story -----------------------------------------------------

## `seen` is the old text story's key and is kept written for saves that carry
## it. `video` is what decides whether the film plays: the film is its own
## thing, so a profile that watched six cards still gets to watch it once.
static func intro_seen() -> bool:
	return bool(_load().get_value(INTRO_SECTION, "seen", false))

static func video_seen() -> bool:
	return bool(_load().get_value(INTRO_SECTION, "video", false))

static func mark_video_seen() -> void:
	var cfg := _load()
	cfg.set_value(INTRO_SECTION, "video", true)
	cfg.set_value(INTRO_SECTION, "seen", true)
	cfg.save(SAVE_PATH)

static func mark_intro_seen() -> void:
	mark_video_seen()

## The first night's key strip is finished for good, either by doing all of it
## or by dismissing the hints in one press.
static func keys_done() -> bool:
	return bool(_load().get_value(GUIDE_SECTION, "keys", false))

static func mark_keys_done() -> void:
	var cfg := _load()
	cfg.set_value(GUIDE_SECTION, "keys", true)
	cfg.save(SAVE_PATH)

# --- the first night's beats ----------------------------------------------

static func seen_beats() -> Array:
	var cfg := _load()
	var raw = cfg.get_value(GUIDE_SECTION, "seen", PackedStringArray())
	var out: Array = []
	if raw is PackedStringArray:
		for id in raw:
			out.append(str(id))
	elif raw is Array:
		for id in raw:
			out.append(str(id))
	return out

static func saw_beat(id: String) -> bool:
	return seen_beats().has(id)

static func dismissed() -> bool:
	return bool(_load().get_value(GUIDE_SECTION, "dismissed", false))

## Every beat said, or the player asked for no more: nothing left to teach.
static func guide_done() -> bool:
	if dismissed():
		return true
	var seen := seen_beats()
	for id in BEAT_IDS:
		if not seen.has(id):
			return false
	return true

static func mark_beat(id: String) -> void:
	var cfg := _load()
	var seen := seen_beats()
	if not seen.has(id):
		seen.append(id)
	cfg.set_value(GUIDE_SECTION, "seen", PackedStringArray(seen))
	cfg.save(SAVE_PATH)

## One action, and the whole thing is over for good.
static func dismiss_all() -> void:
	var cfg := _load()
	cfg.set_value(GUIDE_SECTION, "dismissed", true)
	cfg.set_value(GUIDE_SECTION, "keys", true)
	cfg.set_value(GUIDE_SECTION, "seen", PackedStringArray(BEAT_IDS))
	cfg.save(SAVE_PATH)

## Only the tests and a deliberate "show me the first night again" need this.
static func forget_beats() -> void:
	var cfg := _load()
	cfg.set_value(GUIDE_SECTION, "dismissed", false)
	cfg.set_value(GUIDE_SECTION, "keys", false)
	cfg.set_value(GUIDE_SECTION, "seen", PackedStringArray())
	cfg.save(SAVE_PATH)
