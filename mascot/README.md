The background mascot uses the supplied Meshy_AI_Muddy_Character_Turnaround_20261209_animate.glb (source SHA-256 in animation_manifest.json).

Rebuild with Node.js, without dependencies:

    node tools/animate-mascot.cjs /path/to/original.glb

This embeds eight authored skeletal clips and retains the supplied Walking and Running clips with horizontal hip travel removed. It also removes incorrect finger/arm weights from lower-body vertices that stretched the trousers when the arms were raised. Geometry, textures and the 52-bone rig are retained.

Playback order: Idle, Greeting, Happy, Celebrate, Super Combo, Surprise, Sad, Victory, Walking (three loops), Running (four loops). Every transition blends for 0.35 seconds, including the return to Idle. Gameplay events do not interrupt the sequence. A separate parent node preserves the original 10-second full rotation. Super Combo adds a green light pulse.

Bounds are computed by CPU skinning all 7,887 vertices at 60 Hz and sampling every cross-fade, then adding a 0.12-unit safety margin. The fixed camera-fit scale reserves a 5% board margin through the full rotation. Imported rest-pose AABBs alone are insufficient for raised arms and jumps.

Validation:

    godot --headless --path . --editor --quit
    godot --headless --path . --script tests/mascot_smoke.gd

Optional GPU pose contact sheet:

    godot --path . --script tests/mascot_preview.gd --resolution 1400x620

The Android workflow additionally exports, aligns, debug-signs and verifies the APK, then installs and launches it in an emulator. This is a debug-key-signed APK, not a production release-key build.
