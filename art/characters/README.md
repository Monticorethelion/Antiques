# People

`art/characters/<id>/<mood>.svg` (the cast), `art/customers/<id>/<mood>.svg` (booth customers and walk-ins),
`scenes/venues/online/art/sellers/<persona>/` (Swapline sellers), `scenes/venues/auction/rivals/` and
`scenes/hub/art/panama_*` (rival bidders). 48 people in all.

Every picture is the whole person from the crown to mid-thigh on a 900x1400 canvas, in 3/4 view **facing the viewer's
right** (mirror it on the right half of the stage). Each mood is ONE flat drawing: body, clothes, arms and face are
designed together, and the game never lays arms or props on top.

Regenerate: `python3 art/characters/_src/people.py . [ids]` from the repo root. It also writes `data/faces.json`, the
square round each face that `PersonArt` cuts small pictures from. To look at poses without touching the game:
`python3 art/characters/_src/figures.py <outdir> [ids]`.

How a person is made
- `people.py`: who everyone is (body frame, outfit, stance, what they hold), which pose goes with which mood, and the
  writer. The two extra looks of each seller are the same design in other colours with a different stance.
- `figures.py`: the canvas, the six poses (rest, talk, fold, worry, think, special = their own prop), and the drawing
  order. Dot, Benny and Vivian are designed here.
- `wardrobe.py`: jackets, shirts, collars, aprons, patterns, things to hold.
- `rig.py`: hands and arms. An arm is a shoulder, elbow and wrist; sleeves bend at the elbow and join the shoulder.
- `cast.py`, `gen_customers.py`, `gen_walkins.py`, `sellers.py`, `gen_rivals.py`, `gen_panama.py`: the heads (hair, hats,
  glasses). Their older bodies are not used any more.

Rules that came from Monti's review
- The neck follows the head when it tilts. Collars lie on top of the sleeves (`collar_over`), never cut off by them.
- Folded arms: the top arm is one unbroken sleeve over the other, no seam.
- Hands: clear which side you see, no thumb line across the palm, no fingers cut or bent wrong.
- No hair showing through a hat; hats wrap the head at the same angle as the face.

Face construction
- `face.py` builds a proper 3/4 head: shared skull top (hats/hair line up), per-character lower face
  from `SHAPES[id]` (jaw corners, chin width, cheek fullness), eye shape/size/tilt/hooding, brow
  weight/arch/style, nose width/projection/bump, mouth width and lip fullness, age detail level.
- The 3/4 centre line runs ~60% across the face: nose ridge, philtrum, mouth centre and chin sit on it;
  the far half of the mouth is foreshortened. The nose is a closed construction (bridge line out of the
  near brow, ridge highlight, tip wedge, alar wing + nostril, side-plane shade, cast shadow).
- Expressions change lid shapes (annoyed = flat half-lid, worried = raised inner corners + sweat,
  surprised = small iris with white all round, smile = cheek-raised lower lid, laugh = closed crescents,
  thinking = gaze up/aside), brows + creases, mouth, blush/hatching, and the pose: `POSE` in face.py
  tilts/offsets the head about the neck (e.g. thinking +5 deg) and raises the shoulders (worried,
  surprised, laugh).
- Lighting: portraits are painted with a neutral warm rim light; the VN mock (`tests/shots/p2_vn_mock.gd`)
  multiplies portraits by a per-scene tint (golden / interior / night) so they sit in the scene.

Who wears what
- Signature props: Dot loupe on a chain + green cardigan; Benny teal snapback, mustard bomber, phone
  in pocket; Vivian camel coat, pearl drops, red lipstick; Gus cowboy hat, bolo tie, clipboard;
  Marisol headscarf, lanyard + badge, clipboard; Ike plaid shirt, teal apron, feather duster, reading glasses on head; June cat-eye
  glasses (upswept outer points with brass rivets), brooch, short silver coils. Ike has a full short beard that
  wraps the jaw from both sideburns.
