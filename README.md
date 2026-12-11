# MIDDLE WORD (roblox-game-2)

A Roblox word game made with Rojo. Two words are shown, and a secret word sits between them in the dictionary.
Every guess tells you how many dictionary words away you are ("1,204 WORDS AWAY"), never whether you're above or below.
The secret word is always between the two shown words (top nearer A, bottom nearer Z). A guess only counts if it is between
them; it then replaces the word on its side, closing in on the secret word. Fewest guesses wins; ties go to the faster time.

## What's in the game right now

- **Dictionary**: 111,402 English words (SCOWL), kept on the server only. Answers come from about 11,700 common words.
- **Modes**: 1v1 Duel (ranked; if nobody else sits at your table within 20 seconds, a bot joins after a countdown: the Easy bot averages about 15 guesses, the Hard bot about 12.5; bot games pay half and don't change rating or the Wins leaderboard, tune in `Config.Bot`), 2v2 Teams, Free For All (2-8 players), Practice, Daily Puzzle (same for everyone, once a day, with streaks and a share button).
- **Difficulties**: Practice has Easy/Normal/Hard; the Daily and the online modes have Easy and Hard (separate Daily puzzles, streaks and leaderboards; online players are matched by difficulty). Easy uses only the most common everyday words.
- **Lobby** (Mountain River Park): flat grass, a river with flat wooden bridges, mountains, a three-tier fountain in the plaza. Daily Puzzle and Practice booths with a window per difficulty (starts the game straight away). Matchmaking tables right by the plaza, each with its own queue (sit in a chair to queue, get up to leave; 2v2 teams follow the blue/red chairs): 1V1 (5 Easy, 5 Hard), 2V2 (3 Easy, 3 Hard), Free For All (2 Easy, 2 Hard). Leaderboards, Word of the Day and the daily login gift by the spawn.
- **Arena**: booths with each player's name, guess count and progress, a standings screen, a start countdown.
- **Screens**: coins/level/XP bar, PLAY menu, stats, matchmaking banner, the round screen (word cards, "WORDS AWAY", hot/cold, guess history, players panel, timer, give up), results (placements, coins, XP, rating, confetti).
- **Store and Inventory**: three tiers of chair crate: Wooden (100 coins), Golden (500) and Galaxy (1,000, every chair animated with stars). Common/Rare/Epic/Legendary skins; duplicates give a quarter of the price back. Equip a skin in the Inventory and the lobby chair you sit in shows it.
- **Admin**: the game's owner (and anyone testing in Studio, plus user IDs in `Config.Admins`) gets an ADMIN button to give or take coins and give chair skins to anyone in the server.
- **Shop and Inventory** (separate windows): the side buttons (Shop, Items, Stats, Daily) go down the left side. The Shop is one scrolling page: **CRATES** first (click a crate to see its chairs and odds, PURCHASE to open it), then **ROBUX ITEMS** below. The Inventory only shows what you own (chairs, perks, daily streak).
- **Robux items** (bottom of the Shop): 4 coin packs (Developer Products) and 2 game passes: **2x Coins** (double coins from matches, the Daily and practice) and **VIP** (animated Diamond VIP chair, a [VIP] tag over your head, double daily gift). Each one needs its ID from create.roblox.com pasted into `Config.CoinPacks` / `Config.GamePasses`; until then its button says SOON. Coins are only given by the server, once per purchase.
- **Chair meshes** made in Blender (egg pod chair, throne, wings, halo, hover ring, diamond): import `assets/ChairMeshes.fbx` in Studio and put the model in ReplicatedStorage as `ChairMeshes` (steps in `tools/blender/README.md`). Without it the chairs use parts.
- **Welcome**: the Daily Rewards window pops up when you join; brand-new players get a glowing trail to the Daily Puzzle booth.
- **Hints**: show the next letter of the secret word. Daily Puzzle: 50 coins each (players start with 100). Practice: free. Not in online matches.
- **Progression**: coins, XP, levels, titles from level (Word Rookie up to Unbeatable), win streaks, Daily streaks, login streaks, 1v1 rating, stats. Everything is saved with DataStores.
- **Daily quests** (📜 button): 3 small goals a day (new ones at midnight UTC), claim coins when done. Edit them in `Config.Quests`.
- **Weekly Wins board**: the lobby wins board switches between this week and all time; the week resets Monday 00:00 UTC and the top 3 get `Config.WeeklyPrizes` coins next time they join. Bot wins don't count.
- **Sound effects**: guesses (higher ding for your best guess yet), solves, wins/losses, the countdown, the last 10 seconds, buttons and quests. Change them in `Config.GameSounds`.
- **Daily streak reminders** (Roblox notifications): a few hours before someone's Daily streak would break, they get "Your N-day Daily Puzzle streak ends soon!". Off until set up: (1) Creator Dashboard > your game > Engagement > Notifications > Create a Notification String: `Your {streak}-day Daily Puzzle streak ends soon! Solve today's puzzle to keep it going.`, copy its Asset ID into `Config.Notifications.StreakMessageId`; (2) Studio Toolbox > Creator Store > Models > Packages > "Open Cloud": put the OpenCloud model in ServerScriptService. Roblox needs the game to have 100+ visits, and only sends to players 13+ who turned notifications on (they're asked after solving a Daily).
- **Controls**: PC: type and press Enter. Phone: GUESS button. Xbox: Y opens PLAY, X types a guess, B closes menus.

## Not built yet (planned)

Crates, shop, inventory and cosmetics (chairs, trails, name colors, emotes, pets); private matches and friend challenges;
missions and achievements; spectating; trading; prestige; events; more leaderboards (streak, level, average guesses, rating); sounds.

## Folders

| Folder | Goes into (in Studio) | What it's for |
|---|---|---|
| `src/shared` | ReplicatedStorage > Shared | Settings (`Config.luau`) and code both sides use |
| `src/server` | ServerScriptService > Server | Server scripts (`Main.server.luau` starts them) |
| `src/client` | StarterPlayer > StarterPlayerScripts > Client | Player-side screens (`Main.client.luau` starts them) |
| `tools` | (not in the game) | `build_dictionary.py` makes the word lists from SCOWL |

## Working on it

1. Put `rojo.exe` in this folder (copy it from the Roll a Rock folder). It's ignored by Git.
2. Run `.\rojo.exe serve`, then click **Connect** in the Rojo plugin in Studio.
3. Get new changes with `git pull`.
4. In Studio: Game Settings > Security > turn on **Enable Studio Access to API Services** so saving and leaderboards work.
5. Publish with File > Publish to Roblox.
