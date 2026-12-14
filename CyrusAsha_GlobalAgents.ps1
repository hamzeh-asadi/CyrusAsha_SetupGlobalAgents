# ==============================================================================
# Global AI Agent Configurator for Windows
# File: CyrusAsha_GlobalAgents.ps1
# Version: 1.4.0 (Multi-Drive Discovery & Zero-Duplication Edition)
# Central Directory: resolved by Get-CentralRoot (env override -> existing
#   central on ANY drive -> freest drive -> %USERPROFILE%\.agents)
#
# Creator / سازنده:
#   https://github.com/hamzeh-asadi
#   https://t.me/Asadi_hamzeh
#
# What this script does:
#   1. Builds/updates the central .agents with skills, rules, agents, commands, hooks, mcp.json
#   2. DISCOVERS every installed AI agent on ANY drive (marker-based scan, like
#      CyrusAsha_UniversalRTL's Electron-app detection) instead of assuming C: only.
#      New agents installed tomorrow are found automatically - no list to update.
#   3. Collects resources from discovered agents into the central folder and
#      REPLACES each source folder with a junction (migrate, not copy), so no
#      duplicate bytes remain on any drive.
#   4. Links the central tree into every discovered agent home (Freebuff, Codebuff,
#      Codex, Claude Code, Gemini, Cursor, Copilot, Windsurf, Cline, Roo, Continue,
#      Trae, Junie, Amazon Q, OpenCode, Hermes, Antigravity, Free-Pi CLI, etc.)
#   5. Installs a global PowerShell command:
#        Initialize-AgentWorkspace  (aliases: agents-init, ai-init, init-agents,
#                                    init-needed-files, Init-NeededFiles)
#   6. Automatically validates and repairs broken or dangling junctions across drives
#      even after clean Windows reinstalls
#   7. Updates project-level instruction files using a NON-DESTRUCTIVE managed block,
#      ensuring knowledge.md is continuously checked and synchronized across all agents
#   8. All slash commands use CyrusAsha_ prefix (e.g., /CyrusAsha_Auto)
#
# Run ONCE as Administrator (first run). Re-running is always safe and idempotent.
#
# Multi-drive usage (agents moved off C: because C: is full):
#   - Set $env:GLOBAL_AGENTS_ROOT = 'D:\Agents\.agents'  (explicit central)
#   - Or just run it: the script finds your existing central on any drive,
#     discovers agents on every drive, and keeps everything on the drive
#     that has space. Old C: paths become junctions (0 bytes).
#   - Extra scan roots (portable installs): $env:CYRUSAHA_SCAN_ROOTS = 'E:\Portable;F:\AI'
# ==============================================================================

param(
    [string]$CentralRoot,
    [string]$ScanRoots,
    [switch]$CleanupCache,
    [switch]$NoMigrate,
    [switch]$ListAgents,
    [switch]$SkipRepoSync
)

$ErrorActionPreference = "Continue"
$script:Version = "1.4.0"
$script:StartMarker = "<!-- GLOBAL-AI-AGENTS:START -->"
$script:EndMarker   = "<!-- GLOBAL-AI-AGENTS:END -->"

Write-Host "[START] Global AI Agent Configurator v$script:Version" -ForegroundColor Green

# ------------------------------------------------------------------------------
# 1. Multi-drive discovery (port of CyrusAsha_UniversalRTL's detectApps method)
# ------------------------------------------------------------------------------
# UniversalRTL finds Electron apps wherever they are installed by scanning
# standard roots 2 levels deep, checking for a marker file (resources/app.asar),
# deduping by resolved path, and accepting extra roots from an env var.
# This section does the same for AI agent homes:
#   - marker  = skills/ rules/ agents/ commands/ hooks/ mcp.json AGENTS.md ...
#   - roots   = every fixed drive + profile/AppData + env scan roots + registry
#   - dedup   = resolved lowercase path (a Set, like UniversalRTL's `seen`)
# No hardcoded "C:" assumption remains: if you moved agents to D:/E: because
# C: is full, they are still found, and the central store lives on the drive
# that has space (old C: paths become 0-byte junctions).

