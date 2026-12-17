$ErrorActionPreference='Stop'
$KeyManagerPath=Join-Path (Split-Path -Parent $PSScriptRoot) 'CyrusAsha_McpKeys.ps1'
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