shader_type canvas_item;
render_mode unshaded;
// EP2: everything BEHIND the rock, on one full-screen quad.
//   Below ground — the tunnel backwall: dark band rock with chisel marks,
//   shaded where it meets the walls, with roots, stalactites, mushrooms and
//   rubble where a tunnel has a ceiling or floor for them, old timber
//   frames from the crew that dug here first, and dust drifting in the air.
//   Above ground — the sky, by day or dusk: dithered bands, drifting
//   clouds, three parallax ridges, grass on the surface line; stars if you
//   fly high enough.
// Generated per WORLD pixel: no textures to stream, no tile layers.

#include "res://shaders/terrain.gdshaderinc"

uniform vec2 view_size = vec2(440.0, 880.0);
uniform float world_px = 3.0;
uniform vec2 world_origin = vec2(0.0);
// 1 = dusk (behind the title), 0 = day.
uniform float dusk = 0.0;

// Per band: wall, mark, and the ramp its decor is drawn in.
uniform vec4 walls[5] : source_color;
uniform vec4 marks[5] : source_color;
uniform vec4 decor[20] : source_color;
uniform vec4 mote[5] : source_color;
uniform vec4 timber[3] : source_color;
uniform vec4 grass_ramp[3] : source_color;
// Horizon upwards; ridges far to near; cloud body/top; sun core/rim; star.
uniform vec4 day_sky[5] : source_color;
uniform vec4 dusk_sky[7] : source_color;
uniform vec4 day_ridge[3] : source_color;
uniform vec4 dusk_ridge[3] : source_color;
uniform vec4 day_cloud[2] : source_color;
uniform vec4 dusk_cloud[2] : source_color;
uniform vec4 day_sun[2] : source_color;
uniform vec4 dusk_sun[2] : source_color;
uniform vec4 star : source_color;

const float BAYER[16] = {
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
};

float ridge(int which, float x) {
	if (which == 0) {
		return 48.0 + 10.0 * sin(x * 0.041 + 1.0) + 5.0 * sin(x * 0.113);
	}
	if (which == 1) {
		return 26.0 + 6.0 * sin(x * 0.068 + 3.0) + 3.0 * sin(x * 0.217);
	}
	// The near ridge carries a treeline.
	float cell = floor(x / 7.0);
	float tall = 4.0 + 7.0 * ht(ivec2(int(cell), 3), 21u);
	float tree = tall - abs(x - cell * 7.0 - 3.0) * 2.0;
	return 11.0 + 4.0 * sin(x * 0.083) + 2.0 * sin(x * 0.31 + 2.0) + max(tree, 0.0);
}

vec4 sky(ivec2 w, vec2 cam) {
	float alt = float(-w.y);
	bool night = (BAYER[(w.x & 3) + (w.y & 3) * 4] + 0.5) / 16.0 < dusk;
	// Farther layers follow the camera more, so they seem to move less.
	for (int i = 2; i >= 0; i--) {
		float follow = 0.72 - 0.24 * float(i);
		float x = float(w.x) - floor(cam.x * follow);
		if (alt <= floor(ridge(i, x))) {
			return night ? dusk_ridge[i] : day_ridge[i];
		}
	}
	float far_x = float(w.x) - floor(cam.x * 0.9);
	float drift = floor(TIME * 1.5 * motion);
	float puff = vn(vec2((far_x + drift) * 0.55 + 40.0, float(w.y) * 1.7), 12.0)
		+ 0.18 * vn(vec2(far_x + drift, float(w.y)), 4.0) - abs(alt - 128.0) / 110.0;
	if (puff > 0.72) {
		int top = puff > 0.86 ? 1 : 0;
		return night ? dusk_cloud[top] : day_cloud[top];
	}
	// One sun: it climbs as dusk turns to day.
	vec2 sun_at = floor(mix(vec2(40.0, 112.0), vec2(34.0, 66.0), dusk));
	float r = length(vec2(far_x, alt) - sun_at);
	float size = floor(mix(8.0, 13.0, dusk));
	if (r < size) {
		int rim = r > size - 2.5 ? 1 : 0;
		return night ? dusk_sun[rim] : day_sun[rim];
	}
	// Bands of flat colour with a two-row checker where they meet.
	float a = alt + (((w.x + w.y) & 1) == 0 ? 2.0 : 0.0);
	int s;
	if (night) {
		s = int(a > 40.0) + int(a > 58.0) + int(a > 80.0) + int(a > 106.0)
			+ int(a > 134.0) + int(a > 170.0);
	} else {
		s = int(a > 76.0) + int(a > 156.0) + int(a > 330.0) + int(a > 460.0);
	}
	if (night ? alt > 100.0 : alt > 340.0) {
		float k = ht(ivec2(int(far_x), w.y), 31u);
		if (k > 0.9965 && fract(k * 9973.0 + ticks(TIME) * 0.15) > 0.12) {
			return star;
		}
	}
	return night ? dusk_sky[s] : day_sky[s];
}

