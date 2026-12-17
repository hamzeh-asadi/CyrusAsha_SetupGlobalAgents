[CmdletBinding()]
param(
    [ValidateSet('Menu','Run')][string]$Mode = 'Menu',
    [string]$Server,
    [string]$Package,
    [string]$KeyNames,
    [string]$ConfigPath = (Join-Path $env:USERPROFILE '.agents\mcp.json'),
    [string]$StoreRoot = (Join-Path $env:LOCALAPPDATA 'CyrusAsha\GlobalAgents\McpKeys')
)
$ErrorActionPreference = 'Stop'
$KeyManagerPath = $PSCommandPath
# Prefer the stable installed copy for new bindings when it is byte-identical.
# Explicit custom configuration paths and older/missing copies keep the invoked path.
if ($Mode -eq 'Menu') {
    $defaultConfig = Join-Path $env:USERPROFILE '.agents\mcp.json'
    if ([IO.Path]::GetFullPath($ConfigPath) -ieq [IO.Path]::GetFullPath($defaultConfig)) {
        $installed = Join-Path (Split-Path -Parent $defaultConfig) 'McpKeys.ps1'
        $candidate = Get-Item -LiteralPath $installed -Force -ErrorAction SilentlyContinue
        if ($candidate -and -not $candidate.PSIsContainer -and
            -not ($candidate.Attributes -band [IO.FileAttributes]::ReparsePoint) -and
            (Get-FileHash -LiteralPath $installed).Hash -eq (Get-FileHash -LiteralPath $PSCommandPath).Hash) {
            $KeyManagerPath = $installed
        }
    }
}

