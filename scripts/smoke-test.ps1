# Smoke-tests the full public stack through Cloudflare.
# Usage:  powershell -File scripts\smoke-test.ps1
# Requires: .env exists with OLLAMA_API_TOKEN set

$ErrorActionPreference = 'Stop'

if (-not (Test-Path .\.env)) {
  Write-Error ".env not found."
}

Get-Content .\.env | ForEach-Object {
  $line = $_.Trim()
  if ($line.Length -eq 0 -or $line.StartsWith('#')) { return }
  $eq = $line.IndexOf('=')
  if ($eq -lt 1) { return }
  $key = $line.Substring(0, $eq).Trim()
  $val = $line.Substring($eq + 1).Trim().Trim('"').Trim("'")
  Set-Item -Path "env:$key" -Value $val
}

$url = 'https://api.vaansh.dev/api/chat'
$headers = @{ Authorization = "Bearer $env:OLLAMA_API_TOKEN" }
$body = @{
  model    = 'qwen3.5:9b'
  messages = @(@{ role = 'user'; content = 'Reply with exactly: hello-from-the-internet' })
  stream   = $false
} | ConvertTo-Json -Depth 5

Write-Host "POST $url"
Write-Host "(This goes: internet -> Cloudflare -> tunnel -> auth-proxy -> Ollama)"

$resp = Invoke-RestMethod -Uri $url -Method POST -Headers $headers `
        -ContentType 'application/json' -Body $body -TimeoutSec 120

Write-Host ""
Write-Host "Response:"
Write-Host $resp.message.content
