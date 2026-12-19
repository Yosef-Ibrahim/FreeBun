class_name LootKit

## Builds one loot object's geometry from a forge spec.
##
## The six hand-built loot scenes are fixed shapes. This builds the same kinds of
## thing from primitives instead, so a vase can be an amphora one run and a squat
## crock the next, and a crate can be planked, banded or lidded. Everything stays
## in the game's clay/industrial language: simple forms, matte surfaces, chipped
## trim, no shiny plastic.
##
## All of an object's parts are merged into one ArrayMesh with one surface per
## material, so a generated object costs one draw call, not fifteen. That matters
## on the compatibility renderer.

## Colourways. Each one is a small, muted set: the body, the trim and the accent
## that catches the light. Values sit a little above the room's own albedo so the
## loot still reads in a dim room.
const WAYS := [
	{"body": Color(0.76, 0.51, 0.34), "trim": Color(0.37, 0.27, 0.20), "accent": Color(0.95, 0.76, 0.37)}, # terracotta
	{"body": Color(0.68, 0.63, 0.54), "trim": Color(0.32, 0.30, 0.28), "accent": Color(0.85, 0.81, 0.61)}, # bone clay
	{"body": Color(0.49, 0.54, 0.51), "trim": Color(0.24, 0.27, 0.27), "accent": Color(0.68, 0.73, 0.63)}, # ash green
	{"body": Color(0.56, 0.44, 0.37), "trim": Color(0.27, 0.22, 0.20), "accent": Color(0.88, 0.61, 0.29)}, # fired brown
	{"body": Color(0.41, 0.46, 0.56), "trim": Color(0.22, 0.24, 0.29), "accent": Color(0.71, 0.78, 0.88)}, # cold slate
	{"body": Color(0.63, 0.37, 0.32), "trim": Color(0.29, 0.20, 0.17), "accent": Color(0.81, 0.44, 0.29)}, # rust red
	{"body": Color(0.61, 0.56, 0.41), "trim": Color(0.29, 0.27, 0.22), "accent": Color(0.90, 0.73, 0.41)}, # dry straw
	{"body": Color(0.46, 0.41, 0.37), "trim": Color(0.22, 0.21, 0.20), "accent": Color(0.76, 0.71, 0.54)}, # soot
]

const GOLD := Color(0.72, 0.56, 0.22)
const GOLD_LIGHT := Color(0.86, 0.70, 0.32)
const IRON := Color(0.30, 0.31, 0.33)
const STEEL := Color(0.42, 0.44, 0.47)
const CLOTH := Color(0.36, 0.32, 0.28)
const TEAL := Color(0.20, 0.44, 0.42)

## The mesh under `Mesh`, named exactly as loot.gd expects for its break tint.
static func build(root: Node3D, spec: Dictionary) -> MeshInstance3D:
	var b := _Builder.new()
	var way: Dictionary = WAYS[posmod(int(spec.get("way", 0)), WAYS.size())]
	var size := float(spec.get("size", 1.0))
	match str(spec.get("family", "crate")):
		"vase":
			_vase(b, way, int(spec.get("variant", 0)), size)
		"crate":
			_crate(b, way, int(spec.get("variant", 0)), size)
		"statue":
			_statue(b, way, int(spec.get("variant", 0)), size)
		"scarab":
			_scarab(b, way, int(spec.get("variant", 0)), size)
		"safe":
			_safe(b, way, int(spec.get("variant", 0)), size)
		"sarcophagus":
			_sarcophagus(b, way, int(spec.get("variant", 0)), size)
		"tool":
			_tool(b, way, int(spec.get("variant", 0)), size)
		"salvage":
			_salvage(b, way, int(spec.get("variant", 0)), size)
		_:
			b.box(Vector3.ONE * 0.6 * size, Vector3(0.0, 0.3 * size, 0.0), way["body"])
	var mesh := b.commit()
	var node := MeshInstance3D.new()
	node.name = "Mesh"
	node.mesh = mesh
	root.add_child(node)
	return node

# ------------------------------------------------------------------ vases

