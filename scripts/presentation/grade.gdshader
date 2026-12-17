shader_type canvas_item;

// Per-map 2D atmosphere grade. Lift/gamma/gain, saturation, warm-cool split,
// colored shadows, light wrap, screen-space bloom, haze, sun shafts, lens flare,
// moving cloud/canopy shade, dappled sun flecks, gentle tilt-shift edges and
// film grain. The screen texture is read through a BackBufferCopy so the world
// beneath this full-screen rect is graded.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float lift : hint_range(-0.2, 0.2) = 0.0;
uniform float gamma : hint_range(0.5, 2.0) = 1.0;
uniform float gain : hint_range(0.5, 2.0) = 1.0;
uniform float saturation : hint_range(0.0, 2.0) = 1.1;
uniform float vignette : hint_range(0.0, 1.0) = 0.3;
uniform float split : hint_range(0.0, 1.0) = 0.5;
uniform vec3 warm = vec3(1.05, 1.0, 0.92);
uniform vec3 cool = vec3(0.92, 0.97, 1.09);
uniform vec3 shadow_tint = vec3(0.80, 0.86, 1.10);
uniform vec3 highlight_tint = vec3(1.10, 1.01, 0.86);
uniform float rolloff : hint_range(0.0, 1.0) = 0.4;
uniform float color_bleed : hint_range(0.0, 1.0) = 0.2;
uniform float bloom : hint_range(0.0, 1.0) = 0.3;
uniform float haze : hint_range(0.0, 1.0) = 0.15;
uniform vec3 haze_color = vec3(1.0, 0.74, 0.48);
uniform float flare : hint_range(0.0, 1.0) = 0.25;
uniform vec2 flare_pos = vec2(0.82, 0.16);
uniform float shafts : hint_range(0.0, 1.0) = 0.2;
uniform float tilt_shift : hint_range(0.0, 1.0) = 0.12;
uniform float grain : hint_range(0.0, 0.1) = 0.02;
// Dynamic light: drifting cloud/canopy shade, warm dapple and sun sway.
uniform float cloud_shade : hint_range(0.0, 1.0) = 0.0;
uniform vec3 shade_tint = vec3(0.72, 0.82, 0.96);
uniform float dapple : hint_range(0.0, 0.5) = 0.0;
uniform float shade_scale : hint_range(0.5, 8.0) = 2.6;
uniform float shade_speed : hint_range(0.0, 0.5) = 0.035;
uniform float shade_drift : hint_range(-1.0, 1.0) = 0.38;
uniform float sun_sway : hint_range(0.0, 0.1) = 0.02;

vec3 sample_soft(vec2 uv, float spread) {
	vec3 sum = texture(screen_texture, clamp(uv + vec2(spread, 0.0), vec2(0.002), vec2(0.998))).rgb;
	sum += texture(screen_texture, clamp(uv + vec2(-spread, 0.0), vec2(0.002), vec2(0.998))).rgb;
	sum += texture(screen_texture, clamp(uv + vec2(0.0, spread * 1.7), vec2(0.002), vec2(0.998))).rgb;
	sum += texture(screen_texture, clamp(uv + vec2(0.0, -spread * 1.7), vec2(0.002), vec2(0.998))).rgb;
	return sum * 0.25;
}

float light_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float light_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	local = local * local * (3.0 - 2.0 * local);
	float bottom = mix(light_hash(cell), light_hash(cell + vec2(1.0, 0.0)), local.x);
	float top = mix(light_hash(cell + vec2(0.0, 1.0)),
		light_hash(cell + vec2(1.0, 1.0)), local.x);
	return mix(bottom, top, local.y);
}

