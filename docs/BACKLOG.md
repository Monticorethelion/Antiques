# Backlog

Ideas, open questions and plans that are not built and not decided. Nothing here is approved until Monti says so; when it is, it moves to [DECISIONS.md](DECISIONS.md).

## Open questions
- **Is the late game too easy?** Noted 29 Nov ("income outgrows rent after week 1"). The rework retuned the economy, and the 19 Dec tests show a good player outgrowing the rent ramp by mid-season, with the Mall Standing as their stake. Not confirmed by a playtest.
- **Should digging at the riverbank pay more?** Measured 22 Dec over 24 seasons, a player who digs whenever the bank is worth it ends about 3% behind one who stays with the shops (it was 2.5% behind before the 80 new items; the ordinary finds were raised about 30% to hold it there). The first design aimed for slightly ahead.
- **Bug #11 (needs more information; Monti: leave as is for now):** "Items at thrift store are not all selectable, some are just set dressing." Question back to Monti: which items look selectable but aren't (for example the table of bears and teapots by the door)?

## Bugs not yet fixed
- **Requests page shows only 8** (sheet row added 30 Nov, no status yet): "requests page can accept more than 8 requests, but only 8 are visible at a time. add option to scroll or go to new page". The requests board still has no scrolling.

- **Some economy tests are too noisy for their limits** (22 Dec). They judge a few points' difference on 3 to 12 simulated seasons, and one season swings that much by itself. `rw17_favour_econ_test`, `rw21_riverbank_econ_test` and `rw21_riverbank_econ2_test` already failed a check each before the beautiful booth, and still do, not always the same one. `rw3_rotation_sim_test` now misses its 5% by a hair on its 12 seeds; on 60 seeds, resting stale stock beats only topping up by about 5% (±2), against 7.5% (±2) before. They need more seeds (and then a look at whether the limits still say what we want), as `devotion_pays_test` got.

## On hold (visual work paused by Monti)
- #5 Character art should extend past the screen edge; hands and arms look odd.
- #21 Left- and right-handed UI.
- #23 Office decorations float or overlap the background.
- #25 Sewing repairs don't line up with the item sprite.
- #28 Isometric view for indoor places (the office; the booth got its straight-on realistic view on 22 Dec instead), in the spirit of the app "Focus Friend".
- #4 Replace with human art (skipped: a note for a human artist).

## Unbuilt ideas from the rework proposals (Dec 2026)
- **House-call appraisals:** reputation and leads, a small fee.
- **Lamps for sale that light up** in the booth. (Decorative props and the rest were built on 22 Dec.)
- **Late-game money sinks:** a second booth, hiring Benny to run Swapline. (Dot's list in the free-play year covers part of this.)
- **Thorne Fine Antiques' back room** as a place, reached only through the rival routes.
- **Loyalties pull:** siding with one of a pair in tension (June and Vivian, Dot's ethics and Benny's hustle) cools the other slightly, never locking anything out.
- **The mall shows friends' favours:** Ike's donated shelves, Benny's sign, Dot's coffee urn.
- **People comment if you've been away two weeks** (no decay otherwise).
- **More festivals:** a riverside flea and a town appraisal day where locals bring heirlooms. (Built instead: Porch Sale Saturday, the Harvest Social, Candle Boats.)
- **A "past seasons" page** in the notebook as a keepsake after Start over.
- **Romance,** later, on top of the friendship tiers (Monti: friendship only for now).
- Proposed and not adopted: a Stardew-style energy bar (the proposal recommended skipping it, since the clock is already the scarce resource).
