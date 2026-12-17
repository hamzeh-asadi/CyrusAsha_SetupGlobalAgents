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
    param([string]$Name,[string[]]$Key)
    $original=[IO.File]::ReadAllBytes($ConfigPath)
    $encoding=New-Object Text.UTF8Encoding($false,$true)
    $bom=$original.Length -ge 3 -and $original[0] -eq 239 -and $original[1] -eq 187 -and $original[2] -eq 191
    $offset=if($bom){3}else{0}
    $json=$encoding.GetString($original,$offset,$original.Length-$offset)
    $config=ConvertFrom-Json -InputObject $json
    $entry=$config.mcpServers.PSObject.Properties[$Name].Value
    $binding=Get-McpBinding $entry
    if(-not $binding){throw 'This server is not an eligible npx MCP.'}
    foreach($selectedKey in $Key){
        if($selectedKey -notin $binding.Keys -and (-not $entry.env -or -not $entry.env.PSObject.Properties[$selectedKey])){throw 'Key is not configured for this server.'}
        if(-not [IO.File]::Exists((Get-KeyPath $Name $selectedKey))){throw 'Save the key before connecting the server.'}
    }
    $keys=@($binding.Keys)+@($Key)|Select-Object -Unique
    $entry.command='powershell.exe'
    $entry.args=@('-NoProfile','-NonInteractive','-ExecutionPolicy','Bypass','-NoLogo','-File',$KeyManagerPath,'-Mode','Run','-Server',$Name,'-Package',$binding.Package,'-KeyNames',($keys -join ','))
    # Leave the other env fields untouched; never duplicate the selected plaintext value.
    if($entry.env){foreach($selectedKey in $Key){$entry.env.PSObject.Properties.Remove($selectedKey)}}
    $replacement=$entry|ConvertTo-Json -Depth 50 -Compress
    $updated=Set-McpEntryText $json $Name $replacement
    $check=ConvertFrom-Json -InputObject $updated
    foreach($selectedKey in $Key){
        if($check.mcpServers.PSObject.Properties[$Name].Value.env -and $check.mcpServers.PSObject.Properties[$Name].Value.env.PSObject.Properties[$selectedKey]){throw 'Validation failed.'}
    }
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
function Read-McpSelection {
    $prompt='Select a key number, or press Q to exit'
    if([Console]::IsInputRedirected -or [Console]::IsOutputRedirected){
        return (Read-Host $prompt)
    }
    [Console]::Write($prompt+': ')
    $inputNumber=''
    while($true){
        $key=[Console]::ReadKey($true)
        if($key.Key -eq [ConsoleKey]::Q -and $key.Modifiers -eq 0){
            [Console]::WriteLine('Q')
            return 'Q'
        }
        if($key.Key -eq [ConsoleKey]::Enter){
            [Console]::WriteLine()
            return $inputNumber
        }
        if($key.Key -eq [ConsoleKey]::Backspace -and $inputNumber.Length){
            $inputNumber=$inputNumber.Substring(0,$inputNumber.Length-1)
            [Console]::Write(([string][char]8)+' '+[char]8)
        }elseif($key.KeyChar -cmatch '^[0-9]$' -and $inputNumber.Length -lt 9){
            $inputNumber += $key.KeyChar
            [Console]::Write($key.KeyChar)
        }
    }
}

function Convert-GscPrivateKey {
    param([Security.SecureString]$InputValue)
    $ptr=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($InputValue)
    try{
        $raw=[Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr).Trim().Trim('"')
        $lf=[string][char]10
        $raw=$raw.Replace('\r\n',$lf).Replace('\n',$lf).Replace(([string][char]13)+$lf,$lf).Trim()
        if($raw -cnotmatch '\A-----BEGIN (PRIVATE KEY|RSA PRIVATE KEY)-----\n[A-Za-z0-9+/=\n]+\n-----END \1-----\z'){
            return $null
        }
        ConvertTo-SecureString ($raw+$lf) -AsPlainText -Force
    }finally{[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)}
}

