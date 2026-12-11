extends Node

## Autoload `Voice`: offline speech output (OS text-to-speech) and a clearly
## bounded speech-input path.
##
## What is real here:
## - `speak()` uses the operating system's built-in TTS voices. Nothing is sent
##   anywhere, no audio is stored, and it can be switched off in Settings.
## - `mic_devices()` lists real input devices and `recognizer_available()` reports
##   whether a local recognizer has been plugged in.
##
## What is NOT shipped: a speech recognizer. Godot has no offline ASR, and this
## project does not use online services, so push-to-talk falls back to typing.
## A recognizer can be registered later with `set_recognizer(callable)`; that
## callable receives the captured push-to-talk duration (seconds) and returns the
## recognized text. Until then the game stays fully playable with text/keys.

var _recognizer: Callable = Callable()
var listening := false

func tts_available() -> bool:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return false
	return not DisplayServer.tts_get_voices().is_empty()

func speak(text: String, buddy_index := 0) -> void:
	if not Settings.voice_replies or text.is_empty() or not tts_available():
		return
	var voices := DisplayServer.tts_get_voices()
	var voice_id := str(voices[0].get("id", ""))
	for v in voices:
		var lang := str(v.get("language", ""))
		if lang.begins_with("en"):
			voice_id = str(v.get("id", voice_id))
			break
	if voice_id.is_empty():
		return
	var pitch := 1.18 if buddy_index == 0 else 0.86
	var rate := 1.05 if buddy_index == 0 else 0.95
	DisplayServer.tts_speak(text, voice_id, int(round(Settings.voice_volume * 100.0)), pitch, rate, 0, true)

## Settings test button: speaks even when voice replies are off.
func preview(text := "Bolt here. Ready when you are, boss.") -> void:
	if not tts_available():
		return
	var voices := DisplayServer.tts_get_voices()
	var voice_id := str(voices[0].get("id", ""))
	if voice_id.is_empty():
		return
	DisplayServer.tts_speak(text, voice_id, int(round(Settings.voice_volume * 100.0)), 1.1, 1.0, 0, true)

func stop_speaking() -> void:
	if tts_available():
		DisplayServer.tts_stop()

func mic_devices() -> PackedStringArray:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return PackedStringArray()
	return AudioServer.get_input_device_list()

func mic_available() -> bool:
	return not mic_devices().is_empty()

## True only when a local recognizer has been registered at runtime.
func recognizer_available() -> bool:
	return _recognizer.is_valid()

func set_recognizer(callable: Callable) -> void:
	_recognizer = callable

## Push-to-talk entry point. Returns the recognized text, or "" when no local
## recognizer is available (the caller then offers the text chat).
func listen_once(seconds := 2.5) -> String:
	if not Settings.voice_input:
		return ""
	if not recognizer_available():
		return ""
	listening = true
	var text := str(_recognizer.call(seconds))
	listening = false
	return text.strip_edges()

## Why the mic path is not usable right now, for the UI to show honestly.
func input_status() -> String:
	if not Settings.voice_input:
		return "Microphone input is off (Settings)."
	if not mic_available():
		return "No microphone found."
	if not recognizer_available():
		return "No offline speech recognizer in this build. Type your request instead."
	return "Microphone ready. Hold Y to talk."