static func _vase(b: _Builder, way: Dictionary, variant: int, s: float) -> void:
	var body: Color = way["body"]
	var trim: Color = way["trim"]
	match posmod(variant, 5):
		0: # amphora: round belly, narrow neck, two handles
			b.sphere(0.26 * s, Vector3(0.0, 0.36 * s, 0.0), body, Vector3(1.0, 1.15, 1.0))
			b.cyl(0.10 * s, 0.13 * s, 0.26 * s, Vector3(0.0, 0.70 * s, 0.0), body)
			b.cyl(0.15 * s, 0.15 * s, 0.05 * s, Vector3(0.0, 0.84 * s, 0.0), trim)
			b.cyl(0.20 * s, 0.22 * s, 0.05 * s, Vector3(0.0, 0.03 * s, 0.0), trim)
			for side in [-1.0, 1.0]:
				b.cyl(0.035 * s, 0.035 * s, 0.30 * s, Vector3(side * 0.24 * s, 0.52 * s, 0.0),
					trim, Vector3(0.0, 0.0, side * 0.45))
		1: # jug: cone body, one big handle, pouring lip
			b.cyl(0.17 * s, 0.27 * s, 0.58 * s, Vector3(0.0, 0.31 * s, 0.0), body)
			b.cyl(0.11 * s, 0.13 * s, 0.10 * s, Vector3(0.0, 0.64 * s, 0.0), body)
			b.box(Vector3(0.16 * s, 0.05 * s, 0.14 * s), Vector3(0.10 * s, 0.70 * s, 0.0),
				trim, Vector3(0.0, 0.0, -0.25))
			b.cyl(0.03 * s, 0.03 * s, 0.24 * s, Vector3(-0.20 * s, 0.52 * s, 0.0),
				trim, Vector3(0.0, 0.0, 0.5))
			b.cyl(0.03 * s, 0.03 * s, 0.14 * s, Vector3(-0.27 * s, 0.40 * s, 0.0),
				trim, Vector3(0.0, 0.0, -0.2))
		2: # bottle: tall, thin, corked
			b.cyl(0.14 * s, 0.16 * s, 0.48 * s, Vector3(0.0, 0.26 * s, 0.0), body)
			b.sphere(0.14 * s, Vector3(0.0, 0.50 * s, 0.0), body, Vector3(1.0, 0.5, 1.0))
			b.cyl(0.05 * s, 0.07 * s, 0.22 * s, Vector3(0.0, 0.62 * s, 0.0), body)
			b.cyl(0.045 * s, 0.045 * s, 0.06 * s, Vector3(0.0, 0.76 * s, 0.0), CLOTH)
			b.cyl(0.165 * s, 0.165 * s, 0.04 * s, Vector3(0.0, 0.06 * s, 0.0), trim)
		3: # crock: squat, wide lid
			b.cyl(0.24 * s, 0.22 * s, 0.34 * s, Vector3(0.0, 0.19 * s, 0.0), body)
			b.cyl(0.26 * s, 0.26 * s, 0.05 * s, Vector3(0.0, 0.36 * s, 0.0), trim)
			b.cyl(0.21 * s, 0.23 * s, 0.06 * s, Vector3(0.0, 0.41 * s, 0.0), body)
			b.sphere(0.05 * s, Vector3(0.0, 0.46 * s, 0.0), trim)
		4: # urn: tapered, lidded, two lugs
			b.cyl(0.19 * s, 0.28 * s, 0.62 * s, Vector3(0.0, 0.33 * s, 0.0), body)
			b.cyl(0.21 * s, 0.21 * s, 0.06 * s, Vector3(0.0, 0.66 * s, 0.0), trim)
			b.sphere(0.20 * s, Vector3(0.0, 0.72 * s, 0.0), body, Vector3(1.0, 0.45, 1.0))
			b.sphere(0.06 * s, Vector3(0.0, 0.80 * s, 0.0), trim)
			for side2 in [-1.0, 1.0]:
				b.box(Vector3(0.07 * s, 0.10 * s, 0.05 * s),
					Vector3(side2 * 0.25 * s, 0.52 * s, 0.0), trim)

# ------------------------------------------------------------------ crates

