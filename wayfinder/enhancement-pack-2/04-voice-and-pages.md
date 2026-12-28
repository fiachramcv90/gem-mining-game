# Deep Crew step 1: Wren's radio and the pages

EP2 phase 5, step 1 of the [outline](03-story-outline.md). Built 2026-12-27.
The words are all in `game/scripts/story/StoryText.gd`.

## Pages

- **14 of the 15.** Page 15 lies at the Heart, so it comes with the ending
  (step 3). The Log says "of 14" until then.
- **Placement** (`StoryPlaces.gd`) is a pure function of the world seed. It
  changes no tile, so mines that already exist get their pages too. Each band
  is cut into fixed slices, so they come roughly in order with a gap between.
  The slices and the hash are frozen (a test pins one mine's pages): page 15
  gets its own spot in step 3 and must not move the others.
- **Never bait, never hopeless.** A page sits in plain rock with no gas,
  cracked rock or lava touching it, 4 to 18 tiles from the centre line. The
  mine is 96 wide and light at the bottom is under 3 tiles, so a random spot
  would never be found.
- **Taking one** (`PagePickup.gd`): the tile must be open (drilled, blasted or
  dug long ago), then touch it. No cargo slot, no value, saved at once, kept
  on a lost run. It doesn't glow, so the darkness rule (spec §6) is unchanged.
- **Finding one:** a paper mark on the depth rail at the page's depth, on its
  side of the digger, for every band reached. The nearest is a whole sheet,
  the rest are scraps. Going past a page you can't see yet, because it's off
  screen or in the dark, Wren says which side.

## Wren

- **One line at a time,** on the milestone banner's spot, with her face and a
  blue rim. Milestones go first.
- **She waits** while the title, shop, Log or run-lost screen is up, for 2.5 s
  after a hit, under 30% hull, and while the fuel gauge is pulsing. At the
  garage she always talks.
- **Once per save.** A line counts as heard when it reaches the screen. "To
  your left" is the exception: once per page per run, ahead of anything else
  waiting once she has explained the paper marks, and worked out as she speaks, so it is always true.
- **In its place.** A line about a band is dropped, unheard, if you leave the
  band before she can say it. It comes back on the next visit.
- **No sound needed.** The radio click is extra.
- **Not yet:** anything about shards, the lift or the confession waits for the
  rooms (step 2) and the ending (step 3). Until then she sticks to "they never
  called".

## Miner's Log

A PAGES tab, no new garage button. Found pages read in place, in full; the
rest are listed as not found. The garage button shows how many are new, and
the Log opens on the first of them.

## Save

Version 6 adds one key, `story`: pages found, pages read, lines heard and
lines still waiting, so closing the tab never loses one. Old
saves start the story from Wren's first line, wherever they've got to.
