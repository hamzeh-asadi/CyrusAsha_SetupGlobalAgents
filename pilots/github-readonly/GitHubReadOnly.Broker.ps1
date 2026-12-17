[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Provision','Serve')][string]$Mode,
    [Parameter(Mandatory)][string]$BrokerSid,
    [Parameter(Mandatory)][string]$ClientSid,
    [Parameter(Mandatory)][string]$Repository,
    [ValidatePattern('^CyrusAsha-GitHub-RO-[A-Za-z0-9-]{1,48}$')]
    [string]$PipeName = 'CyrusAsha-GitHub-RO-Pilot'
)
$ErrorActionPreference = 'Stop'
function Get-ReadmeUri([string]$Repo) {
    if ($Repo -notmatch '^[A-Za-z0-9][A-Za-z0-9-]{0,38}/[A-Za-z0-9_.-]{1,100}$' -or
        ($Repo.Split('/')[1] -in '.', '..')) { throw 'Invalid fixed repository.' }
    [Uri]('https://api.github.com/repos/' + $Repo + '/readme')
}
function Assert-IsolatedIdentity([string]$Expected,[string]$Caller,[string]$Actual) {
    $service = New-Object Security.Principal.SecurityIdentifier($Expected)
    $client = New-Object Security.Principal.SecurityIdentifier($Caller)
    if ($service.Equals($client) -or $service.Value -ne $Actual) {
        throw 'The broker must run under the separately configured Windows account.'
    }
}
function New-BrokerPipe([string]$Name,[string]$Caller,[string]$Owner) {
    $acl = New-Object IO.Pipes.PipeSecurity
    $acl.SetAccessRuleProtection($true,$false)
    $ownerIdentity = New-Object Security.Principal.SecurityIdentifier($Owner)
    $clientIdentity = New-Object Security.Principal.SecurityIdentifier($Caller)
    $acl.SetOwner($ownerIdentity)
    $network = New-Object Security.Principal.SecurityIdentifier('S-1-5-2')
    $acl.AddAccessRule((New-Object IO.Pipes.PipeAccessRule($network,[IO.Pipes.PipeAccessRights]::FullControl,'Deny')))
    $acl.AddAccessRule((New-Object IO.Pipes.PipeAccessRule($ownerIdentity,[IO.Pipes.PipeAccessRights]::FullControl,'Allow')))
    $clientRights = [IO.Pipes.PipeAccessRights]'ReadData,WriteData,Synchronize'
    $acl.AddAccessRule((New-Object IO.Pipes.PipeAccessRule($clientIdentity,$clientRights,'Allow')))
    # PS 5.1/.NET Framework constructor. One byte selects the sole operation.
    [IO.Pipes.NamedPipeServerStream]::new($Name,'InOut',1,'Byte','Asynchronous',1024,4096,$acl)
}
function Get-Readme([Uri]$Uri,[Security.SecureString]$SecureToken) {
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecureToken)
    $headers = @{
        Accept='application/vnd.github+json'
        'User-Agent'='CyrusAsha-ReadOnly-MCP-Pilot'
        'X-GitHub-Api-Version'='2026-03-10'
    }
    try {
        $headers.Authorization = 'Bearer ' + [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
        $response = Invoke-RestMethod -UseBasicParsing -ErrorAction Stop -Method Get -Uri $Uri -Headers $headers -TimeoutSec 12 -MaximumRedirection 0
        if ($response.type -ne 'file' -or $response.encoding -ne 'base64' -or
            $response.size -gt 16384 -or ([string]$response.content).Length -gt 24000) {
            throw 'README unavailable or larger than the pilot limit.'
        }
        $decoded = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String([string]$response.content))
        if ($decoded.Length -gt 16384) { throw 'README too large.' }
        # Do not reflect raw upstream headers or errors. Also never return the exact configured token.
        $rawToken = $headers.Authorization.Substring(7)
        if ($decoded.Contains($rawToken)) { throw 'README contains protected data.' }
        return $decoded
    } finally {
        $headers.Clear()
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)
    }
}
try {
    if ($PSVersionTable.PSEdition -ne 'Desktop') { throw 'Use Windows PowerShell 5.1.' }
    $actual = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    Assert-IsolatedIdentity $BrokerSid $ClientSid $actual
    $uri = Get-ReadmeUri $Repository
    # This path is derived under the broker account, never copied with .agents.
    $root = Join-Path $env:LOCALAPPDATA 'CyrusAsha\GitHubReadOnlyPilot'
    $tokenFile = Join-Path $root 'github.dpapi'
    if ($Mode -eq 'Provision') {
        if ([IO.File]::Exists($tokenFile)) { throw 'A key is already provisioned.' }
        $key = Read-Host 'New fine-grained, repository-scoped, read-only GitHub token' -AsSecureString
        try {
            if ($key.Length -lt 20) { throw 'Empty or invalid token.' }
            [IO.Directory]::CreateDirectory($root) | Out-Null
            $stream = [IO.File]::Open($tokenFile,'CreateNew','Write','None')
            try {
                $encrypted = [Text.Encoding]::UTF8.GetBytes((ConvertFrom-SecureString $key))
                $stream.Write($encrypted,0,$encrypted.Length)
            } finally { $stream.Dispose() }
        } finally { $key.Dispose() }
        Write-Host 'Pilot credential saved for the broker account.'
        return
    }
    $key = ConvertTo-SecureString ([IO.File]::ReadAllText($tokenFile))
    try {
        while ($true) {
            $pipe = New-BrokerPipe $PipeName $ClientSid $BrokerSid
            try {
                $pipe.WaitForConnection()
                $byte = New-Object byte[] 1
                $pending = $pipe.ReadAsync($byte,0,1)
                if (-not $pending.Wait(2500) -or $pending.Result -ne 1 -or $byte[0] -ne 1) { continue }
                try { $result = @{ok=$true;text=(Get-Readme $uri $key)} }
                catch { $result = @{ok=$false;text='GitHub read failed or README exceeds the pilot limit.'} }
                $buffer = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $result -Compress))
                $send = $pipe.WriteAsync($buffer,0,$buffer.Length)
                [void]$send.Wait(3000)
            } catch {
                # A failed client cannot force an upstream write or leak exception details.
            } finally { $pipe.Dispose() }
        }
    } finally { $key.Dispose() }
} catch {
    [Console]::Error.WriteLine('Broker stopped. Check Windows account, configuration and credential provisioning.')
    exit 1
}
