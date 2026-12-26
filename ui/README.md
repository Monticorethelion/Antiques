# Patina UI kit (owner: P1)

Everything here is plain GDScript with `class_name`, so you can use it from any scene without
preloading. All widgets are touch-first (targets >= 64 px, no hover-only info) and draw their own
art procedurally, so they stay crisp at any resolution.

## Theme, palette & fonts — `Palette` autoload (`autoload/palette.gd`)
The Patina `Theme` is built in code at startup and applied globally (root window **and** the engine
default theme, so Controls under CanvasLayers get it too). Plain `Button`, `Label`, `LineEdit`,
`HSlider`, `ProgressBar`, `ScrollBar`, `PanelContainer`, `RichTextLabel` already look on-brand.

```gdscript
Palette.INK, PAPER, PAPER_DARK, WOOD, WOOD_DARK, BRASS, SAGE, TEAL, ROSE, PLUM, NIGHT, MONEY, DANGER
Palette.INK_SOFT, PAPER_LIGHT, PAPER_SHADE, MANILA, BRASS_LIGHT, BRASS_DARK, WOOD_LIGHT, GLOW
Palette.font_title / font_title_bold / font_title_black / font_title_italic      # Playfair Display
Palette.font_body / font_body_medium / font_body_bold / font_body_italic         # Lora (dialogue/body)
Palette.font_ui / font_ui_semibold / font_ui_bold / font_ui_black                # Nunito (UI)
Palette.font_hand                                                                # Patrick Hand (notes, tags)
Palette.label("Text", Palette.font_title_bold, 32, Palette.INK) -> Label
Palette.money_str(1850) -> "$1,850"      Palette.weekday(day) / weekday_short(day)    Palette.time_str(minute)
Palette.category_name("clocks_tech") -> "Clocks & Tech"
Palette.cast_name("dot") -> "Dot"        Palette.cast_color("dot") -> Color   (from data/cast.json; "you" -> player name)
Palette.rent_for_week(w) / Palette.days_until_rent(day)
Palette.draw_paper(canvas_item, rect, seed, colour, {amp, shadow, alpha, rule, step})   # in your own _draw()
Palette.draw_round_rect(canvas_item, rect, radius, colour[, border, width])
Palette.draw_glow(canvas_item, centre, radius, colour)
Palette.settings_changed   # signal, emitted when the player changes settings
```

## Widgets

