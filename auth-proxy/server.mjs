// Auth proxy in front of Ollama.
// Listens on 127.0.0.1:11435. Requires Authorization: Bearer <token>.
// Forwards everything else to 127.0.0.1:11434 (Ollama), including streaming.

import http from 'node:http';
import { request as httpRequest } from 'node:http';

const LISTEN_HOST = process.env.PROXY_HOST || '127.0.0.1';
const LISTEN_PORT = Number(process.env.PROXY_PORT || 11435);
const OLLAMA_HOST = process.env.OLLAMA_HOST || '127.0.0.1';
const OLLAMA_PORT = Number(process.env.OLLAMA_PORT || 11434);
const TOKEN = process.env.OLLAMA_API_TOKEN;
const RATE_LIMIT = Number(process.env.RATE_LIMIT || 30); // requests per window
const RATE_WINDOW_MS = Number(process.env.RATE_WINDOW_MS || 5 * 60 * 1000); // 5 min
const HEARTBEAT_INTERVAL_MS = Number(process.env.HEARTBEAT_INTERVAL_MS || 5000);
const HEARTBEAT_IDLE_MS = Number(process.env.HEARTBEAT_IDLE_MS || 15000);

if (!TOKEN) {
  console.error('OLLAMA_API_TOKEN is not set. Refusing to start.');
  process.exit(1);
}

// In-memory rate limit. Per-IP, sliding window of timestamps.
const hits = new Map(); // ip -> [ts, ts, ...]

function clientIp(req) {
  const xf = req.headers['x-forwarded-for'];
  if (typeof xf === 'string' && xf.length) return xf.split(',')[0].trim();
  return req.socket.remoteAddress || 'unknown';
}

function rateCheck(ip) {
  const now = Date.now();
  const cutoff = now - RATE_WINDOW_MS;
  const arr = (hits.get(ip) || []).filter((t) => t > cutoff);
  arr.push(now);
  hits.set(ip, arr);
  return arr.length <= RATE_LIMIT;
}

function checkAuth(req) {
  const h = req.headers['authorization'];
  if (typeof h !== 'string') return false;
  const [scheme, value] = h.split(' ');
  if (scheme?.toLowerCase() !== 'bearer') return false;
  // constant-time compare
  const a = Buffer.from(value || '');
  const b = Buffer.from(TOKEN);
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a[i] ^ b[i];
  return diff === 0;
}

const server = http.createServer((req, res) => {
  // health check — useful for tunnel + proxy self-test, no auth needed
  if (req.method === 'GET' && req.url === '/healthz') {
    res.writeHead(200, { 'content-type': 'application/json' });
    res.end(JSON.stringify({ ok: true, upstream: `${OLLAMA_HOST}:${OLLAMA_PORT}` }));
    return;
  }

  if (!checkAuth(req)) {
    res.writeHead(401, { 'content-type': 'application/json' });
    res.end(JSON.stringify({ error: 'unauthorized' }));
    return;
  }

  const ip = clientIp(req);
  if (!rateCheck(ip)) {
    res.writeHead(429, { 'content-type': 'application/json', 'retry-after': '60' });
    res.end(JSON.stringify({ error: 'rate_limited' }));
    return;
  }

  const upstream = httpRequest({
    host: OLLAMA_HOST,
    port: OLLAMA_PORT,
    method: req.method,
    path: req.url,
    headers: { ...req.headers, host: `${OLLAMA_HOST}:${OLLAMA_PORT}` },
  });

  upstream.on('response', (upRes) => {
    res.writeHead(upRes.statusCode, upRes.headers);

    // Heartbeat: keep Cloudflare's ~100s edge idle timeout from killing long
    // generations. Inject for streaming responses (SSE, ndjson, or chunked).
    // For SSE: `: ping\n\n` is a spec-defined comment, every client ignores it.
    // For ndjson (Ollama's native stream): a single `\n` is a blank line that
    // every newline-delimited JSON parser skips without error.
    const ctype = upRes.headers['content-type'] || '';
    const isChunked = (upRes.headers['transfer-encoding'] || '').toLowerCase() === 'chunked';
    const isSSE = /^text\/event-stream/i.test(ctype);
    const isNDJSON = /^application\/(x-)?ndjson/i.test(ctype);
    const isStreaming = isSSE || isNDJSON || (isChunked && !ctype.startsWith('application/json'));
    let lastFlush = Date.now();
    let timer = null;
    if (isStreaming) {
      const beat = isSSE ? ': ping\n\n' : '\n';
      timer = setInterval(() => {
        if (Date.now() - lastFlush >= HEARTBEAT_IDLE_MS) {
          res.write(beat);
          lastFlush = Date.now();
        }
      }, HEARTBEAT_INTERVAL_MS);
    }
    const stopTimer = () => { if (timer) { clearInterval(timer); timer = null; } };
    res.on('close', stopTimer);
    upRes.on('end', stopTimer);
    upRes.on('error', stopTimer);
    upRes.on('data', () => { lastFlush = Date.now(); });

    upRes.pipe(res);
  });

  upstream.on('error', (err) => {
    console.error('upstream error:', err.message);
    if (!res.headersSent) {
      res.writeHead(502, { 'content-type': 'application/json' });
      res.end(JSON.stringify({ error: 'upstream_unreachable' }));
    } else {
      res.end();
    }
  });

  req.on('error', (err) => {
    console.error('client error:', err.message);
    upstream.destroy();
  });

  req.pipe(upstream);
});

server.listen(LISTEN_PORT, LISTEN_HOST, () => {
  console.log(`auth-proxy listening http://${LISTEN_HOST}:${LISTEN_PORT}`);
  console.log(`forwarding to http://${OLLAMA_HOST}:${OLLAMA_PORT} (Ollama)`);
  console.log(`rate limit: ${RATE_LIMIT} req / ${RATE_WINDOW_MS / 1000}s per IP`);
  console.log(`SSE heartbeat: every ${HEARTBEAT_INTERVAL_MS / 1000}s if idle > ${HEARTBEAT_IDLE_MS / 1000}s`);
});

process.on('SIGINT', () => server.close(() => process.exit(0)));
process.on('SIGTERM', () => server.close(() => process.exit(0)));
