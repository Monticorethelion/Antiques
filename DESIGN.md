# PATINA — An Antique Mall Story

Original 2D visual-novel management game for Android (landscape), built in **Godot 4.3** (GDScript, `gl_compatibility` renderer so it runs on low-end phones).

You inherit a stall-and-a-half and a mountain of debt at **The Magpie's Nest**, a sleepy antique mall in the river town of **Larkspur Falls**, from your late great-aunt Rosalind. You have one season (12 weeks) to make the mall's back-rent payments, rebuild your booth's name, and figure out what Rosalind was really hunting for in her last notebook.

The scope/quality benchmark is the genre of storage-unit-flipping sims (bid, uncover, appraise, clean, resell, upgrade). We do NOT copy any existing game's name, characters, art, UI or text. Our angle: everything is presented as a warm, illustrated 2D visual novel with real characters, and sourcing is broader than storage units.

---

## 1. Core loop

```
 Morning (Hub: town map / office)
   ├─ Go SOURCING (costs time + gas money)
   │    ├─ Thrift store        cheap, mostly junk, rare sleepers, fixed prices, "dig" bins
   │    ├─ Antique store       expensive, higher quality odds, haggle with owner
   │    ├─ Estate sale (pop-up event, only on certain days)  rooms to explore, family stories, haggle
   │    ├─ Online marketplace ("Swapline")  listings w/ blurry photos, message sellers, scam risk, pickup
   │    └─ Storage auction (event days)  peek at the unit, bid vs rival NPCs w/ tells, then uncover contents
   ├─ WORKSHOP   clean & repair minigames, then the item sits on the bench for real game-time
   │             (15 min → days depending on rarity/size). Appraise with tools.
   ├─ NOTEBOOK   Rosalind's notebook: historical price info, set checklists, customer notes
   ├─ BOOTH      curate your booth (place items, price tags, display quality)
   │             → customers visit, browse, haggle (VN scenes), buy
   ├─ SWAPLINE   list items online to sell faster (fees, lowballers)
   └─ OFFICE     decorate office/workshop (cosmetic + small buffs), pick PERKS
 Night: story beat / next day. Weekly rent due every 7th day.
```

