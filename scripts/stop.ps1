<#
.SYNOPSIS
    Stops the whole platform: the Compose services and every app container
    the deployer started.
.DESCRIPTION
    .\scripts\stop.ps1     stop everything (containers, volumes and data are kept)

    "docker compose stop" and Docker Desktop's Stop button only stop the
    services in compose.yaml. The deployer creates app containers through the
    Docker API, so Compose does not know them and leaves them running.

    Start again with "docker compose start". Within about a minute the deployer
    starts every app that is online on the admin page and re-applies its network
    guard. Apps that are offline stay stopped.
#>
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "lib\common.ps1")
Set-Location (Get-ProjectRoot)
Assert-DockerRunning

# The deployer goes first, so its reconcile loop cannot restart an app container
# while they are being stopped.
Write-Host "Stopping the Compose services..."
$stop = Invoke-NativeLive docker @("compose", "stop")
if ($stop -ne 0) { throw "docker compose stop failed." }

$listed = Invoke-Native docker @("ps", "-q", "--filter", "label=mcp-hosting-workspace.app")
if ($listed.ExitCode -ne 0) { throw "Cannot list app containers: $($listed.Output -join ' ')" }
$running = @($listed.Output | Where-Object { $_ })
if ($running.Count -eq 0) {
    Write-Host "No app containers were running."
    return
}
Write-Host "Stopping $($running.Count) app containers..."
$stopped = Invoke-Native docker (@("stop") + $running)
if ($stopped.ExitCode -ne 0) { throw "Stopping app containers failed: $($stopped.Output -join ' ')" }

$left = Invoke-Native docker @("ps", "-q", "--filter", "label=mcp-hosting-workspace.app")
$count = @($left.Output | Where-Object { $_ }).Count
if ($left.ExitCode -ne 0 -or $count -gt 0) { throw "$count app containers are still running." }
Write-Host "Everything is stopped. Start again with: docker compose start"
