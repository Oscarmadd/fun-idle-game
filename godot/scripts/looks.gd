class_name Looks
## Shared materials. One shader paints nearly everything, so there is little to switch between.

## The surfaces in textures/surfaces.png, from top to bottom.
enum { PAINT, PLASTER, BRICK, STEEL, PLANKS, CLOTH, DIRT, TURF, PAVING, SHEET, BARK, GUNMETAL, SKIN, WATER }

## Metres of wall that one square of texture covers.
const TILE := 1.6

const _LIGHT := "
uniform sampler2D plan : filter_linear, repeat_disable;
uniform vec2 half_map = vec2(1000.0);
uniform float wet = 0.0;
// How much of the sky reaches a spot: 1 outdoors, and less the farther you are from a door or a window.
float sky_at(vec3 at) {
	vec2 spot = at.xz / half_map * 0.5 + 0.5;
	if (spot.x < 0.0 || spot.y < 0.0 || spot.x > 1.0 || spot.y > 1.0) { return 1.0; }
	vec2 here = textureLod(plan, spot, 0.0).rg;
	return at.y > here.g * 12.0 ? 1.0 : here.r;
}
"

const GRUNGE := "
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2DArray surfaces : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float grime = 1.0;
uniform float rim = 0.0;
uniform float heat = 0.0;
uniform float tile = 1.6;
varying vec3 world;
varying vec3 facing;
varying flat int stuff;
" + _LIGHT + "
const vec4 UNDER[14] = vec4[14](vec4(0.12, 0.11, 0.1, 0.35), vec4(0.15, 0.13, 0.115, 0.8), vec4(0.17, 0.165, 0.155, 0.9), vec4(0.115, 0.06, 0.035, 0.9),
	vec4(0.16, 0.15, 0.14, 0.5), vec4(0.06, 0.055, 0.045, 0.45), vec4(0.17, 0.16, 0.145, 0.5), vec4(0.1, 0.095, 0.05, 0.3), vec4(0.1, 0.1, 0.098, 0.2),
	vec4(0.115, 0.06, 0.035, 0.9), vec4(0.1, 0.11, 0.08, 0.4), vec4(0.05, 0.045, 0.04, 0.35), vec4(0.1, 0.07, 0.055, 0.2), vec4(0.0));
