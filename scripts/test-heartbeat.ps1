Get-NetTCPConnection -LocalPort 11435 -State Listen -ErrorAction SilentlyContinue |
  ForEach-Object { Stop-Process -Id ([int]$_.OwningProcess) -Force }
Start-Sleep -Seconds 1
$env:OLLAMA_API_TOKEN='9599f37d-6fb2-41a5-b4b7-d99fe9be60ab78cfa958101f4c71b3117d8ebce7822c'
$env:OLLAMA_HOST='127.0.0.1'
$env:OLLAMA_PORT='11434'
$env:PROXY_HOST='127.0.0.1'
$env:PROXY_PORT='11435'
$env:RATE_LIMIT='100'
$env:RATE_WINDOW_MS='60000'
# Force heartbeats to fire aggressively so we can see them
$env:HEARTBEAT_INTERVAL_MS='1000'
$env:HEARTBEAT_IDLE_MS='500'
Set-Location C:\Users\vansh\Documents\projects\ollama_expose
node auth-proxy/server.mjs