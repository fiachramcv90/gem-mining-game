shader_type canvas_item;
render_mode unshaded;
// EP2 phase 2: the rock. One material on the one Rock TileMapLayer draws
// all five bands, the vein halo, the carved edges, gems, hazard tells and
// lava. Per pixel it looks up its own tile and the eight around it in
// tile_map, so a wall next to a tunnel erodes, catches light on its top lip
// and crumbles underneath — a tunnel, not a row of missing squares.
// Collision is untouched: the bite is at most 3 px and purely visual.

#include "res://shaders/terrain.gdshaderinc"

// Gem / prize / cracked-rock sprites, one 16×16 cell per atlas column.
uniform sampler2D overlay : filter_nearest, repeat_disable;
// Per band: deep, dark, mid, light, rim.
uniform vec4 ramps[25] : source_color;
// Shaft wall: dark, chisel, fleck. Grass: dark, mid, light.
uniform vec4 wall_ramp[3] : source_color;
uniform vec4 grass_ramp[3] : source_color;
// Lava: crust, deep, mid, hot. Gas: wisp, deep.
uniform vec4 lava_ramp[4] : source_color;
uniform vec4 gas_ramp[2] : source_color;
uniform vec4 glint : source_color = vec4(0.984, 1.0, 0.525, 1.0);

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Ramp index 1 dark / 2 mid / 3 light. grain < 1 tightens the pattern.
int rock_tone(int b, ivec2 wi, float grain) {
	vec2 w = vec2(wi) / grain;
	float speck = hp(wi >> ivec2(1));
	float n;
	float lo = 0.42;
	float hi = 0.62;
	if (b == 0) {
		// Topsoil: soft clods.
		n = 0.55 * vn(w, 11.0) + 0.3 * vn(w + 37.0, 4.0) + 0.15 * speck;
	} else if (b == 1) {
		// Clay: long smears, folded.
		vec2 q = vec2(w.x * 0.42, w.y + 3.0 * sin(w.x * 0.06) + 5.0 * vn(w, 30.0));
		n = 0.6 * vn(q, 6.0) + 0.28 * vn(q + 19.0, 2.6) + 0.12 * speck;
		lo = 0.44;
		hi = 0.66;
	} else if (b == 2) {
		// Sandstone: sediment beds of uneven tone, thin dark partings.
		float y = w.y + 9.0 * vn(w, 34.0) + 1.5 * sin(w.x * 0.09);
		float bed = floor(y / 6.0);
		float inside = y - bed * 6.0;
		if (inside < 1.0 && vn(w, 9.0) > 0.3) {
			return 1;
		}
		n = 0.5 * ht(ivec2(int(bed), 7), 3u) + 0.3 * vn(vec2(w.x * 0.35, y), 4.0) + 0.2 * speck;
		lo = 0.34;
		hi = 0.7;
	} else if (b == 3) {
		// Granite: coarse speckle on a slanted grain, bright mica.
		if (hp(wi + ivec2(31, 77)) > 0.988) {
			return 3;
		}
		n = 0.5 * vn(w, 13.0) + 0.32 * vn(w, 5.0) + 0.18 * speck
			+ 0.08 * sin((w.y - w.x * 0.45) * 0.5);
		lo = 0.43;
		hi = 0.6;
	} else {
		// Bedrock: big dark slabs, thin pale veins.
		float warp = vn(w, 9.0) * 9.0;
		if (abs(vn(w + warp, 23.0) - 0.5) < 0.018) {
			return 3;
		}
		vec2 q = vec2(w.x + w.y * 0.6, w.y - w.x * 0.35);
		n = 0.6 * vn(q, 12.0) + 0.25 * vn(w, 5.0) + 0.15 * speck;
		lo = 0.4;
		hi = 0.68;
	}
	return n < lo ? 1 : (n < hi ? 2 : 3);
}

// How far (0..2 px) an open side bites in, varying along the edge.
int bite(float along, float edge) {
	return int(floor(vn(vec2(along, edge * 11.0), 2.3) * 2.99));
}

bool vein(int col) {
	return col >= 5 && col <= 15;
}

