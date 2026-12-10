extends Node

signal noise_made(position: Vector3, loudness: float, source: Node)

func emit_noise(position: Vector3, loudness: float, source: Node = null) -> void:
	noise_made.emit(position, loudness, source)