static func _crate(b: _Builder, way: Dictionary, variant: int, s: float) -> void:
	var body: Color = way["body"]
	var trim: Color = way["trim"]
	var wood := body.darkened(0.12)
	var w := 0.66 * s
	match posmod(variant, 4):
		0: # planked crate: slats on four faces, corner posts
			b.box(Vector3(w, w, w), Vector3(0.0, w * 0.5, 0.0), wood)
			for face in 4:
				var yaw := float(face) * PI * 0.5
				var nrm := Vector3(sin(yaw), 0.0, cos(yaw)) * (w * 0.5 + 0.012)
				for row in 3:
					var y := w * (0.22 + 0.28 * float(row))
					b.box(Vector3(w * 0.96, w * 0.16, 0.025), Vector3(nrm.x, y, nrm.z),
						body, Vector3(0.0, yaw, 0.0))
				b.box(Vector3(0.04, w, 0.04),
					Vector3(sin(yaw + 0.785) * w * 0.62, w * 0.5, cos(yaw + 0.785) * w * 0.62),
					trim, Vector3(0.0, yaw, 0.0))
		1: # lidded chest: lid, hinges, latch
			b.box(Vector3(w * 1.1, w * 0.72, w * 0.9), Vector3(0.0, w * 0.36, 0.0), wood)
			b.box(Vector3(w * 1.14, w * 0.12, w * 0.94), Vector3(0.0, w * 0.78, 0.0), body)
			b.box(Vector3(w * 0.9, w * 0.05, w * 0.06), Vector3(0.0, w * 0.6, w * 0.47), trim)
			for side in [-1.0, 1.0]:
				b.box(Vector3(w * 0.1, w * 0.1, w * 0.05),
					Vector3(side * w * 0.35, w * 0.72, -w * 0.45), IRON)
			b.box(Vector3(w * 0.14, w * 0.16, w * 0.04), Vector3(0.0, w * 0.56, w * 0.47), GOLD)
		2: # banded box: two steel straps and a stencil patch
			b.box(Vector3(w, w * 0.92, w * 0.86), Vector3(0.0, w * 0.46, 0.0), wood)
			for x in [-0.26, 0.26]:
				b.box(Vector3(w * 0.06, w * 0.94, w * 0.9), Vector3(x * w, w * 0.46, 0.0), IRON)
			b.box(Vector3(w * 0.34, w * 0.22, 0.02), Vector3(0.0, w * 0.56, w * 0.44), body.lightened(0.1))
			b.box(Vector3(w * 0.9, w * 0.08, w * 0.02), Vector3(0.0, w * 0.24, w * 0.44), trim)
		3: # packing box: taped, labelled, smaller
			b.box(Vector3(w * 0.92, w * 0.8, w * 0.92), Vector3(0.0, w * 0.4, 0.0), body)
			b.box(Vector3(w * 0.1, w * 0.82, w * 0.95), Vector3(0.0, w * 0.4, 0.0), trim.lightened(0.1))
			b.box(Vector3(w * 0.96, w * 0.82, w * 0.1), Vector3(0.0, w * 0.4, 0.0), trim.lightened(0.1))
			b.box(Vector3(w * 0.3, w * 0.2, 0.02), Vector3(w * 0.2, w * 0.56, w * 0.47), CLOTH)

# ------------------------------------------------------------------ statues

