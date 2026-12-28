# Deep Crew step 2: the four rooms and their shards

EP2 phase 5, step 2 of the [outline](03-story-outline.md). Built 2026-12-28.
Step 1's rules ([`04-voice-and-pages.md`](04-voice-and-pages.md)) still hold.

## The rooms

| Band | Room | Depth | Wren calls it |
|---|---|---|---|
| Clay | Base camp: five bunks, a stove, washing on a line | 60–100 m | "Their camp" |
| Sandstone | The pump room, half flooded, one wall broken in | 150–235 m | "The pump room" |
| Granite | The fallen lift | 290–425 m | "Iron" |
| Bedrock | The seam, four cuts still glowing | 590–665 m | "Something warm" |

- **Size:** 9 × 5 tiles clear inside, about one phone screen wide.
- **Placement** (`StoryPlaces.room_boxes`) is a pure function of the seed,
  9 to 18 tiles from the centre line. A spot must have no gem inside, no prize
  gem in or against it, a solid floor, no page nearby, and no lava within 6
  tiles, because lava's glow shows through rock. Frozen, like the pages: a test
  pins one mine's rooms.
- **Laid over the mine** (`StoryPlaces.carve`) as each chunk is generated, so
  mines that already exist get theirs. It opens the inside and turns gas and
  cracked rock in the walls to plain rock. It never removes a gem or fills a
  hole, and `Worldgen` itself is unchanged.
- **Water is only for show.** The digger wades through it at full speed.
- **Falling in** through the roof counts as a fall, like any cave.

## The lamps

Each room's lamp lights the first time you get inside, and stays lit for good.
It opens the dark over that room and a little rock around it, so you can see a
room you've lit from outside. An unlit room shows nothing until your own light
reaches it: the darkness rule (spec §6) gives nothing away.

## The shards

Touch to take. No cargo slot, no value, saved at once, kept on a lost run. The
banner and the Log's PAGES tab count them.

## Finding a room

1. In a new band, after her line about it, Wren gives the depth and the side.
2. A pink stone then marks the room on the depth rail until its shard is taken.
3. Once a run, as you draw level with it, she says which side again.

## Wren

- **On arrival** her line about the room goes ahead of small talk. It is
  dropped if you leave the band first, and comes back with you.
- **The confession**, at the lift: "I lied to you. They did call." / "Hale said
  shut the gate. So I shut it." / "Sol was still on the line." Nothing
  interrupts it, banners and other rooms included, unless it turns dangerous. If you leave part way, the rest is still said later.
- **If you never heard the lie** (saves already past Clay), she says "I tell
  everyone they never called. They did." instead, and never tells the lie
  afterwards.
- **"Five pieces. You've found four." / "I built you around the other one."**
  need all four shards and Juno's page 14, in either order.

## Save

Still version 6. `story` gains `rooms` (lamps lit) and `shards`; both start
empty when missing.
