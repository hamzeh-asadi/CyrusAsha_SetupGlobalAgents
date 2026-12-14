# Run with Windows PowerShell 5.1 or PowerShell 7; no external modules required.
# Covers the v1.4.0 multi-drive discovery (port of UniversalRTL detectApps):
# central resolution priority, marker detection, drive/extra-root scanning,
# dedup, zero-duplication merge, and directory-to-junction migration.
$ErrorActionPreference = 'Stop'
$scriptPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'CyrusAsha_GlobalAgents.ps1'
$tokens = $null
$parseErrors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($scriptPath, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count) { throw "Setup script has parse errors: $parseErrors" }

$wanted = @(
    'Get-FixedDrives', 'Test-CentralMarker', 'Find-ExistingCentral', 'Get-CentralRoot',
    'Get-KnownAgentDirNames', 'Get-KnownAgentLeafNames', 'Test-AgentHomeMarker',
    'Get-ExtraScanRoots', 'Get-AgentHomes', 'Write-AgentsManifest',
    'Copy-IfNewer', 'Merge-Directory', 'Move-DirectoryToJunction'
)
foreach ($name in $wanted) {
    $functionAst = $ast.Find({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }, $true)
    if (-not $functionAst) { throw "Missing discovery function: $name" }
    . ([scriptblock]::Create($functionAst.Extent.Text))
}
$script:Version = 'test'

