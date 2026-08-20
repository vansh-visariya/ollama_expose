# Loads .env and starts the auth proxy.
# Usage:  powershell -File scripts\start-proxy.ps1

$ErrorActionPreference = 'Stop'

if (-not (Test-Path .\.env)) {
  Write-Error ".env not found. Copy .env.example to .env and fill in OLLAMA_API_TOKEN."
}

# Parse .env into $env: variables for this process
Get-Content .\.env | ForEach-Object {
  $line = $_.Trim()
  if ($line.Length -eq 0 -or $line.StartsWith('#')) { return }
  $eq = $line.IndexOf('=')
  if ($eq -lt 1) { return }
  $key = $line.Substring(0, $eq).Trim()
  $val = $line.Substring($eq + 1).Trim()
  # strip optional surrounding quotes
  $val = $val.Trim('"', "'")
  Set-Item -Path "env:$key" -Value $val
}

if (-not $env:OLLAMA_API_TOKEN -or $env:OLLAMA_API_TOKEN -eq 'replace-with-long-random-string') {
  Write-Error "OLLAMA_API_TOKEN not set or still default. Edit .env."
}

Write-Host "auth-proxy starting on ${env:PROXY_HOST}:${env:PROXY_PORT}"
node auth-proxy\server.mjs
