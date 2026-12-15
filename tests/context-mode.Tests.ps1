# Isolated test: AST-load only Add-ContextModeMcp; no setup, network or user files.
$ErrorActionPreference='Stop'
$p=Join-Path (Split-Path -Parent $PSScriptRoot) 'CyrusAsha_GlobalAgents.ps1'
$t=$null;$e=$null
$ast=[System.Management.Automation.Language.Parser]::ParseFile($p,[ref]$t,[ref]$e)
if($e.Count){throw "Parse errors: $e"}
$f=$ast.Find({param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Add-ContextModeMcp'},$true)
if(!$f){throw 'Missing append helper'}
. ([scriptblock]::Create($f.Extent.Text))
$root=Join-Path ([IO.Path]::GetTempPath()) ('cat-context-test-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root|Out-Null
$path=Join-Path $root 'mcp.json'
$count=0
function Assert($b,$message){if(!$b){throw $message};$script:count++}
try{
    $enc=New-Object System.Text.UTF8Encoding($false,$true)
    $src='{"outer":{"mcpServers":{"fake":{}}},"mcpServers":{"old":{"env":{"TOKEN":"example { } \" quoted"},"args":["x",{"a":[1,2]}]}},"other":true}'
    [IO.File]::WriteAllText($path,$src,$enc)
    Assert (Add-ContextModeMcp $path) 'Append failed'
    $out=[IO.File]::ReadAllText($path)
    $obj=$out|ConvertFrom-Json
    Assert ($obj.mcpServers.'context-mode'.command -eq 'context-mode') 'MCP command'
    Assert ($obj.mcpServers.old.env.TOKEN -eq 'example { } " quoted') 'Existing value changed'
    Assert (($obj.mcpServers.PSObject.Properties.Name|Select-Object -Last 1) -eq 'context-mode') 'Not appended'
    Assert ($out -replace ',\s*"context-mode": \{ "command": "context-mode", "args": \[\] \}\s*','' -ceq $src) 'Existing text changed'
    $hash=(Get-FileHash -LiteralPath $path).Hash
    Assert (!(Add-ContextModeMcp $path)) 'Second run not idempotent'
    Assert ((Get-FileHash -LiteralPath $path).Hash -eq $hash) 'Second run changed bytes'
    $custom='{"mcpServers":{"context-mode":{"command":"custom","args":["custom"]},"other":{"command":"other"}}}'
    [IO.File]::WriteAllText($path,$custom,$enc)
    Assert (!(Add-ContextModeMcp $path)) 'Custom entry overwritten'
    Assert ([IO.File]::ReadAllText($path) -ceq $custom) 'Custom bytes changed'
    $bomEnc=New-Object System.Text.UTF8Encoding($true)
    [IO.File]::WriteAllText($path,'{"mcpServers":{}}',$bomEnc)
    Assert (Add-ContextModeMcp $path) 'Empty object append failed'
    $b=[IO.File]::ReadAllBytes($path)
    Assert ($b[0] -eq 239 -and $b[1] -eq 187 -and $b[2] -eq 191) 'BOM lost'
    Assert (([IO.File]::ReadAllText($path)|ConvertFrom-Json).mcpServers.'context-mode'.command -eq 'context-mode') 'Empty output invalid'
    foreach($bad in @('{"mcpServers":null}','{"mcpServers":[]}','{"other":{}}','{"mcpServers":{')){
        [IO.File]::WriteAllText($path,$bad,$enc);$failed=$false
        try{Add-ContextModeMcp $path|Out-Null}catch{$failed=$true}
        Assert $failed 'Malformed/unsupported input accepted'
        Assert ([IO.File]::ReadAllText($path) -ceq $bad) 'Unsupported input changed'
    }
    Write-Host "PASS: $count Context Mode assertions"
}finally{
    if(Test-Path -LiteralPath $path){Remove-Item -LiteralPath $path}
    if(Test-Path -LiteralPath $root){Remove-Item -LiteralPath $root}
}
