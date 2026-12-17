# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Fusion Project is a turn-based pixel-art RPG built in **Godot 4.8 (GDScript)**. In combat you press at the moment of impact to strengthen your attacks, or to parry or dodge enemy blows. The README (in French) is the reference for controls and for the asset and atmosphere systems. Read it before you touch sprites, props, tilesets, the ground, weather or the day cycle.

## Commands

Godot is not on PATH. Use `/Applications/Godot.app/Contents/MacOS/Godot` (the scripts let you override it with `GODOT=`).

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
$GODOT --headless --path . --import                                   # (re)import assets; needed after new PNGs/JSON
$GODOT --headless --path . -s addons/gut/gut_cmdln.gd                  # all tests (tests/unit, see .gutconfig.json)
$GODOT --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_forge.gd     # one file
$GODOT --headless --path . -s addons/gut/gut_cmdln.gd -gselect=house -gunit_test_name=blow      # filter by file / test name
$GODOT --path .                                                       # run the game
$GODOT --path . -- --autoplay                                         # scripted demo (title → map → battles)
$GODOT --path . res://combat/battle_scene.tscn -- --autobattle        # battle alone, heroes auto-play, quits at end
$GODOT --path . res://tests/visual/fx_showcase.tscn                   # replay all combat FX
tools/export_aseprite.sh [file.aseprite...]                           # .aseprite → PNG strips + rebuild .tres
$GODOT --path . -s tools/preview_ground.gd -- --map=res://world/maps/village.tscn --out=<dir>   # ground render, windowed
$GODOT --path . -s tools/bench_village.gd [--rendering-method gl_compatibility]                 # frame-time bench, windowed
```

After creating, moving or renaming scenes, resources, scripts or shaders, run `python3 .claude/skills/godot-nodes-scenes/scripts/check_godot_project.py . --json` (read-only, no Godot needed) and fix every error until it exits 0: missing or wrong-case `res://` paths, unknown uids, broken `parent=` or connection paths. A wrong-case path works on macOS but breaks in the Linux CI and the web export.

CI (`.github/workflows/pages.yml`) runs on every push to `main`: it imports the project, runs the tests, exports for the web and deploys to GitHub Pages. Its `GODOT_VERSION` must match the local Godot. No web export templates are installed locally. The web build uses `gl_compatibility` and defaults to MEDIUM quality, so check performance-sensitive changes with that renderer.

## Architecture