### Key design pillars (from Monti)
- Antique store is the most expensive source, but has the highest chance of high-quality items.
- **Sets**: many items belong to sets (e.g. 4 "Hollis Bluebird" teacups + teapot + creamer). Sell singly, or complete the set for a big multiplier.
- **Customers** have 1–3 favourite item categories and **traits** that shape buying (e.g. *Knows Their Worth*: won't pay more than 10% over market value; *Looking for The One*: only buys a specific type at top condition & cleanliness; *Bargain Hunter*, *Impulse Buyer*, *Collector*, *Decorator*…). After 2–3 purchases they become regulars and bring **specific requests** (commissions) with a reward.
- **Condition & cleanliness**: items arrive damaged and/or dirty. **Clean** and **repair** minigames, then workshop time (15 min to TBD hours/days by rarity/size).
- **Notebook** helps with historical price info (price ranges you have observed/researched).
- **Online listing** on the fictional marketplace **Swapline** to move items faster.
- **Decorate** workshop/office.
- **Perks** to specialise in categories (art, furniture, trinkets, clothing, etc.).

---

## 2. Tech contract (ALL parts must follow)

- Godot **4.3-stable**. Base resolution **1280×720**, stretch mode `canvas_items`, aspect `expand`. Landscape. Every interaction must be touch-friendly: tap targets ≥ 64 px, no hover-only information, no right-click, no keyboard required.
- GDScript only. Static typing encouraged. No C#, no GDExtension, no external addons.
- **No external art assets.** All art is original vector SVG written by hand (by us) under `art/`, or procedural drawing in `_draw()`. SVGs are imported by Godot as textures. Keep each SVG < 60 KB.
- Fonts (OFL, in `fonts/`): `PlayfairDisplay-Variable.ttf` (titles), `Lora-Variable.ttf` (VN body text), `Nunito-Variable.ttf` (UI), `PatrickHand-Regular.ttf` (handwriting: notebook, price tags).
- Each part owns its own directories (see §6). Do not edit another part's files; if you need something from another part, use the autoload APIs below, or add a clearly marked `TODO(integration):` comment.
- Shared autoloads (in `autoload/`) — API is fixed; implementations may be extended by the owner listed:

| Autoload | Owner | Purpose |
|---|---|---|
| `GameState` | P8 (stub by lead) | money, day/time clock, inventory, booth, flags, relationships, perks, decor, save/load |
| `ItemDB` | P3 | item catalogue, sets, value/appraisal math, item instance creation |
| `VN` | P1 | visual novel runner: backgrounds, portraits, dialogue, choices |
| `Router` | lead | scene switching with fade |
| `Palette` | P1 | shared colours/fonts/theme helpers |
| `ShotRunner` | lead | screenshot/test harness (dev only) |

### 2.1 GameState (autoload/game_state.gd)
```
var money: int                      # cents NOT used; whole dollars
var day: int                        # 1-based
var minute: int                     # minutes since midnight, day starts 480 (8:00), ends 1260 (21:00)
var reputation: int                 # 0..100
var inventory: Array[Dictionary]    # item INSTANCES (see ItemDB.make_instance)
var booth: Array                    # slot index -> instance uid or ""   (size grows with upgrades)
var flags: Dictionary               # story flags, arbitrary
var relationships: Dictionary       # npc_id -> int affinity
var customers: Dictionary           # customer_id -> {purchases:int, regular:bool, request:Dictionary|null}
var perks: Array[String]
var decor: Dictionary               # slot -> decor_id
var notebook: Dictionary            # item_id -> {seen_prices:Array[int], researched:bool}
var workshop_jobs: Array[Dictionary]# {uid, kind:"clean"|"repair"|"restore", done_at_abs_minute:int}
signal money_changed(v); signal time_changed(day, minute); signal inventory_changed()
func add_money(d:int, reason:="") ; func spend(cost:int) -> bool
func advance_time(minutes:int)     # may roll the day over; completes workshop jobs
func abs_minute() -> int           # day*1440+minute
func add_item(inst:Dictionary); func remove_item(uid:String); func get_item(uid) -> Dictionary
func set_flag(k, v:=true); func flag(k) -> Variant
func save_game(slot:=0); func load_game(slot:=0) -> bool; func new_game()
func load_preset(name:String)      # dev presets for screenshots: "new", "midgame", "rich"
```

### 2.2 Item instances (owned by P3 / ItemDB)
Catalogue in `data/items.json`. An **instance** is a Dictionary:
```
{ uid:"i_000123", id:"hollis_bluebird_teacup", quality: 0..1 (hidden true quality / authenticity of the piece),
  condition: 0..100 (damage; 100 = perfect), dirt: 0..100 (0 = spotless),
  authentic: bool (false = reproduction/fake), appraised: bool, est_low:int, est_high:int,
  provenance: String (optional story text), source: "thrift"|"antique"|"estate"|"online"|"auction",
  paid:int, ask_price:int }
```
`ItemDB` API:
```
func get_def(id) -> Dictionary          # name, category, subcategory, era, maker, base_value, rarity(1..5), size("s","m","l"), set_id, tells[], art path
func all_ids() -> Array
func make_instance(id, source:String, rng:RandomNumberGenerator, quality_bias:=0.0) -> Dictionary
func roll_item(source:String, rng, filters:={}) -> Dictionary   # source-aware loot tables
func market_value(inst) -> int          # true value given condition/dirt/authenticity
func set_bonus(set_id, owned_uids:Array) -> float
func art(id) -> Texture2D
```
Categories (perks key off these): `furniture, art, glass_ceramics, trinkets, jewelry, clothing, toys, books_paper, clocks_tech, kitchenware, tools_signs`.

### 2.3 VN (autoload/vn.gd, owned by P1)
A CanvasLayer overlay usable from any scene.
```
func play(script_id:String, label:="") -> void   # await VN.play("ch1_intro") ; scripts in data/story/*.vn
func say(speaker:String, text:String, expr:="") -> void   # await, for quick inline lines from gameplay code
func ask(prompt:String, options:Array[String], speaker:="") -> int  # await, returns index
func show_char(id, expr:="neutral", pos:="center"); func hide_char(id); func set_bg(id) # id -> res://art/backgrounds/<id>.svg
signal line_shown(speaker, text); signal finished(script_id)
var active: bool
```
#### `.vn` script format (plain text, one command per line)
```
# comment
label start
bg mall_exterior                 # set background (fade)
show dot smile left              # show character id, expression, position left|center|right|farleft|farright
hide dot
dot: Text the character says.    # speaker id from data/cast.json; "you:" = player, "narrator:" or no prefix = narration
dot[worried]: Text with an expression change.
"Plain narration line in quotes or without speaker."
choice
  "Option one" -> label_a
  "Option two" -> label_b  [if flag:met_vivian]  [set flag:x=1]  [rel vivian+1]
jump label_c
if flag:met_vivian -> label_d
set flag:met_vivian=1
rel dot+2
money +50
call some_gameplay_hook arg1 arg2    # emits VN.hook(name, args) for gameplay code to handle
wait 0.5
sfx name                          # optional, may be a no-op
end
```
Characters are defined in `data/cast.json`: `{ id: {name, color, portrait_dir:"res://art/characters/<id>/", expressions:[...]} }`. Portraits are `art/characters/<id>/<expr>.svg`, bust-up, 600×900 canvas, character facing roughly 3/4, consistent baseline.

### 2.4 Router
```
func goto(key:String, params:={})   # keys: title, hub, office, workshop, notebook, booth,
                                    #       venue_thrift, venue_antique, venue_estate, venue_online, venue_auction
var params: Dictionary              # params of the current scene
```
Scene map is in `autoload/router.gd` `SCENES` dict → `res://scenes/<...>/<name>.tscn`. Every scene root must work when loaded directly (use `GameState` defaults).

### 2.5 Screenshot / test harness (owned by lead — use it, don't modify)
Run:
```
tools/shot.sh <shotscript.gd> [outdir]
```
It copies the project to a private temp dir (so parallel agents don't clash), imports, then runs the game under Xvfb with `--shotscript=res://<path>`. A shotscript extends `res://tools/shot_script_base.gd` and overrides `run()`; it can `await goto("booth")`, `await wait(1.0)`, `await shot("booth_full")`, `tap(Vector2)`, `press_button("Text")`, set `GameState` fields, etc. PNGs go to `outdir` (default `shots/<scriptname>/`, git-ignored). `tools/test.sh <test.gd>` runs headless logic tests (extends `res://tools/test_base.gd`).

Every part MUST ship at least one shotscript in `tests/shots/` that walks through the part's main screens/flow and screenshots each meaningful state, so critics can review real output.

---

## 3. Art direction (all art parts follow)

- **Look**: warm, cosy "golden-hour antique shop" illustration. Flat vector shapes with soft shading layers (2–3 tones per material), subtle paper grain via low-opacity pattern, rounded friendly silhouettes, clear outlines in a dark warm brown (`#3b2a20`, 3–4 px at 1280×720), not pure black.
- **Palette** (Palette autoload exposes these):
  - ink `#3b2a20`, paper `#f4ead7`, paper_dark `#e6d5b5`, wood `#8a5a3b`, wood_dark `#5e3b26`,
  - brass `#c9a24a`, sage `#8fa58a`, teal `#2f6f73`, rose `#c46a5a`, plum `#6b4a6e`, night `#24303f`
  - money green `#4f8a4b`, danger `#b84a3a`.
- **UI**: paper cards with torn/deckled edges, brass-framed buttons, price tags on string, handwritten notes (PatrickHand) for notebook & tags; serif (Lora) dialogue text on a semi-opaque paper dialogue box with the speaker's name on a coloured ribbon tab. Smooth tweens (0.15–0.35 s), button press squash, item "pop" when revealed.
- **Characters**: grounded, adult, diverse, expressive; each with a strong silhouette and signature colour/prop.

## 4. Cast (original)
| id | Name | Role | Signature |
|---|---|---|---|
| you | (player, named at start; not drawn) | heir to Rosalind's booth | — |
| dot | Dorothea "Dot" Kessler, 71 | Rosalind's old partner, mall manager, appraisal mentor, dry wit | loupe on a chain, cardigan, silver bob |
| benny | Benedict "Benny" Okafor, 26 | online reseller, Swapline whiz, friendly rival/best friend | snapback, phone, bomber jacket |
| vivian | Vivian Thorne, 40s | owner of Thorne Fine Antiques, polished rival who bids against you | camel coat, pearl earrings, red lipstick |
| gus | Augustin "Gus" Pellerin, 60s | storage auctioneer, rapid-fire patter | bolo tie, cowboy hat, clipboard |
| marisol | Marisol Reyes, 30s | runs pop-up estate sales, kind, carries family stories | headscarf, clipboard, lanyard |
| ike | Isaac "Ike" Mendel, 50s | manager of Second Chances thrift, gruff softie | apron, reading glasses on head |
| june | June Albright, 60s | owner of Albright's Antiques (antique store), proud, sharp haggler | brooch, cat-eye glasses |
| Customers | ~10 distinct customers with traits & favourites (P7 designs and draws them in `art/customers/`) | | |

Story: 12-week season, ~3 chapters. Mystery thread: Rosalind's notebook references "the Larkspur Set" — a scattered set of pieces from the town's old pottery; completing it is the season's climax. Vivian wants it too.

## 5. Economy targets (rough)
- Starting money $400, plus Rosalind's six unpriced odds and ends (~$15–60 each, free stock, ch1 intro `call starter_stock`). Rent ramps in: $200 (week 1), $275 (week 2), $350 (week 3), rising to $600 by week 12. A short rent night is a partial payment: Dot takes the till down to $40 and books the rest as back rent (3 days' grace; a second miss closes the booth). Day = 08:00–21:00 (780 game minutes).
- Travel: thrift 30 min, antique store 30 min, estate 60 min, auction 60 min, online pickup 45 min.
- Typical flips: thrift buy $2–40 sells $10–300; antique store buy $40–600 sells $80–1500; auction unit $50–1200 contains 6–14 items.
- Sets: completed set value = sum × 1.6–2.5.
- Integration economy pass 2: auto tags never go below cost + 30% (BL.default_ask; the tag shows its margin, the haggle card warns before a loss). Jackpot curve: a guaranteed sleeper (5–20× its price) every 2–3 trips to the thrift / Swapline / estate sales (GameState.begin_trip / jackpot_at; rw5 ties it to the venue rhythm, below); about 1 auction unit in 4 hides a standout worth more than the unit sells for (rivals bid on what they can see). June tickets ~0.65 of market, appraised with provenance, 15–25% haggle room, plus her finder service (a missing piece of a set you've started). Visitors per shift and what people pay grow with reputation; collectors pay ~1.5–2× in their categories; anyone who loves a complete set's category bids on it whole.
- Integration economy pass 3 (weeks 1–3 retune): a thrift sticker never asks more than half of what a genuine piece is worth as it sits (fakes still sticker as the real thing), with less pure junk on the floor; every thrift trip in week 1 hides a jackpot sleeper. Estate bundles run 2/4/6/8+ pieces at 6/14/22/30% off (Marisol tags ~0.78 of market). Storage units: fewer filler pieces, real finds are things worth carrying home (most finds are keepers), rivals stop at ~0.38–0.64 of what they can see, so a won unit pays ~1.5–2× its hammer; the dig tally counts keepers only and subtracts the dump fee, matching the haul summary. Booth haggles carry risk: pushing past a customer's limit sours them and they can walk (with a tell — "glances at the door" — one push before); out of patience and still far apart, they leave instead of making a final offer. The hub planner shows the pace: "At this pace: +$X by Sunday, $Y spare / short" (GameState.pace(), from the last three days' result at book value, rent left out). Targets (tests/integration_weeks_test.gd): an expert ends week 3 with $800+, a careless player survives three weeks with a strike.
- Rework step 1 (busy and quiet hours): visitors per shift = the booth's pull (appeal, reputation, a full booth; above 7 a shift it grows at 0.4x so the hour still matters late on) × the browsers drawn from today's pool over the shift (`booth_logic.gd` "Foot traffic": `traffic_curve/window_traffic/pool_size/crowd_left/crowd_draw/record_shift/expected_visitors`, state in `GameState.foot_traffic`), capped at 16. Weekdays peak at lunch (11-2) and after work (5-7), with quiet mornings, mid-afternoons and last hour; weekends are busier with a long midday swell and a bigger pool (×1.4). The day's pool (4.5 traffic-hours) thins as you sell, inside a shift too (pool × left × (1 - e^(-hours/pool))), and refills between shifts (time constant 2 h), so a third back-to-back shift is thin, a shift after a rest gets most of the crowd back, and standing there 9 to 9 draws no more than two timed shifts. The booth books the minutes actually worked and the people who actually came, at closing. Before opening into a thin crowd the booth asks ("Thin crowd: ~N browsers ... Open anyway?") and names a better time. The hub planner charts today's traffic by hour (pale tops = people already met, rose line = hours worked; tap it for a plain-English read) and its note gives ~N browsers for the next rush.
- Rework step 2 (Dot minds the booth): "Leave Dot in charge" (a switch under the booth's appeal card with a live status line, `GameState.dot_minding.on`, off by default and for old saves; Dot offers it in a short scene the first time you're in the booth from day 2, flag `dot_offer_seen`). While it's on, opening hours that pass outside your own shifts are hers (`scenes/booth/dot_minder.gd`): `GameState.advance_time` settles them from a cursor in batches by the hour, `GameState.tending_booth` is true while you run a shift so nothing is minded twice, and at night she minds up to 21:00 before rent. Her sales come on top of yours: her browsers are her own trickle (DOT_TRICKLE of the booth's hourly pull per traffic-hour: 0.25, 0.3 from rw6) and never use up the day's crowd, and she leaves new arrivals for you (a piece shelved today, `shelved_day` stamped by `stamp_shelf`, is hers to sell from tomorrow). She sells ONLY at the tag; anyone whose limit is under it walks out (she notes what they'd have paid). Her cut is 15% rounded down (COMMISSION; ledger line "Dot's cut: ...", a cost). No regulars, requests, friendship, reputation or story moments while she minds; never story pieces, Larkspur, request-held pieces, Swapline listings or a piece of a complete set on show. Story scenes that take her away (diner, the day she shuts early, the finale auction; `AWAY`, from flag `beat_<id>_at` set by story_director.mark) shut the booth those hours. News = sales, walk-outs or request messages: arriving at the hub or booth shows only a toast ("Dot sold 2, +$87 · tap for her ledger"); the "While you were out" card (`scenes/booth/dot_ledger.gd`, tap outside to close) opens on a tap, by itself when someone walked out (a row per balked piece: tag with a BALKED stamp, what they'd pay, "Lower to $X"; "Go to booth" at the hub), and at lock-up. Three-week sims (tests/rw2_dot_minds_test.gd): Dot never costs the two-shift expert anything; one shift + Dot never loses; with the freed lunch spent on a second buying trip, one shift + Dot beats one shift alone (see "Economy after the rework" below for the current size of that gain); two buying trips and no shifts ends well under half the expert.
- Rework step 3 (fresh and stale stock, `scenes/booth/stock_age.gd`): one stamp per piece, `shelved_day` (set as the clock moves via DM.stamp_shelf -> SA.stamp, and whenever the booth redraws). A piece that comes down keeps `was_shelved_day` + `off_shelf_day`; back up within 3 days (REST_DAYS) it gets its old day back (moving it along the shelf, or pulling and re-shelving the same day, is no refresh); rested 3+ days it's a new arrival again. NEW = shelved today or yesterday: +2 appeal each (cap +8), a pick weight ×1.2 (×1.45 for a regular), and 3+ new arrivals add +0.5 browsers to the booth's pull. STALE = 7+ days on the shelf: pick weight ×0.65, and appeal −(2 per stale piece + 12 × stale share), cap −24. A stale booth also loses lookers: pick_item's chance anyone stops is ×(1 − 0.35 × stale share) (STALE_KEEP), and the booth's pull counts appeal continuously (3 + max(0, appeal − 10)/25 + rep/18, so every lost appeal point costs browsers). A 10%+ mark-down on a stale tag (`marked_down_day` + `marked_down_price`) buys it another week; the price sheet's −10% rounds down (SA.markdown_price: $105 -> $90) so it always counts; a tag raised back above the marked-down price loses it, and the next mark-down has to be 10% under the last one. Returning browsers (not first visits or walk-ins) remark on about one visit in two: "Still got the X, I see" (stale since their last visit) or "Oh, the X is new since I was in!". In the booth: a teal NEW ribbon on fresh pieces, a faded, dusty look and corner cobweb on stale ones; the appeal card adds "N new arrivals +X" / "N stale pieces −Y" rows; the breakdown has a New & stale row, Dot's tip and a "Rest N stale in the stockroom" button; the stockroom shows a "Rest N stale" button (box-and-arrow "stow" icon) while any are stale, which right after resting turns into a one-tap "Fill N gaps: new stock" (booth.gd `_fill_plan`, new arrivals first), NEW / STALE Nd / REST Nd card badges, and Fill shelves skips pieces that would go back up stale; the price sheet says how long a piece has been out. A stale piece is washed out (tint + the condition shader's `stale` desaturation), dusty, with a filled ~44 px cobweb and a "9d" dust chip; the NEW ribbon (17 px) hangs off the art's outer top corner. Old saves and presets: what's on show counts as shelved two days ago (neither new nor stale); a save from before rw3 (no flag `rw3_shelf_days`) has its rw2 stamps brought up to day − 2 once on load (SA.migrate_save). The workshop taking a piece off the shelf stamps its rest at once. pick_item / valuation read "regular" without making customer records (BL.is_regular). Two-week sim (tests/rw3_rotation_sim_test.gd: deep stockroom, Dot minding daily, you tend two lunches a week): resting stale stock earns ~1.4x filling once and ~1.2x only topping up gaps.
- Rework step 4 (weekly market trends, `scenes/hub/market_trends.gd`, text in `data/trends.json`): from week 2, each Monday the Larkspur Falls Gazette's market column names one category UP (+25/30/35/40%) and one DOWN (−15/20/25%), each with a short in-world reason (two per category and direction). Rolled from (`GameState.market.seed`, week): a new save gets a random seed (a fixed one under the test harness, so sims repeat), a pre-rw4 save one from its run id; never the same hot or cold category two weeks running; a week once read is kept in `GameState.market.weeks`. Story weeks can fix a trend (`data/trends.json` "forced" or `flags.trend_force`, {"<week>": {up, down, up_reason, ...}}). The one price hook is `ItemDB.trend_factor(inst_or_cat, kind)` / `ItemDB.street_value(inst)`: "sell" (what buyers pay) is the full move and feeds booth valuation (so Dot's sales and knows-worth caps too), the appeal card's fair-price check, the auto tag (`BL.default_ask`), the price sheet's Market button and Swapline buyers and listing suggestion; "buy" passes on 40% to dealers who read the paper (June's tickets and Marisol's tags via `ItemDB.suggested_price`, Swapline's savvy sellers, auction rivals' read of the doorway); Ike's thrift stickers never move (sleepers stay sleepers); "eye" makes booth browsers pick up hot pieces ×1.3 and cold ones ×0.85. `ItemDB.market_value` (true value: appraisals, book worth) is untouched, and story / Larkspur pieces never follow the trend. UI: the Monday "What's hot" card (`scenes/hub/trend_card.gd`, a Gazette clipping with drawn engravings of a typical piece, shown once a week in the hub's morning flow; a specialist in either category gets a pencilled note), a hot/cold chip taped to the hub map's corner (`trend_chip.gd`, tap for the card), a "Hot / Cold this week" line on the booth price sheet, and the notebook's Market tab (`scenes/notebook/market_page.gd`: this week's clipping and what it means, past weeks, your stock in the news). rw2's trip sims now average six seeds, each with its own run of trends. Round 2: three season-neutral reasons per category and direction. Tags remember whether the market set them (`tag_auto`: `BL.auto_tag` from Fill the shelves / dragging out an untagged piece, the price sheet's Market button, a Swapline listing posted at the suggestion — `l.auto`); a hand-set tag drops the mark. `scenes/booth/retag.gd` plans Monday's re-tag (market tags whose week's tag moved; hand-set tags on show or listed, in a category that moved this week or last, 15%+ over / 13%+ under the week's market) and the Gazette card's "Re-tag for this week (N)" opens `retag_sheet.gd` (move all market tags in one tap, fix hand-set ones one tap each). Lead time: from Thursday `MT.rumour()` names next week's hot category (Gus on odd weeks, Benny on even; it's the seeded roll, so it's right), shown once a week by `rumour_card.gd` in the hub's morning flow, pencilled on the chip ("Next week: X?", tap for the card) and in the notebook; dealers' tags only follow on Monday. The price sheet compares a news piece's tag with this week's market and tells a stale piece in a hot week to re-tag at market before cutting. Collector phone offers follow "sell", picker prices "buy". Dot's batches read their own day's week (`MT.at_day`). Mark-downs (rw3) also count from the lowest tag before a raise (`shelf_low`), so raise-in-a-hot-week-then-cut isn't a mark-down; Monday's re-tag moving a marked-down tag keeps the mark-down. The notebook's Market tab has its own trend icon.
- Rework step 5 (venue rhythm, `scenes/hub/venue_rhythm.gd`, state in `GameState.venue_log`: visits per venue, Swapline waves seen, thrift pieces taken off the current racks, the jackpot curve's per-venue counters): no more "thrift every morning". Second Chances puts out NEW RACKS on Tuesdays and Fridays (and day 1): `thrift_data.gd` builds the rack from the rack day's seed (20 pieces, a planted find in the dig bin 85% / on the shelves 50%), and every other day the floor is what's left: other shoppers buy it down (12%/day plus up to 33% for a wanted piece: sleepers and real value go first), what you bought stays bought (`TData.take(e)`, `VR.taken()`, cleared by the next racks), and two plain front-door donations (rarity ≤ 2, no sleepers) trickle in each day. Back the very next day (not a rack day) and the floor is PICKED OVER (`VR.picked_over`: you were in yesterday): the pickers take 22% of what's left plus up to 70% more of the wanted pieces, for good. `TData.stock(d)` is deterministic from (rack day, day, your visits, what you took before today); `TData.floor_now()` also drops today's buys. Numbers (tests/rw5_venue_rhythm_test.gd): rack days ~20 pieces / ~$326 of 2x+ margin / 2.5 sleepers on the floor, other days ~14 / ~$175 / 1.0; a spaced floor ~11 pieces / $122 vs picked over ~7 / $63; weeks 2-5, rack-day trips are worth ~$367 each vs ~$130 for a daily habit, which earns only ~25% more for 3.5x the trips. Jackpot curve (`VR.jackpot_for`, called from `GameState.begin_trip`): thrift every rack day, between them a spaced trip (2+ days) if the last one had none, never on a picked-over floor, and in week one every trip but every other picked-over one (a daily beginner still finds 5 in 7); Swapline a wave you haven't looked at, every other time (the first always); estates every 2-3 sales as before; still one per day. Swapline posts in waves (`VR.wave_key`: every evening at 5 PM, Saturday and Sunday also at 8 AM; `SData.wave_listings(w)`, ids `L<wave>_<i>`): looking again before the next batch shows the same listings (chats and saves last as long as the wave). Albright's turns over on Mondays with the Gazette (`AData.cycle` = week; was every third day), so June is a weekly stop, not a daily one: buying her two best deals every day of a week, the last two visits find about a third of the first two. Estates and auctions keep their own schedule. Shown on the hub: a ribbon on the map tag (NEW RACKS TODAY in teal, PICKED OVER in rose, LAST IN N DAYS AGO, Albright's NEW STOCK on Mondays; `HV.badge`), the thrift tag's hook on a picked-over day is "New racks Fri", the Swapline phone's badge counts an unseen batch only, the planner notes new racks today / tomorrow / picked over / June's new stock, and the trip card says it in words, with a "Last in N days ago" chip and, for the thrift, the week strip (NEW RACKS on Tue and Fri, your visits ticked, picked-over days pencilled). In the thrift, Ike says it (`TData.rhythm_line`), a second sign under the deal sign reads NEW RACKS TODAY / PICKED OVER / RACKS OUT <day>, and a picked-over shelf stands half empty with dust rings. Sims: integration_weeks' expert and rw2's players skip a picked-over thrift floor (rw2's go to Albright's instead; their lunch trip is June early in the week, Gus's auction on auction days, else Swapline's latest batch); every sim records its thrift buys (`TData.take`) and what it bought off June's week (the old sims re-bought June's same pieces every day of her cycle). (Supply then ran below what one evening shift sells, so rw2's Dot gains were gone: fixed in rw6, below.)
- Rework step 5, round 2 (critic fixes). One sleeper per venue per day (`stats.jp[venue]`; the old single latest-find record is still read): a Swapline find no longer uses up the thrift's rack-day sleeper. A thrift sleeper is planted on the day it was found (`VR.jackpot_days`, `venue_log.j_days`) and stays that sleeper on later days of the same racks until it's bought (the floor is rebuilt day by day: donations, then that day's sleeper). Between the racks: 4 donations a day (was 2), about one in seven a scarce piece that Linda prices fairly (never a sleeper); other shoppers 8%/day (was 12%) plus up to 33% for a wanted piece; the racks always plant a find on the shelves and almost always in the dig bin (100% / 95%). The pickers only beat you to the floor on days you come back the very next day (`VR.picked_days`): Tuesday-then-Thursday is a spaced habit. Numbers: rack days ~20 pieces / $350 margin, other days ~17.5 / $233; a spaced Thursday or Sunday has ~8.5 pieces worth taking; picked over ~9 pieces / $94. June tops up on Thursdays (`AData._topup`: 3 new pieces in the jewelry case, 1 on the parlour floor in the spots of pieces that sold, and another look at the back room's last place with the Monday Larkspur odds: Larkspur turns up there in ~45% of weeks); the hub ribbon reads TOP-UP TODAY, June says so once. Booth demand: the booth's word of mouth flattens out sooner (`BL.REACH_KNEE` 7 -> 5, `REACH_SLOPE` 0.4 -> 0.3), so a late-game peak shift draws ~8-10 browsers (how many of them buy, and the routine numbers: rw6, below). rw2: sims roll their own dice per step and per browser (paired Dot on/off comparisons), the two-shift expert is averaged over six seeds, the second buying trip goes where stock is fresh that day (June Mon / Thu, Gus Wed / Sat, Marisol Fri, else Swapline) plus the lunchtime and evening Swapline batches.
- Economy after the rework (rw6; this supersedes the scattered per-step numbers above where they disagree). HOURS are the scarce resource: a 13-hour day holds about two sourcing trips, the workshop and two rush shifts, and a player who sources from a mix of venues buys more than those two shifts sell, so the rest of the day's selling is Dot's (her hours sell about a tenth of yours per hour, at the tag, minus her 15%). Demand side (`booth_logic.gd`): about three in ten browsers who'd otherwise pick something up are only looking (`BROWSE_KEEP` 0.7 on pick_item's chance anyone picks something up); a named customer who has bought from you (or Dot) in the last 3 days is 0.55x as likely to buy again per purchase (`SATED_DAYS`, `SATED_KEEP`: the town only buys so much, strangers off the street are always new); word of mouth slows as the name grows (a reputation point per 2 happy booth sales at 0, 4 at 50, 6 at 100: `REP_WORD_BASE`/`REP_WORD_STEP`, `stats.rep_word`), so "Local legend" comes mid-season for a planner and late for a steady player instead of in a fortnight; a known name adds up to +20% to what people pay (`REP_PRICE`, was 25%). Dot's trickle is `DOT_TRICKLE` 0.3 (was 0.25). Supply, the venue rhythm, the jackpot curve, Dot's cut and the rent ramp ($200, $275, $350, then up to $600 by week 12) are unchanged. Season tables (tests/integration_weeks_test.gd, twelve weeks, seed 99; players in `tests/lib/econ_sim.gd`): the careless player (3 cheapest thrift pieces, never cleans, two blind shifts) gets through week 3 (~$155) and closes in week 5 when rent passes what junk earns; the average player (guide eye, some timing, Dot, no rotation) gains ~$1,150 a week after rent in weeks 1-3 and ~$500 in weeks 7-12 (~$7.7k at the end); the planner with the guide eye ~$14k; the expert planner (true values, rack days, rush shifts, Dot, rotation, Monday re-tags, ~12 active hours a day) ~$7.9k after week 3 and ~$36k at the end, ~$2.6k a week early and ~$3.4k late (no runaway after the name maxes). Guardrails (tests/rw6_loop_guardrails_test.gd, four weeks, eight seeds): the planner gains ~$11.4k at ~$34 of book worth per active hour and keeps ~11 pieces on show after the evening rush (Dot sells ~16% of its pieces); the old loop (thrift every morning, shifts till closing) ~$4.7k at ~$13/hour; June only ~$4.6k ($26/hour), Swapline only ~$3.4k ($14/hour), Dot only (two trips a day, never behind the counter) ~$2.6k; one evening shift + a second buying trip gains ~+43% with Dot (worst seed +22%; rw2's own sim: ~+25%). integration_economy's average one-shift player: weekly cash ~[1192, 2717, 3825, 4041]; its mixed routine keeps ~11 on show after the shift and makes ~$110 of book worth per sourcing hour vs ~$71 for thrift every day. Late-game sinks (steps 19-22) should be priced for a ~$10-15k bank (a good human) with room for the ~$35k planner to buy more, not everything.
- Economy after the rework, round 2 (rw6 critic fixes; supersedes round 1's season numbers above). Game changes: (1) Dot's loan: no game over in weeks 1-5 (`GameState.RESCUE_WEEKS`). A missed rent still gives the late mark and Dot's warning; a rent night that would close the booth (a second miss, or back rent still owed when the 3-day grace runs out) is her loan instead: the till goes down to the float, she lends the rest (`flags.dot_loan`, `flags.dot_loans`, event `dot_loan`: the night slip stamped LOAN, her `rent_scenes` "loan" scene, a toast), the late mark stays, and she takes it back with a rent from week 6 on that the till covers with the float left (event `loan_repaid`); never interest, never a closing over it. From week 6 the old rule stands. (2) Dot's mark-downs (`DM.markdown_plan` / `DM.apply_markdowns`): her ledger card carries a strip "DOT'S MARK-DOWNS" with one "Mark down N" button: a piece someone walked out on goes to the best offer she heard (`balk_offer`, remembered on the piece; never below cost plus the margin unless it has sat 14 days), a stale piece gets the price sheet's -10% (not below cost unless it has sat 14 days, then she halves it: "let it go"). She judges by what happened at the booth, never by true value. At lock-up the card also comes with no news when she has a new plan (once per plan, `flags.dot_md_seen`). (3) The town's limit, softened for friends: a regular is only half as sated (`BL.SATED_KEEP_REGULAR` 0.775 per recent purchase vs 0.55); a sated customer with nothing to buy says what they got and when (`BL.sated_line`: "Still enjoying the Rotary Desk Telephone I got yesterday"); browsers who only look (no request, no remark, no set offer, not a regular, not sated) are grouped into one tapless beat in the shift ("Three folks just browsed", faces on a slip, up to 3 at a time: `booth.gd _preview / _lookers_beat`); the shift report shows "Word is spreading" (progress to the next reputation point, how many happy sales are left, "slower as your name grows": `BL.word_of_mouth`). (4) Dot's dice include the run's market seed (`DM.run_seed`). The simulator (`tests/lib/econ_sim.gd`) has no perfect information outside the expert's read of value: auction bids go to the player's own read of the doorway and can be outbid; Swapline and estate haggles land anywhere from the floor to the ask (savvy / sentimental sellers and Marisol sometimes hold firm); the guide eye sees through about half the reproductions (a careless player a quarter) and sends a scammer's deposit 30% of the time; booth haggles vary by player. Players: naive (blind), careless-but-trying (guide eye, cleans, fills the booth, never reads the map or Dot's card, says yes to Dot), average (adds timing, June on Mondays, the phone's evening batch, takes Dot's mark-downs), expert planner, and the planner with the guide eye. Season tables (tests/integration_weeks_test.gd, four seeds): the blind player gets a late mark in week 4, Dot's loan in weeks 4-5 and closes in week 6 on every seed; careless ends ~$2-5k (book worth flat or falling after week 6: a booth clogged with reproductions nobody will pay for); average ~$21k (+$1.8k a week early, +$1.7k late, at most one losing week, 15% of its pieces sold by Dot); the planner with the guide eye ~$30k; the expert ~$43k (~1.95x the average). With fakes partly spotted and Dot clearing what won't sell, a player who reads the map and Dot's card outgrows the rent ramp by mid-season: rent pressure now falls on players who don't read anything (the careless player's weeks 7-12 gain nothing), and the stake for a good player is the Mall Standing. Guardrails (tests/rw6_loop_guardrails_test.gd, eight seeds, four weeks, both the expert's eye and the guide eye): the planner $38/active hour (guide eye $31); two alternative mixed plans, thrift & estates ($30, $21) and June & Gus ($32, $25), are within 25% of it with the expert's eye; the old loop ~$12/hour; one evening shift + a second trip gains +46% with Dot (rw2's own sim: +23%). integration_economy (six seeds): the venue rhythm gains +35% more than thrift-every-day with the same one shift, at about the same return per sourcing hour ($74 vs $80). Price late-game sinks (steps 19-22) for a ~$20-30k bank for a good human, ~$40k+ for the expert, with the careless player's ~$3k never enough for the big ones.
- Rework step 7 (the Larkspur registry, `autoload/larkspur.gd`, a static helper over `GameState.larkspur`, saved; `GameState.lark()` returns it). The five Larkspur pieces are one-of-one: per piece an entry {state: unknown | rumoured | located | yours | elsewhere, holder, uid, since, moves, history[{day, state, holder, note}] (last 16)}. Holder ids: player, reyes_family, june, vivian, swapline_seller (Doreen P.), city_buyer, kessler_unit, panama_dealer, hill_estate, rosalind_hatbox, buyer (a sale nobody named), customer:<cid>, swapline:<handle>, collector:<branch>; `LK.holder_label` / `LK.note_line` word them. Hooks: `GameState.add_item` -> `LK.on_added` (a genuine piece becomes yours; a second genuine copy of a piece you hold is demoted to a later copy, so exactly one genuine instance exists); `GameState.remove_item(uid, to, note)` -> `LK.on_removed` (the buyer becomes the holder: booth `BL.record_sale` and Dot's sales pass `customer:<cid>`, Swapline `swapline:<handle>`, collector calls `collector:<branch>`, the VN hook `sell_piece <id> <price> [to]` / `lose_piece <id> [to]`; w2's sugar bowl sale passes `vivian`); `GameState.refresh_story_flags` -> `LK.sync()` reconciles with the stock and the story's flags (June's creamer hint / the Reyes sale / creamer_left_with_family or any Reyes outcome without the creamer -> Reyes family; the w6 beat -> located with June, vivian_has_stand -> Vivian; Benny's teapot talk -> rumoured, the hunt -> Doreen's listing, teapot_lost or fake_only -> someone from the city; Rosalind's letter / Gus's preview / the finale beat -> unit 31C, finale_winner vivian / panama / hank -> that holder; June's back-room leads -> rumours). A piece is never deleted from the registry. has_<piece> flags and `larkspur_count()` read the registry (reproductions never count). Old saves: `LK.migrate()` on load builds the registry from stock + flags (a piece once held, by flag or a "Sold <name>" ledger line, and now gone -> elsewhere with `buyer`), and demotes duplicate genuine pieces (the story's copy stays genuine). Random loot: `ItemDB.roll_item` turns every Larkspur roll into a later copy (`authentic` false, `later_copy`, a tell in its provenance: printed mark, heavy body, bright purple, a gift-shop sticker); appraisal catches later copies more easily (+0.25); story weights: estate 0.6 -> 0.3, antique 0.35 -> 0.08 (fewer traps; June's front stock was no_story already). Story set pieces (`SP.story_inst(..., genuine)`, the finale's vase) stay genuine. June's back-room Larkspur place (`AData._larkspur_filter`): the genuine piece only while the registry says she holds it (`LK.june_piece()`: holder june, state elsewhere; the cake stand's located-with-June week is its own set piece), otherwise her honestly ticketed copy ("LATER COPY. Gift-shop Larkspur, 1980s...", `repro_known`, priced as a copy) and she says so in the back room and when asked; her Larkspur talk names who holds a piece that's elsewhere and gives a lead per untraced piece (now about pieces, not venues: no dig bin makes a genuine one). Notebook: the Larkspur set page's "Where each piece is" (`notebook.gd _lark_row`): per piece a state stamp (NO TRACE / RUMOURED / FOUND IT / MINE / ELSEWHERE) and the last known holder, Rosalind's pencil for unknown / rumoured, your blue pen for the rest; an unchecked copy in your stock while the real one is elsewhere gets "...so which is the real one?". Tests: tests/rw7_larkspur_registry_test.gd; shots tests/shots/rw7_notebook.gd.