| Class | What | Usage |
|---|---|---|
| `PaperPanel` (MarginContainer) | deckled paper card; `look` = `"plain"`/`"card"`/`"note"`, `tape`, `pin`, `padding`, `paper_color`, `seed` | `var p := PaperPanel.new(); p.look = "card"; p.add_child(vbox)` |
| `BrassButton` (Button) | brass-rimmed enamel button with squash-on-press; `variant` = wood, teal, rose, sage, plum, money, danger, paper, night; optional `icon_name` | `var b := BrassButton.make("Buy", "teal", 220); b.icon_name = "bag"` |
| `IconButton` (Button) | round brass medallion + glyph + always-visible caption (`text`); `toggle_mode` shows a lit state | `IconButton.make("history", "Log")` |
| `PIcons` | procedural line icons: back, close, history, auto, skip, eye, eye_off, gear, check, coin, star, clock, calendar, home, bag, note, plus, minus, info, search, tag, speech, sound, play, rent, menu, sparkle | in `_draw()`: `PIcons.draw(self, "coin", centre, 24, Palette.INK)` |
| `PriceTag` (Control) | manila tag hanging on a string, handwritten price, sways; `price`, `old_price` (struck through), `text` ("SOLD"), `tag_color`, `ink`; emits `tapped` | `var t := PriceTag.make(45); add_child(t)` (string hook = top-centre of the control, 112x128) |
| `StatBar` (Control) | labelled meter 0..100 with a word from `ItemDB.condition_label` / `dirt_label` ("Good", "Grimy"; same thresholds as every badge); `invert_good` for dirt | `StatBar.make("Condition", inst.condition)` |
| `TopBar` (Control) | HUD shelf: cash (animated count + floating +/-), day/weekday/week, clock, reputation meter, rent countdown (turns red when due). Bound to `GameState.money_changed`, `time_changed`, `day_started`; polls reputation. Optional `title` and Back button (`show_back`, signal `back_pressed`). Height 88, anchors itself to the top. Chip widths are reserved from sample strings (no jitter as the clock ticks); a title takes all the free room and shrinks 30→22 px before it ellipsises. In group `"vn_hide_under"`, so it fades out under a VN overlay. | `var bar := TopBar.new(); bar.title = "Workshop"; bar.show_back = true; add_child(bar)`; call `bar.refresh()` after editing GameState fields directly |
| `Toast` | paper slip notifications stacked at the top-right under the top bar (right edges aligned); while a modal (`PModal`, group `"patina_modal"`) is open they drop to a bottom-centre stack instead so they never cover it; kinds info, good, money (coin sound), bad, story; tap to dismiss. Long text wraps (up to 3 lines, 21→17 px) and never runs off screen. A non-empty `key` replaces any live toast with that key. All toasts (also ones a scene adds to its own host via `Toast.new()`) join group `"patina_toast"` | `Toast.show_toast("Sold for $45!", "money")`, `Toast.show_toast(msg, kind, icon, secs, "ws")`, `Toast.clear_all(immediate := false)`, `Toast.clear_key("ws")` |
| `ConfirmDialog` | modal yes/no card (await) | `if await ConfirmDialog.ask("Sell it?", "Ike offers [b]$40[/b].", "Sell", "Keep"):` |
| `ItemCard` | modal item presentation: art (`ItemDB.art(id)`; if missing, a category-shaped stand-in — clock, frame, chair, ring, crate…) pops in, name, category/era/maker, rarity stars, condition & grime meters, estimate (`est_low`–`est_high` if `appraised`), provenance, paid, hanging price tag (`ask_price`), action buttons; a specialist's read (`inst.spec_read = {stamp, note}`) adds a small plum stamp by the estimate and the note in hand | `var act: String = await ItemCard.present(inst, {"actions": ["List it", "Keep"], "title": "New find!"})` → action text or "" if closed. Options: `actions`, `title`, `def` (override catalogue fields), `texture`, `show_price`, `reveal_estimate` |
| `Flourish` | scene-transition paper sweep (with motion streaks and a sweeping band of light) + brass rule + title card; for "Day N" titles yesterday's calendar page tears off and tumbles away | `await Flourish.play("Day 4", "Thursday")` or `var f := await Flourish.cover("Week 2"); Router.goto("hub"); await f.reveal()` |
| `SettingsPanel` | text speed (live preview), auto-play pace, music, SFX, and the switches: Larger story text, Less motion, Relaxed timers, Vibration | `await SettingsPanel.open()` |
| `PModal` (CanvasLayer) | base for your own modals: dimmer + centred PaperPanel `panel` + VBox `body`; pop-in/out; `closed(result)` | `extends PModal` and override `_build()`; helpers `heading()`, `ornament()`, `para()`; `close(result)`; open with `PModal.root_add(m)` |
| `FaceButton` (Button) | base for custom-drawn buttons with squash; override `_draw_face(face, rect, state)` | |
| `PatinaSettings` | static settings in `user://settings.cfg`: `text_speed`, `large_text`, `auto_delay`, `music_volume`, `sfx_volume`, `less_motion`, `relaxed_timers`, `vibration`; `save()` applies volumes to the `Music`/`SFX` audio buses (created on demand). Draw story text at `story_size(base)`: a quarter larger with "Larger story text" on. Anything that pulses, bobs or sways runs its clock through `loop_time(t)` (stands at 0 with Less motion, so a pulse rests as a steady highlight), anything the player races is multiplied by `extra_time()`, and every buzz goes through `vibrate(ms)` | `_t = PatinaSettings.loop_time(_t + delta)` |

| `PSfx` | procedural audio (no files): `PSfx.play("click"\|"blip"\|"page"\|"chime"\|"pop"\|"coin"\|"door_bell"\|"error"\|"whoosh", pitch, db)`, `PSfx.music("title")` / `PSfx.music("")`. Plays on the `SFX` / `Music` buses, so the Settings sliders apply. Already wired: every FaceButton clicks (`press_sound = ""` to mute one), VN typewriter blips (pitch per speaker), advancing turns a page, choices chime, `sfx <name>` in .vn scripts plays known names, ItemCard pops, money toasts ching, Flourish whooshes, the title plays a music-box waltz | `PSfx.play("coin")` |

Long lists: put `preload("res://ui/scroll_fade.gd").on(scroll)` on a `ScrollContainer` and it fades at its edges and scrolls
from anywhere a finger lands (`ui/touch_scroll.gd`). A bare Control in it that takes taps uses
`preload("res://ui/touch_scroll.gd").tap(box, func(): ...)`, so a swipe never picks it. Leave `Palette.SCROLL_W` free beside
the content for the bar. Test: `tools/shot.sh tests/shots/touch_scroll.gd`.

Layers: VN overlay 50, modals 70, toasts 85, flourish 95, Router fade 100.

Gallery of everything: `res://ui/gallery/gallery.tscn` (screenshot script `tests/shots/p1_ui_kit.gd`).