**Autoloads** (`project.godot`) hold all global state:
- `GameState` (party, heroes' `HeroProgress`, cards, gold, materials, current map/spawn, defeated encounters, opened chests, pending encounter).
- `SaveSystem` (JSON, `SAVE_VERSION`; a separate file for test mode).
- `SceneRouter` (scene changes with a pixel transition; `change_map(path, spawn)` / `transition_to`).
- `DayCycle` (`hour`/`day`, one day = 16 min).
- `Weather` (rain/wetness).
- `Settings` (effect `quality`, emits `quality_changed`), `Controls`, `AudioManager`, `Tutorial`, `Dialogue` (`ui/dialogue_box.gd`).

Anything time- or weather-dependent reads `DayCycle.hour`/`day` and `Weather`, so a jump in time spreads everywhere. Rendering is driven through **global shader uniforms** declared in `project.godot` (`daylight`, `light_color`, `wind_strength`, `weather_rain`, `weather_wetness`, `surface_mask`, `surface_paint`, …). These read back as null in headless tests.

**Data is resource-driven** (`data/*.gd` classes, instances as `.tres` under `data/<kind>/`):
- `CombatantData` covers heroes and enemies (`is_enemy`, evolution `stages: HeroStage`, `joins_as`).
- Also `SkillData` (hit sequences used for timing), `CardData` (stat bonuses, skill, `Passive`, timing help, rarity, rank 1–5), `ItemData`, `MaterialData` and `FusionRecipe`.
- `display_name` fields are **translation keys** (e.g. `CARD_EPEE_ACIER`) found in `i18n/translations.csv` (`keys,fr,en`; fallback `fr`). New user-facing text needs a key in that CSV.
- Runtime progression lives in `progression/`: `HeroProgress`, `CardInstance` (the player's owned card copies) and `Forge` (static rules: upgrade, fuse, craft, evolve; pays from `GameState`; returns false/null when an action is impossible).

**Combat** (`combat/battle_scene.tscn`):
- `BattleManager` orchestrates: it spawns `BattleUnit` (logic) plus `UnitView` (sprite) from `GameState.party` and `GameState.next_encounter`, then runs the turn loop.
- `TurnTimeline` sets turn order by speed. `DamageCalculator` and `EnemyAI` are pure logic.
- `TimingSession` plays a skill's hits in real time and judges presses through `TimingJudge` (PERFECT/GOOD/MISS/HIT). Its clock is summed game delta, so it follows hit-stop and slow-mo. Tests use `fake_now_ms`.
- QTE impact timing comes from the sprite's Aseprite frame durations plus `impact_frame` in `assets/sprites/<name>/sprite.json`. Change the timing in the `.aseprite` file, then re-export. Do not hand-edit the timing.

**Exploration** (`world/`):
- Every map in `world/maps/*.tscn` uses the `GameMap` script and must have `Ground` (32 px `TileMapLayer`), `Objects` (y-sorted; the player is added here) and `Spawns` (`Marker2D`; `"start"` is the default).
- The tile map stays the data source (collisions, terrains). At load time:
  - `GroundDressing` adds variants, edges and contact shadows.
  - `GroundPainter` bakes `fx/shaders/ground_paint.gdshader` once into SubViewports. This gives the organic, gridless ground, and it publishes the pixel-accurate surface mask.
  - `GroundDecor` scatters details.
- Per-terrain rules live in the `"paint"`/`"decor"`/`"puddles"` blocks of `assets/tilesets/valbrune_tiles.json`.
- Per-location look (mist, screen FX, critters, outdoor flag) lives in `Atmosphere.PRESETS` (`fx/atmosphere.gd`). `MapExit`, `MapEnemy`, `Chest`, `Npc` and `Interactable` are the gameplay nodes.

**Props from Aseprite** (`world/props/`) read exported strips through `AsepriteSheet`:
- Exports are `<tag>.png`, `<tag>_glow.png` (drawn with HDR colour > 1 so it blooms), `durations.json`, and `markers.json` (pure-colour blobs on the hidden `#markers` layer: windows, chimney, foot, door).
- Scenes only know tag names. Moving a window means moving its marker and re-exporting.
- Objects drawn in code need `draw_body(canvas)` to get a water/puddle reflection (`fx/reflection.gd`).

## Asset pipeline rules

- The committed `.aseprite` file next to its PNGs is the source of truth. **Never edit exported PNGs, `sprite_frames.tres` or `valbrune_tiles.tres` directly.** Edit the source, then run `tools/export_aseprite.sh <file>`, which re-imports and rebuilds through `tools/build_sprite_frames.gd` / `tools/build_tileset.gd`.
- Generators in `tools/aseprite/gen/*.lua` recreate their `.aseprite` file from scratch, which **overwrites hand retouches**. Only re-run a generator when you mean to; otherwise re-export.
- Tags are English lower snake_case (`take_hit`, `blow_candle`). Layers starting with `#` are never exported.
- Keep object feet at the same spot in the frame (3–5 px above the bottom). Collisions, light and smoke are placed relative to it.
- Do not move the columns in tileset row 1; maps reference them. Paths/shores must be 4-connected in cell data (diagonal-only links break once the ground is rounded).
- Project-made assets get a line in `assets/CREDITS.md`. `ASSETS_TODO.md` tracks generated assets and their self-assessed quality.

## Godot gotchas hit in this project

- `-s` SceneTree scripts: autoload names don't compile in `_init`. Work from `_initialize` + `call_deferred`. Re-saving a scene from there can silently drop script properties. Nodes added without names can collide with `@StaticBody2D@N` names and vanish when packed.
- Canvas shaders: in `fragment()`, `COLOR` already contains the texture. `SPECULAR_SHININESS` is read-only. No `return` in `fragment()`. A shader must not sample a global texture bound to its own SubViewport target (keep shared noise in `fx/shaders/noise.gdshaderinc`; shared water/puddle code lives in `fx/shaders/surface.gdshaderinc`).
- A texture loaded inside `_draw()` and not kept referenced is freed and draws as white squares. Negative rect sizes don't flip in `_draw`; use `draw_set_transform(..., Vector2(-1, 1))`.
- With `hdr_2d` on, viewport screenshots are linear. Convert them with `linear_to_srgb` (except under `gl_compatibility`).
- Tests that touch `DayCycle` must save and restore `hour`/`day` and disable its processing (see `tests/unit/test_house.gd`).

## Conventions

- Identifiers are in English. Doc comments (`##`), README, commit bodies and in-game text sources are in **French**. Match the style: every script starts with a `##` paragraph explaining its role, and tweakable values are `@export` in named inspector groups or `const`s with `##` comments.
- PR titles are in English with a conventional prefix (`feat:`, `fix:`, `chore:`…). PR bodies and commit messages may stay in French.
- The game name lives only in `project.godot` `config/name`. Renaming it moves the user-data/save folder.
