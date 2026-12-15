<#
.SYNOPSIS
    Enforces the mirrored-test rule for a Src/ + Test/ solution.

.DESCRIPTION
    For every source file

        Src/<Layer>/<Project>/<RelativePath>/<FileName>.cs

    the rule requires a test file

        Test/<Suite>/<Project>/<RelativePath>/<FileName>Tests.cs

    in at least one of the test suites under Test/. This script reports every
    source file that has no mirror in any suite, and (optionally) every test
    file whose source no longer exists.

    It only reads the file system. It never creates, moves or deletes files.

.PARAMETER Root
    Repository root. Defaults to the folder that contains Src/ and Test/
    (the script's own folder, or its parent when it lives in Tools/).

.PARAMETER SrcDir
    Source root relative to -Root. Default: Src

.PARAMETER TestDir
    Test root relative to -Root. Default: Test

.PARAMETER Exclude
    Wildcard patterns (matched against the path relative to -Root, always with
    forward slashes) for files that are not expected to be mirrored, such as
    migrations, designers and generated code.

.PARAMETER Allowlist
    Optional text file of paths, one per line, relative to -Root, that may stay
    without a mirror. '#' starts a comment. A line ending in '/' matches every
    file under that folder. Use it as a burn-down list, not as a permanent
    excuse.

.PARAMETER FlowSuites
    Wildcard patterns for suites that are bound to user flows instead of files
    (E2E). They are excluded from the 1:1 mirror check and from the orphan check,
    because a flow test legitimately has no single source file. Default: *E2ETests

.PARAMETER ReportOnly
    Print the report but always exit 0. Use while burning down an existing
    backlog; drop it in CI once the backlog is empty.

.EXAMPLE
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File Tools/check-test-mirror.ps1

.EXAMPLE
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File Tools/check-test-mirror.ps1 -ReportOnly -IncludeOrphans

.NOTES
    Exit codes: 0 = every source file is mirrored (or -ReportOnly),
                1 = at least one source file has no mirror,
                2 = setup problem (missing Src/Test, duplicate suite names).
#>
[CmdletBinding()]
param(
    [string]$Root,
    [string]$SrcDir = 'Src',
    [string]$TestDir = 'Test',
    [string[]]$Exclude = @(
        '*/obj/*',
        '*/bin/*',
        '*/Migrations/*',
        '*.Designer.cs',
        '*.g.cs',
        '*.AssemblyInfo.cs'
    ),
    [AllowEmptyString()]    [string]$Allowlist,
    [string[]]$FlowSuites = @('*E2ETests'),
    [switch]$IncludeOrphans,
    [switch]$ReportOnly
)

$ErrorActionPreference = 'Stop'

function Resolve-Root {
    param([string]$Candidate)

    if ($Candidate) {
        $full = [System.IO.Path]::GetFullPath($Candidate)
        return $full.TrimEnd('\', '/')
    }

    $here = $PSScriptRoot
    if ((Test-Path (Join-Path $here 'Src')) -and (Test-Path (Join-Path $here 'Test'))) {
        return $here
    }

    $parent = Split-Path -Parent $here
    if ($parent -and (Test-Path (Join-Path $parent 'Src')) -and (Test-Path (Join-Path $parent 'Test'))) {
        return $parent
    }

    throw "Cannot locate a folder containing both '$SrcDir' and '$TestDir'. Pass -Root explicitly."
}

function Get-RelativePath {
    param(
        [string]$BasePath,
        [string]$FullPath
    )

    $base = $BasePath.TrimEnd('\', '/')
    if ($FullPath.StartsWith($base, [System.StringComparison]::OrdinalIgnoreCase)) {
        $rest = $FullPath.Substring($base.Length).TrimStart('\', '/')
        return $rest.Replace('\', '/')
    }

    return $null
}

function Test-Excluded {
    param(
        [string]$RelativePath,
        [string[]]$Patterns
    )

    foreach ($pattern in $Patterns) {
        if ($RelativePath -like $pattern) { return $true }
    }

    return $false
}

function Read-Allowlist {
    param([AllowEmptyString()][string]$Path)

    $entries = New-Object System.Collections.Generic.List[string]
    if (-not $Path) { return $entries }

    if (-not (Test-Path $Path)) {
        throw "Allowlist file not found: $Path"
    }

    foreach ($line in Get-Content -LiteralPath $Path) {
        $entry = $line.Trim()
        if (-not $entry) { continue }
        if ($entry.StartsWith('#')) { continue }
        $entries.Add($entry.Replace('\', '/'))
    }

    return $entries
}

function Test-Allowlisted {
    param(
        [string]$RelativePath,
        [System.Collections.Generic.List[string]]$Entries
    )

    foreach ($entry in $Entries) {
        if ($entry.EndsWith('/')) {
            if ($RelativePath.StartsWith($entry, [System.StringComparison]::OrdinalIgnoreCase)) {
                return $true
            }
        }
        elseif ($RelativePath.Equals($entry, [System.StringComparison]::OrdinalIgnoreCase)) {
            return $true
        }
    }

    return $false
}

# ---------------------------------------------------------------- discovery --

$rootFull = Resolve-Root -Candidate $Root
$srcFull = Join-Path $rootFull $SrcDir
$testFull = Join-Path $rootFull $TestDir

if (-not (Test-Path $srcFull)) { Write-Output "ERROR: source folder not found: $srcFull"; exit 2 }
if (-not (Test-Path $testFull)) { Write-Output "ERROR: test folder not found: $testFull"; exit 2 }

$suites = @()
foreach ($suiteDir in (Get-ChildItem -LiteralPath $testFull -Directory | Sort-Object Name)) {
    $hasCsproj = @(Get-ChildItem -LiteralPath $suiteDir.FullName -Filter '*.csproj' -File -ErrorAction SilentlyContinue).Count -gt 0
    if ($hasCsproj) { $suites += $suiteDir.Name }
}

if ($suites.Count -eq 0) {
    Write-Output "ERROR: no test suites found (a suite is a folder under '$TestDir' with a .csproj)."
    exit 2
}

$duplicates = $suites | Group-Object | Where-Object { $_.Count -gt 1 }
if ($duplicates) {
    Write-Output "ERROR: duplicate suite names: $($duplicates.Name -join ', ')"
    exit 2
}

$flowSuiteList = @()
$mirrorSuiteList = @()
foreach ($suite in $suites) {
    $isFlow = $false
    foreach ($pattern in $FlowSuites) {
        if ($suite -like $pattern) { $isFlow = $true; break }
    }
    if ($isFlow) { $flowSuiteList += $suite } else { $mirrorSuiteList += $suite }
}

if ($mirrorSuiteList.Count -eq 0) {
    Write-Output "ERROR: every suite matched a flow suite ($($flowSuiteList -join ', ')); nothing left to mirror-check."
    exit 2
}

$projects = @{}
$projectLayers = @{}
foreach ($csproj in (Get-ChildItem -LiteralPath $srcFull -Filter '*.csproj' -File -Recurse)) {
    $projectDir = Split-Path -Parent $csproj.FullName
    $name = Split-Path -Leaf $projectDir

    if ($projects.ContainsKey($name)) {
        Write-Output "ERROR: two source projects share the name '$name': $($projects[$name]) and $projectDir"
        exit 2
    }

    $projects[$name] = $projectDir
    $relativeDir = Get-RelativePath -BasePath $srcFull -FullPath $projectDir
    $projectLayers[$name] = ($relativeDir -split '/')[0]
}

if ($projects.Count -eq 0) {
    Write-Output "ERROR: no *.csproj found under '$SrcDir'."
    exit 2
}

if ($Allowlist) {
    $allowEntries = Read-Allowlist -Path $Allowlist
}
else {
    $allowEntries = New-Object System.Collections.Generic.List[string]
}

# ------------------------------------------------------------------- checks --

$missing = New-Object System.Collections.Generic.List[object]
$orphans = New-Object System.Collections.Generic.List[object]
$scanned = 0
$excluded = 0
$allowed = 0

foreach ($projectName in ($projects.Keys | Sort-Object)) {
    $projectDir = $projects[$projectName]

    foreach ($file in (Get-ChildItem -LiteralPath $projectDir -Filter '*.cs' -File -Recurse)) {
        $relativeToRoot = Get-RelativePath -BasePath $rootFull -FullPath $file.FullName
        if (-not $relativeToRoot) { continue }

        if (Test-Excluded -RelativePath $relativeToRoot -Patterns $Exclude) {
            $excluded++
            continue
        }

        $scanned++

        if (Test-Allowlisted -RelativePath $relativeToRoot -Entries $allowEntries) {
            $allowed++
            continue
        }

        $relativeToProject = Get-RelativePath -BasePath $projectDir -FullPath $file.FullName
        $testFileName = [System.IO.Path]::GetFileNameWithoutExtension($relativeToProject) + 'Tests.cs'
        $parentSubPath = Split-Path -Parent $relativeToProject
        if ($parentSubPath) {
            $testSubPath = Join-Path $parentSubPath $testFileName
        }
        else {
            $testSubPath = $testFileName
        }
        if ($testSubPath.StartsWith('.\') -or $testSubPath.StartsWith('./')) {
            $testSubPath = $testSubPath.Substring(2)
        }
        $testSubPath = $testSubPath.Replace('\', '/')

        $candidates = @()
        $found = $false
        foreach ($suite in $mirrorSuiteList) {
            $candidateRelative = "$TestDir/$suite/$projectName/$testSubPath"
            $candidateFull = Join-Path $testFull (Join-Path $suite (Join-Path $projectName ($testSubPath.Replace('/', '\'))))
            $candidates += $candidateRelative
            if (Test-Path -LiteralPath $candidateFull) { $found = $true }
        }

        if (-not $found) {
            $missing.Add([pscustomobject]@{
                Source     = $relativeToRoot
                Project    = $projectName
                Candidates = $candidates
            })
        }
    }
}

if ($IncludeOrphans) {
    foreach ($suite in $mirrorSuiteList) {
        $suitePath = Join-Path $testFull $suite
        foreach ($testFile in (Get-ChildItem -LiteralPath $suitePath -Filter '*.cs' -File -Recurse)) {
            $relativeToSuite = Get-RelativePath -BasePath $suitePath -FullPath $testFile.FullName
            if (-not $relativeToSuite) { continue }
            if (Test-Excluded -RelativePath $relativeToSuite -Patterns $Exclude) { continue }

            $segments = $relativeToSuite -split '/'
            if ($segments.Count -lt 2) { continue }

            $projectName = $segments[0]
            if (-not $projects.ContainsKey($projectName)) { continue }

            $fileName = $segments[$segments.Count - 1]
            if (-not $fileName.EndsWith('Tests.cs')) { continue }

            $sourceName = $fileName.Substring(0, $fileName.Length - 'Tests.cs'.Length) + '.cs'
            $relativeInsideProject = ($segments[1..($segments.Count - 1)] -join '/')
            $sourceParent = Split-Path -Parent ($relativeInsideProject.Replace('/', '\'))
            if ($sourceParent) {
                $sourceInsideProject = Join-Path $sourceParent $sourceName
            }
            else {
                $sourceInsideProject = $sourceName
            }
            if ($sourceInsideProject.StartsWith('.\')) { $sourceInsideProject = $sourceInsideProject.Substring(2) }

            $sourceFull = Join-Path $projects[$projectName] $sourceInsideProject
            if (-not (Test-Path -LiteralPath $sourceFull)) {
                $orphans.Add([pscustomobject]@{
                    Test  = "$TestDir/$suite/$relativeToSuite"
                    Suite = $suite
                })
            }
        }
    }
}

# ------------------------------------------------------------------ report ---

Write-Output "Mirrored-test gate"
Write-Output "  root     : $rootFull"
Write-Output "  mirror   : $($mirrorSuiteList -join ', ')"
Write-Output "  flow     : $($(if ($flowSuiteList.Count -gt 0) { $flowSuiteList -join ', ' } else { '(none)' })) - not 1:1, excluded"
Write-Output "  projects : $($projects.Count)"
Write-Output "  scanned  : $scanned source files ($excluded excluded, $allowed allowlisted)"
Write-Output ''

if ($missing.Count -eq 0) {
    Write-Output "OK: every scanned source file has a mirrored test."
}
else {
    Write-Output "MISSING MIRROR ($($missing.Count)):"
    foreach ($item in $missing) {
        Write-Output "  $($item.Source)"
        Write-Output "      expected: $($item.Candidates -join '  |  ')"
    }
}

if ($IncludeOrphans) {
    Write-Output ''
    if ($orphans.Count -eq 0) {
        Write-Output "OK: no orphan test files (every test has a source)."
    }
    else {
        Write-Output "ORPHAN TESTS ($($orphans.Count)) - informational, source file no longer exists:"
        foreach ($item in $orphans) {
            Write-Output "  $($item.Test)"
        }
    }
}

Write-Output ''
if ($missing.Count -gt 0) {
    Write-Output "FAIL: $($missing.Count) source file(s) without a mirrored test."
    if ($ReportOnly) { exit 0 }
    exit 1
}

Write-Output 'PASS'
exit 0
