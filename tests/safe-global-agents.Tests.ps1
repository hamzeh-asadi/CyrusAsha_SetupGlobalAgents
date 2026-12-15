#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'GlobalAgents.Safe.ps1')
$root=Join-Path (Split-Path $PSScriptRoot -Parent) ('.ga-test-'+[guid]::NewGuid().ToString('N'))
$tempRoot=Join-Path ([Environment]::GetEnvironmentVariable('TEMP','User')) ('ga-test-'+[guid]::NewGuid().ToString('N'))
$central=Join-Path $root '.agents'
$null=New-Item -ItemType Directory -Path $central,$tempRoot -Force
$passed=0
function Assert-Ga([bool]$ok,[string]$label){if(-not $ok){throw $label};$script:passed++;Write-Host "PASS $label"}
$priorRepoCache=$env:GLOBAL_AGENTS_REPO_CACHE
$priorWorkspaceRoots=$env:GLOBAL_AGENTS_WORKSPACE_ROOTS
$priorCyrusRoots=$env:CYRUSAHA_WORKSPACE_ROOTS
$env:GLOBAL_AGENTS_REPO_CACHE=$null
$env:GLOBAL_AGENTS_WORKSPACE_ROOTS=$null
$env:CYRUSAHA_WORKSPACE_ROOTS=$null
try {
    Assert-Ga (Test-GaTemp $tempRoot) 'real user TEMP blocked'
    Assert-Ga (Test-GaTemp (Join-Path (Split-Path $tempRoot -Parent) 'other\..\ga-test')) 'canonical temp alias blocked'
    $alias=Join-Path $root 'temp-alias';New-Item -ItemType Junction -Path $alias -Target $tempRoot|Out-Null
    Assert-Ga (Test-GaTemp $alias) 'junction to TEMP blocked'
    $project=Join-Path $root 'project';New-Item -ItemType Directory $project|Out-Null
    $link=Join-Path $project '.agents';New-Item -ItemType Junction -Path $link -Target $tempRoot|Out-Null
    Set-Content -LiteralPath (Join-Path $tempRoot 'sentinel.txt') -Value 'keep'
    Assert-Ga ((Repair-GaLink $link $central) -eq 'WouldRepair') 'plan does not repair'
    Assert-Ga ((ConvertTo-GaPath $link) -eq $tempRoot) 'plan keeps original'
    Assert-Ga ((Repair-GaLink $link $central -Apply) -eq 'Repaired') 'repair succeeds'
    Assert-Ga ((ConvertTo-GaPath $link) -eq $central) 'correct central'
    Assert-Ga (Test-Path -LiteralPath (Join-Path $tempRoot 'sentinel.txt')) 'old target data preserved'
    Assert-Ga ((Repair-GaLink $link $central -Apply) -eq 'Healthy') 'repair idempotent'
    $backup=@(Get-ChildItem -LiteralPath $project -Directory -Force|Where-Object Name -like '.agents.before-*')
    Assert-Ga ($backup.Count -eq 1 -and (ConvertTo-GaPath $backup[0].FullName) -eq $tempRoot) 'old junction retained'
    $src=Join-Path $root 'UnheardOfAgent\skills\example';New-Item -ItemType Directory $src -Force|Out-Null
    Set-Content -LiteralPath (Join-Path $src 'SKILL.md') -Value 'source'
    Set-Content -LiteralPath (Join-Path $src 'new.txt') -Value 'new'
    $dest=Join-Path $central 'skills\example';New-Item -ItemType Directory $dest -Force|Out-Null
    Set-Content -LiteralPath (Join-Path $dest 'SKILL.md') -Value 'local customization'
    Assert-Ga (Test-GaUnknownHome (Join-Path $root 'UnheardOfAgent')) 'unknown agent found by skill marker'
    Assert-Ga ((Get-GaAgentKey 'Example Agent AI Desktop 2.1.0') -eq 'exampleagent') 'unknown install name normalized'
    Assert-Ga ((Get-GaAgentKey 'ExampleAgentAI') -eq 'exampleagent') 'portable and registry names match'
    $found=@(Find-GaCandidateDirs -Roots @($root) -Depth 2 -Limit 100)
    Assert-Ga ((Join-Path $root 'UnheardOfAgent') -in $found) 'dynamic directory scan discovers unknown product'
    $null=Merge-GaTree $src $dest
    Assert-Ga (-not(Test-Path -LiteralPath (Join-Path $dest 'new.txt'))) 'merge planning is read-only'
    $r=@(Merge-GaTree $src $dest -Apply)
    Assert-Ga ($r.status -contains 'ConflictKept' -and $r.status -contains 'Added') 'non-destructive incremental merge'
    Assert-Ga ((Get-Content -LiteralPath (Join-Path $dest 'SKILL.md') -Raw).Trim() -eq 'local customization') 'local conflicting skill unchanged'
    $mcp=Join-Path $central 'mcp.json';$other=Join-Path $root 'mcp-other.json'
    Set-Content -LiteralPath $mcp -Value '{"otherSetting":42,"mcpServers":{"keep":{"url":"https://original.invalid"}}}'
    Set-Content -LiteralPath $other -Value '{"mcpServers":{"keep":{"url":"https://conflict.invalid"},"new":{"url":"https://new.invalid"},"private":{"command":"x","env":{"API_KEY":"fixture-secret"}}}}'
    $hash=(Get-FileHash -LiteralPath $mcp).Hash
    $null=Merge-GaMcp $mcp @($other)
    Assert-Ga ((Get-FileHash -LiteralPath $mcp).Hash -eq $hash) 'MCP plan byte-preserving'
    $r=@(Merge-GaMcp $mcp @($other) -Apply)
    $j=Read-GaMcp $mcp
    Assert-Ga ($j.otherSetting -eq 42 -and $j.mcpServers.keep.url -eq 'https://original.invalid' -and $j.mcpServers.new.url -eq 'https://new.invalid' -and -not $j.mcpServers.private) 'MCP adds only safe missing definitions'
    $hash=(Get-FileHash -LiteralPath $mcp).Hash
    $null=Merge-GaMcp $mcp @($other) -Apply
    Assert-Ga ((Get-FileHash -LiteralPath $mcp).Hash -eq $hash) 'MCP repeat remains byte-identical'
    Assert-Ga (@(Get-ChildItem -LiteralPath $central -Filter 'mcp.json.before-*').Count -eq 1) 'MCP backup retained'
    # Portable cache tests: use a fictional managed installation directory and
    # local workspace, with no access to any real cache or remote repository.
    $managed=Join-Path $root 'Different-Install-Location'
    [IO.Directory]::CreateDirectory($managed)|Out-Null
    $future=Join-Path $managed 'SharedCache\repos'
    $resolved=Get-GaRepoCache -Central $central -ManagedRoots @($managed)
    Assert-Ga ($resolved -eq $future -and -not(Test-Path -LiteralPath $future)) 'select managed cache without creating it during read'
    [IO.Directory]::CreateDirectory($future)|Out-Null
    Set-Content -LiteralPath (Join-Path $future 'existing-repository.txt') -Value 'fixture'
    Assert-Ga ((Get-GaRepoCache -Central $central -ManagedRoots @($managed)) -eq $future) 'existing relocated cache recognized without old alias'
    $record=Set-GaLocationRecord -Central $central -RepoCache $future -WorkspaceRoots @($project)
    $j=Get-GaLocationRecord $central
    Assert-Ga ($j.repositoryCacheRoot -eq $future -and @($j.workspaceRoots)[0] -eq $project) 'portable path and workspace registry'
    $recordHash=(Get-FileHash -LiteralPath $record).Hash
    $null=Set-GaLocationRecord -Central $central -RepoCache $future
    Assert-Ga ((Get-FileHash -LiteralPath $record).Hash -eq $recordHash) 'same location record stays unchanged'
    Assert-Ga ((Get-GaRepoCache -Central $central -ManagedRoots @()) -eq $future) 'record restores arbitrary cache path without discovery'
    Assert-Ga (@(Get-GaWorkspaceRoots -Central $central)[0] -eq $project) 'record restores custom workspace root'
    $oldCache=Join-Path $central '.cache\repos'
    [IO.Directory]::CreateDirectory($oldCache)|Out-Null
    $rejected=$false
    try{$null=Get-GaRepoCache -Central $central -ManagedRoots @($managed)}catch{$rejected=$true}
    Assert-Ga $rejected 'conflicting cache paths fail closed'
    [IO.Directory]::Delete($oldCache,$false)
    New-Item -ItemType Junction -Path $oldCache -Target $future|Out-Null
    try{
        Assert-Ga ((Get-GaRepoCache -Central $central -ManagedRoots @($managed)) -eq $future) 'junction and physical path deduplicated'
        Assert-Ga (Test-Path -LiteralPath (Join-Path $oldCache 'existing-repository.txt')) 'existing cached content visible via old alias'
    }finally{[IO.Directory]::Delete($oldCache,$false)}
    $rejected=$false
    try{$null=Get-GaRepoCache -Central $central -Explicit (Join-Path $tempRoot 'cache')}catch{$rejected=$true}
    Assert-Ga $rejected 'explicit temp cache rejected'
    # Exercise the actual project-init entry point, not only its helper.
    $initProject=Join-Path $root 'init-project'
    New-Item -ItemType Directory $initProject|Out-Null
    $oldCentral=$env:GLOBAL_AGENTS_ROOT
    try {
        $env:GLOBAL_AGENTS_ROOT=$central
        . (Join-Path (Split-Path $PSScriptRoot -Parent) 'init-project-files.ps1')
        Initialize-AgentWorkspace -Path $initProject
        Assert-Ga ((ConvertTo-GaPath (Join-Path $initProject '.agents')) -eq $central) 'project init points to real central'
        Assert-Ga (Test-Path -LiteralPath (Join-Path $initProject 'AGENTS.md')) 'project init retains governance adapter'
        $guide=Get-Content -LiteralPath (Join-Path $initProject 'AGENTS.md') -Raw
        Assert-Ga ($guide -match 'cache-location\.json' -and -not $guide.Contains($central) -and -not $guide.Contains($future)) 'tracked project instructions reference local path record without leaking absolute paths'
    }finally{
        $env:GLOBAL_AGENTS_ROOT=$oldCentral
        $j=Join-Path $initProject '.agents';$item=Get-Item -LiteralPath $j -Force -ErrorAction SilentlyContinue
        if($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -and (Test-GaUnder $j $root)){[IO.Directory]::Delete($j)}
    }
    $alt=Join-Path $root 'alternate-mcp.json'
    Set-Content -LiteralPath $alt -Value '{"servers":{"alt":{"url":"https://alt.invalid"}}}'
    $hash=(Get-FileHash -LiteralPath $alt).Hash
    $converted=Read-GaMcp $alt -AllowAlternate
    Assert-Ga ($converted.mcpServers.alt.url -eq 'https://alt.invalid') 'alternate MCP declaration shape recognized'
    $null=Merge-GaMcp $mcp @($alt) -Apply
    Assert-Ga ((Read-GaMcp $mcp).mcpServers.alt.url -eq 'https://alt.invalid' -and (Get-FileHash -LiteralPath $alt).Hash -eq $hash) 'alternate MCP source left untouched'
    Write-Host "$passed assertions passed"
} finally {
    $env:GLOBAL_AGENTS_REPO_CACHE=$priorRepoCache
    $env:GLOBAL_AGENTS_WORKSPACE_ROOTS=$priorWorkspaceRoots
    $env:CYRUSAHA_WORKSPACE_ROOTS=$priorCyrusRoots
    # Only remove the four named fixture junctions, never their targets.
    foreach($j in @($alias,$link)+@($backup|ForEach-Object FullName)){
        if($j -and (Test-GaUnder $j $root)){ $i=Get-Item -LiteralPath $j -Force -ErrorAction SilentlyContinue;if($i -and ($i.Attributes -band [IO.FileAttributes]::ReparsePoint)){[IO.Directory]::Delete($j)} }
    }
    if((Split-Path $root -Leaf) -match '^\.ga-test-[0-9a-f]+$' -and (Test-GaUnder $root (Split-Path $PSScriptRoot -Parent))){Remove-Item -LiteralPath $root -Recurse -Force}
    if((Split-Path $tempRoot -Leaf) -match '^ga-test-[0-9a-f]+$' -and (Test-GaUnder $tempRoot ([Environment]::GetEnvironmentVariable('TEMP','User')))){Remove-Item -LiteralPath $tempRoot -Recurse -Force}
}
