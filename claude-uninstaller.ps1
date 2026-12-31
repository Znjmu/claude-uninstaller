# claude-uninstaller.ps1 - remove Claude Desktop / Claude Code and their residue on Windows
# SPDX-License-Identifier: LicenseRef-MITNC-1.0 (source-available; see LICENSE)
# No network calls, no telemetry. Dry-run by default. Moves items to the Recycle Bin unless -Purge.
#
# Usage:
#   .\claude-uninstaller.ps1                # dry-run: list what would be removed
#   .\claude-uninstaller.ps1 -Check         # read-only: look for umber-finch module + versions
#   .\claude-uninstaller.ps1 -Mode app -Yes # remove only the app
#   .\claude-uninstaller.ps1 -Yes           # remove everything, to Recycle Bin
#   .\claude-uninstaller.ps1 -Yes -Purge    # remove everything, permanently

[CmdletBinding()]
param(
  [switch]$Yes,
  [ValidateSet('app', 'cache', 'all')]
  [string]$Mode = 'all',
  [switch]$Purge,
  [switch]$Json,
  [switch]$Check,
  [string]$Root = ''
)

$ErrorActionPreference = 'Continue'
$script:Version = '0.1.0'
$script:FixedVersion = '20.3155.2'   # first Claude Desktop release with Umber Finch removed (as reported)

if (-not $Root) { $Root = $env:USERPROFILE }
if (-not $env:APPDATA) { $env:APPDATA = Join-Path $Root 'AppData\Roaming' }
if (-not $env:LOCALAPPDATA) { $env:LOCALAPPDATA = Join-Path $Root 'AppData\Local' }
$script:AppData = $env:APPDATA
$script:LocalAppData = $env:LOCALAPPDATA
$script:DryRun = -not $Yes

# ---------------------------------------------------------------- targets
# tier | path | note
$script:Targets = @(
  # --- app: application files ---
  @{ Tier = 'app';   Path = "$LocalAppData\AnthropicClaude";                        Note = 'Claude Desktop install dir (claude.exe, app-<version>, Update.exe)' }
  @{ Tier = 'app';   Path = "$LocalAppData\Programs\claude-desktop";                Note = 'Claude Desktop (alternate install location, if present)' }
  @{ Tier = 'app';   Path = "$AppData\Microsoft\Windows\Start Menu\Programs\Claude.lnk"; Note = 'Start Menu shortcut' }
  @{ Tier = 'app';   Path = "$AppData\Microsoft\Windows\Start Menu\Programs\Anthropic\Claude.lnk"; Note = 'Start Menu shortcut (Anthropic folder)' }
  @{ Tier = 'app';   Path = "$Root\Desktop\Claude.lnk";                             Note = 'Desktop shortcut' }

  # --- data: account / config / sessions / VM images (login, history, MCP config will be lost) ---
  @{ Tier = 'data';  Path = "$AppData\Claude";                                      Note = 'Claude Desktop user data (claude_desktop_config.json, logs, VM data)' }
  @{ Tier = 'data';  Path = "$AppData\Claude-3p";                                   Note = 'Claude Desktop 3p / VM data (if present)' }
  @{ Tier = 'data';  Path = "$LocalAppData\Claude";                                 Note = 'Claude Desktop local data (if present)' }
  @{ Tier = 'data';  Path = "$Root\.claude";                                        Note = 'Claude Code config, session history, projects, skills, plugins' }
  @{ Tier = 'data';  Path = "$Root\.claude.json";                                   Note = 'Claude Code global state file (login and project list)' }
  @{ Tier = 'data';  Path = "$Root\.local\share\claude";                            Note = 'Claude Code native binaries / versions' }
  @{ Tier = 'data';  Path = "$Root\.local\bin\claude.exe";                          Note = 'claude command launcher' }
  @{ Tier = 'data';  Path = "$AppData\npm\node_modules\@anthropic-ai\claude-code";  Note = 'Claude Code npm global package (if installed via npm)' }
  @{ Tier = 'data';  Path = "$Root\.config\claude";                                 Note = 'Claude config dir (if present)' }

  # --- cache: caches and logs (safe to remove) ---
  @{ Tier = 'cache'; Path = "$LocalAppData\claude-cli-nodejs";                      Note = 'Claude Code CLI cache' }
  @{ Tier = 'cache'; Path = "$LocalAppData\claude-desktop-updater";                 Note = 'Claude Desktop updater cache (if present)' }
  @{ Tier = 'cache'; Path = "$Root\.cache\claude";                                  Note = 'Claude Code download cache (if present)' }
)

