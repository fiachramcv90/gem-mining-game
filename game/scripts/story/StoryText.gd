class_name StoryText
## Every word of The Deep Crew that is in the game so far (EP2 phase 5,
## steps 1 and 2). The story itself: wayfinder/enhancement-pack-2/03-story-outline.md.
##
## Page ids are the save's keys, so they never change meaning. Pages can be
## found in any order within a band: each has to make sense on its own.
## Page 15 lies at the Heart and arrives with it (step 3).

const PAGES: Array[Dictionary] = [
	{
		"id": 1,
		"band": 0,
		"by": "Hale",
		"text":
		(
			"Shift rota. Lamps: Sol. Drill: Birdie. Survey: Juno. Lift: Pike."
			+ " Lead: me. Radio, up top: Wren. Do not let Sol talk to her all night."
			+ " Home for Sunday dinner, all of you."
		)
	},
	{
		"id": 2,
		"band": 0,
		"by": "Birdie",
		"text":
		(
			"Taking bets on who finds the first real gem. Juno says Juno. Sol says"
			+ " Sol. Pike put his money on nobody. Pike, that is not how a bet works."
		)
	},
	{
		"id": 3,
		"band": 0,
		"by": "Sol",
		"text":
		(
			"First week on lamps. I trim every one of them twice, to be safe. Birdie"
			+ " says nobody was ever saved by a tidy wick. Wren says go to sleep."
		)
	},
	{
		"id": 4,
		"band": 1,
		"by": "Hale",
		"text":
		(
			"Base camp is up. Five bunks, one stove, one good pot. Stew tonight."
			+ " Everyone fed, everyone dry, nobody singing yet. Best crew I've had."
			+ " Don't tell them."
		)
	},
	{
		"id": 5,
		"band": 1,
		"by": "Juno",
		"text":
		(
			"Timed the lamps again. Ten hours on one fill, every lamp, every time."
			+ " Rock moves, lifts stick, and Birdie will say anything. A lamp is ten"
			+ " hours. I like a thing you can count on."
		)
	},
	{
		"id": 6,
		"band": 1,
		"by": "Sol",
		"text":
		(
			"It's Wren's birthday on Friday and there is nothing down here but rock."
			+ " Pike says give her a rock. Birdie says give her Pike. I'm going to look"
			+ " properly, down past the pump."
		)
	},
	{
		"id": 7,
		"band": 2,
		"by": "Pike",
		"text":
		(
			"Pump room wall gave way. Hollow behind it, and warm. Here's what I don't"
			+ " like. The water's going the wrong way. Not down to the sump. In, toward"
			+ " the dark. I told Hale. Hale wrote it down."
		)
	},
	{
		"id": 8,
		"band": 2,
		"by": "Sol",
		"text":
		(
			"Found it! In the hollow, behind the pump. Pink, and warm like a hand. I"
			+ " held it all the way back to camp. It's gone up in the lunch tin, in my"
			+ " good sock. She'll think it's sandwiches."
		)
	},
	{
		"id": 9,
		"band": 2,
		"by": "Juno",
		"text":
		(
			"Lamps down to seven hours. Checked the oil, twice. Checked the wicks with"
			+ " Sol. Same oil, same wicks, three hours gone. It started on Friday. I"
			+ " don't know what happened on Friday."
		)
	},
	{
		"id": 10,
		"band": 3,
		"by": "Birdie",
		"text":
		(
			"Found the big one. Size of a cart, and glowing like a stove. Took us all"
			+ " day to cut four pieces off it. Three are stashed on the way up. That's"
			+ " us rich. Pike smiled. I have witnesses."
		)
	},
	{
		"id": 11,
		"band": 3,
		"by": "Juno",
		"text":
		(
			"Three hours to a lamp now. I drew it out. Every piece we cut, the dark"
			+ " came up faster. It drinks light because it's broken. It isn't a gem. I"
			+ " think it's a lamp, and we broke it."
		)
	},
	{
		"id": 12,
		"band": 3,
		"by": "Pike",
		"text":
		(
			"The lift's gone. Cable, cage, all of it. Nobody was in it. We took a vote:"
			+ " dig up, or walk down and mend what we did. I said up. I was the only"
			+ " one. So I'm walking down."
		)
	},
	{
		"id": 13,
		"band": 4,
		"by": "Birdie",
		"text":
		(
			"We light one lamp at a time now, to save them. The rest of the walk is in"
			+ " the dark, so I do jokes. Did the one about the bishop and the drill bit."
			+ " Pike laughed. Pike!"
		)
	},
	{
		"id": 14,
		"band": 4,
		"by": "Juno",
		"text":
		(
			"Put the last piece back where we cut it. It took. It glowed. It fell out"
			+ " again. It won't hold alone. I tried it nine ways. All five pieces, or"
			+ " none. We have one."
		)
	},
]

