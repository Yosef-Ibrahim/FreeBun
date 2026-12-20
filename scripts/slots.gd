extends Node

## Autoload `Slots`: the three cases a player can keep a game in.
##
## A case is one player's progress: money, quota, the night they are on, the
## levels they have cleared, upgrades, the museum, unlocks, the crew and the
## endless record. Settings, key binds and the intro/guide flags are NOT in a
## case - they belong to the person at the machine, not to the run.
##
## The case that is open lives in `save.cfg`, exactly where the game has always
## kept its progress, so every probe, every old save and `Settings` keep working
## untouched. The other two cases are complete copies in `user://case_N.cfg`,
## written when the player switches away and read back when they switch in.
##
## A save from before cases has progress in `save.cfg` and no `[slots]` section:
## that is case 1, and nothing has to be moved for it.

signal case_changed(index: int)

const COUNT := 3
const SAVE_PATH := "user://save.cfg"
## The sections that belong to a case. `settings`, `audio`, `intro` and `guide`
## are deliberately absent: they stay with the machine.
const SECTIONS := ["progress", "upgrades", "museum", "unlocks", "stats", "items",
	"crew", "endless"]

var active := 1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	active = clampi(_stored_active(), 1, COUNT)

func slot_path(index: int) -> String:
	return "user://case_%d.cfg" % clampi(index, 1, COUNT)

func _stored_active() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return 1
	return int(cfg.get_value("slots", "active", 1))

## What a case holds right now, for the slot screen: the night it is on, how
## many nights it has cleared, the wallet and the run count.
func summary(index: int) -> Dictionary:
	var cfg := ConfigFile.new()
	var path := SAVE_PATH if index == active else slot_path(index)
	var has_file := cfg.load(path) == OK
	var used := has_file and cfg.has_section("progress")
	var night := int(cfg.get_value("progress", "level_index", 0)) + 1
	var money := int(cfg.get_value("progress", "money", 0))
	var cleared := int(cfg.get_value("progress", "cleared", 0))
	var runs := int(cfg.get_value("stats", "runs", 0))
	var wins := int(cfg.get_value("stats", "wins", 0))
	if not used:
		night = 0
		money = 0
		cleared = 0
		runs = 0
		wins = 0
	return {
		"index": index,
		"used": used,
		"night": night,
		"money": money,
		"cleared": cleared,
		"runs": runs,
		"wins": wins,
	}

## Opens a case. `fresh` wipes it first, which is what New Game does.
## Returns false when the case is empty and the player asked to load it.
func activate(index: int, fresh := false) -> bool:
	index = clampi(index, 1, COUNT)
	if index == active and not fresh:
		return true
	if not fresh and index != active and not _has_case(index):
		return false
	_store(active)
	if fresh:
		_blank()
	else:
		_restore(index)
	active = index
	_write_active()
	case_changed.emit(active)
	return true

func _has_case(index: int) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(slot_path(index)) != OK:
		return false
	return cfg.has_section("progress")

## Copies the open case's progress sections into its own file.
func _store(index: int) -> void:
	var src := ConfigFile.new()
	if src.load(SAVE_PATH) != OK:
		return
	if not src.has_section("progress"):
		return
	var dst := ConfigFile.new()
	dst.load(slot_path(index))  # keep anything else the file already has
	for section in SECTIONS:
		dst.erase_section(section)
	for section in SECTIONS:
		if not src.has_section(section):
			continue
		for key in src.get_section_keys(section):
			dst.set_value(section, key, src.get_value(section, key))
	dst.save(slot_path(index))

## Puts a stored case back into save.cfg, replacing whatever was open.
func _restore(index: int) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	for section in SECTIONS:
		cfg.erase_section(section)
	var src := ConfigFile.new()
	if src.load(slot_path(index)) == OK:
		for section in SECTIONS:
			if not src.has_section(section):
				continue
			for key in src.get_section_keys(section):
				cfg.set_value(section, key, src.get_value(section, key))
	cfg.save(SAVE_PATH)

## An empty case: no progress at all, but the same settings and binds.
func _blank() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	for section in SECTIONS:
		cfg.erase_section(section)
	cfg.save(SAVE_PATH)

func _write_active() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("slots", "active", active)
	cfg.save(SAVE_PATH)
