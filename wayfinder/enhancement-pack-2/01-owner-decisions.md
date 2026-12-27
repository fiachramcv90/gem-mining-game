# EP2 — owner decisions (2026-12-19)

Enhancement Pack 2 is the "glow-up": better world art, light, HUD, story
and sound, planned from the review page and mocked up on the Claude Design
canvas "Gem Miner new look". The owner settled the open questions after
seeing the mockups. Each line below reopens or settles something the
binding spec ([`0014-final-spec.md`](../assets/0014-final-spec.md)) had
closed, so this file is the record.

## 1. Art pipeline: AI generation allowed as a starting point

**Was (0008 / spec §7):** AI and Claude only for the palette, references and
procedural code; every final sprite hand-made in Pixelorama.

**Now:** the owner may generate sprites and backdrops with outside image
tools (Gemini named), from the prompts in
[`02-art-brief.md`](02-art-brief.md). Every generated image is snapped to
the 16 px grid and the Resurrect-64 palette with `tools/art/snap.py`, then
finished by hand in Pixelorama before it ships. The palette and the
reserve-saturation rule are unchanged: rock stays earthy; gems, lava, the
prize and the robot own the saturated hues. Procedural code stays the lane
for rock, light, sky and juice.

## 2. Fixed-origin stick: kept

**Was:** spec §2 recorded that a naive fixed-origin stick "felt bad" in the
0004 prototype; session 8 shipped one as an opt-in for accessibility,
pending sign-off.

**Now:** the owner played it and it "worked quite well". It stays as a
title-screen option (`Settings.stick_fixed`). The trailing stick remains
the default, since nothing here says to change that.

## 3. Story: "The Deep Crew"

**Was:** "Story / NPCs out of scope."

**Now in scope**, as pitched on the review page: the Hollow Ridge mine;
Wren, the crew's radio operator, as the voice on the radio; Heartstone
shards to find; journal pages that fill the Miner's Log; one set-piece room
per band; the Heart at 700 m, then New Game+. It lands in EP2 phase 5, after
the world art and light, and gets its own spec pass before any code.

**Outline approved 2026-12-27:** [`03-story-outline.md`](03-story-outline.md),
with its three recommendations: the fifth shard is inside the digger, shards
can't be sold, and after the ending the mine stays open with an optional
Second Shift. Step 1's spec: [`04-voice-and-pages.md`](04-voice-and-pages.md).

## 4. World art: rolled out in one pass (2026-12-27)

**Was:** a Topsoil + Clay look-dev slice for approval first, gated on the
iPhone memory reading.

**Now:** the owner said to start on the world art and to go further where it
could be improved, so all five bands, the surface, the robot and the title
landed together, on a PR that is the approval step. The memory gate fell
away because the design changed: no extra tile layers (see
`TerrainMap.gd`).

**Also reopened:** spec §7's "one reused CanvasItem shader". There are now
three (darkness, backwall, rock), each a single pass. The frame rate on a
real iPhone is the check on that.

## Not changed

The §9 hub census (four actions + Miner's Log + ♥ + 💾), the economy, the
darkness-hides-tells rule (the new headlamp is looks only: it dims the half
behind you inside the lit disc and never reveals past it, see
`WorldgenConfig.headlamp_rear_dim`), and the §12 streaming window.
