shader_type canvas_item;
// The §6 darkness overlay: a full-screen quad whose fragment shader darkens
// everything outside the lit view radius (GameState.lit_view_radius(), fed
// per frame as a uniform — the Light track visibly pushes this back), plus
// BOTH self-lit exceptions that pierce the dark: the prize gem's gold
// cross-glint (spec §3/§6) and lava's warm glow (spec §5/§6 — the fair
// exception: Bedrock's headline threat can't cheap-shot, so lava points cut
// the overlay open out to lava_glow_radius and lay a flickering heat tint).
// This is §7's one-reused-shader budget: pure GPU fragment work, no
// per-frame CPU pixels.
//
// EP2 phase 3 look: the dark is the palette's plum (dark_tint), never
// black; the soft edge is an ordered 4×4 Bayer dither quantised to
// dither_steps tones and anchored to WORLD pixels (so it never swims as the
// camera moves); and a headlamp BEAM shapes the light INSIDE the lit disc:
// outside the cone, the outer part of the disc gets a light rear_dim tint.
// The beam never reaches past the lit radius — the disc is exactly the §6
// visibility contract (and the brace rule's radius), on every side.
//
// All positions/lengths are in the viewport's logical pixel space (the
// stretch-mode canvas space the CanvasLayer draws in); the script converts
// world -> screen via the canvas transform, so camera zoom is included.

uniform vec2 view_size = vec2(440.0, 880.0);
uniform vec2 light_pos = vec2(220.0, 440.0);
uniform float lit_radius = 672.0;
uniform float edge_softness = 72.0;
uniform float max_alpha = 1.0;
uniform vec4 dark_tint : source_color = vec4(0.18, 0.133, 0.184, 1.0);

// Headlamp: facing (unit, screen space), the cosine of the cone's
// half-angle, the rear tint's strength (0 = no beam, plain disc) and where
// it starts, as a fraction of the lit radius.
uniform vec2 facing = vec2(0.0, 1.0);
uniform float cone_cos = 0.83;
uniform float rear_dim = 0.25;
uniform float rear_from = 0.5;

// Dither: world pixel size in logical px and the screen position of world
// (0,0), so the Bayer cell is a world pixel. steps <= 0 = smooth (legacy).
uniform float world_px = 3.0;
uniform vec2 world_origin = vec2(0.0);
uniform int dither_steps = 4;

uniform int glint_count = 0;
uniform vec2 glint_pos[4];
uniform float glint_strength[4];
uniform vec4 glint_color : source_color = vec4(1.0, 0.8, 0.27, 1.0);
uniform float glint_arm = 34.0;
uniform float glint_thickness = 2.6;

uniform int lava_count = 0;
uniform vec2 lava_pos[8];
uniform float lava_radius = 96.0;
uniform vec4 lava_color : source_color = vec4(1.0, 0.42, 0.12, 1.0);
uniform float lava_heat_alpha = 0.4;

// EP1 flare (spec C4/EP1-10): a scarce, placed, TEMPORARY lit disc dropped
// ahead of the digger — wider than the personal Light bubble, ~10s, then
// fades. It cuts the darkness open like a second light source (no heat
// tint), complementing (never replacing) the permanent+personal Light.
uniform int flare_count = 0;
uniform vec2 flare_pos[4];
uniform float flare_radius[4];
uniform float flare_strength[4];

// EP2: the lamp in one of the crew's rooms, once the digger has lit it. The
// dark opens over the room's box and fades out across room_spill.
uniform float room_light = 0.0;
uniform vec2 room_pos = vec2(0.0);
uniform vec2 room_half = vec2(0.0);
uniform float room_spill = 1.0;

const float BAYER[16] = {
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
};

