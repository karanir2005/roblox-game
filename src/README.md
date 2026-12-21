# Runner game – setup (Roblox Studio)

1. New place → **Baseplate** template. Delete the Baseplate part and the SpawnLocation (the script builds the track).
2. Create a **Script** in `ServerScriptService`, paste `src/ServerScriptService/RunnerGame.server.lua`.
3. Create a **LocalScript** in `StarterPlayer > StarterPlayerScripts`, paste `src/StarterPlayerScripts/RunnerClient.client.lua`.
4. Press Play. A/D steers, Space jumps. Red blocks and holes kill you; distance shows top-right.

Tuning values are at the top of the server script.
