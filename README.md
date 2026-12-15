# COUNTER MOBILE

An original offline 3D movement and parkour time-trial game built with Godot 4.3+.

## Gameplay

- Three selectable routes: **Foundation**, **Skyline** and **Tower**.
- Eight checkpoints per route, route timer and individual checkpoint splits.
- Respawn at the latest reached checkpoint after a fall.
- Bronze, silver and gold time medals.
- Three separate personal-best records and per-route completion counts.
- Local XP, player levels and milestone achievements.
- First-person movement with jump, sprint, camera look, subtle camera bob and animated view-hands.
- Procedural checkpoint and movement sound cues; no external audio assets required.

## Mobile controls

- Left analog touch stick: movement.
- Right side of the screen: camera look.
- JUMP: jump.
- Hold RUN: sprint.
- Pause menu: resume, restart or return to main menu.

Keyboard controls are also available while testing in the editor: WASD / arrow keys to move, Space to jump, Shift to sprint, right mouse button to look, and Escape to pause.

## Customization

- Six visual-only cosmetic themes.
- Display ratio: Auto, 16:9, 4:3, 18:9 and 20:9.
- Quality: Low, Medium and High.
- FPS cap: 30, 60, 90 or 120.
- Interface scale, camera FOV and touch sensitivity.
- Settings, cosmetics, records and progression are stored locally in \`user://countermobile.cfg\`.

## Run in Godot

1. Open the repository in Godot 4.3 or newer.
2. Import \`project.godot\`.
3. Run the project.

The \`.github/workflows/godot-validation.yml\` workflow attempts a headless import and main-scene launch on pushes and pull requests.

## Android build status

An Android export preset is included in `export_presets.cfg` for ARM64 devices in landscape orientation. This repository currently contains the Godot project source, not a verified APK. The project still needs to pass the Godot validation workflow and be tested on an actual Android device before an APK can honestly be called complete.

## Scope

COUNTER MOBILE is an original movement-course game. It focuses on exploration, parkour, cosmetics and time trials, with no weapons, combat or bomb mechanics.
