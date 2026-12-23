# Decisions

What Monti decided, newest first, with the reason where one was given. Only decisions Monti clearly made are here; proposals and ideas are in [BACKLOG.md](BACKLOG.md). How the game works today is in [DESIGN.md](../DESIGN.md).

Sources: project notes kept across Claude threads, the archived [design proposals doc](https://claude.ai/artifact/JsSW8EQ9XapkTdzZBXwLSv) (17 Dec decision tables), and the [bug tracker sheet](https://docs.google.com/spreadsheets/d/1Svq0nGQFoDqkjZAdrPCDPybMS9wrcmyW9Gbhl16xFMo).

## 2026-12-23 (Remorce's changes)
- **All eight of Remorce's pull requests go in** (#33, #34, #35, #36, #37, #38, #40, #45), joined in PR #48. This includes the darker red and green buttons and the booth's new stockroom layout, which were named when Monti was asked.

## 2026-12-23 (the people, bug #5)
- **The new look for the people is approved** (from pictures of Dot, Benny and Vivian), and everyone in the game is redrawn to match: whole figures down to the thigh instead of cut-off torsos.
- **Every pose is one single drawing** (body, clothes, arms and hands together). No arms laid over a torso, no loose pieces.
- **Nobody changes outfits,** so clothes are not a separate piece either.
- **People art is shown as pictures before it goes into the game.**

## 2026-12-23
- **Repairs: a quick fix and a better one for each material** ([plan](https://claude.ai/artifact/7HuoZkyb6gvwYUxry9M2KB), "Build it, unlock one by one"). Repairing was too easy and the upgrades didn't feel like much. Great results are harder at first, the first upgrades let you really start doing a better job and the later ones make you feel like a pro. The quick fix does a mediocre job when time is short; the better one is more involved, reaches higher and is bought separately for each material. Choice is the point, not making everything more involved. Cleaning stays as it is.
- **People trying hard must not miss rent because of it.** Checked on simulated seasons before it went in.
- **New minigames always get a proper introduction and tutorial.**
- **The mall's furniture is easy to remove** (bug tracker, 23 Dec, "Build all of it"). A Remove button wherever one of the mall's pieces is selected, Undo right after, and your own furniture can be swapped in for any of them.

## 2026-12-22
- **Visual fixes are open again** for three held bugs: cut-off characters (#5), floating office decorations (#23) and misplaced sewing repairs (#25). New people and poses need Monti's approval as pictures before they go into the game.
- **A beautiful booth draws people** ([plan](https://claude.ai/artifact/3nGkUnhjW69mZUnu2WP75E), "Build all of it"). One to five hearts from color, theme, arrangement and dressing; about 60 decorations to unlock; a booth slowly becomes known for a theme and draws the people who love it; people who only looked send someone who'd love it. This replaces the earlier rule that dressing the booth never affects trade. Meant to be worth up to about 5% over a season if worked at, and nothing lost if ignored. Measured on 24 simulated seasons: −0.2% ignored (no real difference), +4.8% at its best. More visitors alone didn't cover the price of the decorations, so people also pay up to 6% more in a lovely booth (added while building, not in the plan).
- **The booth is a realistic antique booth** ([design](https://claude.ai/artifact/GSgF1sSfUEdF6BonoTcmm9), approved and built). Real sizes always, space is the limit instead of a number of spots, furniture for sale holds other pieces, and the booth can be dressed (wall, floor, rug, lights, sign, cloths, layout).
- **If furniture sells with things on it, the mall provides a filler table** that can't be sold, the same height and width, so nothing on it moves.
- **A season earns about what it did before.** Checked on the same simulated seasons, old booth against new: an average player −2.1% (24 seasons), a skilled one −1.6% (12).
- **Straight-on view, not isometric:** all the item art is drawn from the front.
- **80 new items,** with a focus on sets and on fun one-offs, many kinds and not just dishes; the extra 20 (over the first idea of 60) went to the smallest categories. Monti approved the list ([doc](https://claude.ai/artifact/CE1Ny76Ev1uviengPzoYNi)).
- **One item, one object in the art.** A teacup's picture must not include its saucer. 16 of the 129 older items broke the rule and were redrawn.
- **What stacks in real life stacks in the booth:** plates, saucers, bowls, cups without handles; a teacup sits on its saucer.
- **Each stack sells the way the player picks:** only as a set, or piece by piece.

## 2026-12-19
- **Devotion pays a little.** Spending time on friends should earn a modest bonus, never become the best way to make money. Built as: Close friends and Kindred spirits send people to your booth (+1% / +3% browsers each, +8% at most) and, about once a week at most, a buyer offering over street for one piece you hold. In the economy sim this adds about +5% for a player devoted to a few friends and about +1% for one with average friendships.
- **The DESIGN intro keeps the new line** ("one season to keep up the weekly rent"), because back rent no longer exists in the game.
- **README gets a "Start here" line** pointing to docs/START_HERE.md.
- **Next steps:** a phone playtest first, since it also answers whether the late game is too easy.
- **Bug #11 stays as it is** for now.
- **Rent rule.** "Missing rent should end the game": one missed rent night ends the run. No grace days, no late marks, no rescue loan from Dot. Agreed wording: *the mall always survives, but your run ends the first night you can't pay rent.* Built in rework step 22.
- **Documentation layout.** Project docs are START HERE, DESIGN (how it works now, no history), DECISIONS and BACKLOG. Old docs are archived, never deleted. "Is the late game too easy?" stays an open question in BACKLOG until a playtest answers it.

## 2026-12-17
- **Build the rework.** Approved all 22 steps of the design proposals' build plan, in order (done 19 Dec, PRs #5–#26).
- **The quest can't fail so the mall closes.** The mall always survives.
- **What's at stake is reputation.** Success lifts everyone at the mall (became the Mall Standing).
- **After week 12 the player chooses** Continue or Start over.
- **The set can still be finished after week 12** in Continue mode, with an updated ending scene.
- **Dot minding the booth sells only at the tag price and never haggles,** even if customers walk.
- **Dot takes a cut** (a commission) on each sale she makes.
- **Vivian shares in the mall's success only if she has a booth at the Nest.** A high Mall Standing plus a close friendship with her can persuade her to take one.
- **Friendship only, no romance,** for now.
- **Sessions are about 30–60 minutes,** and an active in-game day is about 10 real minutes (it varies with what you do).

## 2026-12-10 / 2026-12-11
- **Merge new PRs yourself once their build passes;** don't wait for Monti.
- **APK delivery.** All APKs from Monti's projects go to the OneDrive "Game Files" folder, each game with its own APK name (Patina: `Patina-debug.apk`), older builds into its "old" subfolder. A scheduled task on Monti's PC ("Game APK sync") copies the newest main build; after a merged change Claude triggers it once the Android build finishes. No 30-minute timer. (Replaced the 30 Nov location in OneDrive Documents\Antiques.)

## 2026-11-30 (bug tracker round)
- **Bug tracker rule.** Only ever change the Status and Resolution notes columns of the sheet. Nothing else, not even missing bug numbers.
- **Visual changes on hold.** "Skip visuals for now": art-only fixes and restyling existing screens wait (bugs #5, #23, #25, #28).
- **New art in the existing style is OK** for new items and characters (walk-in NPCs, new item kinds, the secret society).
- Bug #4 (replace with human art) skipped: a note for a human artist.
- Bug #21 (left- and right-handed UI) on hold.
- Bug #28 (isometric view): scope is the office and the booth, still deferred as visual work.
- Bug #33: style tags are things customers can prefer.
- Bug #36: invent a fictional secret society in the spirit of the Freemasons or Illuminati (became the Order of the Quiet Lantern).
- **Test phones:** Pixel 6 and Galaxy S24 (landscape game width ~1560–1600 px, so layouts are checked at those widths as well as 1280).

## 2026-11-28 / 2026-11-29 (the first build)
- **Design pillars** (kept word for word in DESIGN.md "Key design pillars"): the antique store is dearest but has the best quality odds; item sets worth a lot complete; customers with 1–3 favourite categories and traits (e.g. "knows their worth": ≤10% over market) who become regulars after 2–3 buys and make requests; clean and repair minigames with workshop timers (15 min to days); a notebook with historical prices; an online marketplace; decorating the office and workshop; category perks.
- **The marketplace is the fictional "Swapline",** never Facebook branding.
- **Benchmark:** a storage-unit flipping sim imagined as a 2D visual novel, for quality and scope only. Never copy any existing game's name, art or text.
- **How work is done:** small, independently checkable parts; builder subagents; a separate blind, harsh critic per part, looping until genuinely impressed; then a final integration check.
- **`main` branch** created as an empty base (29 Nov); the game came in through PR #1.
