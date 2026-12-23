# PATINA — An Antique Mall Story

Original 2D visual-novel management game for Android (landscape), built in **Godot 4.3** (GDScript, `gl_compatibility` renderer so it runs on low-end phones).

This file describes how the game works **now**. Why things are the way they are is in [docs/DECISIONS.md](docs/DECISIONS.md); ideas not built yet are in [docs/BACKLOG.md](docs/BACKLOG.md). The full step-by-step build history (every rework step, critic round and tuning run, with flag and hook names) is kept in [docs/archive/DESIGN-2026-12-19-full-history.md](docs/archive/DESIGN-2026-12-19-full-history.md). Code comments cite this file's section numbers (§2.1–§2.5, §3, §5), so keep them.

You inherit a stall-and-a-half and a mountain of debt at **The Magpie's Nest**, a sleepy antique mall in the river town of **Larkspur Falls**, from your late great-aunt Rosalind. You have one season (12 weeks) to keep up the weekly rent, rebuild your booth's name, and figure out what Rosalind was really hunting for in her last notebook. After the season you can play on in a free-play year or start over.

The scope/quality benchmark is the genre of storage-unit-flipping sims (bid, uncover, appraise, clean, resell, upgrade). We do NOT copy any existing game's name, characters, art, UI or text. Our angle: everything is presented as a warm, illustrated 2D visual novel with real characters, and sourcing is broader than storage units.

---

## 1. Core loop

Hours are the scarce resource. A day runs 08:00–21:00 and holds about two sourcing trips, the workshop and two well-timed booth shifts; everything else competes for the rest.

```
 Morning (Hub: town map / office / planner)
   ├─ Go SOURCING (costs time; each venue has its own rhythm, §5.3)
   │    ├─ Second Chances thrift   cheap, mostly junk, sleepers; NEW RACKS Tue/Fri, "picked over" if you come daily
   │    ├─ Albright's (June)       expensive, best quality odds, haggle; new stock Mondays, top-up Thursdays
   │    ├─ Estate sales (Marisol)  pop-up on set days; rooms, family stories, bundles, haggle
   │    ├─ Swapline (online)       listings in waves, message sellers, scam risk, pickup
   │    ├─ Pellerin's auction (Gus) event days; peek at units, bid vs rivals with tells, uncover contents
   │    └─ Late game: Historical Society, Hartwell's (city saleroom), the riverbank dig (§5.10)
   ├─ WORKSHOP   appraise, clean & repair minigames, bench timers; multi-stage masterwork restorations
   ├─ NOTEBOOK   Rosalind's notebook: prices seen, sets, the Larkspur page, Market, People
   ├─ BOOTH      tag and shelve stock; open a shift at a busy hour; customers browse, haggle, buy, make requests
   │             or leave Dot in charge (sells only at the tag, takes a cut)
   ├─ SWAPLINE   list items online
   ├─ FRIENDS    chat, sit with someone for an hour, set a gift aside, one evening visit after closing
   └─ OFFICE     decorate, pick PERKS, Dot's list (free-play year)
 Night: evening ledger, story beats, next day. Rent comes out of the till every Sunday night;
 a rent night the till can't cover ends the run.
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

## 2. Tech contract

- Godot **4.3-stable**. Base resolution **1280×720**, stretch mode `canvas_items`, aspect `expand`. Landscape. Every interaction must be touch-friendly: tap targets ≥ 64 px, no hover-only information, no right-click, no keyboard required.
- GDScript only. Static typing encouraged. No C#, no GDExtension, no external addons.
- **No external art assets.** All art is original vector SVG written by hand (by us) under `art/`, or procedural drawing in `_draw()`. SVGs are imported by Godot as textures. Keep each SVG < 60 KB.
- Fonts (OFL, in `fonts/`): `PlayfairDisplay-Variable.ttf` (titles), `Lora-Variable.ttf` (VN body text), `Nunito-Variable.ttf` (UI), `PatrickHand-Regular.ttf` (handwriting: notebook, price tags).
- Shared autoloads (in `autoload/`, registered in `project.godot`) — API is fixed; implementations may be extended. The other files in `autoload/` are static helpers, not autoloads (§6).

| Autoload | Purpose |
|---|---|
| `GameState` | money, day/time clock, inventory, booth, flags, relationships, perks, decor, save/load |
| `ItemDB` | item catalogue, sets, value/appraisal math, item instance creation |
| `VN` | visual novel runner: backgrounds, portraits, dialogue, choices |
| `Router` | scene switching with fade |
| `Palette` | shared colours/fonts/theme helpers |
| `ShotRunner` | screenshot/test harness (dev only) |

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

### 2.2 Item instances (ItemDB)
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

### 2.3 VN (autoload/vn.gd)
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
Characters are defined in `data/cast.json`: `{ id: {name, color, portrait_dir:"res://art/characters/<id>/", expressions:[...]} }`. Pictures are `art/characters/<id>/<expr>.svg`: the whole person from crown to mid-thigh on a 900×1400 canvas, facing right in 3/4 view, one flat drawing per mood (body, clothes, arms and face together). Screens place them with `PersonArt` (`vn/person_art.gd`): a person stands by their head-and-chest box, with arms and legs carrying on outside it; `data/faces.json` says where each face is, for medallions and small pictures.

### 2.4 Router
```
func goto(key:String, params:={})   # keys: title, hub, office, workshop, notebook, booth,
                                    #       venue_thrift, venue_antique, venue_estate, venue_online, venue_auction,
                                    #       venue_society, venue_hartwells, venue_riverbank
var params: Dictionary              # params of the current scene
```
Scene map is in `autoload/router.gd` `SCENES` dict → `res://scenes/<...>/<name>.tscn`. Every scene root must work when loaded directly (use `GameState` defaults).