## VN (autoload `VN`, see DESIGN.md §2.3)
```gdscript
await VN.play("ch1_intro")               # data/story/ch1_intro.vn (optionally a label)
await VN.say("dot", "Mind the step.", "smile")
var i: int = await VN.ask("Take the deal?", ["Yes", "No"], "june")
VN.show_char("benny", "laugh", "right"); VN.hide_char("benny"); VN.set_bg("mall_interior"); VN.close()
# Multi-line inline conversations from gameplay code: wrap them so the cast/stage persists
# between lines even if you await other things in between (otherwise it auto-closes 0.6 s after a line).
VN.begin(); await VN.say(...); await some_tween.finished; var c = await VN.ask(...); await VN.finish()
VN.hook.connect(func(name, args): ...)  # from `call name args...` lines
VN.line_shown, VN.finished, VN.choice_made(index, text), VN.sfx_requested(name)
```
Script extras beyond the base format: `choice <speaker>: Prompt text` shows the prompt in the box
above the cards; option brackets `[if cond]`, `[set flag:x=1]`, `[rel id+N]`, `[money -N]`, `[jump label]`;
conditions support `flag:x`, `!flag:x`, `flag:x=1`, `flag:x>=2`, `rel:dot>=3`, `money>=100`, `rep>=20`, `day>3`;
`hide all`; `bg <id> <seconds>`; `{name}` inserts the player's name; `*text*` is italic; inline BBCode works.
**Inline mode** (no `bg` set, i.e. `VN.say()/ask()/show_char()` from gameplay code): the overlay fades
in a *stage scrim* over the live scene (`vn/vn_stage_scrim.gd`: blurred via screen-texture mips,
desaturated, night/ink gradient ~48% at the top to ~84% at the bottom, soft vignette) together with
floor pools under the busts (`vn/vn_stage_floor.gd`: a warm back-light behind each character and a
dark contact pool at the box line), tweened over 0.25 s with the box. Strength: full with portraits,
medium for a narration-only box, light for a bare choice prompt. The scene underneath is paused
visually and can't be tapped (the VN stage swallows input). Missing portraits fall back to a
soft gradient silhouette in the character's colour with a "?" badge; missing backgrounds to a soft painted interior.

Staging: the dialogue box is compact (~136 px of paper, room for three lines) with quiet icon-only
quick-menu discs (Auto / Skip / Log / Hide / Options; 42 px paper discs, 64 px tap targets, brass when
pressed, teal when toggled on) pinned on its top-right edge. Busts are shown at
0.76 scale with their bottom tucked under the box, so head-to-mid-chest (and props) stay visible.
**Slots depend on head-count**: `left/center/right/farleft/farright` only set the left-to-right
order; 1 character keeps its named slot, 2 stand at 0.28 / 0.72 of the width, 3 at 0.2 / 0.5 / 0.8
(scaled to 0.92 so silhouettes barely overlap), 4+ spread evenly and shrink a little more. When someone
enters or leaves, everyone else glides to their new slot and turns to face centre (right-half busts
are mirrored).

**Focus**: the speaker is full value at scale 1.0, drawn in front, with a soft back-glow and outer
glow in their cast colour, a thin sunlit rim on the side facing centre, and a small pop when they
start talking. Listeners step back: ~22% darker, 14% desaturated with a slight blue-grey shift (a
neutral "inactive" look that keeps skin tones true), scale 0.95, 14 px lower and nudged toward their screen edge. The ribbon
and the box's top edge take the speaker's colour.

**Stage directions** (.vn commands, also `VN.shake/hop/lean/zoom` and `VN.show_char(id, expr, pos, depth)`):
```
show vivian smile center close   # depth: close (steps toward the camera) | far | normal
shake dot [strength]             # or: shake screen 0.5   (whole stage)
hop benny [strength]             # springy hop
lean vivian [amount] [hold_s]    # lean toward centre; negative = recoil
zoom 1.12 vivian                 # camera punch-in on a face; `zoom 1` resets
```
Expression changes react by default: laugh = hop, surprised = pop + small shake, annoyed / worried =
small lean back, anything else = a tiny nod. To make a listener react mid-scene, re-`show` them with a
new expression (`show benny surprised`); their position is kept.
Auto / Skip put a teal "AUTO" / plum "SKIP" ribbon on the box's top edge while active. Hide UI shows a
"Tap to show text" pill at the bottom; any tap restores the UI.
Choices: with characters on stage the cards (520 px) dock in a column on the right, just above the
box, and the busts glide into the left half (slightly smaller, facing the cards) so no face or torso is
covered; a feathered gradient darkens only the card column. With nobody on stage the 600 px cards
stack centred with a soft radial vignette. The Log shows each line with a round face thumbnail (cropped from the per-character `head`
box `[x, y, w, h]` on the 600x900 canvas in `data/cast.json`)
(the view always rests on a row boundary; the header fade only shows while scrolling) and marks the player's choices as teal "YOU CHOSE" slips.
Scenes that draw their own characters (key art, NPC sprites) should add that node to the group
`"vn_hide_under"`: it fades out while the VN overlay is up, so nobody appears twice (the `TopBar` is
in it too, so the HUD never ghosts through the stage scrim).
**Speakers**: `Palette.cast` holds the story cast (`data/cast.json`) plus every booth customer from
`data/customers.json` (portraits `res://art/customers/<id>/`), registered at startup, so customers
can speak in `.vn` scripts and show in the Log anywhere.
`VNPortrait` can also be
used outside the VN (the title screen does): `setup(id, expr)`, `stage_scale`, `set_facing(±1)`, `base_y` (and `base_x` to let shake/lean move it).
