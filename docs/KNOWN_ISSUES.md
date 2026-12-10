# Known Issues

Track anything incomplete, broken or deliberately deferred. Remove entries when fixed.

| ID | Area | Issue | Stage to address |
|---|---|---|---|
| KI-001 | Tooling | GUT could not be downloaded from the build environment, so the project uses its own small test runner (`tests/framework/`). Switching to GUT later is optional. | — |
| KI-002 | Rendering | Automated screenshots use the Compatibility (OpenGL) renderer. The Mobile renderer is only verified when the project runs on a real device or desktop GPU. | 9 |
| KI-003 | Platform | iOS export needs macOS with Xcode; not available yet. | 10 |
| KI-004 | Touch | The smallest tile tap area is about 97 px on a 20:9 phone, roughly 6 mm. That is below the 9 mm comfort target. Options: slimmer side panels on phones, a collapsible info panel, or a tighter map. Measure on a real phone first. | 9 (sooner if playtests show mis-taps) |
| KI-005 | HUD | The left panel shows no wave counter yet, because waves do not exist until Stage 2. | 2 |
| KI-006 | Input | Dragging a card onto a tile works through Godot drag-and-drop. Its placement logic is tested, but no automated test performs the drag gesture itself. Tap-to-select and tap-to-place are tested end to end. | 2 |
| KI-007 | Art | The Rift on the front route is seen almost edge-on from the camera, so it reads as a thin line. Fix when production Rift art arrives. | 9 |
| KI-008 | Layout | On 16:9 and 4:3 screens the battlefield is limited by width, so there is empty space under the grid. | 9 |

