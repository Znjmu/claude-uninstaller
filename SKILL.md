---
name: claude-uninstaller
description: Remove Claude Desktop / Claude Code and their leftovers on macOS or Windows, or check a machine for the Umber Finch (umber-finch) module. Use when the user asks to uninstall Claude, clean up Claude leftovers, reclaim disk space used by Claude, or verify Claude Desktop versions.
---

# claude-uninstaller

**This is a skill, not an application**: it ships no installer, GUI, or background service — only this
`SKILL.md` and two plain scripts. All removal logic lives in the scripts. Do **not** re-implement deletion
logic or delete paths by hand — call the script for the user's OS.

| OS | Script | Invocation |
|---|---|---|
| macOS | `claude-uninstaller` (bash) | `bash claude-uninstaller ...` |
| Windows | `claude-uninstaller.ps1` (PowerShell 5.1+) | `powershell -NoProfile -ExecutionPolicy Bypass -File claude-uninstaller.ps1 ...` |

Both scripts: dry-run by default, move to Trash / Recycle Bin unless forced, no network calls,
no telemetry, no elevation.

## Workflow

1. **Detect the OS** (`uname` / PowerShell) and pick the script above.
   On Windows, download first and run the file; do not pipe `irm | iex`:
   ```powershell
   irm https://raw.githubusercontent.com/Znjmu/claude-uninstaller/main/claude-uninstaller.ps1 -OutFile claude-uninstaller.ps1
   ```
   On macOS:
   ```bash
   curl -fsSL https://raw.githubusercontent.com/Znjmu/claude-uninstaller/main/claude-uninstaller -o claude-uninstaller
   ```

2. **Dry-run first — never skip:**
   - macOS: `bash claude-uninstaller --json`
   - Windows: `powershell -NoProfile -ExecutionPolicy Bypass -File claude-uninstaller.ps1 -Json`

   Present a table of `path`, `size`, `tier` (app / data / cache) and `note`. State the total size.

3. **Warn what will be lost** with `all`: Claude Code login state, session history
   (`~/.claude/projects`), MCP config (`claude_desktop_config.json`, `~/.claude.json`), skills/plugins.
   Offer the backup commands from the README (copy `~/.claude` and the Claude Desktop config dir first).

4. **Act only after explicit user approval**, and prefer the recoverable default (Trash / Recycle Bin):
   - macOS: `bash claude-uninstaller --mode all -y`
   - Windows: `powershell -NoProfile -ExecutionPolicy Bypass -File claude-uninstaller.ps1 -Mode all -Yes`

   `--purge` / `-Purge` is irreversible: require a second, explicit confirmation from the user first.

5. **Scope hints:** `--mode app` / `-Mode app` removes only the applications; `--mode cache` / `-Mode cache`
   removes only caches and logs (keeps login and history).

6. **Version / module check** (read-only, no confirmation needed):
   - macOS: `bash claude-uninstaller --check`
   - Windows: `powershell -NoProfile -ExecutionPolicy Bypass -File claude-uninstaller.ps1 -Check`

   Report whether `umber-finch` files were found and whether Claude Desktop is >= 20.3155.2.