float light_fbm(vec2 p) {
	float value = light_noise(p) * 0.55;
	value += light_noise(p * 2.03 + vec2(3.1, 7.4)) * 0.30;
	value += light_noise(p * 4.11 + vec2(8.6, 1.9)) * 0.15;
	return value;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 original = texture(screen_texture, uv).rgb;

	// Soft tilt-shift blur toward the top and bottom edges.
	vec3 color = original;
	if (tilt_shift > 0.001) {
		float edge = smoothstep(0.24, 0.56, abs(uv.y - 0.5));
		vec3 soft = sample_soft(uv, 0.0042);
		color = mix(color, soft, edge * tilt_shift);
	}

	// Collect blurred neighbours for bloom, light wrap and the bleed tint.
	vec3 blur_sum = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.7853982;
		vec2 offset = vec2(cos(angle), sin(angle) * 1.6) * 0.012;
		blur_sum += texture(screen_texture, clamp(uv + offset, vec2(0.002), vec2(0.998))).rgb;
	}
	vec3 halo = blur_sum / 8.0;
	vec3 bright = max(halo - vec3(0.62), vec3(0.0));
	color += bright * bloom * 0.9;

	// Base grade.
	color = max(color * gain + lift, vec3(0.0));
	color = pow(color, vec3(1.0 / max(gamma, 0.01)));
	float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
	color = mix(vec3(luma), color, saturation);
	color *= mix(cool, warm, split);

	// Colored shadows: blue-violet shade, warm light wraps into dark areas.
	float shadow_mask = 1.0 - smoothstep(0.06, 0.5, luma);
	float high_mask = smoothstep(0.52, 0.96, luma);
	color *= mix(vec3(1.0), shadow_tint, shadow_mask * 0.62);
	color *= mix(vec3(1.0), highlight_tint, high_mask * 0.72);
	color += (halo - vec3(luma)) * color_bleed * (0.28 + shadow_mask * 0.32);
	color += halo * color_bleed * shadow_mask * 0.16;

	// Moving shade and sun flecks: soft cloud/canopy banks drift across the
	// frame while smaller gaps let warm light through and sway with the wind.
	if (cloud_shade > 0.001 || dapple > 0.001) {
		vec2 pattern = uv * vec2(1.7777778, 1.0) * shade_scale;
		vec2 drift = vec2(TIME * shade_speed, TIME * shade_speed * shade_drift);
		float banks = smoothstep(0.44, 0.72, light_fbm(pattern + drift));
		float leaves = smoothstep(0.52, 0.78,
			light_fbm(pattern * 1.87 - drift * 0.7 + vec2(5.2, 1.7)));
		float shade = clamp(banks * 0.7 + leaves * 0.4, 0.0, 1.0);
		color = mix(color, color * shade_tint, shade * cloud_shade);
		color += highlight_tint * leaves * (1.0 - banks * 0.55) * dapple;
	}

	// Smooth highlight rolloff keeps bright skies from clipping hard.
	vec3 rolled = color / (1.0 + max(color - vec3(0.7), vec3(0.0)) * 1.4);
	color = mix(color, rolled, rolloff);

	// Atmospheric haze gradient: heavier toward the horizon and lower frame.
	float haze_mask = haze * (0.22 + 0.58 * smoothstep(0.05, 0.95, uv.y));
	color = mix(color, haze_color, clamp(haze_mask, 0.0, 0.55));

	// The sun wanders a little so flares and shafts breathe across the frame.
	vec2 sun_point = flare_pos + vec2(sin(TIME * 0.11), cos(TIME * 0.07)) * sun_sway;

	// Warm sun shafts from the flare point.
	if (shafts > 0.001) {
		vec2 delta = sun_point - uv;
		delta.x *= 1.7777778;
		float ray_angle = atan(delta.y, delta.x);
		float rays = pow(max(0.0, sin(ray_angle * 13.0 + sin(ray_angle * 4.0) * 2.2)), 5.0);
		float ray_fade = smoothstep(0.0, 0.28, length(uv - sun_point))
			* (1.0 - smoothstep(0.35, 1.05, length(uv - sun_point)));
		color += highlight_tint * rays * ray_fade * shafts * 0.3;
	}

	// Lens flare: warm core, soft halo, horizontal streak and an opposite ghost.
	if (flare > 0.001) {
		vec2 fp = sun_point;
		float d = length((uv - fp) * vec2(1.0, 1.7777778));
		float core = exp(-d * d * 190.0);
		float halo_glow = exp(-d * 9.5) * 0.38;
		float streak = exp(-abs(uv.y - fp.y) * 110.0) * exp(-abs(uv.x - fp.x) * 6.5) * 0.32;
		vec2 ghost_pos = vec2(0.5) + (vec2(0.5) - fp) * 0.72;
		float ghost = exp(-pow(length((uv - ghost_pos) * vec2(1.0, 1.7777778)) * 11.0, 2.0)) * 0.12;
		color += highlight_tint * (core + halo_glow + streak + ghost) * flare;
	}

	// Vignette and a light film grain.
	float distance_from_centre = distance(uv, vec2(0.5));
	color *= 1.0 - vignette * smoothstep(0.32, 0.95, distance_from_centre);
	float noise = fract(sin(dot(floor(uv * vec2(640.0, 360.0)), vec2(12.9898, 78.233))) * 43758.5453);
	color += (noise - 0.5) * grain;
	COLOR = vec4(max(color, vec3(0.0)), 1.0);
}