static func _statue(b: _Builder, way: Dictionary, variant: int, s: float) -> void:
	var stone: Color = way["body"]
	var plinth: Color = way["trim"]
	match posmod(variant, 5):
		0: # bust on a plinth
			b.box(Vector3(0.34 * s, 0.30 * s, 0.34 * s), Vector3(0.0, 0.15 * s, 0.0), plinth)
			b.cyl(0.15 * s, 0.19 * s, 0.34 * s, Vector3(0.0, 0.47 * s, 0.0), stone)
			b.box(Vector3(0.40 * s, 0.10 * s, 0.20 * s), Vector3(0.0, 0.60 * s, 0.0), stone)
			b.sphere(0.13 * s, Vector3(0.0, 0.78 * s, 0.0), stone, Vector3(1.0, 1.15, 1.0))
			b.box(Vector3(0.34 * s, 0.04 * s, 0.36 * s), Vector3(0.0, 0.30 * s, 0.0), way["accent"])
		1: # standing figure, arms out
			b.box(Vector3(0.40 * s, 0.22 * s, 0.40 * s), Vector3(0.0, 0.11 * s, 0.0), plinth)
			b.cyl(0.14 * s, 0.17 * s, 0.56 * s, Vector3(0.0, 0.50 * s, 0.0), stone)
			for side in [-1.0, 1.0]:
				b.cyl(0.055 * s, 0.06 * s, 0.34 * s,
					Vector3(side * 0.15 * s, 0.56 * s, 0.0), stone, Vector3(0.0, 0.0, side * 0.5))
				b.cyl(0.07 * s, 0.07 * s, 0.20 * s,
					Vector3(side * 0.08 * s, 0.22 * s, 0.0), stone)
			b.sphere(0.12 * s, Vector3(0.0, 0.86 * s, 0.0), stone, Vector3(1.0, 1.1, 1.0))
			b.box(Vector3(0.30 * s, 0.03 * s, 0.32 * s), Vector3(0.0, 0.22 * s, 0.0), way["accent"])
		2: # beast: four legs, long head
			b.box(Vector3(0.42 * s, 0.20 * s, 0.34 * s), Vector3(0.0, 0.10 * s, 0.0), plinth)
			b.sphere(0.20 * s, Vector3(0.0, 0.42 * s, 0.0), stone, Vector3(1.4, 0.9, 0.8))
			for fx in [-0.13, 0.13]:
				for fz in [-0.10, 0.10]:
					b.cyl(0.045 * s, 0.045 * s, 0.26 * s,
						Vector3(fx * s, 0.24 * s, fz * s), stone)
			b.sphere(0.11 * s, Vector3(0.24 * s, 0.52 * s, 0.0), stone, Vector3(1.3, 1.0, 1.0))
			b.cyl(0.02 * s, 0.03 * s, 0.22 * s, Vector3(-0.24 * s, 0.46 * s, 0.0),
				stone, Vector3(0.0, 0.0, 0.7))
		3: # totem: stacked blocks
			b.box(Vector3(0.36 * s, 0.18 * s, 0.36 * s), Vector3(0.0, 0.09 * s, 0.0), plinth)
			for i in 3:
				b.cyl((0.17 - 0.02 * float(i)) * s, (0.19 - 0.02 * float(i)) * s,
					0.20 * s, Vector3(0.0, (0.28 + 0.21 * float(i)) * s, 0.0), stone)
				b.box(Vector3(0.22 * s, 0.04 * s, 0.22 * s),
					Vector3(0.0, (0.38 + 0.21 * float(i)) * s, 0.0), way["accent"])
			b.sphere(0.14 * s, Vector3(0.0, 0.98 * s, 0.0), stone, Vector3(1.0, 1.0, 1.0))
		4: # small figurine: a souvenir, still a statue
			b.box(Vector3(0.22 * s, 0.06 * s, 0.22 * s), Vector3(0.0, 0.03 * s, 0.0), plinth)
			b.cyl(0.09 * s, 0.11 * s, 0.30 * s, Vector3(0.0, 0.21 * s, 0.0), stone)
			b.sphere(0.08 * s, Vector3(0.0, 0.41 * s, 0.0), stone)
			for side2 in [-1.0, 1.0]:
				b.cyl(0.03 * s, 0.03 * s, 0.16 * s,
					Vector3(side2 * 0.10 * s, 0.24 * s, 0.0), stone, Vector3(0.0, 0.0, side2 * 0.6))

# ------------------------------------------------------------------ scarabs

