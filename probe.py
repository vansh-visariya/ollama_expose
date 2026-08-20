import httpx
from openai import OpenAI

client = OpenAI(
    api_key="9599f37d-6fb2-41a5-b4b7-d99fe9be60ab78cfa958101f4c71b3117d8ebce7822c",
    base_url="https://api.vaansh.dev/v1",
)

# Intercept what the client actually sends
orig_transport = client._client._transport
print("base_url:", client.base_url)
print("api_key:", repr(client.api_key))
print()

# Make a raw POST via httpx with the same shape the SDK would use
req_body = {
    "model": "qwen3.5:9b",
    "messages": [{"role": "user", "content": "hi"}],
}
r = httpx.post(
    "https://api.vaansh.dev/v1/chat/completions",
    json=req_body,
    headers={"Authorization": f"Bearer {client.api_key}"},
    timeout=30,
)
print("raw httpx status:", r.status_code)
print("raw httpx body[:200]:", r.text[:200])