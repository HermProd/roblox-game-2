# roblox-game-2

A Roblox game made with Rojo.

## Folders

| Folder | Goes into (in Studio) | What it's for |
|---|---|---|
| `src/shared` | ReplicatedStorage > Shared | Settings and code both sides use |
| `src/server` | ServerScriptService > Server | Server scripts (`Main.server.luau` starts them) |
| `src/client` | StarterPlayer > StarterPlayerScripts > Client | Player-side scripts (`Main.client.luau` starts them) |

## Working on it

1. Put `rojo.exe` in this folder (copy it from the Roll a Rock folder). It's ignored by Git.
2. Run `.\rojo.exe serve`, then click **Connect** in the Rojo plugin in Studio.
3. Get new changes with `git pull`.
4. Publish with File > Publish to Roblox.