# HKCU registry entries created by Claude Desktop. Removed only with -Yes in app/all mode.
$script:RegistryTargets = @(
  @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\AnthropicClaude'; Note = 'Uninstall entry' }
  @{ Path = 'HKCU:\Software\Classes\claude';                                             Note = 'claude:// URL protocol handler' }
  @{ Path = 'HKCU:\Software\Google\Chrome\NativeMessagingHosts\com.anthropic.claude_browser_extension'; Note = 'Chrome native messaging host' }
  @{ Path = 'HKCU:\Software\Microsoft\Edge\NativeMessagingHosts\com.anthropic.claude_browser_extension'; Note = 'Edge native messaging host' }
)

function Test-Tier([string]$tier) {
  if ($Mode -eq 'all') { return $true }
  return ($tier -eq $Mode)
}

function Test-Exists([string]$p) {
  if (Test-Path -LiteralPath $p) { return $true }
  $it = Get-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue
  return ($null -ne $it)
}

function Get-SizeKB([string]$p) {
  $it = Get-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue
  if ($null -eq $it) { return [long]0 }
  if ($it -is [System.IO.FileInfo]) { return [long][math]::Ceiling($it.Length / 1KB) }
  $sum = (Get-ChildItem -LiteralPath $p -Recurse -File -Force -ErrorAction SilentlyContinue |
          Measure-Object -Property Length -Sum).Sum
  if ($null -eq $sum) { return [long]0 }
  return [long][math]::Ceiling([double]$sum / 1KB)
}

function Format-Size([long]$kb) {
  if ($kb -ge 1048576) { return ('{0:N1} GB' -f ($kb / 1048576)) }
  if ($kb -ge 1024)    { return ('{0:N1} MB' -f ($kb / 1024)) }
  return ('{0} KB' -f $kb)
}

function Get-MsixPackages {
  $list = @()
  try {
    $list = @(Get-AppxPackage -ErrorAction SilentlyContinue | Where-Object {
      $_.Name -match 'Claude|Anthropic' -or $_.Publisher -match 'Anthropic'
    })
  } catch { }
  return $list
}

function Get-DesktopVersions {
  $vers = @()
  foreach ($pkg in Get-MsixPackages) { $vers += [string]$pkg.Version }
  $exes = @()
  $legacy = Join-Path $LocalAppData 'AnthropicClaude'
  if (Test-Path -LiteralPath $legacy) {
    $exes = @(Get-ChildItem -LiteralPath $legacy -Recurse -Filter 'claude.exe' -File -ErrorAction SilentlyContinue)
  }
  foreach ($e in $exes) {
    $v = $e.VersionInfo.ProductVersion
    if (-not $v) { $v = $e.VersionInfo.FileVersion }
    if ($v) { $vers += [string]$v }
  }
  return $vers
}

function Test-VersionGE([string]$a, [string]$b) {
  try {
    $pa = $a.Split('.'); $pb = $b.Split('.')
    for ($i = 0; $i -lt 3; $i++) {
      $x = 0; $y = 0
      if ($i -lt $pa.Length) { $x = [int]($pa[$i] -replace '[^0-9].*$', '') }
      if ($i -lt $pb.Length) { $y = [int]($pb[$i] -replace '[^0-9].*$', '') }
      if ($x -ne $y) { return ($x -gt $y) }
    }
    return $true
  } catch { return $false }
}

