#Requires -Version 5.1
# Safe, additive shared-resource management. Dot-sourcing never writes.
function ConvertTo-GaPath {
    param([Parameter(Mandatory)][string]$Path)
    $p = [IO.Path]::GetFullPath([Environment]::ExpandEnvironmentVariables($Path))
    # Resolve existing junctions in every ancestor; reject loops.
    for ($round=0; $round -lt 32; $round++) {
        $root=[IO.Path]::GetPathRoot($p); $parts=$p.Substring($root.Length).Split([char[]]@('\','/'),[StringSplitOptions]::RemoveEmptyEntries)
        $cur=$root; $changed=$false
        for($i=0;$i -lt $parts.Count;$i++){
            $cur=Join-Path $cur $parts[$i]
            $item=Get-Item -LiteralPath $cur -Force -ErrorAction SilentlyContinue
            if($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){
                $target=@($item.Target)[0]
                if(-not $target){throw "Unresolved reparse point: $cur"}
                if($target.StartsWith('\??\')){$target=$target.Substring(4)}
                if($target.StartsWith('\\?\')){$target=$target.Substring(4)}
                if(-not [IO.Path]::IsPathRooted($target)){$target=Join-Path (Split-Path $cur -Parent) $target}
                for($j=$i+1;$j -lt $parts.Count;$j++){$target=Join-Path $target $parts[$j]}
                $p=[IO.Path]::GetFullPath($target); $changed=$true; break
            }
        }
        if(-not $changed){if($p -eq [IO.Path]::GetPathRoot($p)){return $p};return $p.TrimEnd('\')}
    }
    throw "Too many reparse points: $Path"
}
function Test-GaUnder {
    param([string]$Path,[string]$Base)
    if(-not $Base){return $false}
    $p=[IO.Path]::GetFullPath($Path).TrimEnd('\'); $b=[IO.Path]::GetFullPath($Base).TrimEnd('\')
    return $p.Equals($b,[StringComparison]::OrdinalIgnoreCase) -or $p.StartsWith($b+'\',[StringComparison]::OrdinalIgnoreCase)
}
function Test-GaTemp {
    param([string]$Path)
    $physical=ConvertTo-GaPath $Path
    $bases=@($env:TEMP,$env:TMP,(Join-Path $env:USERPROFILE 'AppData\Local\Temp'),(Join-Path $env:LOCALAPPDATA 'Temp'))
    foreach($scope in 'User','Machine'){foreach($name in 'TEMP','TMP'){$bases += [Environment]::GetEnvironmentVariable($name,$scope)}}
    foreach($b in $bases){if($b){$b=[Environment]::ExpandEnvironmentVariables($b); if(Test-GaUnder $physical $b){return $true}}}
    # Packaged/sandbox tool hosts may change LOCALAPPDATA/TEMP per invocation.
    return $physical -match '(?i)(^|[\\/])(Temp|Tmp)([\\/]|$)'
}
function Get-GaCentral {
    param([string]$Explicit)
    $choice=$Explicit
    if(-not $choice){$choice=$env:GLOBAL_AGENTS_ROOT}
    if(-not $choice){$choice=$env:CYRUSAHA_CENTRAL_ROOT}
    if(-not $choice){$choice=Join-Path $env:USERPROFILE '.agents'}
    if(Test-GaTemp $choice){throw "Refusing temporary central path: $choice"}
    $physical=ConvertTo-GaPath $choice
    if(-not (Test-Path -LiteralPath $physical -PathType Container)){throw "Central folder must already exist: $physical. Create and choose it explicitly; no automatic migration."}
    if((Split-Path $physical -Leaf) -ne '.agents'){throw "Central directory must be named .agents: $physical"}
    return $physical
}
function Get-GaLocationRecord {
    param([Parameter(Mandatory)][string]$Central)
    $path=Join-Path $Central 'cache-location.json'
    if(Test-Path -LiteralPath $path -PathType Leaf){
        if((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Location record cannot be a link.'}
        $record=Get-Content -LiteralPath $path -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
        if($record.schemaVersion -ne 1){throw 'Unknown cache-location schema; preserve file and review.'}
        return $record
    }
    return $null
}
function Get-GaWorkspaceRoots {
    param([Parameter(Mandatory)][string]$Central,[string[]]$Explicit=@())
    $roots=@($Explicit|Where-Object{$_})
    if(-not $roots.Count){
        foreach($raw in @($env:GLOBAL_AGENTS_WORKSPACE_ROOTS,$env:CYRUSAHA_WORKSPACE_ROOTS)){
            if($raw){$roots += @($raw -split ';'|Where-Object{$_})}
        }
    }
    if(-not $roots.Count){
        $record=Get-GaLocationRecord $Central
        if($record){$roots=@($record.workspaceRoots|Where-Object{$_})}
    }
    if(-not $roots.Count){
        foreach($name in 'Projects','source\repos','workspace','repos','Documents\Projects'){
            $roots += Join-Path $env:USERPROFILE $name
        }
        foreach($d in [IO.DriveInfo]::GetDrives()){
            if($d.IsReady -and $d.DriveType -eq 'Fixed'){foreach($name in 'Projects','Workspace','repos','VS-Project'){$roots += Join-Path $d.RootDirectory.FullName $name}}
        }
        $cwd=(Get-Location).Path
        if((Test-Path -LiteralPath (Join-Path $cwd '.git')) -or (Test-Path -LiteralPath (Join-Path $cwd '.agents'))){$roots += $cwd}
    }
    $resolved=@(foreach($r in $roots|Select-Object -Unique){
        if(Test-Path -LiteralPath $r -PathType Container){
            if(Test-GaTemp $r){throw "Temporary workspace root is forbidden: $r"}
            ConvertTo-GaPath $r
        }
    })
    return @($resolved|Select-Object -Unique)
}
function Set-GaLocationRecord {
    param([Parameter(Mandatory)][string]$Central,[Parameter(Mandatory)][string]$RepoCache,[string[]]$WorkspaceRoots)
    $real=ConvertTo-GaPath $RepoCache
    if(Test-GaTemp $real){throw 'Cannot record a temporary repository cache.'}
    $path=Join-Path $Central 'cache-location.json'
    $old=Get-GaLocationRecord $Central
    if(-not $PSBoundParameters.ContainsKey('WorkspaceRoots')){$WorkspaceRoots=if($old){@($old.workspaceRoots)}else{@()}}
    $doc=[ordered]@{
        schemaVersion=1
        centralRoot=(ConvertTo-GaPath $Central)
        repositoryCacheRoot=$real
        repositoryCacheAlias=(Join-Path $Central '.cache\repos')
        workspaceRoots=@($WorkspaceRoots|Where-Object{$_}|Select-Object -Unique)
        purpose='Optional downloaded repository source cache; not installed skills or native agent application caches.'
    }
    $json=$doc|ConvertTo-Json -Depth 5
    if(Test-Path -LiteralPath $path -PathType Leaf){
        $current=Get-Content -LiteralPath $path -Raw -Encoding UTF8
        if($current.Trim() -eq $json.Trim()){return $path}
    }
    $stage=Join-Path $Central ('.cache-location-stage-'+[guid]::NewGuid().ToString('N')+'.json')
    [IO.File]::WriteAllText($stage,$json,(New-Object Text.UTF8Encoding($false)))
    if(Test-Path -LiteralPath $path -PathType Leaf){[IO.File]::Replace($stage,$path,($path+'.before-'+[guid]::NewGuid().ToString('N')))}
    else{[IO.File]::Move($stage,$path)}
    return $path
}
function Get-GaRepoCache {
    param([Parameter(Mandatory)][string]$Central,[string]$Explicit,[string[]]$ManagedRoots)
    $original=Join-Path $Central '.cache\repos'
    $item=Get-Item -LiteralPath $original -Force -ErrorAction SilentlyContinue
    $existing=$null
    if($item){
        if(-not(Test-Path -LiteralPath $original -PathType Container)){throw "Existing repo cache link is inaccessible: $original. Do not create a second cache."}
        if(Test-GaTemp $original){throw "Unsafe temporary repo cache: $original"}
        $existing=ConvertTo-GaPath $original
    }
    $choice=$Explicit
    if(-not $choice){$choice=$env:GLOBAL_AGENTS_REPO_CACHE}
    if(-not $choice){$record=Get-GaLocationRecord $Central;if($record){$choice=$record.repositoryCacheRoot}}
    if($choice){
        if(Test-GaTemp $choice){throw "Refusing temporary repo cache: $choice"}
        $target=ConvertTo-GaPath $choice
        if(-not(Test-Path -LiteralPath ([IO.Path]::GetPathRoot($target)) -PathType Container)){throw "Repository cache drive is unavailable: $target; no duplicate will be created."}
        if($existing -and $existing -ne $target){throw "Two repo cache locations would exist. Migrate the existing cache first: $existing -> $target"}
        return $target
    }
    # Discovery is read-only. A previously moved cache is preferred even if the
    # historical .cache\repos junction was removed after an application reset.
    if(-not $PSBoundParameters.ContainsKey('ManagedRoots')){
        $ManagedRoots=@(foreach($drive in [IO.DriveInfo]::GetDrives()){
            if($drive.DriveType -eq 'Fixed' -and $drive.IsReady){
                $root=Join-Path $drive.RootDirectory.FullName 'Program Files\CyrusAsha-AI-Agents'
                if(Test-Path -LiteralPath $root -PathType Container){$root}
            }
        })
    }
    $candidates=@(foreach($root in $ManagedRoots|Select-Object -Unique){
        if(Test-Path -LiteralPath $root -PathType Container){
            $path=Join-Path $root 'SharedCache\repos'
            if(Test-GaTemp $path){throw "Unsafe candidate repo cache: $path"}
            ConvertTo-GaPath $path
        }
    })
    $found=@($candidates|Where-Object{Test-Path -LiteralPath $_ -PathType Container}|Select-Object -Unique)
    if($found.Count -gt 1){throw 'Multiple managed repository caches detected; specify -RepoCacheRoot after review.'}
    if($found.Count -eq 1){
        if($existing -and $existing -ne $found[0]){throw "Existing repository cache and managed cache differ. Resolve before synchronizing: $existing and $($found[0])"}
        return $found[0]
    }
    if($existing){return $existing}
    if($candidates.Count -gt 1){throw 'Multiple managed agent folders; specify -RepoCacheRoot.'}
    if($candidates.Count -eq 1){return $candidates[0]}
    return (ConvertTo-GaPath $original)
}
function Find-GaCandidateDirs {
    param([string[]]$Roots,[int]$Depth=3,[int]$Limit=20000)
    $visited=@{}; $queue=New-Object 'System.Collections.Generic.Queue[object]'
    foreach($r in $Roots|Where-Object{$_}|Select-Object -Unique){if(Test-Path -LiteralPath $r -PathType Container){try{$resolved=ConvertTo-GaPath $r;if(-not(Test-GaTemp $resolved) -and -not(Test-GaUnder $resolved $env:windir)){$queue.Enqueue(@($resolved,0))}}catch{}}}
    $n=0
    while($queue.Count -and $n -lt $Limit){
        $pair=$queue.Dequeue();$dir=[string]$pair[0];$level=[int]$pair[1]
        # Queue roots are canonical and child junctions are never traversed.
        $real=$dir; if($real -match '(?i)(^|[\\/])(Temp|Tmp)([\\/]|$)'){continue}
        if($visited.ContainsKey($real)){continue};$visited[$real]=$true;$n++
        $dir
        if($level -ge $Depth){continue}
        foreach($child in @(Get-ChildItem -LiteralPath $dir -Directory -Force -ErrorAction SilentlyContinue)){
            if(($child.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $child.Name -match '^(Windows|WinSxS|System Volume Information|\$Recycle\.Bin|Recovery|Users|Documents|Pictures|Videos|Music|Downloads|Google Drive|OneDrive|\.git|\.agents|node_modules|\.cache|cache|caches|SharedCache|GPUCache|Code Cache|logs?|temp|tmp|bin|obj|dist|build|packages|\.vs|\.venv|venv|vendor|VS-Project|WindowsApps|Microsoft|Installer)$' -or $child.Name -like '.agents.before-*'){continue}
            $queue.Enqueue(@($child.FullName,($level+1)))
        }
    }
    if($queue.Count){Write-Warning "Discovery directory limit reached ($Limit); narrow with -ScanRoots or raise -DiscoveryLimit."}
}
function Test-GaUnknownHome {
    param([string]$Path)
    if(Test-Path -LiteralPath (Join-Path $Path '.git')){return $false}
    foreach($n in 'mcp.json','mcp_config.json','.mcp.json'){$f=Join-Path $Path $n;if(Test-Path -LiteralPath $f -PathType Leaf){try{if(Read-GaMcp $f -AllowAlternate){return $true}}catch{}}}
    $skills=Join-Path $Path 'skills'
    if(Test-Path -LiteralPath $skills -PathType Container){
        foreach($d in @(Get-ChildItem -LiteralPath $skills -Directory -ErrorAction SilentlyContinue|Select-Object -First 40)){if(Test-Path -LiteralPath (Join-Path $d.FullName 'SKILL.md')){return $true}}
    }
    $agents=Join-Path $Path 'agents'
    return (Test-Path -LiteralPath $agents -PathType Container) -and ((Test-Path -LiteralPath (Join-Path $Path 'config.toml')) -or (Test-Path -LiteralPath (Join-Path $Path 'config.yaml')) -or (Test-Path -LiteralPath (Join-Path $Path 'settings.json')))
}
function Get-GaAgentKey {
    param([string]$Name)
    $key=($Name -replace '(?i)[\s._-]*\d+(?:\.\d+)+.*$','') -replace '[^a-zA-Z0-9]',''
    for($i=0;$i -lt 3;$i++){$key=$key -replace '(?i)(terminal|desktop|ai|app|cli)$',''}
    return $key.ToLowerInvariant()
}
function Get-GaInstalledCandidates {
    # All folders inside the user-managed AI agents installation root are
    # candidates, even when the app has no MCP or skill support yet.
    $candidates=@{}
    foreach($d in [IO.DriveInfo]::GetDrives()){
        if($d.IsReady -and $d.DriveType -eq 'Fixed'){
            $root=Join-Path $d.RootDirectory.FullName 'Program Files\CyrusAsha-AI-Agents'
            if(Test-Path -LiteralPath $root -PathType Container){
                foreach($dir in Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue){
                    $exe=@(Get-ChildItem -LiteralPath $dir.FullName -File -Filter '*.exe' -ErrorAction SilentlyContinue | Where-Object{$_.BaseName -notmatch '(?i)uninstall|update|repair|setup|crash|installer'})
                    if($exe.Count){$key=Get-GaAgentKey $dir.Name;$candidates[$key]=[pscustomobject]@{name=$dir.Name;key=$key;path=$dir.FullName;version='';source='managed-root'}}
                }
            }
        }
    }
    # Correlate installed names with actual resource-marker profiles. This
    # catches a new brand even if its installer omitted InstallLocation.
    $dataRoots=@($env:USERPROFILE,(Join-Path $env:USERPROFILE 'AppData\Roaming'),(Join-Path $env:USERPROFILE 'AppData\Local'))
    $profileKeys=@{}
    foreach($root in $dataRoots){
        foreach($dir in @(Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction SilentlyContinue)){
            $key=Get-GaAgentKey $dir.Name
            if($key -and (Test-GaUnknownHome $dir.FullName)){$profileKeys[$key]=$dir.FullName}
        }
    }
    foreach($reg in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall','HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall','HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall'){
        foreach($k in @(Get-ChildItem -LiteralPath $reg -ErrorAction SilentlyContinue)){
            $info=Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction SilentlyContinue
            if(-not $info.DisplayName){continue}
            $key=Get-GaAgentKey $info.DisplayName
            if($candidates.ContainsKey($key)){$candidates[$key].name=$info.DisplayName;$candidates[$key].version=$info.DisplayVersion;$candidates[$key].source='managed-root+registry'}
            elseif($profileKeys.ContainsKey($key)){$candidates[$key]=[pscustomobject]@{name=$info.DisplayName;key=$key;path=$info.InstallLocation;version=$info.DisplayVersion;source='registry+resource-marker'}}
        }
    }
    return @($candidates.Values|Sort-Object name)
}
function Get-GaHomes {
    param([string]$Central,[string[]]$ExtraRoots=@(),[switch]$DeepScan,[int]$DiscoveryDepth=5,[int]$DiscoveryLimit=20000)
    $found=@{}
    $known=@('.freebuff','.codebuff','.claude','.cursor','.codex','.gemini','.windsurf','.cline','.roo','.continue','.amazonq','.trae','.hermes','.antigravity','.free-pi','.pi','.copilot','.goose','.aider','.junie','.codeium','.opencode','.qwen','.minimax','.config\opencode','.config\codex','.config\gemini','.gemini\antigravity','.free-pi\agent','.pi\agent')
    $markers=@('skills','agents','subagents','rules','commands','hooks','mcp.json','mcp_config.json','.mcp.json','mcp-tool-list.json','settings.json','config.toml','config.yaml')
    $add={
        param([string]$Path,[string]$Kind)
        if(-not (Test-Path -LiteralPath $Path -PathType Container)){return}
        try{$p=ConvertTo-GaPath $Path; if((Test-GaTemp $p) -or (Test-GaUnder $p $Central)){return}}catch{return}
        if($found.ContainsKey($p)){return}
        $m=@($markers | Where-Object{Test-Path -LiteralPath (Join-Path $p $_)})
        if($m.Count -eq 0){return}
        $found[$p]=[pscustomobject]@{path=$p;alias=$Path;source=$Kind;markers=$m}
    }
    foreach($rel in $known){& $add (Join-Path $env:USERPROFILE $rel) 'profile'}
    # The physical user AppData is also checked when execution runs in a sandbox.
    foreach($base in @($env:APPDATA,$env:LOCALAPPDATA,(Join-Path $env:USERPROFILE 'AppData\Roaming'),(Join-Path $env:USERPROFILE 'AppData\Local'))){
        if($base){foreach($rel in @('freebuff','codebuff','Cursor','Codeium\Windsurf','Programs\freebuff','QwenWork','MiniMax','Antigravity')){& $add (Join-Path $base $rel) 'appdata'}}
    }
    $roots=@($ExtraRoots)
    foreach($d in [IO.DriveInfo]::GetDrives()){
        if($d.DriveType -ne 'Fixed' -or -not $d.IsReady){continue}
        foreach($rel in $known){& $add (Join-Path $d.RootDirectory.FullName $rel) 'drive-root'; & $add (Join-Path (Join-Path (Join-Path $d.RootDirectory.FullName 'Users') $env:USERNAME) $rel) 'drive-profile'}
        $roots += Join-Path $d.RootDirectory.FullName 'Program Files\CyrusAsha-AI-Agents'
        $roots += Join-Path $d.RootDirectory.FullName 'Agents'
    }
    foreach($root in ($roots|Where-Object{$_}|Select-Object -Unique)){
        if(-not(Test-Path -LiteralPath $root -PathType Container)){continue}
        & $add $root 'explicit-or-moved'
        foreach($child in @(Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction Stop)){
            & $add $child.FullName 'explicit-or-moved'
            foreach($rel in @('agent','config','userdata','UserData','.agents')+$known){& $add (Join-Path $child.FullName $rel) 'explicit-or-moved'}
        }
    }
    # Match newly installed agents to their own profile directories, even if
    # the resource folders are currently empty.
    $installed=@(Get-GaInstalledCandidates)
    $keys=@($installed.key)
    foreach($base in @($env:USERPROFILE,(Join-Path $env:USERPROFILE 'AppData\Roaming'),(Join-Path $env:USERPROFILE 'AppData\Local'))){
        foreach($dir in @(Get-ChildItem -LiteralPath $base -Directory -Force -ErrorAction SilentlyContinue)){
            $key=Get-GaAgentKey $dir.Name
            if($key -in $keys){& $add $dir.FullName 'installed-agent-profile'}
        }
    }
    # Discover new brands from structural evidence, not a fixed list.
    $autoRoots=@($env:USERPROFILE,(Join-Path $env:USERPROFILE 'AppData\Local'),(Join-Path $env:USERPROFILE 'AppData\Roaming'))+$roots
    foreach($d in [IO.DriveInfo]::GetDrives()){
        if($d.DriveType -eq 'Fixed' -and $d.IsReady){
            $autoRoots += @((Join-Path $d.RootDirectory.FullName 'Program Files'),(Join-Path $d.RootDirectory.FullName 'Program Files (x86)'),(Join-Path $d.RootDirectory.FullName 'ProgramData'))
            if($DeepScan){$autoRoots += $d.RootDirectory.FullName}
        }
    }
    foreach($reg in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall','HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall','HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall'){
        foreach($k in @(Get-ChildItem -LiteralPath $reg -ErrorAction SilentlyContinue)){
            $info=Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction SilentlyContinue
            if($info.InstallLocation -and (Test-Path -LiteralPath $info.InstallLocation -PathType Container)){$autoRoots += $info.InstallLocation}
        }
    }
    # Runtime, package, and PATH discovery: metadata only, never start commands.
    foreach($dir in ($env:PATH -split ';')){if($dir -and (Test-Path -LiteralPath $dir -PathType Container)){$autoRoots += $dir}}
    foreach($proc in Get-Process -ErrorAction SilentlyContinue){
        try{if($proc.Path){$autoRoots += Split-Path $proc.Path -Parent}}catch{}
    }
    if(Get-Command Get-AppxPackage -ErrorAction SilentlyContinue){
        try{foreach($pkg in @(Get-AppxPackage -ErrorAction Stop)){if($pkg.InstallLocation){$autoRoots += $pkg.InstallLocation}}}catch{Write-Warning "Appx package inventory unavailable; other discovery methods continue."}
    }
    foreach($base in @((Join-Path $env:USERPROFILE 'AppData\Roaming\npm\node_modules'),(Join-Path $env:USERPROFILE '.local\share\uv\tools'))){
        if(Test-Path -LiteralPath $base -PathType Container){$autoRoots += $base}
    }
    $depth=if($DeepScan){$DiscoveryDepth}else{2}
    foreach($candidate in Find-GaCandidateDirs -Roots $autoRoots -Depth $depth -Limit $DiscoveryLimit){
        if($found.ContainsKey($candidate)){continue}
        if(Test-GaUnknownHome $candidate){& $add $candidate 'auto-marker'}
    }
    return @($found.Values | Sort-Object path)
}
function Get-GaFiles {
    param([string]$Root)
    # Do not follow a nested link, cache, or git tree; never silently act on an incomplete enumeration.
    $queue=New-Object 'System.Collections.Generic.Queue[string]'
    $queue.Enqueue($Root)
    while($queue.Count){
        $dir=$queue.Dequeue()
        foreach($i in Get-ChildItem -LiteralPath $dir -Force -ErrorAction Stop){
            if(($i.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $i.Name -in @('.git','node_modules','.cache')){continue}
            if($i.PSIsContainer){$queue.Enqueue($i.FullName)}else{$i}
        }
    }
}
function Merge-GaTree {
    param([string]$Source,[string]$Destination,[switch]$Apply)
    if(-not(Test-Path -LiteralPath $Source -PathType Container)){return}
    $s=ConvertTo-GaPath $Source; $d=ConvertTo-GaPath $Destination
    if($s -eq $d){return}
    if((Test-GaTemp $d) -or (Test-GaUnder $d $s) -or (Test-GaUnder $s $d)){throw "Unsafe merge roots: $s -> $d"}
    foreach($file in Get-GaFiles $s){
        $relative=$file.FullName.Substring($s.Length).TrimStart('\')
        $target=Join-Path $d $relative
        $targetReal=ConvertTo-GaPath $target
        if(-not(Test-GaUnder $targetReal $d)){throw "Destination escape: $target"}
        if(Test-Path -LiteralPath $target){
            if(-not(Test-Path -LiteralPath $target -PathType Leaf) -or (Get-FileHash -LiteralPath $file.FullName).Hash -ne (Get-FileHash -LiteralPath $target).Hash){
                [pscustomobject]@{status='ConflictKept';source=$file.FullName;destination=$target}
            }
            continue
        }
        if($Apply){
            [IO.Directory]::CreateDirectory((Split-Path $target -Parent))|Out-Null
            # The false flag refuses a concurrent overwrite.
            [IO.File]::Copy($file.FullName,$target,$false)
        }
        [pscustomobject]@{status=if($Apply){'Added'}else{'WouldAdd'};source=$file.FullName;destination=$target}
    }
}
function Read-GaMcp {
    param([string]$File,[switch]$AllowAlternate)
    if(-not(Test-Path -LiteralPath $File -PathType Leaf)){return $null}
    $obj=Get-Content -LiteralPath $File -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
    if(-not $obj.mcpServers){if($AllowAlternate -and $obj.servers -and $obj.servers -isnot [array]){return [pscustomobject]@{mcpServers=$obj.servers}};return $null}
    return $obj
}
function Test-GaPortableMcp {
    param($Entry)
    # Do not spread credentials; only declarations with no environment secrets or obvious inline credentials.
    if($Entry.env -and @($Entry.env.PSObject.Properties).Count){return $false}
    if($Entry.headers -and @($Entry.headers.PSObject.Properties).Count){return $false}
    if($Entry.PSObject.Properties.Name -match '(?i)token|password|secret|api.?key|auth'){return $false}
    if(($Entry | ConvertTo-Json -Depth 30 -Compress) -match '(?i)bearer |--(?:access-token|token|api-key|password|secret)|https?://[^/"]+:[^/"]+@|[?&](?:token|key|secret)='){return $false}
    return $true
}
function Merge-GaMcp {
    param([string]$CentralFile,[string[]]$SourceFiles,[switch]$Apply)
    $exists=Test-Path -LiteralPath $CentralFile -PathType Leaf
    $baseline=if($exists){(Get-FileHash -LiteralPath $CentralFile).Hash}else{$null}
    $central=if($exists){Read-GaMcp $CentralFile}else{[pscustomobject]@{mcpServers=[pscustomobject]@{}}}
    if(-not $central){throw "Existing MCP file lacks mcpServers; preserved without change."}
    $changed=$false
    foreach($src in $SourceFiles){
        if((ConvertTo-GaPath $src) -eq (ConvertTo-GaPath $CentralFile)){continue}
        try{$obj=Read-GaMcp $src -AllowAlternate}catch{[pscustomobject]@{status='InvalidPreserved';source=$src;name=''};continue}
        if(-not $obj){continue}
        foreach($prop in $obj.mcpServers.PSObject.Properties){
            $name=$prop.Name; $old=$central.mcpServers.PSObject.Properties[$name]
            if($old){
                if(($old.Value|ConvertTo-Json -Depth 30 -Compress) -ne ($prop.Value|ConvertTo-Json -Depth 30 -Compress)){[pscustomobject]@{status='ConflictKept';source=$src;name=$name}}
                continue
            }
            if(-not(Test-GaPortableMcp $prop.Value)){[pscustomobject]@{status='PrivateDefinitionPreserved';source=$src;name=$name};continue}
            $central.mcpServers | Add-Member -NotePropertyName $name -NotePropertyValue $prop.Value
            $changed=$true
            [pscustomobject]@{status=if($Apply){'Added'}else{'WouldAdd'};source=$src;name=$name}
        }
    }
    if($Apply -and $changed){
        # Write only on an actual addition. Keep the old file backup; never delete it.
        $parent=Split-Path -Parent $CentralFile
        $staged=Join-Path $parent ('.mcp-staged-'+[guid]::NewGuid().ToString('N')+'.json')
        $json=$central|ConvertTo-Json -Depth 50
        [IO.File]::WriteAllText($staged,$json,(New-Object Text.UTF8Encoding($false)))
        $null=Read-GaMcp $staged
        if($exists){
            if((Get-FileHash -LiteralPath $CentralFile).Hash -ne $baseline){throw "MCP changed concurrently; preserving original and staged file."}
            $backup=$CentralFile+'.before-'+[guid]::NewGuid().ToString('N')
            [IO.File]::Replace($staged,$CentralFile,$backup)
        }else{[IO.File]::Move($staged,$CentralFile)}
    }
}
function Repair-GaLink {
    param([string]$LinkPath,[string]$Central,[switch]$Apply,[switch]$CreateMissing)
    $target=Get-GaCentral $Central
    $item=Get-Item -LiteralPath $LinkPath -Force -ErrorAction SilentlyContinue
    if($item){
        if(-not($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){return 'RegularFolderPreserved'}
        try{$old=ConvertTo-GaPath $LinkPath}catch{return 'UnresolvedLinkPreserved'}
        if($old -eq $target){return 'Healthy'}
        if(-not(Test-GaTemp $old)){return 'OtherTargetPreserved'}
    }elseif(-not $CreateMissing){return 'MissingPreserved'}
    if(-not $Apply){return 'WouldRepair'}
    $backup=$null
    if($item){
        # Rename the junction itself; never remove the target or the original link.
        $backup=$LinkPath+'.before-'+[guid]::NewGuid().ToString('N')
        [IO.Directory]::Move($LinkPath,$backup)
    }
    try{
        New-Item -Path $LinkPath -ItemType Junction -Target $target -ErrorAction Stop|Out-Null
        if((ConvertTo-GaPath $LinkPath) -ne $target){throw 'Link verification failed'}
        return 'Repaired'
    }catch{
        if($backup -and -not(Test-Path -LiteralPath $LinkPath)){[IO.Directory]::Move($backup,$LinkPath)}
        throw
    }
}
function Get-GaProjectLinks {
    param([string[]]$Roots)
    foreach($root in ($Roots|Select-Object -Unique)){
        if(-not(Test-Path -LiteralPath $root -PathType Container)){continue}
        # Bounded scan, skipping directory links and build/cache trees.
        $queue=New-Object 'System.Collections.Generic.Queue[object]'
        $queue.Enqueue(@($root,0))
        while($queue.Count){
            $pair=$queue.Dequeue();$dir=[string]$pair[0];$depth=[int]$pair[1]
            foreach($i in Get-ChildItem -LiteralPath $dir -Directory -Force -ErrorAction Stop){
                if($i.Name -eq '.agents'){$i.FullName;continue}
                if($depth -lt 3 -and -not($i.Attributes -band [IO.FileAttributes]::ReparsePoint) -and $i.Name -notmatch '^(\.git|\.vs|node_modules|bin|obj|packages|\.cache|dist|build)$' -and $i.Name -notlike '.agents.before-*'){$queue.Enqueue(@($i.FullName,($depth+1)))}
            }
        }
    }
}
