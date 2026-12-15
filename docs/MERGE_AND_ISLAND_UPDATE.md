# Merge-and-deploy upgrade and floating-island look

Requested by Luke on 15 Dec 2026, after Stage 3. It adds merge-by-rank to the core loop, and replaces the wasteland look with a floating-island diorama and a stone-and-gold interface. Branding, names and assets stay 100% original.

## Gameplay
- Cards summon rank 1 Wardens (unchanged cost and flow).
- **Merge:** two Wardens of the same type and rank become one random deck Warden of the next rank, on the target tile. You can drag one onto the other, or select one and tap the other. Valid partners glow when a Warden is selected.
- Ranks add damage and attack speed and are capped at 7. Rules: `BattleState.check_merge`, `try_merge` and `merge_partners`; `PlacementFlow.merge`.
- Waves, Begin Wave Now, the countdown, Core damage, Energy regeneration and kill rewards are unchanged.

## Visuals
- **Island:** mossy grass top with grass tufts, rocky cliff underside, floating rock chunks with crystals, and drifting light motes.
- **Path:** cobblestone with mortar, moss and bevels, a darker stone curb, and rounded bends.
- **Board:** carved gold stone plinth with a raised rim and corner finials. Each tile is marble with a gold trim.
- **Rift Core:** cyan orb in a pedestal with containment posts, a rotating ring and a health bar under the orb.
- **Rifts:** stone archways with a shader-animated violet and magenta swirl.
- **Props:** standing stones with glowing runes, and crystal spires.
- **Sky:** a shader-drawn starry twilight with nebulae.
- **Wardens:** a gold rank medallion above each one, and an affinity aura disc underneath.
- **HUD:** dark stone panels with gold borders, gold section headings, parchment buttons, gold-framed cards with parchment name plates and drawn affinity emblems.

## Tests
- `tests/unit/test_merging.gd`: merge rules, rank cap, deterministic draws, rank scaling, tap-to-merge.
- `tests/integration/test_warden_presentation.gd`: drag-to-merge, the rank badge after a merge, rejected drags, partner highlights.

Screenshots are in `docs/screenshots/merge-island/`.
