class_name Looks
## Shared materials. One shader paints nearly everything, so there is little to switch between.

const GRUNGE := "
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float grime = 1.0;
uniform float rough = 0.92;
uniform float rim = 0.0;
varying vec3 world;
varying vec3 face;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 a = abs(face);
	vec2 uv = a.y > a.x && a.y > a.z ? world.xz : (a.x > a.z ? world.zy : world.xy);
	float big = texture(noise, uv * 0.11).r;
	float small = texture(noise, uv * 0.9 + 0.37).r;
	float streak = a.y > 0.6 ? big : texture(noise, vec2(uv.x * 0.7, uv.y * 0.06)).r;
	float fine = texture(noise, uv * 3.7 + 0.11).r;
	float dirt = mix(1.0, (0.76 + big * 0.14 + small * 0.2 + fine * 0.16) * (0.9 + streak * 0.2), grime);
	float low = mix(1.0, smoothstep(-0.5, 1.6, world.y) * 0.4 + 0.62, grime * step(a.y, 0.6));
	// A light edge keeps people from melting into the background.
	EMISSION = COLOR.rgb * rim * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = pow(COLOR.rgb, vec3(1.9)) * 1.25 * dirt * low;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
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
	ALBEDO = pow(COLOR.rgb, vec3(1.9)) * (0.6 + up * 1.4);
}"

const SKY := "
shader_type sky;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 low = vec3(0.64, 0.64, 0.61);
	vec3 high = vec3(0.36, 0.42, 0.47);
	vec3 c = mix(low, high, pow(h, 0.45));
	vec2 uv = EYEDIR.xz / (h + 0.22);
	float n = texture(noise, uv * 0.13 + TIME * 0.0012).r * 0.6 + texture(noise, uv * 0.37 - TIME * 0.0018).r * 0.4;
	c *= mix(1.0, 0.62 + n * 0.75, smoothstep(0.02, 0.3, h));
	float glow = pow(max(dot(EYEDIR, normalize(vec3(-0.62, 0.42, 0.5))), 0.0), 7.0);
	COLOR = c + vec3(0.30, 0.23, 0.14) * glow;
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

static func from_code(code: String) -> ShaderMaterial:
	var s := Shader.new()
	s.code = code
	var m := ShaderMaterial.new()
	m.shader = s
	return m

static func grunge(grime := 1.0, rough := 0.92, rim := 0.0) -> ShaderMaterial:
	setup()
	var key := "%s/%s/%s" % [grime, rough, rim]
	if not _made.has(key):
		var m := from_code(GRUNGE)
		m.set_shader_parameter("noise", noise)
		m.set_shader_parameter("grime", grime)
		m.set_shader_parameter("rough", rough)
		m.set_shader_parameter("rim", rim)
		_made[key] = m
	return _made[key]

static func leaves() -> ShaderMaterial:
	if not _made.has("leaves"):
		_made.leaves = from_code(LEAVES)
	return _made.leaves

static func glow(color: Color, add := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if add:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