void fragment() {
	vec2 p = UV * view_size;
	vec2 to_p = p - light_pos;
	float dist = length(to_p);

	float dark = smoothstep(lit_radius - edge_softness, lit_radius, dist);

	// The beam: inside the disc, away from the cone, the outer ring takes a
	// light tint so the lamp reads. Never more than rear_dim, never past the
	// disc. Edges are kept strictly ordered (smoothstep is undefined when
	// edge0 >= edge1: a zero half-angle, or a disc smaller than its edge).
	float along = dist > 0.001 ? dot(to_p / dist, facing) : 1.0;
	float in_cone = smoothstep(cone_cos, cone_cos + max((1.0 - cone_cos) * 0.6, 0.001), along);
	float rear_end = max(lit_radius - edge_softness, 1.0);
	float rear_start = min(lit_radius * rear_from, rear_end - 1.0);
	float rear = rear_dim * (1.0 - in_cone) * smoothstep(rear_start, rear_end, dist);
	dark = max(dark, rear);

	float glow = 0.0;
	for (int i = 0; i < glint_count; i++) {
		vec2 q = p - glint_pos[i];
		float twinkle = 0.65 + 0.35 * sin(TIME * 4.0 + float(i) * 1.7);
		float arm_x = (1.0 - smoothstep(0.0, glint_arm, abs(q.x)))
			* (1.0 - smoothstep(0.0, glint_thickness, abs(q.y)));
		float arm_y = (1.0 - smoothstep(0.0, glint_arm, abs(q.y)))
			* (1.0 - smoothstep(0.0, glint_thickness, abs(q.x)));
		float core = 1.0 - smoothstep(0.0, glint_thickness * 2.5, length(q));
		glow += glint_strength[i] * twinkle * max(max(arm_x, arm_y), core);
	}
	glow = clamp(glow, 0.0, 1.0);

	// Lava's self-lit glow: each point CUTS the darkness open (reveal — the
	// molten tiles underneath actually show) and lays a flickering warm
	// tint (heat) that reads as emitted light even in the lit area.
	float reveal = 0.0;
	float heat = 0.0;
	for (int i = 0; i < lava_count; i++) {
		float d = distance(p, lava_pos[i]);
		float rv = 1.0 - smoothstep(lava_radius * 0.45, lava_radius, d);
		reveal = max(reveal, rv);
		float flicker = 0.8 + 0.2 * sin(TIME * 3.1 + float(i) * 2.3);
		heat = max(heat, rv * rv * flicker);
	}
	dark *= 1.0 - reveal;

	// Flares cut the darkness open the same way the player's lit disc does —
	// a soft-edged reveal that fades with the flare's remaining life.
	float flare_reveal = 0.0;
	for (int i = 0; i < flare_count; i++) {
		float d = distance(p, flare_pos[i]);
		float fr = (1.0 - smoothstep(flare_radius[i] * 0.6, flare_radius[i], d)) * flare_strength[i];
		flare_reveal = max(flare_reveal, fr);
	}
	dark *= 1.0 - flare_reveal;
	if (room_light > 0.0) {
		float d = length(max(abs(p - room_pos) - room_half, vec2(0.0)));
		dark *= 1.0 - (1.0 - smoothstep(0.0, room_spill, d)) * room_light;
	}

	// Quantise the edge to a few tones and dither them in world pixels: a
	// pixel is either fully tinted or clear, never half-transparent, so
	// beyond the radius (dark == 1) every pixel stays opaque — the
	// tell-hiding contract is unchanged.
	if (dither_steps > 0) {
		float steps = float(dither_steps);
		float q = floor(dark * steps + 0.5) / steps;
		ivec2 cell = ivec2(floor((p - world_origin) / max(world_px, 0.001)));
		float threshold = (BAYER[(cell.x & 3) + (cell.y & 3) * 4] + 0.5) / 16.0;
		dark = q > threshold ? 1.0 : 0.0;
		// Lava's warmth falls off in the same dithered steps.
		heat = floor(heat * steps + threshold) / steps;
	}
	dark *= max_alpha;
	float heat_a = heat * lava_heat_alpha;

	// In the dark the tint shows with the glint's gold mixed in; in the lit
	// area the glint lays a soft gold sparkle over the world. Lava's heat
	// tint rides the same output.
	vec3 rgb = dark_tint.rgb * dark + glint_color.rgb * glow + lava_color.rgb * heat;
	COLOR = vec4(min(rgb, vec3(1.0)), clamp(dark + glow + heat_a, 0.0, 1.0));
}