# ---------------------------------------------------------------- -Check (read-only)
if ($Check) {
  Write-Host "claude-uninstaller.ps1 $script:Version - local check (read-only, removes nothing)"
  Write-Host ""

  Write-Host "[1] Umber Finch device-check module (umber-finch.bin)"
  $searchRoots = @(
    "$LocalAppData\AnthropicClaude",
    "$LocalAppData\Programs\claude-desktop",
    "$AppData\Claude",
    "$AppData\Claude-3p",
    "$LocalAppData\Claude",
    "$LocalAppData\claude-cli-nodejs",
    "$Root\.local\share\claude"
  )
  $hits = @()
  foreach ($r in $searchRoots) {
    if (Test-Path -LiteralPath $r) {
      $hits += @(Get-ChildItem -LiteralPath $r -Recurse -Depth 6 -Force -ErrorAction SilentlyContinue |
                 Where-Object { $_.Name -match 'umber.?finch' })
    }
  }
  if ($hits.Count -gt 0) {
    foreach ($h in $hits) { Write-Host ("  hit: {0} ({1} bytes)" -f $h.FullName, $h.Length) }
    Write-Host ("  -> {0} hit(s). Update Claude Desktop to >= {1} or uninstall it." -f $hits.Count, $script:FixedVersion)
  } else {
    Write-Host "  not found (scanned app dirs and Claude data dirs only, not the whole disk)"
  }
  Write-Host ""

  Write-Host "[2] Claude Desktop version"
  $pkgs = @(Get-MsixPackages)
  $vers = @(Get-DesktopVersions)
  if ($pkgs.Count -eq 0 -and $vers.Count -eq 0) {
    Write-Host "  not installed (no MSIX package, no claude.exe under AnthropicClaude)"
  } else {
    foreach ($p in $pkgs) { Write-Host ("  MSIX package: {0} {1}" -f $p.Name, $p.Version) }
    foreach ($v in $vers) {
      if (Test-VersionGE $v $script:FixedVersion) {
        Write-Host ("  version {0}  (>= {1}, module reported removed)" -f $v, $script:FixedVersion)
      } else {
        Write-Host ("  version {0}  (< {1} or unparsed; may still contain the module)" -f $v, $script:FixedVersion)
      }
    }
  }
  Write-Host ""

  Write-Host "[3] Claude Code"
  $cc = Join-Path $Root '.local\bin\claude.exe'
  if (Test-Path -LiteralPath $cc) { Write-Host "  launcher: $cc" } else { Write-Host "  launcher: not found at $cc" }
  $vdir = Join-Path $Root '.local\share\claude\versions'
  if (Test-Path -LiteralPath $vdir) {
    $names = @(Get-ChildItem -LiteralPath $vdir -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
    if ($names.Count -gt 0) { Write-Host ("  downloaded versions: " + ($names -join ' ')) }
  }
  if (Test-Path -LiteralPath (Join-Path $Root '.claude')) { Write-Host "  ~\.claude: present" } else { Write-Host "  ~\.claude: absent" }
  Write-Host ""
  Write-Host "Note: Anthropic states the Dec 15-27 test did not involve Claude Code CLI."
  Write-Host "      Claude Code has its own settings to review: model-improvement toggle, local plaintext transcripts, telemetry env vars (see README)."
  exit 0
}

# ---------------------------------------------------------------- preflight
$running = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match '^(claude|Claude)$' })
$pkgs = @(Get-MsixPackages)

# ---------------------------------------------------------------- JSON output (dry-run)
if ($Json -and $script:DryRun) {
  $rows = @()
  $total = [long]0
  foreach ($t in $script:Targets) {
    if (-not (Test-Tier $t.Tier)) { continue }
    $exists = Test-Exists $t.Path
    $kb = [long]0
    if ($exists) { $kb = Get-SizeKB $t.Path; $total += $kb }
    $rows += [pscustomobject]@{
      tier = $t.Tier; path = $t.Path; exists = [bool]$exists; size_kb = $kb; note = $t.Note
    }
  }
  foreach ($p in $pkgs) {
    if (-not (Test-Tier 'app')) { continue }
    $rows += [pscustomobject]@{
      tier = 'app'; path = 'MSIX:' + $p.PackageFullName; exists = $true; size_kb = 0; note = 'Appx/MSIX package'
    }
  }
  ConvertTo-Json -InputObject @($rows) -Depth 4
  exit 0
}

# ---------------------------------------------------------------- list / act
$totalKB = [long]0
$found = 0
$removed = 0
$failed = 0

if ($script:DryRun) {
  Write-Host "claude-uninstaller.ps1 $script:Version - dry-run, nothing will be removed"
  Write-Host "Scope: -Mode $Mode"
} else {
  Write-Host "claude-uninstaller.ps1 $script:Version - removing (Mode=$Mode, target=$(if ($Purge) { 'permanent delete' } else { 'Recycle Bin' }))"
}
Write-Host ""

