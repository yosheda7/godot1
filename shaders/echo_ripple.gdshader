shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
varying vec2 radial;

void vertex() {
	radial = VERTEX / 256.0;
}

void fragment() {
	float fade = COLOR.a;
	float d = length(radial);
	float band = 1.0 - smoothstep(0.015, 0.075, abs(d - 0.87));
	float echo = 1.0 - smoothstep(0.01, 0.04, abs(d - 0.72));
	float mask = max(band, echo * 0.55);
	vec2 direction = radial / max(d, 0.001);
	vec3 shifted = texture(screen_texture, SCREEN_UV + direction * mask * 0.0025).rgb;
	vec3 tint = mix(shifted, vec3(0.46, 0.88, 0.77), mask * 0.65);
	COLOR = vec4(tint, mask * 0.78 * fade);
}