function Get-KeyPath {
    param([string]$Name,[string]$Key)
    if ($Name -notmatch '^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$' -or $Key -notmatch '^[A-Za-z_][A-Za-z0-9_]{0,127}$') {
        throw 'Invalid server or environment variable name.'
    }
    Join-Path $StoreRoot ($Name+'.'+$Key+'.dpapi')
}
function Save-McpKey {
    param([string]$Name,[string]$Key,[Security.SecureString]$Value)
    if (-not $Value -or $Value.Length -eq 0) { throw 'Empty key; nothing saved.' }
    $path=Get-KeyPath $Name $Key
    [IO.Directory]::CreateDirectory($StoreRoot)|Out-Null
    $encrypted=ConvertFrom-SecureString -SecureString $Value
    $temp=$path+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    try {
        [IO.File]::WriteAllText($temp,$encrypted)
        if ([IO.File]::Exists($path)) { [IO.File]::Replace($temp,$path,[NullString]::Value) }
        else { [IO.File]::Move($temp,$path) }
    } finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) } }
}
function Get-McpBinding {
    param($Entry)
    $a=@($Entry.args)
    if ($Entry.command -in @('npx','npx.cmd') -and $a.Count -eq 2 -and $a[0] -eq '-y') {
        $pkg=$a[1]; $names=@()
    } elseif ($Entry.command -eq 'powershell.exe' -and $a.Count -eq 15 -and $a[0] -eq '-NoProfile' -and $a[5] -eq '-File' -and
              [IO.Path]::GetFileName([string]$a[6]) -in @('McpKeys.ps1','CyrusAsha_McpKeys.ps1') -and $a[7] -eq '-Mode' -and $a[8] -eq 'Run' -and $a[9] -eq '-Server' -and $a[11] -eq '-Package' -and $a[13] -eq '-KeyNames') {
        $pkg=$a[12]; $names=@($a[14] -split ',')
    } else { return }
    if ($pkg -notmatch '^(?:@[A-Za-z0-9_.-]+/)?[A-Za-z0-9_.-]+(?:@[A-Za-z0-9_.-]+)?$' -or $pkg.StartsWith('-')) { return }
    [pscustomobject]@{Package=$pkg;Keys=$names}
}
# Replace only the chosen server's object. Every other byte of the decoded
# configuration is preserved, including unrelated credentials and custom fields.
function Set-McpEntryText {
    param([string]$Json,[string]$Name,[string]$Replacement)
    $tokens=[regex]::Matches($Json,'"(?:\\.|[^"\\])*"|[{}\[\]:,]')
    $depth=0; $inServers=$false
    for($i=0;$i -lt $tokens.Count;$i++){
        $v=$tokens[$i].Value
        if($depth -eq 1 -and $v -ceq '"mcpServers"' -and $tokens[$i+2].Value -eq '{'){$inServers=$true}
        if($inServers -and $depth -eq 2 -and $v -eq ('"'+$Name+'"') -and $tokens[$i+1].Value -eq ':' -and $tokens[$i+2].Value -eq '{'){
            $start=$tokens[$i+2].Index; $d=0
            for($j=$i+2;$j -lt $tokens.Count;$j++){
                $w=$tokens[$j].Value
                if($w -in '{','['){$d++}elseif($w -in '}',']'){$d--}
                if($d -eq 0){return $Json.Substring(0,$start)+$Replacement+$Json.Substring($tokens[$j].Index+1)}
            }
        }
        if($v -in '{','['){$depth++}elseif($v -in '}',']'){$depth--;if($depth -eq 1){$inServers=$false}}
    }
    throw 'Could not locate selected server safely.'
}
function Set-McpKeyBinding {
    param([string]$Name,[string]$Key)
    $original=[IO.File]::ReadAllBytes($ConfigPath)
    $encoding=New-Object Text.UTF8Encoding($false,$true)
    $bom=$original.Length -ge 3 -and $original[0] -eq 239 -and $original[1] -eq 187 -and $original[2] -eq 191
    $offset=if($bom){3}else{0}
    $json=$encoding.GetString($original,$offset,$original.Length-$offset)
    $config=ConvertFrom-Json -InputObject $json
    $entry=$config.mcpServers.PSObject.Properties[$Name].Value
    $binding=Get-McpBinding $entry
    if(-not $binding){throw 'This server is not an eligible npx MCP.'}
    if($Key -notin $binding.Keys -and (-not $entry.env -or -not $entry.env.PSObject.Properties[$Key])){throw 'Key is not configured for this server.'}
    if(-not [IO.File]::Exists((Get-KeyPath $Name $Key))){throw 'Save the key before connecting the server.'}
    $keys=@($binding.Keys)+@($Key)|Select-Object -Unique
    $entry.command='powershell.exe'
    $entry.args=@('-NoProfile','-NonInteractive','-ExecutionPolicy','Bypass','-NoLogo','-File',$KeyManagerPath,'-Mode','Run','-Server',$Name,'-Package',$binding.Package,'-KeyNames',($keys -join ','))
    # Leave the other env fields untouched; never duplicate the selected plaintext value.
    if($entry.env){$entry.env.PSObject.Properties.Remove($Key)}
    $replacement=$entry|ConvertTo-Json -Depth 50 -Compress
    $updated=Set-McpEntryText $json $Name $replacement
    $check=ConvertFrom-Json -InputObject $updated
    if($check.mcpServers.PSObject.Properties[$Name].Value.env -and $check.mcpServers.PSObject.Properties[$Name].Value.env.PSObject.Properties[$Key]){throw 'Validation failed.'}
    $bytes=$encoding.GetBytes($updated); if($bom){$bytes=[byte[]](@(239,187,191)+$bytes)}
    $temp=$ConfigPath+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    try{
        [IO.File]::WriteAllBytes($temp,$bytes)
        if([Convert]::ToBase64String([IO.File]::ReadAllBytes($ConfigPath)) -cne [Convert]::ToBase64String($original)){throw 'Configuration changed concurrently; retry.'}
        [IO.File]::Replace($temp,$ConfigPath,[NullString]::Value)
    }finally{if([IO.File]::Exists($temp)){[IO.File]::Delete($temp)}}
}
function Start-KeyedMcp {
    param([string]$Name,[string]$NpmPackage,[string[]]$Keys)
    if($NpmPackage -notmatch '^(?:@[A-Za-z0-9_.-]+/)?[A-Za-z0-9_.-]+(?:@[A-Za-z0-9_.-]+)?$' -or $NpmPackage.StartsWith('-')){throw 'Invalid package.'}
    $node=(Get-Command node.exe -CommandType Application | Select-Object -First 1).Source
    $npx=(Get-Command npx.cmd -CommandType Application | Select-Object -First 1).Source
    $npxScript=Join-Path (Split-Path -Parent $npx) 'node_modules\npm\bin\npx-cli.js'
    if(-not [IO.File]::Exists($npxScript)){throw 'npm launcher not found. Install Node.js/npm first.'}
    $info=New-Object Diagnostics.ProcessStartInfo
    $info.FileName=$node
    $info.Arguments='"'+$npxScript+'" -y '+$NpmPackage
    $info.UseShellExecute=$false
    # Inherit the standard I/O handles unchanged: stdout belongs to MCP JSON-RPC.
    foreach($key in $Keys){
        $path=Get-KeyPath $Name $key
        if(-not [IO.File]::Exists($path)){throw 'A required MCP key is missing; run the key manager.'}
        $secure=ConvertTo-SecureString ([IO.File]::ReadAllText($path))
        $ptr=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
        try{$info.EnvironmentVariables[$key]=[Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)}
        finally{[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr);$secure.Dispose()}
    }
    try{
        $child=[Diagnostics.Process]::Start($info)
    }finally{foreach($key in $Keys){$info.EnvironmentVariables.Remove($key)}}
    try{$child.WaitForExit();return $child.ExitCode}finally{$child.Dispose()}
}