$root = Join-Path ([System.IO.Path]::GetTempPath()) ('multi-drive test ' + [guid]::NewGuid().ToString('N'))
$oldEnvRoot = $env:GLOBAL_AGENTS_ROOT
$oldEnvScan = $env:CYRUSAHA_SCAN_ROOTS
try {
    New-Item -ItemType Directory -Force -Path $root | Out-Null

    # --- 1. Get-CentralRoot honors the explicit env override -----------------
    $env:GLOBAL_AGENTS_ROOT = Join-Path $root 'forced-central'
    $resolved = Get-CentralRoot
    if ($resolved -ne $env:GLOBAL_AGENTS_ROOT) { throw "Get-CentralRoot ignored GLOBAL_AGENTS_ROOT: $resolved" }
    $env:GLOBAL_AGENTS_ROOT = $oldEnvRoot
    Write-Host 'Get-CentralRoot env override passed.'

    # --- 2. Test-AgentHomeMarker scores a fake agent home --------------------
    $fakeHome = Join-Path $root 'fake-drive\.claude'
    New-Item -ItemType Directory -Force -Path (Join-Path $fakeHome 'skills'), (Join-Path $fakeHome 'rules') | Out-Null
    Set-Content -LiteralPath (Join-Path $fakeHome 'mcp.json') -Value '{}' -Encoding UTF8
    $marker = Test-AgentHomeMarker -Path $fakeHome
    if ($marker.Score -lt 3) { throw "Marker score too low: $($marker.Score)" }
    $emptyMarker = Test-AgentHomeMarker -Path $root
    if ($emptyMarker.Score -ne 0) { throw 'Empty folder should score 0' }
    Write-Host 'Test-AgentHomeMarker passed.'

    # --- 3. Get-AgentHomes finds the fake agent via extra roots + drive scan -
    $fakeDrive = Join-Path $root 'fake-drive'
    $fakeDrives = @(@{ Root = ($fakeDrive + [System.IO.Path]::DirectorySeparatorChar); Free = 100GB; Total = 200GB })
    $homes = Get-AgentHomes -ExtraRoots @($fakeDrive) -CentralDir (Join-Path $root 'central') -Drives $fakeDrives
    $found = $homes | Where-Object { $_.Path -eq $fakeHome }
    if (-not $found) { throw 'Fake agent home not discovered via extra root / drive scan' }
    # Dedup: the same home must appear exactly once.
    $dupes = @($homes | Where-Object { $_.Path -eq $fakeHome })
    if ($dupes.Count -ne 1) { throw "Expected 1 discovery of fake home, got $($dupes.Count)" }
    Write-Host 'Get-AgentHomes discovery + dedup passed.'

    # --- 4. Find-ExistingCentral finds a central on a fake drive -------------
    $fakeCentral = Join-Path $fakeDrive '.agents'
    New-Item -ItemType Directory -Force -Path (Join-Path $fakeCentral 'skills') | Out-Null
    $foundCentral = Find-ExistingCentral -Drives $fakeDrives
    if ($foundCentral -ne $fakeCentral) { throw "Find-ExistingCentral missed fake central: $foundCentral" }
    Write-Host 'Find-ExistingCentral passed.'

    # --- 5. Merge-Directory skips identical files and .git internals ---------
    $mergeSrc = Join-Path $root 'merge-src'
    $mergeDst = Join-Path $root 'merge-dst'
    New-Item -ItemType Directory -Force -Path (Join-Path $mergeSrc '.git'), (Join-Path $mergeSrc 'sub') | Out-Null
    Set-Content -LiteralPath (Join-Path $mergeSrc 'sub\a.txt') -Value 'alpha' -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $mergeSrc '.git\config') -Value 'secret' -Encoding UTF8
    Merge-Directory -Source $mergeSrc -Destination $mergeDst
    if ((Get-Content -LiteralPath (Join-Path $mergeDst 'sub\a.txt') -Raw).Trim() -ne 'alpha') { throw 'Merge-Directory did not copy file' }
    if (Test-Path -LiteralPath (Join-Path $mergeDst '.git\config')) { throw 'Merge-Directory copied .git internals' }
    # A newer destination file must survive a re-merge (skip identical/newer).
    Set-Content -LiteralPath (Join-Path $mergeDst 'sub\a.txt') -Value 'local-newer' -Encoding UTF8
    Merge-Directory -Source $mergeSrc -Destination $mergeDst
    if ((Get-Content -LiteralPath (Join-Path $mergeDst 'sub\a.txt') -Raw).Trim() -ne 'local-newer') { throw 'Merge-Directory overwrote a newer destination file' }
    Write-Host 'Merge-Directory zero-duplication passed.'

    # --- 6. Move-DirectoryToJunction migrates and frees the source -----------
    $migSrc = Join-Path $root 'mig-src'
    $migDst = Join-Path $root 'mig-dst'
    New-Item -ItemType Directory -Force -Path (Join-Path $migSrc 'skills'), $migDst | Out-Null
    Set-Content -LiteralPath (Join-Path $migSrc 'skills\SKILL.md') -Value 'skill' -Encoding UTF8
    Merge-Directory -Source $migSrc -Destination $migDst
    $ok = Move-DirectoryToJunction -SourceDir $migSrc -TargetDir $migDst
    if (-not $ok) { throw 'Move-DirectoryToJunction failed' }
    $migItem = Get-Item -LiteralPath $migSrc -Force
    if (-not [bool]($migItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) { throw 'Migrated source is not a junction' }
    if ((Get-Content -LiteralPath (Join-Path $migSrc 'skills\SKILL.md') -Raw).Trim() -ne 'skill') { throw 'Skill not readable through junction' }
    Write-Host 'Move-DirectoryToJunction passed.'

    # --- 7. Write-AgentsManifest records the discovery -----------------------
    $manifestDir = Join-Path $root 'manifest-central'
    New-Item -ItemType Directory -Force -Path $manifestDir | Out-Null
    $manifestPath = Write-AgentsManifest -CentralDir $manifestDir -Homes $homes
    $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
    if ($manifest.count -lt 1) { throw 'Manifest count is empty' }
    Write-Host 'Write-AgentsManifest passed.'

    Write-Host 'Multi-drive discovery tests passed.'
} finally {
    $env:GLOBAL_AGENTS_ROOT = $oldEnvRoot
    $env:CYRUSAHA_SCAN_ROOTS = $oldEnvScan
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
