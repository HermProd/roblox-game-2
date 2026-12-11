# Chair meshes (made with Blender)

`build_chairs.py` builds the smooth chair parts for the fancy chairs in Blender and saves them to
`assets/ChairMeshes.fbx` (also `.glb` and `.blend`). `preview.png` shows them put together.

| Mesh | Used by |
|---|---|
| PodShell, PodCushion | Hover Chair and Orbit Chair (an egg-shaped pod) |
| ThroneBody, ThroneTrim | Star Throne, Cosmic Throne, Royal Throne |
| HoverRing | every Galaxy/VIP chair (spins under it) |
| Wing | Cosmic Throne (flaps) |
| Halo | Cosmic Throne (spins) |
| Diamond | Royal Throne (VIP) (spins and bobs) |

## Putting them in the game (once, in Roblox Studio)
1. Open the game in Studio.
2. **File > Import 3D** (or the Avatar/Model tab's Import 3D button) and pick `assets/ChairMeshes.fbx`.
3. Click **Import**. A model called **ChairMeshes** appears in the Workspace.
4. In the Explorer, drag **ChairMeshes** into **ReplicatedStorage**.
5. Publish (File > Publish to Roblox).

The game finds the meshes by name and sizes/places them itself. Until they're imported, the chairs are
built from normal parts, so nothing breaks.

## Updating them after a fix (Studio)
If the meshes were changed (like the pod cushion fix), import them again: delete **ChairMeshes** from
**ReplicatedStorage**, then do steps 2-5 above with the new `assets/ChairMeshes.fbx`.

`ingame-throne.png` shows the Cosmic Throne the way the game puts it together (made by `render_ingame_throne.py`).

## Rebuilding them
```
pip install bpy
python -c "import sys; sys.argv=['x','--','out']; exec(open('tools/blender/build_chairs.py').read())"
```
If a mesh changes size, copy the new numbers from `out/meshes.json` into `MESHES` in `src/server/Lobby.luau`.

## Store crate pictures
`render_crates.py` renders `assets/crate-tier1.png`, `crate-tier2.png` and `crate-tier3.png` (512x512, see-through background).
To use them in the Store: in Studio open **View > Asset Manager**, click **Bulk Import**, pick the 3 PNGs,
then right-click each one > **Copy ID** and paste it into `CrateImages` in `src/shared/Config.luau`
(like `Tier1 = "rbxassetid://123456"`). Until then the Store draws the crates itself.

## HUD button pictures
`render_icons.py` renders `assets/icon-shop.png`, `icon-items.png`, `icon-stats.png` and `icon-daily.png`.
Upload them the same way as the crate pictures and paste the IDs into `IconImages` in `src/shared/Config.luau`.
