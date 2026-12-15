# Known Issues

Track anything incomplete, broken or deliberately deferred. Remove entries when fixed.

| ID | Area | Issue | Stage to address |
|---|---|---|---|
| KI-001 | Tooling | GUT could not be downloaded from the build environment, so the project uses its own small test runner (`tests/framework/`). Switching to GUT later is optional. | — |
| KI-002 | Rendering | Automated screenshots use the Compatibility (OpenGL) renderer. The Mobile renderer is only verified when the project runs on a real device or desktop GPU. | 9 |
| KI-003 | Platform | iOS export needs macOS with Xcode; not available yet. | 10 |
| KI-004 | Touch | The smallest tile tap area is about 97 px on a 20:9 phone, roughly 6 mm. That is below the 9 mm comfort target. Options: slimmer side panels on phones, a collapsible info panel, or a tighter map. Measure on a real phone first. | 9 (sooner if playtests show mis-taps) |
| KI-006 | Input | Dragging a card onto a tile works through Godot drag-and-drop. Its placement logic is tested, but no automated test performs the drag gesture itself. Tap-to-select and tap-to-place are tested end to end. | 2 |
| KI-007 | Art | The Rift on the front route is seen almost edge-on from the camera, so it reads as a thin line. Fix when production Rift art arrives. | 9 |
| KI-008 | Layout | On 16:9 and 4:3 screens the battlefield is limited by width, so there is empty space under the grid. | 9 |
| KI-011 | Flow | When the Core falls or the waves are cleared, the battle stops and the left panel says so. Result screens, rewards and restart come in Stage 6. | 6 |
| KI-012 | Tests | Godot's Button ignores input pushed into a headless SubViewport, so the Begin button test emits its signal directly. Taps on cards and tiles are simulated as real input. | — |
| KI-013 | Balance | Enemy health and wave sizes are provisional. With Stage 3 behaviours and abilities the scripted player now clears all three waves without losing Core health, so the battle is too easy. Retune at the Stage 4 playtest checkpoint, once Resonance bonuses exist too. | 4 |
| KI-014 | Web | The web build uses the Compatibility renderer and a single-threaded export (so GitHub Pages needs no special headers). The download is about 40 MB, mostly the engine. It is a preview channel, not a target platform. | — |
| KI-015 | Content | The starter deck holds five Wardens (Pyra, Glacien, Volt, Thorn, Solara), so Aegis cannot be deployed in the game yet. Aegis is fully implemented and tested. Deck choice arrives with the battle loop and collection. | 6 |
| KI-016 | Art | The floating-island environment uses procedural textures and shader effects on primitive-shape props (interim art, see ART_ASSET_PLAN.md). Card portraits are drawn affinity emblems. Wardens and enemies are still checker-marked placeholders. | 9 |
| KI-017 | Combat | Solara's Radiant Restoration does not cleanse yet, because nothing disables Wardens until enemy abilities arrive. | 5 |
| KI-018 | Audio | Sound effects are synthesised tones and noise bursts made at start-up (AudioService). They prove every hook fires; recorded effects and music replace them later. Browsers only start audio after the first tap. | 9 |
| KI-019 | Combat | Inferno Wave and the other targeted abilities aim at the densest group in the Warden's range rather than at a point the player picks. Manual aiming can be added if playtests want it. | 6 |
| KI-020 | Balance | Merging makes rank 2+ Wardens common, on top of the Stage 3 abilities, so KI-013's retune now also covers rank scaling and Energy costs. | 4 |
| KI-021 | Input | Dragging a Warden onto an empty tile does nothing (there is no "move"). The toast explains that dropping must be onto a matching Warden. | — |
| KI-022 | Tests | The drag-to-merge gesture is tested through the controller's drag handler, not through raw pointer events in a headless viewport (see KI-012). | — |
