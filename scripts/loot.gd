extends RigidBody3D

@export var base_value := 20
@export var display_name := "Loot"
@export var break_speed := 8.0

var integrity := 1.0
var broken := false
var carrier: Node = null
var claimed_by: Node = null
var delivered := false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	add_to_group("loot")

func _on_body_entered(_body: Node) -> void:
	var speed := linear_velocity.length()
	if speed < break_speed:
		return
	NoiseBus.emit_noise(global_position, 16.0, self)
	integrity = maxf(integrity - clampf((speed - break_speed) / 20.0, 0.05, 0.35), 0.0)
	if integrity <= 0.15 and not broken:
		broken = true
		Sfx.play("break", randf_range(0.9, 1.2), -6.0)
		var mesh := get_node_or_null("Mesh")
		if mesh != null:
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.28, 0.24, 0.22)
			mesh.material_override = mat

func get_value() -> int:
	var value := int(round(base_value * integrity))
	if broken:
		value = int(round(value * 0.2))
	return value