static func _scarab(b: _Builder, way: Dictionary, variant: int, s: float) -> void:
	match posmod(variant, 3):
		0: # beetle: carapace, wing plates, six legs
			b.sphere(0.20 * s, Vector3(0.0, 0.16 * s, 0.0), GOLD, Vector3(1.0, 0.62, 1.35))
			for side in [-1.0, 1.0]:
				b.sphere(0.16 * s, Vector3(side * 0.10 * s, 0.22 * s, -0.02 * s),
					GOLD_LIGHT, Vector3(1.0, 0.35, 1.2))
				for leg in 3:
					b.cyl(0.014 * s, 0.014 * s, 0.20 * s,
						Vector3(side * 0.22 * s, 0.10 * s, (-0.12 + 0.12 * float(leg)) * s),
						IRON, Vector3(0.0, 0.0, side * 1.15))
			b.sphere(0.09 * s, Vector3(0.0, 0.17 * s, 0.26 * s), GOLD_LIGHT, Vector3(1.2, 0.9, 1.0))
			b.box(Vector3(0.02 * s, 0.02 * s, 0.12 * s), Vector3(0.0, 0.20 * s, 0.0), TEAL)
		1: # amulet: flat, ringed, meant to hang
			b.cyl(0.22 * s, 0.22 * s, 0.05 * s, Vector3(0.0, 0.03 * s, 0.0), GOLD,
				Vector3.ZERO, 18)
			b.torus(0.20 * s, 0.045 * s, Vector3(0.0, 0.06 * s, 0.0), GOLD_LIGHT)
			b.sphere(0.07 * s, Vector3(0.0, 0.09 * s, 0.0), TEAL, Vector3(1.4, 0.5, 1.0))
			b.torus(0.05 * s, 0.02 * s, Vector3(0.0, 0.13 * s, 0.0), GOLD_LIGHT,
				Vector3(PI * 0.5, 0.0, 0.0))
		2: # carved scarab with a gem
			b.sphere(0.22 * s, Vector3(0.0, 0.20 * s, 0.0), GOLD, Vector3(1.1, 0.9, 1.2))
			b.sphere(0.13 * s, Vector3(0.0, 0.26 * s, 0.06 * s), TEAL, Vector3(1.0, 0.8, 1.0))
			b.box(Vector3(0.36 * s, 0.04 * s, 0.30 * s), Vector3(0.0, 0.08 * s, 0.0), GOLD_LIGHT)
			b.sphere(0.08 * s, Vector3(0.0, 0.20 * s, 0.26 * s), GOLD_LIGHT)
			for side2 in [-1.0, 1.0]:
				b.cyl(0.016 * s, 0.016 * s, 0.24 * s,
					Vector3(side2 * 0.24 * s, 0.12 * s, 0.0), IRON, Vector3(0.0, 0.0, side2 * 1.2))

# ------------------------------------------------------------------ safes

static func _safe(b: _Builder, way: Dictionary, variant: int, s: float) -> void:
	var shell: Color = way["body"]
	match posmod(variant, 3):
		0: # floor safe
			b.box(Vector3(1.0 * s, 0.96 * s, 0.86 * s), Vector3(0.0, 0.48 * s, 0.0), shell)
			b.box(Vector3(0.82 * s, 0.74 * s, 0.05 * s), Vector3(0.0, 0.48 * s, 0.44 * s), STEEL)
			b.cyl(0.13 * s, 0.13 * s, 0.06 * s, Vector3(-0.16 * s, 0.52 * s, 0.48 * s),
				GOLD, Vector3(PI * 0.5, 0.0, 0.0), 12)
			b.box(Vector3(0.28 * s, 0.04 * s, 0.04 * s), Vector3(0.14 * s, 0.52 * s, 0.48 * s), IRON)
			for fx in [-1.0, 1.0]:
				for fz in [-1.0, 1.0]:
					b.box(Vector3(0.09 * s, 0.06 * s, 0.09 * s),
						Vector3(fx * 0.42 * s, 0.03 * s, fz * 0.36 * s), IRON)
		1: # strongbox with a padlock
			b.box(Vector3(0.9 * s, 0.6 * s, 0.7 * s), Vector3(0.0, 0.3 * s, 0.0), shell)
			b.box(Vector3(0.94 * s, 0.10 * s, 0.74 * s), Vector3(0.0, 0.62 * s, 0.0), STEEL)
			for x in [-0.22, 0.22]:
				b.box(Vector3(0.07 * s, 0.66 * s, 0.72 * s), Vector3(x * s, 0.3 * s, 0.0), IRON)
			b.torus(0.06 * s, 0.02 * s, Vector3(0.0, 0.44 * s, 0.37 * s), GOLD,
				Vector3(PI * 0.5, 0.0, 0.0))
			b.box(Vector3(0.11 * s, 0.12 * s, 0.06 * s), Vector3(0.0, 0.37 * s, 0.37 * s), GOLD)
		2: # deep wall safe, sitting on the floor
			b.box(Vector3(0.8 * s, 0.9 * s, 1.0 * s), Vector3(0.0, 0.45 * s, 0.0), shell)
			b.box(Vector3(0.74 * s, 0.82 * s, 0.06 * s), Vector3(0.0, 0.45 * s, 0.51 * s), STEEL)
			b.cyl(0.15 * s, 0.15 * s, 0.05 * s, Vector3(0.0, 0.52 * s, 0.54 * s),
				GOLD, Vector3(PI * 0.5, 0.0, 0.0), 14)
			b.cyl(0.04 * s, 0.04 * s, 0.22 * s, Vector3(0.0, 0.52 * s, 0.56 * s),
				IRON, Vector3(PI * 0.5, 0.0, 0.0))
			for side in [-1.0, 1.0]:
				b.box(Vector3(0.05 * s, 0.16 * s, 0.08 * s),
					Vector3(side * 0.34 * s, 0.72 * s, 0.5 * s), IRON)

