---
name: aseprite-assets
description: >
  Make, retouch, preview and export this project's pixel-art assets with Aseprite in batch
  mode: props, NPCs and critters (assets/props), combat characters (assets/sprites), the
  tileset and icons. Use when creating or changing a .aseprite file, writing or re-running a
  Lua generator in tools/aseprite/gen, re-exporting strips, wiring a new prop through
  AsepriteSheet, or changing an animation's frame timing. Not for shaders or for objects drawn
  only in GDScript.
---

# Aseprite assets (Fusion Project)

Every bitmap in the game comes from a `.aseprite` file committed next to its exports. Claude
draws with Lua scripts run by Aseprite in batch mode, checks the result by eye on an enlarged
preview, then exports through the project's own pipeline. The user may also retouch the same
files by hand in the Aseprite app.

```sh
ASEPRITE=/Applications/Aseprite.app/Contents/MacOS/aseprite   # 1.3.18, not on PATH
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
```

## Where things live

| Kind | Source | Exports and wiring |
|---|---|---|
| Props, NPCs, critters | `assets/props/<folder>/<folder>.aseprite` | `<tag>.png`, `<tag>_glow.png`, `durations.json`, `markers.json`, read at runtime by `AsepriteSheet` (`world/props/aseprite_sheet.gd`) |
| Combat characters | `assets/sprites/<name>/<name>.aseprite` | `<tag>.png` + `durations.json`, listed in `sprite.json`, built into `sprite_frames.tres` by `tools/build_sprite_frames.gd` |
| Map tiles | `assets/tilesets/valbrune_tiles.aseprite` + `.json` | `tools/aseprite/export_tileset.lua`, then `tools/build_tileset.gd` rebuilds `valbrune_tiles.tres` |
| Generators | `tools/aseprite/gen/<folder>.lua` | Recreate their `.aseprite` file from scratch |

`tools/export_aseprite.sh <file>...` runs the right exporter for each file, re-imports, and
rebuilds the `.tres` files. Never edit exported PNGs, `durations.json`, `markers.json`,
`sprite_frames.tres` or `valbrune_tiles.tres` by hand: the next export overwrites them.

## Before touching a file: new, retouch or regenerate?

- **New asset**: write a generator (workflow below).
- **Change an existing asset**: retouch the `.aseprite` itself with a one-off Lua script kept in
  the scratchpad, not in the repo (Pattern 3). Then re-export.
- **Re-run a generator** only when that is what you mean to do: it **overwrites every hand
  retouch** in its file. Run `git log --oneline -- <file.aseprite> <gen.lua>`: if the
  `.aseprite` changed in a commit after the generator's last change, it holds retouches, so
  ask the user before regenerating. Exception: `maison_models.lua` rebuilds the derived house
  models from the 3 hand-drawn ones on purpose (see the README).

## Workflow for a new prop

1. **Plan it**: pixel size, layers, tags, frame count and durations, what glows, which markers
   the scene needs. Match the scale: the screen is 640×360, ground tiles are 32 px, villagers
   are about 30 px tall in a 48×48 frame.
2. **Write `tools/aseprite/gen/<folder>.lua`** following Pattern 1. Start it with a comment in
   French: what it draws, frame size, layers, tags, and the two commands to run.
3. **Generate into the scratchpad first**, then preview at ×10 and look at it with Read:

   ```sh
   $ASEPRITE -b --script-param out=<scratch>/x.aseprite --script tools/aseprite/gen/<folder>.lua
   $ASEPRITE -b <scratch>/x.aseprite --scale 10 --sheet <scratch>/preview.png --sheet-type horizontal > /dev/null
   ```

   The sheet shows every frame of every tag, visible layers merged (`glow` included, hidden
   `#markers` left out). Judge it honestly: silhouette readable at 1×, light from the top left,
   no stray pixels, feet on the same line in every frame, motion that reads. Iterate until it
   holds up.
4. **Generate for real** (omit `out` so the generator writes its default path), then export:
   `tools/export_aseprite.sh assets/props/<folder>/<folder>.aseprite`. To check an export
   without touching the project or Godot, add `OUT_DIR=<scratch>/export`.
