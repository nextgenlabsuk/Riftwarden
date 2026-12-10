# Riftwarden — Testing Plan

## 1. Tools

- **Godot 4.7.2 headless** in the build container and in GitHub Actions CI.
- **In-house test runner** (`tests/framework/runner.gd` and `test_case.gd`, ~200 lines). GUT could not be downloaded from the build environment, so this small runner discovers `tests/**/test_*.gd`, runs every `test_*` method (sync or `await`-ing), supports `before_each`/`after_each`, and exits non-zero on any failure or on a test with no assertions. Moving to GUT later is possible because the assert names match.
- **`tools/run_tests.sh`** wraps Godot and **fails the run if output contains `SCRIPT ERROR`, `Parse Error` or `ERROR:`**, because headless Godot can exit 0 on script errors.
- **`tools/screenshot.sh`** renders scenes under a virtual display (Compatibility renderer) at the reference resolutions and saves PNGs for review.

## 2. Test layers

| Layer | What | Where | When |
|---|---|---|---|
| Unit | Pure simulation logic | `tests/unit/` | Every change |
| Integration | Battle scene loads, intents flow through controller, signals reach views | `tests/integration/` | Every change |
| Simulation scenarios | Seeded full battles run headless at high speed, asserting outcome and no errors | `tests/integration/scenarios/` | From Stage 2 |
| Visual | Screenshots at 6 resolutions | `tests/visual/` | Each stage end, UI changes |
| Manual | Short checklist for you on desktop and an Android phone | per-stage doc section | Each stage end |
| Performance | Stress scene: max enemies + all VFX, frame time logged | `tests/perf/` | Stage 2, 5, 9 |

## 3. Reference resolutions

| Name | Resolution | Aspect | Represents |
|---|---|---|---|
| Desktop | 1920×1080 | 16:9 | Dev / baseline |
| Phone tall | 2400×1080 | 20:9 | Most modern Android |
| Phone extra | 2556×1179 | 19.5:9 | iPhone 15/16 |
| Ultra wide | 2520×1080 | 21:9 | Sony-style phones |
| Tablet | 2048×1536 | 4:3 | iPad |
| Tablet wide | 2560×1600 | 16:10 | Android tablets |

## 4. Priority test list (per the brief)

| Area | Example tests | Stage |
|---|---|---|
| Grid | cell↔index↔world conversions; bounds; neighbours of corners/edges/centre; screen tap → cell at every resolution | 1 |
| Placement | place on empty; reject occupied; reject out of bounds; reject insufficient energy; energy deducted exactly once | 1 |
| Targeting | each priority mode; ignores dead/untargetable; retargets on death; range edge cases | 2 |
| Damage | pipeline order; armour floor; crit; status vulnerability | 2 |
| Energy | regen over N ticks; kill rewards; cap; refunds | 2 |
| Resonance | neighbour detection; every rule pair; no duplicates; updates after place/move/swap/dismiss/upgrade; bonus totals and caps; unknown pair = no link; new affinity added via data only | 4 |
| Abilities | charge gain; trigger; cooldown; cannot trigger while silenced | 3 |
| Waves | spawn timing; wave completion; boss phase thresholds | 5 |
| Win/loss | core reaches 0 → defeat once; all waves cleared → victory once; restart resets state fully | 6 |
| Save/load | round trip; version migration; corrupted file recovery; atomic write | 7 |

## 5. Definition of done (every feature)

1. Acceptance criteria written before coding.
2. Unit tests for its logic; integration test if it touches scenes.
3. `run_tests.sh` passes with zero error lines.
4. Screenshots reviewed when it is visible.
5. Known limitations written into `docs/KNOWN_ISSUES.md`.

## 6. CI

GitHub Actions on every push and PR: download Godot 4.7.2, import the project, run tests, upload screenshots as artifacts. A PR to `main` must be green.
