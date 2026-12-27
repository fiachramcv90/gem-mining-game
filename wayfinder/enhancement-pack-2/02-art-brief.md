# EP2 — art brief: what to make, and Gemini prompts

What the owner can generate with an outside tool (Gemini), how to prompt it,
and how each image gets into the game. The look to match is the Claude
Design canvas "Gem Miner new look" (title, surface, mine, garage, parts
kit). Rock textures, light, sky and HUD are drawn in code; this brief only
covers pieces that are better drawn than coded.

**Status, 2026-12-27:** the game now has code-drawn versions of the robot
with its upgrades (1a–1c), the six gems (1d) and the headframe and garage
exterior (2a). Nothing is waiting on you. Generate those only if you want to
beat what's there; the most useful pieces now are the **garage interior
(2b)** and the **Deep Crew set (3a–3d)**.

## The workflow (every asset)

1. Paste the **style block** below, then the asset's prompt, into Gemini.
   Generate 3–4 and keep the best. To change one, upload it back and ask for
   the edit ("same robot, add riveted plates") rather than starting over:
   that keeps the design consistent.
2. Snap it to the grid and palette:
   `python3 tools/art/snap.py gemini.png robot.png --size 16x16 --crop`
   (check `robot@8x.png` by eye; try a different source image if it
   mushes).
3. Clean it up by hand in Pixelorama: fix stray pixels, make the outline
   continuous, check it at 1x.
4. Put the PNG in `art/incoming/` (upload on GitHub, or attach it in chat)
   and say which asset it is. I'll wire it in, and keep the code-drawn
   version as the fallback.

Images that come back soft or off-grid are expected. That's what step 2
is for, so don't spend long fighting the generator for exact pixels.

## Style block (paste before every prompt)

> Pixel art game asset. Strict low-resolution pixel grid shown enlarged:
> every art pixel is a crisp, hard-edged square block of one flat colour. No
> anti-aliasing, no gradients, no blur, no glow, no noise texture, no
> drop shadow on the background. Light comes from the top left. A
> one-pixel dark outline in #2E222F around the object. One object, centred,
> filling most of the frame, on a solid flat magenta #FF00FF background.
> No text, no border, no frame.

## Priority 1: the robot and the gems

These are on screen all the time and get the biggest lift.

### 1a. Robot v2 body: 16×16 (`--size 16x16`)

> A small chunky mining robot seen from the side, facing right, 16×16 pixels.
> Rounded boxy body in bright yellow #F9C22B with orange #F79617 shading on
> the lower half; a glass cockpit dome on top in light blue #8FD3FF with a
> single pale yellow #FBFF86 glint; dark plum #45293F outline and seams;
> two grey metal #9BABB2 skid feet underneath; a small round headlamp on the
> front in #FBFF86. Cute and sturdy, like a tiny bulldozer cab that can
> fly. No drill, no arms (the drill is a separate sprite).

### 1b. Robot v2 upgraded: 16×16 (upload 1a and ask for the edit)

> Same robot, same size and pose. Add: riveted armour plates on the body
> (dark plum seam lines with tiny light rivets), a grey #9BABB2 fuel tank
> strapped to the back, and a small crate rack on top behind the dome.
> Keep every colour from the original.

### 1c. Drill bit: 8×8 (`--size 8x8`)

> A conical drill bit pointing right, 8×8 pixels, grey metal #9BABB2 with
> darker #625565 spiral grooves and a light #C7DCD0 highlight along the top
> edge. Flat base on the left where it attaches.

I'll recolour the groove highlights per drill tier in code (grey, blue,
violet and so on), so only one bit is needed.

### 1d. Gems: six sprites, 12×12 each (`--size 12x12`)

Each tier has its own shape, so a glint at the edge of the light reads
without colour. Generate them one at a time with this template:

> A single cut gemstone, 12×12 pixels, shaped like **[SHAPE]**. Main colour
> **[DEEP]** with the upper-left facets in **[LIGHT]** and one bright pale
> yellow #FBFF86 glint pixel at the top left. Clean faceted silhouette.

| Tier | [SHAPE] | [DEEP] | [LIGHT] |
|---|---|---|---|
| T1 | a rounded nugget | #1EBC73 | #91DB69 |
| T2 | a tall hexagonal prism | #0EAF9B | #30E1B9 |
| T3 | a classic brilliant cut (flat top, pointed bottom) | #4D65B4 | #4D9BE6 |
| T4 | a cluster of three upright crystals | #905EA9 | #A884F3 |
| T5 | a heart | #C32454 | #F04F78 |
| Prize | a four-pointed star | #F79617 | #F9C22B |

## Priority 2: the surface and the garage

### 2a. Headframe tower over the garage: 96×96 (`--size 96x96`)

> A small mining outpost seen from the side: a tall steel lattice headframe
> tower (criss-cross bracing in dark plum #45293F, a big grey #9BABB2 pulley
> wheel at the top, a red #E83B3B beacon light on the very top), standing
> next to a small corrugated-metal garage shed (walls #694F62 with lighter
> #7F708A ridges, dark roof #3E3546) with a wide open doorway glowing warm
> #FBB954 from inside. Flat ground line at the bottom. Side view, 96×96
> pixels.

### 2b. Garage interior (hub backdrop): 110×220 (`--size 110x220`)

> The inside of a small mining garage, portrait, 110×220 pixels, flat side
> view. Corrugated metal back wall (#3E3546 with #45293F ridges) and dark
> wooden beams. Four alcoves, two on top and two below, each lit by one
> hanging bulb (#FBB954): (1) a counter with a balance scale and a crate of
> coloured gems; (2) a blue #4D9BE6 fuel pump with a hose, beside a rack of
> wrenches; (3) a desk with an open logbook, a pinned map with a red route
> line, and a photo; (4) a pegboard of drill bits above a workbench with a
> vise. A plank floor across the bottom quarter with a yellow-and-black
> striped lift platform in the middle. Leave the bottom 12 % plain floor.

Buttons and text go on top in code, so the image must have **no text or
signs**.

## Priority 3: The Deep Crew (story, EP2 phase 5)

### 3a. Wren, the radio operator: 32×32 portrait (`--size 32x32`)

> A head-and-shoulders portrait of a friendly mine radio operator aged about 60, 32×32
> pixels, facing slightly left: big over-ear headset with a small
> microphone boom, grey hair pinned up in a bun, a work jacket in #4D65B4 with a
> collar, warm expression. Skin, hair and jacket in a few flat tones each.
> Background: solid magenta.

### 3b. Heartstone shard: 12×12

> A small jagged glowing crystal shard, 12×12 pixels, soft pink #EAADED
> with deeper #A24B6F facets and a white #FFFFFF core pixel. Looks like a
> broken piece of something bigger.

### 3c. Journal page: 16×16

> A single torn, slightly curled paper page, 16×16 pixels, cream #C7DCD0
> with faint grey #7F708A handwriting lines and a small brown stain.

### 3d. The Heart (final set piece, 700 m): 48×48 (`--size 48x48`)

> A large pulsing heart-shaped stone set into dark rock, 48×48 pixels:
> the stone in pink #EAADED and #A24B6F with a bright white core, cracked
> veins of light spreading into the surrounding rock (#2E222F and
> #323353).

## Not needed from you

Rock textures, tunnel edges and the back wall, the sky, hills, darkness and
headlamp, the HUD, fonts, particles: all code.