5. **Wire it in GDScript** through `AsepriteSheet` (Pattern 2). Scenes know only the folder
   and tag names. Positions come from `markers`, never from hard-coded pixels.
6. **Record it**:
   - `ASSETS_TODO.md`: one row per tag with file and tag, size, frame count, durations,
     description with layers and generator, and a self-assessment (**ok** or **à retoucher**,
     plus why).
   - `assets/CREDITS.md`: the existing row already covers `assets/props/*/*.aseprite`. Add a
     row only for a new kind of asset or for anything not made for the project (with its
     licence).
7. **Check**: `python3 .claude/skills/godot-nodes-scenes/scripts/check_godot_project.py . --json`,
   then the GUT tests (see `CLAUDE.md`). Look at the asset in the running game when its
   placement, glow or timing matters.

## Project conventions

- **Tags** become file names and animation names: English, lower snake_case (`take_hit`,
  `blow_candle`, `fire_strong`). Never rename a tag the code or `sprite.json` already uses.
- **Layers** have short French names (`corps`, `contour`, `lame`, `pierre`). Two names are
  special:
  - `glow`: what shines (flames, lit windows, hot metal). Exported alone as `<tag>_glow.png`
    and drawn by the game with a modulate above 1 so it blooms. Leave it out of the base
    layers.
  - Any layer starting with `#` is never exported. `#markers` holds solid blobs of pure colour
    on the **first frame of each tag**, exported as rectangles to `markers.json`.

    | Colour | Key | Meaning |
    |---|---|---|
    | `#0000ff` | `window` | window that lights up |
    | `#ff0000` | `chimney` | top of the flue, where smoke starts |
    | `#00ff00` | `foot` | point that sits on the map |
    | `#ffff00` | `door` | door or opening, where the action happens (furnace mouth, anvil top) |
    | `#00ffff` | `base` | footprint that blocks movement |
- **Feet**: keep the foot at the same spot in every frame, 3 to 5 px above the bottom of the
  frame. Collisions, light and smoke are placed relative to it.
- **Facing**: draw characters and NPCs facing right; the game mirrors them. A third-party sheet
  that faces left sets `"faces_left": true` in `sprite.json`.
- **Style**: light from the top left, shadow at the bottom right, a dark outline colour instead
  of pure black, shadows shifted toward cool hues and highlights toward warm. A 4×4 Bayer
  matrix gives the dithering used for fades and dissolves (see `fumee.lua`). Things the game
  tints at runtime, such as smoke, are drawn in very light greys.
- **Timing** is the per-frame duration set in Aseprite; the game uses it everywhere. For combat
  characters, the QTE is timed on `impact_frame` (0-based) in `sprite.json`: a longer wind-up
  frame makes an attack easier to read. Change durations in the `.aseprite` file, never in the
  JSON. `"speed"` in `sprite.json` scales a whole animation; `"fps"` only applies to animations
  without a `durations.json` entry.

## Patterns

### 1. Generator skeleton

```lua
-- <Ce que c'est> → assets/props/<folder>/<folder>.aseprite
--
-- <Taille, vue, ce que montre chaque tag, calques, ce qui brille.>
--
--   aseprite -b --script tools/aseprite/gen/<folder>.lua
--   tools/export_aseprite.sh assets/props/<folder>/<folder>.aseprite

local OUT = app.params.out or "assets/props/<folder>/<folder>.aseprite"
local W, H = 24, 24
local C = { out = Color(0x1c, 0x13, 0x0e), base = Color(0x7a, 0x63, 0x46) }

local spr = Sprite(W, H, ColorMode.RGB)
local body = spr.layers[1]
body.name = "corps"
local glow = spr:newLayer()
glow.name = "glow"

local FRAMES = 4
for f = 1, FRAMES do
  if f > 1 then spr:newEmptyFrame() end
  local img, lit = Image(W, H, ColorMode.RGB), Image(W, H, ColorMode.RGB)
  -- ... img:drawPixel(x, y, C.base) ...
  spr:newCel(body, f, img, Point(0, 0))
  spr:newCel(glow, f, lit, Point(0, 0))
  spr.frames[f].duration = 0.12          -- seconds here, milliseconds in durations.json
end
-- Tags only once every frame exists (see Gotchas).
local tag = spr:newTag(1, FRAMES)
tag.name = "idle"
spr:saveAs(OUT)
print(OUT .. " : " .. FRAMES .. " images")
```

