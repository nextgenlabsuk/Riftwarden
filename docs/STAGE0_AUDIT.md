# Riftwarden — Stage 0 Audit

Status: **Approved by Luke on 10 December 2026.** Project lives in the private repository `nextgenlabsuk/riftwarden`.
Date: 10 December 2026

## 1. Environment findings

| Item | Finding |
|---|---|
| Existing Riftwarden project | **None found.** The working directory is empty and no Godot project exists. |
| GitHub repositories available | None for Riftwarden at audit time. A new private repository, `nextgenlabsuk/riftwarden`, was created for it. |
| Your Windows PC ("dad") | Linked, but no folders shared yet. Godot installation on it is unverified. |
| Godot latest stable | **4.7.2-stable** (confirmed by download; 4.8 is still in beta). Recommend pinning **4.7.2**. |
| Godot in the build container | 4.7.2 Linux binary downloaded and verified: headless GDScript execution works, including typed arrays. |
| Rendering in the container | Works with the Compatibility (OpenGL 3) renderer under a virtual display. Screenshots at any resolution are possible, so aspect-ratio checks can be automated. The Mobile (Vulkan) renderer cannot be validated here. |
| Git | 2.43 available. |
| Test frameworks | GUT and gdUnit4 pages are not reachable from the container's network. Plan: vendor GUT into the repo once (from the Godot Asset Library or a copy you provide), or use the small in-house runner described in TESTING_PLAN.md. |
| Android tooling | Java is present in the container; Android SDK and export templates are not installed. Not needed until Stage 9. |
| iOS tooling | **Not available.** iOS export requires macOS with Xcode and an Apple Developer account. Your device is Windows. |

## 2. Is a new project required?

Yes. Nothing exists to preserve. Stage 0 will create a clean Godot 4.7.2 project once you approve this plan and choose where it lives.

## 3. Technical risks (ranked)

| # | Risk | Impact | Mitigation |
|---|---|---|---|
| R1 | **Art production is the critical path.** "Premium stylised realistic 3D" with six Wardens, six enemies and bosses cannot be produced by code alone. | High | Build with clearly labelled original placeholders. Decide the art sourcing route (commissioned artist, licensed base meshes modified, or your own Blender work) before Stage 3. See ART_ASSET_PLAN.md. |
| R2 | **iOS builds need a Mac.** | High (Stage 10) | Plan for a Mac (or cloud Mac CI such as GitHub macOS runners) plus a $99/yr Apple Developer account. Android first. |
| R3 | **Mobile 3D performance** with particles, lighting and up to ~60 enemies on low-end Android. | High | Mobile renderer, baked lighting, strict triangle and draw-call budgets from Stage 1, a reference low-end device, and object pooling from Stage 2. |
| R4 | **Headless false passes.** Godot can exit with code 0 despite GDScript parse errors. | Medium | Test wrapper scans output for `SCRIPT ERROR`, `Parse Error` and `ERROR:` and fails the run. |
| R5 | **UI vs battlefield space.** Left panel, right panel and bottom bar must fit 4:3 tablets through 21:9 phones without covering the grid or path. | Medium | Camera rig frames the battlefield into the *unobscured* rectangle left by the HUD, recalculated on resize. Automated screenshots at 6 aspect ratios. |
| R6 | **Touch target size.** 15 tiles on a 6" phone. | Medium | Tile hit areas sized from the projected tile, minimum 9 mm (≈ 56 px at 400 dpi). Generous hit tolerance and tap-highlight feedback. |
| R7 | **Originality.** A 5×3 grid with enemies walking a route can resemble existing games. | Medium | No merging, no random unit replacement, no dice imagery. Original route layouts (multiple Rifts converging on a Core), Resonance as the core identity, original names and art. |
| R8 | **Resonance combinatorics.** 6 affinities give 21 pair combinations; stacking bonuses can break balance. | Medium | Data-driven definitions, explicit "no bonus" default, per-stat caps, automated tests, and a balance spreadsheet. |
| R9 | **Simulation coupled to rendering** makes combat untestable. | Medium | Battle logic runs as plain GDScript objects on a fixed tick; scenes only present it. |
| R10 | **Engine upgrades mid-project.** | Low | Pin 4.7.2. Upgrade only between stages, on a branch, with the full test suite. |
| R11 | **Visual verification.** I can't watch the game on your PC. | Low | Automated screenshots from the container, plus a short manual checklist for you per stage. |

## 4. Spec questions (recommended defaults in bold)

These affect Stage 2 onwards, not Stage 1. I will proceed with the defaults unless you say otherwise.

1. **Affinities of the roster.** Pyra = Flame, Glacien = Frost, Volt = Storm, Thorn = Nature, Solara = Light. Aegis has no obvious affinity. **Default: Aegis = Light (protection), Void reserved for a later Warden.** Alternative: Aegis = Void.
2. **Duplicate Wardens.** Flame + Flame needs two Pyras. **Default: each of the 5 deck cards can be summoned repeatedly, paying its cost each time.**
3. **Do Wardens have health?** Solara heals and the Disruptor enemy disrupts. **Default: Wardens have no health; enemies (Disruptor, bosses) apply *disable* effects (stun, silence). Solara cleanses and heals the Rift Core, and buffs neighbours.** This keeps the board readable.
4. **"Wardens generate elemental energy."** **Default: this means Resonance strength, not a second currency.** One currency only: Energy.
5. **Repositioning.** **Default: drag a placed Warden to an empty tile for a small Energy cost and a short cooldown; swapping two Wardens costs the same.**
6. **Removal.** **Default: a Warden can be dismissed for a 50% Energy refund.**
7. **Tactical upgrades** (bottom bar). **Default: in-battle upgrade per Warden type, raising that type's tier for all its copies, paid in Energy.** Upgrades strengthen Resonance links involving that type.
8. **Special abilities.** **Default: each Warden has a charge meter filled by its attacks; when full, the player taps the Warden to trigger it.** Gives agency without micro-management.

## 5. What happens after approval

1. Create the repository and the Godot 4.7.2 project skeleton (Stage 0 completion).
2. Commit the five planning documents plus KNOWN_ISSUES.md.
3. Begin Stage 1 per STAGE1_IMPLEMENTATION_PLAN.md, on a `stage-1` branch.