## 6. Parts & ownership

| Part | Owns |
|---|---|
| P1 VN engine, UI theme, title/save | `autoload/vn.gd`, `autoload/palette.gd`, `vn/`, `ui/`, `scenes/title/` , `data/cast.json`|
| P2 Cast & backgrounds art | `art/characters/`, `art/backgrounds/` |
| P3 Item catalogue, item art, notebook | `autoload/item_db.gd`, `data/items.json`, `data/sets.json`, `art/items/`, `scenes/notebook/` |
| P4 Workshop: appraise, clean & repair minigames, bench timers | `scenes/workshop/` |
| P5 Auction + Estate sale | `scenes/venues/auction/`, `scenes/venues/estate/` |
| P6 Thrift + Antique store + Swapline buying | `scenes/venues/thrift/`, `scenes/venues/antique_store/`, `scenes/venues/online/` |
| P7 Booth, customers, haggling, Swapline selling | `scenes/booth/`, `data/customers.json`, `art/customers/` |
| P8 Hub/day loop, story, perks, office decor, GameState | `autoload/game_state.gd`, `scenes/hub/`, `scenes/office/`, `data/story/`, `data/perks.json`, `data/decor.json` |

Each part also owns `tests/shots/<part>_*.gd` and `tests/<part>_*.gd`.
