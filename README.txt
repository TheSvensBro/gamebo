GAMEBO — enemy test patch

This patch is based on the public main branch inspected for this task.
It contains replacement files under scripts/ and the updated HANDOFF.md.

Before copying into your own project, make a backup of any files you have edited locally.
Extract the archive into the project root and allow the paths to merge.

New test enemy:
- Spawned in the current test room near x=840.
- Patrols a short distance and has 100 HP.
- Each pistol bullet deals 20 damage; a fifth shot is homing.
- Shows a health bar, flashes when hit, and is removed at 0 HP.
- It does not attack the player and is only a temporary target for testing.

Open the project in Godot 4.8 and press F5. Pick up a pistol with F, aim with the mouse,
and fire with the left mouse button. Check that regular bullets reduce the health bar and
that each fifth bullet homes toward the enemy. Godot is not installed in the patch-building
environment, so runtime testing still needs to be done in the editor.
