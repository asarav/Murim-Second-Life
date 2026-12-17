shader_type canvas_item;

// One shared transition shader for the game's screen effects:
// 0 = Screen Wipe, 1 = Battle Swirl, 2 = Iris In/Out, 3 = Stinger, 4 = Eyecatch.
// The screen texture is read through a BackBufferCopy for the swirl warp.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform int mode : hint_range(0, 4) = 0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ink : source_color = vec4(0.043, 0.059, 0.078, 1.0);
uniform vec4 accent : source_color = vec4(0.851, 0.639, 0.235, 1.0);
uniform vec4 highlight : source_color = vec4(1.0, 0.839, 0.561, 1.0);
uniform vec4 flash_color : source_color = vec4(0.949, 0.706, 0.361, 1.0);
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec4 pulse_color : source_color = vec4(0.698, 0.227, 0.204, 1.0);
uniform vec2 center = vec2(0.5, 0.5);
uniform float aspect = 1.7777778;

float hash(vec2 point) {
	return fract(sin(dot(floor(point), vec2(12.9898, 78.233))) * 43758.5453);
}

float soft_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 local = fract(point);
	vec2 eased = local * local * (3.0 - 2.0 * local);
	float a = hash(cell);
	float b = hash(cell + vec2(1.0, 0.0));
	float c = hash(cell + vec2(0.0, 1.0));
	float d = hash(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, eased.x), mix(c, d, eased.x), eased.y);
}

vec4 screen_effect(vec2 uv) {
	vec4 out_color = vec4(0.0);
	if (mode == 1) {
		vec2 p = uv - center;
		p.x *= aspect;
		float r = length(p);
		float angle = atan(p.y, p.x);
		float twist = progress * 4.4 * (1.0 - smoothstep(0.0, 0.95, r));
		float cs = cos(twist);
		float sn = sin(twist);
		vec2 rotated = vec2(p.x * cs - p.y * sn, p.x * sn + p.y * cs);
		rotated.x /= aspect;
		vec2 warped_uv = clamp(center + rotated * mix(1.0, 1.18, progress), vec2(0.002), vec2(0.998));
		vec3 warped = texture(screen_texture, warped_uv).rgb;
		float band = 0.5 + 0.5 * sin(angle * 5.0 + r * 17.0 - progress * 9.0);
		float cover = smoothstep(0.0, 0.22, progress * 1.55 - r * 0.5 + band * 0.22 - 0.18);
		cover *= step(0.001, progress);
		float edge = progress * (1.0 - progress) * 4.0;
		float streak = pow(max(0.0, cos(angle * 24.0 + progress * 6.0 + band)), 14.0);
		streak *= smoothstep(0.12, 0.62, r) * edge;
		vec3 color = mix(warped, ink.rgb * (0.88 + 0.18 * band), cover);
		color += accent.rgb * streak * 0.65;
		color = mix(color, highlight.rgb, smoothstep(0.08, 0.0, r) * progress * 0.22);
		float alpha = max(step(0.001, progress), step(0.001, progress * (1.0 - progress)));
		out_color = vec4(color, alpha);
	} else if (mode == 2) {
		vec2 p = uv - center;
		p.x *= aspect;
		float dist = length(p) / 0.92;
		float radius = (1.0 - progress) * 1.18;
		float cover = 1.0 - smoothstep(radius - 0.015, radius + 0.015, dist);
		cover *= step(0.001, progress);
		float ring = smoothstep(radius - 0.12, radius - 0.055, dist)
			* (1.0 - smoothstep(radius - 0.055, radius + 0.005, dist));
		vec3 color = mix(ink.rgb, accent.rgb, ring * 0.72);
		color = mix(color, highlight.rgb, smoothstep(radius - 0.035, radius, dist)
			* (1.0 - smoothstep(radius, radius + 0.02, dist)) * 0.7);
		out_color = vec4(color, cover);
	} else if (mode == 3) {
		float diag = clamp((uv.x + (uv.y - 0.5) * 0.55) / 1.28, 0.0, 1.0);
		float sweep = progress * 1.5 - 0.08;
		float cover = 1.0 - smoothstep(sweep - 0.18, sweep, diag);
		cover *= step(0.001, progress);
		float bands = 0.5 + 0.5 * sin(diag * 26.0 - progress * 18.0);
		float band_mask = smoothstep(0.55, 0.95, bands) * cover;
		float edge = cover * (1.0 - cover) * 4.0;
		vec3 color = ink.rgb * (0.86 + 0.24 * (1.0 - uv.y));
		color += accent.rgb * band_mask * 0.32;
		color = mix(color, highlight.rgb, edge * 0.55);
		out_color = vec4(color, cover);
	} else if (mode == 4) {
		float cover = smoothstep(0.0, 0.22, progress) * step(0.001, progress);
		float diag = (uv.x + (uv.y - 0.5) * 0.4) / 1.2;
		float glow = smoothstep(0.55, 0.9, diag) * (1.0 - smoothstep(0.85, 1.0, diag));
		float lines = smoothstep(0.92, 1.0, sin(diag * 34.0 - progress * 6.0) * 0.5 + 0.5);
		vec3 color = ink.rgb * (0.82 + 0.26 * (1.0 - uv.y));
		color = mix(color, accent.rgb, glow * 0.22 + lines * 0.12);
		float vignette = smoothstep(0.42, 0.86, length(uv - vec2(0.5)));
		color *= 1.0 - vignette * 0.35;
		out_color = vec4(color, cover);
	} else {
		float grain = hash(floor(uv * vec2(96.0, 54.0)));
		float wash = soft_noise(uv * vec2(15.0, 9.0));
		float diag = uv.x * 0.72 + (1.0 - uv.y) * 0.28;
		float brush_value = diag * 0.58 + grain * 0.2 + wash * 0.22;
		float low = 1.0 - progress * 1.45;
		float cover = smoothstep(low, low + 0.24, brush_value);
		cover *= step(0.001, progress);
		float edge = cover * (1.0 - cover) * 4.0;
		vec3 gradient = mix(ink.rgb * 0.82, ink.rgb * 1.16 + vec3(0.03, 0.015, 0.005),
			clamp(uv.x * 0.55 + (1.0 - uv.y) * 0.45, 0.0, 1.0));
		vec3 color = mix(gradient, accent.rgb, edge * 0.55);
		color = mix(color, highlight.rgb, pow(edge, 3.0) * 0.55);
		out_color = vec4(color, cover);
	}
	vec4 hot = vec4(flash_color.rgb, flash);
	out_color = mix(out_color, hot, hot.a);
	float border = smoothstep(0.5, 1.0, max(abs(uv.x - 0.5), abs(uv.y - 0.5)) * 2.0);
	vec4 hurt = vec4(pulse_color.rgb, border * pulse);
	return mix(out_color, hurt, hurt.a);
}

void fragment() {
	COLOR = screen_effect(UV);
}