### 2.5 Screenshot / test harness (use it, don't modify)
Run:
```
tools/shot.sh <shotscript.gd> [outdir]
```
It copies the project to a private temp dir (so parallel agents don't clash), imports, then runs the game under Xvfb with `--shotscript=res://<path>`. A shotscript extends `res://tools/shot_script_base.gd` and overrides `run()`; it can `await goto("booth")`, `await wait(1.0)`, `await shot("booth_full")`, `tap(Vector2)`, `press_button("Text")`, set `GameState` fields, etc. PNGs go to `outdir` (default `shots/<scriptname>/`, git-ignored). `tools/test.sh <test.gd>` runs headless logic tests (extends `res://tools/test_base.gd`).

Every feature ships at least one shotscript in `tests/shots/` that walks through its main screens and screenshots each meaningful state, so critics can review real output. Test layouts at 1280 and at the test phones' ~1560–1600 px landscape width; many shots take `RWnn_W=1280` / `1560`. Run at most ~3 Godot shot/test scripts in parallel (import contention gives false failures). A background drawn in code runs to `maxf(1280.0, size.x)`; `tests/shots/wide_backgrounds.gd` checks for a seam at 1280.

### 2.6 Screens, settings and touch (`ui/screen_fit.gd`, `ui/settings.gd`, `ui/face_button.gd`)
- **Every screen shape** goes through `ScreenFit`: a wide phone is about 1600x720, an open foldable up to about 1280x1153. Nothing assumes 1280 or 720 is the edge, and what you tap stays clear of camera cutouts.
- **Settings** opens from the gear in the top bar on every screen (the notebook has its own); the game stands still behind it. Only the map and the office offer "Title screen" there, where the day can be saved as it stands.
- **Switches**: larger story text (`story_size()`), less motion (`loop_time()`), relaxed timers (`extra_time()`, 1.75 times as long, rivals included, so prices don't change), vibration (`vibrate()`). New pulses, timers and story text use these.
- **Touch**: small buttons take taps up to 84 units across, never over a neighbour. Words on paper in an accent colour use `Palette.ink()`.
- **Saves** are written whole before they replace the old one, and wait while a storage unit you paid for isn't home yet (`GameState.hold_saves`).
- **Frame limit** on phones: an even share of the screen's rate, at least 60 (`Router.frame_cap()`).

---

## 3. Art direction

- **Look**: warm, cosy "golden-hour antique shop" illustration. Flat vector shapes with soft shading layers (2–3 tones per material), subtle paper grain via low-opacity pattern, rounded friendly silhouettes, clear outlines in a dark warm brown (`#3b2a20`, 3–4 px at 1280×720), not pure black.
- **Palette** (Palette autoload exposes these):
  - ink `#3b2a20`, paper `#f4ead7`, paper_dark `#e6d5b5`, wood `#8a5a3b`, wood_dark `#5e3b26`,
  - brass `#c9a24a`, sage `#8fa58a`, teal `#2f6f73`, rose `#c46a5a`, plum `#6b4a6e`, night `#24303f`
  - money green `#4f8a4b`, danger `#b84a3a`.
- **UI**: paper cards with torn/deckled edges, brass-framed buttons, price tags on string, handwritten notes (PatrickHand) for notebook & tags; serif (Lora) dialogue text on a semi-opaque paper dialogue box with the speaker's name on a coloured ribbon tab. Smooth tweens (0.15–0.35 s), button press squash, item "pop" when revealed.
- **Items**: one item's art shows that item and nothing else (a teacup without its saucer, a box without its contents spilled round it). Things that go together are separate items, stacked or set side by side in the booth.
- **Characters**: grounded, adult, diverse, expressive; each with a strong silhouette and signature colour/prop.

## 4. Cast (original)
Defined in `data/cast.json` (portraits in `art/characters/<id>/`).

| id | Name | Role | Signature |
|---|---|---|---|
| you | (player, named at start; not drawn) | heir to Rosalind's booth | — |
| dot | Dorothea "Dot" Kessler, 71 | Rosalind's old partner, mall manager, appraisal mentor, dry wit | loupe on a chain, cardigan, silver bob |
| benny | Benedict "Benny" Okafor, 26 | online reseller, Swapline whiz, friendly rival/best friend | snapback, phone, bomber jacket |
| vivian | Vivian Thorne, 45 | owner of Thorne Fine Antiques, polished rival who bids against you | camel coat, pearl earrings, red lipstick |
| gus | Augustin "Gus" Pellerin, 64 | storage auctioneer, rapid-fire patter | bolo tie, cowboy hat, clipboard |
| marisol | Marisol Reyes, 34 | runs pop-up estate sales, kind, carries family stories | headscarf, clipboard, lanyard |
| ike | Isaac "Ike" Mendel, 56 | manager of Second Chances thrift, gruff softie | apron, reading glasses on head |
| june | June Albright, 63 | owner of Albright's Antiques (antique store), proud, sharp haggler | brooch, cat-eye glasses |
| hazel | Hazel Kowalczyk, 78 | honorary archivist of the Historical Society; 44 years at the Gazette | (late game, §5.10) |
| pip | Philippa "Pip" Hartwell, 59 | auctioneer, third generation at Hartwell & Sons in the city | (late game, §5.10) |

Voices without portraits (friends' chapters, §5.8): Emil Strand and his daughter Nora (Ike), Clement Okafor (Benny's grandad), Abel Quarrie (June), Lucía Reyes (Marisol's cousin), Nadia Nair (Gus), Celia Thorne (Vivian's mother), Pilar Delgado (St. Brigid's).

Customers: ten booth regulars with traits and favourite categories (Mabel, Walt, Theo, Lou, Hank, Kenji, Priya, Celeste, Dez, Birdie; `data/customers.json`, `art/customers/`), Ambrose Pell (the Quiet Lantern's envoy, a collector), plus daily generated walk-ins who browse, buy and haggle but never make requests or become regulars.

Mall people who appear with the Mall Standing: Pearl Ashby (Dot's help), dealers the Tomczaks, Odalys Fuentes, Winston Pryce, the Lindqvist sisters and Ezra Bloom; old-timers Earl Mott and Gladys Pruitt; Rhoda (owns the diner, run by Lou Martel).

Story: a 12-week season in ~3 chapters. Mystery thread: Rosalind's notebook references "the Larkspur Set", five pieces from the town's old pottery, painted in 1927 by Agnes Thorne (Vivian's grandmother). Finding them is the spine of the season (§5.5); the Order of the Quiet Lantern (a lodge that met above the old bank until 1961) is a side mystery with its own regalia set.

## 5. How the game works

Each subsection names where the rules live in code. Numbers are the current tuning; the tests named hold them.

### 5.1 Money and rent
- Start: $400, plus Rosalind's six unpriced odds and ends (~$15–60 each, free stock, ch1 intro `call starter_stock`).
- Rent: $200 (week 1), $275 (week 2), $350 (week 3), rising to $600 by week 12, flat after (`GameState.rent_for_week`; the Good Tenant perk takes 10% off). It comes out of the till at closing every Sunday night (day % 7 == 0).
- **The rent rule.** If the till can't cover the rent on rent night, the run ends: no partial payment, no grace days, no late marks, no loan from Dot. The mall itself always survives. It is never a surprise: Dot says in ch1 that it's the one rule she can't bend; from the morning before rent night while the till is short, Dot's note (`scenes/hub/rent_warning.gd`: RENT DUE / IN THE TILL / SHORT BY) appears once a day; the planner's pace line turns red ("Missed rent ends the run."); the evening summary says it; and locking up short asks first (Keep selling / Lock up anyway). The night: a FINAL NOTICE slip, Dot's `gameover` scene in `rent_scenes.vn`, then the end card "The Lease Ends" with Start over, Back to rent day (the rent morning's save), Load last morning / last save, Title screen.
- Benny's teapot debt (from week 10) is the one thing that can wait: paid with a rent the till covers both, else marked late, never a game over.
- Old saves: back rent still owed becomes a plain debt to Dot, repaid with a rent the till covers.

### 5.2 The day and the planner
- Day = 08:00–21:00 (780 game minutes). Travel: thrift 30 min, antique store 30, estate 60, auction 60, online pickup 45, the Society 20, Hartwell's 90 (and an hour home).
- The hub planner shows today's foot traffic by hour, the pace ("At this pace: +$X by Sunday, $Y spare / short", `GameState.pace()`), venue news, who's around, the rent warning, and the town days ahead.
- On the first morning, until the first trip out, the map pulses around Second Chances and puts what has nothing for a new player yet in the shade (`HV.first_morning()`). Everything still opens.
- Every day offers a stopping point (the evening ledger); autosave runs on leaving venues and at night. Target: about 10 real minutes per active in-game day.

### 5.3 Sourcing venues and their rhythm (`scenes/hub/venue_rhythm.gd`, `scenes/venues/*`)
- **Second Chances (Ike).** NEW RACKS on Tuesdays and Fridays (and day 1): ~20 pieces with a planted find on the shelves and almost always in the dig bin. Between rack days other shoppers buy the floor down (8%/day plus up to 33% for a wanted piece), what you bought stays bought, and 4 front-door donations a day trickle in (about one in seven a scarce piece, priced fairly). Come back the very next day and the floor is PICKED OVER (pickers take the best for good). A thrift sticker never asks more than half of what a genuine piece is worth as it sits (fakes still sticker as the real thing). Shown on the map ribbon (NEW RACKS TODAY / PICKED OVER / LAST IN N DAYS AGO), the trip card's week strip, Ike's line and a second sign in the shop.
- **Albright's (June).** Turns over on Mondays with the Gazette and tops up on Thursdays (3 new pieces in the jewelry case, 1 on the floor, another look at the back room). Tickets ~0.65 of market, appraised with provenance, 15–25% haggle room, plus her finder service (a missing piece of a set you've started).
- **Estate sales (Marisol).** On their own schedule (Fri/Sat family rotation). Bundles of 2/4/6/8+ pieces at 6/14/22/30% off; Marisol tags ~0.78 of market.
- **Swapline.** Listings post in waves (every evening at 5 PM; Saturday and Sunday also at 8 AM); looking again before the next batch shows the same listings. Sellers range from savvy to sentimental, with scams.
- **Pellerin's (Gus).** Storage units on auction days: peek, bid against rivals with tells, uncover. Rivals stop at ~0.38–0.64 of what they can see, so a won unit pays ~1.5–2× its hammer; about 1 unit in 4 hides a standout worth more than the unit sells for. Fewer filler pieces; the dig tally counts keepers only and subtracts the dump fee.
- **Jackpot curve** (`VR.jackpot_for`, from `GameState.begin_trip`): one sleeper (5–20× its price) per venue per day at most. Thrift: every rack day, and a spaced trip (2+ days) between them if the last had none, never on a picked-over floor; every trip in week 1 except every other picked-over one. Swapline: a wave you haven't looked at, every other time (the first always). Estates: every 2–3 sales.
- Late-game venues are in §5.10. Festivals are in §5.11.

### 5.4 The booth (`scenes/booth/`)
- **The booth is a room at true scale** (`layout.gd` "LY" holds every rule, `booth_stage.gd` shows it, `booth_piece.gd` draws a piece, `booth_style.gd` the room; measured sizes of all items in `data/sizes.json`). Seen straight on like a stage. Every piece stands at its real size; there are no slots: space is the limit, and the player only ever sees "fits" or "doesn't fit" (green places). The booth starts 10 ft wide and each expansion adds a foot, up to 16 (`booth_size` 8 = 10 ft). `GameState.booth` is still a list of displays (always a few spare entries); where each stands is in `GameState.flags["layout"]`.
- **Two distances.** Stepped back: the whole booth, tags on furniture only. Leaned in (tap a table, shelf or stretch of wall): everything on it large, every tag readable, arrows or a sideways flick to the next.
- **What goes where.** Furniture on the floor, low pieces (36 in or less) also in a front row over at most 40% of the width, pictures and clothes on the wall, small things on any top, shelf, under a table or on a seat. Furniture for sale holds other pieces (one level deep), and moving it moves them all.
- **The mall's furniture** can't be sold: tables, shelves, wall shelves, a glass case, crates, plinths, borrowed free in the Dress panel. When a piece of yours sells with things on it, **the mall puts a table of exactly the same height and width in its place** and nothing moves; an empty stand-in goes back at closing. **Any of the mall's pieces can be removed** (`remove_mall`): the Remove button is on the bar when you lean in on one and pinned over Done in the Dress panel, and Undo stays up until something else changes. What stood on it finds another place, or goes to the stockroom. **Any of them on the floor can be swapped**: pick furniture of yours in Stock and tap the mall's (they light up), and yours takes its place with what fits on it. An empty mall table also gives way when "Put out new stock" needs the floor for furniture.
- **Arranging** (`stock_drawer.gd`, the Stock button): tap a piece then a green place, or drag it. "New stock" fills gaps and never moves what's out; "Rearrange everything" does; Undo covers both. "Display only" (`inst.display_only`) keeps a piece out and off the market: it adds nothing to appeal (it does count for the look) and still ages.
- **After a sale** a green ticket marks each gap until it's tapped; "N sold" (`sold_sheet.gd`) lists them. **Find a piece** (`find_panel.gd`) lists what's on show and where, what regulars asked for first.
- **Dress it up** (`dress_panel.gd`): wall, floor, rug, lights, sign, cloths and the mall's furniture, plus garlands, shelf edging, price tags and props (`prop_*`). A dozen or so choices are free; 62 more are unlocked (`data/decorations.json`, `deco.gd` "DC", drawn by `deco_art.gd`): bought here ($10–130), found tucked in with a day's buying, earned (known for a kind of thing, a set sold whole, a big sale) or given by a friend or a festival. Locked ones show how to get them and can be tried on. How it suits the stock is part of the look (next).
- **The look** (`beauty.gd` "BE", card `looks_card.gd`, sheet `looks_sheet.gd`): one to five hearts, apart from appeal, from four equal parts. *Color*: neighbours sharing a color, on a wall, rug or cloth that suits them; every item has one or two color tags (`data/colors.json`), and wood, white, metal and black go with anything. *Theme*: one kind of thing or one style. *Arrangement*: high and low, sets together, one big piece, something on the wall, no surface packed edge to edge. *Dressing*: what you've picked for the room. A booth under 8 displays is scaled down. The sheet says what people notice and gives one idea, never a list of faults. Three hearts and up bring 4 / 7 / 10% more browsers (`BE.crowd()` in `base_visitors`) who'll pay up to 2 / 4 / 6% more (`BE.fondness()` in `valuation`; auto tags don't follow, so the player has to ask for it); a plain booth loses nothing. A clear theme counts as much as variety in appeal.
- **Known for a theme** (`known_for.gd` "KF", `flags["known"]`). Keep the booth mostly to one category or one style and over about three weeks the town says so, faster for a lovelier booth; the best the booth looked during a day is what counts, so selling out isn't punished. Up to two things at once; fades over about 18 days without. People who love it are drawn up to 4× as often (`KF.pull` in `draw_visitors`): about 3 in 10 browsers for toys become 4 in 10 after a week and half when it's known all over.
- **Word of mouth** (`word.gd` "WD", `flags["word"]`). At three hearts and up, someone leaving with nothing may tell a relative or friend whose taste is what they saw ("Not for me, but my mom would love this booth."). That person comes within six days as one of the walk-in portraits, of a fitting age, with that taste, and says who sent them. One a day at most, never a promise to buy. Works while Dot minds (she notes it in her ledger). Uses its own hashed dice, so no other roll moves.
- **What it's worth.** Same simulated seasons, old booth against new (24 average players, 12 weeks): ignored, −0.2% (±1.1); held at three to five hearts, known for one thing, tags raised to match and decorations paid for, +4.8% (±1.0).
- **A full booth** for appeal and traffic is 12 displays, big furniture counting three. Sets count as grouped on one piece of furniture or side by side. An older save is laid out on first load, the most valuable first; what doesn't fit goes to the stockroom with its tag, and the player is told.
- **Tags.** Auto tags never go below cost + 30% (`BL.default_ask`; the tag shows its margin, the haggle card warns before a loss). A tag remembers whether the market set it (`tag_auto`); a hand-set tag drops the mark.
- **Foot traffic** (`booth_logic.gd` "Foot traffic", `GameState.foot_traffic`). Visitors per shift = the booth's pull (appeal, reputation, a full booth) × the browsers drawn from today's pool over the shift, capped at 16. Weekdays peak at lunch (11–2) and after work (5–7) with quiet mornings, mid-afternoons and last hour; weekends are busier (pool ×1.4). The day's pool thins as you sell and refills between shifts (time constant 2 h), so a third back-to-back shift is thin and standing there 9 to 9 draws no more than two timed shifts. Before opening into a thin crowd the booth asks and names a better time. Word of mouth flattens as the name grows; a late-game peak shift draws ~8–10 browsers.
- **A crowded booth.** Past 15 displays, browsers take in the dearer pieces first, so filling every corner with small things never hides the good ones (`pick_item`, `TAKE_IN`).
- **Who buys.** About three in ten browsers only look; a named customer who bought in the last 3 days is less likely to buy again (a regular only half as sated); collectors pay ~1.5–2× in their categories; anyone who loves a complete set's category bids on it whole; 2+ pieces of a set on show can draw a part-set offer. A known name adds up to +20% to what people pay. Lookers are grouped into one beat ("Three folks just browsed"). Style tags: every item has 1–3 styles and each customer a style taste; a match raises interest and price a little.
- **Haggling.** Pushing past a customer's limit sours them and they can walk (a tell, "glances at the door", one push before); out of patience and far apart, they leave.
- **Regulars and requests.** Customers become regulars after 2–3 purchases and bring requests (commissions with a reward). "Put out new stock" keeps a requested piece in the stockroom. Regulars can become friends (§5.9).
- **Dot minds the booth** (`scenes/booth/dot_minder.gd`, switch "Leave Dot in charge", offered from day 2). Opening hours outside your own shifts are hers. She sells ONLY at the tag; anyone whose limit is under it walks out (she notes what they'd have paid). Her browsers are her own trickle (0.3 of the booth's hourly pull) and never use up your crowd; she leaves pieces shelved today for you. Her cut is 15% (13% with Pearl's help at Destination, 12% at Landmark; less with her favour, §5.8; floor 5%). No regulars, requests, friendship, reputation or story moments while she minds; never story pieces, Larkspur, request-held pieces, Swapline listings or a piece of a complete set on show. Story scenes that take her away shut the booth those hours. News: a toast ("Dot sold 2, +$87"), and the "While you were out" ledger (`dot_ledger.gd`) on a tap, at lock-up, and by itself when someone walked out, with "Lower to $X" per balked piece and her mark-down plan (a walk-out's piece to the best offer she heard; a stale piece −10%; after 14 days she'll go below cost).
- **Fresh and stale stock** (`scenes/booth/stock_age.gd`). NEW = shelved today or yesterday: appeal +30 × their share of what's out (cap +8), picked more often, and 3+ new arrivals add browsers. STALE = 7+ days on the shelf: picked less, appeal −24 × the stale share, and fewer people stop. A piece rested 3+ days off the shelf comes back new; moving it along the shelf is no refresh. A 10%+ mark-down on a stale tag buys it another week. Returning browsers remark on what's new or still there. Shown as a NEW ribbon, a faded dusty look with cobwebs, appeal card rows, and "Rest N stale" / "Fill N gaps" buttons.
- **Weekly market trends** (`scenes/hub/market_trends.gd`, `data/trends.json`). From week 2, each Monday the Gazette names one category UP (+25–40%) and one DOWN (−15–25%) with an in-world reason; never the same hot or cold category two weeks running; story weeks can force a trend. Buyers pay the full move (booth, Dot, Swapline, collectors); dealers who read the paper (June, Marisol, savvy Swapline sellers, auction rivals) pass on 40%; Ike's stickers never move; booth browsers pick hot pieces ×1.3, cold ×0.85. Larkspur and story pieces never follow trends; true value (`ItemDB.market_value`) is untouched. From Thursday a rumour names next week's hot category (Gus on odd weeks, Benny on even; always right). The Monday card offers "Re-tag for this week (N)". The notebook's Market tab shows this week, past weeks and your stock in the news.
- **Stacks** (`stacks.gd`, `data/stacks.json`, drawn by `stack_art.gd`). Pieces that stack in real life share one display spot: plates and saucers (6), bowls, tea bowls and buckets inside each other (4), quilts, hats, books, blocks, a cup on its saucer (one; cups with handles never stack), and the sets made for it (nesting tables, hatboxes, mixing bowls, thimbles, the train). Drop a piece on a matching display to stack it; drag the top piece off to unstack. Shoppers see one display. A tap opens the stack's sheet (`stack_sheet.gd`), where the player picks how it sells: **one at a time** (from the top, each at its own tag; how every stack starts) or **as a set only** (all or nothing at one tag, dragged as one). A set-only stack is worth its pieces × the set's multiplier when complete, a part-set premium when not, and nothing extra for several of the same piece; it counts as one purchase. Set offers never break up a set-only stack, and Dot may sell a whole set only when it's stacked that way. "Put out new stock" stacks spares once there is no room of their own. The state is `GameState.flags["stacks"]`; anything that takes a piece off a shelf goes through `GameState.stacks().remove(uid)`.
- **Collector calls, Swapline selling, part-set and whole-set offers** follow the "sell" trend.

### 5.5 The Larkspur hunt (`autoload/larkspur.gd` "LK", `lark_chains.gd` "LC", `vivian_hunt.gd` "VH")
- **Five one-of-one pieces**: the sugar bowl (Rosalind's hatbox, ch1), the Reyes creamer (Reyes family sale, week 5), the cake stand (June's, week 6, a race with Vivian), the teapot (Swapline, week 7: one real, one reproduction), and the vase (Unit 31C at the finale auction, week 12; "the keystone").
- **One genuine copy in the world.** A registry tracks each piece's state (unknown / rumoured / located / yours / elsewhere) and holder. Random loot never rolls a real piece: it becomes a "later copy" with a tell (printed mark, heavy body, bright purple, a gift-shop sticker), easier to catch on appraisal. A genuine piece is only accepted from its registered holder. Your stock reads "Mine" only when the story or an appraisal vouches for it; otherwise "real?".
- **Pieces never vanish; they move.** Sell or miss a piece and its holder gets a recovery price and a next holder on a seeded schedule (a regular keeps it 10–16 days then sells to Vivian; an unnamed sale goes to June; the Reyes family → cousin Lucía → Vivian; Swapline buyer → someone from the city → Hartwell's or Vivian; the Panama-hat dealer → Hartwell's). Vivian is the catch-all. Each move raises the price (never cheaper; at least 1.2× what you sold it for, capped per piece), so selling high and buying back always loses. The morning news and the notebook ("Where each piece is": holder, next hop, a rough clock, ways back) keep the chase visible. Every piece elsewhere always has a way back.
- **Vivian hunts on her own clock.** When a piece lands with someone else she reaches it in a seeded number of days (beats the holder's own move ~30% of the time). "Vivian was seen asking about it" comes the morning after; the notebook shows her countdown. Her price climbs 5% a week held; after she spends on a piece her others dip ×0.8 for 10 days ("a quiet month").
- **Ways back from Vivian** at her table at Pellerin's (once a week, opt-in): buy back; **trade** Agnes Thorne's sketchbook (a keepsake side hunt: Dot → June → the Bellweather estate sale or Marisol); the **dealer's wager** (out-appraise her on Gus's unlisted lot, staking 40% of her price in cash or stock; a win buys it at what she paid + 10%); **proof** (show her the gift-shop creamer in her window is a copy: quietly free, in public at cost and she cools); **partners** (after the w9 truce she lends a piece for the case). Cashless ways work once per piece and never for a piece you sold yourself. Getting there first is always cheapest.
- **The quest never fails.** A careless player who loses every piece can still finish the set (around day 130, in Continue mode).
- The authored races (the cake stand, Unit 31C) keep their scripts.

### 5.6 Mall Standing (`autoload/mall_standing.gd` "MS")
- The mall's shared name, separate from your reputation: **Sleepy → Talked about (30) → Destination (118, with 3+ Larkspur pieces held and an exhibition) → Landmark (208, the whole set shown)**. A tier once reached is kept; tiers rise only at night.
- Points: each Larkspur piece 18 while held, 9 once let go (from the first day it was yours; selling and buying back earns nothing); trading lifetime highs (reputation steps, sales steps, requests filled, complete sets sold whole); exhibitions (Window Walk, Founders' Day); partners (Vivian's stall, the Society, the festivals).
- Effects, all modest: more browsers (×1.04/1.08/1.12 weekdays, ×1.08/1.15/1.22 weekends), Benny's Swapline following grows, Ike sends walk-ins over, Dot hires Pearl (her cut drops), new dealers fill the river-side aisle (booths 12–20 of the Nest's 42; booth nineteen is held for Vivian). Each tier has a morning scene (`rw10_standing.vn`), a card, and at Destination the Gazette's feature. Small daily toasts say when the name grows or slips and what the next tier needs.

### 5.7 Town days, endings and Continue (`scenes/hub/founders_day.gd`, `season_end.gd`)
- **Two town days a year**: the Window Walk (Sunday of week 7, day 49; the front window, 90 min) and Founders' Day (Sunday of week 11, day 77; the glass case, 3 h, ×1.5 browsers, Dot minds your booth). The Larkspur pieces you hold go in the case; a showcase takes up to 3 more pieces, scored higher for a story (Agnes & the pottery, town history, a regular's story, a star lot). Shown pieces draw visitor offers (Sell / Keep). Both repeat every 84 days in Continue mode.
- With all five in hand and never shown together, Dot offers to open the case on a weekend morning.
- **The ending** (`ending.vn`): the pieces' variant, then the mall by its tier ("Quiet's not closed, kiddo"), each friend's line by tier and their own rise, regulars who became friends, Vivian's lines (booth nineteen if she has it), the coda. The end card offers **Continue** (the free-play year, §5.11) or **Start over**. Finishing the set after week 12 plays a short late epilogue and "The Set is Whole".

### 5.8 Friendship (`autoload/friendship.gd` "FR", `data/people.json`)
- Friendship only, no romance, and nothing decays. Tiers: Acquaintance, Friendly, Friend, Close friend, Kindred spirit (points = story rel × 20 + warmth). While story rel is below 0 the friend is in the rival band ("Rival" for Vivian, "On the outs" otherwise); only the story mends it. Vivian starts at −2; the w9 truce (or her hunt's trade / proof / wager) brings her round.
- **Chats**: a cameo appears where a friend really is today; a tap gives one line (a pending tier-up line, a hint about what they like, or small talk). The first two chats a week give full warmth. Hints fill the notebook's People pages (About, Likes, Things they've mentioned, Lately, Where to find them, Story).
- **Where people are**: weekly schedules (morning and afternoon spots) on the map's who's-around slip and week card. **Day visits** ("Sit with Ike a while · 1 h") where they have time play a scene for their tier and give a small perk for the day. **One evening visit** a night, offered by the evening ledger between 4 and 6 PM (it costs the after-work rush).
- **Gifts ("Set it aside")**: hold a piece back from sale for a friend from the price sheet; hand it over at the next chat or visit. Reactions: loved / liked / neutral / kind, by what you've learned they like; a dear piece they love counts most; a story-matched piece is special; trinkets and copies count less. Only the week's first gift counts. Larkspur, regalia, story pieces and keepsakes can't be given.
- **Provenance chapters** (`autoload/chapters.gd`, `data/chapters.json`): each friend has an object-led story of 3–4 chapters, opened by finding or mending an object from their past; never on a story or town day.
  Dot "Paid in Full" (A Hen at the Till, Six Prices, Paid in Full); Benny "She Sings Now" (A Tag Inside the Set, Forty-One Radios, Fix It Yourself); Ike "Four Minutes Fast" (Christmas, for Forty; The Coat with Anchor Buttons; A Box at the Back Door; Four Minutes Fast); June "Never Once for Sale" (A Jumper with an A on It, Fourteen Tannery Row, Terms); Marisol "Seven Buttons" (A Button Short, The Key in the Vestry, Ferry Street); Gus "One Night Only" (Unit Nine, Row F; Rope Line Blues; One Night Only); Vivian "Sorrel" (The Second Shelf, Lights Out, Glow).
- **Friends send you buyers** (`autoload/friendship.gd`, bottom section). Each Close friend adds +1% browsers to the booth and each Kindred spirit +3% (+8% at most); a rival sends nobody, and now and then a walk-in says who sent them (people.json `sends`). About once a week at most, a friend also sends a buyer for one genuine piece you hold (worth $40+, free to sell, never Larkspur, a keepsake, a gift or a copy): the hub's morning card "A buyer from a friend" offers 1.15–1.25× street (Close) or 1.25–1.4× (Kindred); Sell it or Keep it. Each night's chance is 12% per Close friend and 30% per Kindred spirit (60% at most). The People page lists it under the favour. Depth pays a little more than breadth, never more than good trading.
- **Favours** (`autoload/favours.gd`, `data/favours.json`): three levels per friend at Friend / Close / Kindred (Gus Friendly / Close / Kindred, Vivian Friendly / Friend / Close), each offered once in a short scene. Dot: a friend's rate off her cut. Benny: cross-lists 1–3 shelf pieces on his Swapline page. Ike: donation calls (a good piece on Wednesday mornings, Saturdays too at Kindred). June: "The finder". Marisol: "Preview day". Gus: "A word before the sale". Vivian: "A second opinion". (Details per level in `data/favours.json`.) A slipped friendship pauses levels above it.

### 5.9 Regulars and Vivian's stall (`autoload/regulars.gd`, `scenes/hub/vivian_booth.gd`)
- The ten regulars can become light friends (no warmth or tiers): stage 1 "On first-name terms" (4 purchases, 1 request filled), stage 2 "Friendly" (a personal request for one particular piece, 12 days to find it), stage 3 "Friend" (the payoff scene). Each then gives one small perk: WORD (Mabel, Theo, Lou, Birdie: +3% browsers on their days), BRINGS (Walt, Hank, Celeste: a genuine estate piece every 14 days at 85% of street), or STANDING ORDER (Kenji, Priya, Dez: buy one fitting stockroom piece a week). A regular's story piece is never sold to them by another door first.
- **Vivian takes booth nineteen** ("Thorne at the Nest") once the Nest is a Destination, she's past the truce and not a rival, and her chapter 3 "Glow" is a week old (Friend or Close by how you answered). +10 Mall Standing once; she then shares in the mall's rise and her ending changes. A rival never takes the stall.

### 5.10 Late-game places
- **The Historical Society** (`autoload/society.gd`, venue `venue_society`; host Hazel). Opens the morning after the first Window Walk once the Nest is Talked about. Tue/Thu/Sat 10 AM–3 PM. Research a piece (2 h; genuine pieces get documented, +30% worth up to $400, and draw buyers; copies are found out); lend or give to the case (points for the Nest's name, a little reputation, browsers while a new piece is in); read the archive file by file (story-gated: the works, the painting room's wage book after the truce, Rosalind's folder, the Nest in 1952, the painting room in 1927), each sitting adding one Larkspur lead; support the Society (plaque $2,500, glass negatives $3,000, membership $300 a year). No Larkspur piece is ever researched, lent or given.
- **Hartwell's** (`autoload/hartwells.gd`, venue `venue_hartwells`; Pip). The city saleroom, open from the morning after Vivian's truce (day 59+) once the Nest is Talked about. Sales every Thursday from day 67. Six lots a sale (a Larkspur lot first when a chain brings one, two star lots worth $1,800–3,200, three fine town pieces, one complete set, then your consignments); viewing gives your own read; a 20% buyer's premium. Consign up to three pieces worth $150+ (15% commission, reserve up to the low estimate; copies are found out and pay a fee). A Larkspur lot is always winnable at no more than the chain's price; if you don't win, it goes to Vivian (never lost). Star lots on your shelves draw browsers and collector calls.
- **The riverbank dig** (`autoload/riverbank.gd`, venue `venue_riverbank`). Opens from day 60 after the truce and the Society. The river is low, rising (water after noon) or high (closed); never an exact minute. A small deduction dig on four 6×3 stretches: glints, stains and silt hint at what's under; probe, trowel (may chip) or brush. One sitting a stretch a day; stretches thin as you take from them and the floods put some back. Finds: the works' seconds, flood finds and two masterworks (the works urn, Agnes Thorne's charger: the optional "lost" sixth piece, only for a thorough player, never required).
- **Masterworks**: three workshop stages over several days (wash; rebuild slow / quick / the city conservator; finish honest or invisible). Honest mends can be documented by Hazel and sell at full worth in the saleroom; invisible ones look new to booth buyers but the saleroom marks them down.

### 5.11 Festivals and the free-play year (`scenes/hub/festivals.gd`, `year_end.gd`)
- Three festivals a year on Saturdays (never a rent night), every 84 days: **Porch Sale Saturday** (day 20; five porch tables, one a "TOO GOOD?" gamble; never lets you spend tomorrow's rent), the **Harvest Social** (day 62; give one piece as the raffle's top prize: its real worth sets the points and next week's browsers), and **Candle Boats** (day 69; up to two pieces; river and pottery finds score more; Hazel writes up the first piece). Each is a town day with a flyer the day before; worth going to, never dominant.
- **Continue (the free-play year)**: rent flat at $600; chains, Vivian, trends, venues, friends, regulars, Hartwell's, the Society and the riverbank all keep cycling every 84 days. **Dot's list** of mall improvements to fund: year 2 new glass $3,500, the sign re-gilded $5,000, a tea corner with Rhoda's pies $8,000; year 3 the upstairs gallery $9,000, brass lamps $4,500, Larkspur painted on the river wall $7,000; yearly an advert $3,000, a county-fair stall $6,000, the roof fund $5,000. Each adds browsers and name; funding always keeps the next rent back. The Nest's name past Landmark adds up to +8% browsers. Each year ends with breakfast at Rhoda's and the year's ledger. Perk points keep coming ($25,000 of sales a point, up to 8).

### 5.12 Economy targets
Tuning players live in `tests/lib/econ_sim.gd`; the main checks are `tests/integration_weeks_test.gd`, `tests/rw6_loop_guardrails_test.gd`, `tests/rw22_econ_test.gd` and `tests/rw22_rent_survival_test.gd`.
- The loot tables weigh rarities per item, so when the catalogue grows, retune `ItemDB.PROFILES` to keep each rarity's share of a source's finds. The starter stock is a fixed list and the thrift floors are the same in every game: check a novice still makes the first three rents.
- Typical flips: thrift buy $2–40 sells $10–300; antique store buy $40–600 sells $80–1,500; auction unit $50–1,200 holds 6–14 items. Completed set = sum × 1.6–2.5.
- Season worth at week 12: the average player ~$21k; the planner with the guide eye ~$30k; the expert ~$43k (~2× average); the careless-but-trying player ~$2–5k. Rent pressure falls on players who don't read the map or Dot's card.
- No single routine dominates: mixed plans stay within 25% of the planner per active hour; the old loop (thrift every morning, shifts till closing) earns about a third as much per hour; one shift + a second buying trip gains ~45% with Dot minding.
- Rent survival with warnings heeded: average and careless players survive every seed; only the naive routine closes (week 4, always with Dot's warning the morning before).
- Engaging with every system (friends, festivals, the Society) is a few percent over plain trading; devotion to a few friends pays a little more: friends' word adds ~+6% for the devoted player and ~+4% for the engaged one (±1.2; 32 seeds, 22 Dec, `tests/devotion_pays_test.gd`; the same before the beautiful booth within the noise), never dominant (at most +18% over plain).
- Free play: bank ~$15–19k at day 84 and ~$22–28k at day 168 after $16,500 of Dot's list.
- Late-game sinks are priced for a ~$20–30k bank for a good human, ~$40k+ for the expert, with the careless player's ~$3k never enough for the big ones.

### 5.13 Mending (`scenes/workshop/ws_fix.gd` "Fix", `ws_repair.gd`, `ws_choice.gd`, `fixes/`)
Repair opens a card with two ways to mend the piece (and the restorer, when it's worth it). The beaded pieces have one way, re-stringing.

| Material | Quick fix (always yours) | Better fix (bought once) |
|---|---|---|
| Paper, canvas | Paper tape | Tissue & paste, $60 |
| Fabric | Iron-on patch | Needle & thread, $70 |
| Wood | Wax stick | Fill & sand, $80 |
| Ceramic, glass | Household glue | Epoxy & touch-in, $45 |
| Metal, painted metal | Treated cloth | Slow polish, $110 |

- **Quick:** 10 min of work and 30 min on the bench, can't be botched, never past condition 72 (Good). It counts as neither fine work nor a botch in friends' stories.
- **Better:** 20 min of work and the piece's full bench time (sewing none), can be botched. How far it reaches depends on the repair kit: 84, 87, 90, then 94 with the finishing pass; Steady Hands adds 3.
- **Repair kit:** $110, $240, $440; each level steadies the hand (`BETTER_EASE`). Level 2 adds one do-over a job, level 3 the finishing pass (follow the gleam along the mend; it can only help).
- A quick fix can be redone later as a better one. The same fix can't be repeated on a piece to creep upward, unless it was botched or the kit has improved since (`inst.fix_log`).
- A save from before 23 Dec that owned any repair kit owns all five better fixes.
- **Teaching:** Dot explains the two ways once, before the first card (`ws_fix_intro`). Every job has a how-to card on first use (`HOWTO` in `workshop.gd`; "How it works" on the job's rail reopens it) and a hand that shows each gesture until the job has been finished once (`ws_learned_<fix>`). A new job needs all three: its `HOWTO` entry, a `demo()` and an entry in `WS.REPAIRS`.
- Held by `tests/repair_fix_test.gd` (rules, old saves, every job played through) and `tests/repair_econ_test.gd` (money, 24 seasons, 23 Dec: careful, average and clumsy hands make every rent, also when buying every fix as early as they can; a season earns 3–4% less than under the old repairs; each better fix earns its price back over the quick one in about two weeks, epoxy only just).

## 6. Where things live

| Area | Code and data |
|---|---|
| VN engine, UI kit, theme, title/save | `autoload/vn.gd`, `autoload/palette.gd`, `vn/`, `ui/` (see `ui/README.md`), `scenes/title/`, `data/cast.json` |
| Cast and backgrounds art | `art/characters/`, `art/backgrounds/` (generators in `_src/`, see their READMEs) |
| Items, sets, stacks, item art, notebook | `autoload/item_db.gd`, `data/items.json`, `data/sets.json`, `data/stacks.json`, `art/items/` (generators in `_src/`: `python3 build.py [ids]`; `stack/` holds the few pieces drawn differently in a stack), `scenes/notebook/` |
| Workshop | `scenes/workshop/` (where each sewn piece splits: `ws_seams.gd`; a new textile item needs a seam there; how mending works: §5.13) |
| Venues | `scenes/venues/` (thrift, antique_store, estate, online, auction, society, hartwells, riverbank) |
| Booth, customers, haggling, Swapline selling, Dot minding | `scenes/booth/`, `data/customers.json`, `art/customers/` |
| Hub, day loop, story, perks, office, game state | `autoload/game_state.gd`, `scenes/hub/`, `scenes/office/`, `data/story/`, `data/perks.json`, `data/decor.json` |
| Rework systems (static helpers) | `autoload/larkspur.gd`, `lark_chains.gd`, `vivian_hunt.gd`, `mall_standing.gd`, `friendship.gd`, `gifts.gd`, `chapters.gd`, `favours.gd`, `regulars.gd`, `society.gd`, `hartwells.gd`, `riverbank.gd` |
| Tests and shots | `tests/*.gd`, `tests/shots/*.gd`, `tests/lib/` |
| Android build | `.github/workflows/android.yml`, `export_presets.cfg`, `tools/android/` |