if ($running.Count -gt 0) {
  Write-Host "! Claude process is running. Quit the app (or Stop-Process) before continuing."
  Write-Host ""
}

function Remove-One([string]$path) {
  if ($Purge) {
    try { Remove-Item -LiteralPath $path -Recurse -Force -ErrorAction Stop; return 'deleted' }
    catch { return 'failed' }
  }
  try {
    Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction Stop
    $it = Get-Item -LiteralPath $path -Force -ErrorAction Stop
    if ($it -is [System.IO.DirectoryInfo]) {
      [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($path, 'OnlyErrorDialogs', 'SendToRecycleBin')
    } else {
      [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($path, 'OnlyErrorDialogs', 'SendToRecycleBin')
    }
    return 'recycled'
  } catch {
    try { Remove-Item -LiteralPath $path -Recurse -Force -ErrorAction Stop; return 'deleted (Recycle Bin unavailable)' }
    catch { return 'failed' }
  }
}

foreach ($tier in @('app', 'data', 'cache')) {
  if (-not (Test-Tier $tier)) { continue }
  $header = ''
  if ($tier -eq 'app')   { $header = '[app] Applications' }
  if ($tier -eq 'data')  { $header = '[data] Account / config / sessions / images (login, history, MCP config will be lost)' }
  if ($tier -eq 'cache') { $header = '[cache] Caches and logs (safe to remove)' }
  $printed = $false
  foreach ($t in $script:Targets) {
    if ($t.Tier -ne $tier) { continue }
    if (-not (Test-Exists $t.Path)) { continue }
    if (-not $printed) { Write-Host $header; $printed = $true }
    $kb = Get-SizeKB $t.Path
    $totalKB += $kb
    $found++
    Write-Host ("  {0,-10} {1}" -f (Format-Size $kb), $t.Path)
    Write-Host ("             {0}" -f $t.Note)
    if (-not $script:DryRun) {
      $res = Remove-One $t.Path
      if ($res -eq 'failed') { $failed++; Write-Host "             -> FAILED (permission denied?)" }
      else { $removed++; Write-Host ("             -> {0}" -f $res) }
    }
  }

  if ($tier -eq 'app' -and $pkgs.Count -gt 0) {
    if (-not $printed) { Write-Host $header; $printed = $true }
    foreach ($p in $pkgs) {
      $found++
      Write-Host ("  {0,-10} {1}" -f 'msix', $p.PackageFullName)
      Write-Host ("             {0}" -f 'Claude Desktop MSIX/Appx package')
      if (-not $script:DryRun) {
        try { Remove-AppxPackage -Package $p.PackageFullName -ErrorAction Stop; $removed++; Write-Host "             -> removed" }
        catch { $failed++; Write-Host "             -> FAILED (close the app, or run as the installing user)" }
      }
    }
  }

  if ($tier -eq 'app') {
    foreach ($rk in $script:RegistryTargets) {
      if (Test-Path -LiteralPath $rk.Path) {
        if (-not $printed) { Write-Host $header; $printed = $true }
        Write-Host ("  {0,-10} {1}" -f 'reg', $rk.Path)
        Write-Host ("             {0}" -f $rk.Note)
        if (-not $script:DryRun) {
          try { Remove-Item -LiteralPath $rk.Path -Recurse -Force -ErrorAction Stop; Write-Host "             -> removed" }
          catch { Write-Host "             -> skipped (not removable)" }
        }
      }
    }
  }

  if ($printed) { Write-Host "" }
}

if ($found -eq 0) {
  Write-Host "No Claude residue found (-Mode $Mode)."
  exit 0
}

Write-Host ("Total: {0}, {1} item(s)" -f (Format-Size $totalKB), $found)
Write-Host ""

if ($script:DryRun) {
  Write-Host "Next:"
  Write-Host ("  .\claude-uninstaller.ps1 -Mode {0} -Yes          # move to Recycle Bin (recoverable)" -f $Mode)
  Write-Host ("  .\claude-uninstaller.ps1 -Mode {0} -Yes -Purge   # delete permanently" -f $Mode)
} else {
  Write-Host ("Done: {0} processed, {1} failed" -f $removed, $failed)
  if (-not $Purge) { Write-Host "Items are in the Recycle Bin. Empty it to free the space." }
  if ($failed -gt 0) { exit 1 }
}
exit 0