# ------------------------------------------------------------------ sarcophagi

static func _sarcophagus(b: _Builder, way: Dictionary, variant: int, s: float) -> void:
	match posmod(variant, 3):
		0: # coffin: tapered, gilded lid, a face on top
			b.box(Vector3(0.72 * s, 0.42 * s, 1.5 * s), Vector3(0.0, 0.21 * s, 0.0), way["body"])
			b.box(Vector3(0.76 * s, 0.14 * s, 1.54 * s), Vector3(0.0, 0.48 * s, 0.0), GOLD)
			b.box(Vector3(0.5 * s, 0.06 * s, 0.42 * s), Vector3(0.0, 0.57 * s, 0.36 * s), GOLD_LIGHT)
			b.box(Vector3(0.22 * s, 0.03 * s, 0.10 * s), Vector3(0.0, 0.60 * s, 0.44 * s), TEAL)
			for z in [-0.5, 0.0, 0.5]:
				b.box(Vector3(0.78 * s, 0.05 * s, 0.07 * s), Vector3(0.0, 0.40 * s, z * s), way["trim"])
		1: # reliquary chest with a gabled lid
			b.box(Vector3(0.8 * s, 0.44 * s, 1.2 * s), Vector3(0.0, 0.22 * s, 0.0), way["body"])
			b.prism(Vector3(0.84 * s, 0.26 * s, 1.24 * s), Vector3(0.0, 0.57 * s, 0.0), GOLD,
				Vector3(0.0, 0.0, PI * 0.5))
			for z2 in [-0.38, 0.38]:
				b.box(Vector3(0.86 * s, 0.48 * s, 0.07 * s), Vector3(0.0, 0.24 * s, z2 * s), GOLD)
			b.box(Vector3(0.5 * s, 0.08 * s, 0.12 * s), Vector3(0.0, 0.44 * s, 0.6 * s), TEAL)
		2: # lead casket: dark, riveted, heavy
			b.box(Vector3(0.7 * s, 0.46 * s, 1.3 * s), Vector3(0.0, 0.23 * s, 0.0), way["trim"])
			b.box(Vector3(0.74 * s, 0.10 * s, 1.34 * s), Vector3(0.0, 0.51 * s, 0.0), IRON)
			for z3 in [-0.5, -0.2, 0.2, 0.5]:
				for side in [-1.0, 1.0]:
					b.sphere(0.03 * s, Vector3(side * 0.36 * s, 0.30 * s, z3 * s), STEEL)
			b.box(Vector3(0.76 * s, 0.06 * s, 0.06 * s), Vector3(0.0, 0.46 * s, 0.0), GOLD)

# ------------------------------------------------------------------ tools