// The old crew's timber: here and there a three-tile frame of two posts and
// a lintel, buried until you dig through it. Returns 0 none, 1..3 = ramp.
int timber_at(ivec2 w) {
	ivec2 size = ivec2(208, 144);
	ivec2 c = ivec2(floor(vec2(w) / vec2(size)));
	if (c.y < 0 || ht(c, 41u) > 0.6) {
		return 0;
	}
	ivec2 at = ivec2(int(ht(c, 43u) * 9.0), 1 + int(ht(c, 47u) * 5.0)) * 16;
	ivec2 p = w - c * size - at;
	if (p.x < 0 || p.x > 47 || p.y < 0 || p.y > 31) {
		return 0;
	}
	int part = 0;
	int shade = 0;
	if (p.y >= 2 && p.y <= 6) {
		part = 1;
		shade = p.y - 2;
	} else if (p.y > 6 && ((p.x >= 5 && p.x <= 9) || (p.x >= 38 && p.x <= 42))) {
		part = 1;
		shade = p.x >= 38 ? p.x - 38 : p.x - 5;
	} else if (p.y > 6 && p.y < 16) {
		// Corner braces.
		int q = min(abs(p.x - 9 - (15 - p.y)), abs(38 - p.x - (15 - p.y)));
		if (q <= 1) {
			return q == 0 ? 2 : 1;
		}
	}
	if (part == 0) {
		return 0;
	}
	if (shade == 4 || hp(w * ivec2(1, 3)) > 0.93) {
		return 1;
	}
	return shade == 0 ? 3 : 2;
}

void fragment() {
	vec2 p = UV * view_size;
	float scale = max(world_px, 0.001);
	ivec2 w = ivec2(floor((p - world_origin) / scale));
	ivec2 t = w >> ivec2(4);
	ivec2 l = w & ivec2(15);
	if (in_the_dark(vec2(w))) {
		COLOR = marks[4];
	} else if (w.y < 0) {
		// Blades on the turf (rock.gdshader draws the turf itself).
		int under = column_at(ivec2(t.x, 0));
		int blade = int(hp(ivec2(w.x, 23)) * 5.0) - 1;
		if (-w.y <= blade && under != AIR && under != WALL) {
			COLOR = grass_ramp[-w.y == blade ? 2 : 1];
		} else {
			COLOR = sky(w, (view_size * 0.5 - world_origin) / scale);
		}
	} else {
		int b = band_at(w);
		vec4 c = walls[b];
		int col = column_at(t);
		// Under solid rock only the eroded rim can ever show: skip the detail.
		if (col == AIR) {
			float streak = vn(vec2(w) * vec2(1.0, 0.4), 4.0) + 0.25 * vn(vec2(w), 17.0);
			bool ring = l.y % 8 == 7 && hp(w + ivec2(91, 17)) > 0.5;
			if (streak > 0.86 || ring) {
				c = marks[b];
			}
			int wood = timber_at(w);
			if (wood > 0) {
				c = timber[wood - 1];
			}
			bool roof = column_at(t + ivec2(0, -1)) != AIR;
			int below = column_at(t + ivec2(0, 1));
			bool flr = below != AIR && below != LAVA;
			bool lf = column_at(t + ivec2(-1, 0)) != AIR;
			bool rt = column_at(t + ivec2(1, 0)) != AIR;
			// Contact shadow, dithered out: deep under a roof, thin at walls.
			int shade = 0;
			shade = max(shade, roof ? 7 - l.y : 0);
			shade = max(shade, lf ? 4 - l.x : 0);
			shade = max(shade, rt ? l.x - 11 : 0);
			if (shade > 0 && float(shade) / 5.0 > (BAYER[(w.x & 3) + (w.y & 3) * 4] + 0.5) / 16.0) {
				c = marks[b];
			}
			// Growths and debris, only where a surface holds them up.
			float pick = ht(t, 61u);
			int m = 0;
			if (roof && t.y > 0 && pick < 0.3) {
				m = decal_at(b == 0 ? 0 : 1, l);
			} else if (flr && pick > 0.68) {
				m = decal_at(pick > 0.88 && b < 3 ? 3 : 4, l);
			}
			if (m > 0) {
				c = decor[b * 4 + m - 1];
			}
			// Motes: one per 20 px cell, each on its own slow path.
			if (motion > 0.0) {
				float now = ticks(TIME);
				float dir = b == 1 ? 9.0 : (b == 4 ? -5.0 : 2.5);
				vec2 q = vec2(w) - vec2(0.0, now * dir);
				ivec2 cell = ivec2(floor(q / 20.0));
				float r = ht(cell, 71u);
				vec2 at = vec2(3.0 + 13.0 * r, 3.0 + 13.0 * ht(cell, 73u));
				at.x += b == 1 ? 0.0 : 2.0 * sin(now * 0.7 + r * 20.0);
				vec2 off = floor(q - vec2(cell) * 20.0) - floor(at);
				bool on = off.x == 0.0 && (off.y == 0.0 || (b == 1 && off.y == 1.0));
				if (on && r > 0.45 && (b != 3 || fract(now * 0.6 + r * 7.0) > 0.4)) {
					c = mote[b];
				}
			}
		}
		COLOR = c;
	}
}
