# ollama_expose

Run `qwen3.5:9b` locally on your RTX 5060 + 32GB RAM laptop and expose it
as an authenticated API at `https://predator.taileab288.ts.net` — over
Tailscale Funnel, with no HTTP-level timeouts.

## Stack

```
client
  ↓
https://predator.taileab288.ts.net  (Tailscale edge, HTTPS, no timeouts)
       │
       ▼
tailscaled + Funnel  (on your laptop)
       │
       ▼
auth proxy  (127.0.0.1:11435, Bearer token + rate limit + SSE heartbeat)
       │
       ▼
ollama serve  (127.0.0.1:11434)
       │
       ▼
qwen3.5:9b on RTX 5060 (8GB VRAM)
```

Tailscale Funnel has no HTTP-level idle or read timeout. Long Ollama
generations work end-to-end (verified 124s, ~3200 tokens, no 524).

## Prerequisites on the laptop

- Ollama (already installed: `ollama version is 0.32.14`)
- Model pulled: `qwen3.5:9b` (6.6 GB, fits in 8GB VRAM)
- Tailscale (installed, signed in to your tailnet)
- Tailnet has Funnel enabled (admin toggle)

## Public URL

`https://predator.taileab288.ts.net` — assigned by Tailscale, fixed for
this machine.

(We explored using `api.vaansh.dev` but Tailscale Funnel only auto-
issues Let's Encrypt certs for the `.ts.net` hostname. Bringing your
own domain requires either moving nameservers to Tailscale or manual
cert plumbing — see `docs/tailscale-setup.md` if you want to do that
later.)

## Files in this repo

- `auth-proxy/server.mjs` — Node-based auth proxy (Bearer check, rate limit, SSE heartbeat, streaming passthrough)
- `scripts/start-ollama.ps1` — start Ollama with VRAM-friendly env vars
- `scripts/start-proxy.ps1` — start the auth proxy
- `scripts/start-tunnel.ps1` — start Tailscale Funnel (idempotent)
- `scripts/warm-model.ps1` — load `qwen3.5:9b` into VRAM
- `scripts/smoke-test.ps1` — end-to-end test through the public URL
- `docs/tailscale-setup.md` — full setup reference

## Public API contract

```
POST https://predator.taileab288.ts.net/api/chat
Headers: Authorization: Bearer <YOUR_TOKEN>
Content-Type: application/json

{ "model": "qwen3.5:9b",
  "messages": [{"role":"user","content":"hi"}],
  "stream": false }
```

OpenAI-compatible endpoint also works at `/v1/chat/completions` and
`/v1/models`. Streaming is supported end-to-end.

## Security model

- `ollama serve` binds to `127.0.0.1` only — unreachable from LAN/internet directly
- Tailscale Funnel is the only ingress, routed to the auth proxy
- Auth proxy requires `Authorization: Bearer <token>` on every request
- Rate limit: 100 requests / minute per IP (configurable)
- SSE heartbeat keeps idle streaming connections alive past Cloudflare-style timeouts (defense in depth, not strictly required with Funnel)

## First-time setup

See `docs/tailscale-setup.md` for the full walkthrough. After it's done
once:

```powershell
# Three terminals (or use start-tunnel.ps1 / start-proxy.ps1)
ollama serve
powershell -File scripts\start-proxy.ps1
powershell -File scripts\start-tunnel.ps1
```

Wait ~5 seconds, then test:

```powershell
curl.exe -H "Authorization: Bearer 9599f37d-6fb2-41a5-b4b7-d99fe9be60ab78cfa958101f4c71b3117d8ebce7822c" https://predator.taileab288.ts.net/api/tags
```

## After a laptop restart

Tailscale runs as a service and auto-reconnects on boot. Funnel persists
(state stored in Tailscale's local config, not lost on reboot).

Checklist:
1. `ollama serve` — if not auto-started, start manually
2. `powershell -File scripts\start-proxy.ps1` — if not auto-started
3. `tailscale funnel status` — should already show Funnel on; if not,
   run `powershell -File scripts\start-tunnel.ps1`