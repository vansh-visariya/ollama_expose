# Starts Tailscale Funnel exposing http://127.0.0.1:11435 publicly.
# Idempotent — safe to run if already enabled.
# Usage:  powershell -File scripts\start-tunnel.ps1
# Stop:   tailscale funnel --https=443 off

$ErrorActionPreference = 'Stop'

# Tailscale installs to "C:\Program Files\Tailscale\" but doesn't add to PATH.
$tailscale = "$env:ProgramFiles\Tailscale\tailscale.exe"
if (-not (Test-Path $tailscale)) {
  Write-Error "Tailscale not installed at $tailscale. Run: winget install Tailscale.Tailscale"
}

# Check current status; only start if not already running.
$status = & $tailscale funnel status --json 2>$null | ConvertFrom-Json -ErrorAction SilentlyContinue
if ($status.PSObject.Properties.Name -contains 'Web' -and $status.Web.'443'.'https://127.0.0.1:11435') {
  Write-Host "Tailscale Funnel already serving 11435." -ForegroundColor Green
} else {
  Write-Host "Starting Tailscale Funnel on 11435..." -ForegroundColor Cyan
  & $tailscale funnel --bg 11435
}

Write-Host ""
Write-Host "Public URL(s):" -ForegroundColor Cyan
& $tailscale funnel status 2>$null | Select-String -Pattern 'https://' | ForEach-Object { Write-Host "  $_" }
Write-Host ""
Write-Host "Public docs: docs\tailscale-setup.md"