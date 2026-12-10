# Riftwarden — Development Roadmap

Each stage ends with: all tests passing, headless validation clean, screenshots at the six reference resolutions, docs and KNOWN_ISSUES.md updated, and a stage commit/PR to `main`. Unfinished work stays on its stage branch.

Estimates are for focused sessions with me building and you reviewing; art is not included.

| Stage | Goal | Key deliverables | Exit criteria | Estimate |
|---|---|---|---|---|
| **0** Audit & architecture | Plan approved, project created | Planning docs, Godot 4.7.2 project skeleton, display/input settings, test runner, CI | Project opens with no errors; test runner runs a sample test | 1 session after approval |
| **1** Playable battlefield | See and use the board | 3D battlefield greybox, camera rig, 5×3 grid, tile selection, placement, HUD shell, energy display | See STAGE1_IMPLEMENTATION_PLAN.md | 2–3 sessions |
| **2** Combat engine | Enemies die to Wardens | Fixed-tick simulation, routes, spawning, targeting, projectiles, damage, death, energy rewards, pooling | Enemies follow routes; correct damage; no invalid targets; 60 enemies at 60 fps desktop | 3–4 sessions |
| **3** Six Wardens | Distinct identities | Attack behaviours, status effects, abilities with charge meter, placeholder animations, VFX, SFX hooks, AudioService | Each Warden passes behaviour tests; side-by-side readability review | 4–5 sessions |
| **4** Resonance | Signature mechanic | ResonanceGraph, rules data, bonus application, link visuals, Resonance panel, placement preview | Full test list from the brief; visual check of links | 2–3 sessions |
| **5** Enemies & bosses | Pressure and variety | Six enemy types, wave definitions, Rift Titan phases | Waves escalate; boss phases trigger correctly | 3–4 sessions |
| **6** Battle loop | A complete match | Deck of 5, summon costs, tactical upgrades, victory/defeat, rewards, restart, result screens | Battle can be won, lost, restarted repeatedly without errors | 2–3 sessions |
| **7** Progression | Reasons to return | PlayerProfile, collection, levels, XP, Gold, Essence, unlocks, SaveService with migrations | Save/load round-trip tests; corrupted save recovery | 2–3 sessions |
| **8** Sanctuary & campaign | Meta structure | Sanctuary hub, mission select, regions | Campaign flow completes end-to-end | 3–4 sessions |
| **9** Polish & mobile | Feel and performance | Animation, lighting, VFX, audio, touch tuning, performance passes, Android test builds | Reference low-end device holds 30 fps; mid-range 60 fps | Ongoing |
| **10** Release prep | Ship | Android and iOS builds, lifecycle (pause/resume), store assets | Store-ready builds on real devices | Needs Mac for iOS |

## Milestone the brief cares about most

**"A genuinely enjoyable playable battle"** = end of Stage 6, with placeholders. I recommend a playtest checkpoint after Stage 4 (combat + six Wardens + resonance on one map, one wave set) before investing in enemies and meta systems, so tuning feedback shapes the rest.

## Parallel track: art

Art sourcing should start during Stages 2–3 so production Wardens can replace placeholders around Stage 9. See ART_ASSET_PLAN.md.
