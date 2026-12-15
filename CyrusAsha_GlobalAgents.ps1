#Requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Scan','Plan','Apply')][string]$Mode='Plan',
    [string]$CentralRoot,
    [string]$RepoCacheRoot,
    [string]$ScanRoots,
    [string[]]$WorkspaceRoots=@(),
    [switch]$ListAgents,
    [switch]$SkipRepoSync,
    [switch]$SyncRepos,
    [string[]]$RepositoryNames=@(),
    [switch]$RepairProjectLinks,
    [switch]$LinkAgents,
    [switch]$RepairOnly,
    [switch]$CleanupCache,
    [switch]$NoMigrate,
    [switch]$DeepScan,
    [ValidateRange(1,12)][int]$DiscoveryDepth=5,
    [ValidateRange(100,100000)][int]$DiscoveryLimit=20000,
    [string[]]$ApprovedAgentHomes=@()
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'GlobalAgents.Safe.ps1')
if($CleanupCache){throw 'Cache deletion is intentionally disabled. Inspect and reclaim it separately.'}
if($ListAgents){$Mode='Scan'}
$central=Get-GaCentral $CentralRoot
$repoCache=Get-GaRepoCache -Central $central -Explicit $RepoCacheRoot
$WorkspaceRoots=@(Get-GaWorkspaceRoots -Central $central -Explicit $WorkspaceRoots)
Write-Host "Repository cache (no download unless Apply + SyncRepos): $repoCache"
Write-Host "Workspace roots: $($WorkspaceRoots -join '; ')"
$apply=$Mode -eq 'Apply'
$extra=@()
foreach($raw in @($ScanRoots,$env:CYRUSAHA_SCAN_ROOTS,$env:GLOBAL_AGENTS_SCAN_ROOTS)){
    if($raw){$extra += @($raw -split ';'|Where-Object{$_})}
}
$homes=@(Get-GaHomes -Central $central -ExtraRoots $extra -DeepScan:$DeepScan -DiscoveryDepth $DiscoveryDepth -DiscoveryLimit $DiscoveryLimit)
Write-Host "[GlobalAgents 1.5.0 $Mode] Central: $central"
Write-Host "Discovered $($homes.Count) distinct resource homes."
$installed=@(Get-GaInstalledCandidates)
Write-Host "Installed agent candidates (independent of resource support):"
$installed | Format-Table name,version,path,source -AutoSize
$homes | Format-Table source,path,@{n='markers';e={$_.markers -join ','}} -AutoSize
$resources=@('skills','agents','rules','commands','hooks')
$links=@(Get-GaProjectLinks $WorkspaceRoots)
$repairs=@()
foreach($path in $links){
    $status=Repair-GaLink -LinkPath $path -Central $central -Apply:($apply -and $RepairProjectLinks)
    if($status -ne 'Healthy'){$repairs += [pscustomobject]@{path=$path;status=$status}}
}
$repairs | Format-Table -AutoSize
if($Mode -eq 'Scan' -or $RepairOnly){if($apply){$null=Set-GaLocationRecord -Central $central -RepoCache $repoCache -WorkspaceRoots $WorkspaceRoots};return}
$changes=New-Object 'System.Collections.Generic.List[object]'
$mcpFiles=New-Object 'System.Collections.Generic.List[string]'
$native=New-Object 'System.Collections.Generic.List[object]'
foreach($agentHome in $homes){
    # Unknown candidates are listed automatically. Collection requires explicit
    # approval of that physical home, preventing project/test fixtures from
    # becoming globally executable resources just because they have a marker.
    if($agentHome.source -eq 'auto-marker' -and $agentHome.path -notin @($ApprovedAgentHomes|ForEach-Object{ConvertTo-GaPath $_})){
        Write-Host ("[CANDIDATE - inventory only] "+$agentHome.path);continue
    }
    foreach($sub in $resources){
        $src=Join-Path $agentHome.path $sub
        if($sub -eq 'skills' -and $agentHome.source -eq 'installed-agent-profile' -and (Test-Path -LiteralPath $src -PathType Container)){
            # Native application migration flags and storage metadata are not skills.
            foreach($skill in @(Get-GaFiles $src | Where-Object Name -eq 'SKILL.md')){
                foreach($entry in @(Merge-GaTree -Source $skill.DirectoryName -Destination (Join-Path (Join-Path $central 'skills') $skill.Directory.Name) -Apply:$apply)){$changes.Add($entry)}
            }
            continue
        }
        if(Test-Path -LiteralPath $src -PathType Container){
            if((ConvertTo-GaPath $src) -ne (ConvertTo-GaPath (Join-Path $central $sub))){
                foreach($entry in @(Merge-GaTree -Source $src -Destination (Join-Path $central $sub) -Apply:$apply)){$changes.Add($entry)}
            }
        }
    }
    if(Test-Path -LiteralPath (Join-Path $agentHome.path 'subagents') -PathType Container){
        foreach($entry in @(Merge-GaTree -Source (Join-Path $agentHome.path 'subagents') -Destination (Join-Path $central 'agents') -Apply:$apply)){$changes.Add($entry)}
    }
    $toolCatalog=Join-Path $agentHome.path 'mcp-tool-list.json'
    if(Test-Path -LiteralPath $toolCatalog -PathType Leaf){
        try{$j=Get-Content -LiteralPath $toolCatalog -Raw|ConvertFrom-Json;$native.Add([pscustomobject]@{path=$toolCatalog;format='tool-list';status='ToolInventoryOnly';entryCount=@($j.entries).Count;servers=@()})}catch{Write-Warning "Tool inventory preserved: $toolCatalog"}
    }
    # JSON declarations only. Native formats are inventoried, never rewritten.
    foreach($name in 'mcp.json','mcp_config.json','.mcp.json','settings.json'){
        $src=Join-Path $agentHome.path $name
        if(Test-Path -LiteralPath $src -PathType Leaf){
            try{$j=Read-GaMcp $src -AllowAlternate;if($j){$mcpFiles.Add($src);$native.Add([pscustomobject]@{path=$src;servers=@($j.mcpServers.PSObject.Properties.Name)})}}catch{Write-Warning "Unparseable file preserved: $src"}
        }
    }
    foreach($name in 'config.toml','config.yaml'){
        $src=Join-Path $agentHome.path $name
        if(Test-Path -LiteralPath $src -PathType Leaf){ $names=@(); if($name -eq 'config.toml'){$names=@([regex]::Matches((Get-Content -LiteralPath $src -Raw),'(?m)^\[mcp_servers\.([^\].]+)\]' ) | ForEach-Object {$_.Groups[1].Value})}; $native.Add([pscustomobject]@{path=$src;format=$name;status='NativeConfigPreserved';servers=$names})}
    }
}
# Claude's global JSON may have private/user-specific declarations; catalog only portable definitions.
$claude=Join-Path $env:USERPROFILE '.claude.json'
if(Test-Path -LiteralPath $claude -PathType Leaf){try{$j=Read-GaMcp $claude;if($j){$mcpFiles.Add($claude);$native.Add([pscustomobject]@{path=$claude;servers=@($j.mcpServers.PSObject.Properties.Name)})}}catch{Write-Warning 'Claude global configuration preserved'}}
$bundled=Join-Path $PSScriptRoot 'assets\CyrusAsha-Skills'
if(Test-Path -LiteralPath $bundled){foreach($entry in @(Merge-GaTree $bundled (Join-Path $central 'skills') -Apply:$apply)){$changes.Add($entry)}}
if($SyncRepos -and -not $SkipRepoSync){
    # Only explicit opt-in fetches skill source repositories, never runs an installer.
    $repos=Import-PowerShellDataFile (Join-Path $PSScriptRoot 'GlobalAgents.Repositories.psd1')
    if($RepositoryNames.Count){
        $unknown=@($RepositoryNames|Where-Object{$_ -notin @($repos.Repositories.Name)})
        if($unknown.Count){throw "Unknown repository names: $($unknown -join ', ')"}
        $repos.Repositories=@($repos.Repositories|Where-Object{$_.Name -in $RepositoryNames})
    }
    $cache=$repoCache
    foreach($repo in $repos.Repositories){
        $name=if($repo.SkillPath){'CyrusAsha-skill-'+$repo.Name}else{$repo.Name}
        $dir=Join-Path $cache $name
        if(-not $apply){
            if(Test-Path -LiteralPath (Join-Path $dir '.git')){Write-Host "[CACHE] Would reuse existing repository: $dir"}
            elseif(-not(Test-Path -LiteralPath $dir)){Write-Host "[PLAN] Would fetch missing repository only on Apply: $dir";continue}
            else{Write-Warning "Non-repository cache preserved: $dir";continue}
        }
        if($apply){
            if(Test-Path -LiteralPath $dir){
                if(-not(Test-Path -LiteralPath (Join-Path $dir '.git'))){Write-Warning "Non-repository cache preserved: $dir";continue}
                if((git -C $dir remote get-url origin) -ne $repo.Url){Write-Warning "Different remote preserved: $dir";continue}
                if(git -C $dir status --porcelain){Write-Warning "Modified repository preserved: $dir";continue}
                git -C $dir pull --ff-only --quiet
                if($LASTEXITCODE){Write-Warning "Fetch failed: $name";continue}
            }else{
                [IO.Directory]::CreateDirectory($cache)|Out-Null
                git clone --depth 1 --quiet $repo.Url $dir
                if($LASTEXITCODE){Write-Warning "Clone failed: $name";continue}
            }
        }
        if(-not(Test-Path -LiteralPath $dir)){continue}
        if($repo.SkillPath){
            $src=Join-Path $dir $repo.SkillPath
            if(Test-Path -LiteralPath (Join-Path $src 'SKILL.md')){foreach($e in @(Merge-GaTree $src (Join-Path (Join-Path $central 'skills') $repo.Name) -Apply:$apply)){$changes.Add($e)}}
        }else{
            foreach($sub in $resources){foreach($e in @(Merge-GaTree (Join-Path $dir $sub) (Join-Path $central $sub) -Apply:$apply)){$changes.Add($e)}}
            foreach($f in @(Get-GaFiles $dir | Where-Object {$_.Name -eq 'SKILL.md'})){
                if($f.DirectoryName -match '[\\/](tests?|fixtures|examples|node_modules)[\\/]'){continue}
                $name=if($f.DirectoryName -eq $dir){$repo.Name}else{$f.Directory.Name}
                foreach($e in @(Merge-GaTree $f.DirectoryName (Join-Path (Join-Path $central 'skills') $name) -Apply:$apply)){$changes.Add($e)}
            }
        }
    }
}
$mcp=@(Merge-GaMcp -CentralFile (Join-Path $central 'mcp.json') -SourceFiles @($mcpFiles.ToArray()) -Apply:$apply)
Write-Host "Resource changes:"
$changes|Group-Object status|Select-Object Name,Count|Format-Table
$catalog=Read-GaMcp (Join-Path $central 'mcp.json')
$catalogNames=if($catalog){@($catalog.mcpServers.PSObject.Properties.Name)}else{@()}
$coverage=@(foreach($n in $native){[pscustomobject]@{path=$n.path;declared=@($n.servers);centralOnly=@($catalogNames|Where-Object{$_ -notin @($n.servers)});localOnly=@($n.servers|Where-Object{$_ -notin $catalogNames})}})
Write-Host "MCP catalog changes (no commands executed):"
$mcp|Group-Object status|Select-Object Name,Count|Format-Table
if($apply){
    if($LinkAgents){
        # Only recognized profile configuration homes may receive new resource links.
        # Never replace a real folder or a pre-existing link, or create new MCP launch configuration.
        foreach($agentHome in $homes|Where-Object{$_.source -eq 'profile'}){
            foreach($sub in $resources){
                $dest=Join-Path $agentHome.path $sub;$src=Join-Path $central $sub
                if(-not(Get-Item -LiteralPath $dest -Force -ErrorAction SilentlyContinue) -and (Test-Path -LiteralPath $src -PathType Container)){
                    New-Item -Path $dest -ItemType Junction -Target $src|Out-Null
                }
            }
        }
    }
    # Install only our two runtime scripts. Preserve old copies; never alter
    # PowerShell profiles or settings of already-running agents.
    foreach($name in 'GlobalAgents.Safe.ps1','init-project-files.ps1'){
        $src=Join-Path $PSScriptRoot $name;$dest=Join-Path $central $name
        if((ConvertTo-GaPath $src) -eq (ConvertTo-GaPath $dest)){continue}
        if(Test-Path -LiteralPath $dest -PathType Leaf){
            if((Get-FileHash -LiteralPath $src).Hash -eq (Get-FileHash -LiteralPath $dest).Hash){continue}
            $stage=Join-Path $central ('.runtime-stage-'+[guid]::NewGuid().ToString('N'))
            [IO.File]::Copy($src,$stage,$false)
            [IO.File]::Replace($stage,$dest,($dest+'.before-'+[guid]::NewGuid().ToString('N')))
        }else{[IO.File]::Copy($src,$dest,$false)}
    }
    $locationRecord=Set-GaLocationRecord -Central $central -RepoCache $repoCache -WorkspaceRoots $WorkspaceRoots
    Write-Host "Project-readable cache location: $locationRecord"
    # Report outside temp; no credentials or MCP values in the manifest.
    $report=[pscustomobject]@{version='1.5.0';central=$central;repositoryCache=$repoCache;locationRecord=$locationRecord;workspaceRoots=$WorkspaceRoots;count=$homes.Count;generatedAt=(Get-Date).ToString('o');agents=$homes;installedCandidates=$installed;projectLinks=$repairs;resourceChanges=@($changes.ToArray());mcpChanges=$mcp;nativeMcp=@($native.ToArray());mcpCoverage=$coverage;centralMcpNames=$catalogNames}
    $report|ConvertTo-Json -Depth 12|Set-Content -LiteralPath (Join-Path $central 'agents-manifest-v1.5.json') -Encoding UTF8
}
Write-Host 'No MCP process, package installer, or browser download was invoked. Existing conflicting files and configurations are preserved.'
