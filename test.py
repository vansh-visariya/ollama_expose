from langchain_openai import ChatOpenAI
import httpx

TOKEN = "9599f37d-6fb2-41a5-b4b7-d99fe9be60ab78cfa958101f4c71b3117d8ebce7822c"

class StripUserAgentTransport(httpx.HTTPTransport):
    def handle_request(self, request: httpx.Request) -> httpx.Response:
        request.headers.pop("User-Agent", None)
        return super().handle_request(request)


http_client = httpx.Client(
    transport=StripUserAgentTransport(),
)

llm = ChatOpenAI(
    model="qwen3.5:9b",
    api_key=TOKEN,
    base_url="https://predator.taileab288.ts.net/v1",
    http_client=http_client,
)

response = llm.invoke(
    "what is 1+1 ?"
)
print(response.content)