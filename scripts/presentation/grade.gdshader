shader_type canvas_item;

// Per-map 2D grade. Lift/gamma/gain, saturation, a warm-cool split and a
// vignette. The screen texture is read through a BackBufferCopy so the world
// beneath this full-screen rect is graded, not the rect itself.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float lift : hint_range(-0.2, 0.2) = 0.0;
uniform float gamma : hint_range(0.5, 2.0) = 1.0;
uniform float gain : hint_range(0.5, 2.0) = 1.0;
uniform float saturation : hint_range(0.0, 2.0) = 1.1;
uniform float vignette : hint_range(0.0, 1.0) = 0.3;
uniform float split : hint_range(0.0, 1.0) = 0.5;
uniform vec3 warm = vec3(1.05, 1.0, 0.92);
uniform vec3 cool = vec3(0.92, 0.97, 1.09);

void fragment() {
	vec3 color = texture(screen_texture, SCREEN_UV).rgb;
	color = max(color * gain + lift, vec3(0.0));
	color = pow(color, vec3(1.0 / max(gamma, 0.01)));
	float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
	color = mix(vec3(luma), color, saturation);
	color *= mix(cool, warm, split);
	float distance_from_centre = distance(SCREEN_UV, vec2(0.5));
	color *= 1.0 - vignette * smoothstep(0.32, 0.95, distance_from_centre);
	COLOR = vec4(color, 1.0);
}