function Invoke-McpFieldSetup {
    param([string]$Name,[string[]]$Fields)
    $values=[Collections.Generic.List[Security.SecureString]]::new()
    try{
        for($i=0;$i -lt $Fields.Count;$i++){
            $field=$Fields[$i]
            $hint=if($field -eq 'GSC_PRIVATE_KEY'){'Paste the private_key JSON value on one line with literal \n'}else{'Hidden input'}
            $inputValue=Read-Host ('{0}/{1} {2} ({3}; Enter to go back)' -f ($i+1),$Fields.Count,$field,$hint) -AsSecureString
            if(-not $inputValue -or -not $inputValue.Length){
                if($inputValue){$inputValue.Dispose()}
                Write-Host 'Cancelled. No fields saved.'
                return
            }
            if($field -eq 'GSC_PRIVATE_KEY'){
                try{$pem=Convert-GscPrivateKey $inputValue}finally{$inputValue.Dispose()}
                if(-not $pem){
                    Write-Host 'Invalid private key format. Paste the private_key JSON value with the PEM markers.' -ForegroundColor Yellow
                    return
                }
                $values.Add($pem)
            }else{
                $values.Add($inputValue)
            }
        }
        $snapshots=@(foreach($field in $Fields){
            $path=Get-KeyPath $Name $field
            $bytes=if([IO.File]::Exists($path)){[IO.File]::ReadAllBytes($path)}
            [pscustomobject]@{Path=$path; Bytes=$bytes}
        })
        $saved=0
        try{
            for($i=0;$i -lt $Fields.Count;$i++){
                Save-McpKey $Name $Fields[$i] $values[$i]
                $saved++
            }
            Set-McpKeyBinding $Name $Fields
        }catch{
            for($i=0;$i -lt $saved;$i++){
                $snap=$snapshots[$i]
                if($null -eq $snap.Bytes){[IO.File]::Delete($snap.Path)}
                else{
                    $tmp=$snap.Path+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
                    try{
                        [IO.File]::WriteAllBytes($tmp,[byte[]]$snap.Bytes)
                        [IO.File]::Replace($tmp,$snap.Path,[NullString]::Value)
                    }finally{if([IO.File]::Exists($tmp)){[IO.File]::Delete($tmp)}}
                }
            }
            throw
        }
        Write-Host ('Saved {0} field(s) securely. Restart/reconnect the MCP client to use them.' -f $Fields.Count)
    }finally{
        foreach($secure in $values){$secure.Dispose()}
    }
}function Invoke-McpKeyMenu {
    if(-not (Test-Path -LiteralPath $ConfigPath -PathType Leaf)){
        Write-Host 'Run GlobalAgents first to create the MCP configuration.' -ForegroundColor Yellow
        return 1
    }
    while($true){
        try{
            $config=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($ConfigPath))
            $entries=@(foreach($p in $config.mcpServers.PSObject.Properties){
                $binding=Get-McpBinding $p.Value
                if($binding -and $p.Name -match '^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$'){
                    $allKeys=@(@($p.Value.env.PSObject.Properties.Name)+@($binding.Keys)|Where-Object {$_ -match '^[A-Za-z_][A-Za-z0-9_]{0,127}$'}|Sort-Object -Unique)
                    $fields=@($allKeys | Sort-Object @{Expression={
                        if($_ -match '(?i)(SECRET|PASSWORD|TOKEN|PRIVATE|API_?KEY|ACCESS_?KEY)'){1}else{0}
                    }}, @{Expression={$_}})
                    if($fields.Count){
                        $savedFields=@($fields|Where-Object {
                            $_ -in $binding.Keys -and [IO.File]::Exists((Get-KeyPath $p.Name $_))
                        })
                        [pscustomobject]@{Server=$p.Name; Fields=$fields; Saved=$savedFields}
                    }                }
            })
        }catch{
            Write-Host 'Could not read the MCP configuration. Check mcp.json and open the manager again.' -ForegroundColor Red
            return 1
        }
        Write-Host ''
        Write-Host 'CyrusAsha MCP Key Manager (Windows encrypted storage)'
        if(-not $entries.Count){Write-Host 'No supported npx MCP environment keys found.'}
        for($i=0;$i -lt $entries.Count;$i++){
            $e=$entries[$i]
            $status=('{0}/{1} saved' -f $e.Saved.Count,$e.Fields.Count)
            Write-Host ('{0}. {1} [{2}]' -f ($i+1),$e.Server,$status)
        }
        $choice=Read-McpSelection
        if($null -eq $choice -or $choice.Trim() -eq 'Q'){return 0}
        if([string]::IsNullOrWhiteSpace($choice)){continue}
        $n=0
        if(-not [int]::TryParse($choice,[ref]$n) -or $n -lt 1 -or $n -gt $entries.Count){
            Write-Host 'Invalid key number. Try again.' -ForegroundColor Yellow
            continue
        }
        $selected=$entries[$n-1]
        try{
            Write-Host ('Fields: '+($selected.Fields -join ', '))
            $action=Read-Host 'Enter to set all fields | R to remove saved fields | B to go back'
            if($action -eq 'B'){continue}
            if($action -eq 'R'){
                if(-not $selected.Saved.Count){Write-Host 'No saved fields to remove.';continue}
                if((Read-Host 'Type YES to remove; Enter to go back') -ceq 'YES'){
                    foreach($field in $selected.Saved){[IO.File]::Delete((Get-KeyPath $selected.Server $field))}
                    Write-Host 'Saved fields removed. The MCP will require them on next start.'
                }
                continue
            }
            if(-not [string]::IsNullOrWhiteSpace($action)){
                Write-Host 'Action cancelled.'
                continue
            }
            Invoke-McpFieldSetup $selected.Server $selected.Fields        }catch{
            Write-Host 'Key setup did not complete. Check the configuration and retry; no key value was printed.' -ForegroundColor Red
        }
    }
}
exit (Invoke-McpKeyMenu)