static func _tool(b: _Builder, way: Dictionary, variant: int, s: float) -> void:
	var metal: Color = way["accent"].darkened(0.2)
	match posmod(variant, 5):
		0: # wrench
			b.box(Vector3(0.40 * s, 0.05 * s, 0.07 * s), Vector3(0.0, 0.03 * s, 0.0), metal)
			b.box(Vector3(0.10 * s, 0.09 * s, 0.12 * s), Vector3(0.21 * s, 0.05 * s, 0.0), metal)
			b.box(Vector3(0.09 * s, 0.08 * s, 0.10 * s), Vector3(-0.21 * s, 0.05 * s, 0.0), metal)
			b.cyl(0.03 * s, 0.03 * s, 0.05 * s, Vector3(0.0, 0.06 * s, 0.0), IRON)
		1: # pipe wrench
			b.box(Vector3(0.34 * s, 0.05 * s, 0.06 * s), Vector3(0.0, 0.03 * s, 0.0), metal)
			b.box(Vector3(0.12 * s, 0.14 * s, 0.09 * s), Vector3(0.17 * s, 0.09 * s, 0.0), IRON)
			b.box(Vector3(0.05 * s, 0.12 * s, 0.07 * s), Vector3(0.22 * s, 0.18 * s, 0.0), metal)
			b.cyl(0.02 * s, 0.02 * s, 0.10 * s, Vector3(0.10 * s, 0.12 * s, 0.0), IRON,
				Vector3(0.0, 0.0, 0.4))
		2: # hammer
			b.cyl(0.025 * s, 0.03 * s, 0.34 * s, Vector3(0.0, 0.02 * s, 0.0), CLOTH,
				Vector3(0.0, 0.0, PI * 0.5))
			b.box(Vector3(0.13 * s, 0.08 * s, 0.08 * s), Vector3(0.19 * s, 0.04 * s, 0.0), IRON)
		3: # crowbar
			b.cyl(0.02 * s, 0.02 * s, 0.52 * s, Vector3(0.0, 0.03 * s, 0.0), metal,
				Vector3(0.0, 0.0, PI * 0.5))
			b.box(Vector3(0.10 * s, 0.03 * s, 0.05 * s), Vector3(0.28 * s, 0.06 * s, 0.0), metal,
				Vector3(0.0, 0.0, 0.4))
			b.box(Vector3(0.07 * s, 0.03 * s, 0.05 * s), Vector3(-0.27 * s, 0.02 * s, 0.0), metal)
		4: # hand lamp
			b.cyl(0.08 * s, 0.09 * s, 0.16 * s, Vector3(0.0, 0.10 * s, 0.0), IRON)
			b.sphere(0.07 * s, Vector3(0.0, 0.19 * s, 0.0), Color(0.85, 0.72, 0.42))
			b.torus(0.05 * s, 0.014 * s, Vector3(0.0, 0.27 * s, 0.0), metal,
				Vector3(PI * 0.5, 0.0, 0.0))
			b.cyl(0.10 * s, 0.10 * s, 0.03 * s, Vector3(0.0, 0.02 * s, 0.0), metal)

# ------------------------------------------------------------------ salvage