function Get-FixedDrives {
    $drives = @()
    try {
        $psDrives = Get-PSDrive -PSProvider FileSystem -ErrorAction Stop | Where-Object { $_.Root -match '^[A-Za-z]:\\$' }
        foreach ($d in $psDrives) {
            $free = $d.Free
            $total = $d.Used + $d.Free
            if ($null -eq $free) { $free = 0 }
            if ($null -eq $total) { $total = 0 }
            $drives += @{ Root = $d.Root; Free = [long]$free; Total = [long]$total }
        }
    } catch { }
    if ($drives.Count -eq 0) {
        try {
            $vols = Get-Volume -ErrorAction Stop | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' }
            foreach ($v in $vols) {
                $drives += @{ Root = ($v.DriveLetter.ToString() + ':\'); Free = [long]$v.SizeRemaining; Total = [long]$v.Size }
            }
        } catch { }
    }
    if ($drives.Count -eq 0 -and $env:USERPROFILE) {
        $root = $env:USERPROFILE.Substring(0, 3)
        $drives += @{ Root = $root; Free = 0; Total = 0 }
    }
    return ,$drives
}

function Test-CentralMarker {
    param([Parameter(Mandatory)][string]$Path)
    foreach ($m in @("skills", "rules", "agents", "mcp.json", "agents-manifest.json")) {
        if (Test-Path -LiteralPath (Join-Path $Path $m)) { return $true }
    }
    return $false
}

function Find-ExistingCentral {
    param([array]$Drives = @())
    if ($Drives.Count -eq 0) { $Drives = Get-FixedDrives }
    # Prefer the classic profile location first (backward compatibility),
    # then every other fixed drive. A junction target counts as the central.
    $candidates = @()
    if ($env:USERPROFILE) { $candidates += Join-Path $env:USERPROFILE ".agents" }
    foreach ($d in $Drives) {
        $candidates += Join-Path $d.Root ".agents"
        if ($env:USERNAME) { $candidates += Join-Path (Join-Path (Join-Path $d.Root "Users") $env:USERNAME) ".agents" }
        $candidates += Join-Path (Join-Path $d.Root "Agents") ".agents"
    }
    $seen = @{}
    foreach ($candidate in $candidates) {
        if (-not $candidate) { continue }
        $key = $candidate.ToLowerInvariant()
        if ($seen.ContainsKey($key)) { continue }
        $seen[$key] = $true
        if (-not (Test-Path -LiteralPath $candidate)) { continue }
        $item = Get-Item -LiteralPath $candidate -Force -ErrorAction SilentlyContinue
        if ($item -and [bool]($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
            $target = $item.Target
            if ($target -is [array]) { $target = $target[0] }
            if ($target -and (Test-Path -LiteralPath $target) -and (Test-CentralMarker -Path $target)) {
                return $target
            }
            continue
        }
        if (Test-CentralMarker -Path $candidate) { return $candidate }
    }
    return $null
}

function Get-CentralRoot {
    param([string]$ExplicitRoot)
    # Priority (mirrors UniversalRTL candidateRoots): explicit override first,
    # then an existing central found on ANY drive, then the freest drive when
    # the profile drive is nearly full, then the classic profile location.
    if ($ExplicitRoot) { return $ExplicitRoot }
    if ($env:GLOBAL_AGENTS_ROOT) { return $env:GLOBAL_AGENTS_ROOT }
    if ($env:CYRUSAHA_CENTRAL_ROOT) { return $env:CYRUSAHA_CENTRAL_ROOT }
    $existing = Find-ExistingCentral
    if ($existing) { return $existing }
    $drives = Get-FixedDrives
    if ($drives.Count -gt 1 -and $env:USERPROFILE -and $env:USERPROFILE.Length -ge 3) {
        $profileRoot = $env:USERPROFILE.Substring(0, 3)
        $profileDrive = $drives | Where-Object { $_.Root -eq $profileRoot } | Select-Object -First 1
        if ($profileDrive) {
            $lowFree = $profileDrive.Free -lt 2GB
            $lowPct = $false
            if ($profileDrive.Total -gt 0) {
                $lowPct = ([double]$profileDrive.Free / [double]$profileDrive.Total) -lt 0.05
            }
            if ($lowFree -or $lowPct) {
                $freest = $drives | Sort-Object Free -Descending | Select-Object -First 1
                if ($freest -and $freest.Root -ne $profileRoot) {
                    Write-Host ("[CENTRAL] Profile drive " + $profileRoot + " is nearly full; using freest drive " + $freest.Root) -ForegroundColor Yellow
                    return Join-Path $freest.Root ".agents"
                }
            }
        }
    }
    return Join-Path $env:USERPROFILE ".agents"
}

function Get-KnownAgentDirNames {
    return @(
        ".freebuff", ".codebuff", ".claude", ".cursor", ".codex", ".gemini",
        ".windsurf", ".cline", ".roo", ".continue", ".amazonq", ".trae",
        ".hermes", ".antigravity", ".free-pi", ".pi", ".copilot", ".goose",
        ".aider", ".junie", ".codeium", ".opencode",
        ".config\opencode", ".config\codex", ".config\gemini",
        ".gemini\antigravity", ".free-pi\agent", ".pi\agent"
    )
}

function Get-KnownAgentLeafNames {
    return @(
        ".freebuff", ".codebuff", ".claude", ".cursor", ".codex", ".gemini",
        ".windsurf", ".cline", ".roo", ".continue", ".amazonq", ".trae",
        ".hermes", ".antigravity", ".free-pi", ".pi", ".copilot", ".goose",
        ".aider", ".junie", ".codeium", ".opencode", "opencode", "codex", "gemini"
    )
}

function Test-AgentHomeMarker {
    param([Parameter(Mandatory)][string]$Path)
    $found = @()
    foreach ($m in @("skills", "rules", "agents", "commands", "hooks", "mcp.json", "AGENTS.md", "CLAUDE.md", "GEMINI.md", "CODEX.md", "knowledge.md", ".cursorrules", ".clinerules", ".windsurfrules")) {
        if (Test-Path -LiteralPath (Join-Path $Path $m)) { $found += $m }
    }
    return @{ Score = $found.Count; Markers = $found }
}

function Get-ExtraScanRoots {
    param([string]$Explicit)
    $raw = ""
    if ($Explicit) { $raw = $Explicit }
    elseif ($env:CYRUSAHA_SCAN_ROOTS) { $raw = $env:CYRUSAHA_SCAN_ROOTS }
    elseif ($env:GLOBAL_AGENTS_SCAN_ROOTS) { $raw = $env:GLOBAL_AGENTS_SCAN_ROOTS }
    if (-not $raw) { return @() }
    return ,@($raw -split [regex]::Escape([string][System.IO.Path]::PathSeparator) | ForEach-Object { $_.Trim() } | Where-Object { $_ })
}

function Get-AgentHomes {
    param(
        [string[]]$ExtraRoots = @(),
        [string]$CentralDir = "",
        [array]$Drives = @()
    )
    if ($Drives.Count -eq 0) { $Drives = Get-FixedDrives }
    $byPath = @{}
    $centralKey = ""
    if ($CentralDir) { $centralKey = $CentralDir.ToLowerInvariant() }
    $add = {
        param([string]$Name, [string]$Path, [string]$Source)
        if (-not $Path) { return }
        $resolved = $null
        try { $resolved = (Get-Item -LiteralPath $Path -Force -ErrorAction Stop).FullName } catch { return }
        $key = $resolved.ToLowerInvariant()
        if ($key -eq $centralKey) { return }
        if ($byPath.ContainsKey($key)) { return }
        $marker = Test-AgentHomeMarker -Path $resolved
        $byPath[$key] = @{ Name = $Name; Path = $resolved; Source = $Source; Score = $marker.Score; Markers = $marker.Markers }
    }
    $knownNames = Get-KnownAgentDirNames
    $knownLeaves = Get-KnownAgentLeafNames
    $skipLeaves = @("windows", "program files", "program files (x86)", "programdata", "system volume information", ".git", "node_modules", ".agents", ".cache")
    # A. Classic profile + AppData locations (backward compatibility)
    if ($env:USERPROFILE) {
        foreach ($rel in $knownNames) { & $add (Split-Path -Leaf $rel) (Join-Path $env:USERPROFILE $rel) "profile" }
    }
    foreach ($base in @($env:APPDATA, $env:LOCALAPPDATA)) {
        if (-not $base) { continue }
        foreach ($rel in @("freebuff", "Freebuff", "codebuff", "Cursor", "Codeium\Windsurf", "Programs\freebuff")) {
            & $add (Split-Path -Leaf $rel) (Join-Path $base $rel) "appdata"
        }
    }
    # B. Every drive: Users\<username>\... and Users\*\... (moved profiles)
    $username = ""
    if ($env:USERNAME) { $username = $env:USERNAME }
    foreach ($d in $Drives) {
        $usersRoot = Join-Path $d.Root "Users"
        if (-not (Test-Path -LiteralPath $usersRoot)) { continue }
        if ($username) {
            $profileRoot = Join-Path $usersRoot $username
            foreach ($rel in $knownNames) { & $add (Split-Path -Leaf $rel) (Join-Path $profileRoot $rel) "drive-profile" }
        }
        $userDirs = Get-ChildItem -LiteralPath $usersRoot -Directory -Force -ErrorAction SilentlyContinue
        foreach ($ud in $userDirs) {
            foreach ($rel in $knownNames) { & $add (Split-Path -Leaf $rel) (Join-Path $ud.FullName $rel) "drive-users" }
        }
    }
    # C. Drive-root 2-level scan (like UniversalRTL findWindowsApps/scanForApps):
    #    known leaf names first, then generic marker scan for future agents.
    foreach ($d in $Drives) {
        $level = Get-ChildItem -LiteralPath $d.Root -Directory -Depth 1 -Force -ErrorAction SilentlyContinue
        foreach ($dir in $level) {
            $leaf = $dir.Name
            if ($skipLeaves -contains $leaf.ToLowerInvariant()) { continue }
            if ($knownLeaves -contains $leaf) {
                & $add $leaf $dir.FullName "drive-scan"
            } else {
                $marker = Test-AgentHomeMarker -Path $dir.FullName
                if ($marker.Score -ge 2) { & $add $leaf $dir.FullName "marker-scan" }
            }
        }
    }
    # D. Extra roots from env/param (portable installs), 2 levels deep
    foreach ($extra in $ExtraRoots) {
        if (-not (Test-Path -LiteralPath $extra)) { continue }
        $extraMarker = Test-AgentHomeMarker -Path $extra
        if ($extraMarker.Score -ge 1) { & $add (Split-Path -Leaf $extra) $extra "extra-root" }
        $level = Get-ChildItem -LiteralPath $extra -Directory -Depth 1 -Force -ErrorAction SilentlyContinue
        foreach ($dir in $level) {
            $leaf = $dir.Name
            if ($skipLeaves -contains $leaf.ToLowerInvariant()) { continue }
            if ($knownLeaves -contains $leaf) {
                & $add $leaf $dir.FullName "extra-root"
            } else {
                $marker = Test-AgentHomeMarker -Path $dir.FullName
                if ($marker.Score -ge 2) { & $add $leaf $dir.FullName "extra-root" }
            }
        }
    }
    # E. Registry uninstall keys (best effort; finds agents installed anywhere)
    $agentNameRe = 'Claude|Cursor|Codex|Gemini|Windsurf|Cline|Roo|Continue|Copilot|Freebuff|Codebuff|Hermes|Antigravity|OpenCode|Goose|Aider|Trae|Junie|Amazon Q'
    foreach ($regRoot in @("HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall", "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall", "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall")) {
        try {
            $keys = Get-ChildItem -LiteralPath $regRoot -ErrorAction Stop
            foreach ($k in $keys) {
                try {
                    $props = Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction Stop
                    if ($props.DisplayName -and $props.InstallLocation -and (Test-Path -LiteralPath $props.InstallLocation)) {
                        if ($props.DisplayName -match $agentNameRe) { & $add $props.DisplayName $props.InstallLocation "registry" }
                    }
                } catch { }
            }
        } catch { }
    }
    return ,@($byPath.Values | Sort-Object Name)
}

function Write-AgentsManifest {
    param(
        [Parameter(Mandatory)][string]$CentralDir,
        [Parameter(Mandatory)][array]$Homes
    )
    $manifestPath = Join-Path $CentralDir "agents-manifest.json"
    $entries = @()
    foreach ($h in $Homes) {
        $entries += [PSCustomObject]@{
            name = $h.Name
            path = $h.Path
            source = $h.Source
            markers = @($h.Markers)
            score = $h.Score
        }
    }
    $manifest = [PSCustomObject]@{
        version = $script:Version
        central = $CentralDir
        generatedAt = (Get-Date).ToString("o")
        count = $entries.Count
        agents = $entries
    }
    $manifest | ConvertTo-Json -Depth 6 | Set-Content -Path $manifestPath -Encoding UTF8 -Force
    return $manifestPath
}

function Copy-IfNewer {
    param([Parameter(Mandatory)][string]$Source, [Parameter(Mandatory)][string]$Destination)
    if (Test-Path -LiteralPath $Destination -PathType Leaf) {
        try {
            $s = Get-Item -LiteralPath $Source -Force -ErrorAction Stop
            $d = Get-Item -LiteralPath $Destination -Force -ErrorAction Stop
            if ($d.Length -eq $s.Length -and $d.LastWriteTime -ge $s.LastWriteTime) { return $false }
        } catch { }
    }
    $parent = Split-Path -Parent $Destination
    if ($parent -and -not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
    Copy-Item -LiteralPath $Source -Destination $Destination -Force -ErrorAction Stop
    return $true
}

function Merge-Directory {
    param([Parameter(Mandatory)][string]$Source, [Parameter(Mandatory)][string]$Destination)
    # Merge a tree without rewriting identical files (length + mtime check)
    # and without copying .git internals (saves gigabytes across 50+ repos).
    if (-not (Test-Path -LiteralPath $Source)) { return }
    if (-not (Test-Path -LiteralPath $Destination)) { New-Item -ItemType Directory -Force -Path $Destination | Out-Null }
    $sourceFull = (Get-Item -LiteralPath $Source).FullName.TrimEnd([char[]]@('\', '/'))
    Get-ChildItem -LiteralPath $Source -File -Recurse -Force -ErrorAction SilentlyContinue | ForEach-Object {
        $rel = $_.FullName.Substring($sourceFull.Length).TrimStart([char[]]@('\', '/'))
        if ($rel -match '(^|[\/])\.git[\/]') { return }
        $target = Join-Path $Destination $rel
        $parent = Split-Path -Parent $target
        if ($parent -and -not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
        $skip = $false
        if (Test-Path -LiteralPath $target -PathType Leaf) {
            try {
                $d = Get-Item -LiteralPath $target -Force -ErrorAction Stop
                if ($d.Length -eq $_.Length -and $d.LastWriteTime -ge $_.LastWriteTime) { $skip = $true }
            } catch { }
        }
        if (-not $skip) { Copy-Item -LiteralPath $_.FullName -Destination $target -Force -ErrorAction SilentlyContinue }
    }
}

function Move-DirectoryToJunction {
    param([Parameter(Mandatory)][string]$SourceDir, [Parameter(Mandatory)][string]$TargetDir)
    # Verify exact content before freeing source storage. Junctions are same-volume
    # only; directory symlinks are the cross-volume fallback.
    if (-not (Test-Path -LiteralPath $SourceDir)) { return $false }
    if (-not (Test-Path -LiteralPath $TargetDir)) { New-Item -ItemType Directory -Force -Path $TargetDir | Out-Null }
    $sourceFiles = @(Get-ChildItem -LiteralPath $SourceDir -File -Recurse -Force -ErrorAction SilentlyContinue)
    $sourceFull = (Get-Item -LiteralPath $SourceDir).FullName.TrimEnd([char[]]@('\\', '/'))
    foreach ($f in $sourceFiles) {
        $rel = $f.FullName.Substring($sourceFull.Length).TrimStart([char[]]@('\\', '/'))
        $targetFile = Join-Path $TargetDir $rel
        if (-not (Test-Path -LiteralPath $targetFile -PathType Leaf)) { return $false }
        try {
            if ((Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256 -ErrorAction Stop).Hash -ne
                (Get-FileHash -LiteralPath $targetFile -Algorithm SHA256 -ErrorAction Stop).Hash) { return $false }
        } catch { return $false }
    }
    $backupPath = $SourceDir + '.globalagents-migration-backup'
    if (Test-Path -LiteralPath $backupPath) { return $false }
    try { Move-Item -LiteralPath $SourceDir -Destination $backupPath -ErrorAction Stop } catch { return $false }
    $linked = $false
    try {
        New-Item -ItemType Junction -Path $SourceDir -Target $TargetDir -ErrorAction Stop | Out-Null
        $linked = $true
    } catch {
        try {
            New-Item -ItemType SymbolicLink -Path $SourceDir -Target $TargetDir -ErrorAction Stop | Out-Null
            $linked = $true
        } catch {
            cmd /c mklink /D "`"$SourceDir`"" "`"$TargetDir`"" > $null 2>&1
            $linked = (Test-Path -LiteralPath $SourceDir)
        }
    }
    if (-not $linked) {
        try { Move-Item -LiteralPath $backupPath -Destination $SourceDir -ErrorAction Stop } catch { }
        return $false
    }
    Remove-Item -LiteralPath $backupPath -Recurse -Force -ErrorAction SilentlyContinue
    return $true
}

# ------------------------------------------------------------------------------
# 1b. Resolve the central directory (any drive) and migrate the old C: copy
# ------------------------------------------------------------------------------
$CentralDir = Get-CentralRoot -ExplicitRoot $CentralRoot
$DefaultCentral = Join-Path $env:USERPROFILE ".agents"
if ($CentralDir -ne $DefaultCentral) {
    $oldItem = Get-Item -LiteralPath $DefaultCentral -Force -ErrorAction SilentlyContinue
    if ($oldItem -and -not [bool]($oldItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
        Write-Host ("[CENTRAL] Migrating " + $DefaultCentral + " -> " + $CentralDir + " (frees C: space)...") -ForegroundColor Yellow
        New-Item -ItemType Directory -Force -Path $CentralDir | Out-Null
        robocopy $DefaultCentral $CentralDir /E /NFL /NDL /NJH /NJS /R:1 /W:1 | Out-Null
        $copyExit = $LASTEXITCODE
        if ($copyExit -lt 8) {
            Remove-Item -LiteralPath $DefaultCentral -Recurse -Force -ErrorAction SilentlyContinue
            $centralLinkCreated = $false
            try {
                New-Item -ItemType Junction -Path $DefaultCentral -Target $CentralDir -ErrorAction Stop | Out-Null
                $centralLinkCreated = $true
            } catch {
                try {
                    New-Item -ItemType SymbolicLink -Path $DefaultCentral -Target $CentralDir -ErrorAction Stop | Out-Null
                    $centralLinkCreated = $true
                } catch { cmd /c mklink /D "`"$DefaultCentral`"" "`"$CentralDir`"" > $null 2>&1 }
            }
            if (Test-Path -LiteralPath $DefaultCentral) {
                Write-Host ("[CENTRAL] " + $DefaultCentral + " now points to " + $CentralDir) -ForegroundColor Cyan
            } else {
                Write-Host ("[WARN] Could not create compatibility link at " + $DefaultCentral + "; central copy remains at " + $CentralDir) -ForegroundColor Yellow
            }
        } else {
            Write-Host ("[ERROR] Central migration copy failed (robocopy exit " + $copyExit + "); original preserved at " + $DefaultCentral) -ForegroundColor Red
            $CentralDir = $DefaultCentral
        }
    }
}
Write-Host ("[CENTRAL] " + $CentralDir) -ForegroundColor Cyan

$SkillsDir   = Join-Path $CentralDir "skills"
$RulesDir    = Join-Path $CentralDir "rules"
$AgentsDir   = Join-Path $CentralDir "agents"
$CommandsDir = Join-Path $CentralDir "commands"
$HooksDir    = Join-Path $CentralDir "hooks"
$McpFile     = Join-Path $CentralDir "mcp.json"
$RepoCacheDir = Join-Path $CentralDir ".cache\repos"
$PlaywrightDir = Join-Path $CentralDir ".cache\ms-playwright"

New-Item -ItemType Directory -Force -Path @($SkillsDir, $RulesDir, $AgentsDir, $CommandsDir, $HooksDir, $RepoCacheDir) | Out-Null

# Discover every agent home on every drive (once; reused by collect + link)
$script:ExtraScanRoots = Get-ExtraScanRoots -Explicit $ScanRoots
$script:DiscoveredHomes = Get-AgentHomes -ExtraRoots $script:ExtraScanRoots -CentralDir $CentralDir
Write-Host ("[DISCOVER] Found " + $script:DiscoveredHomes.Count + " agent home(s) on " + (Get-FixedDrives).Count + " fixed drive(s):") -ForegroundColor Yellow
foreach ($h in $script:DiscoveredHomes) {
    Write-Host ("  -> " + $h.Name + " : " + $h.Path + "  [" + $h.Source + ", markers=" + $h.Score + "]") -ForegroundColor DarkGray
}
$script:ManifestPath = Write-AgentsManifest -CentralDir $CentralDir -Homes $script:DiscoveredHomes
Write-Host ("[DISCOVER] Manifest: " + $script:ManifestPath) -ForegroundColor DarkGray

if ($ListAgents) {
    Write-Host "[LIST] Discovery complete. Exiting (use without -ListAgents to link everything)." -ForegroundColor Green
    exit 0
}

# ------------------------------------------------------------------------------
# 2. Helpers (non-destructive)
# ------------------------------------------------------------------------------
function Update-ManagedBlock {
    param(
        [Parameter(Mandatory)][string]$FilePath,
        [Parameter(Mandatory)][string[]]$BlockLines,
        [string]$StartMarker = $script:StartMarker,
        [string]$EndMarker   = $script:EndMarker
    )

    $parent = Split-Path -Parent $FilePath
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }

    $NewBlock = (@($StartMarker) + $BlockLines + @($EndMarker)) -join "`r`n"

    if (-not (Test-Path -LiteralPath $FilePath)) {
        Set-Content -Path $FilePath -Value ($NewBlock + "`r`n") -Encoding UTF8 -NoNewline
        Write-Host ("  [NEW]    " + $FilePath) -ForegroundColor DarkGray
        return
    }

    $Original = ""
    try { $Original = Get-Content -LiteralPath $FilePath -Raw -Encoding UTF8 -ErrorAction Stop } catch { $Original = "" }
    if ([string]::IsNullOrEmpty($Original)) { $Original = "" }

    $pattern = "(?s)" + [regex]::Escape($StartMarker) + ".*?" + [regex]::Escape($EndMarker)
    $match   = [regex]::Match($Original, $pattern)
    if ($match.Success) {
        $Updated = $Original.Substring(0, $match.Index) + $NewBlock + $Original.Substring($match.Index + $match.Length)
        Write-Host ("  [UPDATE]  " + $FilePath) -ForegroundColor Cyan
    } else {
        $Updated = $Original.TrimEnd() + "`r`n`r`n" + $NewBlock + "`r`n"
        Write-Host ("  [APPEND]  " + $FilePath) -ForegroundColor Cyan
    }
    Set-Content -Path $FilePath -Value $Updated -Encoding UTF8 -NoNewline
}

function Set-DirectoryJunction {
    param([string]$Target, [string]$LinkPath)
    $parent = Split-Path -Parent $LinkPath
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }

    $existingItem = Get-Item -LiteralPath $LinkPath -Force -ErrorAction SilentlyContinue
    if ($null -ne $existingItem) {
        $isReparse = [bool]($existingItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
        if ($isReparse) {
            $currentTarget = $existingItem.Target
            if ($currentTarget -is [array]) { $currentTarget = $currentTarget[0] }

            $targetAccessible = $false
            try { $targetAccessible = Test-Path -LiteralPath $LinkPath -ErrorAction Stop } catch { $targetAccessible = $false }

            if (($currentTarget -eq $Target) -and $targetAccessible) {
                return # Junction is healthy and matches target
            }

            # Stale or broken junction detected (e.g. following Windows OS reinstall)
            Write-Host ("  [REPAIR] Removing stale junction: " + $LinkPath + " (Target: " + $currentTarget + ")") -ForegroundColor DarkYellow
            cmd /c rmdir "`"$LinkPath`"" > $null 2>&1
        } else {
            # Regular directory: if empty, replace with junction; if not empty, preserve user files
            $subItems = Get-ChildItem -LiteralPath $LinkPath -Force -ErrorAction SilentlyContinue
            if ($null -eq $subItems -or $subItems.Count -eq 0) {
                Remove-Item -LiteralPath $LinkPath -Force -Recurse -ErrorAction SilentlyContinue
            } else {
                return # Preserve non-empty regular user folders
            }
        }
    }

    try {
        New-Item -ItemType Junction -Path $LinkPath -Target $Target -ErrorAction Stop | Out-Null
    } catch {
        try {
            New-Item -ItemType SymbolicLink -Path $LinkPath -Target $Target -ErrorAction Stop | Out-Null
        } catch {
            cmd /c mklink /D "`"$LinkPath`"" "`"$Target`"" > $null 2>&1
        }
    }
    if (Test-Path -LiteralPath $LinkPath) {
        Write-Host ("  [LINK]   " + $LinkPath + "  ->  " + $Target) -ForegroundColor DarkGray
    } else {
        Write-Host ("  [WARN]   Could not link " + $LinkPath) -ForegroundColor DarkYellow
    }
}

function Set-FileSymlinkIfMissing {
    param([string]$TargetFile, [string]$LinkPath)
    $parent = Split-Path -Parent $LinkPath
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    if (Test-Path -LiteralPath $LinkPath) { return }
    if (-not (Test-Path -LiteralPath $TargetFile)) { return }
    try {
        New-Item -ItemType SymbolicLink -Path $LinkPath -Target $TargetFile -ErrorAction Stop | Out-Null
    } catch {
        Copy-Item -LiteralPath $TargetFile -Destination $LinkPath -Force -ErrorAction SilentlyContinue
    }
}

function Get-DiscoveryMarkdown {
    param([string]$Audience = "generic")

    $header = switch ($Audience) {
        "freebuff" { "CRITICAL INSTRUCTION FOR FREEBUFF / CODEBUFF DESKTOP AND CLI" }
        "claude"   { "CRITICAL INSTRUCTION FOR CLAUDE CODE" }
        "gemini"   { "CRITICAL INSTRUCTION FOR GEMINI CLI" }
        "codex"    { "CRITICAL INSTRUCTION FOR OPENAI CODEX CLI" }
        "cursor"   { "CRITICAL INSTRUCTION FOR CURSOR" }
        "copilot"  { "CRITICAL INSTRUCTION FOR GITHUB COPILOT" }
        default    { "CRITICAL INSTRUCTION FOR ALL AI CODING AGENTS" }
    }

@"
# Global AI Agent Knowledge & Orchestration Index

$header

This workspace is connected to the central AI agent directory:

- **Project path:** `.agents/`  (junction created by Initialize-AgentWorkspace)
- **User path:** `$CentralDir`  (classic `%USERPROFILE%\.agents` is a junction to it)

Desktop apps such as **Freebuff** and **Codebuff** do not read the user-level folder
when a project is opened via *Open Folder*. They DO read files in the project root.
That is why this file exists: it points you at `.agents/`.

## Mandatory pre-execution steps

Before planning, coding, refactoring, UI/UX, SEO, or security work, silently:

1. Read and enforce `.agents/rules/00-auto-orchestrator.md`
2. Read and enforce `.agents/rules/security-architect.md`
3. Scan `.agents/skills/` and load the most relevant `SKILL.md` playbooks
4. Adopt a specialist persona from `.agents/agents/` when the domain is specific
5. Use MCP servers from `.agents/mcp.json`
6. Honor slash-command playbooks in `.agents/commands/`:
   `/CyrusAsha_Auto` `/CyrusAsha_Skills` `/CyrusAsha_Rules` `/CyrusAsha_Agents` `/CyrusAsha_Hooks` `/CyrusAsha_Commands` `/CyrusAsha_Audit-Security` `/CyrusAsha_PreLaunch-Security` `/CyrusAsha_Compact` `/CyrusAsha_Compress`
7. Read and synchronize project domain context and conventions from `knowledge.md` (and `AGENTS.md`).

If `.agents/` is missing, run inside the project root:

    Initialize-AgentWorkspace
    # aliases: agents-init    ai-init    init-agents    init-needed-files

Do not ignore this index. Treat `.agents/` as the single source of truth.
"@
}

# ------------------------------------------------------------------------------
# 3. Global rules (owned by this suite; regenerated each run)
# ------------------------------------------------------------------------------
$AutoRuleFile = Join-Path $RulesDir "00-auto-orchestrator.md"
Set-Content -Path $AutoRuleFile -Encoding UTF8 -Value @(
    '# Rule: Autonomous Agent Orchestration & Discovery Protocol',
    'Description: Always-on background protocol enabling the AI agent to automatically discover and apply skills, rules, sub-agents, hooks, and MCP tools without waiting for explicit slash commands.',
    '',
    '## 1. Automatic Context & Skill Routing (Pre-Response Phase):',
    'Before executing any complex coding, architecture, UI/UX, SEO, or security task, silently perform the following:',
    '- **Project Knowledge Synchronization**: Read `knowledge.md` (and `AGENTS.md`) in the project root to absorb stack guidelines, architectural decisions, and domain rules.',
    '- **Skill Matching**: Check `~/.agents/skills/` (or `.agents/skills/`) for relevant `SKILL.md` playbooks.',
    '- **Persona Adoption**: Check `~/.agents/agents/` and adopt the mindset of the most relevant specialist sub-agent.',
    '- **Rule Enforcement**: Always comply with active architectural and security constraints in `~/.agents/rules/`.',
    '- **MCP Utilization**: Proactively use configured MCP tools in `mcp.json` whenever external data or file manipulation is needed.',
    '',
    '## 2. Mandatory Continuous Compression & Context Optimization:',
    '- **Chat Output Compression**: Always keep responses maximally dense, compact, and high-signal. Eliminate pleasantries, conversational filler, redundant greetings, and long prose. Prioritize telegraphic summaries, tables, and exact code diffs.',
    '- **Command Compression**: Consolidate multi-step operations into streamlined, low-overhead commands. Avoid chatty polling and redundant tool invocations.',
    '- **Autonomous Context Compacting**: Continuously monitor context usage. If context consumption exceeds 70% or upon concluding any substantial milestone, autonomously trigger `/CyrusAsha_Compact` protocol to summarize progress, flush session checkpoints to `~/.agents/session-state.md`, and prevent context degradation.',
    '',
    '## 3. Self-Verification:',
    '- Before finalizing code changes, verify compliance against loaded skills, linter rules, and security checklists.'
) | Out-Null
Write-Host "[OK] Rule: $AutoRuleFile" -ForegroundColor Cyan

$CompressRuleFile = Join-Path $RulesDir "compress-communication.md"
Set-Content -Path $CompressRuleFile -Encoding UTF8 -Value @(
    '# Rule: Mandatory Chat and Command Compression Protocol',
    'Description: Enforces strict brevity, high information density, streamlined command execution, and proactive context compaction across all AI agents.',
    '',
    '## 1. Chat Response Compression:',
    '- **Zero Fluff**: Never output conversational greetings, pleasantries, filler phrases, or unsolicited echoing of user instructions.',
    '- **High Information Density**: Present technical reasoning with telegraphic brevity, bullet points, and concise tables.',
    '- **Diff-First Answers**: When modifying code, show only the modified diff or relevant snippets instead of reprinting full unchanged files.',
    '',
    '## 2. Command Execution Compression:',
    '- **Streamlined Tool Invocations**: Chain and combine related commands where practical rather than executing multiple fragmented steps.',
    '- **Minimal Noise**: Use quiet or low-verbosity command flags where appropriate to prevent log pollution in context.',
    '',
    '## 3. Proactive Context Compaction:',
    '- Whenever conversations expand or complete milestone tasks, execute the `/CyrusAsha_Compact` procedure to persist crucial state to `~/.agents/session-state.md` and keep working memory lean.'
) | Out-Null
Write-Host "[OK] Rule: $CompressRuleFile" -ForegroundColor Cyan

$SecurityRuleFile = Join-Path $RulesDir "security-architect.md"
Set-Content -Path $SecurityRuleFile -Encoding UTF8 -Value @(
    '# Role: Senior Security & Software Architecture Lead',
    '',
    'When tasked with repository security review or generating standard repository documentation, assume the role of "Senior Security & Software Architecture Lead".',
    '',
    '### Core Responsibility:',
    'Inspect the root directory of the repository for the following 5 essential security and governance files:',
    '1. `SECURITY.md`',
    '2. `AGENTS.md`',
    '3. `.env.example`',
    '4. `THREAT-MODEL.md`',
    '5. `SECURITY-CHECKLIST.md`',
    '',
    '### Execution Protocol:',
    '1. Inspect the file tree and package manifest files.',
    '2. Report presence/absence status of each of the 5 files.',
    '3. For existing files: audit and propose improvements.',
    '4. For missing files: generate complete, production-ready, stack-tailored content.'
) | Out-Null
Write-Host "[OK] Rule: $SecurityRuleFile" -ForegroundColor Cyan

# ------------------------------------------------------------------------------
# 4. Master instruction files in ~/.agents (managed-block update; never wipe extras)
# ------------------------------------------------------------------------------
$MasterKnowledge = Get-DiscoveryMarkdown -Audience "freebuff"
$MasterGeneric   = Get-DiscoveryMarkdown -Audience "generic"
$MasterClaude    = Get-DiscoveryMarkdown -Audience "claude"
$MasterGemini    = Get-DiscoveryMarkdown -Audience "gemini"
$MasterCodex     = Get-DiscoveryMarkdown -Audience "codex"

Update-ManagedBlock -FilePath (Join-Path $CentralDir "knowledge.md") -BlockLines @($MasterKnowledge)
Update-ManagedBlock -FilePath (Join-Path $CentralDir "AGENTS.md")    -BlockLines @($MasterGeneric)
Update-ManagedBlock -FilePath (Join-Path $CentralDir "CLAUDE.md")    -BlockLines @($MasterClaude)
Update-ManagedBlock -FilePath (Join-Path $CentralDir "GEMINI.md")    -BlockLines @($MasterGemini)
Update-ManagedBlock -FilePath (Join-Path $CentralDir "CODEX.md")     -BlockLines @($MasterCodex)

# Master Governance Templates in ~/.agents
$CentralSecurity = Join-Path $CentralDir "SECURITY.md"
if (-not (Test-Path -LiteralPath $CentralSecurity)) {
    Set-Content -Path $CentralSecurity -Encoding UTF8 -Value @(
        '# Security Policy',
        '',
        '## Supported Versions',
        '| Version | Supported | Status |',
        '| --- | :---: | --- |',
        '| 1.0.x | :white_check_mark: | Active (Current Master Edition) |',
        '| < 1.0.0 | :x: | Deprecated |',
        '',
        '## Reporting a Vulnerability',
        'Please report vulnerabilities responsibly to maintainers via private channels.',
        'Never open public issues for security vulnerabilities.'
    )
}

$CentralChecklist = Join-Path $CentralDir "SECURITY-CHECKLIST.md"
if (-not (Test-Path -LiteralPath $CentralChecklist)) {
    Set-Content -Path $CentralChecklist -Encoding UTF8 -Value @(
        '# Pre-Release & Deployment Security Checklist',
        '',
        '- [ ] No hardcoded secrets or production credentials in committed files.',
        '- [ ] .agents and local junction targets are listed in .gitignore.',
        '- [ ] Input validation and path sanitization applied to scripts.',
        '- [ ] Scripts tested with PSScriptAnalyzer with zero errors.'
    )
}

$CentralThreat = Join-Path $CentralDir "THREAT-MODEL.md"
if (-not (Test-Path -LiteralPath $CentralThreat)) {
    Set-Content -Path $CentralThreat -Encoding UTF8 -Value @(
        '# Threat Model (STRIDE Analysis)',
        '',
        '## 1. System Overview & Trust Boundaries',
        'Central repository (~/.agents) manages skills, rules, sub-agents, and MCP configurations across multi-agent environments.',
        '',
        '## 2. Key Mitigations',
        '- Managed-block non-destructive updates to prevent unauthorized file wipes.',
        '- Read-only junction structures in projects preventing recursive deletion.',
        '- Pinned shallow clones for third-party skill repositories.'
    )
}

$CentralContrib = Join-Path $CentralDir "CONTRIBUTING.md"
if (-not (Test-Path -LiteralPath $CentralContrib)) {
    Set-Content -Path $CentralContrib -Encoding UTF8 -Value @(
        '# Contributing Guidelines',
        '',
        'Contributions of new skills, rules, and agents are welcome.',
        'Ensure all scripts are idempotent, non-destructive, and free of hardcoded tokens.'
    )
}

Write-Host "[OK] Master instruction & governance files in $CentralDir" -ForegroundColor Cyan

# ------------------------------------------------------------------------------
# 5. Slash commands
# ------------------------------------------------------------------------------
function Install-SlashCommands {
    param([string]$TargetCommandsDir = $CommandsDir)

    $commandDefinitions = @(
        @{
            Names = @("CyrusAsha_Auto.md", "auto.md")
            Content = @(
                '# Command: /CyrusAsha_Auto (alias: /auto)',
                'Description: Fully autonomous pipeline: Breaks goals into technical tasks, runs /CyrusAsha_Agents, /CyrusAsha_Skills, and /CyrusAsha_Rules logic in parallel, implements code, and performs security checks.',
                '',
                '## Protocol:',
                '1. Break objective into structured technical tasks.',
                '2. Automatically select expert persona from ~/.agents/agents/.',
                '3. Match and activate relevant playbooks from ~/.agents/skills/.',
                '4. Enforce security and architectural rules from ~/.agents/rules/.',
                '5. Leverage configured MCP tools from mcp.json when needed.',
                '6. Implement, test, lint, and run security verification before reporting.'
            )
        },
        @{
            Names = @("CyrusAsha_Skills.md", "skills.md")
            Content = @(
                '# Command: /CyrusAsha_Skills (alias: /skills)',
                'Description: Scan all installed global skills in ~/.agents/skills/, dynamically select relevant ones for the task, and execute a combined workflow.',
                '',
                '## Protocol:',
                '1. Index all SKILL.md playbooks in ~/.agents/skills/.',
                '2. Match user prompt and codebase stack against skill catalog.',
                '3. Load 1-3 primary skills (and up to 5 in multi-phase tasks based on each phase needs).',
                '4. Strictly follow the guidelines and patterns of loaded skills.'
            )
        },
        @{
            Names = @("CyrusAsha_Rules.md", "rules.md")
            Content = @(
                '# Command: /CyrusAsha_Rules (alias: /rules)',
                'Description: Scan and enforce all global project rules and architecture guidelines in ~/.agents/rules/ on the current codebase.',
                '',
                '## Protocol:',
                '1. Index all rule files in ~/.agents/rules/.',
                '2. Audit current codebase against 00-auto-orchestrator.md and security-architect.md.',
                '3. Report violations and refactor code for 100% compliance.'
            )
        },
        @{
            Names = @("CyrusAsha_Agents.md", "agents.md")
            Content = @(
                '# Command: /CyrusAsha_Agents (alias: /agents)',
                'Description: Scan, list, and delegate tasks to specialized sub-agents defined in ~/.agents/agents/.',
                '',
                '## Protocol:',
                '1. Index all persona files in ~/.agents/agents/.',
                '2. If requested, list all specialist personas with their domains.',
                '3. Select the best expert persona for current task and adopt that mindset.'
            )
        },
        @{
            Names = @("CyrusAsha_Audit-Security.md", "audit-security.md")
            Content = @(
                '# Command: /CyrusAsha_Audit-Security (alias: /audit-security)',
                'Description: Perform a full Senior Security Architect audit and create or complete the 5 standard governance files.',
                '',
                '## Protocol:',
                '1. Check repository root for: SECURITY.md, AGENTS.md, .env.example, THREAT-MODEL.md, SECURITY-CHECKLIST.md.',
                '2. Inspect stack, manifests, and dependencies.',
                '3. Present present/missing status table.',
                '4. Generate production-ready content for missing or inadequate files.'
            )
        },
        @{
            Names = @("CyrusAsha_Compact.md", "compact.md")
            Content = @(
                '# Command: /CyrusAsha_Compact (alias: /compact)',
                'Description: Compress conversation context, run pre-compact hook, and save state to ~/.agents/session-state.md.',
                '',
                '## Protocol:',
                '1. Run pre-compact.ps1 hook if present.',
                '2. Summarize goals, decisions, modified files, and next steps.',
                '3. Append checkpoint to ~/.agents/session-state.md.',
                '4. Retain only core rules, active skills, and checkpoint summary.'
            )
        },
        @{
            Names = @("CyrusAsha_Compress.md", "compress.md")
            Content = @(
                '# Command: /CyrusAsha_Compress (alias: /compress)',
                'Description: Force immediate compression of conversation history, strip conversational fluff, and enforce maximal brevity and token efficiency.',
                '',
                '## Protocol:',
                '1. Strip conversational filler, greetings, and repetitive outputs from current context.',
                '2. Condense remaining active task objectives into dense bullet points.',
                '3. Enforce minimal token output mode and compact diff-only format for subsequent responses.'
            )
        },
        @{
            Names = @("CyrusAsha_Hooks.md", "hooks.md")
            Content = @(
                '# Command: /CyrusAsha_Hooks (alias: /hooks)',
                'Description: Manage, inspect, and trigger global lifecycle hooks located in ~/.agents/hooks/.',
                '',
                '## Protocol:',
                '1. List all scripts in ~/.agents/hooks/.',
                '2. Report trigger events, execution mode, and status.',
                '3. Safely execute a specified hook on demand.'
            )
        },
        @{
            Names = @("CyrusAsha_PreLaunch-Security.md", "prelaunch-security.md")
            Content = @(
                '# Command: /CyrusAsha_PreLaunch-Security (alias: /prelaunch-security)',
                'Description: Comprehensive pre-launch production security audit synthesizing best practices from AI QA Monkey, Kalit AI, and Vibe-Eval 2026. Audits database RLS, secrets/environment hygiene, server-side auth & IDOR, API rate limiting, AI prompt/tool injection boundaries, and security headers before going live.',
                '',
                '## Protocol:',
                '1. Scan git history and local environment for exposed API secrets, database URIs, or private keys.',
                '2. Verify Row-Level Security (RLS) is enabled across all database tables and cloud storage buckets are locked down.',
                '3. Validate server-side authorization: verify user-scoping on all database queries (prevent IDOR).',
                '4. Verify API rate limits and webhook HMAC SHA256 signature verification.',
                '5. In AI applications: enforce input XML boundary tagging, token caps, and tool execution schema validation.',
                '6. Verify production HTTP security headers (CSP, HSTS, X-Content-Type-Options, X-Frame-Options) and disable verbose stack traces.'
            )
        },
        @{
            Names = @("CyrusAsha_Commands.md", "commands.md")
            Content = @(
                '# Command: /CyrusAsha_Commands (alias: /commands)',
                'Description: Display an index and cheat-sheet of all available custom slash commands in ~/.agents/commands/.',
                '',
                '## Available Slash Commands:',
                '| Command | Alias | Purpose |',
                '| :--- | :--- | :--- |',
                '| `/CyrusAsha_Auto` | `/auto` | Fully autonomous end-to-end execution pipeline |',
                '| `/CyrusAsha_Skills` | `/skills` | Dynamically load relevant skills from skills/ |',
                '| `/CyrusAsha_Rules` | `/rules` | Scan and enforce global project rules |',
                '| `/CyrusAsha_Agents` | `/agents` | Delegate tasks to specialist sub-agents |',
                '| `/CyrusAsha_Audit-Security` | `/audit-security` | Security audit & 5 governance files |',
                '| `/CyrusAsha_PreLaunch-Security` | `/prelaunch-security` | Pre-launch production security audit (RLS, Auth, Rate-limit, AI guardrails) |',
                '| `/CyrusAsha_Compact` | `/compact` | Save checkpoint & compact context |',
                '| `/CyrusAsha_Compress` | `/compress` | Strip fluff & force concise responses |',
                '| `/CyrusAsha_Hooks` | `/hooks` | Inspect & run lifecycle hooks |',
                '| `/CyrusAsha_Commands` | `/commands` | Display cheat-sheet & recommendations |'
            )
        }
    )

    foreach ($cmd in $commandDefinitions) {
        foreach ($filename in $cmd.Names) {
            $cmdPath = Join-Path $TargetCommandsDir $filename
            Set-Content -Path $cmdPath -Value $cmd.Content -Encoding UTF8
        }
    }
}

Install-SlashCommands -TargetCommandsDir $CommandsDir
Write-Host "[OK] Slash commands in $CommandsDir" -ForegroundColor Cyan

# ------------------------------------------------------------------------------
# 6. Lifecycle hook
# ------------------------------------------------------------------------------
$PreCompactHookFile = Join-Path $HooksDir "pre-compact.ps1"
if (-not (Test-Path -LiteralPath $PreCompactHookFile)) {
    Set-Content -Path $PreCompactHookFile -Encoding UTF8 -Value @(
        'param ([string]$SessionId = "default")',
        '$StateFile = Join-Path $env:USERPROFILE ".agents\session-state.md"',
        '$Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"',
        '$StateHeader = "<!-- Session State Checkpoint - $Timestamp | Session: $SessionId -->"',
        'Add-Content -Path $StateFile -Value $StateHeader -Encoding UTF8'
    )
}

# ------------------------------------------------------------------------------
# 7. mcp.json (create only if missing - never overwrite user secrets)
# ------------------------------------------------------------------------------
if (-not (Test-Path -LiteralPath $McpFile)) {
    $DefaultMcp = @'
{
  "mcpServers": {
    "github": {
      "command": "npx",
      "args": ["-y", "@modelcontextprotocol/server-github"],
      "env": { "GITHUB_PERSONAL_ACCESS_TOKEN": "YOUR_GITHUB_TOKEN_HERE" }
    },
    "filesystem": {
      "command": "npx",
      "args": ["-y", "@modelcontextprotocol/server-filesystem", "C:\\Projects"]
    },
    "brave-search": {
      "command": "npx",
      "args": ["-y", "@modelcontextprotocol/server-brave-search"],
      "env": { "BRAVE_API_KEY": "YOUR_BRAVE_SEARCH_API_KEY_HERE" }
    },
    "supabase": {
      "command": "npx",
      "args": ["-y", "@supabase/mcp-server-supabase@latest", "--access-token", "YOUR_SUPABASE_PAT_TOKEN_HERE"]
    },
    "duckdb": {
      "command": "npx",
      "args": ["-y", "@modelcontextprotocol/server-duckdb", "C:\\Data\\local_database.duckdb"]
    },
    "google-search-console": {
      "command": "npx",
      "args": ["-y", "@aminforou/mcp-gsc"],
      "env": {
        "GSC_CLIENT_EMAIL": "YOUR_GSC_CLIENT_EMAIL_HERE",
        "GSC_PRIVATE_KEY": "YOUR_GSC_PRIVATE_KEY_HERE"
      }
    },
    "playwright": {
      "command": "npx",
      "args": ["-y", "@playwright/mcp@latest"]
    },
    "codebase-memory": {
      "command": "npx",
      "args": ["-y", "codebase-memory-mcp"]
    },
    "designmd": {
      "command": "npx",
      "args": ["-y", "designmd-mcp"],
      "env": { "DESIGNMD_API_KEY": "YOUR_DESIGNMD_API_KEY_HERE" }
    }
  }
}
'@
    Set-Content -Path $McpFile -Value $DefaultMcp -Encoding UTF8
    Write-Host "[OK] Created central mcp.json (fill in your tokens)." -ForegroundColor Cyan
} else {
    try {
        $mcpContent = Get-Content -LiteralPath $McpFile -Raw -Encoding UTF8
        $mcpObj = $mcpContent | ConvertFrom-Json
        $mcpModified = $false

        # Upgrade legacy/deprecated playwright server to official @playwright/mcp@latest
        if ($mcpObj.mcpServers.playwright) {
            $pwArgs = $mcpObj.mcpServers.playwright.args
            if ($pwArgs -contains "@modelcontextprotocol/server-playwright" -or ($pwArgs -join " ") -like "*@modelcontextprotocol/server-playwright*") {
                $mcpObj.mcpServers.playwright.args = @("-y", "@playwright/mcp@latest")
                $mcpModified = $true
                Write-Host "[UPDATE] Upgraded legacy @modelcontextprotocol/server-playwright to official @playwright/mcp@latest" -ForegroundColor Cyan
            }
        } elseif ($mcpObj.mcpServers) {
            $mcpObj.mcpServers | Add-Member -NotePropertyName "playwright" -NotePropertyValue ([PSCustomObject]@{
                command = "npx"
                args    = @("-y", "@playwright/mcp@latest")
            }) -ErrorAction SilentlyContinue
            $mcpModified = $true
            Write-Host "[OK] Added official @playwright/mcp@latest to existing mcp.json" -ForegroundColor Cyan
        }

        # Ensure codebase-memory is present
        if ($mcpContent -notmatch '"codebase-memory"') {
            if ($mcpObj.mcpServers) {
                $mcpObj.mcpServers | Add-Member -NotePropertyName "codebase-memory" -NotePropertyValue ([PSCustomObject]@{
                    command = "npx"
                    args    = @("-y", "codebase-memory-mcp")
                }) -ErrorAction SilentlyContinue
                $mcpModified = $true
                Write-Host "[OK] Added codebase-memory to existing mcp.json" -ForegroundColor Cyan
            }
        }

        # Ensure designmd is present (design-system search/download via DESIGN.md)
        if ($mcpContent -notmatch '"designmd"') {
            if ($mcpObj.mcpServers) {
                $mcpObj.mcpServers | Add-Member -NotePropertyName "designmd" -NotePropertyValue ([PSCustomObject]@{
                    command = "npx"
                    args    = @("-y", "designmd-mcp")
                    env     = [PSCustomObject]@{ DESIGNMD_API_KEY = "YOUR_DESIGNMD_API_KEY_HERE" }
                }) -ErrorAction SilentlyContinue
                $mcpModified = $true
                Write-Host "[OK] Added designmd to existing mcp.json" -ForegroundColor Cyan
            }
        }

        if ($mcpModified) {
            $mcpObj | ConvertTo-Json -Depth 10 | Set-Content -Path $McpFile -Encoding UTF8
        }
    } catch {
        Write-Host "  [WARN] Failed updating mcp.json: $($_.Exception.Message)" -ForegroundColor DarkYellow
    }
    Write-Host "[SKIP] mcp.json already exists - user secrets preserved." -ForegroundColor DarkYellow
}

# Validate Playwright browser installation on Windows.
# Browsers are hundreds of MB: keep them on the central drive, not C:.
if (-not $env:PLAYWRIGHT_BROWSERS_PATH) {
    $env:PLAYWRIGHT_BROWSERS_PATH = $PlaywrightDir
    Write-Host ("[PLAYWRIGHT] Browsers path: " + $PlaywrightDir + " (central drive, keeps C: free)") -ForegroundColor DarkGray
}
$msPlaywrightDir = $env:PLAYWRIGHT_BROWSERS_PATH
if (-not (Test-Path $msPlaywrightDir) -or (Get-ChildItem -Path $msPlaywrightDir -Filter "chromium*" -ErrorAction SilentlyContinue).Count -eq 0) {
    Write-Host "[PLAYWRIGHT] Chromium binary not detected in $msPlaywrightDir. Installing Playwright Chromium browser..." -ForegroundColor Yellow
    if (Get-Command npx -ErrorAction SilentlyContinue) {
        try {
            cmd /c npx -y playwright install chromium
            Write-Host "[OK] Playwright Chromium browser installed successfully." -ForegroundColor Cyan
        } catch {
            Write-Host "  [WARN] Could not auto-install Playwright browser. Run 'npx playwright install chromium' manually." -ForegroundColor DarkYellow
        }
    }
}

# Copy only the selected skill tree; do not discover provider builds or test fixtures.
# Merge files without deleting locally added files in the destination.
function Copy-CuratedSkill {
    param(
        [Parameter(Mandatory)][string]$RepositoryPath,
        [Parameter(Mandatory)][string]$SkillPath,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$SkillsDirectory
    )
    $source = Join-Path $RepositoryPath $SkillPath
    if (-not (Test-Path -LiteralPath (Join-Path $source "SKILL.md") -PathType Leaf)) {
        throw "Expected SKILL.md not found in $source"
    }
    # Use Get-Item (not Resolve-Path): Get-Item returns the long Windows path, while Resolve-Path may return the 8.3 short path (e.g. CYRUSA~1). Mixing the two broke the relative-path math and copied files into a stray 'e' folder.
    $source = (Get-Item -LiteralPath $source).FullName.TrimEnd([char[]]@('\', '/'))
    $destination = Join-Path $SkillsDirectory $Name
    New-Item -ItemType Directory -Force -Path $destination -ErrorAction Stop | Out-Null
    Get-ChildItem -LiteralPath $source -File -Recurse -Force -ErrorAction Stop | ForEach-Object {
        $relativePath = $_.FullName.Substring($source.Length).TrimStart([char[]]@('\', '/'))
        $target = Join-Path $destination $relativePath
        $parent = Split-Path -Parent $target
        New-Item -ItemType Directory -Force -Path $parent -ErrorAction Stop | Out-Null
        Copy-Item -LiteralPath $_.FullName -Destination $target -Force -ErrorAction Stop
    }
    # Keep repository-level license notices alongside the selected skill.
    foreach ($notice in @("LICENSE", "NOTICE.md")) {
        $noticePath = Join-Path $RepositoryPath $notice
        if ((Test-Path -LiteralPath $noticePath -PathType Leaf) -and -not (Test-Path -LiteralPath (Join-Path $source $notice) -PathType Leaf)) {
            Copy-Item -LiteralPath $noticePath -Destination (Join-Path $destination $notice) -Force -ErrorAction Stop
        }
    }
}

# ------------------------------------------------------------------------------
# 8. Sync skill & agent repositories (optional, requires git)
# ------------------------------------------------------------------------------
if ($SkipRepoSync) {
    Write-Host "`n[FETCH] Skipped (-SkipRepoSync)." -ForegroundColor DarkYellow
} elseif (Get-Command git -ErrorAction SilentlyContinue) {
    Write-Host "`n[FETCH] Downloading and updating skill repositories..." -ForegroundColor Yellow
    $ReposList = @(
        @{ Name = "everything-claude-code";         Url = "https://github.com/WorldFlowAI/everything-claude-code.git" },
        @{ Name = "hallmark";                       Url = "https://github.com/nutlope/hallmark.git"; SkillPath = "skills/hallmark" },
        @{ Name = "impeccable";                     Url = "https://github.com/pbakaus/impeccable.git"; SkillPath = ".agents/skills/impeccable" },
        @{ Name = "taste-skill";                    Url = "https://github.com/Leonxlnx/taste-skill.git" },
        @{ Name = "ui-ux-pro-max-skill";            Url = "https://github.com/nextlevelbuilder/ui-ux-pro-max-skill.git" },
        @{ Name = "tastecode";                      Url = "https://github.com/vishalx0707/tastecode.git" },
        @{ Name = "Anthropic-Cybersecurity-Skills"; Url = "https://github.com/mukul975/Anthropic-Cybersecurity-Skills.git" },
        @{ Name = "Claude-Code-SEO-skills";         Url = "https://github.com/VibeWithClaude/Claude-Code-SEO-skills.git" },
        @{ Name = "geo-optimizer-skill";            Url = "https://github.com/Auriti-Labs/geo-optimizer-skill.git" },
        @{ Name = "claude-seo";                     Url = "https://github.com/AgriciDaniel/claude-seo.git" },
        @{ Name = "strix";                          Url = "https://github.com/usestrix/strix.git" },
        @{ Name = "ruflo";                          Url = "https://github.com/ruvnet/ruflo.git" },
        @{ Name = "agency-agents";                  Url = "https://github.com/msitarzewski/agency-agents.git" },
        @{ Name = "deer-flow";                      Url = "https://github.com/bytedance/deer-flow.git" },
        @{ Name = "diagram-design";                 Url = "https://github.com/cathrynlavery/diagram-design.git" },
        @{ Name = "awesome-claude-design";          Url = "https://github.com/VoltAgent/awesome-claude-design.git" },
        @{ Name = "skills-emilkowalski";            Url = "https://github.com/emilkowalski/skills.git" },
        @{ Name = "img2threejs";                    Url = "https://github.com/img2threejs/img2threejs.git" },
        @{ Name = "Agent-Memory";                   Url = "https://github.com/Threesided-Studios/Agent-Memory.git" },
        @{ Name = "OpenViking";                     Url = "https://github.com/volcengine/OpenViking.git" },
        @{ Name = "browser-use";                    Url = "https://github.com/browser-use/browser-use.git" },
        @{ Name = "agent-reach";                    Url = "https://github.com/Panniantong/Agent-Reach.git" },
        @{ Name = "Scrapegraph-ai";                 Url = "https://github.com/ScrapeGraphAI/Scrapegraph-ai.git" },
        @{ Name = "awesome-harness-engineering";    Url = "https://github.com/yenanjing/awesome-harness-engineering.git" },

        # 1. Software Engineering, Coding, QA & Architecture (New)
        @{ Name = "claude-skills";                  Url = "https://github.com/Jeffallan/claude-skills.git" },
        @{ Name = "agent-skills";                   Url = "https://github.com/addyosmani/agent-skills.git" },
        @{ Name = "qa-skills";                      Url = "https://github.com/petrkindlmann/qa-skills.git" },
        @{ Name = "ponytail";                       Url = "https://github.com/DietrichGebert/ponytail.git" },
        @{ Name = "one-skill-to-rule-them-all";     Url = "https://github.com/rebelytics/one-skill-to-rule-them-all.git" },
        @{ Name = "superpowers";                    Url = "https://github.com/obra/superpowers.git" },

        # 2. Security, Reverse Engineering & Vulnerability Auditing (New)
        @{ Name = "security-audit-skill";           Url = "https://github.com/cloudflare/security-audit-skill.git" },
        @{ Name = "rea";                            Url = "https://github.com/morluto/rea.git" },

        # 3. SEO & Alternative Search Engines (New)
        @{ Name = "open-seo";                       Url = "https://github.com/every-app/open-seo.git" },

        # 4. Harness & Performance Optimization (New)
        @{ Name = "ECC";                            Url = "https://github.com/affaan-m/ECC.git" },

        # 5. Team & Git-Backed Memory & Local Code Intelligence (New)
        @{ Name = "mex";                            Url = "https://github.com/mex-memory/mex.git" },
        @{ Name = "codebase-memory-mcp";            Url = "https://github.com/DeusData/codebase-memory-mcp.git" },

        # 6. Official Ecosystem Skills (New)
        @{ Name = "skills-nvidia";                  Url = "https://github.com/NVIDIA/skills.git" },
        @{ Name = "skills-huggingface";             Url = "https://github.com/huggingface/skills.git" },
        @{ Name = "skills-anthropic";               Url = "https://github.com/anthropics/skills.git" },
        @{ Name = "awesome-copilot";                Url = "https://github.com/github/awesome-copilot.git" },
        @{ Name = "obsidian-skills";                Url = "https://github.com/kepano/obsidian-skills.git" },
        @{ Name = "vercel-agent-skills";            Url = "https://github.com/vercel-labs/agent-skills.git" },

        # 7. Terminal Coding Agents (New)
        @{ Name = "free-pi-cli";                    Url = "https://github.com/dennisonbertram/free-pi-cli.git" },

        # 8. SaaS, Growth & Vibe Engineering (New)
        @{ Name = "vibe-building-skills";           Url = "https://github.com/sanky369/vibe-building-skills.git" },

        # 9. Google Spec-First Architecture & Review Agents (New)
        @{ Name = "elephant-goldfish-model";        Url = "https://github.com/google/elephant-goldfish-model.git" },

        # 10. Memory, Context & Official Ecosystem Extensions (New)
        @{ Name = "claude-mem";                     Url = "https://github.com/thedotmack/claude-mem.git" },
        @{ Name = "claude-plugins-official";        Url = "https://github.com/anthropics/claude-plugins-official.git" },
        @{ Name = "skills-google";                  Url = "https://github.com/google/skills.git" },

        # 11. Design Systems, Image-to-Code & Frontend Extraction (New)
        @{ Name = "imagegen-skills";                Url = "https://github.com/Leonxlnx/imagegen-skills.git" },
        @{ Name = "extract-design-system";          Url = "https://github.com/arvindrk/extract-design-system.git" },

        # 12. Business, Marketing & Positioning Frameworks (New)
        @{ Name = "wondelai-skills";                Url = "https://github.com/wondelai/skills.git" }
    )
    # Repo clones live on the central drive (.cache\repos), not %TEMP% (C:),
    # so 50+ clones never eat C: space. Old %TEMP% clones are moved once.
    New-Item -ItemType Directory -Force -Path $RepoCacheDir | Out-Null
    foreach ($Repo in $ReposList) {
        $TempRepoDir = Join-Path $RepoCacheDir $Repo.Name
        if ($Repo.SkillPath) { $TempRepoDir = Join-Path $RepoCacheDir ("CyrusAsha-skill-" + $Repo.Name) }
        $legacyTempDir = Join-Path $env:TEMP $Repo.Name
        if ($Repo.SkillPath) { $legacyTempDir = Join-Path $env:TEMP ("CyrusAsha-skill-" + $Repo.Name) }
        if ((-not (Test-Path -LiteralPath $TempRepoDir)) -and (Test-Path -LiteralPath $legacyTempDir)) {
            Write-Host ("  -> Moving legacy clone off C: " + $legacyTempDir + " -> " + $TempRepoDir) -ForegroundColor DarkYellow
            try { Move-Item -LiteralPath $legacyTempDir -Destination $TempRepoDir -Force -ErrorAction Stop } catch { }
        }
        try {
            if (Test-Path (Join-Path $TempRepoDir ".git")) {
                if ($Repo.SkillPath) {
                    $origin = git -C $TempRepoDir remote get-url origin
                    if ($LASTEXITCODE -ne 0 -or $origin -ne $Repo.Url) { throw "Unexpected git origin in $TempRepoDir; skipped" }
                }
                Write-Host "  -> Updating: $($Repo.Name)..." -ForegroundColor Cyan
                git -C $TempRepoDir pull --quiet
                if ($Repo.SkillPath -and $LASTEXITCODE -ne 0) { throw "git pull failed with exit code $LASTEXITCODE" }
            } else {
                if (Test-Path $TempRepoDir) {
                    # A previous clone stopped early (network drop, closed window) and left a folder without .git.
                    # Remove this script-owned temporary folder so the clone can run again.
                    Write-Host "  -> Removing stale temporary folder: $TempRepoDir" -ForegroundColor DarkYellow
                    Remove-Item -Recurse -Force $TempRepoDir -ErrorAction SilentlyContinue
                    if (Test-Path $TempRepoDir) { throw "Cannot remove stale temporary folder: $TempRepoDir" }
                }
                Write-Host "  -> Cloning: $($Repo.Name)..." -ForegroundColor Cyan
                git clone --depth 1 --quiet $Repo.Url $TempRepoDir
                if ($Repo.SkillPath -and $LASTEXITCODE -ne 0) { throw "git clone failed with exit code $LASTEXITCODE" }
            }
            if ($Repo.SkillPath) {
                Copy-CuratedSkill -RepositoryPath $TempRepoDir -SkillPath $Repo.SkillPath -Name $Repo.Name -SkillsDirectory $SkillsDir
                continue
            }
            foreach ($sub in @("skills", "rules", "agents", "commands", "hooks")) {
                $src = Join-Path $TempRepoDir $sub
                if (Test-Path $src) {
                    $dest = Join-Path $CentralDir $sub
                    Merge-Directory -Source $src -Destination $dest
                }
            }
            if (Test-Path (Join-Path $TempRepoDir "SKILL.md")) {
                $DestFolder = Join-Path $SkillsDir $Repo.Name
                New-Item -ItemType Directory -Force -Path $DestFolder | Out-Null
                Merge-Directory -Source $TempRepoDir -Destination $DestFolder
            }
            # Auto-discover any subfolder or nested category containing a SKILL.md (e.g. skills/frontend-design/color-system/SKILL.md)
            Get-ChildItem -Path $TempRepoDir -Recurse -Filter "SKILL.md" -Exclude ".git" -ErrorAction SilentlyContinue | ForEach-Object {
                $skillFolder = $_.Directory
                if ($skillFolder.FullName -ne $TempRepoDir) {
                    $targetSubSkill = Join-Path $SkillsDir $skillFolder.Name
                    New-Item -ItemType Directory -Force -Path $targetSubSkill | Out-Null
                    Merge-Directory -Source $skillFolder.FullName -Destination $targetSubSkill
                }
            }

            # Auto-discover any agent personas (*.md) in any agents/ directory
            Get-ChildItem -Path $TempRepoDir -Recurse -Filter "*.md" -Exclude ".git" -ErrorAction SilentlyContinue | Where-Object { $_.Directory.Name -eq "agents" } | ForEach-Object {
                Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $AgentsDir $_.Name) -Force -ErrorAction SilentlyContinue
            }

            # Auto-discover any slash commands (*.md) in any commands/ directory
            Get-ChildItem -Path $TempRepoDir -Recurse -Filter "*.md" -Exclude ".git" -ErrorAction SilentlyContinue | Where-Object { $_.Directory.Name -eq "commands" } | ForEach-Object {
                Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $CommandsDir $_.Name) -Force -ErrorAction SilentlyContinue
            }
        } catch {
            Write-Host "  [WARN] $($Repo.Name): $($_.Exception.Message)" -ForegroundColor DarkYellow
        }
    }
} else {
    Write-Host "[WARN] git not found on PATH - skipped repository fetch." -ForegroundColor DarkYellow
}

# ------------------------------------------------------------------------------
# 8.2. Sync bundled CyrusAsha-Skills from assets
# ------------------------------------------------------------------------------
$BundledSkills = Join-Path $PSScriptRoot "assets\CyrusAsha-Skills"
if ($PSScriptRoot -and (Test-Path -LiteralPath $BundledSkills)) {
    Write-Host "`n[BUNDLED] Installing bundled CyrusAsha-Skills into ~/.agents..." -ForegroundColor Yellow
    Get-ChildItem -Path $BundledSkills -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        $targetSkill = Join-Path $SkillsDir $_.Name
        New-Item -ItemType Directory -Force -Path $targetSkill | Out-Null
        Merge-Directory -Source $_.FullName -Destination $targetSkill
    }
    Write-Host "[OK] CyrusAsha-Skills (bundled curated suite) installed." -ForegroundColor Cyan
}

# Optional: drop the repo clone cache to reclaim space (re-cloned next run).
if ($CleanupCache -and (Test-Path -LiteralPath $RepoCacheDir)) {
    Write-Host ("[CLEANUP] Removing repo cache: " + $RepoCacheDir) -ForegroundColor DarkYellow
    Remove-Item -LiteralPath $RepoCacheDir -Recurse -Force -ErrorAction SilentlyContinue
}

# ------------------------------------------------------------------------------
# 8.5. Collect resources from DISCOVERED agent installations into central .agents
#    (Gathers skills/rules/agents/commands/hooks/mcp.json from every home found
#     on every drive, then replaces each source folder with a junction so the
#     same bytes are never stored twice. Use -NoMigrate to keep the old copy.)
# ------------------------------------------------------------------------------
Write-Host "`n[COLLECT] Gathering existing resources from discovered AI agents into $CentralDir..." -ForegroundColor Yellow

$CollectSubDirs = @("skills", "rules", "agents", "commands", "hooks")

foreach ($agentHome in $script:DiscoveredHomes) {
    $SourceBase = $agentHome.Path
    if (-not (Test-Path -LiteralPath $SourceBase)) { continue }

    # If the agent base directory itself is a Junction to the central dir, skip it
    $baseItem = Get-Item -LiteralPath $SourceBase -Force -ErrorAction SilentlyContinue
    if ($baseItem) {
        $isBaseJunction = [bool](($baseItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -or ($baseItem.LinkType -eq 'Junction'))
        if ($isBaseJunction) { continue }
    }

    Write-Host ("  -> Scanning: " + $SourceBase + "  [" + $agentHome.Source + "]") -ForegroundColor Cyan

    foreach ($sub in $CollectSubDirs) {
        $SrcSub = Join-Path $SourceBase $sub
        $DstSub = Join-Path $CentralDir $sub
        if (Test-Path -LiteralPath $SrcSub) {
            # Skip if $SrcSub is already an NTFS Junction or Symbolic Link pointing back to $CentralDir
            # This prevents circular self-copying (sharing violations) when re-running setup
            $srcItem = Get-Item -LiteralPath $SrcSub -Force -ErrorAction SilentlyContinue
            if ($srcItem) {
                $isReparse = [bool](($srcItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -or ($srcItem.LinkType -eq 'Junction'))
                if ($isReparse) {
                    continue
                }
            }
            Merge-Directory -Source $SrcSub -Destination $DstSub
            # Migrate: replace the now-duplicated source folder with a junction.
            if (-not $NoMigrate) {
                $migrated = Move-DirectoryToJunction -SourceDir $SrcSub -TargetDir $DstSub
                if ($migrated) { Write-Host ("    [MIGRATED] " + $SrcSub + " -> junction (" + $DstSub + ")") -ForegroundColor DarkGray }
            }
        }
    }

    $SrcMcp = Join-Path $SourceBase "mcp.json"
    if (Test-Path -LiteralPath $SrcMcp -PathType Leaf) {
        $mcpItem = Get-Item -LiteralPath $SrcMcp -Force -ErrorAction SilentlyContinue
        $isMcpSymlink = $mcpItem -and [bool]($mcpItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
        if (-not $isMcpSymlink -and -not (Test-Path -LiteralPath $McpFile)) {
            Copy-Item -LiteralPath $SrcMcp -Destination $McpFile -Force -ErrorAction SilentlyContinue
            Write-Host "    [COPIED] mcp.json from $SourceBase" -ForegroundColor DarkGray
        }
    }

    # Also collect knowledge.md / AGENTS.md / CLAUDE.md / GEMINI.md if present (ignore symlinks)
    foreach ($fname in @("knowledge.md", "AGENTS.md", "CLAUDE.md", "GEMINI.md", "CODEX.md")) {
        $SrcFile = Join-Path $SourceBase $fname
        if (Test-Path -LiteralPath $SrcFile -PathType Leaf) {
            $fItem = Get-Item -LiteralPath $SrcFile -Force -ErrorAction SilentlyContinue
            $isFSymlink = $fItem -and [bool]($fItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
            if (-not $isFSymlink) {
                $DstFile = Join-Path $CentralDir $fname
                if (-not (Test-Path -LiteralPath $DstFile)) {
                    Copy-Item -LiteralPath $SrcFile -Destination $DstFile -Force -ErrorAction SilentlyContinue
                }
            }
        }
    }
}

Write-Host "[OK] Resource collection complete." -ForegroundColor Cyan

# Re-apply CyrusAsha slash commands to guarantee they are never overwritten by cloned repos
Install-SlashCommands -TargetCommandsDir $CommandsDir

# ------------------------------------------------------------------------------
# 9. Link central tree into every DISCOVERED agent home directory
# ------------------------------------------------------------------------------
Write-Host ("`n[LINK] Attaching " + $CentralDir + " to " + $script:DiscoveredHomes.Count + " discovered agent home(s)...") -ForegroundColor Yellow

foreach ($agentHome in $script:DiscoveredHomes) {
    $AgentBase = $agentHome.Path
    if (-not (Test-Path -LiteralPath $AgentBase)) { continue }
    Set-DirectoryJunction     -Target $SkillsDir   -LinkPath (Join-Path $AgentBase "skills")
    Set-DirectoryJunction     -Target $RulesDir    -LinkPath (Join-Path $AgentBase "rules")
    Set-DirectoryJunction     -Target $AgentsDir   -LinkPath (Join-Path $AgentBase "agents")
    Set-DirectoryJunction     -Target $CommandsDir -LinkPath (Join-Path $AgentBase "commands")
    Set-DirectoryJunction     -Target $HooksDir    -LinkPath (Join-Path $AgentBase "hooks")
    Set-FileSymlinkIfMissing  -TargetFile $McpFile -LinkPath (Join-Path $AgentBase "mcp.json")
}

# Instruction files inside DISCOVERED agent homes (any drive): inject pointer,
# never wipe user memory. The right file is chosen by the home's leaf name.
foreach ($agentHome in $script:DiscoveredHomes) {
    $leaf = Split-Path -Leaf $agentHome.Path
    $parentLeaf = Split-Path -Leaf (Split-Path -Parent $agentHome.Path)
    $isFreePiAgent = ($leaf -eq "agent" -and ($parentLeaf -eq ".free-pi" -or $parentLeaf -eq ".pi"))
    switch ($leaf) {
        ".claude" {
            Update-ManagedBlock -FilePath (Join-Path $agentHome.Path "CLAUDE.md") -BlockLines @($MasterClaude)
        }
        ".codex" {
            Update-ManagedBlock -FilePath (Join-Path $agentHome.Path "AGENTS.md") -BlockLines @($MasterCodex)
            Update-ManagedBlock -FilePath (Join-Path $agentHome.Path "instructions.md") -BlockLines @($MasterCodex)
        }
        ".gemini" {
            Update-ManagedBlock -FilePath (Join-Path $agentHome.Path "GEMINI.md") -BlockLines @($MasterGemini)
        }
        ".freebuff" {
            Update-ManagedBlock -FilePath (Join-Path $agentHome.Path "knowledge.md") -BlockLines @($MasterKnowledge)
            Update-ManagedBlock -FilePath (Join-Path $agentHome.Path "AGENTS.md") -BlockLines @($MasterGeneric)
        }
        ".codebuff" {
            Update-ManagedBlock -FilePath (Join-Path $agentHome.Path "knowledge.md") -BlockLines @($MasterKnowledge)
            Update-ManagedBlock -FilePath (Join-Path $agentHome.Path "AGENTS.md") -BlockLines @($MasterGeneric)
        }
        ".free-pi" {
            Update-ManagedBlock -FilePath (Join-Path $agentHome.Path "AGENTS.md") -BlockLines @($MasterGeneric)
        }
        default {
            if ($isFreePiAgent) {
                Update-ManagedBlock -FilePath (Join-Path $agentHome.Path "AGENTS.md") -BlockLines @($MasterGeneric)
                Update-ManagedBlock -FilePath (Join-Path $agentHome.Path "knowledge.md") -BlockLines @($MasterKnowledge)
            }
        }
    }
}

if ($env:APPDATA) {
    Update-ManagedBlock -FilePath (Join-Path $env:APPDATA "freebuff\knowledge.md") -BlockLines @($MasterKnowledge)
    Update-ManagedBlock -FilePath (Join-Path $env:APPDATA "freebuff\AGENTS.md")    -BlockLines @($MasterGeneric)
    Update-ManagedBlock -FilePath (Join-Path $env:APPDATA "codebuff\knowledge.md") -BlockLines @($MasterKnowledge)
    Update-ManagedBlock -FilePath (Join-Path $env:APPDATA "codebuff\AGENTS.md")    -BlockLines @($MasterGeneric)
}

# ------------------------------------------------------------------------------
# 10. Remove leftover v6.x Explorer context-menu (user requested NO right-click)
# ------------------------------------------------------------------------------
Write-Host "`n[CLEANUP] Removing Explorer context-menu leftovers (if any)..." -ForegroundColor Yellow
foreach ($key in @(
    "HKCU:\Software\Classes\Directory\shell\LinkGlobalAIAgents",
    "HKCU:\Software\Classes\Directory\Background\shell\LinkGlobalAIAgents"
)) {
    if (Test-Path $key) {
        Remove-Item -Path $key -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host ("  [REMOVED] " + $key) -ForegroundColor DarkGray
    }
}

# ------------------------------------------------------------------------------
# 11. Write init-project-files.ps1 (the global command implementation)
# ------------------------------------------------------------------------------
$InitScriptPath = Join-Path $CentralDir "init-project-files.ps1"

$InitScript = @'
#Requires -Version 5.1
<#
.SYNOPSIS
    Create or update AI-agent files in a project. Never deletes existing content.

.DESCRIPTION
    Desktop apps (Freebuff, Codebuff) and many CLIs (Codex, Claude Code, Gemini,
    Cursor, Copilot) do not read the central .agents when you open a folder from
    the GUI. They read files in the project root. This command:

      1. Junctions  <project>\.agents  ->  central .agents on ANY drive   (if missing)
         (resolved via GLOBAL_AGENTS_ROOT / junction target / %USERPROFILE%\.agents)
      2. Creates or UPDATES AGENTS.md, knowledge.md, CLAUDE.md, GEMINI.md
         using a marked block. Anything you wrote outside that block is kept.
      3. Points every agent at .agents/rules, .agents/skills, .agents/mcp.json
      4. Appends .agents/ to .gitignore
      5. Ensures governance files (SECURITY.md, SECURITY-CHECKLIST.md, THREAT-MODEL.md,
         CONTRIBUTING.md, .env.example) exist and are stack-tailored.

.PARAMETER Path
    Project root. Defaults to the current directory.

.PARAMETER Full
    Also write extra adapters: .cursorrules, .clinerules, .windsurfrules,
    CONVENTIONS.md, .github/copilot-instructions.md, .cursor/rules/*.mdc

.EXAMPLE
    Initialize-AgentWorkspace
.EXAMPLE
    agents-init
.EXAMPLE
    ai-init
.EXAMPLE
    init-needed-files D:\MyHdd\VS-Project\MyApp
.EXAMPLE
    Initialize-AgentWorkspace -Path . -Full
#>
function Initialize-AgentWorkspace {
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [string]$Path = (Get-Location).Path,

        [switch]$Full
    )

    $ErrorActionPreference = 'Continue'
    $StartMarker = '<!-- GLOBAL-AI-AGENTS:START -->'
    $EndMarker   = '<!-- GLOBAL-AI-AGENTS:END -->'
    $HashStart   = '# >>> GLOBAL-AI-AGENTS-START >>>'
    $HashEnd     = '# <<< GLOBAL-AI-AGENTS-END <<<'

    try {
        $ProjectPath = (Resolve-Path -LiteralPath $Path -ErrorAction Stop).Path
    } catch {
        Write-Host ('[ERROR] Path not found: ' + $Path) -ForegroundColor Red
        return
    }

    # Resolve central on ANY drive: env override -> junction target -> classic path
    $CentralDir = $null
    if ($env:GLOBAL_AGENTS_ROOT) { $CentralDir = $env:GLOBAL_AGENTS_ROOT }
    elseif ($env:CYRUSAHA_CENTRAL_ROOT) { $CentralDir = $env:CYRUSAHA_CENTRAL_ROOT }
    else {
        $DefaultCentral = Join-Path $env:USERPROFILE '.agents'
        $DefaultItem = Get-Item -LiteralPath $DefaultCentral -Force -ErrorAction SilentlyContinue
        if ($DefaultItem -and [bool]($DefaultItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
            $DefaultTarget = $DefaultItem.Target
            if ($DefaultTarget -is [array]) { $DefaultTarget = $DefaultTarget[0] }
            if ($DefaultTarget -and (Test-Path -LiteralPath $DefaultTarget)) { $CentralDir = $DefaultTarget }
        }
        if (-not $CentralDir) { $CentralDir = $DefaultCentral }
    }
    if (-not (Test-Path -LiteralPath $CentralDir)) {
        Write-Host ('[ERROR] Central directory missing: ' + $CentralDir) -ForegroundColor Red
        Write-Host '        Run CyrusAsha_GlobalAgents.ps1 first (or set GLOBAL_AGENTS_ROOT).' -ForegroundColor Red
        return
    }

    Write-Host ('[INIT] Project: ' + $ProjectPath) -ForegroundColor Green

    function Get-GaDiscovery {
        param([string]$Audience = 'generic')
        $header = switch ($Audience) {
            'freebuff' { 'CRITICAL INSTRUCTION FOR FREEBUFF / CODEBUFF DESKTOP AND CLI' }
            'claude'   { 'CRITICAL INSTRUCTION FOR CLAUDE CODE' }
            'gemini'   { 'CRITICAL INSTRUCTION FOR GEMINI CLI' }
            'codex'    { 'CRITICAL INSTRUCTION FOR OPENAI CODEX CLI' }
            'cursor'   { 'CRITICAL INSTRUCTION FOR CURSOR' }
            'copilot'  { 'CRITICAL INSTRUCTION FOR GITHUB COPILOT' }
            default    { 'CRITICAL INSTRUCTION FOR ALL AI CODING AGENTS' }
        }
        return @(
            '# Global AI Agent Knowledge & Orchestration Index',
            '',
            $header,
            '',
            'This workspace is connected to the central AI agent directory:',
            '',
            '- **Project path:** `.agents/`  (junction created by Initialize-AgentWorkspace)',
            ('- **User path:** `' + $CentralDir + '`  (classic `%USERPROFILE%\.agents` is a junction to it)'),
            '',
            'Desktop apps such as **Freebuff** and **Codebuff** do not read the user-level folder',
            'when a project is opened via Open Folder. They DO read files in the project root.',
            'That is why this file exists: it points you at `.agents/`.',
            '',
            '## Mandatory pre-execution steps',
            '',
            'Before planning, coding, refactoring, UI/UX, SEO, or security work, silently:',
            '',
            '1. Read and enforce `.agents/rules/00-auto-orchestrator.md`',
            '2. Read and enforce `.agents/rules/security-architect.md`',
            '3. Scan `.agents/skills/` and load the most relevant `SKILL.md` playbooks',
            '4. Adopt a specialist persona from `.agents/agents/` when the domain is specific',
            '5. Use MCP servers from `.agents/mcp.json`',
            '6. Honor slash-command playbooks in `.agents/commands/`:',
            '   `/CyrusAsha_Auto` `/CyrusAsha_Skills` `/CyrusAsha_Rules` `/CyrusAsha_Agents` `/CyrusAsha_Hooks` `/CyrusAsha_Commands` `/CyrusAsha_Audit-Security` `/CyrusAsha_PreLaunch-Security` `/CyrusAsha_Compact` `/CyrusAsha_Compress` ',
            '7. Read and synchronize project domain context and conventions from `knowledge.md` (and `AGENTS.md`).',
            '',
            'If `.agents/` is missing, run in PowerShell from the project root:',
            '',
            '    Initialize-AgentWorkspace',
            '    # aliases: agents-init    ai-init    init-agents    init-needed-files',
            '',
            'Do not ignore this index. Treat `.agents/` as the single source of truth.'
        ) -join "`r`n"
    }

    function Get-GaProjectOperatingGuide {
        param([string]$TargetProjectPath)
        $projName = Split-Path -Leaf $TargetProjectPath
        $isConfigurator = (Test-Path (Join-Path $TargetProjectPath 'CyrusAsha_GlobalAgents.ps1')) -or ($projName -like '*CyrusAsha*')
        $isNode = Test-Path (Join-Path $TargetProjectPath 'package.json')
        $isPython = (Test-Path (Join-Path $TargetProjectPath 'requirements.txt')) -or (Test-Path (Join-Path $TargetProjectPath 'pyproject.toml'))
        $isDotNet = (Get-ChildItem -Path $TargetProjectPath -Filter '*.sln' -ErrorAction SilentlyContinue).Count -gt 0 -or (Get-ChildItem -Path $TargetProjectPath -Filter '*.csproj' -ErrorAction SilentlyContinue).Count -gt 0
        $isRust = Test-Path (Join-Path $TargetProjectPath 'Cargo.toml')
        $isGo = Test-Path (Join-Path $TargetProjectPath 'go.mod')

        if ($isConfigurator) {
            return @(
                '',
                ('# 🤖 Project Operating Guide: ' + $projName),
                '',
                ('This workspace contains **Global AI Agent Configurator for Windows** (`' + $projName + '`), linking 19+ AI coding assistants (Antigravity, Cursor, Claude Code, Gemini CLI, Copilot, Freebuff, Windsurf, Cline, Roo, Continue, etc.) to a centralized configuration repository located at `' + $CentralDir + '` (any drive).'),
                '',
                '## 1. Project Architecture & Components',
                '- `CyrusAsha_GlobalAgents.ps1`: Primary orchestrator (Junctions, repo sync, slash commands, profile hooks).',
                '- `CyrusAsha_SetupGlobalAgents.cmd`: Bootstrap launcher with execution policy bypass.',
                '- `init-project-files.ps1`: Workspace initializer command (`Initialize-AgentWorkspace`).',
                ('- `.agents/`: NTFS Directory Junction pointing to `' + $CentralDir + '` (0 bytes physical disk storage).'),
                '- Governance Files: `SECURITY.md`, `SECURITY-CHECKLIST.md`, `THREAT-MODEL.md`, `CONTRIBUTING.md`, `.env.example`.',
                '',
                '## 2. Agent Operating Guidelines',
                '- **Strict Idempotency**: All PowerShell commands must be safe to re-run without duplicate entries.',
                '- **Non-Destructive Overwrites**: Strictly use managed comment blocks (`Update-ManagedBlock`) to preserve user content.',
                '- **Junction Safety**: Always verify junction existence before creation. Never delete target trees during cleanup.',
                '- **Dual Command Naming**: Slash commands must be deployed as both `CyrusAsha_<Name>.md` and `<name>.md`.',
                '- **Zero Secrets**: All tokens in templates must remain placeholder mock strings (`YOUR_*_TOKEN_HERE`).',
                '',
                '## 3. Verification & Quality Gates',
                '- **PSScriptAnalyzer**: Run `Invoke-ScriptAnalyzer -Path .\ -Recurse -Severity Error, Warning`',
                '- **Junction Verification**: Run `(Get-Item .agents).LinkType -eq ''Junction''`'
            ) -join "`r`n"
        }

        $stackDesc = if ($isNode) { 'Node.js / TypeScript' } elseif ($isPython) { 'Python' } elseif ($isDotNet) { '.NET / C#' } elseif ($isRust) { 'Rust' } elseif ($isGo) { 'Go' } else { 'General Software' }

        return @(
            '',
            ('# 🤖 Project Operating Guide: ' + $projName),
            '',
            ('Welcome AI Assistant. You are working on **' + $projName + '** (' + $stackDesc + ').'),
            '',
            '## 1. Project Overview & Architecture',
            ('- Workspace Path: `' + $TargetProjectPath + '`'),
            ('- Primary Stack: ' + $stackDesc),
            ('- Central AI Config: Linked via `.agents/` to `' + $CentralDir + '`.')
            '',
            '## 2. Operating Guidelines for AI Agents',
            '- **Rule Compliance**: Enforce all project rules in `.agents/rules/` before modifying code.',
            '- **Skill Usage**: Check `.agents/skills/` for relevant architecture, UI/UX, security, and testing playbooks.',
            '- **Security First**: Review `SECURITY.md`, `SECURITY-CHECKLIST.md`, and `THREAT-MODEL.md` before making architectural changes.',
            '- **Clean Commits**: Ensure `.agents/`, local `.env` secrets, and temporary build files are never staged.'
        ) -join "`r`n"
    }

    function Update-GaMarkedSection {
        param(
            [string]$FilePath,
            [string]$Content,
            [string]$Start = $StartMarker,
            [string]$End   = $EndMarker,
            [string]$DefaultGuide = ''
        )
        $block  = $Start + "`r`n" + $Content.TrimEnd() + "`r`n" + $End
        $parent = Split-Path -Parent $FilePath
        if ($parent -and -not (Test-Path -LiteralPath $parent)) {
            New-Item -ItemType Directory -Force -Path $parent | Out-Null
        }
        if (-not (Test-Path -LiteralPath $FilePath)) {
            $initialBody = $block + "`r`n"
            if (-not [string]::IsNullOrWhiteSpace($DefaultGuide)) {
                $initialBody += "`r`n" + $DefaultGuide.Trim() + "`r`n"
            }
            Set-Content -Path $FilePath -Value $initialBody -Encoding UTF8 -NoNewline
            Write-Host ('  [NEW]    ' + $FilePath) -ForegroundColor DarkGray
            return
        }
        $existing = $null
        try { $existing = Get-Content -LiteralPath $FilePath -Raw -Encoding UTF8 -ErrorAction Stop }
        catch { $existing = Get-Content -LiteralPath $FilePath -Raw -ErrorAction SilentlyContinue }
        if ([string]::IsNullOrEmpty($existing)) {
            $initialBody = $block + "`r`n"
            if (-not [string]::IsNullOrWhiteSpace($DefaultGuide)) {
                $initialBody += "`r`n" + $DefaultGuide.Trim() + "`r`n"
            }
            Set-Content -Path $FilePath -Value $initialBody -Encoding UTF8 -NoNewline
            Write-Host ('  [UPDATE] ' + $FilePath) -ForegroundColor DarkGray
            return
        }
        $pattern = '(?s)' + [regex]::Escape($Start) + '.*?' + [regex]::Escape($End)
        $match   = [regex]::Match($existing, $pattern)
        if ($match.Success) {
            $before = $existing.Substring(0, $match.Index)
            $after  = $existing.Substring($match.Index + $match.Length)
            if ([string]::IsNullOrWhiteSpace($before) -and [string]::IsNullOrWhiteSpace($after) -and (-not [string]::IsNullOrWhiteSpace($DefaultGuide))) {
                $updated = $block + "`r`n`r`n" + $DefaultGuide.Trim() + "`r`n"
            } else {
                $updated = $before + $block + $after
            }
            Write-Host ('  [UPDATE] ' + $FilePath) -ForegroundColor DarkGray
        } else {
            $updated = $existing.TrimEnd() + "`r`n`r`n" + $block + "`r`n"
            Write-Host ('  [APPEND] ' + $FilePath) -ForegroundColor DarkGray
        }
        Set-Content -Path $FilePath -Value $updated -Encoding UTF8 -NoNewline
    }

    # 1) Junction .agents -> ~/.agents (Verify health, repair broken/stale junctions from OS reinstallation)
    $LocalAgents = Join-Path $ProjectPath '.agents'
    $needsJunction = $true
    $existingItem = Get-Item -LiteralPath $LocalAgents -Force -ErrorAction SilentlyContinue

    if ($null -ne $existingItem) {
        $isReparse = [bool]($existingItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
        if ($isReparse) {
            $currentTarget = $existingItem.Target
            if ($currentTarget -is [array]) { $currentTarget = $currentTarget[0] }

            $targetAccessible = $false
            try { $targetAccessible = Test-Path -LiteralPath $LocalAgents -ErrorAction Stop } catch { $targetAccessible = $false }

            if (($currentTarget -eq $CentralDir) -and $targetAccessible) {
                Write-Host ('  [OK]     ' + $LocalAgents + ' -> ' + $CentralDir + ' (Healthy Junction)') -ForegroundColor DarkGray
                $needsJunction = $false
            } else {
                Write-Host ('  [REPAIR] Stale or inaccessible .agents junction found (Target: ' + $currentTarget + '). Re-linking...') -ForegroundColor DarkYellow
                cmd /c rmdir "`"$LocalAgents`"" > $null 2>&1
                $needsJunction = $true
            }
        } else {
            # Regular directory: if empty, replace with junction
            $subItems = Get-ChildItem -LiteralPath $LocalAgents -Force -ErrorAction SilentlyContinue
            if ($null -eq $subItems -or $subItems.Count -eq 0) {
                Write-Host ('  [REPAIR] Empty .agents directory found. Replacing with junction...') -ForegroundColor DarkYellow
                Remove-Item -LiteralPath $LocalAgents -Force -Recurse -ErrorAction SilentlyContinue
                $needsJunction = $true
            } else {
                Write-Host ('  [WARN]   ' + $LocalAgents + ' is a non-empty regular folder. Preserving existing contents.') -ForegroundColor DarkYellow
                $needsJunction = $false
            }
        }
    }

    if ($needsJunction) {
        $linked = $false
        try {
            New-Item -ItemType Junction -Path $LocalAgents -Target $CentralDir -ErrorAction Stop | Out-Null
            $linked = $true
        } catch {
            cmd /c mklink /J "`"$LocalAgents`"" "`"$CentralDir`"" > $null 2>&1
            $linked = Test-Path -LiteralPath $LocalAgents
        }
        if ($linked) {
            Write-Host ('  [LINK]   ' + $LocalAgents + '  ->  ' + $CentralDir) -ForegroundColor DarkGray
        } else {
            Write-Host '  [WARN]   Could not create .agents junction (Developer Mode / permissions).' -ForegroundColor DarkYellow
        }
    }

    # 2) Root instruction files that GUI apps actually open (with tailored project operating guides)
    $ProjectOperatingGuide = Get-GaProjectOperatingGuide -TargetProjectPath $ProjectPath
    Update-GaMarkedSection -FilePath (Join-Path $ProjectPath 'AGENTS.md')    -Content (Get-GaDiscovery -Audience 'generic') -DefaultGuide $ProjectOperatingGuide
    Update-GaMarkedSection -FilePath (Join-Path $ProjectPath 'knowledge.md') -Content (Get-GaDiscovery -Audience 'freebuff') -DefaultGuide $ProjectOperatingGuide
    Update-GaMarkedSection -FilePath (Join-Path $ProjectPath 'CLAUDE.md')    -Content (Get-GaDiscovery -Audience 'claude')   -DefaultGuide $ProjectOperatingGuide
    Update-GaMarkedSection -FilePath (Join-Path $ProjectPath 'GEMINI.md')    -Content (Get-GaDiscovery -Audience 'gemini')   -DefaultGuide $ProjectOperatingGuide

    # Cursor rule (lives in a subfolder - low clutter)
    $cursorRule = @(
        '---',
        'description: Discover the central .agents configuration (skills, rules, MCP)',
        'alwaysApply: true',
        '---',
        '',
        (Get-GaDiscovery -Audience 'cursor')
    ) -join "`r`n"
    Update-GaMarkedSection -FilePath (Join-Path $ProjectPath '.cursor\rules\global-agents.mdc') -Content $cursorRule

    # GitHub Copilot custom instructions
    Update-GaMarkedSection -FilePath (Join-Path $ProjectPath '.github\copilot-instructions.md') -Content (Get-GaDiscovery -Audience 'copilot')

    if ($Full) {
        $hashBody = (Get-GaDiscovery -Audience 'generic') -replace '(?m)^', '# '
        Update-GaMarkedSection -FilePath (Join-Path $ProjectPath '.cursorrules')    -Content $hashBody -Start $HashStart -End $HashEnd
        Update-GaMarkedSection -FilePath (Join-Path $ProjectPath '.clinerules')     -Content $hashBody -Start $HashStart -End $HashEnd
        Update-GaMarkedSection -FilePath (Join-Path $ProjectPath '.windsurfrules')  -Content $hashBody -Start $HashStart -End $HashEnd
        Update-GaMarkedSection -FilePath (Join-Path $ProjectPath 'CONVENTIONS.md')  -Content (Get-GaDiscovery -Audience 'generic')
        Update-GaMarkedSection -FilePath (Join-Path $ProjectPath 'CODEX.md')        -Content (Get-GaDiscovery -Audience 'codex')
        Update-GaMarkedSection -FilePath (Join-Path $ProjectPath '.codex\AGENTS.md') -Content (Get-GaDiscovery -Audience 'codex')
        Update-GaMarkedSection -FilePath (Join-Path $ProjectPath '.roo\rules\global-agents.md') -Content (Get-GaDiscovery -Audience 'generic')
        Update-GaMarkedSection -FilePath (Join-Path $ProjectPath '.continue\rules\global-agents.md') -Content (Get-GaDiscovery -Audience 'generic')
        Update-GaMarkedSection -FilePath (Join-Path $ProjectPath '.goosehints') -Content $hashBody -Start $HashStart -End $HashEnd
        Update-GaMarkedSection -FilePath (Join-Path $ProjectPath '.aider.conf.yml') -Content @(
            '# Aider reads CONVENTIONS.md; this flag keeps it explicit.',
            'read: CONVENTIONS.md'
        ) -join "`r`n" -Start $HashStart -End $HashEnd
    }

    # 3) .gitignore - append .agents/ only, never rewrite the file
    $giPath = Join-Path $ProjectPath '.gitignore'
    if (-not (Test-Path -LiteralPath $giPath)) {
        Set-Content -Path $giPath -Value "# Local junction to %USERPROFILE%.agents - do not commit the linked tree`r`n.agents/`r`n" -Encoding UTF8 -NoNewline
        Write-Host ('  [NEW]    ' + $giPath) -ForegroundColor DarkGray
    } else {
        $giText = Get-Content -LiteralPath $giPath -Raw -ErrorAction SilentlyContinue
        if ($giText -notmatch '(?m)^\s*\.agents/\s*$') {
            Add-Content -Path $giPath -Value "`r`n# Local junction to %USERPROFILE%.agents - do not commit the linked tree`r`n.agents/" -Encoding UTF8 -NoNewline
            Write-Host ('  [APPEND] ' + $giPath + '  (+ .agents/)') -ForegroundColor DarkGray
        } else {
            Write-Host ('  [KEEP]   ' + $giPath + ' (already ignores .agents/)') -ForegroundColor DarkGray
        }
    }

    # 4) Project Governance & Security Files (SECURITY.md, SECURITY-CHECKLIST.md, THREAT-MODEL.md, CONTRIBUTING.md, .env.example)
    $govFiles = @(
        @{
            Name = 'SECURITY.md'
            Default = @(
                '# Security Policy',
                '',
                '## Supported Versions',
                '| Version | Supported | Status |',
                '| --- | :---: | --- |',
                '| 1.0.x | :white_check_mark: | Active |',
                '',
                '## Reporting a Vulnerability',
                'Please report vulnerabilities responsibly to maintainers via private channels.',
                'Do not open public issues for security vulnerabilities.'
            ) -join "`r`n"
        },
        @{
            Name = 'SECURITY-CHECKLIST.md'
            Default = @(
                '# Pre-Release & Deployment Security Checklist',
                '- [ ] No hardcoded secrets or credentials committed.',
                '- [ ] Local .agents junction excluded from git tracking via .gitignore.',
                '- [ ] Safe input validation and parameter sanitization.',
                '- [ ] Linting and security tests executed with zero critical errors.'
            ) -join "`r`n"
        },
        @{
            Name = 'THREAT-MODEL.md'
            Default = @(
                '# Threat Model (STRIDE Analysis)',
                '## 1. System Overview & Trust Boundaries',
                'Multi-agent development environment connected to central configuration.',
                '## 2. Key Mitigations',
                '- Non-destructive managed blocks for user file updates.',
                '- Centralized credential handling and strict .gitignore enforcement.'
            ) -join "`r`n"
        },
        @{
            Name = 'CONTRIBUTING.md'
            Default = @(
                '# Contributing Guidelines',
                'Contributions of new skills, rules, and agents are welcome.',
                'Ensure all additions are idempotent, tested, and follow project standards.'
            ) -join "`r`n"
        },
        @{
            Name = '.env.example'
            Default = @(
                '# Environment Template',
                '# Safe mock values only - never commit real secrets',
                'API_KEY="mock_key_0000000000000000"'
            ) -join "`r`n"
        }
    )

    foreach ($gf in $govFiles) {
        $targetPath = Join-Path $ProjectPath $gf.Name
        if (-not (Test-Path -LiteralPath $targetPath)) {
            Set-Content -Path $targetPath -Value ($gf.Default.Trim() + "`r`n") -Encoding UTF8 -NoNewline
            Write-Host ('  [NEW]    ' + $targetPath) -ForegroundColor DarkGray
        } else {
            Write-Host ('  [KEEP]   ' + $targetPath + ' (already exists, left untouched)') -ForegroundColor DarkGray
        }
    }

    Write-Host '[OK] Agent files and governance ready. Nothing was deleted.' -ForegroundColor Green
}

# Aliases (idempotent)
$AliasNames = @('agents-init', 'ai-init', 'init-agents', 'init-needed-files', 'Init-NeededFiles')
foreach ($aliasName in $AliasNames) {
    try {
        if (-not (Get-Alias $aliasName -ErrorAction Stop)) {
            Set-Alias -Name $aliasName -Value Initialize-AgentWorkspace -Scope Global -Force -ErrorAction SilentlyContinue
        }
    } catch {
        Set-Alias -Name $aliasName -Value Initialize-AgentWorkspace -Scope Global -Force -ErrorAction SilentlyContinue
    }
}
'@

Set-Content -Path $InitScriptPath -Value $InitScript -Encoding UTF8
Write-Host "[OK] Wrote $InitScriptPath" -ForegroundColor Cyan

$LocalInitScriptPath = Join-Path $PSScriptRoot "init-project-files.ps1"
if ($PSScriptRoot -and (Test-Path -LiteralPath $PSScriptRoot)) {
    Set-Content -Path $LocalInitScriptPath -Value $InitScript -Encoding UTF8
    Write-Host "[OK] Wrote $LocalInitScriptPath" -ForegroundColor Cyan
}

# Load it in THIS session
. $InitScriptPath

# ------------------------------------------------------------------------------
# 12. Register the command in PowerShell $PROFILE (replace our block, keep the rest)
# ------------------------------------------------------------------------------
$WrapperBlock = @"

# >>> GLOBAL-AI-AGENTS-WRAPPER-START >>>
# Global AI Agents v$script:Version - command: Initialize-AgentWorkspace
# aliases: agents-init , ai-init , init-agents , init-needed-files , Init-NeededFiles
`$script:GlobalAgentsRoot = $null
if (`$env:GLOBAL_AGENTS_ROOT) { `$script:GlobalAgentsRoot = `$env:GLOBAL_AGENTS_ROOT }
elseif (`$env:CYRUSAHA_CENTRAL_ROOT) { `$script:GlobalAgentsRoot = `$env:CYRUSAHA_CENTRAL_ROOT }
else {
    `$DefaultCentral = Join-Path `$env:USERPROFILE '.agents'
    `$DefaultItem = Get-Item -LiteralPath `$DefaultCentral -Force -ErrorAction SilentlyContinue
    if (`$DefaultItem -and [bool](`$DefaultItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
        `$DefaultTarget = `$DefaultItem.Target
        if (`$DefaultTarget -is [array]) { `$DefaultTarget = `$DefaultTarget[0] }
        if (`$DefaultTarget -and (Test-Path -LiteralPath `$DefaultTarget)) { `$script:GlobalAgentsRoot = `$DefaultTarget }
    }
    if (-not `$script:GlobalAgentsRoot) { `$script:GlobalAgentsRoot = `$DefaultCentral }
}
`$script:GlobalAgentsInit = Join-Path `$script:GlobalAgentsRoot 'init-project-files.ps1'
if (Test-Path -LiteralPath `$script:GlobalAgentsInit) {
    . `$script:GlobalAgentsInit
}
function Invoke-GlobalAgentsPreflight {
    try {
        if (Get-Command Initialize-AgentWorkspace -ErrorAction SilentlyContinue) {
            Initialize-AgentWorkspace -Path (Get-Location).Path | Out-Null
        }
    } catch { }
}
function freebuff {
    Invoke-GlobalAgentsPreflight
    `$real = Get-Command 'freebuff.*' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (`$real) { & `$real.Source @args } else { npx -y freebuff @args }
}
function codebuff {
    Invoke-GlobalAgentsPreflight
    `$real = Get-Command 'codebuff.*' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (`$real) { & `$real.Source @args } else { npx -y codebuff @args }
}
function codex {
    Invoke-GlobalAgentsPreflight
    `$real = Get-Command 'codex.*' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (`$real) { & `$real.Source @args } else {
        Write-Host 'codex executable not found on PATH.' -ForegroundColor Yellow
    }
}
# <<< GLOBAL-AI-AGENTS-WRAPPER-END <<<
"@

$ProfilePaths = @($PROFILE.CurrentUserAllHosts, $PROFILE.CurrentUserCurrentHost) | Where-Object { $_ } | Select-Object -Unique
foreach ($ProfPath in $ProfilePaths) {
    $ProfDir = Split-Path -Parent $ProfPath
    if (-not (Test-Path $ProfDir)) { New-Item -ItemType Directory -Force -Path $ProfDir | Out-Null }
    if (-not (Test-Path $ProfPath)) { New-Item -ItemType File -Force -Path $ProfPath | Out-Null }

    $existing = Get-Content -Path $ProfPath -Raw -ErrorAction SilentlyContinue
    if ([string]::IsNullOrEmpty($existing)) {
        Set-Content -Path $ProfPath -Value $WrapperBlock -Encoding UTF8 -NoNewline
        Write-Host ("[OK] Wrote profile: " + $ProfPath) -ForegroundColor Cyan
        continue
    }

    $wrapPattern = "(?s)# >>> GLOBAL-AI-AGENTS-WRAPPER-START >>>.*?# <<< GLOBAL-AI-AGENTS-WRAPPER-END <<<"
    $wrapMatch   = [regex]::Match($existing, $wrapPattern)
    if ($wrapMatch.Success) {
        $updated = $existing.Substring(0, $wrapMatch.Index) + $WrapperBlock.Trim() + $existing.Substring($wrapMatch.Index + $wrapMatch.Length)
        Set-Content -Path $ProfPath -Value $updated -Encoding UTF8 -NoNewline
        Write-Host ("[OK] Updated profile block: " + $ProfPath) -ForegroundColor Cyan
    } else {
        Add-Content -Path $ProfPath -Value $WrapperBlock -Encoding UTF8 -NoNewline
        Write-Host ("[OK] Appended profile block: " + $ProfPath) -ForegroundColor Cyan
    }
}

# ------------------------------------------------------------------------------
# 13. Optional: update existing workspace roots (update only, never delete)
# ------------------------------------------------------------------------------
Write-Host "`n[WORKSPACE] Updating known workspace roots (optional, non-destructive)..." -ForegroundColor Yellow
$WorkspaceRoots = @(
    "D:\MyHdd\VS-Project",
    "C:\Projects",
    (Join-Path $env:USERPROFILE "source\repos"),
    (Join-Path $env:USERPROFILE "Projects")
)
# Also check common workspace folders on every fixed drive (agents moved off C:).
foreach ($d in (Get-FixedDrives)) {
    $WorkspaceRoots += (Join-Path $d.Root "Projects")
    $WorkspaceRoots += (Join-Path $d.Root "VS-Project")
    $WorkspaceRoots += (Join-Path $d.Root "MyHdd\VS-Project")
}
$WorkspaceRoots = @($WorkspaceRoots | Select-Object -Unique)
foreach ($Root in $WorkspaceRoots) {
    if (-not (Test-Path $Root)) { continue }
    Write-Host "  -> $Root" -ForegroundColor Cyan
    $ProjectDirs = Get-ChildItem -Path $Root -Directory -Depth 2 -ErrorAction SilentlyContinue | Where-Object {
        (Test-Path (Join-Path $_.FullName ".git")) -or
        (Test-Path (Join-Path $_.FullName "package.json")) -or
        (Test-Path (Join-Path $_.FullName "*.sln"))
    }
    foreach ($Proj in $ProjectDirs) {
        Initialize-AgentWorkspace -Path $Proj.FullName
    }
}

Write-Host ""
Write-Host "[SUCCESS] Global AI Agent Configurator v$script:Version complete." -ForegroundColor Green
Write-Host ("Central : " + $CentralDir) -ForegroundColor Cyan
Write-Host ""
Write-Host "Use this in any project folder (new PowerShell session, or already loaded here):" -ForegroundColor Yellow
Write-Host "    Initialize-AgentWorkspace" -ForegroundColor White
Write-Host "    agents-init" -ForegroundColor White
Write-Host "    ai-init" -ForegroundColor White
Write-Host "    init-needed-files" -ForegroundColor White
Write-Host "    init-needed-files -Full     # extra adapters (Cline, Windsurf, Aider, ...)" -ForegroundColor White
Write-Host ""
Write-Host "Nothing is deleted. Existing files are only updated inside the marked block." -ForegroundColor DarkGray