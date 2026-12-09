# Live development: GitHub, Rojo and Studio MCP

Use one local checkout as the source of truth. The AI edits files in this checkout;
Rojo sends those files into the open Studio project. Studio MCP is the separate
connection used to inspect the engine and run playtests.

## One-time setup

1. Install the matching Rojo CLI and Studio plugin (local setup used 7.7.1).
2. Open `Ragdoll-Crash-Lab/RagdollCrashLab.rbxlx` from this checkout.
3. Start the server from the repository root:

   ```powershell
   .\tools\Start-LiveSync.ps1 -RojoPath 'C:\path\to\rojo.exe'
   ```

4. In the Studio Rojo plugin, connect to `localhost:34872`. Review any proposed
   changes before applying them. Do not connect a different project by accident.
5. For AI engine access, open Studio Assistant > Settings > MCP Servers and
   personally enable **Enable Studio as MCP server**. Register Roblox's official
   launcher in the local AI client; reconnect/restart the client as its docs require.
   Registration alone does not prove the server is enabled or a client connected.

## Normal update loop

1. Let the Arena agent commit/push changes to the agreed GitHub branch.
2. Stop the Studio playtest before applying the update.
3. In this checkout, check `git status` and pull the agreed branch with
   `git pull --ff-only`. Do not discard local edits or silently switch branches.
4. Rojo syncs supported file changes while its server and plugin remain connected.
5. Restart Play to rebuild this game's script-generated map and test new code.
6. Use connected Studio MCP tools for engine observations and debugging when available.

GitHub is not an automatic continuous sync service. Cloud Arena cannot directly
reach the localhost MCP server on this computer without a supported connection.
Rojo does not apply every asset/property type live, and edited scripts do not
necessarily rerun in an existing play session. Keep native place exports as
checkpoints/deliverables rather than reopening them for every code edit.

Do not directly edit the same managed script in Studio and on disk concurrently.
Use source files for persistent changes; runtime playtest edits may be discarded.

## Local setup status — 9 December 2026

- GitHub checkout updated on main.
- Rojo 7.7.1 installed and local-only server started on 127.0.0.1:34872.
- Studio displayed a successful connection to project RagdollCrashLab.
- Roblox_Studio MCP launcher registered in the local Codex configuration.
- MCP handshake succeeded, but tools/list was empty while Studio's enable switch
  was off. User enablement and a fresh tool discovery are still required.

The local background Rojo process ends if stopped or the computer restarts.
Use the start script above to run it again; no automatic startup task was created.
