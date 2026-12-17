# Opt-in: installs only the token-free client. Does not register an MCP or a service.
$ErrorActionPreference='Stop'
$root=Join-Path $env:USERPROFILE '.agents'
$dir=Get-Item -LiteralPath $root
if(-not $dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)){
    throw 'Expected a normal central .agents directory. Run GlobalAgents first.'
}
$source=Join-Path $PSScriptRoot 'GitHubReadOnly.Client.ps1'
$dest=Join-Path $dir.FullName 'GitHubReadOnly.Client.ps1'
if(Test-Path -LiteralPath $dest){
    $item=Get-Item -LiteralPath $dest
    if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
        (Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $dest).Hash){
        throw 'Different or linked client already exists; refusing to overwrite.'
    }
}else{
    [IO.File]::Copy($source,$dest,$false)
}
@{command='powershell.exe';args=@('-NoProfile','-NonInteractive','-File',$dest)} | ConvertTo-Json -Compress