if($Mode -eq 'Run'){
    try {
        if(-not $Server -or -not $Package -or -not $KeyNames){throw 'Missing MCP launch parameters.'}
        exit (Start-KeyedMcp $Server $Package ($KeyNames -split ','))
    }catch{[Console]::Error.WriteLine('MCP key launcher failed. Check Node.js and saved keys in the key manager.');exit 1}
}
# The interactive path never prints a secret or reads it into chat.
try{
    if(-not (Test-Path -LiteralPath $ConfigPath -PathType Leaf)){throw 'Run GlobalAgents first to create the MCP configuration.'}
    $config=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($ConfigPath))
    $entries=@(foreach($p in $config.mcpServers.PSObject.Properties){
        $b=Get-McpBinding $p.Value
        if($b){foreach($k in @($p.Value.env.PSObject.Properties.Name)+@($b.Keys)|Where-Object {$_ -match '^[A-Za-z_][A-Za-z0-9_]*$'}|Select-Object -Unique){
            [pscustomobject]@{Server=$p.Name;Key=$k;Managed=($k -in $b.Keys)}
        }}
    })
    if(-not $entries.Count){Write-Host 'No supported npx MCP environment keys found.';exit 0}
    Write-Host 'CyrusAsha MCP Key Manager (Windows encrypted storage)'
    for($i=0;$i -lt $entries.Count;$i++){
        $e=$entries[$i];$status=if($e.Managed -and [IO.File]::Exists((Get-KeyPath $e.Server $e.Key))){'saved'}else{'not managed'}
        Write-Host ('{0}. {1} / {2} [{3}]' -f ($i+1),$e.Server,$e.Key,$status)
    }
    $choice=Read-Host 'Select a key number (Enter to exit)'
    if([string]::IsNullOrWhiteSpace($choice)){exit 0}
    $n=0;if(-not [int]::TryParse($choice,[ref]$n) -or $n -lt 1 -or $n -gt $entries.Count){throw 'Invalid selection.'}
    $selected=$entries[$n-1]
    if($selected.Managed -and [IO.File]::Exists((Get-KeyPath $selected.Server $selected.Key))){
        $action=Read-Host 'Enter R to remove the saved key, or press Enter to replace it'
        if($action -eq 'R'){
            if((Read-Host 'Removing disables this MCP until a new key is saved. Type YES to confirm') -ceq 'YES'){
                [IO.File]::Delete((Get-KeyPath $selected.Server $selected.Key))
                Write-Host 'Saved key removed. The MCP will require a new key on next start.'
            }
            exit 0
        }
        if($action){exit 0}
    }
    $secret=Read-Host 'Enter the new key (hidden; Enter without value to cancel)' -AsSecureString
    try{
        if($secret.Length -eq 0){exit 0}
        Save-McpKey $selected.Server $selected.Key $secret
        Set-McpKeyBinding $selected.Server $selected.Key
    }finally{$secret.Dispose()}
    Write-Host 'Saved securely. Restart/reconnect the MCP client to use the key.'
}catch{Write-Host 'Key setup did not complete. Check the configuration and retry; no key value was printed.' -ForegroundColor Red;exit 1}
