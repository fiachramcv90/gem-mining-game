# Gem Miner — Domain Glossary

> Ubiquitous language for the game's design and code. Glossary only — no
> implementation details, no decisions (those live in wayfinder tickets/assets).

## Run

One `surface → descend → dig → return → surface` cycle. A run **ends** when the
player is back at the surface, or when the run is **lost**.

## Mine

The single **persistent** excavation — the same world across every run. Tunnels
the player digs stay dug between runs.

## Surface hub

The minimal above-ground area: sell cargo, refuel/repair, buy upgrades, descend.
No town, and nobody to walk up to: **Wren** is only ever a voice.

## Wallet

The player's banked money. **Never at risk** — untouched by a lost run.

## Cargo

Unsold gems carried in the hold during a run. **Always at risk** — forfeited on a
lost run. Selling cargo at the surface converts it to Wallet money and empties
the hold.

## The three pressures

The resources that gate a run:

- **Fuel** — the clock and **round-trip budget**; ascent spends it too, so it
  must cover the descent *and* the climb home.
- **Cargo capacity** — the greed cap; a full hold stops collection.
- **Hull** — the risk cap; depleted by hazards.

## Darkness

A depth-scaled reduction of the player's view radius. Not a resource and not a
failure state — a **risk multiplier** on Hull (unseen hazards do more damage),
countered by the Light upgrade.

## Run lost

The single failure outcome triggered by fuel-empty or hull-zero: the player
forfeits carried Cargo, keeps Wallet and all upgrades, and respawns at the
surface topped up. There is no separate death penalty for fuel vs hull.

## Round-trip budget

A property of Fuel: it must cover both descent and ascent, because ascending
consumes fuel. This is what turns Fuel from a one-way timer into the game's
central "do I have enough to get home?" decision.

## Band (strata)

A depth range of the mine with its own identity — a name, a baseline **hardness**,
and a signature gem tier. The mine is a stack of bands from the surface down (e.g.
Topsoil → Bedrock). "Deeper" means "a harder band with better gems."

## Hardness

The per-tile resistance to digging: drill time is proportional to it. The
**primary texture of the dig**. Rises with depth (by band) and is raised further
inside gem pockets.

## Vein & halo

A **vein** is a small cluster of same-tier gem tiles. Its **halo** is the ring of
harder-than-baseline rock around it — the resistance spike that *telegraphs* a
find: you feel the rock harden before you break through to the gem.

## Prize gem

The single rarest, highest-value gem — seated deep in a hard singleton pocket and
glinting further through the **darkness** than anything else. Catching that glint
at the edge of vision is the **glimpsed-prize** hook that ends a run on "I'm going
back for it."

## World seed

The per-player number, fixed at new-game, from which the entire mine is generated.
The same seed always produces the same mine, so the **persistent mine** reloads
identically without storing every tile.

## Chunk & resident window

A **chunk** is a fixed square block of tiles — the unit the mine loads and frees
in. The **resident window** is the bounded set of chunks kept in memory around the
player (the view plus a margin); chunks outside it are freed and regenerated from
the **world seed** on return. This is what keeps memory bounded as the mine deepens.

## Darkness curve

The rule mapping depth to view radius: the deeper you are, the smaller you can see,
down to a non-zero floor. It is the concrete form of **darkness** (the hull risk
multiplier), pushed back out by the Light upgrade.

## Upgrade track & the ratchet

An **upgrade track** is one permanent capability bought in levels: Drill, Fuel,
Cargo, Hull, Light, and the aspirational Hoist. **The ratchet** is the whole
permanent-upgrade progression taken together — the economy's engine. It only ever
turns forward: money spent on a level is banked as capability, never lost on a run
(Wallet and upgrades survive a **run lost**). Selling **cargo** funds it.

## Gem tier

The value/rarity class of a gem (Tier 1 … Tier 5). Higher tiers are worth more and
peak in deeper **bands**; the **prize gem** sits above the tier scale entirely.
Deeper pays better through *tier*, not through more gems (density stays ~flat).

## Drill power & drill frontier

**Drill power** is the Drill track's effect: it divides drill time, so a stronger
drill clears the same **hardness** faster. The **drill frontier** is the deepest
rock your current drill comfortably handles — rock at the frontier resists most,
rock you've upgraded past drills fast. Going deeper means moving the frontier by
buying drill power.

## Miner's Log

The single record-of-the-miner screen at the **surface hub**: the player's
**lifetime stats** and **milestone** checklist together in one place. The
game's one meta-progression surface.

## Lifetime stats

Counters that accumulate across the whole life of a mine (across runs, never
reset by a **run lost**): deepest depth, tiles dug, gems collected, money
banked, and their kin. Passive record-keeping — they are displayed, never
spent.

## Milestone

A named, one-time badge earned at a landmark moment (first Bedrock, first
prize gem banked, first lost run…). **Honorific-only**: a milestone pays
recognition — a banner and a permanent entry in the **Miner's Log** — never
money, currency, or capability. Unearned milestones are hidden.

## The Deep Crew

The story: five miners who never came up from Hollow Ridge, forty years ago.
Told through **pages** and **radio lines**. It pays nothing, and nothing in it is
ever lost with a run.

## Wren

The crew's radio operator, then and now, and the only living character. Sends
the digger down. Heard, never met.

## Radio line

One sentence from **Wren** on the banner, tied to something that just happened.
Each is said once per save, except the hint that says which side a **page** is
on. Never a modal, and never while the digger is in trouble.

## Page

A sheet from the crew's journals, buried in the rock at a spot fixed by the
**world seed**. Taken by touch once its tile is open, read in the **Miner's Log**.
Not **cargo**: no slot, no value, kept on a **run lost**.

## Paper mark

The scrap of paper on the depth rail showing how deep an unfound **page** lies
and which side of the digger it's on.

## Room

One of the four places **the Deep Crew** left behind: base camp, the pump room,
the fallen lift and the seam. One per band from Clay down. Its **lamp** lights
when the digger first gets inside and never goes out. Not a cave, which is empty
and part of the generated rock.

## Shard

A piece of the **Heartstone**, one in each **room**. Found by touch, kept for
good, never sold. Not a gem.

## Nudge

A temporary, non-blocking prompt suggesting an action outside the game loop
(install the app, flip the silent switch). Never a modal, never gates play;
its dismissal persists in the save.

## Ghost line

A single faded hint line shown in-world that dismisses itself the first time
the player performs the action it hints at. Onboarding's only mid-run text.

## Round-trip warning

The fuel gauge's pulse when remaining fuel approaches the estimated cost of
the climb home from the current depth — the always-on, wordless teacher of the
**round-trip budget**.

## Save-safety corner

The permanent quiet element of the **surface hub** housing everything that
protects the save: Add-to-Home-Screen instructions and save export/import.

## Hoist

The aspirational fast-travel upgrade: it shortens (and cheapens the **fuel** cost
of) the climb home from a beaten shaft. A late-game luxury and money sink, not part
of the base loop — the base loop is always self-powered ascent.
