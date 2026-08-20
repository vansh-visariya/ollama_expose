# Starts Ollama with VRAM-friendly env vars and warms up qwen3.5:9b.
# Usage:  powershell -File scripts\start-ollama.ps1

$ErrorActionPreference = 'Stop'

if (-not (Get-Command ollama -ErrorAction SilentlyContinue)) {
  Write-Error "Ollama not installed. Install from https://ollama.com/download"
}

# Keep the model pinned in VRAM for 24h (default unload is 5min)
$env:OLLAMA_KEEP_ALIVE = '24h'
# Offload as many layers to GPU as fit
$env:OLLAMA_NUM_GPU   = '99'
# Bind only to localhost — cloudflared reaches it through the auth proxy
$env:OLLAMA_HOST      = '127.0.0.1:11434'
# Flash-attention reduces VRAM; safe on RTX 5060
$env:OLLAMA_FLASH_ATTENTION = '1'

Write-Host "Starting Ollama on http://127.0.0.1:11434"
Write-Host "KEEP_ALIVE=$($env:OLLAMA_KEEP_ALIVE)  NUM_GPU=$($env:OLLAMA_NUM_GPU)"

# Block this window — Ollama serves in the foreground
ollama serve
