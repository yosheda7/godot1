shader_type canvas_item;
render_mode unshaded;

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float t = TIME * 0.7;
	float wave = sin(local_pos.x * 0.035 + t) * 2.5
		+ sin(local_pos.x * 0.083 - t * 1.4) * 1.3;
	float surface = 1.0 - smoothstep(0.7, 2.8, abs(local_pos.y - 4.0 - wave));
	float ripple = sin(local_pos.y * 0.31 + wave * 0.42 + t);
	float patches = smoothstep(0.35, 0.88,
		sin(local_pos.x * 0.043 + local_pos.y * 0.13 - t * 0.8)
		* cos(local_pos.x * 0.019 - local_pos.y * 0.07 + t * 0.4));
	float glint = smoothstep(0.91, 0.995, ripple) * patches;
	float depth = smoothstep(0.0, 110.0, local_pos.y);
	vec3 deep = mix(vec3(0.075, 0.22, 0.25), vec3(0.045, 0.13, 0.18), depth);
	deep += vec3(0.012, 0.024, 0.025) * ripple;
	vec3 color = mix(deep, vec3(0.48, 0.65, 0.59), surface * 0.68 + glint * 0.35);
	COLOR = vec4(color, smoothstep(0.0, 3.0, local_pos.y));
}
