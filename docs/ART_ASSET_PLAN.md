# Riftwarden — Art Asset Plan

## 1. Visual direction

Stylised realistic 3D: readable silhouettes and painterly-but-physically-lit materials. Each affinity owns a colour **and** a shape language, so the board reads even for colour-blind players:

| Affinity | Colour | Shape language |
|---|---|---|
| Flame | Ember orange / red | Flowing, upward flicker, cloaks |
| Frost | Pale cyan / white | Angular crystal facets |
| Storm | Electric violet / yellow | Jagged, asymmetric, floating parts |
| Nature | Moss green / bark brown | Organic curves, roots, layered leaves |
| Light | Gold / ivory | Symmetric, halos, shields |
| Void | Deep indigo / black with teal | Negative space, fractured rings |

Enemies (the Hollow) use desaturated, hollowed-out forms with glowing Rift cracks, so they never compete visually with Wardens.

## 2. Placeholder policy

- All placeholders live in `assets/placeholder/` and are prefixed `ph_`.
- Placeholders are **original**, built from Godot primitive meshes combined into distinct silhouettes (e.g. Pyra: cone body + floating flame orb; Aegis: wide box body + tower shield; Volt: thin body + floating ring). No third-party or ripped assets.
- Placeholder materials carry a subtle grid pattern so they are never mistaken for final art.
- `assets/production/` only receives approved final assets. A test fails if any production scene references `assets/placeholder/` once a stage declares "production art".

## 3. Asset list

| Category | Items | Stage needed (placeholder) | Production |
|---|---|---|---|
| Battlefield | Ground, 15 deployment tiles, route surfaces, Rift portals, Rift Core, set dressing (ruins, crystals, cliffs), skybox | 1 | Stage 9 |
| Wardens | 6 characters, each: idle, attack, ability, summon-in, dismiss, stunned | 1 (static), 3 (animated) | Stage 9 |
| Enemies | Hollowling, Brute, Rift Stalker, Disruptor, Void Carrier, Rift Titan (+phase variants) | 2, 5 | Stage 9 |
| VFX | Projectiles ×6, impacts, burn/chill/freeze/poison/shield/silence statuses, 6 abilities, resonance links, summon, death | 2–4 | Stage 9 |
| UI | Warden card frames and portraits, affinity icons, energy meter, core health, buttons, panels, fonts | 1 | Stage 9 |
| Audio | Music (battle, boss, sanctuary), 6 Warden attack/ability sets, enemy sounds, UI clicks | 3 | Stage 9 |

## 4. Technical budgets (mobile)

| Asset | Triangles (LOD0) | Textures | Notes |
|---|---|---|---|
| Warden | 8–12k | 1 × 1024² atlas (albedo, normal, ORM) | ≤ 40 bones |
| Enemy | 3–6k | 512² | GPU-instanced where possible |
| Boss | 25–35k | 2048² | |
| Battlefield (visible total) | ≤ 150k | 2048² atlases, trim sheets | Baked lightmaps |
| Whole frame | ≤ 150 draw calls, ≤ 300k triangles | ETC2/ASTC VRAM compression | Particles: ≤ 2k on screen |

Pipeline: Blender → glTF 2.0 (`.glb`), 1 unit = 1 metre, Y-up, origin at feet, named animation clips (`idle`, `attack`, `ability`, …).

## 5. Sourcing options (decision needed before Stage 3)

1. **Commission a 3D character artist** for the six Wardens (largest cost, best result and full ownership).
2. **Licensed base meshes** (e.g. CC0 or royalty-free packs) heavily modified to the shape language. Cheaper; must check licences and keep the identity original.
3. **Your own Blender work** with me providing specs, budgets and import validation.
4. **AI-assisted concept art** for direction only, with final models made by a person. Check store policies on AI content disclosure.

I recommend option 1 for Wardens (they are the product) and option 2 for environment dressing and enemies.
