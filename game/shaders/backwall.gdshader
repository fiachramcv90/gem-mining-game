shader_type canvas_item;
// EP2 phase 3: the tunnel backwall. A full-screen quad on a CanvasLayer
// BEHIND the world: wherever no rock tile is drawn (dug-out air, caves,
// the shaft) this shows instead of the engine's grey clear colour — a cool
// indigo wall with chisel marks, generated per WORLD pixel so it never
// tiles, never swims with the camera, and costs one fragment pass and no
// textures or tile layers. Above the surface (world y < 0) it is sky.

uniform vec2 view_size = vec2(440.0, 880.0);
uniform float world_px = 3.0;
uniform vec2 world_origin = vec2(0.0);
uniform vec4 wall : source_color = vec4(0.196, 0.2, 0.325, 1.0);
uniform vec4 chisel : source_color = vec4(0.243, 0.208, 0.275, 1.0);
uniform vec4 seam : source_color = vec4(0.18, 0.133, 0.184, 1.0);
uniform vec4 sky : source_color = vec4(0.302, 0.608, 0.902, 1.0);

uint hash2(ivec2 c) {
	uint n = uint(c.x) * 374761393u + uint(c.y) * 668265263u;
	n = (n ^ (n >> 13u)) * 1274126177u;
	return n ^ (n >> 16u);
}

float hf(ivec2 c) {
	return float(hash2(c) & 65535u) / 65535.0;
}

float value_noise(vec2 w, float s) {
	vec2 g = w / s;
	ivec2 c = ivec2(floor(g));
	vec2 f = fract(g);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hf(c);
	float b = hf(c + ivec2(1, 0));
	float d = hf(c + ivec2(0, 1));
	float e = hf(c + ivec2(1, 1));
	return mix(mix(a, b, u.x), mix(d, e, u.x), u.y);
}

void fragment() {
	vec2 p = UV * view_size;
	ivec2 w = ivec2(floor((p - world_origin) / max(world_px, 0.001)));
	if (w.y < 0) {
		COLOR = sky;
	} else {
		vec4 c = wall;
		// Streaky chisel marks (stretched vertically: drill scoring) plus
		// sparse drill-ring flecks every few rows.
		float streak = value_noise(vec2(float(w.x), float(w.y) * 3.0), 5.0);
		bool ring = (w.y % 6 == 0) && hf(w + ivec2(91, 17)) > 0.55;
		if (streak > 0.68 || ring) {
			c = chisel;
		}
		if (hf(w) > 0.985) {
			c = seam;
		}
		COLOR = c;
	}
}
