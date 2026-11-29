class_name VNStageScrim
extends ColorRect
## Full-screen "stage scrim" that sits under the VN overlay when it opens on top of a live gameplay
## scene (inline VN.say()/VN.ask()/VN.show_char() with no VN background). It reads the screen
## behind it, blurs and desaturates it, then lays a warm night/ink gradient over it (~48% at the
## top, ~82% at the bottom) plus a soft vignette, so the scene clearly reads as *paused* and none of
## its buttons compete with the dialogue box or the choice cards.
##
##   amount  0..1  overall fade (tweened with the dialogue box)
##   heavy   0..1  1 = full stage (portraits on screen), ~0.55 = light (choice-only prompt)
## Works in gl_compatibility: plain multi-tap blur on hint_screen_texture (no mipmaps needed).

const _SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float heavy : hint_range(0.0, 1.0) = 1.0;
uniform vec4 top_col : source_color = vec4(0.17, 0.19, 0.26, 1.0);
uniform vec4 bot_col : source_color = vec4(0.12, 0.08, 0.06, 1.0);
void fragment() {
	// sample a blurred mip level, then smooth it with a small tent of taps (no ghost copies)
	// a lighter blur than before: busy HUD shapes melt into soft colour instead of ghosting
	float lod = (1.3 + 1.2 * heavy) * amount;
	vec2 px = SCREEN_PIXEL_SIZE * exp2(lod) * 0.75;
	vec3 acc = vec3(0.0);
	float ws = 0.0;
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			float w = exp(-float(x * x + y * y) / 3.0);
			acc += textureLod(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * px, lod).rgb * w;
			ws += w;
		}
	}
	vec3 c = acc / ws;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(l), 0.6 * heavy);
	float y = SCREEN_UV.y;
	float a = mix(0.48, 0.84, smoothstep(0.05, 1.0, y)) * mix(0.62, 1.0, heavy);
	vec2 d = (SCREEN_UV - vec2(0.5, 0.42)) * vec2(1.0, 1.35);
	a = clamp(a + smoothstep(0.32, 0.95, length(d)) * 0.16 * heavy, 0.0, 0.93);
	vec3 tint = mix(top_col.rgb, bot_col.rgb, smoothstep(0.0, 1.0, y));
	c = mix(c, tint, a);
	COLOR = vec4(c, amount);
}
"""
static var _shader_res: Shader

var amount := 0.0: set = _set_amount
var heavy := 1.0: set = _set_heavy
var _mat: ShaderMaterial
var _tw: Tween

func _init() -> void:
	color = Color.WHITE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if _shader_res == null:
		_shader_res = Shader.new()
		_shader_res.code = _SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = _shader_res
	material = _mat
	visible = false

func _set_amount(v: float) -> void:
	amount = v
	_mat.set_shader_parameter("amount", v)
	visible = v > 0.002

func _set_heavy(v: float) -> void:
	heavy = v
	_mat.set_shader_parameter("heavy", v)

## Tween to a target (amount, heaviness). time 0.25 s matches the dialogue box fade.
func go(target_amount: float, target_heavy: float, time := 0.25) -> void:
	if _tw:
		_tw.kill()
	if is_equal_approx(target_amount, amount) and is_equal_approx(target_heavy, heavy):
		return
	if amount < 0.01:
		heavy = target_heavy
	_tw = create_tween().set_parallel(true)
	_tw.tween_property(self, "amount", target_amount, time).set_trans(Tween.TRANS_SINE)
	_tw.tween_property(self, "heavy", target_heavy, time).set_trans(Tween.TRANS_SINE)

func snap_off() -> void:
	if _tw:
		_tw.kill()
	amount = 0.0
