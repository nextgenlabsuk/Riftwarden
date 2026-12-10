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
| KI-009 | Combat | Every Warden fires the same single-target projectile, using its own damage, rate, range, crit and priority. Splash, chain, slows, poison, shields and abilities come in Stage 3. | 3 |
| KI-010 | Combat | Solara and Aegis attack like damage dealers for now. Their support roles arrive in Stage 3. | 3 |
| KI-011 | Flow | When the Core falls or the waves are cleared, the battle stops and the left panel says so. Result screens, rewards and restart come in Stage 6. | 6 |
| KI-012 | Tests | Godot's Button ignores input pushed into a headless SubViewport, so the Begin button test emits its signal directly. Taps on cards and tiles are simulated as real input. | — |
| KI-013 | Balance | Enemy health and wave sizes are provisional. A naive scripted player just survives. Retune after Stage 3. | 3 |
| KI-014 | Web | The web build uses the Compatibility renderer and a single-threaded export (so GitHub Pages needs no special headers). The download is about 40 MB, mostly the engine. It is a preview channel, not a target platform. | — |