void fragment() {
	ivec2 w = ivec2(floor(world));
	ivec2 t = w >> ivec2(4);
	ivec2 l = w & ivec2(15);
	int col = column_at(t);
	bool hidden = in_the_dark(world);
	float now = ticks(TIME);

	int cu = AIR;
	int cd = AIR;
	int cl = AIR;
	int cr = AIR;
	if (!hidden) {
		cu = column_at(t + ivec2(0, -1));
		cd = column_at(t + ivec2(0, 1));
		cl = column_at(t + ivec2(-1, 0));
		cr = column_at(t + ivec2(1, 0));
	}

	if (hidden) {
		COLOR = wall_ramp[0];
	} else if (col == LAVA) {
		// Molten: flowing blobs, cooled crust, a bright rippling surface.
		int top = cu == AIR ? 1 + int(floor(sin(float(w.x) * 0.35 + now * 2.0) + 0.5)) : -1;
		if (l.y < top) {
			discard;
		}
		float n = vn(vec2(float(w.x) + now * 2.0, float(w.y) * 1.6 - now), 6.0) * 0.8
			+ 0.3 * vn(vec2(w) - now * 1.5, 3.0);
		int c = n < 0.32 ? 0 : (n < 0.55 ? 1 : (n < 0.84 ? 2 : 3));
		if (cu == AIR && l.y <= top + 1) {
			c = l.y == top || hp(w) > 0.5 ? 3 : 2;
		}
		COLOR = lava_ramp[c];
	} else {
		bool u = cu == AIR;
		bool d = cd == AIR;
		bool lf = cl == AIR;
		bool rt = cr == AIR;
		bool turf = u && t.y == 0 && col != WALL;

		// Distance into the rock from each open side, after erosion.
		int du = u ? l.y - (turf ? 0 : bite(float(w.x), float(t.y))) : 99;
		int dd = d ? 15 - l.y - bite(float(w.x), float(t.y) + 0.5) : 99;
		int dl = lf ? l.x - bite(float(w.y), float(t.x) + 0.25) : 99;
		int dr = rt ? 15 - l.x - bite(float(w.y), float(t.x) + 0.75) : 99;
		// Round off outer corners.
		int corner = min(min(du + dl, du + dr), min(dd + dl, dd + dr));
		if (min(min(du, dd), min(dl, dr)) < 0 || corner < 3) {
			discard;
		}

		int b = band_at(w);
		vec4 c;
		if (col == WALL) {
			// The unbreakable shaft wall: hatched, cold — reads "no".
			float n = 0.6 * vn(vec2(w), 9.0) + 0.4 * hp(w >> ivec2(1));
			bool hatch = ((w.x + w.y) & 7) == 0 && vn(vec2(w), 13.0) > 0.42;
			c = wall_ramp[hatch ? 2 : (n > 0.56 ? 1 : 0)];
			if (du == 0) {
				c = wall_ramp[2];
			}
		} else {
			// Ring rock around a vein: the same material, a step darker and
			// tighter-grained. The outline wobbles so it reads as geology.
			// It wobbles under half a tile, so only the three tiles nearest this
			// corner matter: if they all agree there is no outline here.
			bool halo = vein(col);
			if (col <= 9) {
				ivec2 side = ivec2(l.x > 7 ? 1 : -1, l.y > 7 ? 1 : -1);
				if (vein(side.x > 0 ? cr : cl) != halo || vein(side.y > 0 ? cd : cu) != halo
						|| vein(column_at(t + side)) != halo) {
					vec2 jit = (vec2(vn(vec2(w), 5.0), vn(vec2(w) + 71.0, 5.0)) - 0.5) * 9.0;
					int near = column_at((w + ivec2(floor(jit))) >> ivec2(4));
					halo = near == AIR ? halo : vein(near);
				}
			}
			int tone = rock_tone(b, w, halo ? 0.55 : 1.0);
			if (halo) {
				tone = max(tone - 1, 0);
				if (hp(w + ivec2(5, 90)) > 0.95) {
					tone = 0;
				}
			}
			// Things in the ground: roots and pebbles, shells, bones.
			if (col <= 4 && !halo) {
				float pick = ht(t, 11u);
				if (pick < 0.03) {
					int which = b == 0 ? 2 : (b == 1 ? 5 : (b == 2 ? (pick < 0.015 ? 5 : 6) : 7));
					int m = decal_at(which, l);
					tone = m > 0 ? m : tone;
				}
			}
			// The carved edge: lit top lip, dark sides, crumbling underside.
			if (dd <= 2 && (dd == 0 || hp(w + ivec2(3, 41)) > 0.35 * float(dd))) {
				tone = max(tone - 2 + dd, 0);
			}
			if (dl == 0 || dr == 0 || dd == 0) {
				tone = 0;
			}
			if (du == 0) {
				tone = 4;
			} else if (du == 1) {
				tone = min(tone + 1, 3);
			}
			c = ramps[b * 5 + tone];

			// Turf on the surface line, hanging a ragged fringe.
			if (turf) {
				int hang = 2 + int(hp(ivec2(w.x, 9)) * 3.5);
				if (l.y < hang) {
					c = grass_ramp[l.y == 0 ? (hp(ivec2(w.x, 4)) > 0.55 ? 2 : 1)
						: (l.y == hang - 1 ? 0 : 1)];
				}
			}
			// Rock touching lava glows along the seam.
			int hot = min(min(cu == LAVA ? l.y : 9, cd == LAVA ? 15 - l.y : 9),
				min(cl == LAVA ? l.x : 9, cr == LAVA ? 15 - l.x : 9));
			if (hot == 0 || (hot == 1 && hp(w) > 0.5)) {
				c = lava_ramp[hot];
			}

			if (col >= 10) {
				float r = ht(t, 5u);
				if (col >= 17 && col <= 20) {
					// Gas: a pocket with wisps rising out of it.
					vec4 o = texelFetch(overlay, ivec2(col * 16 + l.x, l.y), 0);
					c = o.a > 0.5 ? o : c;
					for (int i = 0; i < 2; i++) {
						float fi = float(i);
						float x = 5.0 + fi * 6.0
							+ sin(float(l.y) * 0.75 + now * 3.0 + fi * 2.4 + r * 6.0) * 2.0;
						float gap = fract((float(l.y) + now * 6.0) / 9.0 + fi * 0.4 + r);
						if (l.y < 13 && abs(float(l.x) - x) < 0.8 && gap < 0.62) {
							c = gas_ramp[gap < 0.36 ? 0 : 1];
						}
					}
				} else {
					vec4 o = texelFetch(overlay, ivec2(col * 16 + l.x, l.y), 0);
					if (o.a > 0.5) {
						c = o;
						// A glint slides across each stone every few seconds.
						float sweep = fract(TIME * 0.22 * motion + r) * 150.0;
						bool stone = max(max(o.r, o.g), o.b) > 0.4;
						if (col <= 15 && stone && motion > 0.0
								&& abs(float(l.x + l.y) - sweep) < 1.0) {
							c = glint;
						}
					} else if (col >= 21 && motion > 0.0) {
						// Cracked rock sheds dust.
						int fall = int(fract(now * 0.8 + r) * 22.0);
						if (l.x == 3 + int(r * 9.0) && l.y == fall) {
							c = ramps[b * 5 + 4];
						}
					}
				}
			}
		}
		COLOR = c;
	}
}
