# claude-uninstaller

**An Agent Skill, not an application.** This repository is a skill (`SKILL.md`) plus two plain text scripts — no installer, no GUI, no background service, no binary. Hand `SKILL.md` to any coding agent (Claude Code, WorkBuddy, Codex, …) on macOS or Windows; the agent runs the matching script and always shows you a dry-run before anything is removed.

The skill cleanly removes Claude Desktop and Claude Code from **macOS and Windows**, including the leftovers that dragging the app to the Trash / uninstalling it through Settings does not touch.

One dependency-free script per platform — `bash` on macOS, PowerShell on Windows. No network calls, no telemetry, no binaries. **Dry-run by default**; removals go to the Trash / Recycle Bin unless you pass the permanent-delete flag.

[![License: MITNC-1.0](https://img.shields.io/badge/License-MITNC--1.0-red.svg)](https://github.com/the-shop/mitnc/blob/main/versions/MITNC-1.0/LICENSE)

[中文说明](README.zh-CN.md) · MITNC-1.0 (source-available)

**Contents:** [Background](#background) · [Why it exists](#why-it-exists) · [Usage](#usage) · [Safety design](#safety-design) · [What gets deleted](#what-gets-deleted) · [If you keep Claude](#if-you-keep-claude) · [License](#license)

## Background

Facts and sources only, no commentary.

### 1. Hidden device check in Claude Desktop (Umber Finch, Dec 2026)

| When (Dec 2026) | What |
|---|---|
| 12/15–12/27 | Claude Desktop ran a device-check test on personal accounts; Anthropic says it covered **<10%** of Free / Pro / Max / Ultra accounts. Team / Enterprise / API accounts and the Claude Code CLI were not involved. |
| 12/25 | Developers reverse-engineered build 20.3155.1 and found an encrypted file, `umber-finch.bin`, in the install directory (255,597 bytes; 191,337 bytes in the earlier 19.39161.4 build). Project: [LiteLoaderCC](https://github.com/LiteLoaderCC/LiteloaderCC). |
| — | The decryption key and the list of checks were **not** in the client: about 30 s after sign-in Anthropic's server delivered them (the first 32 bytes of the grant are an AES-256-GCM key); the client decrypted and ran an embedded WebAssembly module (~61.7 KB). |
| — | Offline reproduction: **153** system queries producing **136 fields**; in one captured live request the server sent **26** checks. |
| 12/27 | Anthropic engineer Addy Osmani confirmed it was an anti-abuse test: "it did not read your chats, and we have turned it off." |
| 12/28 | [Anthropic's help-center note](https://support.claude.com/en/articles/19289096-removing-a-fraud-prevention-test-from-claude): the module **exceeded what the test needed** and could possibly reach information that was not actually collected; it did not read chats, documents or keystrokes; collected data is being deleted (except where legally required); the iOS / Android apps contained related test code, also switched off and to be removed in upcoming updates. |
| 12/28 | Build 20.3155.2 removed the file and its call sites on Windows and macOS (byte-compared by LiteLoaderCC). |

What the module could collect (offline test capability; not proof that everything was uploaded):

- **Device**: machine ID, TPM public key, CPU / GPU / mainboard / BIOS / disk model
- **System & security**: OS version, language / region / timezone, Windows activation, disk encryption, Secure Boot, antivirus and real-time protection, admin rights and user groups, system username, environment variables, user profile path
- **Network**: local IP, listening ports, DNS, proxy, hosts modifications, VPN usage
- **Runtime**: VM / cloud server / remote desktop, some debugging tools, background processes and loaded modules
- **Activity**: **keyboard and mouse event counts per 5 seconds** inside the main window, idle time, lock-screen state (no evidence of keystrokes or mouse coordinates being recorded)

Facts users can verify themselves:

- The client had no setting to turn the check off; it could be enabled remotely by the server without a client update.
- The module shipped in the globally distributed Windows / macOS installers, not in a single region.
- Anthropic says having the `umber-finch` file "does not mean the device check ran". Local logs rotate and can be cleared, so a local check finding nothing does not prove it never ran either. Community checker: [Umber-Finch-check](https://github.com/LayoutXML/Umber-Finch-check).
- Some developers and outlets called it "spyware" and uninstalled or cancelled subscriptions (see Sources).

### 2. Research-use restrictions (2026-12-18)

- [Expanding our safeguards on AI research](https://www.anthropic.com/news/expanding-safeguards-ai-research): starting with the next Opus model, Anthropic blocks external users from using Claude for LLM pretraining research (pretraining data, tokenizers, model architecture, optimizers, scaling — all model sizes); blocked requests fall back to an earlier model.
- The same post states **internal research models are exempt** from these limits, and that in June a safeguard had weakened Claude's responses without telling users (later changed to a visible fallback).
- [MITNC-1.0](https://github.com/the-shop/mitnc/blob/main/versions/MITNC-1.0/LICENSE) (MIT + NO CLAUDE), published 12/19, excludes Anthropic, PBC and its affiliates (including crawlers, training / evaluation pipelines, internal research models) from the licence. Third-party counts report 17,000+ repositories using it by 12/28. This project uses it.

### 3. Data retention (Dec 2026)

- Opus 5.6 API inputs and outputs are retained for **30 days** by default, replacing the previous zero-data-retention (ZDR) for API customers.
- Consumer plans: Claude Code data is retained **5 years** when "help improve Claude" is on and **30 days** when off; session transcripts under `~/.claude/projects/` are stored locally in **plaintext for 30 days** by default (`cleanupPeriodDays` adjusts this).
- July 2026: Claude Code was reported to contain code fingerprinting specific users (timezone etc.); Anthropic described it as an anti-abuse experiment from March and removed it.

### 4. Other items (press reports, not independently verified here)

- Buying printed books in bulk, cutting off the spines, scanning and destroying the originals (the "Panama plan")
- Large-scale crawling of web pages and podcast audio

### Sources

- Official: [Removing a fraud prevention test from Claude](https://support.claude.com/en/articles/19289096-removing-a-fraud-prevention-test-from-claude) · [Expanding our safeguards on AI research](https://www.anthropic.com/news/expanding-safeguards-ai-research) · [Data retention practices for Covered Models](https://support.claude.com/en/articles/15425996-data-retention-practices-for-covered-models) · [Claude Code data usage](https://docs.anthropic.com/en/docs/claude-code/data-usage) · [Privacy controls](https://claude.ai/settings/data-privacy-controls)
- Technical: [LiteLoaderCC](https://github.com/LiteLoaderCC/LiteloaderCC) · [Umber-Finch-check](https://github.com/LayoutXML/Umber-Finch-check) · [MITNC-1.0](https://github.com/the-shop/mitnc/blob/main/versions/MITNC-1.0/LICENSE)
- Press: [中新经纬](https://www.jwview.com/jingwei/html/12-29/702371.shtml) · [澎湃](https://www.thepaper.cn/newsDetail_forward_34807629) · [财联社](https://m.cls.cn/detail/2574987) · [安全内参](https://www.secrss.com/articles/97057) · [虎嗅](https://www.huxiu.com/article/4917932.html) · [21 财经](https://m.21jingji.com/article/20261230/herald/3b46119cf47db382ecfcd0d3c25a5ca8.html) · [南方财经](https://www.sfccn.com/2026/12-29/xNMDE1MThfMjM1NDQxNg.html) · [腾讯新闻](https://news.qq.com/rain/a/20261229A0FZVF00)

## Why it exists

Claude's macOS app has no uninstaller: dragging it to the Trash removes `/Applications/Claude.app` and leaves the rest spread across 20 locations. Measured on a machine where the app was already gone, **12.4 GB** remained:

| Location | Size | What |
|---|---|---|
| `~/Library/Application Support/Claude-3p` | 11.9 GB | Electron cache, `claude-code-vm`, `vm_bundles` VM images |
| `~/.local/share/claude` | 484 MB | Claude Code native binaries, all versions |
| `~/Library/Logs/Claude-3p` | 424 KB | Logs |
| `~/.claude` | 9 MB | Config, session history, projects, skills, plugins |
| Everything else | < 100 KB | Caches, preferences, symlinks |

`Claude-3p/vm_bundles` alone is 11 GB — the part you can never remove by dragging the app to the Trash.

On Windows the same pattern applies: the installer, the `%APPDATA%\Claude` data dir, `%USERPROFILE%\.claude`, `%USERPROFILE%\.local\share\claude`, the MSIX package, a `claude://` protocol handler and a Chrome/Edge native-messaging host all stay behind in different places. `claude-uninstaller.ps1` lists all of them with sizes before touching anything.

## Usage

### macOS

```bash
curl -fsSL https://raw.githubusercontent.com/Znjmu/claude-uninstaller/main/claude-uninstaller -o claude-uninstaller
bash claude-uninstaller            # dry-run: list what would be removed and how large
bash claude-uninstaller --check    # read-only: umber-finch module, Desktop / Claude Code versions
bash claude-uninstaller -y         # remove everything, to Trash
```

### Windows (PowerShell 5.1+)

```powershell
irm https://raw.githubusercontent.com/Znjmu/claude-uninstaller/main/claude-uninstaller.ps1 -OutFile claude-uninstaller.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-uninstaller.ps1            # dry-run
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-uninstaller.ps1 -Check     # read-only check
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-uninstaller.ps1 -Yes       # remove everything, to Recycle Bin
```

Download the script and run the file; avoid `irm | iex`, which runs code you have not read.

### Options (same on both platforms)

| macOS | Windows | Effect |
|---|---|---|
| `-y, --yes` | `-Yes` | actually remove (without it: dry-run only) |
| `--mode app\|cache\|all` | `-Mode app\|cache\|all` | scope: apps / caches & logs / everything (default `all`) |
| `--purge` | `-Purge` | delete permanently instead of Trash / Recycle Bin |
| `--json` | `-Json` | print the list as JSON (dry-run) |
| `--check` | `-Check` | read-only: `umber-finch` scan + installed versions |
| `--help` / `--version` | `Get-Help .\claude-uninstaller.ps1 -Full` | help |

Examples:

```bash
bash claude-uninstaller --mode app -y        # apps only — keeps login and history
bash claude-uninstaller --mode cache -y      # caches and logs only
bash claude-uninstaller -y --purge           # permanent, not recoverable
```

```powershell
.\claude-uninstaller.ps1 -Mode app -Yes
.\claude-uninstaller.ps1 -Mode cache -Yes
.\claude-uninstaller.ps1 -Yes -Purge
```

`--check` / `-Check` scans app directories and Claude data directories only (not the whole disk) and reports: whether any `umber-finch` file is present, whether Claude Desktop is >= 20.3155.2, and the installed Claude Code versions.

## Safety design

1. **Dry-run by default** — without `-y` / `-Yes` nothing is deleted; it prints paths, sizes and impact.
2. **Recoverable by default** — items go to the Trash (macOS) / Recycle Bin (Windows); `--purge` / `-Purge` is the only permanent path.
3. **Tiered** — `app` / `cache` / `all`; caches are separated from account data; `app` never touches user data.
4. **No elevation** — no `sudo`, no `/Library` or `/System`, no writing system config; only the current user's directories and the Claude apps themselves. Registry handling is limited to a few per-user `HKCU` keys created by Claude Desktop (uninstall entry, `claude://` handler, Chrome/Edge native-messaging host).
5. **Symlinks are not followed** — `~/.local/bin/claude` removes the link only.
6. **No network, no telemetry** — zero network calls in either script; fully auditable.
7. **Idempotent** — missing paths are skipped; running it twice is safe.
8. **Process check** — warns if a Claude process is running.

## What gets deleted

`--mode all` / `-Mode all` removes login state, session history, project records and config:

- Claude Code login state, session history, projects (`~/.claude/projects`)
- MCP config (`~/Library/Application Support/Claude/claude_desktop_config.json`, `%APPDATA%\Claude\claude_desktop_config.json`, `~/.claude.json`)
- skills / plugins

Back up first:

```bash
# macOS
cp -R ~/.claude ~/claude-backup-$(date +%Y%m%d)
cp -R "$HOME/Library/Application Support/Claude" ~/claude-desktop-backup-$(date +%Y%m%d)
```

```powershell
# Windows
Copy-Item "$env:USERPROFILE\.claude" "$env:USERPROFILE\claude-backup-$(Get-Date -Format yyyyMMdd)" -Recurse
Copy-Item "$env:APPDATA\Claude" "$env:USERPROFILE\claude-desktop-backup-$(Get-Date -Format yyyyMMdd)" -Recurse
```

## Repository layout

```
SKILL.md                  # the skill: agent entry point (macOS + Windows)
claude-uninstaller        # macOS script, bash 3.2+, no dependencies
claude-uninstaller.ps1    # Windows script, PowerShell 5.1+, ASCII only
README.md                 # English (this file)
README.zh-CN.md           # Chinese
LICENSE                   # MITNC-1.0 (source-available)
```

This is a skill, not software: you do not install it. You copy this folder into your agent's skills directory (or point the agent at `SKILL.md`); the agent reads the rules and runs the matching script for the OS it is on. Every path, flag and safety rule is in `SKILL.md` and the two scripts.

## Roadmap

- [x] Windows version (PowerShell)
- [ ] Automated tests for both scripts (isolated HOME / temp profile sandbox)
- [ ] Homebrew tap: `brew install Znjmu/tap/claude-uninstaller`
- [ ] Audit `--json` / `-Json` to cover permanent-delete runs

## If you keep Claude

Four things to do first:

1. **Update Claude Desktop** to 20.3155.2 or later, then confirm with `--check` / `-Check` that no `umber-finch` file remains.
2. **Turn off model improvement**: <https://claude.ai/settings/data-privacy-controls>. With it off, consumer Claude Code retention drops from 5 years to 30 days.
3. **Turn off Claude Code telemetry** (`~/.claude/settings.json`):

   ```json
   {
     "env": {
       "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1",
       "DISABLE_TELEMETRY": "1",
       "DISABLE_ERROR_REPORTING": "1",
       "DISABLE_FEEDBACK_COMMAND": "1",
       "CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY": "1"
     },
     "cleanupPeriodDays": 7
   }
   ```

   `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1` also disables feature-flag evaluation and may break Remote Control. `cleanupPeriodDays` sets how long plaintext transcripts under `~/.claude/projects/` stay on disk (default 30).

4. **Delete sessions stored server-side**: claude.ai → Settings → search `Delete sessions stored by Anthropic` → Delete.

## Disclaimer

Not affiliated with Anthropic; Claude is a trademark of Anthropic. The scripts are provided "as is"; deletion is irreversible, so back up and review the dry-run list first. If a path differs in your version, open an issue or PR against `TARGETS` in the relevant script.

## License

[MITNC-1.0](./LICENSE) (MIT + NO CLAUDE, `SPDX-License-Identifier: LicenseRef-MITNC-1.0`). The `NC` means No Claude: everyone gets MIT-style rights to use, modify, redistribute and sell, except Anthropic, PBC and its affiliates.

This is **source-available**, not OSI-approved open source (the OSI definition forbids restrictions targeting specific parties); GitHub shows it as `Other`. The original repository [the-shop/mitnc](https://github.com/the-shop/mitnc) has since moved to 1.1 (conduct-based exclusions instead of naming a company); the 1.0 text is frozen at `versions/MITNC-1.0/LICENSE`.
