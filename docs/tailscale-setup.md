# Tailscale Funnel setup for vaansh.dev

Tailscale Funnel exposes your local auth-proxy on the public internet
without port forwarding or NAT tricks. It runs over TCP through
Tailscale's edge, which means **no HTTP-level idle or total-response
timeouts** — long Ollama generations no longer hit Cloudflare-style
524s.

## One-time setup

### 1. Install Tailscale on your laptop

```powershell
winget install Tailscale.Tailscale
```

### 2. Sign in to your tailnet

```powershell
tailscale up
```

Browser opens, sign in with the account whose tailnet you want the
laptop on. After sign-in, your laptop shows up at
`https://login.tailscale.com/admin/machines` with a name like
`predator`.

### 3. Enable Funnel on the tailnet

```powershell
tailscale funnel --bg 11435
```

If Funnel isn't enabled yet, this prints an admin URL like
`https://login.tailscale.com/f/funnel?node=...`. Visit it, click
**Enable Funnel**, then re-run the command.

Output:
```
Available on the internet:
https://<node>.<tailnet>.ts.net/
|-- proxy http://127.0.0.1:11435
```

Test it works:
```powershell
curl.exe -H "Authorization: Bearer <TOKEN>" https://<node>.<tailnet>.ts.net/api/tags
```

### 4. Bring your own domain (api.vaansh.dev)

#### 4a. Add the custom hostname in Tailscale admin

1. https://login.tailscale.com/admin/dns → **HTTPS Certificates** →
   **Add HTTPS certificate**
2. Domain: `api.vaansh.dev`
3. Tailscale generates a DNS challenge — a TXT record you must add.

#### 4b. Add the DNS challenge TXT record

In Cloudflare dashboard → **DNS** → **Records** for `vaansh.dev`:

- Type: **TXT**
- Name: `_acme-challenge.api` (or whatever Tailscale specifies)
- Content: the value Tailscale gave you
- TTL: Auto

Wait ~60s for DNS propagation, then back in Tailscale admin, click
**Verify** on the cert request. Tailscale provisions a Let's Encrypt
cert.

#### 4c. Point api.vaansh.dev at Tailscale

In Cloudflare dashboard → **DNS** → **Records**:

- Type: **CNAME**
- Name: `api`
- Target: `<tailnet-id>.ts.net` (find this at the bottom of Tailscale
  admin → DNS → Funnel)
- Proxy status: **DNS only** (gray cloud — NOT proxied, since Tailscale
  handles TLS itself)

After DNS propagation (~1–5 minutes):
```powershell
curl.exe -H "Authorization: Bearer <TOKEN>" https://api.vaansh.dev/api/tags
```

Should return the model list.

## Day-to-day

```powershell
# Terminal 1
ollama serve

# Terminal 2
powershell -File scripts\start-proxy.ps1

# Terminal 3
powershell -File scripts\start-tunnel.ps1
```

`start-tunnel.ps1` runs `tailscale funnel --bg 11435` if not already
running. It's idempotent.

## Rollback

- `tailscale funnel off` — stops public exposure, leaves tailnet access
- `tailscale serve off` — kills the local proxy too
- `tailscale down` — disconnects laptop from tailnet completely

## Limits (free tier)

- 100 GB bandwidth / month through Funnel
- No hard connection-count cap, but Tailscale may throttle abuse
- 100 devices in your tailnet

Personal use fits comfortably. For more, Tailscale Personal is $5/mo
with 1 TB bandwidth.