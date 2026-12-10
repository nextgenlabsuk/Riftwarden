# Known Issues

Track anything incomplete, broken or deliberately deferred. Remove entries when fixed.

| ID | Area | Issue | Stage to address |
|---|---|---|---|
| KI-001 | Tooling | GUT could not be downloaded from the build environment, so the project uses its own small test runner (`tests/framework/`). Switching to GUT later is optional. | — |
| KI-002 | Rendering | Automated screenshots use the Compatibility (OpenGL) renderer. The Mobile renderer is only verified when the project runs on a real device or desktop GPU. | 9 |
| KI-003 | Platform | iOS export needs macOS with Xcode; not available yet. | 10 |