// How far each one is spread out
const float SCALE[14] = float[14](1.3, 1.9, 1.0, 1.4, 1.0, 0.5, 1.0, 1.0, 1.7, 1.2, 0.7, 0.4, 0.3, 1.0);
// Roughness, shine, and how deep the bumps look
const vec3 FEEL[14] = vec3[14](vec3(0.7, 0.35, 0.7), vec3(0.95, 0.15, 0.55), vec3(0.95, 0.15, 0.9), vec3(0.62, 0.4, 0.55), vec3(0.88, 0.2, 1.0), vec3(0.98, 0.1, 0.8),
	vec3(1.0, 0.1, 1.0), vec3(1.0, 0.05, 1.0), vec3(0.93, 0.2, 0.9), vec3(0.6, 0.5, 1.0), vec3(1.0, 0.1, 1.0), vec3(0.42, 0.75, 0.6), vec3(0.72, 0.3, 0.6), vec3(0.3, 0.14, 0.0));
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	stuff = int(UV2.x + 0.5);
	UV /= tile * SCALE[stuff];
}
void fragment() {
	vec4 t = texture(surfaces, vec3(UV, float(stuff)));
	vec3 base = pow(COLOR.rgb, vec3(1.75)) * 1.05;
	base = mix(base, vec3(dot(base, vec3(0.3, 0.55, 0.15))), 0.42);
	vec4 under = UNDER[stuff];
	vec2 flat_uv = abs(facing.y) > 0.6 ? world.xz : vec2(world.x + world.z, world.y);
	float big = grime > 0.0 ? texture(noise, flat_uv * 0.075).r : 0.5;
	// Some spots are far more worn than others.
	float worn = grime > 0.0 && stuff != 2 ? smoothstep(0.42, 0.62, big) * 0.9 + 0.08 : 1.0;
	base = mix(base, under.rgb, t.a * under.a * worn);
	vec3 feel = FEEL[stuff];
	float up = facing.y;
	float sky = up > 0.5 && world.y > 2.5 ? 1.0 : sky_at(world + facing * 0.4);
	if (grime > 0.0) {
		float damp = abs(up) > 0.6 ? 0.0 : 1.0 - smoothstep(0.0, 0.5 + big * 0.9, world.y);
		base *= mix(1.0, (0.6 + big * 0.62) * (1.0 - damp * 0.42), grime);
		float pool = wet * smoothstep(0.5, 0.62, big) * step(0.9, up) * smoothstep(0.75, 1.0, sky);
		base *= 1.0 - wet * 0.35 * smoothstep(0.6, 1.0, sky) - pool * 0.4;
		feel = mix(feel, vec3(0.12, 0.6, 0.05), pool);
		feel.x -= wet * 0.25 * smoothstep(0.6, 1.0, sky);
		EMISSION = vec3(0.3, 0.33, 0.35) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * pool * 0.55;
	}
	if (stuff == 13) {
		// Slow ripples, dark straight down and gray with sky farther off. Fine ones fade out before they shimmer.
		float near = 1.0 - smoothstep(6.0, 45.0, -VERTEX.z);
		vec2 q = world.xz;
		vec2 drift = vec2(0.02, 0.035) * TIME;
		float h = texture(noise, q * 0.06 + drift).r + texture(noise, q * 0.17 - drift.yx * 1.6).r * 0.5 * near;
		float hx = texture(noise, (q + vec2(0.25, 0.0)) * 0.06 + drift).r + texture(noise, (q + vec2(0.25, 0.0)) * 0.17 - drift.yx * 1.6).r * 0.5 * near;
		float hz = texture(noise, (q + vec2(0.0, 0.25)) * 0.06 + drift).r + texture(noise, (q + vec2(0.0, 0.25)) * 0.17 - drift.yx * 1.6).r * 0.5 * near;
		vec3 n = normalize(vec3((h - hx) * 0.55, 1.0, (h - hz) * 0.55));
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		float graze = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		base = COLOR.rgb * 0.16;
		t = vec4(0.5, 0.5, 0.5, 0.0);
		// Lit by the same light as everything else, so it goes dark at night.
		base += vec3(0.42, 0.46, 0.48) * graze * 0.75;
	}
	// A light edge keeps people from melting into the background.
	EMISSION += base * rim * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0) * sky + vec3(0.9, 0.85, 0.75) * heat;
	ALBEDO = base * t.r * 2.0;
	NORMAL_MAP = vec3(t.gb, 1.0);
	NORMAL_MAP_DEPTH = feel.z;
	ROUGHNESS = feel.x;
	SPECULAR = feel.y;
	AO = mix(0.34, 1.0, sky) * (up < -0.6 ? 0.6 : 1.0);
}"

## A photographed surface: its color, bumps and shine all come from pictures. It dims indoors like everything else.
const REAL := "
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D shine : filter_linear_mipmap;
uniform float dark = 1.0;
uniform float bumpy = 1.0;
varying vec3 world;
varying vec3 facing;
" + _LIGHT + "
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 arm = texture(shine, UV).rgb;
	float sky = sky_at(world + facing * 0.4);
	ALBEDO = texture(paint, UV).rgb * dark;
	NORMAL_MAP = texture(bumps, UV).rgb;
	NORMAL_MAP_DEPTH = bumpy;
	ROUGHNESS = arm.g;
	SPECULAR = 0.35 + arm.b * 0.4;
	AO = arm.r * mix(0.34, 1.0, sky);
}"

