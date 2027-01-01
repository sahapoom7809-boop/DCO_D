# Krit · field scout

Last Frontier 0.77.0 prototype for Android ARM64. Start a new slot, select **กฤต • อดีตทหาร 3D** or press K, then choose **ออกเดินทาง**. Use ดู 3D to inspect. Changing the face, outfit or randomizing exits the preset. Existing saves without the optional scout77 marker use the standard character path. Versioned Android packages have separate storage. Transfer a copy of a save through the clock menu.

The feature branch starts at last-frontier-0.53.0-android and incorporates main f0c792c (0.76.0). Production is separate.

## Art

Open art/Krit.blend in Blender 4.3 or rebuild with `blender -b -t 3 -P scout/build.py` from the project root. The packed source contains the original reference atlas, procedural weave normal and occlusion/roughness/metallic maps. The build creates skinned meshes of 16548, 7886, 2268 and 680 triangles. The GLBs contain rest poses. Animation runs in Godot. Runtime replaces the original render meshes on this survivor, retains the original joints and weapon nodes, and feeds the existing step and weapon targets to the 17-bone rig. A 1D AnimationTree blends breathing tempo. Distances select cached skeletons and lower pose update frequency.

## Verification

Run `godot --headless --import`, then `godot --headless --script smoke.gd`. To capture four views from the world use `LF_IMAGE=/tmp/krit- godot --audio-driver Dummy --resolution 1120x630 --script tests/krit_view.gd` with a graphical display. The regression test covers selection, budget, finite transforms and serialization. Android hardware performance, hand/weapon alignment, close-range clipping, the seated driver, and the other 11 profiles remain to be validated or developed. This is a prototype of one player, not a replacement for NPCs or zombies.
