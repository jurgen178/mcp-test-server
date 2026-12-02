Set-Location -Path $PSScriptRoot
$log = Join-Path $PSScriptRoot "start-mcp.log"
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
$node = (Get-Command node -ErrorAction SilentlyContinue).Source
if (-not $node) { $node = "C:\Program Files\nodejs\node.exe" }
$tsNode = Join-Path $PSScriptRoot "node_modules\ts-node\dist\bin.js"

# Nach Systemstart warten, bis Netzwerk/Dienste bereit sind; bei Absturz neu starten
Start-Sleep -Seconds 20
while ($true) {
    "$(Get-Date -Format s) Start: $node $tsNode src/server.ts" | Out-File -FilePath $log -Encoding utf8 -Append -ErrorAction Stop
    & $node $tsNode src/server.ts 2>&1 | ForEach-Object {
        $line = "$_"
        $line
        if ($line -match 'EADDRINUSE.*:(\d+)\s*$') {
            $port = [int]$Matches[1]
            "$(Get-Date -Format s) Portdiagnose fuer TCP-Port ${port}:"
            try {
                $connections = @(Get-NetTCPConnection -LocalPort $port -ErrorAction Stop)
                foreach ($connection in $connections) {
                    "  Adresse: $($connection.LocalAddress):$($connection.LocalPort), Status: $($connection.State), PID: $($connection.OwningProcess)"
                    try {
                        $process = Get-CimInstance Win32_Process -Filter "ProcessId = $($connection.OwningProcess)" -ErrorAction Stop
                        if ($process) {
                            "  Prozess: $($process.Name), Pfad: $($process.ExecutablePath), Start: $($process.CreationDate)"
                        } else {
                            "  Prozessdaten nicht mehr verfuegbar."
                        }
                    } catch {
                        "  Prozessdaten konnten nicht abgefragt werden: $_"
                    }
                }
            } catch {
                "  TCP-Verbindungen konnten nicht abgefragt werden: $_"
            }
        }
    } | Out-File -FilePath $log -Encoding utf8 -Append -ErrorAction Stop
    "$(Get-Date -Format s) Beendet mit ExitCode $LASTEXITCODE, Neustart in 10s" | Out-File -FilePath $log -Encoding utf8 -Append -ErrorAction Stop
    Start-Sleep -Seconds 10
}
