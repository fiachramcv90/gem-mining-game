// EP2 phase 2: shared by rock.gdshader and backwall.gdshader. Everything is
// keyed to WORLD pixels (1 world px = 1 art px), so nothing tiles visibly
// and nothing swims with the camera. Colours come in as palette uniforms;
// the shaders only ever pick a swatch, they never blend new colours.

// One byte per tile, wrapped: the tile's atlas column (Mine.gd), 255 = air.
uniform sampler2D tile_map : filter_nearest, repeat_enable;
// 128×128 random lattice; linear filtering makes it value noise.
uniform sampler2D noise_tex : filter_linear, repeat_enable;
// 8 small motifs, 16×16 each, R = palette ramp index (0 = empty).
uniform sampler2D decals : filter_nearest, repeat_disable;
// 0 = reduce-motion: every TIME-driven detail holds still.
uniform float motion = 1.0;
// Tile depths where Clay / Sandstone / Granite / Bedrock begin.
uniform vec4 band_starts = vec4(40.0, 120.0, 260.0, 450.0);

// What the darkness overlay leaves open (Darkness.gd), world px: the lit
// disc (xy, radius) plus lava glows, flares and a lit room. Unset = everything.
uniform vec3 lamp = vec3(0.0, 0.0, 1.0e6);
uniform int reveal_count = 0;
uniform vec3 reveals[13];

const int AIR = 255;
const int WALL = 16;
const int LAVA = 23;

int column_at(ivec2 t) {
	return int(texelFetch(tile_map, t & ivec2(255), 0).r * 255.0 + 0.5);
}

// True where the overlay is fully opaque: nothing drawn there can show.
bool in_the_dark(vec2 p) {
	vec2 q = p - lamp.xy;
	if (dot(q, q) <= lamp.z * lamp.z) {
		return false;
	}
	for (int i = 0; i < reveal_count; i++) {
		q = p - reveals[i].xy;
		if (dot(q, q) <= reveals[i].z * reveals[i].z) {
			return false;
		}
	}
	return true;
}

// Value noise with features about s world px across.
float vn(vec2 w, float s) {
	return textureLod(noise_tex, (w / s + 0.5) / 128.0, 0.0).r;
}

// Per-pixel random.
float hp(ivec2 w) {
	return texelFetch(noise_tex, w & ivec2(127), 0).r;
}

// Per-tile / per-cell random that doesn't repeat with the lattice.
float ht(ivec2 c, uint salt) {
	uint n = uint(c.x) * 374761393u + uint(c.y) * 668265263u + salt * 2246822519u;
	n = (n ^ (n >> 13u)) * 1274126177u;
	return float((n ^ (n >> 16u)) & 65535u) / 65535.0;
}

// The band whose material shows at a world pixel: neighbouring bands
// interlock over a few tiles instead of meeting on a ruled line.
int band_at(ivec2 w) {
	vec2 f = vec2(w);
	float d = f.y / 16.0;
	// The noise shifts a depth by 4 tiles at most: elsewhere it can't matter.
	vec4 gap = abs(vec4(d) - band_starts);
	if (min(min(gap.x, gap.y), min(gap.z, gap.w)) <= 4.0) {
		d += (vn(f, 21.0) - 0.5) * 6.0 + (vn(f + 53.0, 6.0) - 0.5) * 2.0;
	}
	return int(d >= band_starts.x) + int(d >= band_starts.y)
		+ int(d >= band_starts.z) + int(d >= band_starts.w);
}

int decal_at(int which, ivec2 l) {
	return int(texelFetch(decals, ivec2(which * 16 + l.x, l.y), 0).r * 255.0 + 0.5);
}

// TIME in 1/8 s steps: pixel art moves in ticks.
float ticks(float time) {
	return floor(time * 8.0) / 8.0 * motion;
}