## Open ground: bare dirt where people walk, and dead grass and needles everywhere else.
const GROUND := "
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2DArray surfaces : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 world;
" + _LIGHT + "
void vertex() {
	world = VERTEX;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	float big = texture(noise, world.xz * 0.045).r;
	float mid = texture(noise, world.xz * 0.21 + 0.4).r;
	vec4 a = texture(surfaces, vec3(world.xz / 1.9, 6.0));
	vec4 b = texture(surfaces, vec3(world.zx / 2.3, 7.0));
	float grass = smoothstep(0.35, 0.65, COLOR.a + (mid - 0.5) * 0.9 + (b.r - a.r) * 0.35);
	vec4 t = mix(a, b, grass);
	vec3 base = pow(COLOR.rgb, vec3(1.75)) * 1.7 * mix(vec3(1.0, 0.95, 0.9), vec3(1.0), grass);
	base = mix(base, vec3(dot(base, vec3(0.3, 0.55, 0.15))), 0.4) * (0.62 + big * 0.7);
	float pool = wet * smoothstep(0.56, 0.66, mid) * (1.0 - grass) * step(world.y, 0.02);
	base *= (1.0 - wet * 0.3) * (1.0 - pool * 0.45);
	ALBEDO = base * t.r * 2.0;
	EMISSION = vec3(0.3, 0.33, 0.35) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * pool * 0.55;
	NORMAL_MAP = vec3(mix(t.g, 0.5, pool), mix(t.b, 0.5, pool), 1.0);
	NORMAL_MAP_DEPTH = 1.1;
	ROUGHNESS = mix(1.0, 0.14, pool);
	SPECULAR = mix(0.08, 0.6, pool);
	AO = mix(0.25, 1.0, sky_at(world));
}"

## Boughs, cut out of a picture of one.
const NEEDLES := "
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D bough : source_color, filter_linear_mipmap;
uniform sampler2DArray surfaces : repeat_enable, filter_linear_mipmap;
varying flat float wood;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	VERTEX.xz += vec2(sin(TIME * 0.9 + root.x * 0.4 + root.z * 0.3), cos(TIME * 0.7 + root.z * 0.5)) * 0.006 * VERTEX.y * VERTEX.y;
	wood = step(0.0, UV2.x);
	VERTEX.y += sin(TIME * 1.9 + root.x + VERTEX.x * 9.0) * 0.004 * UV.x * (1.0 - wood);
	UV = mix(UV, UV * 7.0, wood);
}
void fragment() {
	vec4 leaf = texture(bough, UV);
	vec4 bark = texture(surfaces, vec3(UV, 10.0));
	leaf.rgb = mix(leaf.rgb, vec3(dot(leaf.rgb, vec3(0.33))), 0.35);
	ALBEDO = mix(leaf.rgb * COLOR.rgb * 1.25, pow(COLOR.rgb, vec3(1.75)) * bark.r * 2.0, wood);
	ALPHA = max(leaf.a, wood);
	ALPHA_SCISSOR_THRESHOLD = 0.32;
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.05, 0.06, 0.03);
}"

const LEAVES := "
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
varying float up;
void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	up = VERTEX.y;
	float sway = sin(TIME * 1.7 + root.x * 0.6 + root.z * 0.4) * 0.12 + sin(TIME * 4.1 + root.x * 2.0) * 0.03;
	VERTEX.x += sway * VERTEX.y;
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(1.8)) * (0.4 + up * 1.7);
}"

const RAIN := "
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, shadows_disabled;
uniform sampler2D plan : filter_nearest;
uniform vec2 half_map = vec2(100.0);
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 local = VERTEX - root;
	vec3 size = vec3(26.0, 14.0, 26.0);
	vec3 p = root + vec3(-TIME * 1.5, -TIME * 17.0, 0.0);
	p = mod(p - CAMERA_POSITION_WORLD + size * 0.5, size) - size * 0.5 + CAMERA_POSITION_WORLD;
	vec3 to = p - CAMERA_POSITION_WORLD;
	vec3 side = normalize(vec3(to.z, 0.0, -to.x));
	VERTEX = p + side * local.x + vec3(0.09, 1.0, 0.0) * local.y;
	bool under = p.y < textureLod(plan, p.xz / half_map * 0.5 + 0.5, 0.0).g * 12.0;
	if (length(to.xz) < 0.6 || under || p.y < 0.0) { VERTEX = vec3(0.0, -90.0, 0.0); }
}
void fragment() {
	ALBEDO = vec3(0.62, 0.68, 0.72);
	ALPHA = 0.22;
}"

