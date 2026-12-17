$ErrorActionPreference='Stop'
$KeyManagerPath=Join-Path (Split-Path -Parent $PSScriptRoot) 'McpKeys.ps1'
$ast=[Management.Automation.Language.Parser]::ParseFile($KeyManagerPath,[ref]$null,[ref]$null)
foreach($fn in $ast.FindAll({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst]},$false)){
    . ([scriptblock]::Create($fn.Extent.Text))
}
$tests=0
function Assert-True($condition,[string]$message){
    if(-not $condition){throw $message}
    $script:tests++
}
$temp=Join-Path ([IO.Path]::GetTempPath()) ('cat-mcp-test-'+[guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($temp)|Out-Null
$oldPath=$env:PATH
try{
    $StoreRoot=Join-Path $temp 'encrypted'
    $ConfigPath=Join-Path $temp 'mcp.json'
    $fixture='{"mcpServers":{"demo":{"command":"npx","args":["-y","@demo/mcp"],"env":{"TOKEN":"old-test-value","SECOND":"second-test-value"},"custom":true}, "untouched": { "command": "other", "env": {"OTHER":"untouched-test"} }}}'
    [IO.File]::WriteAllText($ConfigPath,$fixture,(New-Object Text.UTF8Encoding($true)))
    $secret=ConvertTo-SecureString 'synthetic-test-key-123' -AsPlainText -Force
    try{Save-McpKey demo TOKEN $secret}finally{$secret.Dispose()}
    $path=Get-KeyPath demo TOKEN
    Assert-True ([IO.File]::Exists($path)) 'Encrypted key missing'
    Assert-True (-not ([IO.File]::ReadAllText($path).Contains('synthetic-test-key-123'))) 'Plaintext was stored'
    Set-McpKeyBinding demo TOKEN
    $json=[IO.File]::ReadAllText($ConfigPath)
    $c=ConvertFrom-Json -InputObject $json
    Assert-True (-not $json.Contains('old-test-value')) 'Old key remained'
    Assert-True ($json.Contains('"untouched": { "command": "other", "env": {"OTHER":"untouched-test"} }')) 'Unrelated server reserialized'
    Assert-True ($c.mcpServers.demo.env.SECOND -eq 'second-test-value') 'Other env changed'
    Assert-True ($c.mcpServers.demo.custom -eq $true) 'Custom field lost'
    Assert-True ((Get-McpBinding $c.mcpServers.demo).Keys -contains 'TOKEN') 'Binding not recognized'
    Assert-True (([IO.File]::ReadAllBytes($ConfigPath))[0] -eq 239) 'BOM lost'
    $secret=ConvertTo-SecureString 'synthetic-second-key' -AsPlainText -Force
    try{Save-McpKey demo SECOND $secret}finally{$secret.Dispose()}
    Set-McpKeyBinding demo SECOND
    $c=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($ConfigPath))
    Assert-True (@((Get-McpBinding $c.mcpServers.demo).Keys).Count -eq 2) 'Second binding failed'
    $hash=(Get-FileHash -LiteralPath $ConfigPath).Hash
    Set-McpKeyBinding demo SECOND
    Assert-True ((Get-FileHash -LiteralPath $ConfigPath).Hash -eq $hash) 'Repeated binding changed config'
    $secret=ConvertTo-SecureString 'synthetic-test-key-123' -AsPlainText -Force
    try{Save-McpKey demo TOKEN $secret}finally{$secret.Dispose()}
    Assert-True ([IO.File]::Exists($path)) 'Rotation failed'
    Assert-True ([IO.Path]::GetFileName($c.mcpServers.demo.args[6]) -eq 'McpKeys.ps1') 'Unexpected launcher name'
    $legacy = $c.mcpServers.demo | ConvertTo-Json -Depth 10 | ConvertFrom-Json
    $legacy.args[6] = Join-Path $temp 'CyrusAsha_McpKeys.ps1'
    Assert-True ((Get-McpBinding $legacy).Keys -contains 'TOKEN') 'Legacy binding not recognized'
    # Menu discovery, cancellation, save and removal use only throwaway config and credentials.
    & {
        $ConfigPath=Join-Path $temp 'menu.json'
        $StoreRoot=Join-Path $temp 'menu-encrypted'
        $dynamic='{"mcpServers":{"google-search-console":{"command":"npx","args":["-y","@demo/gsc"],"env":{"GSC_PRIVATE_KEY":"","GSC_CLIENT_EMAIL":""}},"project-api":{"command":"npx","args":["-y","@demo/api"],"env":{"DEMO_API_KEY":"","PROJECT_ID":"","SERVICE_USER":""}}}}'
        [IO.File]::WriteAllText($ConfigPath,$dynamic)
        $choices=[Collections.Queue]::new()
        foreach($v in '99','1','1','2','1','1','Q'){$choices.Enqueue($v)}
        $answers=[Collections.Queue]::new()
        foreach($v in 'B','','test@example.invalid','','','project-demo','service-user','synthetic-api-secret','','test@example.invalid','-----BEGIN PRIVATE KEY-----\nZmFrZQ==\n-----END PRIVATE KEY-----','R','YES'){$answers.Enqueue($v)}
        $promptLog=[Collections.Generic.List[string]]::new()
        $beforeThirdSelection=[Collections.Generic.List[bool]]::new()
        function Read-McpSelection {
            if(-not $choices.Count){throw 'Main menu was not terminated by Q'}
            if($choices.Count -eq 4){
                $beforeThirdSelection.Add((-not (Test-Path -LiteralPath $StoreRoot) -and [IO.File]::ReadAllText($ConfigPath) -ceq $dynamic))
            }
            $choices.Dequeue()
        }
        function Read-Host {
            param([string]$Prompt,[switch]$AsSecureString)
            if(-not $answers.Count){throw 'Unexpected prompt'}
            $promptLog.Add($Prompt)
            $v=$answers.Dequeue()
            if($AsSecureString){
                if($v){ConvertTo-SecureString $v -AsPlainText -Force}else{[Security.SecureString]::new()}
            }else{$v}
        }
        Assert-True ((Invoke-McpKeyMenu) -eq 0) 'Q did not exit successfully'
        Assert-True ($choices.Count -eq 0 -and $answers.Count -eq 0) 'Menu did not consume expected navigation'
        Assert-True ($beforeThirdSelection.Count -eq 1 -and $beforeThirdSelection[0]) 'Cancel wrote data'
        $menuJson=ConvertFrom-Json ([IO.File]::ReadAllText($ConfigPath))
        Assert-True (@((Get-McpBinding $menuJson.mcpServers.'project-api').Keys).Count -eq 3) 'Three-field binding failed'
        Assert-True (@((Get-McpBinding $menuJson.mcpServers.'google-search-console').Keys).Count -eq 2) 'Two-field binding failed'
        Assert-True ((Get-ChildItem -LiteralPath $StoreRoot -Filter '*.dpapi').Count -eq 3) 'Remove did not preserve the unrelated server'
        Assert-True (@($promptLog|Where-Object {$_ -like '1/2 GSC_CLIENT_EMAIL*'}).Count -eq 2) 'Search Console email was not first'
        Assert-True (@($promptLog|Where-Object {$_ -like '3/3 DEMO_API_KEY*'}).Count -eq 1) 'API key was not last'
    }
    # Setup should copy only the public pair alongside MCP, never start the menu.
    $repo=Split-Path -Parent $PSScriptRoot
    $setup=Join-Path $repo 'CyrusAsha_GlobalAgents.ps1'
    $parseErrors=$null
    $setupAst=[Management.Automation.Language.Parser]::ParseFile($setup,[ref]$null,[ref]$parseErrors)
    Assert-True (-not $parseErrors) 'Setup parse failure'
    $deployment=$setupAst.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Install-CentralMcpKeyManager'},$true)
    Assert-True ($null -ne $deployment) 'Central launcher installer missing'
    . ([scriptblock]::Create($deployment.Extent.Text))
    $central=Join-Path $temp 'central test'
    [IO.Directory]::CreateDirectory($central)|Out-Null
    $centralMcp=Join-Path $central 'mcp.json'
    [IO.File]::WriteAllText($centralMcp,$fixture)
    $centralHash=(Get-FileHash -LiteralPath $centralMcp).Hash
    Install-CentralMcpKeyManager -SourceDirectory $repo -CentralDirectory $central
    Install-CentralMcpKeyManager -SourceDirectory $repo -CentralDirectory $central
    foreach($n in 'McpKeys.cmd','McpKeys.ps1'){
        Assert-True ((Get-FileHash -LiteralPath (Join-Path $repo $n)).Hash -eq (Get-FileHash -LiteralPath (Join-Path $central $n)).Hash) 'Launcher copy differs'
    }
    Assert-True ((Get-FileHash -LiteralPath $centralMcp).Hash -eq $centralHash) 'Setup changed MCP fixture'
    Assert-True (@(Get-ChildItem -LiteralPath $central -Force).Count -eq 3) 'Unexpected files copied'
    $changed=Join-Path $central 'McpKeys.cmd'
    [IO.File]::WriteAllText($changed,'@rem custom fixture')
    $blocked=$false
    try{Install-CentralMcpKeyManager -SourceDirectory $repo -CentralDirectory $central}catch{$blocked=$true}
    Assert-True ($blocked -and [IO.File]::ReadAllText($changed) -eq '@rem custom fixture') 'Setup overwrote a local launcher'
    # Local synthetic stdio server: no installation, network, or real secret.
    $bin=Join-Path $temp 'bin'
    $npm=Join-Path $bin 'node_modules\npm\bin'
    [IO.Directory]::CreateDirectory($npm)|Out-Null
    [IO.File]::WriteAllText((Join-Path $bin 'npx.cmd'),'@exit /b 99')
    [IO.File]::WriteAllText((Join-Path $npm 'npx-cli.js'),@"
const readline = require('node:readline');
const rl = readline.createInterface({input: process.stdin});
rl.on('line', line => {
  const ok = process.env.TOKEN === 'synthetic-test-key-123' &&
    process.env.SECOND === 'synthetic-second-key' &&
    process.argv[2] === '-y' && process.argv[3] === '@demo/mcp' &&
    JSON.parse(line).id === 42;
  process.stdout.write(JSON.stringify({ok})+'\n');
  rl.close();
  process.exitCode = ok ? 0 : 3;
});
"@)
    $env:PATH=$bin+';'+$oldPath
    function Invoke-WrapperFixture([string]$keys){
      $pi=New-Object Diagnostics.ProcessStartInfo
      $pi.FileName=(Get-Process -Id $PID).Path
      $pi.Arguments='-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "'+$KeyManagerPath+'" -Mode Run -Server demo -Package @demo/mcp -KeyNames '+$keys+' -StoreRoot "'+$StoreRoot+'"'
      $pi.UseShellExecute=$false;$pi.RedirectStandardInput=$true;$pi.RedirectStandardOutput=$true;$pi.RedirectStandardError=$true
      $previousEncoding=[Console]::InputEncoding
      try{
        [Console]::InputEncoding=New-Object Text.UTF8Encoding($false)
        $p=[Diagnostics.Process]::Start($pi)
      }finally{[Console]::InputEncoding=$previousEncoding}
      try{
        # Send MCP wire bytes directly; the shell's console encoding must not
        # add UTF-16 or a BOM before JSON when this fixture runs under PS 5.1.
        try{
          $wire=[Text.Encoding]::UTF8.GetBytes('{"id":42}' + [char]10)
          $stdin=$p.StandardInput.BaseStream
          $stdin.Write($wire,0,$wire.Length)
          $stdin.Dispose()
        }catch{}
        $out=$p.StandardOutput.ReadToEndAsync();$err=$p.StandardError.ReadToEndAsync()
        if(-not $p.WaitForExit(15000)){$p.Kill();throw 'Fixture timed out'}
        [pscustomobject]@{Exit=$p.ExitCode;Output=$out.GetAwaiter().GetResult();ErrorText=$err.GetAwaiter().GetResult()}
      }finally{$p.Dispose()}
    }
    $result=Invoke-WrapperFixture 'TOKEN,SECOND'
    Assert-True ($result.Exit -eq 0) ("Synthetic wrapper exit failed (exit code " + $result.Exit + "; stderr present: " + (-not [string]::IsNullOrWhiteSpace($result.ErrorText)) + ")")
    Assert-True ((ConvertFrom-Json $result.Output).ok -eq $true) 'Stdio or environment injection failed'
    Assert-True ([string]::IsNullOrWhiteSpace($result.ErrorText)) 'Unexpected stderr'
    $missing=Invoke-WrapperFixture 'TOKEN,NO_SUCH_KEY'
    Assert-True ($missing.Exit -ne 0 -and [string]::IsNullOrWhiteSpace($missing.Output)) 'Missing key did not fail closed'
    Assert-True (-not ($missing.ErrorText -match 'synthetic-test-key')) 'Key leaked in diagnostic'
    Write-Host "PASS: $tests assertions"
}finally{
    $env:PATH=$oldPath
    $resolved=[IO.Path]::GetFullPath($temp)
    $base=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')+'\'
    if($resolved.StartsWith($base,[StringComparison]::OrdinalIgnoreCase) -and [IO.Path]::GetFileName($resolved) -match '^cat-mcp-test-[0-9a-f]{32}$'){
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}