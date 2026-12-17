# Checks generated files in a disposable project; never runs real system setup.
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$main = Join-Path $repo 'CyrusAsha_GlobalAgents.ps1'
$ast = [Management.Automation.Language.Parser]::ParseFile($main,[ref]$null,[ref]$null)
$discover = $ast.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-DiscoveryMarkdown'},$true)
. ([scriptblock]::Create($discover.Extent.Text))
$embedded = $ast.Find({param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$InitScript'},$true)
if (-not $embedded) { throw 'Embedded project initializer missing' }
. ([scriptblock]::Create($embedded.Extent.Text))
$required = @('01-cat-skills.md','cat-context-governance/SKILL.md','cat-3d-design-system','cat-dotnet-clean-cqrs-blueprint','cat-workflow-reference','Context Mode is REQUIRED','authorized Context Mode tools are callable','filter locally','first-party agent or subagent')
function Assert-Policy($contents,$label) {
    foreach ($token in $required) {
        if (-not $contents.Contains($token)) { throw "$label missing $token" }
    }
}
foreach ($audience in @('generic','freebuff','claude','gemini','codex','cursor','copilot')) {
    Assert-Policy (Get-DiscoveryMarkdown -Audience $audience) "global/$audience"
}
$oldHome = $env:USERPROFILE
$base = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')+'\'
$root = [IO.Path]::GetFullPath((Join-Path $base ('cat-agent-policy-test-'+[guid]::NewGuid().ToString('N'))))
if (-not $root.StartsWith($base,[StringComparison]::OrdinalIgnoreCase)) { throw 'Unsafe fixture path' }
try {
    $env:USERPROFILE = Join-Path $root 'fake-profile'
    [void][IO.Directory]::CreateDirectory((Join-Path $env:USERPROFILE '.agents'))
    $outputs = @('AGENTS.md','knowledge.md','CLAUDE.md','GEMINI.md','.cursor/rules/global-agents.mdc','.github/copilot-instructions.md','.cursorrules','.clinerules','.windsurfrules','CONVENTIONS.md','CODEX.md','.codex/AGENTS.md','.roo/rules/global-agents.md','.continue/rules/global-agents.md','.goosehints')
    foreach ($kind in @('embedded','standalone')) {
        if ($kind -eq 'embedded') { . ([scriptblock]::Create($InitScript)) }
        else { . (Join-Path $repo 'init-project-files.ps1') }
        $project=Join-Path $root $kind
        $local=Join-Path $project '.agents'
        [void][IO.Directory]::CreateDirectory($local)
        [IO.File]::WriteAllText((Join-Path $local 'keep.txt'),'fixture prevents junction creation')
        [IO.File]::WriteAllText((Join-Path $project 'AGENTS.md'),"keep this existing user text`r`n")
        Initialize-AgentWorkspace -Path $project -Full
        foreach ($file in $outputs) {
            Assert-Policy ([IO.File]::ReadAllText((Join-Path $project $file))) "$kind/$file"
        }
        $agentPath=Join-Path $project 'AGENTS.md'
        $old= [IO.File]::ReadAllText($agentPath)
        if (-not $old.StartsWith('keep this existing user text')) { throw 'Existing user text lost' }
        Initialize-AgentWorkspace -Path $project -Full
        if ([IO.File]::ReadAllText($agentPath) -cne $old) { throw 'Second initialization changed AGENTS.md' }
        if ((Get-Item -LiteralPath $local -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {throw 'Fixture must remain a regular directory'}
    }
    Write-Host 'PASS: 7 global variants and 30 generated instruction files; existing text and repeat-run stability verified.'
} finally {
    $env:USERPROFILE=$oldHome
    if ($root.StartsWith($base,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $root -Leaf) -match '^cat-agent-policy-test-[a-f0-9]{32}$' -and (Test-Path -LiteralPath $root)) {
        foreach ($kind in @('embedded','standalone')) {
            $local=Join-Path (Join-Path $root $kind) '.agents'
            if ((Test-Path -LiteralPath $local) -and ((Get-Item -LiteralPath $local -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                [IO.Directory]::Delete($local,$false)
            }
        }
        Remove-Item -LiteralPath $root -Recurse -Force
    }
}