const SKY := "
shader_type sky;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float night = 0.0;
uniform float gloom = 0.0;
void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 low = vec3(0.56, 0.575, 0.565);
	vec3 high = vec3(0.33, 0.37, 0.405);
	vec3 c = mix(low, high, pow(h, 0.45));
	vec2 uv = EYEDIR.xz / (h + 0.22);
	float n = texture(noise, uv * 0.13 + TIME * 0.0012).r * 0.6 + texture(noise, uv * 0.37 - TIME * 0.0018).r * 0.4;
	c *= mix(1.0, 0.62 + n * 0.75, smoothstep(0.02, 0.3, h));
	float glow = pow(max(dot(EYEDIR, normalize(vec3(-0.62, 0.42, 0.5))), 0.0), 7.0);
	vec3 day = mix(c + vec3(0.22, 0.19, 0.13) * glow, c * vec3(0.62, 0.68, 0.72), gloom);
	vec3 dark = c * vec3(0.07, 0.095, 0.14) * (1.0 - gloom * 0.45) + vec3(0.16, 0.2, 0.28) * pow(max(dot(EYEDIR, normalize(vec3(-0.62, 0.42, 0.5))), 0.0), 60.0) * (1.0 - gloom);
	COLOR = mix(day, dark, night);
}"

static var noise: NoiseTexture2D
static var _made := {}

static func setup() -> void:
	if noise != null:
		return
	noise = NoiseTexture2D.new()
	noise.width = 256
	noise.height = 256
	noise.seamless = true
	noise.generate_mipmaps = true
	var f := FastNoiseLite.new()
	f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	f.frequency = 0.02
	f.fractal_octaves = 5
	noise.noise = f

static var _shaders := {}
static var _surfaces: Texture2DArray

## Every surface in one stack, so nothing has to switch textures.
static func surfaces() -> Texture2DArray:
	if _surfaces == null:
		var strip: Image = (load("res://textures/surfaces.png") as Texture2D).get_image()
		if strip.is_compressed():
			strip.decompress()
		strip.convert(Image.FORMAT_RGBA8)
		var side := strip.get_width()
		var all: Array[Image] = []
		for i in strip.get_height() / side:
			var one := strip.get_region(Rect2i(0, i * side, side, side))
			one.generate_mipmaps()
			all.append(one)
		_surfaces = Texture2DArray.new()
		_surfaces.create_from_images(all)
	return _surfaces

## Changes something on every material at once: the plan of the map, or how wet it is.
static func tell(what: String, value: Variant) -> void:
	_told[what] = value
	for m: Material in _made.values():
		if m is ShaderMaterial:
			m.set_shader_parameter(what, value)

static var _told := {}

