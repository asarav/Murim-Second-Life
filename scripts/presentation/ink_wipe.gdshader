shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ink : source_color = vec4(0.043, 0.059, 0.078, 1.0);
uniform vec4 flash_color : source_color = vec4(0.949, 0.706, 0.361, 1.0);
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec4 pulse_color : source_color = vec4(0.698, 0.227, 0.204, 1.0);

float hash(vec2 point) {
	return fract(sin(dot(floor(point), vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float grain = hash(UV * vec2(52.0, 30.0));
	float sample = grain * 0.7 + (1.0 - UV.y) * 0.3;
	float cover = smoothstep(1.0 - progress * 1.3, 1.25 - progress * 1.3, sample);
	cover *= step(0.001, progress);
	vec4 base = vec4(ink.rgb, cover);
	vec4 hot = vec4(flash_color.rgb, flash);
	vec4 out_color = mix(base, hot, hot.a);
	float edge = smoothstep(0.5, 1.0, max(abs(UV.x - 0.5), abs(UV.y - 0.5)) * 2.0);
	vec4 hurt = vec4(pulse_color.rgb, edge * pulse);
	COLOR = mix(out_color, hurt, hurt.a);
}
