class_name IntroStyle

## The look shared by the opening story and the first-night hints: the game's own
## colours and faces, plus one Arabic face for the words that are Arabic.
##
## Everything here is built on first use and cached, so nothing is loaded while
## the level is still assembling (the software renderer path the probes watch).

const FONT_AR := "res://assets/fonts/NotoKufiArabic.ttf"

## Noto Kufi Arabic is a variable font; these are the two weights the intro uses.
const WEIGHT_BODY := 450
const WEIGHT_STRONG := 650

static var _faces: Dictionary = {}

static func arabic(weight: int = WEIGHT_BODY) -> Font:
	if _faces.has(weight):
		return _faces[weight]
	var base = load(FONT_AR)
	if base == null:
		return ThemeDB.fallback_font
	var face := FontVariation.new()
	face.base_font = base
	face.variation_opentype = {"wght": weight}
	# Arabic sits higher in its em box than Latin; keep the lines from clipping.
	face.spacing_top = 2
	face.spacing_bottom = 2
	_faces[weight] = face
	return face

## One right-to-left Arabic line, already coloured and sized.
static func arabic_label(text: String, size: int, weight: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.text_direction = Control.TEXT_DIRECTION_RTL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_override("font", arabic(weight))
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("line_spacing", 8)
	return label

## The dim sheet the story sits on: the same vignette the main menu uses, so the
## intro reads as part of the game and not as a window over it.
static func vignette_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gradient.colors = PackedColorArray([
		Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.88),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture
