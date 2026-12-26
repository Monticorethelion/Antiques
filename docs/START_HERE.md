# Start here: Patina

**Patina: An Antique Mall Story** is Monti's original 2D visual-novel antique-dealing game for Android (landscape phones), built in Godot 4.3. You inherit a booth at The Magpie's Nest, an antique mall in Larkspur Falls, source stock around town, clean and repair it, sell it, make friends, and hunt down the five pieces of the Larkspur Set.

## Current status (26 Dec 2026)
- The game is playable start to finish: a 12-week season with endings, then a free-play year (Continue) or Start over.
- The big rework (time, the Larkspur hunt, relationships and the late game: 22 steps) is finished and merged to `main` (PRs #5–#26).
- A rent night the till can't cover ends the run (the mall itself always survives).
- Newest change (23 Dec): easier to read and tap on phones and foldables, Settings from every screen (with larger story text, less motion, relaxed timers and vibration), and the first morning's map shows where to start. From Remorce's PRs #33–#38, #40 and #45, joined and adjusted (DESIGN.md §2).
- Also 22 Dec: office decorations sit properly in the room on every screen shape (bug #23): fixed to the picture, each on its own surface with its own shadow.
- Also 22 Dec: a beautiful booth. Color tags, hearts for how it looks, 62 decorations to unlock, a booth that becomes known for a theme, and lookers who send someone who'd love it (DESIGN.md §5.4).
- Also 22 Dec: the realistic booth. Every piece stands at its real size in a room you arrange and dress yourself; a table that sells with things on it is replaced by one of the mall's (DESIGN.md §5.4).
- Also 22 Dec: 80 new items (209 in all, 11 new sets), the art of 16 older items redrawn so each shows one thing only, and stacks: matching pieces stand as one display and sell one at a time or only as a set, your choice.
- 23 Dec: the mall's tables and shelves have a clear Remove button with Undo, and your own furniture can take their place with a tap (DESIGN.md §5.4).
- 23 Dec: every repair has a quick fix and a better one to unlock, with a repair kit that changes what you can do (DESIGN.md §5.13).
- 23 Dec: the requests board scrolls, so every open request can be read (it used to stop at 8).
- 26 Dec: long lists (the auction finds, Load the truck, the thrift look-up and every other list) scroll from wherever a finger lands, also on an item, and the scroll bar is wide enough to hold (`ui/touch_scroll.gd`).
- Close friends and Kindred spirits send buyers to your booth (devotion pays a little).
- Every merge to `main` builds a debug APK (`.github/workflows/android.yml`); a task on Monti's PC copies it to OneDrive "Game Files" as `Patina-debug.apk`.
- Test phones: Pixel 6 and Galaxy S24.

## Next steps (Monti agreed 19 Dec)
1. Play a full season on a phone to answer the open question "is the late game too easy?" ([BACKLOG](BACKLOG.md)).
2. Visual work has reopened (22 Dec, [DECISIONS](DECISIONS.md)). Sewing repairs now line up with their items and the office decorations sit in the room, and everyone is redrawn as a whole figure (see [the people's art notes](../art/characters/README.md)). What is still on hold is in [BACKLOG](BACKLOG.md).

## Where everything is
- [DESIGN.md](../DESIGN.md): how the game works now, plus the tech contract and art direction.
- [DECISIONS.md](DECISIONS.md): what Monti decided, dated, with reasons.
- [BACKLOG.md](BACKLOG.md): open questions, bugs not fixed, on-hold work and unbuilt ideas.
- [README.md](../README.md): short pitch and dev tools (`tools/shot.sh`, `tools/test.sh`).
- Technical notes: [ui/README.md](../ui/README.md), [art/characters/README.md](../art/characters/README.md), [art/backgrounds/README.md](../art/backgrounds/README.md), [tools/android/README.md](../tools/android/README.md).
- Bug tracker: Google Sheet ["Antique game bug tracker"](https://docs.google.com/spreadsheets/d/1Svq0nGQFoDqkjZAdrPCDPybMS9wrcmyW9Gbhl16xFMo). Only the Status and Resolution notes columns may be edited.
- Archive (kept, not current): [docs/archive/](archive/) holds the full DESIGN.md build history up to 19 Dec. The Claude Doc ["ARCHIVED: Patina design proposals"](https://claude.ai/artifact/JsSW8EQ9XapkTdzZBXwLSv) holds the December proposals and build plan. The project's shared files keep old tracker batches and pre-rework screenshots under `patina/archive/`.
