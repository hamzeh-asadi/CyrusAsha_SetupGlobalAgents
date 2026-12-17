# Isolated test: AST-load only Add-MissingMcpServers; no setup, network or user files.
$ErrorActionPreference='Stop'
$p=Join-Path (Split-Path -Parent $PSScriptRoot) 'CyrusAsha_GlobalAgents.ps1'
$t=$null;$e=$null
$ast=[System.Management.Automation.Language.Parser]::ParseFile($p,[ref]$t,[ref]$e)
if($e.Count){throw "Parse errors: $e"}
$f=$ast.Find({param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Add-MissingMcpServers'},$true)
if(!$f){throw 'Missing append helper'}
. ([scriptblock]::Create($f.Extent.Text))
function Add-ContextModeMcp($path) {
    Add-MissingMcpServers -Path $path -Entries ([ordered]@{
        'context-mode' = [ordered]@{ command = 'context-mode'; args = @() }
    })
}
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
    Assert ($out -replace ',\s*"context-mode": \{"command":"context-mode","args":\[\]\}\s*','' -ceq $src) 'Existing text changed'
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
    foreach($bad in @('{"mcpServers":null}','{"mcpServers":[]}','{"other":{}}','{"mcpServers":{','{"mcpServers":{},"mcp\u0053ervers":{}}','{"mcpServers":{/* no parse on 5.1 */}}')){
        [IO.File]::WriteAllText($path,$bad,$enc);$failed=$false
        try{Add-ContextModeMcp $path|Out-Null}catch{$failed=$true}
        Assert $failed 'Malformed/unsupported input accepted'
        Assert ([IO.File]::ReadAllText($path) -ceq $bad) 'Unsupported input changed'
    }
    $orig='{"mcpServers":{"playwright":{"command":"npx","args":["-y","@modelcontextprotocol/server-playwright"]},"custom":{"env":{"EXAMPLE":"use-fixture-only"}}}}'
    [IO.File]::WriteAllText($path,$orig,$enc)
    $assign=$ast.Find({param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$DefaultServerEntries'},$true)
    . ([scriptblock]::Create($assign.Extent.Text))
    Assert (Add-MissingMcpServers -Path $path -Entries $DefaultServerEntries) 'Default append failed'
    $new=[IO.File]::ReadAllText($path)
    Assert ($new.StartsWith($orig.Substring(0,$orig.Length-2)+',',[StringComparison]::Ordinal)) 'Existing bytes or legacy endpoint changed'
    $config=ConvertFrom-Json $new
    Assert ($config.mcpServers.PSObject.Properties.Count -ne 0) 'No MCP entries'
    Assert ($config.mcpServers.'codebase-memory'.command -eq 'npx' -and $config.mcpServers.designmd.command -eq 'npx') 'Default entries missing'
    Assert ($config.mcpServers.PSObject.Properties.Name[-1] -eq 'context-mode') 'Context Mode is not last'
    Assert (!(Add-MissingMcpServers -Path $path -Entries $DefaultServerEntries)) 'Default append was not idempotent'
    Assert ([IO.File]::ReadAllText($path) -ceq $new) 'Second default run changed bytes'
    $cat=$ast.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Install-CatSkillPolicy'},$true)
    . ([scriptblock]::Create($cat.Extent.Text))
    $bundle=Join-Path (Split-Path -Parent $PSScriptRoot) 'assets/CyrusAsha-Rules/01-cat-skills.md'
    Assert (Install-CatSkillPolicy -Source $bundle -RulesDirectory $root) 'Fresh CAT install failed'
    $catPath=Join-Path $root '01-cat-skills.md'
    Assert ((Get-FileHash -LiteralPath $catPath).Hash -eq (Get-FileHash -LiteralPath $bundle).Hash) 'Bundled CAT bytes differ'
    foreach($skill in @('cat-context-governance','cat-3d-design-system','cat-dotnet-clean-cqrs-blueprint','cat-workflow-reference')){
        $bundleRoot=Split-Path -Parent $PSScriptRoot
        Assert (Test-Path -LiteralPath (Join-Path $bundleRoot "assets/CyrusAsha-Skills/$skill/SKILL.md")) "Bundled skill missing: $skill"
    }
    Assert ((Get-Content -LiteralPath $bundle -Raw) -match 'cat-workflow-reference/SKILL.md') 'Workflow routing is missing from CAT policy'
    Assert (Test-Path -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'WORKFLOW-REFERENCE.md')) 'Workflow guide missing'
    [IO.File]::WriteAllText($catPath,'custom CAT policy',$enc)
    Assert (!(Install-CatSkillPolicy -Source $bundle -RulesDirectory $root)) 'Existing CAT overwritten'
    Assert ([IO.File]::ReadAllText($catPath) -ceq 'custom CAT policy') 'Existing CAT bytes changed'
    Write-Host "PASS: $count MCP and CAT assertions"
}finally{
    if(Test-Path -LiteralPath $path){Remove-Item -LiteralPath $path}
    $catPath=Join-Path $root '01-cat-skills.md'
    if(Test-Path -LiteralPath $catPath){Remove-Item -LiteralPath $catPath}
    if(Test-Path -LiteralPath $root){Remove-Item -LiteralPath $root}
}