Several tags go one after another on the same timeline, each `newTag(from, to)` created at the
end. Draw with helpers (disc, segment, limb on a skeleton: see `forgeron.lua`) or, for a small
hand-placed drawing, with rows of characters mapped to a palette. Put a `#markers` layer in the
generator when the scene needs anchors, so a regeneration rewrites them.

### 2. Reading a prop in GDScript

```gdscript
const FOLDER := "epee_chaude"
const TAG := "hot"

func _ready() -> void:
	_texture = AsepriteSheet.strip(FOLDER, TAG)            # base strip
	_glow = AsepriteSheet.strip(FOLDER, TAG, true)         # glow strip, or null
	_size = AsepriteSheet.frame_size(FOLDER, TAG)
	var foot: Rect2 = AsepriteSheet.markers(FOLDER, TAG).get("foot", [Rect2()])[0]

func _process(delta: float) -> void:
	_time += delta
	var frame := AsepriteSheet.frame_at(FOLDER, TAG, _time)   # follows Aseprite durations
```

Draw the glow strip over the base with `Color(k, k, k)` where `k > 1`. For an
`AnimatedSprite2D`, `AsepriteSheet.sprite_frames(FOLDER, tags, looping)` builds the
`SpriteFrames` with the right durations. `AsepriteSheet.length()` gives a tag's total duration.
Full examples: `world/props/hot_sword.gd` (single strip and glow), `world/blacksmith.gd`
(several tags).

### 3. Retouching an existing file in place

Write the script in the scratchpad and run it on the committed file:

```lua
local spr = app.sprite                         -- the file given on the command line
local cel = spr.layers[1]:cel(1)               -- layer 1, frame 1
local img = cel.image:clone()
img:drawPixel(4 - cel.position.x, 7 - cel.position.y, Color(0x2c, 0x2b, 0x34))
cel.image = img
spr.frames[2].duration = 0.3
spr:saveAs(spr.filename)
```

```sh
$ASEPRITE -b assets/props/<folder>/<folder>.aseprite --script <scratch>/edit.lua
```

Find layers by name rather than index. A cel's image may be smaller than the frame: pixel
coordinates inside it are offset by `cel.position`. Preview before and after: a `.aseprite`
diff is binary and unreadable.

## Other cases

- **Third-party packs** delivered as PNG strips: `tools/aseprite/import_strips.lua` builds the
  `.aseprite` (one tag per strip). Add a row with the licence to `assets/CREDITS.md`.
- **Combat characters**: tags `idle`, `run`, `attack1`, `attack2`, `take_hit`, `death`
  referenced from `sprite.json`. After a timing change, re-export and run the combat tests.
- **Tileset**: layer `couleur` is what shows, hidden layer `relief` is the height in grey
  (light = high) used for the normal map. Never move the columns of row 1, since maps reference
  them. Rows 2 to 4 hold variants. Edge tiles are composed at export from the `.json` rules.
- **Material icons**: `assets/icons/materials/material_icons.aseprite`, 14×14, wired through
  `MaterialData.icon`.

## Gotchas

- **`newEmptyFrame()` stretches a tag that ends on the last frame.** Create tags after all
  frames exist. When appending frames to an existing file, reset `tag.fromFrame` and
  `tag.toFrame` of the last tag afterwards. This once turned `inn_blue` into a 14-frame strip.
- **`--split-tags --sheet "{tag}.png"` does not work** (`{tag}` comes out empty). That is why
  the project exports through `export_strips.lua`. Do not replace it with the CLI.
- **`--sheet` prints its JSON to stdout.** Redirect it to `/dev/null` when previewing.
- **A file with no tag fails the export**: one tag is one exported animation.
- **New PNGs need an import** before Godot can load them. `export_aseprite.sh` does it, except
  with `OUT_DIR`.
- **Exports are what ships**: `markers.json` and `durations.json` are loaded as JSON resources,
  so they are included in the web export. Commit them with the `.aseprite` and the PNGs.