static func _keep(key: String, m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter("noise", noise)
	m.set_shader_parameter("surfaces", surfaces())
	for what: String in _told:
		m.set_shader_parameter(what, _told[what])
	_made[key] = m
	return m

## Materials with the same code share one shader, so the graphics card prepares it only once.
static func from_code(code: String) -> ShaderMaterial:
	if not _shaders.has(code):
		_shaders[code] = Shader.new()
		_shaders[code].code = code
	var m := ShaderMaterial.new()
	m.shader = _shaders[code]
	return m

## `grime` is for the world: stains, damp and puddles. `tile` shrinks the texture for small things.
static func grunge(grime := 1.0, rim := 0.0, tile := TILE) -> ShaderMaterial:
	setup()
	var key := "%s/%s/%s" % [grime, rim, tile]
	if not _made.has(key):
		var m := _keep(key, from_code(GRUNGE))
		m.set_shader_parameter("grime", grime)
		m.set_shader_parameter("rim", rim)
		m.set_shader_parameter("tile", tile)
	return _made[key]

static func ground() -> ShaderMaterial:
	setup()
	return _made.ground if _made.has("ground") else _keep("ground", from_code(GROUND))

static func needles() -> ShaderMaterial:
	setup()
	if not _made.has("needles"):
		_keep("needles", from_code(NEEDLES)).set_shader_parameter("bough", load("res://textures/branch.png"))
	return _made.needles

## The material for a model whose pictures are models/<name>_paint, _bumps and _shine.
static func real(name: String, dark := 1.0) -> ShaderMaterial:
	var key := "real_" + name
	if not _made.has(key):
		var m := from_code(REAL)
		for part: String in ["paint", "bumps", "shine"]:
			var file := "res://models/%s_%s.jpg" % [name, part]
			if ResourceLoader.exists(file):
				m.set_shader_parameter(part, load(file))
		m.set_shader_parameter("dark", dark)
		_made[key] = _keep(key, m)
	return _made[key]

static func leaves() -> ShaderMaterial:
	if not _made.has("leaves"):
		_made.leaves = from_code(LEAVES)
	return _made.leaves

## Burning powder: ragged tongues seen from the front on the left half, and thrown forward on the right half.
static func fire(which: int) -> StandardMaterial3D:
	var key := "fire%d" % which
	if not _made.has(key):
		var grain := FastNoiseLite.new()
		grain.seed = 11 + which * 7
		grain.frequency = 0.045
		grain.fractal_octaves = 3
		var image := Image.create(192, 96, false, Image.FORMAT_RGBA8)
		for y in 96:
			for x in 96:
				var to := Vector2(x - 47.5, y - 47.5) / 48.0
				var r := to.length()
				var way := to.normalized() if r > 0.01 else Vector2.RIGHT
				# Long and short tongues around the middle.
				var reach := 0.42 + 0.75 * grain.get_noise_2d(way.x * 30.0 + 200.0, way.y * 30.0)
				var heat := clampf(1.0 - r / maxf(reach, 0.16) + 0.5 * grain.get_noise_2d(x * 1.6, y * 1.6), 0.0, 1.0) * smoothstep(1.0, 0.7, r)
				image.set_pixel(x, y, _burn(heat))
				# Along the barrel it starts narrow, swells and tears apart.
				var u := x / 95.0
				var wide := 0.1 + 0.55 * sin(minf(u * 2.6, PI)) * (0.75 + grain.get_noise_2d(x * 1.3, 400.0))
				var side := absf(to.y + 0.3 * u * grain.get_noise_2d(x * 1.1, 700.0))
				var jet := clampf(1.0 - side / maxf(wide, 0.02) + 0.55 * grain.get_noise_2d(x * 1.2 + 300.0, y * 2.2), 0.0, 1.0) * smoothstep(1.0, 0.45, u) * smoothstep(0.0, 0.04, u)
				image.set_pixel(x + 96, y, _burn(jet * smoothstep(1.0, 0.8, absf(to.y))))
		var m := glow(Color.WHITE, true)
		m.albedo_texture = ImageTexture.create_from_image(image)
		_made[key] = m
	return _made[key]

static func _burn(heat: float) -> Color:
	var c := Color(0.75, 0.2, 0.04).lerp(Color(1.0, 0.55, 0.16), smoothstep(0.1, 0.45, heat)).lerp(Color(1.0, 0.93, 0.74), smoothstep(0.4, 0.8, heat))
	return Color(c, smoothstep(0.0, 0.4, heat))

## The shape the fire is drawn on: one square across the muzzle and two along the barrel, `long` meters forward.
static func fire_shape(across: float, long: float) -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, left: float) -> void:
		var at: Array[Vector3] = [a, b, c, a, c, d]
		var uv: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]
		for i in 6:
			t.set_uv(Vector2(left + uv[i].x * 0.5, uv[i].y))
			t.add_vertex(at[i])
	var h := across / 2
	quad.call(Vector3(-h, h, -0.03), Vector3(h, h, -0.03), Vector3(h, -h, -0.03), Vector3(-h, -h, -0.03), 0.0)
	for side: Vector3 in [Vector3.UP, Vector3.RIGHT]:
		var s := side * h * 0.7
		quad.call(s, s + Vector3(0, 0, -long), -s + Vector3(0, 0, -long), -s, 0.5)
	return t.commit()

static func glow(color: Color, add := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if add:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
