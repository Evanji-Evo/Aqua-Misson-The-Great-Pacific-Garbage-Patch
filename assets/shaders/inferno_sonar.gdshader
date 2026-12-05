shader_type canvas_item;

const int MAX_TRASH = 32;
const int MAX_HAZARDS = 16;

uniform float time_sec = 0.0;
uniform float pixel_res = 96.0;
uniform float sweep_angle = 0.0;
uniform float ping_radius = -1.0; // Normalized 0.0..1.0 when pinging, < 0 when idle
uniform vec2 world_offset = vec2(0.0);

uniform int trash_count = 0;
uniform vec2 trash_pos[MAX_TRASH];
uniform float trash_intensity[MAX_TRASH];

uniform int hazard_count = 0;
uniform vec2 hazard_pos[MAX_HAZARDS];
uniform float hazard_intensity[MAX_HAZARDS];

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += amp * value_noise(p);
		p = p * 2.03 + vec2(17.1, 31.7);
		amp *= 0.5;
	}
	return v;
}

vec3 inferno(float t) {
	t = clamp(t, 0.0, 1.0);
	vec3 c0 = vec3(0.015, 0.008, 0.045); // Deep obsidian-violet
	vec3 c1 = vec3(0.19, 0.04, 0.37);    // Indigo-purple
	vec3 c2 = vec3(0.58, 0.12, 0.38);    // Magenta-crimson
	vec3 c3 = vec3(0.89, 0.35, 0.14);    // Fiery orange-red
	vec3 c4 = vec3(0.99, 0.72, 0.14);    // Solar yellow
	vec3 c5 = vec3(0.99, 0.99, 0.76);    // Incandescent white-yellow

	if (t < 0.22) {
		return mix(c0, c1, t / 0.22);
	} else if (t < 0.45) {
		return mix(c1, c2, (t - 0.22) / 0.23);
	} else if (t < 0.68) {
		return mix(c2, c3, (t - 0.45) / 0.23);
	} else if (t < 0.86) {
		return mix(c3, c4, (t - 0.68) / 0.18);
	}
	return mix(c4, c5, (t - 0.86) / 0.14);
}

void fragment() {
	// Quantize UV to pixel-art radar grid
	vec2 puv = (floor(UV * pixel_res) + 0.5) / pixel_res;
	vec2 centered = (puv - vec2(0.5)) * 2.0; // -1.0 .. 1.0
	float r = length(centered);

	// Circular radar bezel mask
	if (r > 0.98) {
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	} else if (r > 0.93) {
		// Pixelated dark metallic bezel ring
		float rim = smoothstep(0.98, 0.93, r);
		vec3 bezel_col = mix(vec3(0.10, 0.04, 0.16), vec3(0.42, 0.16, 0.34), rim);
		COLOR = vec4(bezel_col, 1.0);
	} else {
		// Normalized radar coordinates (-1..1 inside display)
		vec2 radar_pos = centered / 0.93;
		float rr = length(radar_pos);
		float angle = atan(radar_pos.y, radar_pos.x); // -PI..PI

		// 1. Real-life ocean acoustic clutter (scrolling fBm + animated sonar speckle)
		vec2 world_p = radar_pos * 4.5 + world_offset;
		float ocean_clutter = fbm(world_p + vec2(time_sec * 0.12, -time_sec * 0.08));
		float grain = hash21(floor(puv * pixel_res) + floor(time_sec * 12.0));
		float energy = 0.06 + ocean_clutter * 0.17 + (grain - 0.5) * 0.06;

		// Slight radial attenuation near outer rim
		energy *= mix(1.08, 0.72, rr);

		// 2. Continuous rotating radar sweep beam with phosphor trail
		float delta_ang = mod(sweep_angle - angle + 6.2831853, 6.2831853);
		float sweep_trail = exp(-delta_ang * 2.8) * (0.24 + ocean_clutter * 0.16);
		float sweep_edge = smoothstep(0.09, 0.0, delta_ang) * 0.32;
		energy += (sweep_trail + sweep_edge) * smoothstep(1.0, 0.05, rr);

		// 3. Expanding active Sonar Ping wave ([K])
		if (ping_radius >= 0.0) {
			float ring_dist = abs(rr - ping_radius);
			float ring_wave = exp(-ring_dist * 26.0) * (0.72 + grain * 0.25);
			float wake = smoothstep(ping_radius, max(ping_radius - 0.22, 0.0), rr) * step(rr, ping_radius) * 0.18;
			energy += ring_wave + wake;
		}

		// 4. Detected Trash Inferno Echoes (organic noisy heat blobs, NOT flat dots)
		for (int i = 0; i < MAX_TRASH; i++) {
			if (i >= trash_count) {
				break;
			}
			float inten = trash_intensity[i];
			if (inten <= 0.01) {
				continue;
			}
			vec2 d = radar_pos - trash_pos[i];
			float dist = length(d);
			if (dist < 0.24) {
				float n = fbm(d * 18.0 + vec2(float(i) * 3.7, time_sec * 1.4));
				float warped_dist = dist + (n - 0.5) * 0.055;
				float core = exp(-warped_dist * warped_dist * 170.0);
				float halo = exp(-warped_dist * 13.0) * (0.45 + 0.55 * n);
				energy += (core * 0.95 + halo * 0.48) * inten;
			}
		}

		// 5. Nearby Hazard Acoustic Signatures (Krakens, Tornadoes, Whirlpools)
		for (int i = 0; i < MAX_HAZARDS; i++) {
			if (i >= hazard_count) {
				break;
			}
			float inten = hazard_intensity[i];
			if (inten <= 0.01) {
				continue;
			}
			vec2 d = radar_pos - hazard_pos[i];
			float dist = length(d);
			if (dist < 0.28) {
				float n = fbm(d * 14.0 - vec2(time_sec * 2.2, float(i) * 5.1));
				float pulse = 0.78 + 0.22 * sin(time_sec * 6.0 + float(i));
				float warped_dist = dist + (n - 0.5) * 0.08;
				float blob = exp(-warped_dist * 10.5) * (0.45 + 0.55 * n) * pulse;
				energy += blob * 0.65 * inten;
			}
		}

		// 6. Subtle range rings & crosshairs etched into the radar
		float rings = 0.0;
		for (int r_idx = 1; r_idx <= 4; r_idx++) {
			float target_r = float(r_idx) * 0.25;
			rings = max(rings, smoothstep(0.018, 0.0, abs(rr - target_r)));
		}
		float crosshair = max(
			smoothstep(0.014, 0.0, abs(radar_pos.x)),
			smoothstep(0.014, 0.0, abs(radar_pos.y))
		);
		float grid_mask = max(rings * 0.16, crosshair * 0.11);

		vec3 col = inferno(energy);
		col = mix(col, vec3(0.95, 0.52, 0.24), grid_mask);

		// 7. Crisp center ship marker (bright incandescent pixel marker)
		if (rr < 0.055) {
			col = mix(col, vec3(1.0, 0.98, 0.85), smoothstep(0.055, 0.025, rr));
		}

		COLOR = vec4(col, 1.0);
	}
}