## Wren, one line at a time. Each plays once, ever. "page_N" answers page N.
const LINES := {
	"hello": "Hollow Ridge to digger. You awake? Good.",
	"descent": "Bring back what you can. And look for them.",
	"scanner": "Paper on the scanner. I've marked your depth rail.",
	"log": "Their pages are in your Log. Read them to me?",
	"lost": "Shell's scrap. Core's fine. It's always fine.",
	"band_1": "That night? They never called. I'd have heard.",
	"band_2": "Juno mapped this stretch. Twice, knowing Juno.",
	"band_3": "Granite. Pike hated this bit.",
	"band_4": "Signal's thin down there. Keep talking to me.",
	"fall": "I heard that from up here. Still in one piece?",
	"gas": "Gas. It leaves green in the rock. Watch for it.",
	"cavein": "That's the mountain settling. It does that.",
	"lava": "Too hot, even for you. Go round it.",
	"sold": "That's the kettle paid for.",
	"upgrade": "Better. You should've seen the first version.",
	"hoist": "Pike would have opinions about that hoist.",
	"prize": "Now that one's just a gem. A very good one.",
	"page_1": "That's Hale's writing. Forty years, and it's a rota.",
	"page_2": "Birdie never did pay up.",
	"page_3": "I did say that. He never listened.",
	"page_4": "They sang. Don't let Hale fool you.",
	"page_5": "You could set a clock by Juno.",
	"page_6": "He asked what I wanted. I said nothing fancy.",
	"page_7": "Pike grumbled about everything. Not like this.",
	"page_8": "I still have the lunch tin.",
	"page_9": "Friday was my birthday.",
	"page_10": "Pike, smiling. I'd have paid to see it.",
	"page_11": "A lamp. All this time.",
	"page_12": "Nobody told me there was a vote.",
	"page_13": "I know that joke. It isn't even funny.",
	"page_14": "Nine ways. Of course Juno tried nine.",
	"all_pages": "That's every page on my scanner. Thank you.",
	# The rooms: how deep and which side, then what she says as you get there.
	"room_1": "Their camp's at %d m, %s.",
	"room_2": "The pump room's at %d m, %s.",
	"room_3": "I've got iron at %d m, %s.",
	"room_4": "Something warm at %d m, %s.",
	"at_1": "That's their stove. Sol burned everything on it.",
	"at_2": "Forty years off, and that water's still moving.",
	"at_3": "That's Pike's lift. Give me a minute.",
	"call": "I lied to you. They did call.",
	"call_late": "I tell everyone they never called. They did.",
	"gate": "Hale said shut the gate. So I shut it.",
	"sol": "Sol was still on the line.",
	"at_4": "You can still see where they cut it.",
	"shard_1": "It's humming? ...So are you.",
	"shard_2": "Two. Birdie would have named them by now.",
	"shard_3": "Three. I know that colour.",
	"shard_4": "Four. That's all they cut.",
	"five": "Five pieces. You've found four.",
	"fifth": "I built you around the other one.",
}

## What she calls each room as you draw level with it.
const ROOMS := {1: "The camp", 2: "The pump room", 3: "That iron", 4: "That warm spot"}
const NEAR_ROOM := "%s. Off to your %s."

## Said when you're about level with a page: once a run, never saved.
const NEAR := "Paper, off to your %s."


static func page(id: int) -> Dictionary:
	for p in PAGES:
		if p["id"] == id:
			return p
	return {}