static func _salvage(b: _Builder, way: Dictionary, variant: int, s: float) -> void:
	var metal: Color = way["trim"].lightened(0.15)
	match posmod(variant, 5):
		0: # gear
			b.cyl(0.20 * s, 0.20 * s, 0.07 * s, Vector3(0.0, 0.05 * s, 0.0), metal, Vector3.ZERO, 14)
			for i in 8:
				var a := TAU * float(i) / 8.0
				b.box(Vector3(0.07 * s, 0.07 * s, 0.07 * s),
					Vector3(cos(a) * 0.21 * s, 0.05 * s, sin(a) * 0.21 * s), metal,
					Vector3(0.0, a, 0.0))
			b.cyl(0.06 * s, 0.06 * s, 0.09 * s, Vector3(0.0, 0.05 * s, 0.0), IRON, Vector3.ZERO, 10)
		1: # coil of wire
			b.torus(0.18 * s, 0.07 * s, Vector3(0.0, 0.07 * s, 0.0), metal)
			b.torus(0.15 * s, 0.05 * s, Vector3(0.0, 0.13 * s, 0.0), metal.darkened(0.1))
			b.torus(0.17 * s, 0.04 * s, Vector3(0.0, 0.18 * s, 0.0), metal.lightened(0.1))
		2: # stack of cans
			for i in 3:
				b.cyl(0.09 * s, 0.09 * s, 0.16 * s,
					Vector3(0.02 * s * float(i), (0.08 + 0.16 * float(i)) * s, 0.0),
					way["accent"] if i == 1 else metal, Vector3.ZERO, 12)
		3: # valve wheel
			b.torus(0.17 * s, 0.035 * s, Vector3(0.0, 0.16 * s, 0.0), metal,
				Vector3(PI * 0.5, 0.0, 0.0))
			for i in 4:
				var a2 := TAU * float(i) / 4.0
				b.box(Vector3(0.03 * s, 0.32 * s, 0.03 * s),
					Vector3(0.0, 0.16 * s, 0.0), metal, Vector3(a2, 0.0, 0.0))
			b.cyl(0.05 * s, 0.05 * s, 0.10 * s, Vector3(0.0, 0.08 * s, 0.0), IRON)
		4: # cable spool
			for side in [-1.0, 1.0]:
				b.cyl(0.18 * s, 0.18 * s, 0.03 * s,
					Vector3(side * 0.10 * s, 0.14 * s, 0.0), way["body"],
					Vector3(0.0, 0.0, PI * 0.5), 14)
			b.cyl(0.10 * s, 0.10 * s, 0.20 * s, Vector3(0.0, 0.14 * s, 0.0), CLOTH,
				Vector3(0.0, 0.0, PI * 0.5), 12)
			b.box(Vector3(0.02 * s, 0.02 * s, 0.30 * s), Vector3(0.12 * s, 0.02 * s, 0.0), IRON)

# ------------------------------------------------------------------ builder

## Collects primitive parts and merges them into one mesh, one surface per
## colour. A loot object is then a single MeshInstance3D.
class _Builder:
	var _parts: Array = []
	var _order: Array = []

	func _push(mesh: Mesh, xform: Transform3D, color: Color, rough: float, metal: float) -> void:
		var key := color.to_html()
		if not _order.has(key):
			_order.append(key)
		_parts.append({"mesh": mesh, "xform": xform, "key": key,
			"rough": rough, "metal": metal})

	func box(size: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
		var mesh := BoxMesh.new()
		mesh.size = size
		_push(mesh, Transform3D(Basis.from_euler(rot), pos), color, 0.9, 0.0)

	func cyl(top: float, bottom: float, height: float, pos: Vector3, color: Color,
			rot := Vector3.ZERO, segments := 12) -> void:
		var mesh := CylinderMesh.new()
		mesh.top_radius = top
		mesh.bottom_radius = bottom
		mesh.height = height
		mesh.radial_segments = segments
		mesh.rings = 1
		_push(mesh, Transform3D(Basis.from_euler(rot), pos), color, 0.85, 0.0)

	func sphere(radius: float, pos: Vector3, color: Color, scale := Vector3.ONE) -> void:
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0
		mesh.radial_segments = 12
		mesh.rings = 6
		_push(mesh, Transform3D(Basis.IDENTITY.scaled(scale), pos), color, 0.8, 0.0)

	func torus(inner: float, outer: float, pos: Vector3, color: Color,
			rot := Vector3.ZERO) -> void:
		var mesh := TorusMesh.new()
		mesh.inner_radius = inner
		mesh.outer_radius = outer
		mesh.rings = 14
		mesh.ring_segments = 8
		_push(mesh, Transform3D(Basis.from_euler(rot), pos), color, 0.7, 0.15)

	func prism(size: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
		var mesh := PrismMesh.new()
		mesh.size = size
		_push(mesh, Transform3D(Basis.from_euler(rot), pos), color, 0.8, 0.0)

	func commit() -> ArrayMesh:
		var by_key: Dictionary = {}
		for part in _parts:
			var key: String = part["key"]
			if not by_key.has(key):
				by_key[key] = []
			(by_key[key] as Array).append(part)
		var out := ArrayMesh.new()
		for key in _order:
			var group: Array = by_key.get(key, [])
			if group.is_empty():
				continue
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for part in group:
				st.append_from(part["mesh"], 0, part["xform"])
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color.html(key)
			mat.roughness = float((group[0] as Dictionary)["rough"])
			mat.metallic = float((group[0] as Dictionary)["metal"])
			st.set_material(mat)
			st.commit(out)
		return out
