# Warms qwen3.5:9b into VRAM and prints a sanity response.
# Run AFTER start-ollama.ps1 is up.
# Usage:  powershell -File scripts\warm-model.ps1

$ErrorActionPreference = 'Stop'

$body = @{
  model = 'qwen3.5:9b'
  messages = @(
    @{ role = 'system'; content = 'Reply with exactly: OK' }
    @{ role = 'user';   content = 'ping' }
  )
  stream = $false
} | ConvertTo-Json -Depth 5

Write-Host "Warming qwen3.5:9b into VRAM..."
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$resp = Invoke-RestMethod -Uri 'http://127.0.0.1:11434/api/chat' `
        -Method POST -ContentType 'application/json' -Body $body
$sw.Stop()
Write-Host "Model responded in $($sw.ElapsedMilliseconds)ms:"
Write-Host $resp.message.content

Write-Host ""
Write-Host "VRAM usage:"
& nvidia-smi --query-gpu=name,memory.used,memory.free --format=csv
