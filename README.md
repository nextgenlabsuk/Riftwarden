# Riftwarden

An original 3D fantasy science-fiction tower defence and tactical strategy game for Android and iOS, built with **Godot 4.7.2** and typed GDScript.

## Play in a browser

Every push to `main` builds the game for the web and publishes it to GitHub Pages: **https://nextgenlabsuk.github.io/Riftwarden/**. Browsers use Godot's Compatibility renderer, so the web version looks simpler than the mobile build.

## Getting started

1. Install [Godot 4.7.2-stable](https://godotengine.org/download/archive/4.7.2-stable/) (standard build, not .NET).
2. Open `project.godot` in the Godot project manager.
3. Press **F5** to run.

## Running tests

```bash
GODOT=/path/to/godot tools/run_tests.sh          # whole suite
GODOT=/path/to/godot tools/run_tests.sh grid     # only files whose path contains "grid"
```

The script imports the project, runs every `tests/**/test_*.gd`, and fails if any test fails **or** Godot prints an error. CI runs the same script on every push.

## Documentation

| Document | Contents |
|---|---|
| [docs/STAGE0_AUDIT.md](docs/STAGE0_AUDIT.md) | Environment audit, risks, design defaults |
| [docs/PROJECT_ARCHITECTURE.md](docs/PROJECT_ARCHITECTURE.md) | Layers, systems, directory layout, conventions |
| [docs/GAME_SYSTEMS.md](docs/GAME_SYSTEMS.md) | Wardens, Resonance, economy, enemies |
| [docs/DEVELOPMENT_ROADMAP.md](docs/DEVELOPMENT_ROADMAP.md) | Stages 0 to 10 |
| [docs/TESTING_PLAN.md](docs/TESTING_PLAN.md) | Test strategy and resolutions |
| [docs/ART_ASSET_PLAN.md](docs/ART_ASSET_PLAN.md) | Art direction, placeholders, budgets |
| [docs/STAGE1_IMPLEMENTATION_PLAN.md](docs/STAGE1_IMPLEMENTATION_PLAN.md) | Current stage plan |
| [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md) | Known problems and deferred work |

## Controls

| Action | Touch | Mouse / keyboard |
|---|---|---|
| Choose a Warden | Tap a card | Click a card |
| Deploy | Tap a highlighted tile, or drag a card onto a tile | Same |
| Inspect a Warden | Tap it | Click it |
| Cancel selection | Tap empty ground | Esc or right-click |
| Start the next wave early | Tap "Begin wave now" | Same |
| Debug (debug builds only) | | F1 cell labels, F2 +Energy, F3 clear board, F12 screenshot |

## Screenshots

`tools/screenshot.sh` renders the battle at six reference resolutions into `build/screenshots/`. You need `xvfb-run` on Linux to use it.

## Status

Stage 2 (combat engine): enemies come through the Rifts in waves and follow the routes. Wardens target and shoot them automatically, kills grant Energy, and any enemy that gets through damages the Rift Core. Unique Warden abilities arrive in Stage 3.
