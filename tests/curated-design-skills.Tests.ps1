# Run with Windows PowerShell 5.1 or PowerShell 7; no external modules required.
$ErrorActionPreference = 'Stop'
$scriptPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'CyrusAsha_GlobalAgents.ps1'
$tokens = $null
$parseErrors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($scriptPath, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count) { throw "Setup script has parse errors: $parseErrors" }
$functionAst = $ast.Find({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Copy-CuratedSkill' }, $true)
if (-not $functionAst) { throw 'Copy-CuratedSkill function is missing' }
. ([scriptblock]::Create($functionAst.Extent.Text))

$setup = Get-Content -LiteralPath $scriptPath -Raw
foreach ($expected in @('SkillPath = "skills/hallmark"', 'SkillPath = ".agents/skills/impeccable"', 'Copy-CuratedSkill -RepositoryPath $TempRepoDir')) {
    if (-not $setup.Contains($expected)) { throw "Missing sync configuration: $expected" }
}

$root = Join-Path ([System.IO.Path]::GetTempPath()) ('design skill test ' + [guid]::NewGuid().ToString('N'))
try {
    $repo = Join-Path $root 'repository'
    $skills = Join-Path $root 'central skills'
    $source = Join-Path $repo '.agents/skills/impeccable'
    New-Item -ItemType Directory -Force -Path (Join-Path $source 'reference'), (Join-Path $repo 'tests/skills/impeccable') | Out-Null
    Set-Content -LiteralPath (Join-Path $repo 'LICENSE') -Value 'license'
    Set-Content -LiteralPath (Join-Path $repo 'NOTICE.md') -Value 'notice'
    Set-Content -LiteralPath (Join-Path $source 'SKILL.md') -Value 'real skill'
    Set-Content -LiteralPath (Join-Path $source 'reference/guide.md') -Value 'reference'
    Set-Content -LiteralPath (Join-Path $repo 'tests/skills/impeccable/SKILL.md') -Value 'fixture'
    Copy-CuratedSkill -RepositoryPath $repo -SkillPath '.agents/skills/impeccable' -Name 'impeccable' -SkillsDirectory $skills
    $destination = Join-Path $skills 'impeccable'
    if ((Get-Content -LiteralPath (Join-Path $destination 'SKILL.md') -Raw).Trim() -ne 'real skill') { throw 'Wrong skill copied' }
    if (-not (Test-Path -LiteralPath (Join-Path $destination 'reference/guide.md'))) { throw 'Reference missing' }
    foreach ($notice in @('LICENSE', 'NOTICE.md')) {
        if (-not (Test-Path -LiteralPath (Join-Path $destination $notice))) { throw "Missing $notice" }
    }
    Set-Content -LiteralPath (Join-Path $destination 'local.txt') -Value 'preserve'
    Set-Content -LiteralPath (Join-Path $source 'SKILL.md') -Value 'updated skill'
    Copy-CuratedSkill -RepositoryPath $repo -SkillPath '.agents/skills/impeccable' -Name 'impeccable' -SkillsDirectory $skills
    if ((Get-Content -LiteralPath (Join-Path $destination 'SKILL.md') -Raw).Trim() -ne 'updated skill') { throw 'Update failed' }
    if (-not (Test-Path -LiteralPath (Join-Path $destination 'local.txt'))) { throw 'Local file removed' }
    $failed = $false
    try { Copy-CuratedSkill -RepositoryPath $repo -SkillPath 'missing' -Name 'impeccable' -SkillsDirectory $skills } catch { $failed = $true }
    if (-not $failed) { throw 'Missing skill should fail' }
    if ((Get-Content -LiteralPath (Join-Path $destination 'SKILL.md') -Raw).Trim() -ne 'updated skill') { throw 'Missing source changed destination' }
    Write-Host 'Curated design skill sync tests passed.'
} finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
