$ErrorActionPreference='Stop'
$dir=Join-Path (Split-Path -Parent $PSScriptRoot) 'pilots/github-readonly'
$client=Join-Path $dir 'GitHubReadOnly.Client.ps1'
$broker=Join-Path $dir 'GitHubReadOnly.Broker.ps1'
$hostExe=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$count=0
function Check($ok,[string]$msg){if(-not $ok){throw $msg};$script:count++}
foreach($p in @($client,$broker)){
    $err=$null;$tokens=$null
    [void][Management.Automation.Language.Parser]::ParseFile($p,[ref]$tokens,[ref]$err)
    Check (-not $err) 'Parser errors'
}
$ast=[Management.Automation.Language.Parser]::ParseFile($broker,[ref]$null,[ref]$null)
foreach($fn in $ast.FindAll({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst]},$false)){
    . ([scriptblock]::Create($fn.Extent.Text))
}
Check ((Get-ReadmeUri 'example-org/test-repo').AbsoluteUri -eq 'https://api.github.com/repos/example-org/test-repo/readme') 'Unexpected endpoint'
foreach($repo in @('../repo','user/..','user/repo?x=1','user/repo/file','https://github.com/x/y')){
    $denied=$false; try{[void](Get-ReadmeUri $repo)}catch{$denied=$true}; Check $denied 'Invalid repository accepted'
}
$sid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$denied=$false; try{Assert-IsolatedIdentity $sid $sid $sid}catch{$denied=$true}; Check $denied 'Same user accepted'
$denied=$false; try{Assert-IsolatedIdentity 'S-1-5-18' 'S-1-5-19' $sid}catch{$denied=$true}; Check $denied 'Unexpected account accepted'
$pipe='CyrusAsha-GitHub-RO-Test-'+[Guid]::NewGuid().ToString('N')
if ($PSVersionTable.PSEdition -eq 'Desktop') {
    $policyProbe=New-BrokerPipe ($pipe+'-policy') 'S-1-5-19' $sid
    try {
        $rules=$policyProbe.GetAccessControl().GetAccessRules($true,$false,[Security.Principal.SecurityIdentifier])
        Check (@($rules | Where-Object {$_.IdentityReference.Value -eq 'S-1-5-2' -and $_.AccessControlType -eq 'Deny'}).Count -eq 1) 'Remote network deny not present'
        Check (@($rules | Where-Object {$_.IdentityReference.Value -eq 'S-1-5-19' -and $_.AccessControlType -eq 'Allow' -and -not ($_.PipeAccessRights -band [IO.Pipes.PipeAccessRights]::CreateNewInstance)}).Count -eq 1) 'Client must not be able to create server instances'
    } finally { $policyProbe.Dispose() }
}
$requests=@(
 '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}',
 '{"jsonrpc":"2.0","method":"notifications/initialized"}',
 '{"jsonrpc":"2.0","id":2,"method":"tools/list"}',
 '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"create_issue","arguments":{}}}',
 '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"github_readme","arguments":{"repository":"other/repo"}}}',
 '{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"github_readme","arguments":{}}}'
)
function Send-Fixture([string[]]$InputLines,[string]$Name){
    $out=@($InputLines | & $hostExe -NoProfile -NonInteractive -File $client -PipeName $Name)
    if($LASTEXITCODE -ne 0){throw 'Client process failed'}
    @($out | ForEach-Object {ConvertFrom-Json $_})
}
$replies=@(Send-Fixture $requests $pipe)
Check ($replies.Count -eq 5) 'Unexpected responses or unsolicited output'
Check ($replies[0].result.protocolVersion -eq '2025-06-18') 'Initialize failed'
Check ($replies[1].result.tools.Count -eq 1 -and $replies[1].result.tools[0].name -eq 'github_readme') 'Non-pilot tool advertised'
Check ($replies[2].error.code -eq -32602 -and $replies[3].error.code -eq -32602) 'Write operation or scope argument accepted'
Check ($replies[4].result.isError -and $replies[4].result.content[0].text -match 'unavailable') 'Broker downtime did not fail closed'
# Same-account fake response proves the wire format only; it is not a security boundary test.
$job=Start-Job -ArgumentList $pipe -ScriptBlock {
    param($name)
    $s=[IO.Pipes.NamedPipeServerStream]::new($name,'InOut',1,'Byte','Asynchronous')
    try {
        Write-Output 'fixture-ready'
        $pending=$s.WaitForConnectionAsync()
        if(-not $pending.Wait(12000)){throw 'fixture connect timeout'}
        if($s.ReadByte() -ne 1){throw 'unexpected operation byte'}
        $body=[Text.Encoding]::UTF8.GetBytes('{"ok":true,"text":"synthetic README"}')
        $s.Write($body,0,$body.Length)
    } finally { $s.Dispose() }
}
try{
    # Wait for the synthetic listener without consuming its only connection.
    $until=[DateTime]::UtcNow.AddSeconds(7)
    while ('fixture-ready' -notin @(Receive-Job $job -Keep) -and [DateTime]::UtcNow -lt $until) { Start-Sleep -Milliseconds 100 }
    $replies=@(Send-Fixture $requests $pipe)
    $null=Wait-Job $job -Timeout 14
    Receive-Job $job -ErrorAction Stop
    Check ($job.State -eq 'Completed') 'Fixture did not complete'
    Check ($replies[4].result.isError -eq $false -and $replies[4].result.content[0].text -eq 'synthetic README') 'Permitted operation failed'
}finally{Remove-Job $job -Force}
"PASS: $count assertions. No GitHub requests, live credentials, or real account isolation claimed."
